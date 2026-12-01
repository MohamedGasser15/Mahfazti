using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;

namespace Mahfazti.Core.Interfaces
{
    public interface IMarketDataService
    {
        Task<List<MarketAssetSearchItemDto>> SearchAssetsAsync(
            string query,
            string? assetClass = null,
            string currency = "USD",
            CancellationToken ct = default);

        Task<MarketQuoteDto> GetQuoteAsync(
            string symbol,
            string market,
            string currency,
            string? externalId = null,
            CancellationToken ct = default);

        Task<List<MarketPricePointDto>> GetHistoryAsync(
            string symbol,
            string market,
            string currency,
            string? externalId = null,
            int days = 30,
            CancellationToken ct = default);
    }
}
