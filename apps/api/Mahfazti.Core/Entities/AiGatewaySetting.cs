using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities;

public sealed class AiGatewaySetting
{
    public const string DefaultCloudflareChatModel = "@cf/meta/llama-3.1-8b-instruct-fp8-fast";
    public const int DefaultCloudflareMaxTokens = 40;

    public int Id { get; set; } = 1;
    public bool CloudEnabled { get; set; }

    public bool CloudflareEnabled { get; set; }

    [MaxLength(100)]
    public string? CloudflareAccountId { get; set; }

    public string? CloudflareEncryptedApiToken { get; set; }

    [MaxLength(150)]
    public string? CloudflareChatModel { get; set; } = DefaultCloudflareChatModel;

    public int? CloudflareMaxTokens { get; set; } = DefaultCloudflareMaxTokens;
}
