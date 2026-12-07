using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.Entities
{
    public class BudgetBillingCycleRule
    {
        public int Id { get; set; }

        [Required]
        public string UserId { get; set; } = string.Empty;

        /// <summary>
        /// Day of month (1..31) when each budget cycle begins.
        /// 1 represents standard calendar months.
        /// </summary>
        public int StartDay { get; set; } = 1;

        /// <summary>
        /// Local calendar date (date component only) from which this rule takes effect.
        /// </summary>
        public DateTime EffectiveFromDate { get; set; }

        public bool AbsorbPrevious { get; set; }

        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime? UpdatedAt { get; set; }
    }
}
