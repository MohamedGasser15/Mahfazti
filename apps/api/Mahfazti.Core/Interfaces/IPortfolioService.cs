using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;

namespace Mahfazti.Core.Interfaces
{
    public interface IPortfolioService
    {
        Task<PortfolioSummaryDto> CreatePortfolioAsync(string userId, CreatePortfolioRequest request, CancellationToken ct = default);
        Task<List<PortfolioSummaryDto>> GetPortfoliosAsync(string userId, CancellationToken ct = default);
        Task<PortfolioDetailsDto> GetPortfolioDetailsAsync(string userId, int portfolioAccountId, bool refreshLiveQuotes = false, CancellationToken ct = default);
        Task<PortfolioTransactionDto> TopUpCashAsync(string userId, int portfolioAccountId, PortfolioCashTransferRequest request, CancellationToken ct = default);
        Task<PortfolioTransactionDto> WithdrawCashAsync(string userId, int portfolioAccountId, PortfolioCashTransferRequest request, CancellationToken ct = default);
        Task<PortfolioTransactionDto> BuyPositionAsync(string userId, int portfolioAccountId, PortfolioTradeRequest request, CancellationToken ct = default);
        Task<PortfolioTransactionDto> SellPositionAsync(string userId, int portfolioAccountId, PortfolioTradeRequest request, CancellationToken ct = default);
        Task<PortfolioTransactionDto> UpdateTransactionAsync(string userId, int portfolioAccountId, int transactionId, UpdatePortfolioTransactionRequest request, CancellationToken ct = default);
        Task DeleteTransactionAsync(string userId, int portfolioAccountId, int transactionId, CancellationToken ct = default);
        Task<PortfolioPositionDto> UpdatePositionValuationAsync(string userId, int portfolioAccountId, int positionId, UpdatePositionValuationRequest request, CancellationToken ct = default);
        Task<PortfolioPositionDto> ConfirmPositionQuantityAsync(string userId, int portfolioAccountId, int positionId, ConfirmPositionQuantityRequest request, CancellationToken ct = default);
        Task<PortfolioSummaryDto> CloseOrArchivePortfolioAsync(string userId, int portfolioAccountId, ClosePortfolioRequest request, CancellationToken ct = default);
        Task<List<MarketPricePointDto>> GetPositionHistoryAsync(string userId, int portfolioAccountId, int positionId, int days = 30, CancellationToken ct = default);
        Task<PortfolioMigrationResultDto> MigrateLegacyStocksCryptoAsync(string userId, CancellationToken ct = default);
        Task<PortfolioMigrationResultDto> BackfillPortfolioRealizedPnLAsync(string? userId = null, CancellationToken ct = default);
    }
}
