using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities;

public sealed class AiGatewayUsage
{
    public long Id { get; set; }
    [MaxLength(128)] public string UserId { get; set; } = string.Empty;
    [MaxLength(40)] public string Feature { get; set; } = string.Empty;
    [MaxLength(100)] public string PlanId { get; set; } = string.Empty;
    [MaxLength(30)] public string Source { get; set; } = "cloud";
    [MaxLength(30)] public string Status { get; set; } = "pending";
    [MaxLength(64)] public string? RequestKey { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public int? ProposedCategoryId { get; set; }
    public int? SuggestedAccountId { get; set; }
    public int? ConfirmedTransactionId { get; set; }
    public int? ConfirmedCategoryId { get; set; }
    public bool? WasCorrected { get; set; }
    public DateTime? ConfirmedAt { get; set; }
    public List<AiGatewayAttempt> Attempts { get; set; } = [];
}

public sealed class AiGatewayAttempt
{
    public long Id { get; set; }
    public long UsageId { get; set; }
    public AiGatewayUsage Usage { get; set; } = null!;
    public int RouteId { get; set; }
    public int CredentialId { get; set; }
    [MaxLength(100)] public string ModelId { get; set; } = string.Empty;
    [MaxLength(100)] public string ProjectId { get; set; } = string.Empty;
    [MaxLength(40)] public string Status { get; set; } = string.Empty;
    [MaxLength(40)] public string FallbackReason { get; set; } = string.Empty;
    public int InputTokens { get; set; }
    public int OutputTokens { get; set; }
    public int LatencyMs { get; set; }
    public decimal EstimatedCostUsd { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public sealed class AiGatewayQuotaCounter
{
    [Key, MaxLength(220)] public string Key { get; set; } = string.Empty;
    public long Used { get; set; }
    public DateTime LastReservedAt { get; set; } = DateTime.UtcNow;
}
