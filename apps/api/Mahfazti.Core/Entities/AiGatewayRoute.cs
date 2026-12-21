using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities;

public sealed class AiGatewayRoute
{
    public int Id { get; set; }
    [MaxLength(40)] public string Feature { get; set; } = "voice";
    [MaxLength(100)] public string PlanId { get; set; } = "plan-free";
    [MaxLength(20)] public string Role { get; set; } = "primary";
    public int Priority { get; set; }
    public int CredentialId { get; set; }
    public AiGatewayCredential Credential { get; set; } = null!;
    public int ModelId { get; set; }
    public AiGatewayModel Model { get; set; } = null!;
    public bool IsEnabled { get; set; } = true;
    public int UserDailyLimit { get; set; } = 5;
    public int UserMonthlyLimit { get; set; } = 15;
    public int GlobalDailyLimit { get; set; } = 1000;
    public decimal GlobalDailyBudgetUsd { get; set; } = 0;
    public int Rpm { get; set; } = 0;
    public int Rpd { get; set; } = 0;
    public int Tpm { get; set; } = 0;
    public int MaxOutputTokens { get; set; } = 256;
}
