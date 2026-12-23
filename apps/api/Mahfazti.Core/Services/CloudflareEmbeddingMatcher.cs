using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class CloudflareEmbeddingMatcher : ISemanticCategoryMatcher
    {
        private const string DefaultModel = "@cf/baai/bge-m3";
        private const double DefaultMinSimilarity = 0.72;
        private const double DefaultMinMargin = 0.05;
        private static readonly TimeSpan RequestTimeout = TimeSpan.FromSeconds(3);
        private static readonly TimeSpan CategoryCacheDuration = TimeSpan.FromHours(12);

        private readonly HttpClient _httpClient;
        private readonly IMemoryCache _cache;
        private readonly IConfiguration _config;
        private readonly ILogger<CloudflareEmbeddingMatcher> _logger;

        public CloudflareEmbeddingMatcher(
            HttpClient httpClient,
            IMemoryCache cache,
            IConfiguration config,
            ILogger<CloudflareEmbeddingMatcher> logger)
        {
            _httpClient = httpClient;
            _cache = cache;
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

            var enabled = _config.GetValue<bool>("CloudflareAi:Enabled");
            if (!enabled)
                return null;

            var accountId = _config["CloudflareAi:AccountId"]?.Trim();
            var apiToken = _config["CloudflareAi:ApiToken"]?.Trim();
            if (string.IsNullOrWhiteSpace(accountId) || string.IsNullOrWhiteSpace(apiToken))
                return null;

            var model = _config["CloudflareAi:EmbeddingModel"]?.Trim();
            if (string.IsNullOrWhiteSpace(model))
                model = DefaultModel;

            var minSimilarity = _config.GetValue<double?>("CloudflareAi:MinSimilarity") ?? DefaultMinSimilarity;
            var minMargin = _config.GetValue<double?>("CloudflareAi:MinMargin") ?? DefaultMinMargin;

            // Build minimal category labels (no balances, accounts, phones, or transactions).
            var categoryEntries = categories
                .Select(c => new { c.Id, Label = BuildCategoryLabel(c) })
                .Where(x => !string.IsNullOrWhiteSpace(x.Label))
                .ToList();

            if (categoryEntries.Count == 0)
                return null;

            var embeddingsByCategoryId = new Dictionary<int, float[]>(categoryEntries.Count);
            var uncachedEntries = new List<(int Id, string Label, string CacheKey)>();

            foreach (var entry in categoryEntries)
            {
                var cacheKey = $"cf-emb:{model}:{entry.Label}";
                if (_cache.TryGetValue(cacheKey, out float[]? cached) && cached is { Length: > 0 })
                {
                    embeddingsByCategoryId[entry.Id] = cached;
                }
                else
                {
                    uncachedEntries.Add((entry.Id, entry.Label, cacheKey));
                }
            }

            // Batch query + any uncached category labels into a single Cloudflare request.
            var textsToEmbed = new List<string>(1 + uncachedEntries.Count) { text.Trim() };
            foreach (var uncached in uncachedEntries)
                textsToEmbed.Add(uncached.Label);

            var vectors = await FetchEmbeddingsAsync(accountId, apiToken, model, textsToEmbed, cancellationToken);
            if (vectors == null || vectors.Count != textsToEmbed.Count || vectors[0].Length == 0)
                return null;

            var queryVector = vectors[0];

            for (var i = 0; i < uncachedEntries.Count; i++)
            {
                var vec = vectors[i + 1];
                if (vec.Length == queryVector.Length)
                {
                    embeddingsByCategoryId[uncachedEntries[i].Id] = vec;
                    _cache.Set(uncachedEntries[i].CacheKey, vec, new MemoryCacheEntryOptions
                    {
                        AbsoluteExpirationRelativeToNow = CategoryCacheDuration
                    });
                }
            }

            if (embeddingsByCategoryId.Count == 0)
                return null;

            var scored = new List<(int CategoryId, double Similarity)>(embeddingsByCategoryId.Count);
            foreach (var kv in embeddingsByCategoryId)
            {
                var sim = CosineSimilarity(queryVector, kv.Value);
                if (!double.IsNaN(sim) && !double.IsInfinity(sim))
                {
                    scored.Add((kv.Key, sim));
                }
            }

            if (scored.Count == 0)
                return null;

            scored.Sort((a, b) => b.Similarity.CompareTo(a.Similarity));
            var best = scored[0];

            if (best.Similarity < minSimilarity)
                return null;

            if (scored.Count >= 2 && (best.Similarity - scored[1].Similarity) < minMargin)
                return null;

            return new SemanticCategoryMatch(best.CategoryId, best.Similarity);
        }

        private async Task<List<float[]>?> FetchEmbeddingsAsync(
            string accountId,
            string apiToken,
            string model,
            List<string> texts,
            CancellationToken cancellationToken)
        {
            using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            timeoutCts.CancelAfter(RequestTimeout);

            var url = $"https://api.cloudflare.com/client/v4/accounts/{Uri.EscapeDataString(accountId)}/ai/run/{model}";
            using var request = new HttpRequestMessage(HttpMethod.Post, url)
            {
                Content = JsonContent.Create(new { text = texts })
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiToken);

            try
            {
                using var response = await _httpClient.SendAsync(request, timeoutCts.Token);
                if (!response.IsSuccessStatusCode)
                {
                    _logger.LogWarning("Cloudflare embeddings request returned HTTP {StatusCode}.", (int)response.StatusCode);
                    return null;
                }

                var payload = await response.Content.ReadFromJsonAsync<CloudflareEmbeddingResponse>(
                    cancellationToken: timeoutCts.Token);

                if (payload?.Success != true || payload.Result?.Data == null)
                {
                    _logger.LogWarning("Cloudflare embeddings response was invalid or unsuccessful.");
                    return null;
                }

                return payload.Result.Data;
            }
            catch (OperationCanceledException)
            {
                _logger.LogWarning("Cloudflare embeddings request timed out or was cancelled.");
                return null;
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Cloudflare embeddings request failed with {ExceptionType}.", ex.GetType().Name);
                return null;
            }
        }

        private static string BuildCategoryLabel(Category category)
        {
            var parts = new List<string>(3);
            if (!string.IsNullOrWhiteSpace(category.NameAr))
                parts.Add(category.NameAr.Trim());
            if (!string.IsNullOrWhiteSpace(category.NameEn) &&
                !string.Equals(category.NameEn.Trim(), category.NameAr?.Trim(), StringComparison.OrdinalIgnoreCase))
                parts.Add(category.NameEn.Trim());
            if (!string.IsNullOrWhiteSpace(category.Keywords))
                parts.Add(category.Keywords.Trim());

            return string.Join(" - ", parts);
        }

        private static double CosineSimilarity(float[] a, float[] b)
        {
            if (a.Length == 0 || a.Length != b.Length)
                return double.NaN;

            double dot = 0, normA = 0, normB = 0;
            for (var i = 0; i < a.Length; i++)
            {
                dot += a[i] * (double)b[i];
                normA += a[i] * (double)a[i];
                normB += b[i] * (double)b[i];
            }

            if (normA <= 0 || normB <= 0)
                return double.NaN;

            return dot / (Math.Sqrt(normA) * Math.Sqrt(normB));
        }

        private sealed class CloudflareEmbeddingResponse
        {
            [JsonPropertyName("success")]
            public bool Success { get; set; }

            [JsonPropertyName("result")]
            public CloudflareEmbeddingResult? Result { get; set; }
        }

        private sealed class CloudflareEmbeddingResult
        {
            [JsonPropertyName("data")]
            public List<float[]>? Data { get; set; }
        }
    }
}
