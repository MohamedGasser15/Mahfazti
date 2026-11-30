using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Mahfazti.Api.Controllers
{
    [ApiController]
    [Route("api/portfolios")]
    [Authorize]
    public class PortfoliosController : ControllerBase
    {
        private readonly IPortfolioService _portfolioService;
        private readonly IMarketDataService _marketDataService;

        public PortfoliosController(
            IPortfolioService portfolioService,
            IMarketDataService marketDataService)
        {
            _portfolioService = portfolioService;
            _marketDataService = marketDataService;
        }

        private string GetUserId() =>
            User.FindFirstValue(ClaimTypes.NameIdentifier) ?? string.Empty;

        [HttpGet("market/search")]
        public async Task<IActionResult> SearchMarket(
            [FromQuery] string? query,
            [FromQuery] string? assetClass,
            [FromQuery] string currency = "USD",
            CancellationToken ct = default)
        {
            var data = await _marketDataService.SearchAssetsAsync(query ?? string.Empty, assetClass, currency, ct);
            return Ok(new { success = true, data });
        }

        [HttpGet("market/quote")]
        public async Task<IActionResult> GetQuote(
            [FromQuery] string symbol,
            [FromQuery] string market = "CRYPTO",
            [FromQuery] string currency = "USD",
            [FromQuery] string? externalId = null,
            CancellationToken ct = default)
        {
            var data = await _marketDataService.GetQuoteAsync(symbol, market, currency, externalId, ct);
            return Ok(new { success = true, data });
        }

        [HttpGet]
        public async Task<IActionResult> GetAll(CancellationToken ct = default)
        {
            var data = await _portfolioService.GetPortfoliosAsync(GetUserId(), ct);
            return Ok(new { success = true, data });
        }

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] CreatePortfolioRequest request, CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.CreatePortfolioAsync(GetUserId(), request, ct));
        }

        [HttpGet("{id:int}")]
        public async Task<IActionResult> GetDetails(
            int id,
            [FromQuery] bool refreshQuotes = false,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.GetPortfolioDetailsAsync(GetUserId(), id, refreshQuotes, ct));
        }

        [HttpPost("{id:int}/top-up")]
        public async Task<IActionResult> TopUp(
            int id,
            [FromBody] PortfolioCashTransferRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.TopUpCashAsync(GetUserId(), id, request, ct));
        }

        [HttpPost("{id:int}/withdraw")]
        public async Task<IActionResult> Withdraw(
            int id,
            [FromBody] PortfolioCashTransferRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.WithdrawCashAsync(GetUserId(), id, request, ct));
        }

        [HttpPost("{id:int}/buy")]
        public async Task<IActionResult> Buy(
            int id,
            [FromBody] PortfolioTradeRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.BuyPositionAsync(GetUserId(), id, request, ct));
        }

        [HttpPost("{id:int}/sell")]
        public async Task<IActionResult> Sell(
            int id,
            [FromBody] PortfolioTradeRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.SellPositionAsync(GetUserId(), id, request, ct));
        }

        [HttpPut("{id:int}/transactions/{txId:int}")]
        public async Task<IActionResult> UpdateTransaction(
            int id,
            int txId,
            [FromBody] UpdatePortfolioTransactionRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.UpdateTransactionAsync(GetUserId(), id, txId, request, ct));
        }

        [HttpDelete("{id:int}/transactions/{txId:int}")]
        public async Task<IActionResult> DeleteTransaction(int id, int txId, CancellationToken ct = default)
        {
            try
            {
                await _portfolioService.DeleteTransactionAsync(GetUserId(), id, txId, ct);
                return Ok(new { success = true });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPut("{id:int}/positions/{positionId:int}/valuation")]
        public async Task<IActionResult> UpdateValuation(
            int id,
            int positionId,
            [FromBody] UpdatePositionValuationRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.UpdatePositionValuationAsync(GetUserId(), id, positionId, request, ct));
        }

        [HttpPost("{id:int}/positions/{positionId:int}/confirm-quantity")]
        public async Task<IActionResult> ConfirmQuantity(
            int id,
            int positionId,
            [FromBody] ConfirmPositionQuantityRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.ConfirmPositionQuantityAsync(GetUserId(), id, positionId, request, ct));
        }

        [HttpPost("{id:int}/lifecycle")]
        public async Task<IActionResult> UpdateLifecycle(
            int id,
            [FromBody] ClosePortfolioRequest request,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.CloseOrArchivePortfolioAsync(GetUserId(), id, request, ct));
        }

        [HttpGet("{id:int}/positions/{positionId:int}/history")]
        public async Task<IActionResult> GetPositionHistory(
            int id,
            int positionId,
            [FromQuery] int days = 30,
            CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.GetPositionHistoryAsync(GetUserId(), id, positionId, days, ct));
        }

        [HttpPost("migrate-legacy")]
        public async Task<IActionResult> MigrateLegacy(CancellationToken ct = default)
        {
            return await ExecuteAsync(() => _portfolioService.MigrateLegacyStocksCryptoAsync(GetUserId(), ct));
        }

        private async Task<IActionResult> ExecuteAsync<T>(Func<Task<T>> action)
        {
            try
            {
                var data = await action();
                return Ok(new { success = true, data });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }
    }
}
