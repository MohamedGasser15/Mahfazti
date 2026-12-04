using System;
using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities
{
    public class CertificateGoalLink
    {
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int CertificateAccountId { get; set; }

        /// <summary>
        /// Independent SavingsGoal ID (preferred).
        /// </summary>
        public int? SavingsGoalId { get; set; }

        /// <summary>
        /// Legacy savings Account ID (for backward compatibility with pre-existing savings accounts).
        /// </summary>
        public int? GoalAccountId { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
