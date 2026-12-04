using System;
using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities
{
    public class GoldGoalLink
    {
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        public int GoldAccountId { get; set; }

        public int SavingsGoalId { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    }
}
