using System;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;

namespace Mahfazti.Core.Interfaces
{
    public interface IRecurringIncomeService
    {
        Task<RecurringIncomeOverviewDto> GetOverviewAsync(string userId, int? accountId = null, int? month = null, int? year = null);
        Task<RecurringIncomeSourceDto> CreateSourceAsync(string userId, CreateRecurringIncomeDto dto);
        Task<RecurringIncomeSourceDto> UpdateSourceAsync(string userId, int id, UpdateRecurringIncomeDto dto);
        Task<RecurringIncomeSourceDto> ToggleStatusAsync(string userId, int id, bool isActive);
        Task DeleteSourceAsync(string userId, int id, bool deletePastTransactions = false);
        Task<RecurringIncomePayoutDto> RecordPaymentAsync(string userId, int id, RecordRecurringIncomePaymentDto dto);
        Task<int> ProcessDueAutoPayoutsAsync(DateTime utcNow);
    }
}
