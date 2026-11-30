using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    /// <summary>
    /// Represents a single periodic income payout (auto-added or manually recorded)
    /// for a bank certificate or deposit account.
    /// </summary>
    public class CertificatePayout
    {
        [Key]
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int CertificateAccountId { get; set; }

        [ForeignKey(nameof(CertificateAccountId))]
        public virtual Account? CertificateAccount { get; set; }

        public int DepositAccountId { get; set; }

        [ForeignKey(nameof(DepositAccountId))]
        public virtual Account? DepositAccount { get; set; }

        /// <summary>
        /// Normalized scheduled cycle date (UTC date) used to enforce idempotency.
        /// </summary>
        public DateTime ScheduledDate { get; set; }

        public DateTime PaidDate { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal Amount { get; set; }

        [Column(TypeName = "decimal(18,2)")]
        public decimal DepositedAmount { get; set; }

        [Column(TypeName = "decimal(18,6)")]
        public decimal ExchangeRate { get; set; } = 1.0m;

        [Required]
        [MaxLength(20)]
        public string Source { get; set; } = "manual"; // auto | manual

        public int? WalletTransactionId { get; set; }

        [ForeignKey(nameof(WalletTransactionId))]
        public virtual WalletTransaction? WalletTransaction { get; set; }

        [MaxLength(500)]
        public string? Note { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

        public DateTime? UpdatedAt { get; set; }

        public bool IsDeleted { get; set; } = false;
    }
}
