using System.Collections.Generic;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Accounts;

namespace Mahfazti.Core.Interfaces
{
    public interface IAccountService
    {
        Task<List<AccountDto>> GetAccountsAsync(string userId, bool includeArchived = false);
        Task<AccountDto> EnsureDefaultAccountAsync(string userId, string currency = "EGP", string? preferredLanguage = null);
        Task<AccountDto?> GetAccountByIdAsync(int id, string userId);
        Task<AccountDto> CreateAccountAsync(string userId, CreateAccountDto dto);
        Task<AccountDto?> UpdateAccountAsync(int id, string userId, UpdateAccountDto dto);
        Task<bool> DeleteAccountAsync(int id, string userId);
        Task<TotalWealthSummaryDto> GetTotalWealthSummaryAsync(string userId);
        Task<WealthHistoryDto> GetWealthHistoryAsync(string userId, string range = "1M");
        Task<MetalAccountDetailsDto?> GetMetalAccountDetailsAsync(int accountId, string userId);
        Task<List<MetalValuationPointDto>?> GetMetalValuationHistoryAsync(int accountId, string userId, string range);
        Task<decimal?> GetHistoricalMetalPricePerGramAsync(string metalType, string karat, string currency, System.DateTime date);
        Task<MetalTransactionDto> AddMetalTransactionAsync(int accountId, string userId, CreateMetalTransactionDto dto);
        Task<bool> DeleteMetalTransactionAsync(int accountId, int transactionId, string userId);
        Task<AccountDto?> UpdateMetalSettingsAsync(int accountId, string userId, UpdateMetalSettingsDto dto);
        Task<MetalPriceQuotesDto> GetLiveMetalQuotesAsync(string currency);
        Task<decimal?> GetExchangeRateAsync(string fromCurrency, string toCurrency);
        Task<AssetAccountDetailsDto?> GetAssetAccountDetailsAsync(int accountId, string userId);
        Task<AssetTransactionDto> AddAssetTransactionAsync(int accountId, string userId, CreateAssetTransactionDto dto);
        Task<bool> DeleteAssetTransactionAsync(int accountId, int transactionId, string userId);
        Task<bool> DeleteAssetWithOptionAsync(int accountId, string userId, DeleteAssetRequestDto dto);
    }
}
