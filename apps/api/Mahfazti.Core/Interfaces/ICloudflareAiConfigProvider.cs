namespace Mahfazti.Core.Interfaces;

public sealed record CloudflareAiRuntimeConfig(
    bool Enabled,
    string AccountId,
    string ApiToken,
    string ChatModel,
    int MaxTokens,
    bool UsingEnvFallback);

public interface ICloudflareAiConfigProvider
{
    Task<CloudflareAiRuntimeConfig> GetRuntimeConfigAsync(CancellationToken cancellationToken = default);
    void InvalidateCache();
}
