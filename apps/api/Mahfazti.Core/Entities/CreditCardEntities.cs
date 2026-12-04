using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class CreditCardStatement
    {
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int AccountId { get; set; }

        [ForeignKey(nameof(AccountId))]
        public virtual Account? Account { get; set; }

        public DateTime CycleStartDate { get; set; }

        public DateTime ClosingDate { get; set; }

        public DateTime DueDate { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal StatementAmount { get; set; }

        [MaxLength(500)]
        public string? Note { get; set; }

        /// <summary>
        /// True when the user marked an opening/historical statement as already paid during card setup.
        /// Keeps statement history without creating fake repayment transactions or showing it as due.
        /// </summary>
        public bool IsMarkedPaid { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        public bool IsDeleted { get; set; } = false;
    }

    public class CreditCardInstallmentPlan
    {
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int AccountId { get; set; }

        [ForeignKey(nameof(AccountId))]
        public virtual Account? Account { get; set; }

        [Required]
        [MaxLength(200)]
        public string Title { get; set; } = string.Empty;

        [Column(TypeName = "decimal(18,2)")]
        public decimal TotalAmount { get; set; }

        public int InstallmentCount { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal MonthlyAmount { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal InterestAmount { get; set; } = 0m;

        public DateTime PurchaseDate { get; set; } = DateTime.UtcNow;

        public DateTime StartDate { get; set; } = DateTime.UtcNow;

        [Required]
        [MaxLength(30)]
        public string Mode { get; set; } = "already_included"; // already_included | add_purchase

        public int? LinkedPurchaseTransactionId { get; set; }

        [ForeignKey(nameof(LinkedPurchaseTransactionId))]
        public virtual WalletTransaction? LinkedPurchaseTransaction { get; set; }

        public int? CategoryId { get; set; }

        [MaxLength(500)]
        public string? Note { get; set; }

        /// <summary>
        /// True when the user marked an opening/historical statement as already paid during card setup.
        /// Keeps statement history without creating fake repayment transactions or showing it as due.
        /// </summary>
        public bool IsMarkedPaid { get; set; } = false;

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        public bool IsDeleted { get; set; } = false;

        public virtual ICollection<CreditCardInstallmentItem> Items { get; set; } = new List<CreditCardInstallmentItem>();
    }

    public class CreditCardInstallmentItem
    {
        public int Id { get; set; }

        public int PlanId { get; set; }

        [ForeignKey(nameof(PlanId))]
        public virtual CreditCardInstallmentPlan? Plan { get; set; }

        public int InstallmentNumber { get; set; }

        public DateTime DueDate { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal Amount { get; set; }

        [Required]
        [MaxLength(20)]
        public string Status { get; set; } = "upcoming"; // upcoming | billed | paid

        public DateTime? PaidDate { get; set; }

        public int? StatementId { get; set; }

        public bool IsDeleted { get; set; } = false;
    }
}
