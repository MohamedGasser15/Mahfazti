using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Infrastructure.Services;

public sealed class CloudflareAiConfigProvider : ICloudflareAiConfigProvider
{
    public const string CacheKey = "cloudflare:ai:runtime-config";
    private static readonly TimeSpan CacheDuration = TimeSpan.FromSeconds(60);

    private readonly ApplicationDbContext _db;
    private readonly AiGatewayService _gateway;
    private readonly IConfiguration _config;
    private readonly IMemoryCache _cache;
    private readonly ILogger<CloudflareAiConfigProvider> _logger;

    public CloudflareAiConfigProvider(
        ApplicationDbContext db,
        AiGatewayService gateway,
        IConfiguration config,
        IMemoryCache cache,
        ILogger<CloudflareAiConfigProvider> logger)
    {
        _db = db;
        _gateway = gateway;
        _config = config;
        _cache = cache;
        _logger = logger;
    }

    public async Task<CloudflareAiRuntimeConfig> GetRuntimeConfigAsync(CancellationToken cancellationToken = default)
    {
        if (_cache.TryGetValue(CacheKey, out CloudflareAiRuntimeConfig? cached) && cached != null)
            return cached;

        var resolved = await ResolveAsync(cancellationToken);
        _cache.Set(CacheKey, resolved, new MemoryCacheEntryOptions
        {
            AbsoluteExpirationRelativeToNow = CacheDuration
        });
        return resolved;
    }

    public void InvalidateCache() => _cache.Remove(CacheKey);

    private async Task<CloudflareAiRuntimeConfig> ResolveAsync(CancellationToken cancellationToken)
    {
        AiGatewaySetting? setting = null;
        try
        {
            setting = await _db.AiGatewaySettings.AsNoTracking()
                .FirstOrDefaultAsync(s => s.Id == 1, cancellationToken);
        }
        catch (Exception ex)
        {
            _logger.LogWarning("Could not load Cloudflare AI settings from database ({ExceptionType}); falling back to environment configuration.", ex.GetType().Name);
        }

        var dbHasCreds = !string.IsNullOrWhiteSpace(setting?.CloudflareAccountId) &&
                         !string.IsNullOrWhiteSpace(setting?.CloudflareEncryptedApiToken);

        if (dbHasCreds)
        {
            var token = string.Empty;
            try
            {
                token = _gateway.DecryptKey(setting!.CloudflareEncryptedApiToken!);
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Could not decrypt Cloudflare API token ({ExceptionType}); disabling Cloudflare matcher.", ex.GetType().Name);
                return new CloudflareAiRuntimeConfig(
                    Enabled: false,
                    AccountId: setting!.CloudflareAccountId!.Trim(),
                    ApiToken: string.Empty,
                    ChatModel: NormalizeModel(setting.CloudflareChatModel),
                    MaxTokens: NormalizeMaxTokens(setting.CloudflareMaxTokens),
                    UsingEnvFallback: false);
            }

            return new CloudflareAiRuntimeConfig(
                Enabled: setting!.CloudflareEnabled,
                AccountId: setting.CloudflareAccountId!.Trim(),
                ApiToken: token,
                ChatModel: NormalizeModel(setting.CloudflareChatModel),
                MaxTokens: NormalizeMaxTokens(setting.CloudflareMaxTokens),
                UsingEnvFallback: false);
        }

        // Seamless fallback to web.config / environment variables when DB is not configured.
        var envEnabled = _config.GetValue<bool>("CloudflareAi:Enabled");
        var envAccountId = _config["CloudflareAi:AccountId"]?.Trim() ?? string.Empty;
        var envApiToken = _config["CloudflareAi:ApiToken"]?.Trim() ?? string.Empty;
        var envModel = _config["CloudflareAi:ChatModel"]?.Trim();
        var envMaxTokens = _config.GetValue<int?>("CloudflareAi:MaxTokens");

        return new CloudflareAiRuntimeConfig(
            Enabled: envEnabled,
            AccountId: envAccountId,
            ApiToken: envApiToken,
            ChatModel: NormalizeModel(envModel),
            MaxTokens: NormalizeMaxTokens(envMaxTokens),
            UsingEnvFallback: true);
    }

    private static string NormalizeModel(string? model) =>
        string.IsNullOrWhiteSpace(model)
            ? AiGatewaySetting.DefaultCloudflareChatModel
            : model.Trim();

    private static int NormalizeMaxTokens(int? maxTokens) =>
        maxTokens is >= 16 and <= 256
            ? maxTokens.Value
            : AiGatewaySetting.DefaultCloudflareMaxTokens;
}
