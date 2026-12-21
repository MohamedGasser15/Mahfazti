using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities;

public sealed class AiGatewayCredential
{
    public int Id { get; set; }
    [MaxLength(100)] public string Name { get; set; } = string.Empty;
    [MaxLength(100)] public string ProjectId { get; set; } = string.Empty;
    [MaxLength(2048)] public string EncryptedKey { get; set; } = string.Empty;
    public bool IsEnabled { get; set; } = true;
    public bool IsPaidVerified { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
