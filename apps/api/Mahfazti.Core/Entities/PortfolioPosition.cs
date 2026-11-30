using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class PortfolioPosition
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int PortfolioAccountId { get; set; }

        [ForeignKey(nameof(PortfolioAccountId))]
        public virtual Account? PortfolioAccount { get; set; }

        [Required]
        [MaxLength(40)]
        public string Symbol { get; set; } = string.Empty;

        [Required]
        [MaxLength(120)]
        public string Name { get; set; } = string.Empty;

        [MaxLength(80)]
        public string? ExternalId { get; set; } // e.g., coingecko id "bitcoin"

        [Required]
        [MaxLength(20)]
        public string AssetClass { get; set; } = "stock"; // stock, etf, crypto

        [Required]
        [MaxLength(20)]
        public string Market { get; set; } = "EGX"; // EGX, US, CRYPTO, OTHER

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        [Column(TypeName = "decimal(18,8)")]
        public decimal Quantity { get; set; } = 0m;

        public bool IsQuantityEstimated { get; set; } = false;

        public bool IsQuantityUnknown { get; set; } = false;

        public bool IsQuantityConfirmed { get; set; } = true;

        [Column(TypeName = "decimal(18,6)")]
        public decimal? AverageCostPerUnit { get; set; }

        public bool HasKnownCostBasis { get; set; } = false;

        [Column(TypeName = "decimal(18,6)")]
        public decimal? CurrentPrice { get; set; }

        public DateTime? MarketPriceUpdatedAt { get; set; }
        public DateTime? MarketPriceFetchedAtUtc { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal? ManualMarketValue { get; set; }

        [Column(TypeName = "decimal(18,6)")]
        public decimal? ManualUnitPrice { get; set; }

        public DateTime? ManualValuationUpdatedAt { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal? UserReportedChange { get; set; }

        [Required]
        [MaxLength(20)]
        public string PriceStatus { get; set; } = "unavailable"; // live, last_close, cached, manual, unavailable

        [MaxLength(40)]
        public string? PriceSource { get; set; }

        public DateTime? PriceUpdatedAt { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal RealizedPnL { get; set; } = 0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? RealizedPnLInPortfolioCurrency { get; set; } = 0m;

        public bool HasCompleteRealizedPnLConversion { get; set; } = true;

        public bool HasUnknownCostRealizedPnL { get; set; } = false;

        public bool IsDeleted { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

        public virtual ICollection<PortfolioTransaction> Transactions { get; set; } = new List<PortfolioTransaction>();
    }
}
