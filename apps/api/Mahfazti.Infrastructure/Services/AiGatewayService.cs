using System.Data;
using System.Data.Common;
using System.Diagnostics;
using System.Net;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Infrastructure.Services;

/// <summary>Provider-neutral request accounting and plan routing; Gemini is the first provider adapter.</summary>
public sealed class AiGatewayService : IAiGateway
{
    private static long _lastCounterPruneTicks;
    private readonly ApplicationDbContext _db;
    private readonly HttpClient _http;
    private readonly IConfiguration _config;
    private readonly ILogger<AiGatewayService> _logger;
    private readonly IMemoryCache? _cache;

    public AiGatewayService(ApplicationDbContext db, HttpClient http, IConfiguration config,
        ILogger<AiGatewayService> logger, IMemoryCache? cache = null)
    {
        _db = db;
        _http = http;
        _config = config;
        _logger = logger;
        _cache = cache;
    }

    private sealed record CachedGatewayEntry(AiGatewayResult Result, string PayloadHash);

    private static string? ComputeRequestKey(string userId, string feature, string? clientRequestId)
    {
        if (string.IsNullOrWhiteSpace(clientRequestId)) return null;
        return Convert.ToHexString(SHA256.HashData(
            Encoding.UTF8.GetBytes($"{userId}:{feature}:{clientRequestId.Trim()}")));
    }

    private static string ComputePayloadHash(string prompt) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(prompt)));

    public string EncryptKey(string key)
    {
        var master = MasterKey();
        var nonce = RandomNumberGenerator.GetBytes(12);
        var cipher = new byte[Encoding.UTF8.GetByteCount(key)];
        var tag = new byte[16];
        using var aes = new AesGcm(master, 16);
        aes.Encrypt(nonce, Encoding.UTF8.GetBytes(key), cipher, tag);
        return Convert.ToBase64String(nonce.Concat(tag).Concat(cipher).ToArray());
    }

    private string DecryptKey(string encrypted)
    {
        var data = Convert.FromBase64String(encrypted);
        if (data.Length < 29) throw new CryptographicException("Invalid credential");
        var plain = new byte[data.Length - 28];
        using var aes = new AesGcm(MasterKey(), 16);
        aes.Decrypt(data[..12], data[28..], data[12..28], plain);
        return Encoding.UTF8.GetString(plain);
    }

    private byte[] MasterKey()
    {
        var configured = _config["AiGateway:MasterKey"];
        if (string.IsNullOrWhiteSpace(configured))
            throw new InvalidOperationException("AI gateway master key is not configured");
        var key = Convert.FromBase64String(configured);
        if (key.Length != 32) throw new InvalidOperationException("AI gateway master key must be 32 bytes");
        return key;
    }

    public async Task<long> RecordLocalAsync(string userId, string feature, string source,
        int? proposedCategoryId, int? suggestedAccountId, CancellationToken cancellationToken = default,
        string? clientRequestId = null)
    {
        var requestKey = ComputeRequestKey(userId, feature, clientRequestId);
        if (requestKey != null)
        {
            var existingId = await _db.AiGatewayUsages.AsNoTracking()
                .Where(u => u.UserId == userId && u.Feature == feature && u.RequestKey == requestKey)
                .Select(u => (long?)u.Id).FirstOrDefaultAsync(cancellationToken);
            if (existingId.HasValue) return existingId.Value;
        }
        var usage = new AiGatewayUsage
        {
            UserId = userId, Feature = feature, Source = source, Status = "preview",
            RequestKey = requestKey,
            PlanId = await ResolvePlanAsync(userId, cancellationToken),
            ProposedCategoryId = proposedCategoryId, SuggestedAccountId = suggestedAccountId
        };
        _db.AiGatewayUsages.Add(usage);
        try
        {
            await _db.SaveChangesAsync(cancellationToken);
            return usage.Id;
        }
        catch (DbUpdateException) when (requestKey != null)
        {
            _db.ChangeTracker.Clear();
            return await _db.AiGatewayUsages.AsNoTracking()
                .Where(u => u.UserId == userId && u.Feature == feature && u.RequestKey == requestKey)
                .Select(u => u.Id).FirstAsync(cancellationToken);
        }
    }

    public async Task SetProposalAsync(string userId, long usageId, int? categoryId,
        int? suggestedAccountId, CancellationToken cancellationToken = default)
    {
        await _db.AiGatewayUsages.Where(u => u.Id == usageId && u.UserId == userId &&
            u.Feature == "voice" && u.ConfirmedAt == null)
            .ExecuteUpdateAsync(s => s.SetProperty(u => u.ProposedCategoryId, categoryId)
                .SetProperty(u => u.SuggestedAccountId, suggestedAccountId), cancellationToken);
    }

    public async Task ConfirmAsync(string userId, long usageId, int transactionId,
        int? categoryId, int? accountId, CancellationToken cancellationToken = default)
    {
        var since = DateTime.UtcNow.AddDays(-1);
        var usage = await _db.AiGatewayUsages.AsNoTracking().FirstOrDefaultAsync(u => u.Id == usageId &&
            u.UserId == userId && u.Feature == "voice" && u.ConfirmedAt == null &&
            u.CreatedAt >= since, cancellationToken);
        if (usage == null) return;
        var wasCorrected = usage.ProposedCategoryId != categoryId ||
            (usage.SuggestedAccountId.HasValue && usage.SuggestedAccountId != accountId);
        var confirmedAt = DateTime.UtcNow;
        await _db.AiGatewayUsages.Where(u => u.Id == usageId && u.UserId == userId &&
            u.Feature == "voice" && u.ConfirmedAt == null && u.CreatedAt >= since)
            .ExecuteUpdateAsync(s => s
                .SetProperty(u => u.ConfirmedTransactionId, transactionId)
                .SetProperty(u => u.ConfirmedCategoryId, categoryId)
                .SetProperty(u => u.WasCorrected, wasCorrected)
                .SetProperty(u => u.ConfirmedAt, confirmedAt)
                .SetProperty(u => u.Status, "confirmed"), cancellationToken);
    }

    public async Task ReconcileConfirmedAsync(string userId, int transactionId,
        int? categoryId, int? accountId, bool deleted = false,
        CancellationToken cancellationToken = default)
    {
        var usages = await _db.AiGatewayUsages.Where(u => u.UserId == userId &&
            u.Feature == "voice" && u.ConfirmedTransactionId == transactionId).ToListAsync(cancellationToken);
        foreach (var usage in usages)
        {
            usage.ConfirmedCategoryId = categoryId;
            usage.WasCorrected = usage.ProposedCategoryId != categoryId ||
                (usage.SuggestedAccountId.HasValue && usage.SuggestedAccountId != accountId);
            if (deleted) usage.Status = "deleted";
        }
        if (usages.Count != 0) await _db.SaveChangesAsync(cancellationToken);
    }

    public async Task<AiGatewayResult?> GenerateAsync(string userId, string feature, string prompt,
        bool requireJson, CancellationToken cancellationToken = default,
        Func<string, bool>? validator = null, string? clientRequestId = null)
    {
        if (string.IsNullOrWhiteSpace(prompt) || prompt.Length > 12000 || feature.Length > 40)
            return null;
        if (string.IsNullOrEmpty(_config["AiGateway:MasterKey"])) return null;
        if (string.Equals(_config["AiGateway:CloudEnabled"], "false", StringComparison.OrdinalIgnoreCase))
            return null;
        if (!await _db.AiGatewaySettings.AsNoTracking()
                .AnyAsync(s => s.Id == 1 && s.CloudEnabled, cancellationToken)) return null;

        var requestKey = ComputeRequestKey(userId, feature, clientRequestId);
        var payloadHash = requestKey == null ? null : ComputePayloadHash(prompt);
        var cacheKey = requestKey == null ? null : $"aigw:res:{userId}:{feature}:{requestKey}";
        if (cacheKey != null && _cache != null && _cache.TryGetValue(cacheKey, out CachedGatewayEntry? cachedEntry) && cachedEntry != null)
        {
            if (cachedEntry.PayloadHash == payloadHash)
                return cachedEntry.Result;
            _logger.LogWarning("AI gateway idempotency key reused with a different payload for feature {Feature}.", feature);
            return null;
        }
        if (requestKey != null && await _db.AiGatewayUsages.AsNoTracking()
                .AnyAsync(u => u.UserId == userId && u.Feature == feature && u.RequestKey == requestKey, cancellationToken))
            return null;

        var planId = await ResolvePlanAsync(userId, cancellationToken);
        var routes = await _db.AiGatewayRoutes.AsNoTracking()
            .Include(r => r.Model).Include(r => r.Credential)
            .Where(r => r.IsEnabled && r.Feature == feature && r.PlanId == planId &&
                        r.Model.IsEnabled && r.Credential.IsEnabled)
            .OrderBy(r => r.Role == "primary" ? 0 : r.Role == "fallback" ? 1 : 2)
            .ThenBy(r => r.Priority).Take(10).ToListAsync(cancellationToken);
        if (requireJson) routes = routes.Where(r => r.Model.SupportsJson).ToList();
        if (routes.Count == 0) return null;

        var routeIds = routes.Select(r => r.Id).ToArray();
        var healthSince = DateTime.UtcNow.AddMinutes(-2);
        var recentAttempts = await _db.AiGatewayAttempts.AsNoTracking()
            .Where(a => routeIds.Contains(a.RouteId) && a.CreatedAt >= healthSince)
            .Select(a => new { a.RouteId, a.Status, a.LatencyMs }).ToListAsync(cancellationToken);
        var health = recentAttempts.GroupBy(a => a.RouteId).ToDictionary(g => g.Key,
            g => new { Failures = g.Count(a => a.Status != "success"),
                Latency = g.Where(a => a.Status == "success").Select(a => a.LatencyMs)
                    .DefaultIfEmpty(12000).Average() });
        routes = routes.OrderBy(r => health.TryGetValue(r.Id, out var h) && h.Failures >= 3 ? 1 : 0)
            .ThenBy(r => r.Role == "primary" ? 0 : r.Role == "fallback" ? 1 : 2)
            .ThenBy(r => r.Priority)
            .ThenBy(r => health.TryGetValue(r.Id, out var h) ? h.Latency : 12000)
            .ToList();

        // One reservation per user request. Provider retries remain separate attempts.
        var now = DateTime.UtcNow;
        var scopes = new List<(string Key, long Limit, long Amount)>
        {
            ($"user-day:{userId}:{feature}:{now:yyyyMMdd}", routes.Min(r => r.UserDailyLimit), 1),
            ($"user-month:{userId}:{feature}:{now:yyyyMM}", routes.Min(r => r.UserMonthlyLimit), 1),
            ($"global-day:{planId}:{now:yyyyMMdd}", routes.Min(r => r.GlobalDailyLimit), 1)
        };
        var usage = new AiGatewayUsage { UserId = userId, Feature = feature, PlanId = planId, RequestKey = requestKey, Status = "pending" };
        // Claim the idempotency slot before reserving quota so concurrent duplicates never double-charge.
        if (requestKey != null)
        {
            _db.AiGatewayUsages.Add(usage);
            try
            {
                await _db.SaveChangesAsync(cancellationToken);
            }
            catch (DbUpdateException)
            {
                _db.ChangeTracker.Clear();
                if (cacheKey != null && _cache != null && _cache.TryGetValue(cacheKey, out CachedGatewayEntry? concurrentEntry) &&
                    concurrentEntry != null && concurrentEntry.PayloadHash == payloadHash)
                    return concurrentEntry.Result;
                return null;
            }
        }
        if (!await ReserveAsync(scopes, cancellationToken))
        {
            if (requestKey != null)
            {
                await _db.AiGatewayUsages.Where(u => u.Id == usage.Id && u.Status == "pending")
                    .ExecuteDeleteAsync(CancellationToken.None);
            }
            return null;
        }
        if (requestKey == null)
        {
            _db.AiGatewayUsages.Add(usage);
            await _db.SaveChangesAsync(cancellationToken);
        }

        foreach (var route in routes)
        {
            if (route.Rpm <= 0 || route.Rpd <= 0 || route.Tpm <= 0) continue;
            // Conservative upper bound for quota/budget reservations.
            var estimate = Math.Max(1, Encoding.UTF8.GetByteCount(prompt));
            var minute = DateTime.UtcNow;
            var budgetMicroUsd = (long)Math.Ceiling(estimate * route.Model.InputUsdPerMillion +
                                                     route.MaxOutputTokens * route.Model.OutputUsdPerMillion);
            var attemptScopes = new List<(string Key, long Limit, long Amount)>();
            var quotaScope = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(
                $"{route.Credential.ProjectId}:{route.Model.ProviderModelId}")));
            if (route.Rpm > 0) attemptScopes.Add(($"project-minute:{quotaScope}:{minute:yyyyMMddHHmm}", route.Rpm, 1));
            if (route.Rpd > 0) attemptScopes.Add(($"project-day:{quotaScope}:{minute:yyyyMMdd}", route.Rpd, 1));
            if (route.Tpm > 0) attemptScopes.Add(($"project-token-minute:{quotaScope}:{minute:yyyyMMddHHmm}", route.Tpm,
                estimate + route.MaxOutputTokens));
            if (route.GlobalDailyBudgetUsd <= 0) continue;
            attemptScopes.Add(($"budget-day:{planId}:{minute:yyyyMMdd}",
                (long)(route.GlobalDailyBudgetUsd * 1_000_000m), Math.Max(1, budgetMicroUsd)));
            if (!await ReserveAsync(attemptScopes, cancellationToken)) continue;

            var attempt = new AiGatewayAttempt
            {
                UsageId = usage.Id, RouteId = route.Id, CredentialId = route.CredentialId,
                ModelId = route.Model.ProviderModelId, ProjectId = route.Credential.ProjectId,
                Status = "pending", CreatedAt = DateTime.UtcNow
            };
            var timer = Stopwatch.StartNew();
            try
            {
                if (!System.Text.RegularExpressions.Regex.IsMatch(route.Model.ProviderModelId, @"^[a-zA-Z0-9._-]{3,100}$"))
                    throw new InvalidOperationException("Invalid provider model identifier");
                using var request = new HttpRequestMessage(HttpMethod.Post,
                    $"https://generativelanguage.googleapis.com/v1beta/models/{route.Model.ProviderModelId}:generateContent");
                request.Headers.Add("x-goog-api-key", DecryptKey(route.Credential.EncryptedKey));
                request.Content = JsonContent.Create(new
                {
                    contents = new[] { new { parts = new[] { new { text = prompt } } } },
                    generationConfig = new
                    {
                        temperature = 0.1,
                        maxOutputTokens = Math.Clamp(route.MaxOutputTokens, 64, 2048),
                        responseMimeType = requireJson ? "application/json" : "text/plain"
                    }
                });
                using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
                timeout.CancelAfter(TimeSpan.FromSeconds(12));
                using var response = await _http.SendAsync(request, timeout.Token);
                if (!response.IsSuccessStatusCode)
                {
                    attempt.Status = "provider-error";
                    attempt.FallbackReason = response.StatusCode == HttpStatusCode.TooManyRequests ? "rate-limit" :
                        (int)response.StatusCode >= 500 ? "provider-unavailable" : "provider-rejected";
                }
                else
                {
                    using var body = JsonDocument.Parse(await response.Content.ReadAsStringAsync(timeout.Token));
                    var root = body.RootElement;
                    if (root.TryGetProperty("usageMetadata", out var tokens))
                    {
                        attempt.InputTokens = ReadInt(tokens, "promptTokenCount");
                        attempt.OutputTokens = ReadInt(tokens, "candidatesTokenCount") + ReadInt(tokens, "thoughtsTokenCount");
                    }
                    attempt.EstimatedCostUsd = (attempt.InputTokens * route.Model.InputUsdPerMillion +
                        attempt.OutputTokens * route.Model.OutputUsdPerMillion) / 1_000_000m;
                    string? output = null;
                    if (root.TryGetProperty("candidates", out var candidates) &&
                        candidates.ValueKind == JsonValueKind.Array && candidates.GetArrayLength() > 0 &&
                        candidates[0].TryGetProperty("content", out var content) &&
                        content.TryGetProperty("parts", out var parts) &&
                        parts.ValueKind == JsonValueKind.Array && parts.GetArrayLength() > 0 &&
                        parts[0].TryGetProperty("text", out var textEl))
                    {
                        output = textEl.GetString();
                    }
                    if (!string.IsNullOrWhiteSpace(output) && (validator == null || validator(output)))
                    {
                        attempt.Status = "success";
                        attempt.LatencyMs = (int)timer.ElapsedMilliseconds;
                        usage.Status = "preview";
                        _db.Entry(usage).State = EntityState.Modified;
                        _db.AiGatewayAttempts.Add(attempt);
                        await _db.SaveChangesAsync(cancellationToken);
                        var gatewayResult = new AiGatewayResult(output, route.Model.ProviderModelId,
                            attempt.InputTokens, attempt.OutputTokens, usage.Id);
                        if (cacheKey != null && _cache != null && payloadHash != null)
                            _cache.Set(cacheKey, new CachedGatewayEntry(gatewayResult, payloadHash), TimeSpan.FromMinutes(5));
                        return gatewayResult;
                    }
                    attempt.Status = "invalid-output";
                    attempt.FallbackReason = string.IsNullOrWhiteSpace(output) ? "empty-response" : "validation-failed";
                }
            }
            catch (Exception ex) when (ex is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
            {
                attempt.Status = "failed";
                attempt.FallbackReason = ex is OperationCanceledException ? "timeout" : "invalid-response";
                _logger.LogWarning("AI provider attempt failed for route {RouteId}: {Reason}", route.Id, attempt.FallbackReason);
            }
            finally
            {
                if (attempt.Status != "success")
                {
                    attempt.LatencyMs = (int)timer.ElapsedMilliseconds;
                    _db.AiGatewayAttempts.Add(attempt);
                    await _db.SaveChangesAsync(CancellationToken.None);
                }
            }
        }
        usage.Status = "failed";
        _db.Entry(usage).State = EntityState.Modified;
        await _db.SaveChangesAsync(cancellationToken);
        return null;
    }

    public sealed record ProviderModelInfo(string Id, string DisplayName, int InputTokenLimit, int OutputTokenLimit,
        decimal? SuggestedInputUsdPerMillion = null, decimal? SuggestedOutputUsdPerMillion = null,
        bool? SuggestedSupportsJson = null);

    private sealed record LiteLlmModelMeta(decimal InputPerM, decimal OutputPerM, bool? SupportsJson);

    private async Task<Dictionary<string, LiteLlmModelMeta>> FetchLiteLlmPricesAsync(
        CancellationToken cancellationToken)
    {
        const string cacheKey = "aigw:litellm:meta";
        if (_cache != null && _cache.TryGetValue(cacheKey, out Dictionary<string, LiteLlmModelMeta>? cached) && cached != null)
            return cached;

        var map = new Dictionary<string, LiteLlmModelMeta>(StringComparer.OrdinalIgnoreCase);
        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Get,
                "https://raw.githubusercontent.com/BerriAI/litellm/main/model_prices_and_context_window.json");
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            timeout.CancelAfter(TimeSpan.FromSeconds(6));
            using var resp = await _http.SendAsync(req, timeout.Token);
            if (!resp.IsSuccessStatusCode) return map;

            using var doc = JsonDocument.Parse(await resp.Content.ReadAsStringAsync(timeout.Token));
            if (doc.RootElement.ValueKind != JsonValueKind.Object) return map;

            foreach (var prop in doc.RootElement.EnumerateObject())
            {
                var v = prop.Value;
                if (v.ValueKind != JsonValueKind.Object) continue;
                if (v.TryGetProperty("input_cost_per_token", out var inEl) && inEl.TryGetDecimal(out var inTok) &&
                    v.TryGetProperty("output_cost_per_token", out var outEl) && outEl.TryGetDecimal(out var outTok))
                {
                    bool? supportsJson = v.TryGetProperty("supports_response_schema", out var jsEl) &&
                        (jsEl.ValueKind == JsonValueKind.True || jsEl.ValueKind == JsonValueKind.False)
                        ? jsEl.GetBoolean()
                        : null;
                    map[prop.Name] = new LiteLlmModelMeta(
                        Math.Round(inTok * 1_000_000m, 6),
                        Math.Round(outTok * 1_000_000m, 6),
                        supportsJson);
                }
            }
            if (_cache != null && map.Count > 0)
                _cache.Set(cacheKey, map, TimeSpan.FromHours(6));
        }
        catch (Exception ex) when (ex is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
        {
            _logger.LogWarning("Could not fetch LiteLLM reference pricing.");
        }
        return map;
    }

    public async Task<IReadOnlyList<ProviderModelInfo>> ListProviderModelsAsync(
        int credentialId, CancellationToken cancellationToken = default)
    {
        var cred = await _db.AiGatewayCredentials.AsNoTracking()
            .FirstOrDefaultAsync(c => c.Id == credentialId && c.IsEnabled, cancellationToken)
            ?? throw new KeyNotFoundException("Credential not found or disabled");

        using var request = new HttpRequestMessage(HttpMethod.Get,
            "https://generativelanguage.googleapis.com/v1beta/models?pageSize=200");
        request.Headers.Add("x-goog-api-key", DecryptKey(cred.EncryptedKey));
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(12));
        using var response = await _http.SendAsync(request, timeout.Token);
        response.EnsureSuccessStatusCode();

        using var body = JsonDocument.Parse(await response.Content.ReadAsStringAsync(timeout.Token));
        if (!body.RootElement.TryGetProperty("models", out var models) || models.ValueKind != JsonValueKind.Array)
            return Array.Empty<ProviderModelInfo>();

        var prices = await FetchLiteLlmPricesAsync(cancellationToken);
        var list = new List<ProviderModelInfo>();
        foreach (var m in models.EnumerateArray())
        {
            if (m.TryGetProperty("supportedGenerationMethods", out var methods) &&
                methods.ValueKind == JsonValueKind.Array &&
                !methods.EnumerateArray().Any(x => string.Equals(x.GetString(), "generateContent", StringComparison.OrdinalIgnoreCase)))
                continue;

            var rawName = m.TryGetProperty("name", out var nameEl) ? nameEl.GetString() : null;
            if (string.IsNullOrWhiteSpace(rawName)) continue;
            var id = rawName.StartsWith("models/", StringComparison.OrdinalIgnoreCase)
                ? rawName["models/".Length..] : rawName;
            // Exclude non-text/non-JSON specialized models (TTS, image/video gen, embeddings, audio).
            if (System.Text.RegularExpressions.Regex.IsMatch(id,
                    @"(tts|imagen|image|veo|embedding|aqa|audio|robotics|computer-use|transcribe|live)",
                    System.Text.RegularExpressions.RegexOptions.IgnoreCase))
                continue;
            var displayName = m.TryGetProperty("displayName", out var dispEl) ? dispEl.GetString() ?? id : id;
            var inputLimit = ReadInt(m, "inputTokenLimit");
            var outputLimit = ReadInt(m, "outputTokenLimit");

            decimal? inPerM = null, outPerM = null;
            bool? supportsJson = null;
            if (prices.TryGetValue(id, out var p) ||
                prices.TryGetValue($"gemini/{id}", out p) ||
                prices.TryGetValue($"vertex_ai/{id}", out p))
            {
                inPerM = p.InputPerM;
                outPerM = p.OutputPerM;
                supportsJson = p.SupportsJson;
            }
            list.Add(new ProviderModelInfo(id, displayName, inputLimit, outputLimit, inPerM, outPerM, supportsJson));
        }
        return list.OrderBy(x => x.Id, StringComparer.OrdinalIgnoreCase).ToList();
    }

    private static int ReadInt(JsonElement data, string name) =>
        data.TryGetProperty(name, out var value) && value.TryGetInt32(out var number) ? number : 0;

    private async Task<string> ResolvePlanAsync(string userId, CancellationToken token)
    {
        if (!int.TryParse(userId, out var id)) return "plan-free";
        var now = DateTime.UtcNow;
        var active = await _db.UserSubscriptions.AsNoTracking()
            .Where(s => s.UserId == id && s.Status == "Active" && s.StartDate <= now && s.EndDate > now)
            .OrderByDescending(s => s.EndDate).Select(s => s.PlanId).FirstOrDefaultAsync(token);
        return active ?? "plan-free";
    }

    private async Task<bool> ReserveAsync(List<(string Key, long Limit, long Amount)> scopes,
        CancellationToken cancellationToken)
    {
        if (scopes.Count == 0) return true;
        var nowTicks = DateTime.UtcNow.Ticks;
        var previousPrune = Interlocked.Read(ref _lastCounterPruneTicks);
        if (nowTicks - previousPrune > TimeSpan.FromDays(1).Ticks &&
            Interlocked.CompareExchange(ref _lastCounterPruneTicks, nowTicks, previousPrune) == previousPrune)
        {
            try
            {
                var cutoff = DateTime.UtcNow.AddDays(-40);
                await _db.AiGatewayQuotaCounters.Where(c => c.LastReservedAt < cutoff)
                    .ExecuteDeleteAsync(cancellationToken);
            }
            catch (Exception ex) when (ex is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
            {
                _logger.LogWarning("Could not prune old AI quota counters.");
            }
        }
        for (var retry = 0; retry < 5; retry++)
        {
            await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.Serializable, cancellationToken);
            try
            {
                foreach (var (key, limit, amount) in scopes)
                {
                    if (limit <= 0 || amount > limit)
                    {
                        await tx.RollbackAsync(cancellationToken);
                        _db.ChangeTracker.Clear();
                        return false;
                    }
                    var updated = await _db.AiGatewayQuotaCounters
                        .Where(c => c.Key == key && c.Used <= limit - amount)
                        .ExecuteUpdateAsync(s => s.SetProperty(c => c.Used, c => c.Used + amount)
                            .SetProperty(c => c.LastReservedAt, DateTime.UtcNow), cancellationToken);
                    if (updated == 1) continue;
                    if (await _db.AiGatewayQuotaCounters.AsNoTracking().AnyAsync(c => c.Key == key, cancellationToken))
                    {
                        await tx.RollbackAsync(cancellationToken);
                        _db.ChangeTracker.Clear();
                        return false;
                    }
                    _db.AiGatewayQuotaCounters.Add(new AiGatewayQuotaCounter
                    { Key = key, Used = amount, LastReservedAt = DateTime.UtcNow });
                    await _db.SaveChangesAsync(cancellationToken);
                }
                await tx.CommitAsync(cancellationToken);
                return true;
            }
            catch (Exception ex) when (ex is DbUpdateException || ex is DbException)
            {
                await tx.RollbackAsync(cancellationToken);
                _db.ChangeTracker.Clear();
                if (retry == 4)
                {
                    _logger.LogWarning(ex, "Quota reservation failed after retries due to concurrency.");
                    return false;
                }
                await Task.Delay(20 * (retry + 1) + Random.Shared.Next(5, 25), cancellationToken);
            }
        }
        return false;
    }
}
