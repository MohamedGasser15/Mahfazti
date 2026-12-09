using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    /// <summary>
    /// Records an actual payout received for a RecurringIncomeSource, linked 1:1 to a WalletTransaction.
    /// Unique index on (RecurringIncomeSourceId, ScheduledDate) prevents duplicate auto-payouts.
    /// </summary>
    public class RecurringIncomePayout
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int RecurringIncomeSourceId { get; set; }

        [ForeignKey(nameof(RecurringIncomeSourceId))]
        public virtual RecurringIncomeSource? RecurringIncomeSource { get; set; }

        /// <summary>
        /// Normalized calendar date of the scheduled occurrence (yyyy-MM-dd 00:00:00Z).
        /// </summary>
        public DateTime ScheduledDate { get; set; }

        /// <summary>
        /// Actual calendar date when the payment was recorded.
        /// </summary>
        public DateTime RecordedDate { get; set; }

        /// <summary>
        /// Amount in the source's currency.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal SourceAmount { get; set; }

        /// <summary>
        /// Amount actually credited to DepositAccount in DepositAccount's currency.
        /// </summary>
        [Column(TypeName = "decimal(18,2)")]
        public decimal CreditedAmount { get; set; }

        [Column(TypeName = "decimal(18,6)")]
        public decimal ExchangeRate { get; set; } = 1.0m;

        public int WalletTransactionId { get; set; }

        [ForeignKey(nameof(WalletTransactionId))]
        public virtual WalletTransaction? WalletTransaction { get; set; }

        /// <summary>
        /// manual | auto
        /// </summary>
        [Required]
        [MaxLength(20)]
        public string RecordingType { get; set; } = "manual";

        public bool IsDeleted { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
