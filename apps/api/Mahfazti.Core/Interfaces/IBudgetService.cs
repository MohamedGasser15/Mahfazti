using Mahfazti.Core.DTOs.Budget;
using Mahfazti.Core.Entities;

namespace Mahfazti.Core.Interfaces
{
    public interface IBudgetService
    {
        Task<BudgetDto> GetBudgetAsync(
            string userId,
            int? month = null,
            int? year = null,
            int? tzOffsetMinutes = null);

        Task UpdateMonthlyBudgetAsync(
            string userId,
            decimal monthlyBudget,
            int? month = null,
            int? year = null,
            string scope = "this_month",
            int? tzOffsetMinutes = null);

        Task UpdateCategoryBudgetAsync(
            string userId,
            int categoryId,
            decimal budgetAmount,
            int? month = null,
            int? year = null,
            string scope = "this_month",
            int? tzOffsetMinutes = null);

        Task UpdateGroupBudgetAsync(
            string userId,
            string groupId,
            decimal budgetAmount,
            int? month = null,
            int? year = null,
            string scope = "this_month",
            int? tzOffsetMinutes = null);

        Task<BillingCyclePreviewDto> GetBillingCyclePreviewAsync(
            string userId,
            int startDay = 1,
            int? tzOffsetMinutes = null);

        Task<BillingCyclePreviewDto> UpdateBillingCycleAsync(
            string userId,
            int startDay,
            bool startNow,
            int? tzOffsetMinutes = null);

        Task<UserBudget?> GetUserBudgetAsync(string userId, int month, int year);
    }
}
