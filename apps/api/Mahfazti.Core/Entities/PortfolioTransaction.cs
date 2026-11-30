using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class PortfolioTransaction
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int PortfolioAccountId { get; set; }

        [ForeignKey(nameof(PortfolioAccountId))]
        public virtual Account? PortfolioAccount { get; set; }

        public int? PositionId { get; set; }

        [ForeignKey(nameof(PositionId))]
        public virtual PortfolioPosition? Position { get; set; }

        [Required]
        [MaxLength(20)]
        public string Type { get; set; } = "Buy"; // TopUp, Withdraw, Buy, Sell, OpeningHolding, Valuation

        [Required]
        [MaxLength(30)]
        public string SettlementMode { get; set; } = "portfolio_cash"; // portfolio_cash, liquid_account, already_owned, opening_cash, valuation_only

        public bool HasHistoricalFxRate { get; set; } = true;

        [Column(TypeName = "decimal(18,8)")]
        public decimal? Quantity { get; set; }

        [Column(TypeName = "decimal(18,6)")]
        public decimal? UnitPrice { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal GrossAmount { get; set; } = 0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal FeeAmount { get; set; } = 0m;

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        public int? FundingAccountId { get; set; }

        [ForeignKey(nameof(FundingAccountId))]
        public virtual Account? FundingAccount { get; set; }

        public bool UsesPortfolioCash { get; set; } = true;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? FundingAccountAmount { get; set; }

        [MaxLength(10)]
        public string? FundingAccountCurrency { get; set; }

        [Column(TypeName = "decimal(18,6)")]
        public decimal ExecutionExchangeRate { get; set; } = 1.0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? RealizedPnL { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal? RealizedPnLInPortfolioCurrency { get; set; }

        /// <summary>
        /// Execution FX rate from transaction/position currency to portfolio currency at the time of sale:
        /// 1 position.Currency = RealizedFxRateToPortfolio * portfolio.Currency.
        /// </summary>
        [Column(TypeName = "decimal(18,6)")]
        public decimal? RealizedFxRateToPortfolio { get; set; }

        public int? WalletTransactionId { get; set; }

        [ForeignKey(nameof(WalletTransactionId))]
        public virtual WalletTransaction? WalletTransaction { get; set; }

        public DateTime TransactionDate { get; set; } = DateTime.UtcNow;

        [MaxLength(300)]
        public string? Note { get; set; }

        public bool IsDeleted { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
    }
}
