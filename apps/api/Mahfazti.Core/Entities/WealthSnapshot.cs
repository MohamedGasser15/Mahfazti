using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class WealthSnapshot
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public DateTime SnapshotDate { get; set; }

        [Required]
        [MaxLength(10)]
        public string BaseCurrency { get; set; } = "EGP";

        [Column(TypeName = "decimal(18,2)")]
        public decimal NetWorth { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal TotalLiquidBalance { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal TotalAssetsValue { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal TotalDebtsAndCredit { get; set; }

        [Required]
        [MaxLength(20)]
        public string ConversionStatus { get; set; } = "complete";

        [MaxLength(500)]
        public string? UnconvertedCurrenciesJson { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
    }
}
