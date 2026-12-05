using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    /// <summary>
    /// Represents any financial account, wallet, card, cash container, or asset owned by the user.
    /// Types: bank, credit_card, cash, ewallet, savings, investment, gold, silver, certificate.
    /// </summary>
    public class Account
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        [MaxLength(60)]
        public string? InstitutionId { get; set; }

        [ForeignKey(nameof(InstitutionId))]
        public virtual FinancialInstitution? Institution { get; set; }

        [Required]
        [MaxLength(120)]
        public string Name { get; set; } = string.Empty;

        [Required]
        [MaxLength(40)]
        public string Type { get; set; } = "cash"; // bank, credit_card, cash, ewallet, savings, investment, gold, silver, certificate

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        [Column(TypeName = "decimal(18,2)")]
        public decimal Balance { get; set; } = 0.0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal InitialBalance { get; set; } = 0.0m;

        [MaxLength(50)]
        public string? AccountNumber { get; set; }

        public int IconCode { get; set; } = 0;

        public bool IsMain { get; set; } = false;

        public bool ExcludeFromTotal { get; set; } = false;

        // SMS & Notification tracking
        [MaxLength(30)]
        public string? NotificationMethod { get; set; } // sms, notification

        public string? CardNumbersJson { get; set; } // JSON array of card digits

        public bool ReceiveAtmWithdrawals { get; set; } = false;

        // Credit Cards specific
        [Column(TypeName = "decimal(18,2)")]
        public decimal? CreditLimit { get; set; }

        public int? BillingDay { get; set; }

        public int? DueDay { get; set; }

        [Column(TypeName = "decimal(5,2)")]
        public decimal? MinPaymentPercentage { get; set; }

        public bool CreditBalanceConfirmed { get; set; } = true;

        public int? DefaultPaymentAccountId { get; set; }

        // E-Wallets specific
        [MaxLength(60)]
        public string? EWalletProvider { get; set; }

        public bool AutoAddInstapayFee { get; set; } = false;

        // Metals (Gold / Silver) specific
        [MaxLength(20)]
        public string? MetalKarat { get; set; } // 24, 21, 18

        [Column(TypeName = "decimal(18,3)")]
        public decimal? MetalWeightGrams { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal? MetalPurchasePricePerGram { get; set; }

        public DateTime? MetalPurchaseDate { get; set; }

        public bool AutoUpdateMetalPrice { get; set; } = true;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? ManualSellingPricePerGram { get; set; }

        public bool UseManualSellingPrice { get; set; } = false;

        // Investments & Assets specific
        [MaxLength(40)]
        public string? PropertyCategory { get; set; } // fund, apartment, car, business, stocksCrypto, somethingElse

        [MaxLength(40)]
        public string? InvestmentPlatform { get; set; } // egx, us_stocks, crypto, other

        [Column(TypeName = "decimal(18,2)")]
        public decimal? TotalInvestedAmount { get; set; }

        /// <summary>
        /// Net capital transferred into (+) or out of (-) this asset since the last manual valuation.
        /// Included in Net Worth so pure capital transfers neither create nor hide value while
        /// Account.Balance remains the explicit market valuation. Reset to 0 upon Valuation.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal PendingCapitalAdjustment { get; set; } = 0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? PurchasePrice { get; set; }

        public bool HasExplicitPurchasePrice { get; set; } = false;

        public DateTime? PurchaseDate { get; set; }

        public DateTime? LastValuationDate { get; set; }

        [Column(TypeName = "decimal(5,2)")]
        public decimal? AnnualYieldRate { get; set; }

        public bool AutoEstimateValue { get; set; } = false;

        [Column(TypeName = "decimal(5,2)")]
        public decimal? EstimateRateYearly { get; set; }

        [MaxLength(4)]
        public string? EstimateDirection { get; set; }

        [MaxLength(12)]
        public string? ReminderFrequency { get; set; }

        public DateTime? AssetReminderConfiguredAt { get; set; }

        public DateTime? LastAssetReminderSentAt { get; set; }

        // Savings / Goals specific
        [Column(TypeName = "decimal(18,2)")]
        public decimal? TargetSavingsGoal { get; set; }

        // Bank Certificates & Deposits specific
        [MaxLength(20)]
        public string? CertificatePayoutFrequency { get; set; } // weekly, monthly, quarterly, semi_annual, annual

        public int? CertificateDepositAccountId { get; set; }

        public bool CertificateAutoAddIncome { get; set; } = false;

        public bool CertificateSubscriptionActive { get; set; } = false;

        public DateTime? CertificateNextPayoutDate { get; set; }

        public DateTime? CertificateMaturityDate { get; set; }

        public bool CertificateMaturityAcknowledged { get; set; } = false;

        [MaxLength(500)]
        public string? Note { get; set; }

        [Required]
        [MaxLength(20)]
        public string Status { get; set; } = "active"; // active, sold, removed

        public DateTime? ArchivedAt { get; set; }

        public DateTime? SoldDate { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal? SoldPrice { get; set; }

        public bool IsDeleted { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        // Navigation Collections
        public virtual ICollection<WalletTransaction> Transactions { get; set; } = new List<WalletTransaction>();
        public virtual ICollection<WalletTransaction> TransfersIn { get; set; } = new List<WalletTransaction>();
        public virtual ICollection<UserRecurringBill> RecurringBills { get; set; } = new List<UserRecurringBill>();
        public virtual ICollection<AccountMetalTransaction> MetalTransactions { get; set; } = new List<AccountMetalTransaction>();
        public virtual ICollection<AccountAssetTransaction> AssetTransactions { get; set; } = new List<AccountAssetTransaction>();
    }
}
