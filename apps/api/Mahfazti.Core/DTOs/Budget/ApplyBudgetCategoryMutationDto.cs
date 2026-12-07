namespace Mahfazti.Core.DTOs.Budget
{
    public class ApplyBudgetCategoryMutationDto
    {
        public int? CategoryId { get; set; }
        public string? NameAr { get; set; }
        public string? NameEn { get; set; }
        public bool ChangeGroup { get; set; }
        public string? GroupId { get; set; }
        public decimal? CategoryBudget { get; set; }
        public string? GroupBudgetGroupId { get; set; }
        public decimal? GroupBudget { get; set; }
        public int? Month { get; set; }
        public int? Year { get; set; }
        public string Scope { get; set; } = "this_month";
        public int? TzOffsetMinutes { get; set; }
    }
}
