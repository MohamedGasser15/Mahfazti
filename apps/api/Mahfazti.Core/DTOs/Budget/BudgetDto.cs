namespace Mahfazti.Core.DTOs.Budget
{
    public class BudgetDto
    {
        public decimal MonthlyBudget { get; set; }
        public bool IsMonthlyBudgetSet { get; set; }
        public decimal CurrentSpending { get; set; }
        public decimal OtherSpending { get; set; }
        public decimal RemainingToSpend { get; set; }
        public int UnbudgetedCategoriesCount { get; set; }
        public decimal UnassignedBudgetAmount { get; set; }
        public string BaseCurrency { get; set; } = "EGP";
        public int Month { get; set; }
        public int Year { get; set; }
        public DateTime PeriodStart { get; set; }
        public DateTime PeriodEnd { get; set; }
        public int BillingCycleStartDay { get; set; } = 1;
        public int? PendingBillingCycleStartDay { get; set; }
        public DateTime? PendingBillingCycleEffectiveFrom { get; set; }
        public bool HasUnconvertedCurrencies { get; set; }
        public List<CategoryBudgetDto> CategoryBudgets { get; set; } = new();
        public List<GroupBudgetDto> GroupBudgets { get; set; } = new();
    }
}
