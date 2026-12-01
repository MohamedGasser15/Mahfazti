using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class DailyExchangeRateHistory
    {
        [Key]
        public int Id { get; set; }

        [Required]
        [MaxLength(10)]
        public string CurrencyCode { get; set; } = string.Empty;

        [Column(TypeName = "decimal(18,6)")]
        public decimal ExchangeRateToEgp { get; set; }

        public DateTime RateDate { get; set; }

        [MaxLength(40)]
        public string Source { get; set; } = "sync";

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
