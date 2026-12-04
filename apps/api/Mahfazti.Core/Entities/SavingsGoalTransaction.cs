using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class SavingsGoalTransaction
    {
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int SavingsGoalId { get; set; }

        [ForeignKey(nameof(SavingsGoalId))]
        public virtual SavingsGoal? SavingsGoal { get; set; }

        /// <summary>
        /// top_up | withdraw | spend | external_initial | adjustment
        /// </summary>
        [Required]
        [MaxLength(30)]
        public string Type { get; set; } = "top_up";

        /// <summary>
        /// Always positive magnitude in the goal's currency.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal Amount { get; set; }

        /// <summary>
        /// Portion of a withdraw/spend deducted from SavingsGoal.ContributedAmount.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal FromNewContributedAmount { get; set; } = 0m;

        /// <summary>
        /// Portion of a withdraw/spend deducted from the linked legacy savings Account.Balance.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal FromLegacyAccountAmount { get; set; } = 0m;

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        /// <summary>
        /// Liquid account ID for top_up (source) or withdraw (destination).
        /// </summary>
        public int? SourceAccountId { get; set; }

        [ForeignKey(nameof(SourceAccountId))]
        public virtual Account? SourceAccount { get; set; }

        /// <summary>
        /// Amount debited from (top_up) or credited to (withdraw) SourceAccountId in SourceCurrency.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal? SourceAmount { get; set; }

        [MaxLength(10)]
        public string? SourceCurrency { get; set; }

        /// <summary>
        /// Exchange rate applied: 1 unit of Goal Currency = ExchangeRate units of SourceCurrency.
        /// </summary>
        [Column(TypeName = "decimal(18,6)")]
        public decimal ExchangeRate { get; set; } = 1.0m;

        public int? CategoryId { get; set; }

        [ForeignKey(nameof(CategoryId))]
        public virtual Category? Category { get; set; }

        public int? WalletTransactionId { get; set; }

        [ForeignKey(nameof(WalletTransactionId))]
        public virtual WalletTransaction? WalletTransaction { get; set; }

        /// <summary>
        /// The second wallet entry when a withdrawal or expense uses both new goal cash
        /// and the balance of a linked legacy savings account.
        /// </summary>
        public int? SecondaryWalletTransactionId { get; set; }

        [ForeignKey(nameof(SecondaryWalletTransactionId))]
        public virtual WalletTransaction? SecondaryWalletTransaction { get; set; }

        public DateTime Date { get; set; } = DateTime.UtcNow;

        [MaxLength(500)]
        public string? Note { get; set; }

        [MaxLength(100)]
        public string? IdempotencyKey { get; set; }

        public bool IsDeleted { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }
    }
}
