using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public enum AssetTransactionType
    {
        Valuation = 1,
        Income = 2,
        Expense = 3,
        TopUp = 4,
        Withdraw = 5,
        AddCapital = 6,
        WithdrawCapital = 7,
        Buy = 8,
        Sell = 9
    }

    public class AccountAssetTransaction
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public int AccountId { get; set; }

        [ForeignKey(nameof(AccountId))]
        public virtual Account? Account { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        [Required]
        [MaxLength(30)]
        public string Type { get; set; } = "Valuation"; // Valuation, Income, Expense, TopUp, Withdraw, AddCapital, WithdrawCapital, Buy, Sell

        [Column(TypeName = "decimal(18,2)")]
        public decimal Amount { get; set; } = 0.0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? OldValue { get; set; }

        [Column(TypeName = "decimal(18,6)")]
        public decimal ExchangeRate { get; set; } = 1.0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal? FinancialAccountAmount { get; set; }

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        [MaxLength(10)]
        public string? FinancialAccountCurrency { get; set; }

        public DateTime TransactionDate { get; set; } = DateTime.UtcNow;

        [Required]
        [MaxLength(200)]
        public string Title { get; set; } = string.Empty;

        [MaxLength(1000)]
        public string? Notes { get; set; }

        public int? FinancialAccountId { get; set; }

        [ForeignKey(nameof(FinancialAccountId))]
        public virtual Account? FinancialAccount { get; set; }

        public int? LinkedWalletTransactionId { get; set; }

        [ForeignKey(nameof(LinkedWalletTransactionId))]
        public virtual WalletTransaction? LinkedWalletTransaction { get; set; }

        /// <summary>
        /// Links a capital transfer (AddCapital/WithdrawCapital) with its optional atomic Valuation
        /// transaction (and vice-versa) so they are displayed and deleted consistently.
        /// </summary>
        public int? LinkedAssetTransactionId { get; set; }

        public bool IsInitialFunding { get; set; } = false;

        /// <summary>
        /// True only for legacy Business AddCapital/WithdrawCapital rows created before
        /// paid capital was separated from market valuation.
        /// </summary>
        public bool AdjustsMarketValue { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        public bool IsDeleted { get; set; } = false;
    }
}
