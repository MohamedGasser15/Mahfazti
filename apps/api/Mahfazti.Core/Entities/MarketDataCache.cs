using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class MarketQuoteCache
    {
        public int Id { get; set; }

        [Required]
        [MaxLength(200)]
        public string CacheKey { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Provider { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Market { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Symbol { get; set; } = string.Empty;

        [MaxLength(120)]
        public string? ExternalId { get; set; }

        [Required]
        [MaxLength(16)]
        public string Currency { get; set; } = "USD";

        [Column(TypeName = "decimal(18,8)")]
        public decimal Price { get; set; }

        [Required]
        [MaxLength(32)]
        public string PriceStatus { get; set; } = "live";

        [Required]
        [MaxLength(64)]
        public string PriceSource { get; set; } = string.Empty;

        public DateTime? PriceUpdatedAtUtc { get; set; }
        public DateTime FetchedAtUtc { get; set; }
        public bool HistoricalSupported { get; set; }

        [MaxLength(300)]
        public string? Note { get; set; }
    }

    public class MarketHistoryPointCache
    {
        public int Id { get; set; }

        [Required]
        [MaxLength(200)]
        public string SeriesKey { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Provider { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Market { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Symbol { get; set; } = string.Empty;

        [Required]
        [MaxLength(16)]
        public string Currency { get; set; } = "USD";

        public DateTime PointDateUtc { get; set; }
        public DateTime TimestampUtc { get; set; }

        [Column(TypeName = "decimal(18,8)")]
        public decimal Price { get; set; }

        [Required]
        [MaxLength(64)]
        public string Source { get; set; } = string.Empty;

        public DateTime FetchedAtUtc { get; set; }
    }

    public class MarketSearchCache
    {
        public int Id { get; set; }

        [Required]
        [MaxLength(240)]
        public string CacheKey { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Provider { get; set; } = string.Empty;

        [Required]
        public string PayloadJson { get; set; } = "[]";

        public DateTime FetchedAtUtc { get; set; }
    }

    public class MarketProviderQuotaState
    {
        public int Id { get; set; }

        [Required]
        [MaxLength(40)]
        public string Provider { get; set; } = string.Empty;

        public DateTime WindowDateUtc { get; set; }
        public int DayUsed { get; set; }

        [Required]
        [MaxLength(10)]
        public string MonthBucket { get; set; } = string.Empty;

        public int MonthUsed { get; set; }
        public DateTime MinuteWindowStartUtc { get; set; }
        public int MinuteUsed { get; set; }
        public DateTime? RetryAfterUntilUtc { get; set; }
        public DateTime UpdatedAtUtc { get; set; }
    }
}
