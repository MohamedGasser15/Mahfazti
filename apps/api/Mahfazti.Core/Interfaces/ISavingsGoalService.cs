using System.Collections.Generic;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Goals;

namespace Mahfazti.Core.Interfaces
{
    public interface ISavingsGoalService
    {
        Task EnsureLegacySavingsGoalsSyncedAsync(string userId);
        Task<List<SavingsGoalDto>> GetGoalsAsync(string userId);
        Task<SavingsGoalDto> GetGoalByIdAsync(string userId, int goalId);
        Task<SavingsGoalDto> CreateGoalAsync(string userId, CreateSavingsGoalDto dto);
        Task<SavingsGoalDto> UpdateGoalAsync(string userId, int goalId, UpdateSavingsGoalDto dto);
        Task<SavingsGoalDto> AddContributionAsync(string userId, int goalId, AddGoalContributionDto dto);
        Task<List<SavingsGoalTransactionDto>> GetGoalTransactionsAsync(string userId, int goalId);
        Task<SavingsGoalDto> TopUpGoalAsync(string userId, int goalId, TopUpGoalDto dto);
        Task<SavingsGoalDto> WithdrawFromGoalAsync(string userId, int goalId, WithdrawGoalDto dto);
        Task<SavingsGoalDto> SpendFromGoalAsync(string userId, int goalId, SpendGoalDto dto);
        Task<SavingsGoalDto> ReverseGoalTransactionAsync(string userId, int goalId, int transactionId);
        Task<SavingsGoalDto> LinkGoldToGoalAsync(string userId, int goalId, int goldAccountId);
        Task<SavingsGoalDto> UnlinkGoldFromGoalAsync(string userId, int goalId, int goldAccountId);
        Task<bool> DeleteGoalAsync(string userId, int goalId, int? destinationAccountId = null, decimal? exchangeRate = null);
    }
}
