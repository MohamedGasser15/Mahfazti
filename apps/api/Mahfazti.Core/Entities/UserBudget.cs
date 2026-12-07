

namespace Mahfazti.Core.Entities
{
    public class UserBudget
    {
        public int Id { get; set; }
        public string UserId { get; set; } = string.Empty;
        public decimal MonthlyBudget { get; set; }
        public bool IsMonthlyBudgetSet { get; set; }
        public string Scope { get; set; } = "this_month"; // "this_month" | "from_now_on"
        public int Month { get; set; }
        public int Year { get; set; }
        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime? UpdatedAt { get; set; }
    }
}
