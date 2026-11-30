using System.Collections.Generic;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.CreditCards;

namespace Mahfazti.Core.Interfaces
{
    public interface ICreditCardService
    {
        Task<CreditCardDetailsDto> GetCreditCardDetailsAsync(string userId, int accountId);
        Task<CreditCardStatementDto> AddStatementBillAsync(string userId, int accountId, AddCreditCardStatementDto dto);
        Task<CreditCardInstallmentPlanDto> TrackInstallmentAsync(string userId, int accountId, TrackInstallmentDto dto);
        Task<CreditCardInstallmentPlanDto> UpdateInstallmentAsync(string userId, int accountId, int planId, UpdateInstallmentDto dto);
        Task<bool> DeleteInstallmentAsync(string userId, int accountId, int planId);
        Task<PayCreditCardResultDto> PayCardAsync(string userId, int accountId, PayCreditCardDto dto);
        Task<CreditCardDetailsDto> UpdateAvailableCreditAsync(string userId, int accountId, UpdateAvailableCreditDto dto);
        Task<CreditCardDetailsDto> SplitExistingBalanceAsync(string userId, int accountId, SplitExistingCreditBalanceDto dto);
        Task<CreditCardDetailsDto> SetDefaultPaymentAccountAsync(string userId, int accountId, SetDefaultPaymentAccountDto dto);
        Task<List<CreditCardUpcomingItemDto>> GetUpcomingCreditCardItemsAsync(string userId);
    }
}
