using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public enum MetalTransactionType
    {
        Buy = 1,
        Sell = 2,
        Disposal = 3 // Gift, inheritance out, or given away without proceeds
    }

    public class AccountMetalTransaction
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
        [MaxLength(20)]
        public string Type { get; set; } = "Buy"; // Buy, Sell, Disposal

        [Required]
        [MaxLength(20)]
        public string Karat { get; set; } = "21"; // 24, 22, 21, 18 or 999, 925, 900, 800

        [Column(TypeName = "decimal(18,3)")]
        public decimal WeightGrams { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal PricePerGram { get; set; } = 0.0m;

        [Column(TypeName = "decimal(18,2)")]
        public decimal TotalAmount { get; set; } = 0.0m; // Actual amount paid (buy) or received (sell)

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        [Column(TypeName = "decimal(18,4)")]
        public decimal ExchangeRateToAccountCurrency { get; set; } = 1.0m;

        /// <summary>
        /// Optional financial account that funded the purchase or received the sale proceeds.
        /// Null means "Not from an account" / "Given away - no money came in".
        /// </summary>
        public int? FinancialAccountId { get; set; }

        [ForeignKey(nameof(FinancialAccountId))]
        public virtual Account? FinancialAccount { get; set; }

        /// <summary>
        /// Linked wallet transaction in the financial account ledger if money moved.
        /// </summary>
        public int? LinkedWalletTransactionId { get; set; }

        [ForeignKey(nameof(LinkedWalletTransactionId))]
        public virtual WalletTransaction? LinkedWalletTransaction { get; set; }

        public DateTime TransactionDate { get; set; } = DateTime.UtcNow;

        [MaxLength(500)]
        public string? Notes { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        public bool IsDeleted { get; set; } = false;
    }
}
