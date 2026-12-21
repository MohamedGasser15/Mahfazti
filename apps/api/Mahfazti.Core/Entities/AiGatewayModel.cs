using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities;

public sealed class AiGatewayModel
{
    public int Id { get; set; }
    [MaxLength(100)] public string ProviderModelId { get; set; } = string.Empty;
    public bool IsEnabled { get; set; } = true;
    public bool SupportsJson { get; set; } = true;
    public decimal InputUsdPerMillion { get; set; }
    public decimal OutputUsdPerMillion { get; set; }
}
