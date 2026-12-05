using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class PortfolioService : IPortfolioService
    {
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<WalletTransaction> _walletTxRepo;
        private readonly IRepository<PortfolioPosition> _positionRepo;
        private readonly IRepository<PortfolioTransaction> _portfolioTxRepo;
        private readonly IMarketDataService _marketDataService;
        private readonly IRepository<Currency>? _currencyRepo;
        private readonly IPreciousMetalsService? _metalsService;
        private readonly IRepository<DailyExchangeRateHistory>? _dailyFxRepo;
        private readonly ILogger<PortfolioService> _logger;

        private static readonly HashSet<string> AllowedBrokers = new(StringComparer.OrdinalIgnoreCase)
        {
            "Thndr", "EFG Hermes", "IBKR", "Interactive Brokers", "Azimut", "Telda",
            "Binance", "Coinbase", "Bybit", "OKX", "Other"
        };

        public PortfolioService(
            IRepository<Account> accountRepo,
            IRepository<WalletTransaction> walletTxRepo,
            IRepository<PortfolioPosition> positionRepo,
            IRepository<PortfolioTransaction> portfolioTxRepo,
            IMarketDataService marketDataService,
            ILogger<PortfolioService> logger,
            IRepository<Currency>? currencyRepo = null,
            IPreciousMetalsService? metalsService = null,
            IRepository<DailyExchangeRateHistory>? dailyFxRepo = null)
        {
            _accountRepo = accountRepo;
            _walletTxRepo = walletTxRepo;
            _positionRepo = positionRepo;
            _portfolioTxRepo = portfolioTxRepo;
            _marketDataService = marketDataService;
            _logger = logger;
            _currencyRepo = currencyRepo;
            _metalsService = metalsService;
            _dailyFxRepo = dailyFxRepo;
        }

        public async Task<PortfolioSummaryDto> CreatePortfolioAsync(
            string userId,
            CreatePortfolioRequest request,
            CancellationToken ct = default)
        {
            if (string.IsNullOrWhiteSpace(request.Name))
                throw new ArgumentException("Portfolio name is required.");

            if (request.InitialCash < 0)
                throw new ArgumentException("Initial cash cannot be negative.");

            var broker = NormalizeBroker(request.BrokerPlatform);
            var currency = string.IsNullOrWhiteSpace(request.Currency)
                ? "EGP"
                : request.Currency.Trim().ToUpperInvariant();

            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = new Account
                {
                    UserId = userId,
                    Name = request.Name.Trim(),
                    Type = "portfolio",
                    InvestmentPlatform = broker,
                    Currency = currency,
                    Balance = 0m,
                    InitialBalance = 0m,
                    ExcludeFromTotal = request.ExcludeFromTotal,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                };

                await _accountRepo.CreateAsync(portfolio, ct);
                await _accountRepo.SaveAsync(ct);

                if (request.InitialCash > 0)
                {
                    if (request.FundingAccountId.HasValue)
                    {
                        var fundingAcc = await RequireLiquidAccountAsync(userId, request.FundingAccountId.Value, ct);
                        var (fundingAmt, fx) = ResolveFx(
                            request.InitialCash,
                            currency,
                            fundingAcc.Currency,
                            request.FundingAccountAmount,
                            request.ExecutionExchangeRate);

                        fundingAcc.Balance -= fundingAmt;
                        fundingAcc.UpdatedAt = DateTime.UtcNow;
                        portfolio.Balance += request.InitialCash;
                        portfolio.UpdatedAt = DateTime.UtcNow;

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = fundingAcc.Id,
                            ToAccountId = portfolio.Id,
                            Title = $"Portfolio Top-Up: {portfolio.Name}",
                            Type = "Transfer",
                            Amount = fundingAmt,
                            Currency = fundingAcc.Currency,
                            DestinationAmount = request.InitialCash,
                            ExchangeRate = fx,
                            TransactionDate = DateTime.UtcNow,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx, ct);
                        await _walletTxRepo.SaveAsync(ct);

                        await _portfolioTxRepo.CreateAsync(new PortfolioTransaction
                        {
                            UserId = userId,
                            PortfolioAccountId = portfolio.Id,
                            Type = "TopUp",
                            SettlementMode = "liquid_account",
                            HasHistoricalFxRate = true,
                            GrossAmount = request.InitialCash,
                            FeeAmount = 0m,
                            Currency = currency,
                            FundingAccountId = fundingAcc.Id,
                            UsesPortfolioCash = false,
                            FundingAccountAmount = fundingAmt,
                            FundingAccountCurrency = fundingAcc.Currency,
                            ExecutionExchangeRate = fx,
                            WalletTransactionId = walletTx.Id,
                            TransactionDate = DateTime.UtcNow,
                            Note = "Initial portfolio funding",
                            CreatedAt = DateTime.UtcNow,
                            UpdatedAt = DateTime.UtcNow
                        }, ct);
                    }
                    else
                    {
                        portfolio.Balance = request.InitialCash;
                        portfolio.InitialBalance = request.InitialCash;
                        portfolio.UpdatedAt = DateTime.UtcNow;

                        await _portfolioTxRepo.CreateAsync(new PortfolioTransaction
                        {
                            UserId = userId,
                            PortfolioAccountId = portfolio.Id,
                            Type = "TopUp",
                            SettlementMode = "opening_cash",
                            HasHistoricalFxRate = true,
                            GrossAmount = request.InitialCash,
                            FeeAmount = 0m,
                            Currency = currency,
                            UsesPortfolioCash = false,
                            ExecutionExchangeRate = 1.0m,
                            TransactionDate = DateTime.UtcNow,
                            Note = "Opening cash balance (already in portfolio)",
                            CreatedAt = DateTime.UtcNow,
                            UpdatedAt = DateTime.UtcNow
                        }, ct);
                    }

                    await _accountRepo.UpdateAsync(portfolio, ct);
                    await _accountRepo.SaveAsync(ct);
                }

                await _accountRepo.CommitTransactionAsync(ct);
                return await BuildPortfolioSummaryAsync(portfolio, new List<PortfolioPosition>(), ct);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<List<PortfolioSummaryDto>> GetPortfoliosAsync(string userId, CancellationToken ct = default)
        {
            var portfolios = await _accountRepo.GetAllAsync(
                a => a.UserId == userId && a.Type == "portfolio" &&
                     (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active"),
                orderBy: q => q.OrderByDescending(a => a.CreatedAt),
                cancellationToken: ct);

            var allPositions = await _positionRepo.GetAllAsync(
                p => p.UserId == userId,
                cancellationToken: ct);

            var byPortfolio = allPositions
                .GroupBy(p => p.PortfolioAccountId)
                .ToDictionary(g => g.Key, g => g.ToList());

            var list = new List<PortfolioSummaryDto>();
            foreach (var p in portfolios)
            {
                list.Add(await BuildPortfolioSummaryAsync(
                    p,
                    byPortfolio.GetValueOrDefault(p.Id) ?? new List<PortfolioPosition>(),
                    ct));
            }
            return list;
        }

        public async Task<PortfolioDetailsDto> GetPortfolioDetailsAsync(
            string userId,
            int portfolioAccountId,
            bool refreshLiveQuotes = false,
            CancellationToken ct = default)
        {
            var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: false, ct);
            var positions = await _positionRepo.GetAllAsync(
                p => p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                isTracking: refreshLiveQuotes,
                orderBy: q => q.OrderByDescending(p => p.UpdatedAt),
                cancellationToken: ct);

            if (refreshLiveQuotes && positions.Count > 0)
            {
                var updatedAny = false;
                foreach (var pos in positions.Where(IsActivePosition))
                {
                    var quote = await _marketDataService.GetQuoteAsync(
                        pos.Symbol, pos.Market, pos.Currency, pos.ExternalId, ct);

                    var isUsableStatus = quote.PriceStatus == "live" ||
                                         quote.PriceStatus == "delayed" ||
                                         quote.PriceStatus == "last_close" ||
                                         quote.PriceStatus == "cached";
                    var sameCurrency = string.Equals(quote.Currency, pos.Currency, StringComparison.OrdinalIgnoreCase);

                    if (quote.Price.HasValue && isUsableStatus && sameCurrency)
                    {
                        var fetchedNow = DateTime.UtcNow;
                        pos.CurrentPrice = quote.Price.Value;
                        pos.MarketPriceUpdatedAt = quote.PriceUpdatedAt; // null when provider omits updated_at
                        pos.MarketPriceFetchedAtUtc = fetchedNow;
                        if (!pos.ManualValuationUpdatedAt.HasValue ||
                            (quote.PriceUpdatedAt.HasValue && quote.PriceUpdatedAt.Value >= pos.ManualValuationUpdatedAt.Value))
                        {
                            pos.PriceStatus = quote.PriceStatus;
                            pos.PriceSource = quote.PriceSource;
                            pos.PriceUpdatedAt = quote.PriceUpdatedAt;
                        }
                        pos.UpdatedAt = fetchedNow;
                        updatedAny = true;
                    }
                    else if (pos.PriceStatus != "manual")
                    {
                        pos.PriceStatus = quote.PriceStatus;
                        pos.UpdatedAt = DateTime.UtcNow;
                        updatedAny = true;
                    }
                }

                if (updatedAny)
                {
                    await _positionRepo.SaveAsync(ct);
                }
            }

            var txs = await _portfolioTxRepo.GetAllAsync(
                t => t.UserId == userId && t.PortfolioAccountId == portfolioAccountId,
                includeProperties: "Position,FundingAccount",
                orderBy: q => q.OrderByDescending(t => t.TransactionDate).ThenByDescending(t => t.Id),
                cancellationToken: ct);

            var summary = await BuildPortfolioSummaryAsync(portfolio, positions, ct);
            var mappedTxs = txs.Select(t =>
            {
                var dto = MapTxDto(t);
                dto.IsLocked = summary.IsReadOnly;
                return dto;
            }).ToList();

            return new PortfolioDetailsDto
            {
                Summary = summary,
                Transactions = mappedTxs
            };
        }

        public async Task<PortfolioTransactionDto> TopUpCashAsync(
            string userId,
            int portfolioAccountId,
            PortfolioCashTransferRequest request,
            CancellationToken ct = default)
        {
            if (request.Amount <= 0)
                throw new ArgumentException("Top-up amount must be greater than zero.");

            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
                RequireActivePortfolioForMutation(portfolio);
                var fundingAcc = await RequireLiquidAccountAsync(userId, request.FundingAccountId, ct);

                var (fundingAmt, fx) = ResolveFx(
                    request.Amount,
                    portfolio.Currency,
                    fundingAcc.Currency,
                    request.FundingAccountAmount,
                    request.ExecutionExchangeRate);

                fundingAcc.Balance -= fundingAmt;
                fundingAcc.UpdatedAt = DateTime.UtcNow;
                portfolio.Balance += request.Amount;
                portfolio.UpdatedAt = DateTime.UtcNow;

                var txDate = request.TransactionDate ?? DateTime.UtcNow;
                var walletTx = new WalletTransaction
                {
                    UserId = userId,
                    AccountId = fundingAcc.Id,
                    ToAccountId = portfolio.Id,
                    Title = $"Portfolio Top-Up: {portfolio.Name}",
                    Description = request.Note,
                    Type = "Transfer",
                    Amount = fundingAmt,
                    Currency = fundingAcc.Currency,
                    DestinationAmount = request.Amount,
                    ExchangeRate = fx,
                    TransactionDate = txDate,
                    CreatedAt = DateTime.UtcNow
                };
                await _walletTxRepo.CreateAsync(walletTx, ct);
                await _walletTxRepo.SaveAsync(ct);

                var pTx = new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    Type = "TopUp",
                    SettlementMode = "liquid_account",
                    HasHistoricalFxRate = true,
                    GrossAmount = request.Amount,
                    FeeAmount = 0m,
                    Currency = portfolio.Currency,
                    FundingAccountId = fundingAcc.Id,
                    UsesPortfolioCash = false,
                    FundingAccountAmount = fundingAmt,
                    FundingAccountCurrency = fundingAcc.Currency,
                    ExecutionExchangeRate = fx,
                    WalletTransactionId = walletTx.Id,
                    TransactionDate = txDate,
                    Note = request.Note,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                };
                await _portfolioTxRepo.CreateAsync(pTx, ct);
                await _portfolioTxRepo.SaveAsync(ct);

                await _accountRepo.CommitTransactionAsync(ct);
                pTx.FundingAccount = fundingAcc;
                return MapTxDto(pTx);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<PortfolioTransactionDto> WithdrawCashAsync(
            string userId,
            int portfolioAccountId,
            PortfolioCashTransferRequest request,
            CancellationToken ct = default)
        {
            if (request.Amount <= 0)
                throw new ArgumentException("Withdrawal amount must be greater than zero.");

            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
                RequireActivePortfolioForMutation(portfolio);
                if (portfolio.Balance < request.Amount)
                    throw new InvalidOperationException("Insufficient cash inside portfolio.");

                var destAcc = await RequireLiquidAccountAsync(userId, request.FundingAccountId, ct);

                var (destAmt, fx) = ResolveFx(
                    request.Amount,
                    portfolio.Currency,
                    destAcc.Currency,
                    request.FundingAccountAmount,
                    request.ExecutionExchangeRate);

                portfolio.Balance -= request.Amount;
                portfolio.UpdatedAt = DateTime.UtcNow;
                destAcc.Balance += destAmt;
                destAcc.UpdatedAt = DateTime.UtcNow;

                var txDate = request.TransactionDate ?? DateTime.UtcNow;
                var walletTx = new WalletTransaction
                {
                    UserId = userId,
                    AccountId = portfolio.Id,
                    ToAccountId = destAcc.Id,
                    Title = $"Portfolio Withdraw: {portfolio.Name}",
                    Description = request.Note,
                    Type = "Transfer",
                    Amount = request.Amount,
                    Currency = portfolio.Currency,
                    DestinationAmount = destAmt,
                    ExchangeRate = fx,
                    TransactionDate = txDate,
                    CreatedAt = DateTime.UtcNow
                };
                await _walletTxRepo.CreateAsync(walletTx, ct);
                await _walletTxRepo.SaveAsync(ct);

                var pTx = new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    Type = "Withdraw",
                    SettlementMode = "liquid_account",
                    HasHistoricalFxRate = true,
                    GrossAmount = request.Amount,
                    FeeAmount = 0m,
                    Currency = portfolio.Currency,
                    FundingAccountId = destAcc.Id,
                    UsesPortfolioCash = false,
                    FundingAccountAmount = destAmt,
                    FundingAccountCurrency = destAcc.Currency,
                    ExecutionExchangeRate = fx,
                    WalletTransactionId = walletTx.Id,
                    TransactionDate = txDate,
                    Note = request.Note,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                };
                await _portfolioTxRepo.CreateAsync(pTx, ct);
                await _portfolioTxRepo.SaveAsync(ct);

                await _accountRepo.CommitTransactionAsync(ct);
                pTx.FundingAccount = destAcc;
                return MapTxDto(pTx);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<PortfolioTransactionDto> BuyPositionAsync(
            string userId,
            int portfolioAccountId,
            PortfolioTradeRequest request,
            CancellationToken ct = default)
        {
            if (request.FeeAmount < 0)
                throw new ArgumentException("Fee amount cannot be negative.");

            var entryMode = (request.EntryMode ?? "quantity_price").Trim().ToLowerInvariant();
            var settlementMode = (request.SettlementMode ?? "portfolio_cash").Trim().ToLowerInvariant();
            var normSymbol = (request.Symbol ?? string.Empty).Trim().ToUpperInvariant();
            if (string.IsNullOrWhiteSpace(normSymbol) && !request.PositionId.HasValue)
                throw new ArgumentException("Asset symbol is required.");

            decimal? txQty;
            decimal? txUnitPrice;
            decimal grossAmount;
            bool isQtyEstimated = false;
            bool isQtyUnknown = false;
            bool hasKnownCostBasis = false;
            string txType = "Buy";

            if (entryMode == "current_value")
            {
                if (!request.TotalValue.HasValue || request.TotalValue.Value <= 0)
                    throw new ArgumentException("Current value must be greater than zero.");

                grossAmount = Math.Round(request.TotalValue.Value, 2);
                hasKnownCostBasis = false; // Never infer historical cost basis from current value!

                if (request.UnitPrice.HasValue && request.UnitPrice.Value > 0)
                {
                    if (!request.ConfirmEstimatedQuantity)
                        throw new ArgumentException("Estimated quantity requires explicit user confirmation.");

                    txUnitPrice = request.UnitPrice.Value;
                    txQty = Math.Round(grossAmount / txUnitPrice.Value, 8);
                    isQtyEstimated = true;
                    txType = settlementMode == "already_owned" ? "OpeningHolding" : "Buy";
                }
                else if (request.Quantity.HasValue && request.Quantity.Value > 0)
                {
                    txUnitPrice = Math.Round(grossAmount / request.Quantity.Value, 6);
                    txQty = request.Quantity.Value;
                    isQtyEstimated = false;
                    txType = settlementMode == "already_owned" ? "OpeningHolding" : "Buy";
                }
                else
                {
                    txUnitPrice = null;
                    txQty = null;
                    isQtyEstimated = false;
                    isQtyUnknown = true;
                    txType = "OpeningHolding";
                }
            }
            else
            {
                if (!request.Quantity.HasValue || request.Quantity.Value <= 0)
                    throw new ArgumentException("Quantity must be greater than zero.");
                if (!request.UnitPrice.HasValue || request.UnitPrice.Value < 0)
                    throw new ArgumentException("Unit buy price must be zero or positive.");

                txQty = request.Quantity.Value;
                txUnitPrice = request.UnitPrice.Value;
                grossAmount = Math.Round(txQty.Value * txUnitPrice.Value, 2);
                hasKnownCostBasis = true;
            }

            var totalOutlay = grossAmount + request.FeeAmount;

            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
                RequireActivePortfolioForMutation(portfolio);
                var txDate = request.TransactionDate ?? DateTime.UtcNow;

                PortfolioPosition? position = null;
                if (request.PositionId.HasValue)
                {
                    position = await _positionRepo.GetAsync(
                        p => p.Id == request.PositionId.Value && p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                        isTracking: true,
                        cancellationToken: ct);
                }

                var assetCurrency = position != null
                    ? position.Currency
                    : (string.IsNullOrWhiteSpace(request.Currency)
                        ? portfolio.Currency
                        : request.Currency.Trim().ToUpperInvariant());

                if (position == null)
                {
                    var normMarket = (request.Market ?? "EGX").Trim().ToUpperInvariant();
                    position = await _positionRepo.GetAsync(
                        p => p.UserId == userId &&
                             p.PortfolioAccountId == portfolioAccountId &&
                             p.Symbol == normSymbol &&
                             p.Market == normMarket &&
                             p.Currency == assetCurrency,
                        isTracking: true,
                        cancellationToken: ct);
                }

                Account? fundingAcc = null;
                WalletTransaction? walletTx = null;
                decimal? settlementAmt = null;
                string? settlementCurrency = null;
                decimal fx = 1.0m;
                bool usesPortfolioCash = false;

                if (settlementMode == "portfolio_cash")
                {
                    var (cashAmt, cashFx) = await ResolveTradeFxWithFallbackAsync(
                        totalOutlay,
                        assetCurrency,
                        portfolio.Currency,
                        request.FundingAccountAmount,
                        request.ExecutionExchangeRate);

                    if (portfolio.Balance < cashAmt)
                        throw new InvalidOperationException("Insufficient cash inside portfolio.");

                    portfolio.Balance -= cashAmt;
                    portfolio.UpdatedAt = DateTime.UtcNow;
                    usesPortfolioCash = true;
                    settlementAmt = cashAmt;
                    settlementCurrency = portfolio.Currency;
                    fx = cashFx;
                }
                else if (settlementMode == "liquid_account")
                {
                    if (!request.FundingAccountId.HasValue)
                        throw new ArgumentException("Funding account is required when paying from a liquid account.");

                    fundingAcc = await RequireLiquidAccountAsync(userId, request.FundingAccountId.Value, ct);
                    var (fundingAmt, fundingFx) = await ResolveTradeFxWithFallbackAsync(
                        totalOutlay,
                        assetCurrency,
                        fundingAcc.Currency,
                        request.FundingAccountAmount,
                        request.ExecutionExchangeRate);

                    fundingAcc.Balance -= fundingAmt;
                    fundingAcc.UpdatedAt = DateTime.UtcNow;
                    settlementAmt = fundingAmt;
                    settlementCurrency = fundingAcc.Currency;
                    fx = fundingFx;

                    walletTx = new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = fundingAcc.Id,
                        ToAccountId = portfolio.Id,
                        Title = $"Buy {normSymbol} ({portfolio.Name})",
                        Description = request.Note,
                        Type = "Transfer",
                        Amount = fundingAmt,
                        Currency = fundingAcc.Currency,
                        DestinationAmount = totalOutlay,
                        ExchangeRate = fundingFx,
                        TransactionDate = txDate,
                        CreatedAt = DateTime.UtcNow
                    };
                    await _walletTxRepo.CreateAsync(walletTx, ct);
                    await _walletTxRepo.SaveAsync(ct);
                }
                else if (settlementMode != "already_owned")
                {
                    throw new ArgumentException($"Unsupported settlement mode '{request.SettlementMode}'.");
                }

                if (position == null)
                {
                    position = new PortfolioPosition
                    {
                        UserId = userId,
                        PortfolioAccountId = portfolio.Id,
                        Symbol = normSymbol,
                        Name = string.IsNullOrWhiteSpace(request.Name) ? normSymbol : request.Name.Trim(),
                        ExternalId = request.ExternalId,
                        AssetClass = string.IsNullOrWhiteSpace(request.AssetClass) ? "stock" : request.AssetClass.Trim().ToLowerInvariant(),
                        Market = string.IsNullOrWhiteSpace(request.Market) ? "EGX" : request.Market.Trim().ToUpperInvariant(),
                        Currency = assetCurrency,
                        Quantity = 0m,
                        IsQuantityEstimated = isQtyEstimated,
                        IsQuantityUnknown = isQtyUnknown,
                        IsQuantityConfirmed = !isQtyUnknown,
                        HasKnownCostBasis = hasKnownCostBasis,
                        ManualMarketValue = entryMode == "current_value" ? grossAmount : null,
                        ManualUnitPrice = entryMode == "current_value" ? txUnitPrice : null,
                        ManualValuationUpdatedAt = entryMode == "current_value" ? txDate : null,
                        UserReportedChange = request.UserReportedChange,
                        PriceStatus = entryMode == "current_value" ? "manual" : "unavailable",
                        PriceSource = entryMode == "current_value" ? "manual" : null,
                        PriceUpdatedAt = entryMode == "current_value" ? txDate : null,
                        CreatedAt = DateTime.UtcNow,
                        UpdatedAt = DateTime.UtcNow
                    };
                    await _positionRepo.CreateAsync(position, ct);
                    await _positionRepo.SaveAsync(ct);
                }
                else
                {
                    if (position.IsQuantityUnknown && txQty.HasValue)
                        throw new InvalidOperationException("Confirm the current held quantity for this position before adding new trades.");
                    if (isQtyEstimated)
                        position.IsQuantityEstimated = true;
                    if (request.UserReportedChange.HasValue)
                        position.UserReportedChange = request.UserReportedChange.Value;
                }

                bool hasHistoricalFx = true;
                if (settlementMode == "already_owned" && !string.Equals(assetCurrency, portfolio.Currency, StringComparison.OrdinalIgnoreCase))
                {
                    if (request.HasHistoricalFxRate.HasValue)
                    {
                        hasHistoricalFx = request.HasHistoricalFxRate.Value;
                    }
                    else if (request.ExecutionExchangeRate.HasValue && request.ExecutionExchangeRate.Value > 0)
                    {
                        fx = request.ExecutionExchangeRate.Value;
                        hasHistoricalFx = true;
                    }
                    else if (request.FundingAccountAmount.HasValue && request.FundingAccountAmount.Value > 0 && totalOutlay > 0)
                    {
                        fx = Math.Round(request.FundingAccountAmount.Value / totalOutlay, 6);
                        settlementAmt = request.FundingAccountAmount.Value;
                        settlementCurrency = portfolio.Currency;
                        hasHistoricalFx = true;
                    }
                    else
                    {
                        hasHistoricalFx = false;
                    }
                }

                var pTx = new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    PositionId = position.Id,
                    Type = txType,
                    SettlementMode = settlementMode,
                    HasHistoricalFxRate = hasHistoricalFx,
                    Quantity = txQty,
                    UnitPrice = entryMode == "current_value" ? null : txUnitPrice,
                    GrossAmount = grossAmount,
                    FeeAmount = request.FeeAmount,
                    Currency = assetCurrency,
                    FundingAccountId = fundingAcc?.Id,
                    UsesPortfolioCash = usesPortfolioCash,
                    FundingAccountAmount = settlementAmt,
                    FundingAccountCurrency = settlementCurrency,
                    ExecutionExchangeRate = fx,
                    WalletTransactionId = walletTx?.Id,
                    TransactionDate = txDate,
                    Note = request.Note,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                };
                await _portfolioTxRepo.CreateAsync(pTx, ct);
                await _portfolioTxRepo.SaveAsync(ct);

                await RecalculatePositionFromTransactionsAsync(position, ct);
                await _accountRepo.CommitTransactionAsync(ct);

                pTx.Position = position;
                pTx.FundingAccount = fundingAcc;
                return MapTxDto(pTx);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<PortfolioTransactionDto> SellPositionAsync(
            string userId,
            int portfolioAccountId,
            PortfolioTradeRequest request,
            CancellationToken ct = default)
        {
            if (!request.Quantity.HasValue || request.Quantity.Value <= 0)
                throw new ArgumentException("Sell quantity must be greater than zero.");
            if (!request.UnitPrice.HasValue || request.UnitPrice.Value < 0)
                throw new ArgumentException("Sell unit price must be zero or positive.");
            if (request.FeeAmount < 0)
                throw new ArgumentException("Fee amount cannot be negative.");

            var settlementMode = (request.SettlementMode ?? "portfolio_cash").Trim().ToLowerInvariant();
            if (settlementMode != "portfolio_cash" && settlementMode != "liquid_account")
                throw new ArgumentException("Sell proceeds must settle to portfolio cash or a liquid account.");

            var grossAmount = Math.Round(request.Quantity.Value * request.UnitPrice.Value, 2);
            var netProceeds = grossAmount - request.FeeAmount;
            if (netProceeds < 0)
                throw new ArgumentException("Fees cannot exceed gross sell proceeds.");

            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
                RequireActivePortfolioForMutation(portfolio);
                PortfolioPosition? position = null;

                if (request.PositionId.HasValue)
                {
                    position = await _positionRepo.GetAsync(
                        p => p.Id == request.PositionId.Value && p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                        isTracking: true,
                        cancellationToken: ct);
                }
                else if (!string.IsNullOrWhiteSpace(request.Symbol))
                {
                    var sym = request.Symbol.Trim().ToUpperInvariant();
                    position = await _positionRepo.GetAsync(
                        p => p.UserId == userId && p.PortfolioAccountId == portfolioAccountId && p.Symbol == sym,
                        isTracking: true,
                        cancellationToken: ct);
                }

                if (position == null)
                    throw new KeyNotFoundException("Portfolio position not found.");

                if (position.IsQuantityUnknown || !position.IsQuantityConfirmed)
                    throw new InvalidOperationException("Confirm the current held quantity before recording a sale.");

                if (request.Quantity.Value > position.Quantity)
                    throw new InvalidOperationException("Cannot sell more than held quantity.");

                var txDate = request.TransactionDate ?? DateTime.UtcNow;
                Account? destAcc = null;
                WalletTransaction? walletTx = null;
                decimal? settlementAmt = null;
                string? settlementCurrency = null;
                decimal fx = 1.0m;
                bool usesPortfolioCash = false;

                if (settlementMode == "portfolio_cash")
                {
                    var (cashAmt, cashFx) = await ResolveTradeFxWithFallbackAsync(
                        netProceeds,
                        position.Currency,
                        portfolio.Currency,
                        request.FundingAccountAmount,
                        request.ExecutionExchangeRate);

                    portfolio.Balance += cashAmt;
                    portfolio.UpdatedAt = DateTime.UtcNow;
                    usesPortfolioCash = true;
                    settlementAmt = cashAmt;
                    settlementCurrency = portfolio.Currency;
                    fx = cashFx;
                }
                else
                {
                    if (!request.FundingAccountId.HasValue)
                        throw new ArgumentException("Destination liquid account is required.");

                    destAcc = await RequireLiquidAccountAsync(userId, request.FundingAccountId.Value, ct);
                    var (destAmt, destFx) = await ResolveTradeFxWithFallbackAsync(
                        netProceeds,
                        position.Currency,
                        destAcc.Currency,
                        request.FundingAccountAmount,
                        request.ExecutionExchangeRate);

                    destAcc.Balance += destAmt;
                    destAcc.UpdatedAt = DateTime.UtcNow;
                    settlementAmt = destAmt;
                    settlementCurrency = destAcc.Currency;
                    fx = destFx;

                    walletTx = new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = portfolio.Id,
                        ToAccountId = destAcc.Id,
                        Title = $"Sell {position.Symbol} ({portfolio.Name})",
                        Description = request.Note,
                        Type = "Transfer",
                        Amount = netProceeds,
                        Currency = position.Currency,
                        DestinationAmount = destAmt,
                        ExchangeRate = destFx,
                        TransactionDate = txDate,
                        CreatedAt = DateTime.UtcNow
                    };
                    await _walletTxRepo.CreateAsync(walletTx, ct);
                    await _walletTxRepo.SaveAsync(ct);
                }

                decimal? realizedFxToPortfolio = null;
                if (string.Equals(position.Currency, portfolio.Currency, StringComparison.OrdinalIgnoreCase))
                {
                    realizedFxToPortfolio = 1.0m;
                }
                else if (usesPortfolioCash || string.Equals(settlementCurrency, portfolio.Currency, StringComparison.OrdinalIgnoreCase))
                {
                    if (settlementAmt.HasValue && netProceeds > 0)
                    {
                        realizedFxToPortfolio = Math.Round(settlementAmt.Value / netProceeds, 6, MidpointRounding.AwayFromZero);
                    }
                    else if (fx > 0)
                    {
                        realizedFxToPortfolio = Math.Round(1m / fx, 6, MidpointRounding.AwayFromZero);
                    }
                }
                else
                {
                    var (pairFx, _, _) = await ResolveCurrencyPairFxAsync(position.Currency, portfolio.Currency);
                    if (pairFx.HasValue && pairFx.Value > 0)
                    {
                        realizedFxToPortfolio = pairFx.Value;
                    }
                }

                var pTx = new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    PositionId = position.Id,
                    Type = "Sell",
                    SettlementMode = settlementMode,
                    HasHistoricalFxRate = true,
                    Quantity = request.Quantity.Value,
                    UnitPrice = request.UnitPrice.Value,
                    GrossAmount = grossAmount,
                    FeeAmount = request.FeeAmount,
                    Currency = position.Currency,
                    FundingAccountId = destAcc?.Id,
                    UsesPortfolioCash = usesPortfolioCash,
                    FundingAccountAmount = settlementAmt,
                    FundingAccountCurrency = settlementCurrency,
                    ExecutionExchangeRate = fx,
                    RealizedFxRateToPortfolio = realizedFxToPortfolio,
                    WalletTransactionId = walletTx?.Id,
                    TransactionDate = txDate,
                    Note = request.Note,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                };
                await _portfolioTxRepo.CreateAsync(pTx, ct);
                await _portfolioTxRepo.SaveAsync(ct);

                await RecalculatePositionFromTransactionsAsync(position, ct);
                await _accountRepo.CommitTransactionAsync(ct);

                pTx.Position = position;
                pTx.FundingAccount = destAcc;
                return MapTxDto(pTx);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<PortfolioTransactionDto> UpdateTransactionAsync(
            string userId,
            int portfolioAccountId,
            int transactionId,
            UpdatePortfolioTransactionRequest request,
            CancellationToken ct = default)
        {
            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
                RequireActivePortfolioForMutation(portfolio);
                var pTx = await _portfolioTxRepo.GetAsync(
                    t => t.Id == transactionId && t.UserId == userId && t.PortfolioAccountId == portfolioAccountId,
                    isTracking: true,
                    cancellationToken: ct);

                if (pTx == null)
                    throw new KeyNotFoundException("Portfolio transaction not found.");

                if (pTx.Type == "Valuation")
                {
                    if (request.GrossAmount.HasValue)
                    {
                        if (request.GrossAmount.Value < 0)
                            throw new ArgumentException("Valuation amount cannot be negative.");
                        pTx.GrossAmount = Math.Round(request.GrossAmount.Value, 2);
                        if (pTx.Quantity.HasValue && pTx.Quantity.Value > 0)
                            pTx.UnitPrice = Math.Round(pTx.GrossAmount / pTx.Quantity.Value, 6);
                    }
                    if (request.UnitPrice.HasValue)
                    {
                        if (request.UnitPrice.Value < 0)
                            throw new ArgumentException("Unit price cannot be negative.");
                        pTx.UnitPrice = request.UnitPrice.Value;
                        if (pTx.Quantity.HasValue && pTx.Quantity.Value > 0)
                            pTx.GrossAmount = Math.Round(pTx.Quantity.Value * pTx.UnitPrice.Value, 2);
                    }
                    if (request.TransactionDate.HasValue)
                        pTx.TransactionDate = request.TransactionDate.Value;
                    if (request.Note != null)
                        pTx.Note = request.Note;
                    pTx.UpdatedAt = DateTime.UtcNow;
                    await _portfolioTxRepo.SaveAsync(ct);

                    if (pTx.PositionId.HasValue)
                    {
                        var valPos = await _positionRepo.GetAsync(
                            p => p.Id == pTx.PositionId.Value && p.UserId == userId,
                            isTracking: true,
                            cancellationToken: ct);
                        if (valPos != null)
                        {
                            await RecalculatePositionFromTransactionsAsync(valPos, ct);
                            pTx.Position = valPos;
                        }
                    }

                    await _accountRepo.CommitTransactionAsync(ct);
                    return MapTxDto(pTx);
                }

                // 1. Reverse existing cash effects using stored values
                await ReverseCashEffectsAsync(portfolio, pTx, deleteLinkedWalletTx: false, ct);

                // 2. Apply updated fields
                if (request.TransactionDate.HasValue)
                    pTx.TransactionDate = request.TransactionDate.Value;
                if (request.Note != null)
                    pTx.Note = request.Note;
                if (request.FeeAmount.HasValue)
                {
                    if (request.FeeAmount.Value < 0)
                        throw new ArgumentException("Fee amount cannot be negative.");
                    pTx.FeeAmount = request.FeeAmount.Value;
                }

                if (pTx.Type == "TopUp" || pTx.Type == "Withdraw")
                {
                    if (request.GrossAmount.HasValue)
                    {
                        if (request.GrossAmount.Value <= 0)
                            throw new ArgumentException("Transfer amount must be greater than zero.");
                        pTx.GrossAmount = Math.Round(request.GrossAmount.Value, 2);
                    }
                }
                else
                {
                    if (request.Quantity.HasValue)
                    {
                        if (request.Quantity.Value <= 0)
                            throw new ArgumentException("Quantity must be greater than zero.");
                        pTx.Quantity = request.Quantity.Value;
                    }

                    if (request.UnitPrice.HasValue)
                    {
                        if (request.UnitPrice.Value < 0)
                            throw new ArgumentException("Unit price cannot be negative.");
                        pTx.UnitPrice = request.UnitPrice.Value;
                    }

                    if (pTx.Quantity.HasValue && pTx.UnitPrice.HasValue)
                    {
                        pTx.GrossAmount = Math.Round(pTx.Quantity.Value * pTx.UnitPrice.Value, 2);
                    }
                    else if (request.GrossAmount.HasValue)
                    {
                        if (request.GrossAmount.Value <= 0)
                            throw new ArgumentException("Amount must be greater than zero.");
                        pTx.GrossAmount = Math.Round(request.GrossAmount.Value, 2);
                    }
                }

                if (request.HasHistoricalFxRate.HasValue)
                    pTx.HasHistoricalFxRate = request.HasHistoricalFxRate.Value;
                else if (request.ExecutionExchangeRate.HasValue && request.ExecutionExchangeRate.Value > 0)
                    pTx.HasHistoricalFxRate = true;

                // 3. Reapply cash effects with preserved/updated FX
                await ReapplyCashEffectsAsync(portfolio, pTx, request.FundingAccountAmount, request.ExecutionExchangeRate, ct);
                pTx.UpdatedAt = DateTime.UtcNow;
                await _portfolioTxRepo.SaveAsync(ct);

                // 4. Recompute position WAC & realized P&L if trade
                if (pTx.PositionId.HasValue)
                {
                    var pos = await _positionRepo.GetAsync(
                        p => p.Id == pTx.PositionId.Value && p.UserId == userId,
                        isTracking: true,
                        cancellationToken: ct);
                    if (pos != null)
                    {
                        await RecalculatePositionFromTransactionsAsync(pos, ct);
                        pTx.Position = pos;
                    }
                }

                await _accountRepo.CommitTransactionAsync(ct);
                return MapTxDto(pTx);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task DeleteTransactionAsync(
            string userId,
            int portfolioAccountId,
            int transactionId,
            CancellationToken ct = default)
        {
            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
                RequireActivePortfolioForMutation(portfolio);
                var pTx = await _portfolioTxRepo.GetAsync(
                    t => t.Id == transactionId && t.UserId == userId && t.PortfolioAccountId == portfolioAccountId,
                    isTracking: true,
                    cancellationToken: ct);

                if (pTx == null)
                    throw new KeyNotFoundException("Portfolio transaction not found.");

                await ReverseCashEffectsAsync(portfolio, pTx, deleteLinkedWalletTx: true, ct);

                pTx.IsDeleted = true;
                pTx.UpdatedAt = DateTime.UtcNow;
                await _portfolioTxRepo.SaveAsync(ct);

                if (pTx.PositionId.HasValue && (pTx.Type == "Buy" || pTx.Type == "Sell" || pTx.Type == "OpeningHolding" || pTx.Type == "Valuation"))
                {
                    var pos = await _positionRepo.GetAsync(
                        p => p.Id == pTx.PositionId.Value && p.UserId == userId,
                        isTracking: true,
                        cancellationToken: ct);
                    if (pos != null)
                    {
                        await RecalculatePositionFromTransactionsAsync(pos, ct);
                    }
                }

                await _accountRepo.CommitTransactionAsync(ct);
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<PortfolioPositionDto> UpdatePositionValuationAsync(
            string userId,
            int portfolioAccountId,
            int positionId,
            UpdatePositionValuationRequest request,
            CancellationToken ct = default)
        {
            var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: false, ct);
            RequireActivePortfolioForMutation(portfolio);
            var pos = await _positionRepo.GetAsync(
                p => p.Id == positionId && p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                isTracking: true,
                cancellationToken: ct);

            if (pos == null)
                throw new KeyNotFoundException("Portfolio position not found.");

            var recordedAt = request.RecordedAt ?? DateTime.UtcNow;
            decimal grossVal;
            if (request.CurrentPrice.HasValue)
            {
                if (request.CurrentPrice.Value < 0)
                    throw new ArgumentException("Price cannot be negative.");
                if (pos.IsQuantityUnknown)
                    throw new InvalidOperationException("Confirm quantity before setting a per-unit price.");
                pos.ManualUnitPrice = request.CurrentPrice.Value;
                pos.ManualMarketValue = Math.Round(pos.Quantity * request.CurrentPrice.Value, 2);
                grossVal = pos.ManualMarketValue.Value;
            }
            else if (request.ManualMarketValue.HasValue)
            {
                if (request.ManualMarketValue.Value < 0)
                    throw new ArgumentException("Market value cannot be negative.");
                pos.ManualMarketValue = Math.Round(request.ManualMarketValue.Value, 2);
                if (!pos.IsQuantityUnknown && pos.Quantity > 0)
                {
                    pos.ManualUnitPrice = Math.Round(request.ManualMarketValue.Value / pos.Quantity, 6);
                }
                grossVal = pos.ManualMarketValue.Value;
            }
            else
            {
                throw new ArgumentException("Provide either CurrentPrice or ManualMarketValue.");
            }

            pos.ManualValuationUpdatedAt = recordedAt;
            pos.PriceStatus = string.IsNullOrWhiteSpace(request.PriceStatus) ? "manual" : request.PriceStatus.Trim().ToLowerInvariant();
            pos.PriceSource = "manual";
            pos.PriceUpdatedAt = recordedAt;
            pos.UpdatedAt = DateTime.UtcNow;

            await _portfolioTxRepo.CreateAsync(new PortfolioTransaction
            {
                UserId = userId,
                PortfolioAccountId = portfolio.Id,
                PositionId = pos.Id,
                Type = "Valuation",
                SettlementMode = "valuation_only",
                HasHistoricalFxRate = true,
                Quantity = pos.IsQuantityUnknown ? null : pos.Quantity,
                UnitPrice = pos.ManualUnitPrice,
                GrossAmount = grossVal,
                FeeAmount = 0m,
                Currency = pos.Currency,
                UsesPortfolioCash = false,
                ExecutionExchangeRate = 1.0m,
                TransactionDate = recordedAt,
                Note = request.Note ?? "Manual valuation update",
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            }, ct);

            await _portfolioTxRepo.SaveAsync(ct);
            await _positionRepo.SaveAsync(ct);
            return MapPositionDto(pos);
        }

        public async Task<PortfolioPositionDto> ConfirmPositionQuantityAsync(
            string userId,
            int portfolioAccountId,
            int positionId,
            ConfirmPositionQuantityRequest request,
            CancellationToken ct = default)
        {
            if (request.Quantity <= 0)
                throw new ArgumentException("Quantity must be greater than zero.");

            var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: false, ct);
            RequireActivePortfolioForMutation(portfolio);

            var pos = await _positionRepo.GetAsync(
                p => p.Id == positionId && p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                isTracking: true,
                cancellationToken: ct);
            if (pos == null)
                throw new KeyNotFoundException("Portfolio position not found.");

            var txs = await _portfolioTxRepo.GetAllAsync(
                t => t.PositionId == pos.Id && !t.IsDeleted && (t.Type == "OpeningHolding" || t.Type == "Buy"),
                isTracking: true,
                orderBy: q => q.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id),
                cancellationToken: ct);

            var openingTx = txs.FirstOrDefault(t => t.Type == "OpeningHolding")
                            ?? txs.FirstOrDefault(t => !t.UnitPrice.HasValue);

            if (openingTx != null)
            {
                openingTx.Quantity = request.Quantity;
                openingTx.UpdatedAt = DateTime.UtcNow;
                await _portfolioTxRepo.SaveAsync(ct);
            }
            else
            {
                pos.Quantity = request.Quantity;
            }

            if (pos.ManualMarketValue.HasValue && pos.ManualMarketValue.Value > 0 && !pos.ManualUnitPrice.HasValue)
            {
                pos.ManualUnitPrice = Math.Round(pos.ManualMarketValue.Value / request.Quantity, 6);
            }

            pos.IsQuantityUnknown = false;
            pos.IsQuantityEstimated = false;
            pos.IsQuantityConfirmed = request.IsConfirmed;
            pos.UpdatedAt = DateTime.UtcNow;

            await RecalculatePositionFromTransactionsAsync(pos, ct);
            return MapPositionDto(pos);
        }

        public async Task<PortfolioSummaryDto> CloseOrArchivePortfolioAsync(
            string userId,
            int portfolioAccountId,
            ClosePortfolioRequest request,
            CancellationToken ct = default)
        {
            var mode = (request.Mode ?? string.Empty).Trim().ToLowerInvariant();
            if (mode != "archive" && mode != "unarchive" && mode != "close" && mode != "write_off")
                throw new ArgumentException("Unsupported portfolio lifecycle mode.");

            var portfolio = await RequirePortfolioAccountAsync(userId, portfolioAccountId, isTracking: true, ct);
            var positions = await _positionRepo.GetAllAsync(
                p => p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                isTracking: false,
                cancellationToken: ct);

            if (mode == "close")
            {
                if (Math.Abs(portfolio.Balance) > 0.001m)
                    throw new InvalidOperationException("Withdraw all remaining cash before closing the portfolio.");
                if (positions.Any(IsActivePosition))
                    throw new InvalidOperationException("Sell or clear all active positions before closing the portfolio.");
                portfolio.Status = "closed";
            }
            else if (mode == "write_off")
            {
                portfolio.Status = "written_off";
            }
            else if (mode == "archive")
            {
                if (string.Equals(portfolio.Status, "closed", StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(portfolio.Status, "written_off", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Closed portfolios cannot be archived.");
                portfolio.Status = "archived";
            }
            else if (mode == "unarchive")
            {
                if (!string.Equals(portfolio.Status, "archived", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Only archived portfolios can be restored.");
                portfolio.Status = "active";
            }

            portfolio.UpdatedAt = DateTime.UtcNow;
            await _accountRepo.UpdateAsync(portfolio, ct);
            await _accountRepo.SaveAsync(ct);

            return await BuildPortfolioSummaryAsync(portfolio, positions, ct);
        }

        public async Task<List<MarketPricePointDto>> GetPositionHistoryAsync(
            string userId,
            int portfolioAccountId,
            int positionId,
            int days = 30,
            CancellationToken ct = default)
        {
            var pos = await _positionRepo.GetAsync(
                p => p.Id == positionId && p.UserId == userId && p.PortfolioAccountId == portfolioAccountId,
                cancellationToken: ct);

            if (pos == null)
                throw new KeyNotFoundException("Portfolio position not found.");

            // Prefer daily market history when at least two real observations exist.
            var liveHistory = await _marketDataService.GetHistoryAsync(
                pos.Symbol, pos.Market, pos.Currency, pos.ExternalId, days, ct);

            if (liveHistory.Count >= 2)
            {
                return liveHistory;
            }

            // When daily history is unavailable, use only dated trades, valuations and quotes.
            var recorded = await _portfolioTxRepo.GetAllAsync(
                t => t.UserId == userId && t.PositionId == positionId && t.UnitPrice.HasValue &&
                     (t.Type == "Valuation" || t.Type == "Buy" || t.Type == "Sell"),
                orderBy: q => q.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id),
                cancellationToken: ct);

            var points = recorded
                .Select(t => new MarketPricePointDto
                {
                    Timestamp = t.TransactionDate,
                    Price = t.UnitPrice!.Value,
                    Source = t.Type == "Valuation" ? "manual_valuation" : $"trade_{t.Type.ToLowerInvariant()}"
                })
                .ToList();

            void AddPoint(DateTime? timestamp, decimal? price, string source)
            {
                if (!timestamp.HasValue || !price.HasValue || price.Value <= 0 ||
                    points.Any(p => p.Timestamp == timestamp.Value && p.Price == price.Value))
                    return;
                points.Add(new MarketPricePointDto
                {
                    Timestamp = timestamp.Value,
                    Price = price.Value,
                    Source = source
                });
            }

            AddPoint(pos.ManualValuationUpdatedAt, pos.ManualUnitPrice, "manual_valuation");
            AddPoint(pos.MarketPriceUpdatedAt, pos.CurrentPrice, "market_snapshot");
            foreach (var point in liveHistory)
                AddPoint(point.Timestamp, point.Price, "market_snapshot");

            try
            {
                var quote = await _marketDataService.GetQuoteAsync(
                    pos.Symbol, pos.Market, pos.Currency, pos.ExternalId, ct);
                if (string.Equals(quote.Currency, pos.Currency, StringComparison.OrdinalIgnoreCase) &&
                    quote.PriceStatus != "unavailable")
                    AddPoint(quote.PriceUpdatedAt, quote.Price, "market_snapshot");
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                _logger.LogDebug(ex, "Current quote unavailable for portfolio position {PositionId}", positionId);
            }

            return points.OrderBy(p => p.Timestamp).ToList();
        }

        public async Task<PortfolioMigrationResultDto> MigrateLegacyStocksCryptoAsync(
            string userId,
            CancellationToken ct = default)
        {
            var legacyAccounts = await _accountRepo.GetAllAsync(
                a => a.UserId == userId &&
                     a.Type == "investment" &&
                     (a.PropertyCategory == "stocks_crypto" || a.PropertyCategory == "stocksCrypto"),
                isTracking: true,
                cancellationToken: ct);

            var result = new PortfolioMigrationResultDto();
            if (legacyAccounts.Count == 0)
                return result;

            await using var dbTx = await _accountRepo.BeginTransactionAsync(ct);
            try
            {
                foreach (var legacy in legacyAccounts)
                {
                    var existingPositions = await _positionRepo.AnyAsync(
                        p => p.PortfolioAccountId == legacy.Id,
                        ct);

                    if (existingPositions)
                    {
                        result.SkippedCount++;
                        continue;
                    }

                    var legacyValue = legacy.Balance + legacy.PendingCapitalAdjustment;
                    var hasCost = legacy.PurchasePrice.HasValue && legacy.PurchasePrice.Value > 0;
                    var broker = MapLegacyBroker(legacy.InvestmentPlatform);
                    var market = MapLegacyMarket(legacy.InvestmentPlatform);

                    legacy.Type = "portfolio";
                    legacy.InvestmentPlatform = broker;
                    legacy.PropertyCategory = null;
                    legacy.Balance = 0m; // Legacy asset value moves into position without double-counting cash
                    legacy.PendingCapitalAdjustment = 0m;
                    legacy.UpdatedAt = DateTime.UtcNow;

                    var pos = new PortfolioPosition
                    {
                        UserId = userId,
                        PortfolioAccountId = legacy.Id,
                        Symbol = ExtractLegacySymbol(legacy.Name),
                        Name = legacy.Name,
                        AssetClass = market == "CRYPTO" ? "crypto" : "stock",
                        Market = market,
                        Currency = legacy.Currency,
                        Quantity = 1m,
                        IsQuantityEstimated = false,
                        AverageCostPerUnit = hasCost ? legacy.PurchasePrice!.Value : null,
                        HasKnownCostBasis = hasCost,
                        CurrentPrice = legacyValue,
                        ManualMarketValue = legacyValue,
                        PriceStatus = "manual",
                        PriceSource = "legacy_migration",
                        PriceUpdatedAt = legacy.UpdatedAt,
                        CreatedAt = DateTime.UtcNow,
                        UpdatedAt = DateTime.UtcNow
                    };
                    await _positionRepo.CreateAsync(pos, ct);
                    await _positionRepo.SaveAsync(ct);

                    await _portfolioTxRepo.CreateAsync(new PortfolioTransaction
                    {
                        UserId = userId,
                        PortfolioAccountId = legacy.Id,
                        PositionId = pos.Id,
                        Type = "Buy",
                        Quantity = 1m,
                        UnitPrice = hasCost ? legacy.PurchasePrice!.Value : null,
                        GrossAmount = hasCost ? legacy.PurchasePrice!.Value : legacyValue,
                        FeeAmount = 0m,
                        Currency = legacy.Currency,
                        UsesPortfolioCash = false,
                        ExecutionExchangeRate = 1.0m,
                        TransactionDate = legacy.CreatedAt,
                        Note = "Migrated from legacy Stocks & Crypto account (complete quantity/price details when ready).",
                        CreatedAt = DateTime.UtcNow,
                        UpdatedAt = DateTime.UtcNow
                    }, ct);

                    if (hasCost && legacyValue != legacy.PurchasePrice!.Value)
                    {
                        await _portfolioTxRepo.CreateAsync(new PortfolioTransaction
                        {
                            UserId = userId,
                            PortfolioAccountId = legacy.Id,
                            PositionId = pos.Id,
                            Type = "Valuation",
                            Quantity = 1m,
                            UnitPrice = legacyValue,
                            GrossAmount = legacyValue,
                            FeeAmount = 0m,
                            Currency = legacy.Currency,
                            UsesPortfolioCash = false,
                            ExecutionExchangeRate = 1.0m,
                            TransactionDate = legacy.UpdatedAt ?? DateTime.UtcNow,
                            Note = "Legacy valuation at migration",
                            CreatedAt = DateTime.UtcNow,
                            UpdatedAt = DateTime.UtcNow
                        }, ct);
                    }

                    result.MigratedCount++;
                    result.Details.Add($"Migrated '{legacy.Name}' ({legacyValue:N2} {legacy.Currency}) to portfolio '{broker}'.");
                }

                await _accountRepo.SaveAsync(ct);
                await _accountRepo.CommitTransactionAsync(ct);
                return result;
            }
            catch
            {
                await _accountRepo.RollbackTransactionAsync(ct);
                throw;
            }
        }

        public async Task<PortfolioMigrationResultDto> BackfillPortfolioRealizedPnLAsync(
            string? userId = null,
            CancellationToken ct = default)
        {
            var positions = await _positionRepo.GetAllAsync(
                p => userId == null || p.UserId == userId,
                includeProperties: "PortfolioAccount",
                isTracking: true,
                cancellationToken: ct);

            var result = new PortfolioMigrationResultDto();
            foreach (var pos in positions)
            {
                var portfolioCurrency = pos.PortfolioAccount?.Currency ?? pos.Currency;
                var sells = await _portfolioTxRepo.GetAllAsync(
                    t => t.PositionId == pos.Id && !t.IsDeleted && t.Type == "Sell",
                    isTracking: true,
                    cancellationToken: ct);

                if (sells.Count == 0)
                {
                    if (!pos.HasCompleteRealizedPnLConversion ||
                        pos.RealizedPnLInPortfolioCurrency != 0m ||
                        pos.HasUnknownCostRealizedPnL)
                    {
                        pos.RealizedPnL = 0m;
                        pos.RealizedPnLInPortfolioCurrency = 0m;
                        pos.HasCompleteRealizedPnLConversion = true;
                        pos.HasUnknownCostRealizedPnL = false;
                        pos.UpdatedAt = DateTime.UtcNow;
                        result.MigratedCount++;
                    }
                    else
                    {
                        result.SkippedCount++;
                    }
                    continue;
                }

                foreach (var t in sells)
                {
                    if (t.RealizedFxRateToPortfolio.HasValue && t.RealizedFxRateToPortfolio.Value > 0)
                        continue;

                    if (string.Equals(t.Currency, portfolioCurrency, StringComparison.OrdinalIgnoreCase))
                    {
                        t.RealizedFxRateToPortfolio = 1.0m;
                    }
                    else if (t.UsesPortfolioCash || string.Equals(t.FundingAccountCurrency, portfolioCurrency, StringComparison.OrdinalIgnoreCase))
                    {
                        var netProceeds = t.GrossAmount - t.FeeAmount;
                        if (t.FundingAccountAmount.HasValue && t.FundingAccountAmount.Value > 0 && netProceeds > 0)
                        {
                            t.RealizedFxRateToPortfolio = Math.Round(t.FundingAccountAmount.Value / netProceeds, 6, MidpointRounding.AwayFromZero);
                        }
                        else if (t.ExecutionExchangeRate > 0)
                        {
                            t.RealizedFxRateToPortfolio = Math.Round(1m / t.ExecutionExchangeRate, 6, MidpointRounding.AwayFromZero);
                        }
                    }
                }

                await _portfolioTxRepo.SaveAsync(ct);
                await RecalculatePositionFromTransactionsAsync(pos, ct);
                result.MigratedCount++;
            }

            await _positionRepo.SaveAsync(ct);
            return result;
        }

        // --- Helpers ---

        private async Task<Account> RequirePortfolioAccountAsync(string userId, int id, bool isTracking, CancellationToken ct)
        {
            var acc = await _accountRepo.GetAsync(
                a => a.Id == id && a.UserId == userId && a.Type == "portfolio",
                isTracking: isTracking,
                cancellationToken: ct);
            return acc ?? throw new KeyNotFoundException("Investment portfolio not found.");
        }

        private async Task<Account> RequireLiquidAccountAsync(string userId, int id, CancellationToken ct)
        {
            var acc = await _accountRepo.GetAsync(
                a => a.Id == id && a.UserId == userId,
                isTracking: true,
                cancellationToken: ct);

            if (acc == null || !CreditCardService.IsLiquidPaymentAccount(acc))
                throw new ArgumentException("Selected funding account must be an active liquid account (cash, bank, or ewallet).");

            return acc;
        }

        private static (decimal FundingAmount, decimal ExchangeRate) ResolveFx(
            decimal portfolioAmount,
            string portfolioCurrency,
            string fundingCurrency,
            decimal? requestedFundingAmount,
            decimal? requestedExchangeRate)
        {
            if (string.Equals(portfolioCurrency, fundingCurrency, StringComparison.OrdinalIgnoreCase))
            {
                return (Math.Round(portfolioAmount, 2), 1.0m);
            }

            if (requestedFundingAmount.HasValue && requestedFundingAmount.Value > 0 &&
                requestedExchangeRate.HasValue && requestedExchangeRate.Value > 0)
            {
                var expected = Math.Round(requestedFundingAmount.Value * requestedExchangeRate.Value, 2);
                if (Math.Abs(expected - portfolioAmount) > Math.Max(1.0m, portfolioAmount * 0.02m))
                    throw new ArgumentException("Provided funding amount and execution exchange rate are inconsistent.");

                return (Math.Round(requestedFundingAmount.Value, 2), requestedExchangeRate.Value);
            }

            if (requestedFundingAmount.HasValue && requestedFundingAmount.Value > 0)
            {
                var rate = Math.Round(portfolioAmount / requestedFundingAmount.Value, 6);
                return (Math.Round(requestedFundingAmount.Value, 2), rate);
            }

            if (requestedExchangeRate.HasValue && requestedExchangeRate.Value > 0)
            {
                var amt = Math.Round(portfolioAmount / requestedExchangeRate.Value, 2);
                return (amt, requestedExchangeRate.Value);
            }

            throw new ArgumentException($"Cross-currency transfer ({fundingCurrency} -> {portfolioCurrency}) requires an execution exchange rate or funding amount.");
        }

        private async Task RecalculatePositionFromTransactionsAsync(PortfolioPosition position, CancellationToken ct)
        {
            var trades = await _portfolioTxRepo.GetAllAsync(
                t => t.PositionId == position.Id && !t.IsDeleted &&
                     (t.Type == "Buy" || t.Type == "Sell" || t.Type == "OpeningHolding" || t.Type == "Valuation"),
                isTracking: true,
                orderBy: q => q.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id),
                cancellationToken: ct);

            decimal qty = 0m;
            decimal? avgCost = null;
            bool hasKnownCost = trades.Any(t => t.Type == "Buy" || t.Type == "OpeningHolding");
            bool isQuantityUnknown = false;
            decimal? manualUnitPrice = null;
            decimal? manualMarketValue = null;
            DateTime? manualValUpdatedAt = null;
            decimal realized = 0m;
            decimal realizedPortfolio = 0m;
            bool hasCompleteRealizedConversion = true;
            bool hasUnknownCostSell = false;

            foreach (var t in trades)
            {
                if (t.Type == "OpeningHolding")
                {
                    if (t.Quantity.HasValue && t.Quantity.Value > 0)
                    {
                        isQuantityUnknown = false;
                        qty += t.Quantity.Value;
                        if (t.UnitPrice.HasValue)
                        {
                            var buyTotalCost = (t.Quantity.Value * t.UnitPrice.Value) + t.FeeAmount;
                            hasKnownCost = true;
                            avgCost = Math.Round(buyTotalCost / t.Quantity.Value, 6);
                        }
                        else
                        {
                            hasKnownCost = false;
                            avgCost = null;
                            if (t.GrossAmount > 0)
                            {
                                manualUnitPrice = Math.Round(t.GrossAmount / t.Quantity.Value, 6);
                                manualMarketValue = Math.Round(qty * manualUnitPrice.Value, 2);
                                manualValUpdatedAt = t.TransactionDate;
                            }
                        }
                    }
                    else
                    {
                        isQuantityUnknown = true;
                        hasKnownCost = false;
                        avgCost = null;
                        if (t.GrossAmount > 0)
                        {
                            manualMarketValue = t.GrossAmount;
                            manualValUpdatedAt = t.TransactionDate;
                        }
                    }
                }
                else if (t.Type == "Valuation")
                {
                    if (t.UnitPrice.HasValue)
                    {
                        manualUnitPrice = t.UnitPrice.Value;
                        manualMarketValue = qty > 0 ? Math.Round(qty * manualUnitPrice.Value, 2) : t.GrossAmount;
                    }
                    else if (t.GrossAmount >= 0)
                    {
                        manualMarketValue = t.GrossAmount;
                        if (!isQuantityUnknown && qty > 0)
                        {
                            manualUnitPrice = Math.Round(t.GrossAmount / qty, 6);
                        }
                    }
                    manualValUpdatedAt = t.TransactionDate;
                }
                else if (t.Type == "Buy")
                {
                    isQuantityUnknown = false;
                    var buyQty = t.Quantity ?? 1m;
                    if (t.UnitPrice.HasValue && t.Quantity.HasValue && t.Quantity.Value > 0)
                    {
                        var buyTotalCost = (buyQty * t.UnitPrice.Value) + t.FeeAmount;
                        if (qty == 0m)
                        {
                            // New ownership cycle starts with known cost basis
                            hasKnownCost = true;
                            avgCost = Math.Round(buyTotalCost / buyQty, 6);
                        }
                        else if (hasKnownCost && avgCost.HasValue)
                        {
                            avgCost = Math.Round(((qty * avgCost.Value) + buyTotalCost) / (qty + buyQty), 6);
                        }
                    }
                    else
                    {
                        hasKnownCost = false;
                        avgCost = null;
                    }

                    qty += buyQty;
                    if (manualUnitPrice.HasValue)
                    {
                        manualMarketValue = Math.Round(qty * manualUnitPrice.Value, 2);
                    }
                }
                else if (t.Type == "Sell")
                {
                    var sellQty = t.Quantity ?? 0m;
                    if (sellQty > qty + 0.00000001m)
                        throw new InvalidOperationException("Trade edit/delete results in negative position quantity.");

                    if (hasKnownCost && avgCost.HasValue && t.UnitPrice.HasValue)
                    {
                        var txRealized = Math.Round(((t.UnitPrice.Value - avgCost.Value) * sellQty) - t.FeeAmount, 2);
                        t.RealizedPnL = txRealized;
                        realized += txRealized;

                        if (t.RealizedFxRateToPortfolio.HasValue && t.RealizedFxRateToPortfolio.Value > 0)
                        {
                            var txRealizedPort = Math.Round(txRealized * t.RealizedFxRateToPortfolio.Value, 2, MidpointRounding.AwayFromZero);
                            t.RealizedPnLInPortfolioCurrency = txRealizedPort;
                            realizedPortfolio += txRealizedPort;
                        }
                        else
                        {
                            t.RealizedPnLInPortfolioCurrency = null;
                            hasCompleteRealizedConversion = false;
                        }
                    }
                    else
                    {
                        t.RealizedPnL = null;
                        t.RealizedPnLInPortfolioCurrency = null;
                        hasUnknownCostSell = true;
                    }

                    qty = Math.Max(0m, qty - sellQty);
                    if (qty == 0m)
                    {
                        avgCost = null;
                    }
                    // Preserve ManualUnitPrice (never overwrite with Sell.UnitPrice); recompute ManualMarketValue for remaining qty
                    if (manualUnitPrice.HasValue)
                    {
                        manualMarketValue = Math.Round(qty * manualUnitPrice.Value, 2);
                    }
                }
            }

            position.IsQuantityUnknown = isQuantityUnknown;
            position.Quantity = isQuantityUnknown ? 0m : qty;
            position.AverageCostPerUnit = avgCost;
            position.HasKnownCostBasis = hasKnownCost && (qty == 0m || avgCost.HasValue);
            position.ManualUnitPrice = manualUnitPrice;
            position.ManualMarketValue = manualMarketValue;
            position.ManualValuationUpdatedAt = manualValUpdatedAt;
            if (manualValUpdatedAt.HasValue && (!position.MarketPriceUpdatedAt.HasValue || manualValUpdatedAt.Value > position.MarketPriceUpdatedAt.Value))
            {
                position.PriceStatus = "manual";
                position.PriceSource = "manual";
                position.PriceUpdatedAt = manualValUpdatedAt.Value;
            }
            position.RealizedPnL = Math.Round(realized, 2);
            position.RealizedPnLInPortfolioCurrency = (hasCompleteRealizedConversion && !hasUnknownCostSell)
                ? Math.Round(realizedPortfolio, 2)
                : null;
            position.HasCompleteRealizedPnLConversion = hasCompleteRealizedConversion;
            position.HasUnknownCostRealizedPnL = hasUnknownCostSell;
            position.UpdatedAt = DateTime.UtcNow;

            await _portfolioTxRepo.SaveAsync(ct);
            await _positionRepo.SaveAsync(ct);
        }

        private async Task ReverseCashEffectsAsync(
            Account portfolio,
            PortfolioTransaction pTx,
            bool deleteLinkedWalletTx,
            CancellationToken ct)
        {
            if (pTx.Type == "TopUp" || pTx.Type == "Buy")
            {
                if (pTx.Type == "TopUp")
                {
                    portfolio.Balance -= pTx.GrossAmount;
                }
                else if (pTx.UsesPortfolioCash)
                {
                    var cashReversed = pTx.FundingAccountAmount ?? (pTx.GrossAmount + pTx.FeeAmount);
                    portfolio.Balance += cashReversed;
                }

                if (pTx.FundingAccountId.HasValue && pTx.FundingAccountAmount.HasValue)
                {
                    var fundingAcc = await _accountRepo.GetAsync(a => a.Id == pTx.FundingAccountId.Value, isTracking: true, cancellationToken: ct);
                    if (fundingAcc != null)
                    {
                        fundingAcc.Balance += pTx.FundingAccountAmount.Value;
                        fundingAcc.UpdatedAt = DateTime.UtcNow;
                    }
                }
            }
            else if (pTx.Type == "Withdraw" || pTx.Type == "Sell")
            {
                if (pTx.Type == "Withdraw")
                {
                    portfolio.Balance += pTx.GrossAmount;
                }
                else if (pTx.UsesPortfolioCash)
                {
                    var cashReversed = pTx.FundingAccountAmount ?? (pTx.GrossAmount - pTx.FeeAmount);
                    portfolio.Balance -= cashReversed;
                }

                if (pTx.FundingAccountId.HasValue && pTx.FundingAccountAmount.HasValue)
                {
                    var destAcc = await _accountRepo.GetAsync(a => a.Id == pTx.FundingAccountId.Value, isTracking: true, cancellationToken: ct);
                    if (destAcc != null)
                    {
                        destAcc.Balance -= pTx.FundingAccountAmount.Value;
                        destAcc.UpdatedAt = DateTime.UtcNow;
                    }
                }
            }

            portfolio.UpdatedAt = DateTime.UtcNow;

            if (deleteLinkedWalletTx && pTx.WalletTransactionId.HasValue)
            {
                var wTx = await _walletTxRepo.GetAsync(w => w.Id == pTx.WalletTransactionId.Value, isTracking: true, cancellationToken: ct);
                if (wTx != null)
                {
                    wTx.IsDeleted = true;
                    wTx.UpdatedAt = DateTime.UtcNow;
                    await _walletTxRepo.SaveAsync(ct);
                }
            }
        }

        private async Task ReapplyCashEffectsAsync(
            Account portfolio,
            PortfolioTransaction pTx,
            decimal? newFundingAmount,
            decimal? newExchangeRate,
            CancellationToken ct)
        {
            var netPortfolioCash = pTx.Type switch
            {
                "TopUp" => pTx.GrossAmount,
                "Withdraw" => pTx.GrossAmount,
                "Buy" => pTx.GrossAmount + pTx.FeeAmount,
                "Sell" => pTx.GrossAmount - pTx.FeeAmount,
                _ => pTx.GrossAmount
            };

            if (pTx.Type == "TopUp")
            {
                portfolio.Balance += netPortfolioCash;
            }
            else if (pTx.Type == "Withdraw")
            {
                if (portfolio.Balance < netPortfolioCash)
                    throw new InvalidOperationException("Insufficient cash inside portfolio after edit.");
                portfolio.Balance -= netPortfolioCash;
            }
            else if (pTx.UsesPortfolioCash)
            {
                var fxToUse = newExchangeRate ?? (pTx.ExecutionExchangeRate > 0 ? pTx.ExecutionExchangeRate : (decimal?)null);
                var (cashAmt, cashFx) = await ResolveTradeFxWithFallbackAsync(
                    netPortfolioCash,
                    pTx.Currency,
                    portfolio.Currency,
                    newFundingAmount,
                    fxToUse);

                pTx.FundingAccountAmount = cashAmt;
                pTx.FundingAccountCurrency = portfolio.Currency;
                pTx.ExecutionExchangeRate = cashFx;

                if (pTx.Type == "Buy")
                {
                    if (portfolio.Balance < cashAmt)
                        throw new InvalidOperationException("Insufficient cash inside portfolio after edit.");
                    portfolio.Balance -= cashAmt;
                }
                else if (pTx.Type == "Sell")
                {
                    if (netPortfolioCash < 0)
                        throw new ArgumentException("Fees cannot exceed gross sell proceeds.");
                    portfolio.Balance += cashAmt;
                    if (netPortfolioCash > 0)
                    {
                        pTx.RealizedFxRateToPortfolio = string.Equals(pTx.Currency, portfolio.Currency, StringComparison.OrdinalIgnoreCase)
                            ? 1.0m
                            : Math.Round(cashAmt / netPortfolioCash, 6, MidpointRounding.AwayFromZero);
                    }
                    else if (cashFx > 0)
                    {
                        pTx.RealizedFxRateToPortfolio = string.Equals(pTx.Currency, portfolio.Currency, StringComparison.OrdinalIgnoreCase)
                            ? 1.0m
                            : Math.Round(1m / cashFx, 6, MidpointRounding.AwayFromZero);
                    }
                }
            }

            if (pTx.FundingAccountId.HasValue)
            {
                var fundingAcc = await RequireLiquidAccountAsync(portfolio.UserId, pTx.FundingAccountId.Value, ct);
                var fxToUse = newExchangeRate ?? (pTx.ExecutionExchangeRate > 0 ? pTx.ExecutionExchangeRate : (decimal?)null);
                var sourceCurrency = (pTx.Type == "TopUp" || pTx.Type == "Withdraw") ? portfolio.Currency : pTx.Currency;
                var (fundingAmt, fx) = await ResolveTradeFxWithFallbackAsync(
                    netPortfolioCash,
                    sourceCurrency,
                    fundingAcc.Currency,
                    newFundingAmount,
                    fxToUse);

                pTx.FundingAccountAmount = fundingAmt;
                pTx.FundingAccountCurrency = fundingAcc.Currency;
                pTx.ExecutionExchangeRate = fx;

                if (pTx.Type == "TopUp" || pTx.Type == "Buy")
                {
                    fundingAcc.Balance -= fundingAmt;
                }
                else
                {
                    fundingAcc.Balance += fundingAmt;
                }
                fundingAcc.UpdatedAt = DateTime.UtcNow;

                if (pTx.WalletTransactionId.HasValue)
                {
                    var wTx = await _walletTxRepo.GetAsync(w => w.Id == pTx.WalletTransactionId.Value, isTracking: true, cancellationToken: ct);
                    if (wTx != null)
                    {
                        if (pTx.Type == "TopUp" || pTx.Type == "Buy")
                        {
                            wTx.Amount = fundingAmt;
                            wTx.DestinationAmount = netPortfolioCash;
                        }
                        else
                        {
                            wTx.Amount = netPortfolioCash;
                            wTx.DestinationAmount = fundingAmt;
                        }
                        wTx.ExchangeRate = fx;
                        wTx.TransactionDate = pTx.TransactionDate;
                        wTx.Description = pTx.Note;
                        wTx.UpdatedAt = DateTime.UtcNow;
                        await _walletTxRepo.SaveAsync(ct);
                    }
                }
            }

            portfolio.UpdatedAt = DateTime.UtcNow;
        }

        private async Task<(decimal SettlementAmount, decimal ExchangeRate)> ResolveTradeFxWithFallbackAsync(
            decimal tradeAmount,
            string tradeCurrency,
            string settlementCurrency,
            decimal? requestedSettlementAmount,
            decimal? requestedExchangeRate)
        {
            if (string.Equals(tradeCurrency, settlementCurrency, StringComparison.OrdinalIgnoreCase))
            {
                return (Math.Round(tradeAmount, 2), 1.0m);
            }

            if (requestedSettlementAmount.HasValue || requestedExchangeRate.HasValue)
            {
                return ResolveFx(tradeAmount, tradeCurrency, settlementCurrency, requestedSettlementAmount, requestedExchangeRate);
            }

            // Resolve rate as: 1 settlementCurrency = fx tradeCurrency
            var (fx, _, _) = await ResolveCurrencyPairFxAsync(settlementCurrency, tradeCurrency);
            if (fx.HasValue && fx.Value > 0)
            {
                return (Math.Round(tradeAmount / fx.Value, 2, MidpointRounding.AwayFromZero), fx.Value);
            }

            throw new ArgumentException($"Cross-currency settlement ({settlementCurrency} -> {tradeCurrency}) requires an execution exchange rate or settlement amount.");
        }

        private async Task<(decimal? Rate, string? Source, DateTime? UpdatedAt)> ResolveCurrencyPairFxAsync(
            string fromCurrency,
            string toCurrency)
        {
            var from = string.IsNullOrWhiteSpace(fromCurrency) ? "EGP" : fromCurrency.Trim().ToUpperInvariant();
            var to = string.IsNullOrWhiteSpace(toCurrency) ? "EGP" : toCurrency.Trim().ToUpperInvariant();
            if (string.Equals(from, to, StringComparison.OrdinalIgnoreCase))
            {
                return (1.0m, "same_currency", null);
            }

            if (_currencyRepo != null)
            {
                var currencies = await _currencyRepo.GetAllAsync(c => c.Code == from || c.Code == to);
                var fromEntity = currencies.FirstOrDefault(c => string.Equals(c.Code, from, StringComparison.OrdinalIgnoreCase));
                var toEntity = currencies.FirstOrDefault(c => string.Equals(c.Code, to, StringComparison.OrdinalIgnoreCase));

                decimal? fromToEgp = from == "EGP" ? 1.0m : (fromEntity?.ExchangeRateToEgp > 0 ? fromEntity.ExchangeRateToEgp : null);
                decimal? toToEgp = to == "EGP" ? 1.0m : (toEntity?.ExchangeRateToEgp > 0 ? toEntity.ExchangeRateToEgp : null);

                if (fromToEgp.HasValue && toToEgp.HasValue)
                {
                    var rate = Math.Round(fromToEgp.Value / toToEgp.Value, 6, MidpointRounding.AwayFromZero);
                    var updatedAt = fromEntity?.LastUpdated ?? toEntity?.LastUpdated ?? DateTime.UtcNow;
                    return (rate, "currency_table", updatedAt);
                }
            }

            if (_metalsService != null)
            {
                var rate = await _metalsService.GetExchangeRateAsync(from, to);
                if (rate.HasValue && rate.Value > 0)
                {
                    return (rate.Value, "exchange_rate_feed", DateTime.UtcNow);
                }
            }

            return (null, null, null);
        }

        private async Task<PortfolioSummaryDto> BuildPortfolioSummaryAsync(
            Account portfolio,
            List<PortfolioPosition> positions,
            CancellationToken ct)
        {
            var posDtos = new List<PortfolioPositionDto>();
            var unconvertedCurrencies = new List<string>();
            var unpricedSymbols = new List<string>();
            decimal positionsMarketValue = 0m;
            var status = string.IsNullOrWhiteSpace(portfolio.Status) ? "active" : portfolio.Status.Trim().ToLowerInvariant();
            var isReadOnly = status != "active";

            foreach (var pos in positions)
            {
                var dto = MapPositionDto(pos);
                var isActivePos = IsActivePosition(pos);
                if (isActivePos && dto.ActivePriceSourceType == "unavailable")
                {
                    if (!unpricedSymbols.Contains(dto.Symbol, StringComparer.OrdinalIgnoreCase))
                        unpricedSymbols.Add(dto.Symbol.ToUpperInvariant());
                    dto.IsConvertedToPortfolioCurrency = false;
                    posDtos.Add(dto);
                    continue;
                }

                var (fx, fxSource, fxUpdatedAt) = await ResolveCurrencyPairFxAsync(dto.Currency, portfolio.Currency);
                if (fx.HasValue && fx.Value > 0)
                {
                    dto.IsConvertedToPortfolioCurrency = true;
                    dto.FxRateToPortfolio = fx.Value;
                    dto.FxSource = fxSource;
                    dto.FxUpdatedAt = fxUpdatedAt;
                    dto.ConvertedMarketValue = Math.Round(dto.MarketValue * fx.Value, 2, MidpointRounding.AwayFromZero);
                    dto.ConvertedCostBasis = dto.TotalCostBasis.HasValue
                        ? Math.Round(dto.TotalCostBasis.Value * fx.Value, 2, MidpointRounding.AwayFromZero)
                        : null;
                    positionsMarketValue += dto.ConvertedMarketValue.Value;
                }
                else
                {
                    dto.IsConvertedToPortfolioCurrency = false;
                    dto.FxRateToPortfolio = null;
                    dto.FxSource = null;
                    dto.FxUpdatedAt = null;
                    dto.ConvertedMarketValue = null;
                    dto.ConvertedCostBasis = null;
                    if (isActivePos && !unconvertedCurrencies.Contains(dto.Currency, StringComparer.OrdinalIgnoreCase))
                    {
                        unconvertedCurrencies.Add(dto.Currency.ToUpperInvariant());
                    }
                }
                posDtos.Add(dto);
            }

            var isCompleteValuation = unconvertedCurrencies.Count == 0 && unpricedSymbols.Count == 0;
            var hasFullCostBasis = isCompleteValuation && posDtos.All(p => p.HasKnownCostBasis || (!p.IsQuantityUnknown && p.Quantity == 0));
            decimal? totalCostBasis = hasFullCostBasis
                ? Math.Round(posDtos.Where(p => p.ConvertedCostBasis.HasValue).Sum(p => p.ConvertedCostBasis!.Value), 2)
                : null;
            decimal? unrealizedPnL = hasFullCostBasis && totalCostBasis.HasValue
                ? Math.Round(positionsMarketValue - totalCostBasis.Value, 2)
                : null;
            decimal? unrealizedPct = unrealizedPnL.HasValue && totalCostBasis > 0
                ? Math.Round((unrealizedPnL.Value / totalCostBasis.Value) * 100m, 2)
                : null;

            var unconvertedRealizedCurrencies = posDtos
                .Where(p => !p.HasCompleteRealizedPnLConversion)
                .Select(p => p.Currency.ToUpperInvariant())
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToList();
            var unknownCostRealizedSymbols = posDtos
                .Where(p => p.HasUnknownCostRealizedPnL)
                .Select(p => p.Symbol.ToUpperInvariant())
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToList();

            var hasMissingFx = unconvertedRealizedCurrencies.Count > 0;
            var hasUnknownCost = unknownCostRealizedSymbols.Count > 0;
            var hasCompleteRealized = !hasMissingFx && !hasUnknownCost;

            string? incompleteReason = (hasUnknownCost, hasMissingFx) switch
            {
                (true, true) => "unknown_cost_and_missing_fx",
                (true, false) => "unknown_cost",
                (false, true) => "missing_fx",
                _ => null
            };

            var knownRealizedSum = Math.Round(
                posDtos
                    .Where(p => p.HasCompleteRealizedPnLConversion && !p.HasUnknownCostRealizedPnL && p.RealizedPnLInPortfolioCurrency.HasValue)
                    .Sum(p => p.RealizedPnLInPortfolioCurrency!.Value),
                2);

            // Compute PutIn, TookOut, OpeningValue, SimpleReturn from PortfolioTransactions
            var allTxs = await _portfolioTxRepo.GetAllAsync(
                t => t.PortfolioAccountId == portfolio.Id && !t.IsDeleted,
                includeProperties: "Position",
                orderBy: q => q.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id),
                cancellationToken: ct) ?? new List<PortfolioTransaction>();

            decimal putIn = 0m;
            decimal tookOut = 0m;
            decimal openingValue = 0m;
            bool missingOpeningFx = false;
            bool hasUnknownCostPosition = posDtos.Any(p => !p.HasKnownCostBasis && (p.IsQuantityUnknown || p.Quantity > 0)) || hasUnknownCost;
            bool hasTopUpRow = false;

            foreach (var tx in allTxs)
            {
                var txMode = string.IsNullOrWhiteSpace(tx.SettlementMode) ? InferSettlementMode(tx) : tx.SettlementMode;
                if (tx.Type == "TopUp")
                {
                    hasTopUpRow = true;
                    putIn += tx.GrossAmount;
                }
                else if (tx.Type == "Withdraw")
                {
                    tookOut += tx.GrossAmount;
                }
                else if (tx.Type == "Buy")
                {
                    if (txMode == "liquid_account")
                    {
                        var amtPort = await ConvertTxAmountToPortfolioAsync(tx.GrossAmount + tx.FeeAmount, tx, portfolio.Currency);
                        if (amtPort.HasValue) putIn += amtPort.Value;
                        else missingOpeningFx = true;
                    }
                    else if (txMode == "already_owned")
                    {
                        if (tx.UnitPrice.HasValue && tx.HasHistoricalFxRate)
                        {
                            var amtPort = await ConvertTxAmountToPortfolioAsync(tx.GrossAmount + tx.FeeAmount, tx, portfolio.Currency);
                            if (amtPort.HasValue) putIn += amtPort.Value;
                            else missingOpeningFx = true;
                        }
                        else if (tx.UnitPrice.HasValue && !tx.HasHistoricalFxRate)
                        {
                            missingOpeningFx = true;
                        }
                        else
                        {
                            var amtPort = await ConvertCurrentAmountToPortfolioAsync(tx.GrossAmount, tx.Currency, portfolio.Currency);
                            if (amtPort.HasValue) openingValue += amtPort.Value;
                        }
                    }
                }
                else if (tx.Type == "OpeningHolding")
                {
                    if (tx.UnitPrice.HasValue && tx.HasHistoricalFxRate)
                    {
                        var amtPort = await ConvertTxAmountToPortfolioAsync(tx.GrossAmount + tx.FeeAmount, tx, portfolio.Currency);
                        if (amtPort.HasValue) putIn += amtPort.Value;
                        else missingOpeningFx = true;
                    }
                    else if (tx.UnitPrice.HasValue && !tx.HasHistoricalFxRate)
                    {
                        missingOpeningFx = true;
                    }
                    else
                    {
                        var amtPort = await ConvertCurrentAmountToPortfolioAsync(tx.GrossAmount, tx.Currency, portfolio.Currency);
                        if (amtPort.HasValue) openingValue += amtPort.Value;
                    }
                }
                else if (tx.Type == "Sell" && txMode == "liquid_account")
                {
                    var net = Math.Max(0m, tx.GrossAmount - tx.FeeAmount);
                    var amtPort = await ConvertTxAmountToPortfolioAsync(net, tx, portfolio.Currency);
                    if (amtPort.HasValue) tookOut += amtPort.Value;
                }
            }

            // Legacy fallback ONLY when portfolio has InitialBalance > 0 and zero TopUp rows
            if (!hasTopUpRow && portfolio.InitialBalance > 0)
            {
                putIn += portfolio.InitialBalance;
            }

            putIn = Math.Round(putIn, 2);
            tookOut = Math.Round(tookOut, 2);
            openingValue = Math.Round(openingValue, 2);

            var knownTotalValue = Math.Round(portfolio.Balance + positionsMarketValue, 2);
            decimal? worthNow = isCompleteValuation ? knownTotalValue : null;

            string? returnIncompleteReason = null;
            if (!isCompleteValuation) returnIncompleteReason = "partial_valuation";
            else if (hasUnknownCostPosition && missingOpeningFx) returnIncompleteReason = "unknown_cost_and_missing_fx";
            else if (hasUnknownCostPosition) returnIncompleteReason = "unknown_cost";
            else if (missingOpeningFx) returnIncompleteReason = "missing_historical_fx";
            else if (openingValue > 0) returnIncompleteReason = "unknown_cost";

            decimal? simpleReturn = null;
            decimal? simpleReturnPct = null;
            if (returnIncompleteReason == null && worthNow.HasValue && putIn > 0)
            {
                simpleReturn = Math.Round(worthNow.Value + tookOut - putIn, 2);
                simpleReturnPct = Math.Round((simpleReturn.Value / putIn) * 100m, 2);
            }

            var (chartSeries, tradeMarkers) = await BuildPortfolioChartSeriesAsync(portfolio, positions, allTxs, ct);

            return new PortfolioSummaryDto
            {
                AccountId = portfolio.Id,
                Name = portfolio.Name,
                BrokerPlatform = portfolio.InvestmentPlatform ?? "Other",
                Currency = portfolio.Currency,
                CashBalance = Math.Round(portfolio.Balance, 2),
                PositionsMarketValue = Math.Round(positionsMarketValue, 2),
                TotalValue = knownTotalValue,
                KnownTotalValue = knownTotalValue,
                WorthNow = worthNow,
                PutIn = putIn,
                TookOut = tookOut,
                OpeningValue = openingValue,
                SimpleReturn = simpleReturn,
                SimpleReturnPercent = simpleReturnPct,
                ReturnIncompleteReason = returnIncompleteReason,
                Status = status,
                IsReadOnly = isReadOnly,
                TotalCostBasis = totalCostBasis,
                HasFullCostBasis = hasFullCostBasis,
                UnrealizedPnL = unrealizedPnL,
                UnrealizedPnLPercent = unrealizedPct,
                RealizedPnL = hasCompleteRealized ? knownRealizedSum : null,
                KnownRealizedPnL = knownRealizedSum,
                RealizedPnLStatus = hasCompleteRealized ? "complete" : "partial",
                RealizedPnLIncompleteReason = incompleteReason,
                UnconvertedRealizedCurrencies = unconvertedRealizedCurrencies,
                UnknownCostRealizedSymbols = unknownCostRealizedSymbols,
                PositionCount = positions.Count(IsActivePosition),
                ExcludeFromTotal = portfolio.ExcludeFromTotal,
                ValuationStatus = isCompleteValuation ? "complete" : "partial",
                UnconvertedCurrencies = unconvertedCurrencies,
                UnpricedSymbols = unpricedSymbols,
                Positions = posDtos,
                ChartSeries = chartSeries,
                TradeMarkers = tradeMarkers
            };
        }

        private static PortfolioPositionDto MapPositionDto(PortfolioPosition p)
        {
            var (marketValue, sourceType) = ResolvePositionValuation(p);

            decimal? totalCost = p.HasKnownCostBasis && p.AverageCostPerUnit.HasValue
                ? Math.Round(p.Quantity * p.AverageCostPerUnit.Value, 2)
                : null;

            decimal? unrealized = totalCost.HasValue && sourceType != "unavailable" && sourceType != "cost_basis"
                ? Math.Round(marketValue - totalCost.Value, 2)
                : null;

            decimal? unrealizedPct = unrealized.HasValue && totalCost > 0
                ? Math.Round((unrealized.Value / totalCost.Value) * 100m, 2)
                : null;

            return new PortfolioPositionDto
            {
                Id = p.Id,
                PortfolioAccountId = p.PortfolioAccountId,
                Symbol = p.Symbol,
                Name = p.Name,
                ExternalId = p.ExternalId,
                AssetClass = p.AssetClass,
                Market = p.Market,
                Currency = p.Currency,
                Quantity = p.Quantity,
                IsQuantityEstimated = p.IsQuantityEstimated,
                IsQuantityUnknown = p.IsQuantityUnknown,
                IsQuantityConfirmed = p.IsQuantityConfirmed,
                AverageCostPerUnit = p.AverageCostPerUnit,
                HasKnownCostBasis = p.HasKnownCostBasis,
                CurrentPrice = p.CurrentPrice,
                MarketPriceUpdatedAt = p.MarketPriceUpdatedAt,
                ManualMarketValue = p.ManualMarketValue,
                ManualUnitPrice = p.ManualUnitPrice,
                ManualValuationUpdatedAt = p.ManualValuationUpdatedAt,
                UserReportedChange = p.UserReportedChange,
                ActivePriceSourceType = sourceType,
                MarketValue = marketValue,
                TotalCostBasis = totalCost,
                UnrealizedPnL = unrealized,
                UnrealizedPnLPercent = unrealizedPct,
                RealizedPnL = p.RealizedPnL,
                RealizedPnLInPortfolioCurrency = p.RealizedPnLInPortfolioCurrency,
                HasCompleteRealizedPnLConversion = p.HasCompleteRealizedPnLConversion,
                HasUnknownCostRealizedPnL = p.HasUnknownCostRealizedPnL,
                PriceStatus = p.PriceStatus,
                PriceSource = p.PriceSource,
                PriceUpdatedAt = p.PriceUpdatedAt
            };
        }

        private static TimeSpan ResolveUnknownTimestampCacheTtl(string? market)
        {
            var m = (market ?? "").Trim().ToUpperInvariant();
            var now = DateTime.UtcNow;
            if (m is "TADAWUL" or "KSA" or "SAU" or "SAUDI" or "XSAU")
            {
                var open = now.DayOfWeek is >= DayOfWeek.Sunday and <= DayOfWeek.Thursday &&
                           now.TimeOfDay >= TimeSpan.FromHours(7.0) &&
                           now.TimeOfDay <= TimeSpan.FromHours(12.35);
                return open ? TimeSpan.FromMinutes(15) : TimeSpan.FromHours(6);
            }
            if (m is "US" or "NASDAQ" or "NYSE" or "AMEX" or "BATS")
            {
                var open = now.DayOfWeek is >= DayOfWeek.Monday and <= DayOfWeek.Friday &&
                           now.TimeOfDay >= TimeSpan.FromHours(14.5) &&
                           now.TimeOfDay <= TimeSpan.FromHours(21.0);
                return open ? TimeSpan.FromMinutes(15) : TimeSpan.FromHours(6);
            }
            return TimeSpan.FromMinutes(15);
        }

        private static bool IsMarketPriceTooStale(
            string? market,
            string? priceStatus,
            DateTime? marketUpdatedUtc,
            DateTime? marketFetchedAtUtc)
        {
            if (string.Equals(priceStatus, "manual", StringComparison.OrdinalIgnoreCase))
                return false;

            if (marketUpdatedUtc.HasValue)
            {
                var maxAge = string.Equals(market, "CRYPTO", StringComparison.OrdinalIgnoreCase)
                    ? TimeSpan.FromHours(24)
                    : TimeSpan.FromDays(5);
                return DateTime.UtcNow - marketUpdatedUtc.Value > maxAge;
            }

            // Unknown source timestamp: cached is always stale; live/delayed expires after the fetch cache TTL
            if (string.Equals(priceStatus, "cached", StringComparison.OrdinalIgnoreCase) || !marketFetchedAtUtc.HasValue)
                return true;

            return DateTime.UtcNow - marketFetchedAtUtc.Value > ResolveUnknownTimestampCacheTtl(market);
        }

        private static (decimal MarketValue, string SourceType) ResolvePositionValuation(PortfolioPosition p)
        {
            if (p.IsDeleted) return (0m, "unavailable");
            if (p.IsQuantityUnknown)
            {
                if (p.ManualMarketValue.HasValue && p.ManualMarketValue.Value > 0)
                    return (Math.Round(p.ManualMarketValue.Value, 2, MidpointRounding.AwayFromZero), "manual");
                return (0m, "unavailable");
            }
            if (p.Quantity <= 0) return (0m, "unavailable");

            var marketUpdated = p.MarketPriceUpdatedAt ?? (p.CurrentPrice.HasValue && p.PriceStatus != "manual" ? p.PriceUpdatedAt : null);
            var manualUpdated = p.ManualValuationUpdatedAt ?? (p.PriceStatus == "manual" ? p.PriceUpdatedAt : null);
            var marketStale = IsMarketPriceTooStale(p.Market, p.PriceStatus, marketUpdated, p.MarketPriceFetchedAtUtc);

            if (p.CurrentPrice.HasValue && !marketStale && (!p.ManualUnitPrice.HasValue || (marketUpdated.HasValue && (!manualUpdated.HasValue || marketUpdated.Value >= manualUpdated.Value))))
            {
                return (Math.Round(p.Quantity * p.CurrentPrice.Value, 2, MidpointRounding.AwayFromZero), "market");
            }
            if (p.ManualUnitPrice.HasValue)
            {
                return (Math.Round(p.Quantity * p.ManualUnitPrice.Value, 2, MidpointRounding.AwayFromZero), "manual");
            }
            if (p.ManualMarketValue.HasValue)
            {
                return (Math.Round(p.ManualMarketValue.Value, 2, MidpointRounding.AwayFromZero), "manual");
            }
            if (p.HasKnownCostBasis && p.AverageCostPerUnit.HasValue && !p.CurrentPrice.HasValue)
            {
                return (Math.Round(p.Quantity * p.AverageCostPerUnit.Value, 2, MidpointRounding.AwayFromZero), "cost_basis");
            }
            return (0m, "unavailable");
        }

        private static bool IsActivePosition(PortfolioPosition p)
            => !p.IsDeleted && (p.Quantity > 0 || (p.IsQuantityUnknown && (p.ManualMarketValue ?? 0m) > 0m));

        private static void RequireActivePortfolioForMutation(Account portfolio)
        {
            var status = string.IsNullOrWhiteSpace(portfolio.Status) ? "active" : portfolio.Status.Trim().ToLowerInvariant();
            if (status != "active")
                throw new InvalidOperationException("Portfolio is archived or closed and its transactions are locked.");
        }

        private static string InferSettlementMode(PortfolioTransaction t) => t.Type switch
        {
            "TopUp" => t.FundingAccountId.HasValue ? "liquid_account" : "opening_cash",
            "Withdraw" => "liquid_account",
            "Buy" => t.UsesPortfolioCash ? "portfolio_cash" : (t.FundingAccountId.HasValue ? "liquid_account" : "already_owned"),
            "Sell" => t.UsesPortfolioCash ? "portfolio_cash" : "liquid_account",
            "OpeningHolding" => "already_owned",
            "Valuation" => "valuation_only",
            _ => "portfolio_cash"
        };

        private async Task<decimal?> ConvertTxAmountToPortfolioAsync(decimal nativeAmt, PortfolioTransaction tx, string portfolioCurrency)
        {
            if (string.Equals(tx.Currency, portfolioCurrency, StringComparison.OrdinalIgnoreCase))
                return Math.Round(nativeAmt, 2);
            if (string.Equals(tx.FundingAccountCurrency, portfolioCurrency, StringComparison.OrdinalIgnoreCase) && tx.FundingAccountAmount.HasValue)
                return Math.Round(tx.FundingAccountAmount.Value, 2);
            if (tx.RealizedFxRateToPortfolio.HasValue && tx.RealizedFxRateToPortfolio.Value > 0)
                return Math.Round(nativeAmt * tx.RealizedFxRateToPortfolio.Value, 2);
            if (tx.HasHistoricalFxRate && tx.ExecutionExchangeRate > 0 && !tx.UsesPortfolioCash && tx.FundingAccountId == null)
                return Math.Round(nativeAmt * tx.ExecutionExchangeRate, 2);
            return null;
        }

        private async Task<decimal?> ConvertCurrentAmountToPortfolioAsync(decimal nativeAmt, string fromCurrency, string portfolioCurrency)
        {
            var (fx, _, _) = await ResolveCurrencyPairFxAsync(fromCurrency, portfolioCurrency);
            return fx.HasValue && fx.Value > 0
                ? Math.Round(nativeAmt * fx.Value, 2, MidpointRounding.AwayFromZero)
                : null;
        }

        private async Task<(List<PortfolioChartPointDto> Series, List<PortfolioChartTradeMarkerDto> Markers)> BuildPortfolioChartSeriesAsync(
            Account portfolio,
            List<PortfolioPosition> positions,
            List<PortfolioTransaction> allTxs,
            CancellationToken ct)
        {
            var series = new List<PortfolioChartPointDto>();
            var markers = new List<PortfolioChartTradeMarkerDto>();
            if (allTxs.Count == 0) return (series, markers);

            var startDate = allTxs.Min(t => t.TransactionDate).Date;
            var endDate = DateTime.UtcNow.Date;
            if ((endDate - startDate).TotalDays < 1) return (series, markers);
            if ((endDate - startDate).TotalDays > 365) startDate = endDate.AddDays(-365);

            var portCurr = portfolio.Currency.Trim().ToUpperInvariant();
            var dailyFxMap = new Dictionary<(string Currency, DateTime Date), decimal>();
            if (_dailyFxRepo != null)
            {
                var fxRows = await _dailyFxRepo.GetAllAsync(
                    h => h.RateDate >= startDate && h.RateDate <= endDate,
                    cancellationToken: ct) ?? new List<DailyExchangeRateHistory>();
                foreach (var r in fxRows)
                {
                    dailyFxMap[(r.CurrencyCode.ToUpperInvariant(), r.RateDate.Date)] = r.ExchangeRateToEgp;
                }
            }

            decimal? ResolveHistoricalFx(string fromCurr, DateTime day)
            {
                var from = fromCurr.Trim().ToUpperInvariant();
                if (string.Equals(from, portCurr, StringComparison.OrdinalIgnoreCase)) return 1.0m;
                if (from != "EGP" && !dailyFxMap.ContainsKey((from, day))) return null;
                if (portCurr != "EGP" && !dailyFxMap.ContainsKey((portCurr, day))) return null;
                var fromEgp = from == "EGP" ? 1.0m : dailyFxMap[(from, day)];
                var toEgp = portCurr == "EGP" ? 1.0m : dailyFxMap[(portCurr, day)];
                return toEgp > 0 ? Math.Round(fromEgp / toEgp, 6, MidpointRounding.AwayFromZero) : null;
            }

            foreach (var tx in allTxs.Where(t => t.Type is "Buy" or "Sell" or "TopUp" or "Withdraw" or "OpeningHolding"))
            {
                var amtPort = await ConvertTxAmountToPortfolioAsync(tx.GrossAmount, tx, portCurr) ?? tx.GrossAmount;
                markers.Add(new PortfolioChartTradeMarkerDto
                {
                    Date = tx.TransactionDate,
                    Type = tx.Type,
                    Symbol = tx.Position?.Symbol,
                    AmountInPortfolioCurrency = amtPort
                });
            }

            var txsByDay = allTxs.GroupBy(t => t.TransactionDate.Date).ToDictionary(g => g.Key, g => g.ToList());
            var totalDays = Math.Max(1, (int)(endDate - startDate).TotalDays + 1);
            var marketByDay = new Dictionary<(int PositionId, DateTime Day), (decimal Price, DateTime Timestamp)>();
            foreach (var pos in positions.Where(p => !p.IsDeleted))
            {
                try
                {
                    var hist = await _marketDataService.GetHistoryAsync(
                        pos.Symbol, pos.Market, pos.Currency, pos.ExternalId, totalDays, ct);
                    foreach (var pt in hist)
                    {
                        if (pt.Price > 0)
                        {
                            var d = pt.Timestamp.Date;
                            if (!marketByDay.TryGetValue((pos.Id, d), out var existing) || pt.Timestamp >= existing.Timestamp)
                            {
                                marketByDay[(pos.Id, d)] = (pt.Price, pt.Timestamp);
                            }
                        }
                    }
                }
                catch
                {
                    // Historical market feed unavailable for this symbol; handled via user valuations or gap
                }
            }

            decimal runningCash = 0m;
            var posQty = new Dictionary<int, decimal>();
            var posUnknownQty = new Dictionary<int, bool>();
            var posVal = new Dictionary<int, (decimal? UnitPrice, decimal? TotalVal, DateTime ValTimestamp, string Source)>();
            var posMeta = positions.ToDictionary(p => p.Id);

            // Replay pre-window transactions if truncated at 365 days
            foreach (var tx in allTxs.Where(t => t.TransactionDate.Date < startDate))
            {
                ApplyChartTx(tx, ref runningCash, posQty, posUnknownQty, posVal);
            }

            for (var day = startDate; day <= endDate; day = day.AddDays(1))
            {
                var userValTodayByPos = new HashSet<int>();
                if (txsByDay.TryGetValue(day, out var dayTxs))
                {
                    foreach (var tx in dayTxs)
                    {
                        ApplyChartTx(tx, ref runningCash, posQty, posUnknownQty, posVal);
                        if ((tx.Type == "Valuation" || tx.Type == "OpeningHolding") && tx.PositionId.HasValue)
                            userValTodayByPos.Add(tx.PositionId.Value);
                    }
                }

                decimal totalDay = runningCash;
                bool isGap = false;
                bool usedUserValToday = false;
                bool usedMarketToday = false;
                bool usedCarry = false;
                int maxCarriedDays = 0;

                foreach (var kv in posQty)
                {
                    var pid = kv.Key;
                    var q = kv.Value;
                    var isUnk = posUnknownQty.GetValueOrDefault(pid, false);
                    if (!isUnk && q <= 0) continue;
                    if (!posMeta.TryGetValue(pid, out var p)) continue;

                    decimal? nativeVal = null;
                    bool hasMarketOnDay = false;
                    decimal marketPriceOnDay = 0m;
                    DateTime marketTsOnDay = DateTime.MinValue;

                    if (!isUnk)
                    {
                        if (marketByDay.TryGetValue((pid, day), out var histPt))
                        {
                            hasMarketOnDay = true;
                            marketPriceOnDay = histPt.Price;
                            marketTsOnDay = histPt.Timestamp;
                        }
                        if (day == endDate && p.CurrentPrice.HasValue && p.MarketPriceUpdatedAt?.Date == endDate)
                        {
                            var liveTs = p.MarketPriceUpdatedAt.Value;
                            if (!hasMarketOnDay || liveTs >= marketTsOnDay)
                            {
                                hasMarketOnDay = true;
                                marketPriceOnDay = p.CurrentPrice.Value;
                                marketTsOnDay = liveTs;
                            }
                        }
                    }

                    bool hasUserValOnDay = userValTodayByPos.Contains(pid) && posVal.TryGetValue(pid, out _);
                    var userValEntry = posVal.GetValueOrDefault(pid);

                    if (hasUserValOnDay && (!hasMarketOnDay || userValEntry.ValTimestamp > marketTsOnDay))
                    {
                        nativeVal = isUnk && userValEntry.TotalVal.HasValue
                            ? userValEntry.TotalVal.Value
                            : (userValEntry.UnitPrice.HasValue ? Math.Round(q * userValEntry.UnitPrice.Value, 2) : (decimal?)null);
                        if (nativeVal.HasValue) usedUserValToday = true;
                    }
                    else if (hasMarketOnDay)
                    {
                        nativeVal = Math.Round(q * marketPriceOnDay, 2);
                        posVal[pid] = (marketPriceOnDay, null, marketTsOnDay, "market");
                        usedMarketToday = true;
                    }
                    else if (posVal.TryGetValue(pid, out var v))
                    {
                        if (isUnk && v.TotalVal.HasValue) nativeVal = v.TotalVal.Value;
                        else if (!isUnk && v.UnitPrice.HasValue) nativeVal = Math.Round(q * v.UnitPrice.Value, 2);

                        if (v.ValTimestamp.Date < day)
                        {
                            usedCarry = true;
                            maxCarriedDays = Math.Max(maxCarriedDays, (int)(day - v.ValTimestamp.Date).TotalDays);
                        }
                    }

                    if (!nativeVal.HasValue)
                    {
                        isGap = true;
                        break;
                    }

                    var fx = ResolveHistoricalFx(p.Currency, day);
                    if (!fx.HasValue)
                    {
                        isGap = true;
                        break;
                    }
                    totalDay += Math.Round(nativeVal.Value * fx.Value, 2);
                }

                if (isGap)
                {
                    series.Add(new PortfolioChartPointDto
                    {
                        Date = day,
                        Value = null,
                        PointType = "gap",
                        Note = "Incomplete price or historical FX"
                    });
                }
                else
                {
                    var pointType = usedUserValToday
                        ? "user_valuation"
                        : (usedMarketToday ? "market" : "carried");
                    series.Add(new PortfolioChartPointDto
                    {
                        Date = day,
                        Value = Math.Round(totalDay, 2),
                        PointType = pointType,
                        CarriedDays = usedCarry ? maxCarriedDays : null
                    });
                }
            }

            // Carried points from a single valuation must NOT count as >= 2 real points
            var realPointCount = series.Count(pt => pt.PointType == "market" || pt.PointType == "user_valuation");
            if (realPointCount < 2)
            {
                series.Clear();
            }

            return (series, markers);
        }

        private static void ApplyChartTx(
            PortfolioTransaction tx,
            ref decimal runningCash,
            Dictionary<int, decimal> posQty,
            Dictionary<int, bool> posUnknownQty,
            Dictionary<int, (decimal? UnitPrice, decimal? TotalVal, DateTime ValTimestamp, string Source)> posVal)
        {
            if (tx.Type == "TopUp") runningCash += tx.GrossAmount;
            else if (tx.Type == "Withdraw") runningCash = Math.Max(0m, runningCash - tx.GrossAmount);
            else if (tx.Type == "Buy")
            {
                if (tx.UsesPortfolioCash) runningCash = Math.Max(0m, runningCash - (tx.FundingAccountAmount ?? tx.GrossAmount));
                if (tx.PositionId.HasValue)
                {
                    posUnknownQty[tx.PositionId.Value] = false;
                    posQty[tx.PositionId.Value] = posQty.GetValueOrDefault(tx.PositionId.Value) + (tx.Quantity ?? 0m);
                }
            }
            else if (tx.Type == "Sell")
            {
                if (tx.UsesPortfolioCash) runningCash += (tx.FundingAccountAmount ?? Math.Max(0m, tx.GrossAmount - tx.FeeAmount));
                if (tx.PositionId.HasValue)
                {
                    posQty[tx.PositionId.Value] = Math.Max(0m, posQty.GetValueOrDefault(tx.PositionId.Value) - (tx.Quantity ?? 0m));
                }
            }
            else if (tx.Type == "OpeningHolding" && tx.PositionId.HasValue)
            {
                if (tx.Quantity.HasValue && tx.Quantity.Value > 0)
                {
                    posUnknownQty[tx.PositionId.Value] = false;
                    posQty[tx.PositionId.Value] = posQty.GetValueOrDefault(tx.PositionId.Value) + tx.Quantity.Value;
                    var up = tx.UnitPrice ?? (tx.GrossAmount > 0 ? Math.Round(tx.GrossAmount / tx.Quantity.Value, 6) : (decimal?)null);
                    if (up.HasValue) posVal[tx.PositionId.Value] = (up.Value, null, tx.TransactionDate, "user_valuation");
                }
                else
                {
                    posUnknownQty[tx.PositionId.Value] = true;
                    posQty[tx.PositionId.Value] = 0m;
                    posVal[tx.PositionId.Value] = (null, tx.GrossAmount, tx.TransactionDate, "user_valuation");
                }
            }
            else if (tx.Type == "Valuation" && tx.PositionId.HasValue)
            {
                posVal[tx.PositionId.Value] = (tx.UnitPrice, tx.GrossAmount, tx.TransactionDate, "user_valuation");
            }
        }

        private static PortfolioTransactionDto MapTxDto(PortfolioTransaction t) => new()
        {
            Id = t.Id,
            PortfolioAccountId = t.PortfolioAccountId,
            PositionId = t.PositionId,
            Symbol = t.Position?.Symbol,
            PositionName = t.Position?.Name,
            Type = t.Type,
            SettlementMode = string.IsNullOrWhiteSpace(t.SettlementMode) ? InferSettlementMode(t) : t.SettlementMode,
            HasHistoricalFxRate = t.HasHistoricalFxRate,
            IsLocked = t.PortfolioAccount != null && !string.IsNullOrWhiteSpace(t.PortfolioAccount.Status) && t.PortfolioAccount.Status != "active",
            Quantity = t.Quantity,
            UnitPrice = t.UnitPrice,
            GrossAmount = t.GrossAmount,
            FeeAmount = t.FeeAmount,
            Currency = t.Currency,
            FundingAccountId = t.FundingAccountId,
            FundingAccountName = t.FundingAccount?.Name,
            UsesPortfolioCash = t.UsesPortfolioCash,
            FundingAccountAmount = t.FundingAccountAmount,
            FundingAccountCurrency = t.FundingAccountCurrency,
            ExecutionExchangeRate = t.ExecutionExchangeRate,
            RealizedPnL = t.RealizedPnL,
            RealizedPnLInPortfolioCurrency = t.RealizedPnLInPortfolioCurrency,
            RealizedFxRateToPortfolio = t.RealizedFxRateToPortfolio,
            TransactionDate = t.TransactionDate,
            Note = t.Note
        };

        private static string NormalizeBroker(string? broker)
        {
            if (string.IsNullOrWhiteSpace(broker)) return "Other";
            var trimmed = broker.Trim();
            return AllowedBrokers.FirstOrDefault(b => b.Equals(trimmed, StringComparison.OrdinalIgnoreCase)) ?? "Other";
        }

        private static string MapLegacyBroker(string? platform) => (platform ?? "").Trim().ToLowerInvariant() switch
        {
            "egx" => "Thndr",
            "crypto" => "Binance",
            _ => "Other"
        };

        private static string MapLegacyMarket(string? platform) => (platform ?? "").Trim().ToLowerInvariant() switch
        {
            "egx" => "EGX",
            "us_stocks" => "US",
            "crypto" => "CRYPTO",
            _ => "OTHER"
        };

        private static string ExtractLegacySymbol(string name)
        {
            var cleaned = new string((name ?? "ASSET").Trim().ToUpperInvariant().Where(char.IsLetterOrDigit).ToArray());
            if (string.IsNullOrEmpty(cleaned)) return "ASSET";
            return cleaned.Length > 8 ? cleaned[..8] : cleaned;
        }
    }
}
