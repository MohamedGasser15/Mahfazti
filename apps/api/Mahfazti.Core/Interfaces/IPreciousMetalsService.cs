using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Accounts;

namespace Mahfazti.Core.Interfaces
{
    public interface IPreciousMetalsService
    {
        Task<MetalPriceQuotesDto> GetLiveMetalQuotesAsync(string targetCurrency = "EGP");
        Task<decimal> GetMetalPricePerGramAsync(string metalType, string karat, string targetCurrency = "EGP");
        Task<decimal?> GetExchangeRateAsync(string fromCurrency, string toCurrency);
        void ResetCacheForTesting();
        void SimulateProcessRestart();
    }
}
