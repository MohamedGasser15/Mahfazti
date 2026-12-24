using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class CloudflareChatCategoryMatcher : ISemanticCategoryMatcher
    {
        private const string DefaultChatModel = "@cf/meta/llama-3.1-8b-instruct";
        private const double DefaultConfidence = 0.85;
        private const int MaxTokens = 40;
        private const int MaxCategories = 40;
        private static readonly TimeSpan RequestTimeout = TimeSpan.FromSeconds(4);

        private const string SystemPrompt =
            "You classify Egyptian Arabic or English personal finance phrases into one category ID. " +
            "Reply ONLY with compact JSON: {\"categoryId\":<int or null>}. No markdown or explanation.";

        private readonly HttpClient _httpClient;
        private readonly IConfiguration _config;
        private readonly ILogger<CloudflareChatCategoryMatcher> _logger;

        public CloudflareChatCategoryMatcher(
            HttpClient httpClient,
            IConfiguration config,
            ILogger<CloudflareChatCategoryMatcher> logger)
        {
            _httpClient = httpClient;
            _config = config;
            _logger = logger;
        }

        public async Task<SemanticCategoryMatch?> MatchAsync(
            string text,
            IReadOnlyCollection<Category> categories,
            CancellationToken cancellationToken = default)
        {
            if (string.IsNullOrWhiteSpace(text) || categories == null || categories.Count == 0)
                return null;

            if (!_config.GetValue<bool>("CloudflareAi:Enabled"))
                return null;

            var accountId = _config["CloudflareAi:AccountId"]?.Trim();
            var apiToken = _config["CloudflareAi:ApiToken"]?.Trim();
            if (string.IsNullOrWhiteSpace(accountId) || string.IsNullOrWhiteSpace(apiToken))
                return null;

            var model = _config["CloudflareAi:ChatModel"]?.Trim();
            if (string.IsNullOrWhiteSpace(model))
                model = DefaultChatModel;

            // Prioritize user's custom categories first; send only IDs, names, and optional keywords.
            var candidates = categories
                .Where(c => !string.IsNullOrWhiteSpace(c.NameAr) || !string.IsNullOrWhiteSpace(c.NameEn))
                .OrderBy(c => c.UserId != null ? 0 : 1)
                .ThenBy(c => c.Id)
                .Take(MaxCategories)
                .ToList();

            if (candidates.Count == 0)
                return null;

            var validIds = candidates.Select(c => c.Id).ToHashSet();
            var catList = string.Join(",", candidates.Select(FormatCategoryEntry));
            var userPrompt = $"Phrase: {text.Trim()}\nCategories: {catList}";

            var rawOutput = await CallChatAsync(accountId, apiToken, model, userPrompt, cancellationToken);
            if (string.IsNullOrWhiteSpace(rawOutput))
                return null;

            var categoryId = TryParseCategoryId(rawOutput);
            if (!categoryId.HasValue || !validIds.Contains(categoryId.Value))
                return null;

            return new SemanticCategoryMatch(categoryId.Value, DefaultConfidence);
        }

        private async Task<string?> CallChatAsync(
            string accountId,
            string apiToken,
            string model,
            string userPrompt,
            CancellationToken cancellationToken)
        {
            using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            timeoutCts.CancelAfter(RequestTimeout);

            var url = $"https://api.cloudflare.com/client/v4/accounts/{Uri.EscapeDataString(accountId)}/ai/run/{model}";
            var body = new
            {
                messages = new[]
                {
                    new { role = "system", content = SystemPrompt },
                    new { role = "user", content = userPrompt }
                },
                temperature = 0.0,
                max_tokens = MaxTokens
            };

            using var request = new HttpRequestMessage(HttpMethod.Post, url)
            {
                Content = JsonContent.Create(body)
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiToken);

            try
            {
                using var response = await _httpClient.SendAsync(request, timeoutCts.Token);
                if (!response.IsSuccessStatusCode)
                {
                    _logger.LogWarning("Cloudflare chat classifier returned HTTP {StatusCode}.", (int)response.StatusCode);
                    return null;
                }

                var payload = await response.Content.ReadFromJsonAsync<CloudflareChatResponse>(
                    cancellationToken: timeoutCts.Token);

                if (payload?.Result == null || payload.Success == false)
                {
                    _logger.LogWarning("Cloudflare chat classifier response was invalid or unsuccessful.");
                    return null;
                }

                var choiceContent = payload.Result.Choices?.FirstOrDefault()?.Message?.Content;
                if (!string.IsNullOrWhiteSpace(choiceContent))
                    return choiceContent;

                if (payload.Result.Response is { } resp)
                {
                    return resp.ValueKind switch
                    {
                        JsonValueKind.String => resp.GetString(),
                        JsonValueKind.Object => resp.GetRawText(),
                        _ => null
                    };
                }

                return null;
            }
            catch (OperationCanceledException)
            {
                _logger.LogWarning("Cloudflare chat classifier timed out or was cancelled.");
                return null;
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Cloudflare chat classifier failed with {ExceptionType}.", ex.GetType().Name);
                return null;
            }
        }

        private static string FormatCategoryEntry(Category c)
        {
            var ar = c.NameAr?.Trim() ?? string.Empty;
            var en = c.NameEn?.Trim() ?? string.Empty;
            var name = !string.IsNullOrWhiteSpace(ar) && !string.IsNullOrWhiteSpace(en) &&
                       !string.Equals(ar, en, StringComparison.OrdinalIgnoreCase)
                ? $"{ar}/{en}"
                : (!string.IsNullOrWhiteSpace(ar) ? ar : en);

            return string.IsNullOrWhiteSpace(c.Keywords)
                ? $"{c.Id}:{name}"
                : $"{c.Id}:{name}({c.Keywords.Trim()})";
        }

        private static int? TryParseCategoryId(string rawOutput)
        {
            var cleaned = StripMarkdownFences(rawOutput);
            if (string.IsNullOrWhiteSpace(cleaned))
                return null;

            var start = cleaned.IndexOf('{');
            var end = cleaned.LastIndexOf('}');
            if (start < 0 || end <= start)
                return null;

            var jsonSlice = cleaned.Substring(start, end - start + 1);
            try
            {
                using var doc = JsonDocument.Parse(jsonSlice);
                if (doc.RootElement.ValueKind != JsonValueKind.Object)
                    return null;

                foreach (var prop in doc.RootElement.EnumerateObject())
                {
                    if (!string.Equals(prop.Name, "categoryId", StringComparison.OrdinalIgnoreCase))
                        continue;

                    return prop.Value.ValueKind switch
                    {
                        JsonValueKind.Number when prop.Value.TryGetInt32(out var id) => id,
                        JsonValueKind.String when int.TryParse(prop.Value.GetString()?.Trim(), out var parsedId) => parsedId,
                        JsonValueKind.Null => null,
                        _ => null
                    };
                }

                return null;
            }
            catch (JsonException)
            {
                return null;
            }
        }

        private static string StripMarkdownFences(string input)
        {
            var trimmed = input.Trim();
            if (!trimmed.StartsWith("```", StringComparison.Ordinal))
                return trimmed;

            var firstNewline = trimmed.IndexOf('\n');
            if (firstNewline >= 0)
                trimmed = trimmed[(firstNewline + 1)..];

            var closingFence = trimmed.LastIndexOf("```", StringComparison.Ordinal);
            if (closingFence >= 0)
                trimmed = trimmed[..closingFence];

            return trimmed.Trim();
        }

        private sealed class CloudflareChatResponse
        {
            [JsonPropertyName("success")]
            public bool? Success { get; set; }

            [JsonPropertyName("result")]
            public CloudflareChatResult? Result { get; set; }
        }

        private sealed class CloudflareChatResult
        {
            [JsonPropertyName("response")]
            public JsonElement? Response { get; set; }

            [JsonPropertyName("choices")]
            public List<CloudflareChatChoice>? Choices { get; set; }
        }

        private sealed class CloudflareChatChoice
        {
            [JsonPropertyName("message")]
            public CloudflareChatMessage? Message { get; set; }
        }

        private sealed class CloudflareChatMessage
        {
            [JsonPropertyName("content")]
            public string? Content { get; set; }
        }
    }
}
