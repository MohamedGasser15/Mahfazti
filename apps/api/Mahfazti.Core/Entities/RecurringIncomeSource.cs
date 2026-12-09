using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    /// <summary>
    /// Independent recurring income source owned by a user (e.g. Salary, Freelance, Rent).
    /// Separate from actual WalletTransaction payouts so expectations never pollute balances.
    /// </summary>
    public class RecurringIncomeSource
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        [Required]
        [MaxLength(150)]
        public string Name { get; set; } = string.Empty;

        public int IconCode { get; set; } = 0;

        [Column(TypeName = "decimal(18,2)")]
        public decimal ExpectedAmount { get; set; }

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        public int? CategoryId { get; set; }

        [ForeignKey(nameof(CategoryId))]
        public virtual Category? Category { get; set; }

        public int DepositAccountId { get; set; }

        [ForeignKey(nameof(DepositAccountId))]
        public virtual Account? DepositAccount { get; set; }

        /// <summary>
        /// weekly | monthly | quarterly | yearly | custom
        /// </summary>
        [Required]
        [MaxLength(30)]
        public string Frequency { get; set; } = "monthly";

        /// <summary>
        /// Used when Frequency == "custom" (e.g. 2).
        /// </summary>
        public int? CustomInterval { get; set; }

        /// <summary>
        /// Used when Frequency == "custom": days | weeks | months | years
        /// </summary>
        [MaxLength(20)]
        public string? CustomUnit { get; set; }

        /// <summary>
        /// Stored as a normalized calendar date (yyyy-MM-dd 00:00:00Z).
        /// </summary>
        public DateTime NextExpectedDate { get; set; }

        /// <summary>
        /// Original day-of-month anchor (1-31) to preserve end-of-month cadence across short months.
        /// </summary>
        public int AnchorDay { get; set; } = 1;

        /// <summary>
        /// manual ("Me" default) | auto ("Auto-add")
        /// </summary>
        [Required]
        [MaxLength(20)]
        public string RecordingMode { get; set; } = "manual";

        [MaxLength(500)]
        public string? Notes { get; set; }

        public bool IsActive { get; set; } = true;

        public bool IsDeleted { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        public virtual ICollection<RecurringIncomePayout> Payouts { get; set; } = new List<RecurringIncomePayout>();
    }
}
