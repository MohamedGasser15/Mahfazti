namespace Mahfazti.Core.DTOs.Budget
{
    public class UpdateMonthlyBudgetDto
    {
        public decimal MonthlyBudget { get; set; }
        public int? Month { get; set; }
        public int? Year { get; set; }
        public string Scope { get; set; } = "this_month"; // "this_month" | "from_now_on"
        public int? TzOffsetMinutes { get; set; }
    }
}
