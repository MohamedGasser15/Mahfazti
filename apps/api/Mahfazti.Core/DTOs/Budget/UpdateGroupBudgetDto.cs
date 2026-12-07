namespace Mahfazti.Core.DTOs.Budget
{
    public class UpdateGroupBudgetDto
    {
        public string GroupId { get; set; } = string.Empty;
        public decimal Budget { get; set; }
        public int? Month { get; set; }
        public int? Year { get; set; }
        public string Scope { get; set; } = "this_month"; // "this_month" | "from_now_on"
        public int? TzOffsetMinutes { get; set; }
    }
}
