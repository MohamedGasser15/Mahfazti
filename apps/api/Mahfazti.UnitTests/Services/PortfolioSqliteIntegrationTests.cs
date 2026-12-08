using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class PortfolioSqliteIntegrationTests
    {
        private sealed class StubHttpHandler : HttpMessageHandler
        {
            private readonly Func<HttpRequestMessage, HttpResponseMessage> _handler;
            public StubHttpHandler(Func<HttpRequestMessage, HttpResponseMessage> handler) => _handler = handler;
            protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
                => Task.FromResult(_handler(request));
        }

        private static (
            SqliteConnection Conn,
            ApplicationDbContext Db,
            PortfolioService PortfolioService,
            AccountService AccountService,
            WalletService WalletService
        ) CreateHarness(IMarketDataService? marketData = null)
        {
            var conn = new SqliteConnection("DataSource=:memory:");
            conn.Open();
            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(conn)
                .Options;
            var db = new ApplicationDbContext(options);
            db.Database.EnsureCreated();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var walletTxRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var posRepo = new Repository<PortfolioPosition>(db, Mock.Of<ILogger<Repository<PortfolioPosition>>>());
            var pTxRepo = new Repository<PortfolioTransaction>(db, Mock.Of<ILogger<Repository<PortfolioTransaction>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var metalTxRepo = new Repository<AccountMetalTransaction>(db, Mock.Of<ILogger<Repository<AccountMetalTransaction>>>());
            var assetTxRepo = new Repository<AccountAssetTransaction>(db, Mock.Of<ILogger<Repository<AccountAssetTransaction>>>());
            var currencyRepo = new Repository<Currency>(db, Mock.Of<ILogger<Repository<Currency>>>());

            var md = marketData ?? new MarketDataService(
                new ConfigurationBuilder().Build(),
                Mock.Of<ILogger<MarketDataService>>());

            var portfolioService = new PortfolioService(
                accountRepo,
                walletTxRepo,
                posRepo,
                pTxRepo,
                md,
                Mock.Of<ILogger<PortfolioService>>(),
                currencyRepo: currencyRepo);

            var accountService = new AccountService(
                accountRepo,
                instRepo,
                metalTxRepo,
                assetTxRepo,
                walletTxRepo,
                Mock.Of<IPreciousMetalsService>(),
                Mock.Of<ILogger<AccountService>>(),
                portfolioPositionRepo: posRepo,
                currencyRepo: currencyRepo);

            var walletService = new WalletService(
                walletTxRepo,
                catRepo,
                accountRepo,
                Mock.Of<ILogger<WalletService>>(),
                portfolioTxRepo: pTxRepo);

            return (conn, db, portfolioService, accountService, walletService);
        }

        [Fact]
        public async Task PositionHistory_UsesDatedTradeAndCurrentQuoteWhenDailyHistoryIsMissing()
        {
            var tradeDate = DateTime.UtcNow.AddDays(-10);
            var quoteDate = DateTime.UtcNow.AddDays(-1);
            var marketData = new Mock<IMarketDataService>();
            marketData.Setup(m => m.GetHistoryAsync(
                    "COMI", "EGX", "EGP", It.IsAny<string?>(),
                    It.IsAny<int>(), It.IsAny<CancellationToken>()))
                .ReturnsAsync(new List<MarketPricePointDto>());
            marketData.Setup(m => m.GetQuoteAsync(
                    "COMI", "EGX", "EGP", It.IsAny<string?>(),
                    It.IsAny<CancellationToken>()))
                .ReturnsAsync(new MarketQuoteDto
                {
                    Symbol = "COMI",
                    Market = "EGX",
                    Currency = "EGP",
                    Price = 120m,
                    PriceStatus = "delayed",
                    PriceUpdatedAt = quoteDate
                });

            var (conn, db, svc, _, _) = CreateHarness(marketData.Object);
            using var _ = conn;
            using var __ = db;
            const string userId = "user-position-history";
            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "EGX",
                BrokerPlatform = "Thndr",
                Currency = "EGP"
            });
            var buy = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                AssetClass = "stock",
                Market = "EGX",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 100m,
                TransactionDate = tradeDate,
                SettlementMode = "already_owned"
            });

            var history = await svc.GetPositionHistoryAsync(
                userId, portfolio.AccountId, buy.PositionId!.Value);

            Assert.Equal(2, history.Count);
            Assert.Equal(100m, history[0].Price);
            Assert.Equal("trade_buy", history[0].Source);
            Assert.Equal(120m, history[1].Price);
            Assert.Equal("market_snapshot", history[1].Source);
            Assert.Equal(quoteDate, history[1].Timestamp);

            marketData.Setup(m => m.GetQuoteAsync(
                    "COMI", "EGX", "EGP", It.IsAny<string?>(),
                    It.IsAny<CancellationToken>()))
                .ReturnsAsync(new MarketQuoteDto
                {
                    Currency = "EGP",
                    Price = 120m,
                    PriceStatus = "delayed",
                    PriceUpdatedAt = null
                });
            var undatedHistory = await svc.GetPositionHistoryAsync(
                userId, portfolio.AccountId, buy.PositionId.Value);
            Assert.Single(undatedHistory);
        }

        [Fact]
        public async Task BuyAndPartialSell_ComputesWeightedAverageCostAndRealizedPnL_AndRejectsOversell()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-wac";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr EGX",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 5000m
            });

            // Buy 10 @ 100 + 10 fee = 1010 -> avg 101
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                AssetClass = "stock",
                Market = "EGX",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 100m,
                FeeAmount = 10m,
                SettlementMode = "portfolio_cash"
            });

            // Buy 10 @ 120 + 10 fee = 1210 -> total 20, avg = (1010 + 1210)/20 = 111
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                AssetClass = "stock",
                Market = "EGX",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 120m,
                FeeAmount = 10m,
                SettlementMode = "portfolio_cash"
            });

            var detailsMid = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pos = Assert.Single(detailsMid.Summary.Positions);
            Assert.Equal(20m, pos.Quantity);
            Assert.Equal(111m, pos.AverageCostPerUnit);
            Assert.Equal(5000m - 1010m - 1210m, detailsMid.Summary.CashBalance);

            // Sell 5 @ 150 - 5 fee -> Realized = (150 - 111)*5 - 5 = 190
            var sellTx = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = pos.Id,
                Symbol = "COMI",
                Quantity = 5m,
                UnitPrice = 150m,
                FeeAmount = 5m,
                SettlementMode = "portfolio_cash"
            });
            Assert.Equal(190m, sellTx.RealizedPnL);

            var detailsAfter = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var posAfter = Assert.Single(detailsAfter.Summary.Positions);
            Assert.Equal(15m, posAfter.Quantity);
            Assert.Equal(111m, posAfter.AverageCostPerUnit);
            Assert.Equal(190m, posAfter.RealizedPnL);
            Assert.Equal(5000m - 1010m - 1210m + 745m, detailsAfter.Summary.CashBalance);

            // Oversell rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
                {
                    PositionId = pos.Id,
                    Symbol = "COMI",
                    Quantity = 20m,
                    UnitPrice = 150m,
                    SettlementMode = "portfolio_cash"
                }));
        }

        [Fact]
        public async Task CrossCurrencyTopUp_EditAndDelete_ReversesBothSidesWithoutExpensePollution()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-fx";

            var egpBank = new Account
            {
                UserId = userId,
                Name = "CIB EGP",
                Type = "bank",
                Currency = "EGP",
                Balance = 100000m,
                InitialBalance = 100000m
            };
            db.Accounts.Add(egpBank);
            await db.SaveChangesAsync();

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Binance Spot",
                BrokerPlatform = "Binance",
                Currency = "USD",
                InitialCash = 0m
            });

            // 1,000 USD funded from EGP bank @ 0.02 USD/EGP (or 50,000 EGP)
            var topUp = await svc.TopUpCashAsync(userId, portfolio.AccountId, new PortfolioCashTransferRequest
            {
                Amount = 1000m,
                FundingAccountId = egpBank.Id,
                FundingAccountAmount = 50000m
            });

            var bankAfterTopUp = await db.Accounts.FindAsync(egpBank.Id);
            var portAfterTopUp = await db.Accounts.FindAsync(portfolio.AccountId);
            Assert.Equal(50000m, bankAfterTopUp!.Balance);
            Assert.Equal(1000m, portAfterTopUp!.Balance);

            // Verify WalletTransaction is Transfer (not Expense/Income)
            var wTx = await db.WalletTransactions.FirstAsync(w => w.AccountId == egpBank.Id);
            Assert.Equal("Transfer", wTx.Type);
            Assert.Equal(50000m, wTx.Amount);
            Assert.Equal(1000m, wTx.DestinationAmount);

            // Edit to 1,200 USD (rate preserved -> 60,000 EGP)
            await svc.UpdateTransactionAsync(userId, portfolio.AccountId, topUp.Id, new UpdatePortfolioTransactionRequest
            {
                GrossAmount = 1200m
            });

            await db.Entry(bankAfterTopUp).ReloadAsync();
            await db.Entry(portAfterTopUp).ReloadAsync();
            Assert.Equal(40000m, bankAfterTopUp.Balance);
            Assert.Equal(1200m, portAfterTopUp.Balance);

            // Delete reverses both sides
            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, topUp.Id);
            await db.Entry(bankAfterTopUp).ReloadAsync();
            await db.Entry(portAfterTopUp).ReloadAsync();
            Assert.Equal(100000m, bankAfterTopUp.Balance);
            Assert.Equal(0m, portAfterTopUp.Balance);
            Assert.Empty(await db.WalletTransactions.ToListAsync());
        }

        [Fact]
        public async Task CurrentValueMode_RequiresEstimatedQtyConfirmation_AndDoesNotFabricateCostBasis()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-est";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "EFG",
                BrokerPlatform = "EFG Hermes",
                Currency = "EGP"
            });

            // Reject without explicit confirmation when price is provided
            await Assert.ThrowsAsync<ArgumentException>(() =>
                svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
                {
                    Symbol = "HRHO",
                    Name = "EFG Holding",
                    EntryMode = "current_value",
                    TotalValue = 10000m,
                    UnitPrice = 20m,
                    ConfirmEstimatedQuantity = false,
                    SettlementMode = "already_owned"
                }));

            // Succeeds with confirmation, marks estimated, and keeps HasKnownCostBasis = false
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "HRHO",
                Name = "EFG Holding",
                EntryMode = "current_value",
                TotalValue = 10000m,
                UnitPrice = 20m,
                ConfirmEstimatedQuantity = true,
                SettlementMode = "already_owned"
            });

            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pos = Assert.Single(details.Summary.Positions);
            Assert.True(pos.IsQuantityEstimated);
            Assert.Equal(500m, pos.Quantity);
            Assert.False(pos.HasKnownCostBasis);
            Assert.Null(pos.AverageCostPerUnit);
            Assert.Null(pos.UnrealizedPnL);
            Assert.False(details.Summary.HasFullCostBasis);
            Assert.Null(details.Summary.UnrealizedPnL);
        }

        [Fact]
        public async Task MarketDataService_ReturnsLiveForCoinGecko_UnavailableForEquities_AndHandlesOutage()
        {
            int calls = 0;
            var handler = new StubHttpHandler(_ =>
            {
                calls++;
                if (calls == 1)
                {
                    return new HttpResponseMessage(HttpStatusCode.OK)
                    {
                        Content = new StringContent(
                            "{\"bitcoin\":{\"usd\":60000,\"last_updated_at\":1730000000}}",
                            Encoding.UTF8,
                            "application/json")
                    };
                }
                return new HttpResponseMessage(HttpStatusCode.ServiceUnavailable);
            });

            var md = new MarketDataService(
                new ConfigurationBuilder().Build(),
                Mock.Of<ILogger<MarketDataService>>(),
                new HttpClient(handler));

            var btc = await md.GetQuoteAsync("BTC", "CRYPTO", "USD", "bitcoin");
            Assert.Equal("live", btc.PriceStatus);
            Assert.Equal(60000m, btc.Price);

            var ethOutage = await md.GetQuoteAsync("ETH", "CRYPTO", "USD", "ethereum");
            Assert.Equal("unavailable", ethOutage.PriceStatus);
            Assert.Null(ethOutage.Price);

            var egx = await md.GetQuoteAsync("COMI", "EGX", "EGP");
            Assert.Equal("unavailable", egx.PriceStatus);
            Assert.Null(egx.Price);
        }

        [Fact]
        public async Task NetWorthIncludesPortfolio_AllAccountsExcludesPortfolio_AndLegacyMigrationIsIdempotent()
        {
            var (conn, db, svc, accSvc, walletSvc) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-wealth";

            db.Accounts.Add(new Account
            {
                UserId = userId,
                Name = "Legacy Stocks",
                Type = "investment",
                PropertyCategory = "stocks_crypto",
                InvestmentPlatform = "egx",
                Currency = "EGP",
                Balance = 25000m,
                InitialBalance = 25000m,
                PurchasePrice = 20000m
            });
            db.Accounts.Add(new Account
            {
                UserId = userId,
                Name = "Cash Wallet",
                Type = "cash",
                Currency = "EGP",
                Balance = 5000m,
                InitialBalance = 5000m
            });
            await db.SaveChangesAsync();

            var mig1 = await svc.MigrateLegacyStocksCryptoAsync(userId);
            Assert.Equal(1, mig1.MigratedCount);

            var mig2 = await svc.MigrateLegacyStocksCryptoAsync(userId);
            Assert.Equal(0, mig2.MigratedCount);

            var wealth = await accSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(30000m, wealth.NetWorth); // 5000 cash + 25000 portfolio
            Assert.Equal(5000m, wealth.TotalLiquidBalance);
            Assert.Equal(25000m, wealth.TotalAssetsValue);

            var home = await walletSvc.GetHomeDataAsync(userId);
            Assert.Equal(5000m, home.Balance.TotalBalance); // portfolio excluded from All Accounts
            Assert.Equal(0m, home.Balance.TotalDeposits);
            Assert.Equal(0m, home.Balance.TotalWithdrawals);
        }

        [Fact]
        public async Task ZeroCashPortfolioWithPositions_MatchesAcrossHomeAccountsDetailsAndNetWorth_AndExcludedFromAllAccounts()
        {
            var (conn, db, svc, accSvc, walletSvc) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-zero-cash";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Zero Cash Portfolio",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 0m
            });

            var buyTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                AssetClass = "stock",
                Market = "EGX",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 100m,
                SettlementMode = "already_owned"
            });

            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, buyTx.PositionId!.Value, new UpdatePositionValuationRequest
            {
                CurrentPrice = 150m
            });

            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(0m, details.Summary.CashBalance);
            Assert.Equal(1500m, details.Summary.PositionsMarketValue);
            Assert.Equal(1500m, details.Summary.TotalValue);

            var homeAccounts = await accSvc.GetAccountsAsync(userId);
            var portAccDto = Assert.Single(homeAccounts, a => a.Id == portfolio.AccountId);
            Assert.Equal(1500m, portAccDto.Balance);
            Assert.Equal(0m, portAccDto.PortfolioCashBalance);
            Assert.Equal(1500m, portAccDto.PortfolioPositionsValue);

            var wealth = await accSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(1500m, wealth.NetWorth);
            Assert.Equal(1500m, wealth.TotalAssetsValue);

            var home = await walletSvc.GetHomeDataAsync(userId);
            Assert.Equal(0m, home.Balance.TotalBalance); // Excluded from spendable All Accounts
        }

        [Fact]
        public async Task LegacyStocksCryptoMigration_PreservesValueAndQuantityAcrossSubsequentBuySellEditDelete()
        {
            var (conn, db, svc, accSvc, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-legacy-wac";

            // 1. Legacy account WITH known purchase price
            var legacyWithCost = new Account
            {
                UserId = userId,
                Name = "COMI Legacy",
                Type = "investment",
                PropertyCategory = "stocks_crypto",
                InvestmentPlatform = "egx",
                Currency = "EGP",
                Balance = 25000m,
                InitialBalance = 25000m,
                PurchasePrice = 20000m
            };
            // 2. Legacy account WITHOUT known purchase price
            var legacyNoCost = new Account
            {
                UserId = userId,
                Name = "Uncosted Legacy",
                Type = "investment",
                PropertyCategory = "stocks_crypto",
                InvestmentPlatform = "egx",
                Currency = "EGP",
                Balance = 15000m,
                InitialBalance = 15000m,
                PurchasePrice = null
            };
            db.Accounts.AddRange(legacyWithCost, legacyNoCost);
            await db.SaveChangesAsync();

            var mig = await svc.MigrateLegacyStocksCryptoAsync(userId);
            Assert.Equal(2, mig.MigratedCount);

            var d1 = await svc.GetPortfolioDetailsAsync(userId, legacyWithCost.Id);
            var p1 = Assert.Single(d1.Summary.Positions);
            Assert.Equal(1m, p1.Quantity);
            Assert.True(p1.HasKnownCostBasis);
            Assert.Equal(20000m, p1.AverageCostPerUnit);
            Assert.Equal(25000m, p1.MarketValue);

            // Buy 1 more @ 30,000 -> Qty=2, AvgCost=25,000
            await svc.BuyPositionAsync(userId, legacyWithCost.Id, new PortfolioTradeRequest
            {
                PositionId = p1.Id,
                Symbol = p1.Symbol,
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 1m,
                UnitPrice = 30000m,
                SettlementMode = "already_owned"
            });

            // Partial Sell 1 @ 35,000 -> RealizedPnL = 10,000, Qty = 1, AvgCost = 25,000
            var sellTx = await svc.SellPositionAsync(userId, legacyWithCost.Id, new PortfolioTradeRequest
            {
                PositionId = p1.Id,
                Symbol = p1.Symbol,
                Quantity = 1m,
                UnitPrice = 35000m,
                SettlementMode = "portfolio_cash"
            });
            Assert.Equal(10000m, sellTx.RealizedPnL);

            var afterSell = await svc.GetPortfolioDetailsAsync(userId, legacyWithCost.Id);
            var p1AfterSell = Assert.Single(afterSell.Summary.Positions);
            Assert.Equal(1m, p1AfterSell.Quantity);
            Assert.Equal(25000m, p1AfterSell.AverageCostPerUnit);
            Assert.Equal(10000m, p1AfterSell.RealizedPnL);

            // Delete sell -> Qty = 2, RealizedPnL = 0
            await svc.DeleteTransactionAsync(userId, legacyWithCost.Id, sellTx.Id);
            var afterDel = await svc.GetPortfolioDetailsAsync(userId, legacyWithCost.Id);
            var p1AfterDel = Assert.Single(afterDel.Summary.Positions);
            Assert.Equal(2m, p1AfterDel.Quantity);
            Assert.Equal(0m, p1AfterDel.RealizedPnL);

            // Uncosted legacy: Buy 1 more @ 18,000 -> Qty = 2 preserved, HasKnownCostBasis stays false
            var d2 = await svc.GetPortfolioDetailsAsync(userId, legacyNoCost.Id);
            var p2 = Assert.Single(d2.Summary.Positions);
            await svc.BuyPositionAsync(userId, legacyNoCost.Id, new PortfolioTradeRequest
            {
                PositionId = p2.Id,
                Symbol = p2.Symbol,
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 1m,
                UnitPrice = 18000m,
                SettlementMode = "already_owned"
            });

            var d2After = await svc.GetPortfolioDetailsAsync(userId, legacyNoCost.Id);
            var p2After = Assert.Single(d2After.Summary.Positions);
            Assert.Equal(2m, p2After.Quantity);
            Assert.False(p2After.HasKnownCostBasis);
            Assert.Null(p2After.AverageCostPerUnit);

            // Idempotent re-run
            var mig2 = await svc.MigrateLegacyStocksCryptoAsync(userId);
            Assert.Equal(0, mig2.MigratedCount);
        }

        [Fact]
        public async Task UsdStockInsideEgpPortfolio_ConvertsWhenFxAvailable_MarksPartialWhenMissing_AndReversesCrossCurrencyTrades()
        {
            var (conn, db, svc, accSvc, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-usd-in-egp";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Mixed Portfolio",
                BrokerPlatform = "Other",
                Currency = "EGP",
                InitialCash = 30000m
            });

            // Buy 2 AAPL @ 200 USD (400 USD) using portfolio EGP cash at execution rate 1 EGP = 0.02 USD (20,000 EGP)
            var buyTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "AAPL",
                Name = "Apple Inc.",
                AssetClass = "stock",
                Market = "US",
                Currency = "USD",
                EntryMode = "quantity_price",
                Quantity = 2m,
                UnitPrice = 200m,
                SettlementMode = "portfolio_cash",
                ExecutionExchangeRate = 0.02m
            });

            // Update AAPL price to 250 USD -> MarketValue = 500 USD
            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, buyTx.PositionId!.Value, new UpdatePositionValuationRequest
            {
                CurrentPrice = 250m
            });

            // 1. FX unavailable in Currencies table: must NOT mix 500 USD with 10,000 EGP
            var partialDetails = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal("partial", partialDetails.Summary.ValuationStatus);
            Assert.Contains("USD", partialDetails.Summary.UnconvertedCurrencies);
            Assert.Equal(10000m, partialDetails.Summary.CashBalance);
            Assert.Equal(0m, partialDetails.Summary.PositionsMarketValue);
            Assert.Equal(10000m, partialDetails.Summary.TotalValue);
            Assert.Null(partialDetails.Summary.UnrealizedPnL);

            var posPartial = Assert.Single(partialDetails.Summary.Positions);
            Assert.Equal("USD", posPartial.Currency);
            Assert.Equal(500m, posPartial.MarketValue);
            Assert.False(posPartial.IsConvertedToPortfolioCurrency);
            Assert.Null(posPartial.ConvertedMarketValue);

            var partialWealth = await accSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(10000m, partialWealth.NetWorth);
            Assert.Contains("USD", partialWealth.UnconvertedCurrencies);

            // 2. FX becomes available (1 USD = 50 EGP): 500 USD = 25,000 EGP, Total = 10,000 + 25,000 = 35,000 EGP
            db.Currencies.Add(new Currency
            {
                Code = "USD",
                NameEn = "US Dollar",
                NameAr = "دولار أمريكي",
                Symbol = "$",
                ExchangeRateToEgp = 50m,
                LastUpdated = DateTime.UtcNow
            });
            await db.SaveChangesAsync();

            var fullDetails = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal("complete", fullDetails.Summary.ValuationStatus);
            Assert.Empty(fullDetails.Summary.UnconvertedCurrencies);
            Assert.Equal(25000m, fullDetails.Summary.PositionsMarketValue);
            Assert.Equal(35000m, fullDetails.Summary.TotalValue);

            var posFull = Assert.Single(fullDetails.Summary.Positions);
            Assert.True(posFull.IsConvertedToPortfolioCurrency);
            Assert.Equal(50m, posFull.FxRateToPortfolio);
            Assert.Equal("currency_table", posFull.FxSource);
            Assert.Equal(25000m, posFull.ConvertedMarketValue);

            var fullWealth = await accSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(35000m, fullWealth.NetWorth);

            var homeAccounts = await accSvc.GetAccountsAsync(userId);
            var portAcc = Assert.Single(homeAccounts, a => a.Id == portfolio.AccountId);
            Assert.Equal(35000m, portAcc.Balance);

            // 3. Edit buy qty to 3 (600 USD @ preserved 0.02 = 30,000 EGP -> cash = 0) and then Delete -> cash = 30,000 EGP
            await svc.UpdateTransactionAsync(userId, portfolio.AccountId, buyTx.Id, new UpdatePortfolioTransactionRequest
            {
                Quantity = 3m
            });
            var afterEdit = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(0m, afterEdit.Summary.CashBalance);

            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, buyTx.Id);
            var afterDelete = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(30000m, afterDelete.Summary.CashBalance);
        }

        [Fact]
        public async Task SellRealizedPnL_StaysLockedAtExecutionFx50_WhenMarketFxMovesTo60_AndAcrossMultiTradeEditDelete()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-realized-fx";

            var usdCurr = new Currency
            {
                Code = "USD",
                NameEn = "US Dollar",
                NameAr = "دولار",
                Symbol = "$",
                ExchangeRateToEgp = 50m,
                LastUpdated = DateTime.UtcNow
            };
            db.Currencies.Add(usdCurr);
            await db.SaveChangesAsync();

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "US Stocks in EGP",
                BrokerPlatform = "Other",
                Currency = "EGP",
                InitialCash = 20000m
            });

            // Buy 2 AAPL @ 100 USD (200 USD) @ 1 USD = 50 EGP (10,000 EGP deducted)
            var buyTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "AAPL",
                Name = "Apple Inc.",
                AssetClass = "stock",
                Market = "US",
                Currency = "USD",
                EntryMode = "quantity_price",
                Quantity = 2m,
                UnitPrice = 100m,
                SettlementMode = "portfolio_cash",
                ExecutionExchangeRate = 0.02m // 1 EGP = 0.02 USD
            });

            // Partial Sell 1 AAPL @ 110 USD -> 10 USD profit @ 1 USD = 50 EGP -> 500 EGP
            var sell1 = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = buyTx.PositionId,
                Symbol = "AAPL",
                Quantity = 1m,
                UnitPrice = 110m,
                SettlementMode = "portfolio_cash",
                ExecutionExchangeRate = 0.02m
            });
            Assert.Equal(10m, sell1.RealizedPnL);
            Assert.Equal(500m, sell1.RealizedPnLInPortfolioCurrency);
            Assert.Equal(50m, sell1.RealizedFxRateToPortfolio);

            // Market FX moves from 50 to 60 EGP/USD!
            usdCurr.ExchangeRateToEgp = 60m;
            usdCurr.LastUpdated = DateTime.UtcNow;
            await db.SaveChangesAsync();

            var detailsAfterFxMove = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            // Completed sale realized PnL MUST remain 500 EGP, NOT 600 EGP!
            Assert.Equal("complete", detailsAfterFxMove.Summary.RealizedPnLStatus);
            Assert.Equal(500m, detailsAfterFxMove.Summary.RealizedPnL);
            Assert.Equal(15500m, detailsAfterFxMove.Summary.CashBalance); // 20000 - 10000 + 5500

            // 2nd Sell: remaining 1 AAPL @ 120 USD at new FX 1 USD = 60 EGP -> 20 USD * 60 = 1,200 EGP
            var sell2 = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = buyTx.PositionId,
                Symbol = "AAPL",
                Quantity = 1m,
                UnitPrice = 120m,
                SettlementMode = "portfolio_cash",
                FundingAccountAmount = 7200m // 120 * 60
            });
            Assert.Equal(20m, sell2.RealizedPnL);
            Assert.Equal(1200m, sell2.RealizedPnLInPortfolioCurrency);

            var detailsAfterSell2 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(1700m, detailsAfterSell2.Summary.RealizedPnL); // 500 + 1200
            Assert.Equal(22700m, detailsAfterSell2.Summary.CashBalance); // 15500 + 7200

            // Edit 1st Buy price from 100 to 105 USD -> recomputes both sells using their own stored execution FX!
            // Sell1: (110-105)*50 = 250 EGP; Sell2: (120-105)*60 = 900 EGP -> Total = 1150 EGP
            await svc.UpdateTransactionAsync(userId, portfolio.AccountId, buyTx.Id, new UpdatePortfolioTransactionRequest
            {
                UnitPrice = 105m
            });
            var detailsAfterEditBuy = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(1150m, detailsAfterEditBuy.Summary.RealizedPnL);
            Assert.Equal(22200m, detailsAfterEditBuy.Summary.CashBalance); // 20000 - (210*50=10500) + 5500 + 7200

            // Delete Sell2 -> Cash drops by 7200 to 15000, RealizedPnL drops to 250 EGP
            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, sell2.Id);
            var detailsAfterDeleteSell2 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(250m, detailsAfterDeleteSell2.Summary.RealizedPnL);
            Assert.Equal(15000m, detailsAfterDeleteSell2.Summary.CashBalance);
        }

        [Fact]
        public async Task UnconvertedSellWithoutExecutionFx_PreservesNativeRealizedPnL_AndReportsPartialStatus()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-unconv-realized";

            var usdBank = new Account
            {
                UserId = userId,
                Name = "USD Bank",
                Type = "bank",
                Currency = "USD",
                Balance = 0m,
                InitialBalance = 0m
            };
            db.Accounts.Add(usdBank);
            await db.SaveChangesAsync();

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "EGP Portfolio",
                BrokerPlatform = "Other",
                Currency = "EGP",
                InitialCash = 0m
            });

            var buy = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "MSFT",
                Name = "Microsoft",
                AssetClass = "stock",
                Market = "US",
                Currency = "USD",
                EntryMode = "quantity_price",
                Quantity = 2m,
                UnitPrice = 300m,
                SettlementMode = "already_owned"
            });

            // Sell 1 MSFT @ 350 USD into USD bank while NO USD/EGP FX rate exists in Currencies table
            var sell = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = buy.PositionId,
                Symbol = "MSFT",
                Quantity = 1m,
                UnitPrice = 350m,
                SettlementMode = "liquid_account",
                FundingAccountId = usdBank.Id
            });

            Assert.Equal(50m, sell.RealizedPnL);
            Assert.Null(sell.RealizedPnLInPortfolioCurrency);
            Assert.Null(sell.RealizedFxRateToPortfolio);

            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal("partial", details.Summary.RealizedPnLStatus);
            Assert.Equal("missing_fx", details.Summary.RealizedPnLIncompleteReason);
            Assert.Null(details.Summary.RealizedPnL);
            Assert.Contains("USD", details.Summary.UnconvertedRealizedCurrencies);
            Assert.Empty(details.Summary.UnknownCostRealizedSymbols);
            var pos = Assert.Single(details.Summary.Positions);
            Assert.Equal(50m, pos.RealizedPnL); // Native USD profit preserved
            Assert.False(pos.HasCompleteRealizedPnLConversion);
            Assert.False(pos.HasUnknownCostRealizedPnL);
        }

        [Fact]
        public async Task SellUnknownCostPosition_MarksPartialUnknownCost_KeepsKnownSeparate_AndTransitionsOnEditOrDelete()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-unknown-cost-sell";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "EGX Portfolio",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 10000m
            });

            // Position A: known cost (buy 10 @ 100, sell 5 @ 140 -> +200 EGP)
            var buyA = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 100m,
                SettlementMode = "portfolio_cash"
            });
            await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = buyA.PositionId,
                Symbol = "COMI",
                Quantity = 5m,
                UnitPrice = 140m,
                SettlementMode = "portfolio_cash"
            });

            // Position B: unknown cost (current_value entry: 2000 EGP @ current price 20 -> est. 100 shares)
            var buyB = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "HRHO",
                Name = "EFG Holding",
                Currency = "EGP",
                EntryMode = "current_value",
                TotalValue = 2000m,
                UnitPrice = 20m,
                ConfirmEstimatedQuantity = true,
                SettlementMode = "already_owned"
            });

            // Sell 50 HRHO @ 25 -> cost unknown, so total portfolio RealizedPnL MUST be partial (null), NOT 200 or 0
            var sellB = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = buyB.PositionId,
                Symbol = "HRHO",
                Quantity = 50m,
                UnitPrice = 25m,
                SettlementMode = "portfolio_cash"
            });

            var partial = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal("partial", partial.Summary.RealizedPnLStatus);
            Assert.Equal("unknown_cost", partial.Summary.RealizedPnLIncompleteReason);
            Assert.Null(partial.Summary.RealizedPnL);
            Assert.Equal(200m, partial.Summary.KnownRealizedPnL);
            Assert.Contains("HRHO", partial.Summary.UnknownCostRealizedSymbols);
            Assert.Empty(partial.Summary.UnconvertedRealizedCurrencies);

            // Delete unknown-cost sell -> transitions back to complete with 200 EGP
            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, sellB.Id);
            var afterDel = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal("complete", afterDel.Summary.RealizedPnLStatus);
            Assert.Null(afterDel.Summary.RealizedPnLIncompleteReason);
            Assert.Equal(200m, afterDel.Summary.RealizedPnL);

            // Re-sell HRHO, then edit buyB to provide actual buy unit price (15 EGP) -> transitions to complete!
            await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = buyB.PositionId,
                Symbol = "HRHO",
                Quantity = 50m,
                UnitPrice = 25m,
                SettlementMode = "portfolio_cash"
            });
            Assert.Equal("partial", (await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId)).Summary.RealizedPnLStatus);

            await svc.UpdateTransactionAsync(userId, portfolio.AccountId, buyB.Id, new UpdatePortfolioTransactionRequest
            {
                Quantity = 100m,
                UnitPrice = 15m
            });
            var afterEdit = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal("complete", afterEdit.Summary.RealizedPnLStatus);
            // COMI: +200, HRHO: (25-15)*50 = +500 -> Total = 700
            Assert.Equal(700m, afterEdit.Summary.RealizedPnL);
        }

        [Fact]
        public async Task PreMigrationBackfill_FixesZeroSellPositions_ExtractsStoredFx_LeavesUnknownFxPartial_AndIsIdempotent()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-pre-migration";

            var portfolio = new Account
            {
                UserId = userId,
                Name = "Pre-Migration Portfolio",
                Type = "portfolio",
                InvestmentPlatform = "Other",
                Currency = "EGP",
                Balance = 5500m
            };
            var usdBank = new Account
            {
                UserId = userId,
                Name = "USD Bank",
                Type = "bank",
                Currency = "USD",
                Balance = 350m
            };
            db.Accounts.AddRange(portfolio, usdBank);
            await db.SaveChangesAsync();

            // 1. Position with NO sells, stuck with pre-migration default HasCompleteRealizedPnLConversion = false
            var posNoSell = new PortfolioPosition
            {
                UserId = userId,
                PortfolioAccountId = portfolio.Id,
                Symbol = "COMI",
                Name = "CIB",
                Currency = "EGP",
                Quantity = 10m,
                AverageCostPerUnit = 100m,
                HasKnownCostBasis = true,
                RealizedPnL = 0m,
                RealizedPnLInPortfolioCurrency = null,
                HasCompleteRealizedPnLConversion = false
            };

            // 2. Position with USD sell settled in EGP portfolio cash (stored FundingAccountAmount=5500 for 110 USD -> 50 EGP/USD)
            var posWithStoredFx = new PortfolioPosition
            {
                UserId = userId,
                PortfolioAccountId = portfolio.Id,
                Symbol = "AAPL",
                Name = "Apple",
                Market = "US",
                Currency = "USD",
                Quantity = 1m,
                AverageCostPerUnit = 100m,
                HasKnownCostBasis = true,
                RealizedPnL = 10m,
                RealizedPnLInPortfolioCurrency = null,
                HasCompleteRealizedPnLConversion = false
            };

            // 3. Position with USD sell settled in USD bank (no EGP execution FX stored)
            var posMissingFx = new PortfolioPosition
            {
                UserId = userId,
                PortfolioAccountId = portfolio.Id,
                Symbol = "MSFT",
                Name = "Microsoft",
                Market = "US",
                Currency = "USD",
                Quantity = 1m,
                AverageCostPerUnit = 300m,
                HasKnownCostBasis = true,
                RealizedPnL = 50m,
                RealizedPnLInPortfolioCurrency = null,
                HasCompleteRealizedPnLConversion = false
            };

            db.PortfolioPositions.AddRange(posNoSell, posWithStoredFx, posMissingFx);
            await db.SaveChangesAsync();

            db.PortfolioTransactions.AddRange(
                new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    PositionId = posWithStoredFx.Id,
                    Type = "Buy",
                    Quantity = 2m,
                    UnitPrice = 100m,
                    GrossAmount = 200m,
                    Currency = "USD",
                    UsesPortfolioCash = false,
                    TransactionDate = DateTime.UtcNow.AddDays(-5)
                },
                new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    PositionId = posWithStoredFx.Id,
                    Type = "Sell",
                    Quantity = 1m,
                    UnitPrice = 110m,
                    GrossAmount = 110m,
                    Currency = "USD",
                    UsesPortfolioCash = true,
                    FundingAccountAmount = 5500m,
                    FundingAccountCurrency = "EGP",
                    ExecutionExchangeRate = 0.02m,
                    RealizedPnL = 10m,
                    RealizedFxRateToPortfolio = null,
                    RealizedPnLInPortfolioCurrency = null,
                    TransactionDate = DateTime.UtcNow.AddDays(-2)
                },
                new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    PositionId = posMissingFx.Id,
                    Type = "Buy",
                    Quantity = 2m,
                    UnitPrice = 300m,
                    GrossAmount = 600m,
                    Currency = "USD",
                    UsesPortfolioCash = false,
                    TransactionDate = DateTime.UtcNow.AddDays(-5)
                },
                new PortfolioTransaction
                {
                    UserId = userId,
                    PortfolioAccountId = portfolio.Id,
                    PositionId = posMissingFx.Id,
                    Type = "Sell",
                    Quantity = 1m,
                    UnitPrice = 350m,
                    GrossAmount = 350m,
                    Currency = "USD",
                    UsesPortfolioCash = false,
                    FundingAccountId = usdBank.Id,
                    FundingAccountAmount = 350m,
                    FundingAccountCurrency = "USD",
                    ExecutionExchangeRate = 1.0m,
                    RealizedPnL = 50m,
                    RealizedFxRateToPortfolio = null,
                    RealizedPnLInPortfolioCurrency = null,
                    TransactionDate = DateTime.UtcNow.AddDays(-1)
                }
            );
            await db.SaveChangesAsync();

            var run1 = await svc.BackfillPortfolioRealizedPnLAsync(userId);
            Assert.Equal(3, run1.MigratedCount);

            // Balances untouched
            Assert.Equal(5500m, (await db.Accounts.FindAsync(portfolio.Id))!.Balance);
            Assert.Equal(350m, (await db.Accounts.FindAsync(usdBank.Id))!.Balance);

            var pNoSellAfter = await db.PortfolioPositions.FindAsync(posNoSell.Id);
            Assert.True(pNoSellAfter!.HasCompleteRealizedPnLConversion);
            Assert.Equal(0m, pNoSellAfter.RealizedPnLInPortfolioCurrency);

            var pStoredFxAfter = await db.PortfolioPositions.FindAsync(posWithStoredFx.Id);
            Assert.True(pStoredFxAfter!.HasCompleteRealizedPnLConversion);
            Assert.Equal(500m, pStoredFxAfter.RealizedPnLInPortfolioCurrency);

            var pMissingFxAfter = await db.PortfolioPositions.FindAsync(posMissingFx.Id);
            Assert.False(pMissingFxAfter!.HasCompleteRealizedPnLConversion);
            Assert.Null(pMissingFxAfter.RealizedPnLInPortfolioCurrency);

            // Summary: partial due to missing FX on MSFT, KnownRealizedPnL = 500 EGP
            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.Id);
            Assert.Equal("partial", details.Summary.RealizedPnLStatus);
            Assert.Equal("missing_fx", details.Summary.RealizedPnLIncompleteReason);
            Assert.Equal(500m, details.Summary.KnownRealizedPnL);

            // Idempotent re-run does not duplicate or alter anything
            var txCountBefore = await db.PortfolioTransactions.CountAsync();
            await svc.BackfillPortfolioRealizedPnLAsync(userId);
            Assert.Equal(txCountBefore, await db.PortfolioTransactions.CountAsync());
        }

        [Fact]
        public async Task UnknownCostCycle1_FullSell_ThenKnownCostCycle2_ResetsCostBasis_KeepsRealizedPartial_AndPropagatesOnEditDelete()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-cycle-unknown-to-known";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Cycle Portfolio",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 10000m
            });

            // Cycle 1: Unknown cost (100 shares via current_value), then full sell @ 25
            var c1Buy = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "HRHO",
                Name = "EFG Holding",
                Currency = "EGP",
                EntryMode = "current_value",
                TotalValue = 2000m,
                UnitPrice = 20m,
                ConfirmEstimatedQuantity = true,
                SettlementMode = "already_owned",
                TransactionDate = DateTime.UtcNow.AddDays(-10)
            });

            var c1Sell = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = c1Buy.PositionId,
                Symbol = "HRHO",
                Quantity = 100m,
                UnitPrice = 25m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-8)
            });

            var mid1 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pMid1 = Assert.Single(mid1.Summary.Positions);
            Assert.Equal(0m, pMid1.Quantity);
            Assert.Equal("partial", mid1.Summary.RealizedPnLStatus);
            Assert.Equal("unknown_cost", mid1.Summary.RealizedPnLIncompleteReason);

            // Cycle 2: Known cost buy 10 @ 30 + 10 fee -> AvgCost = 31
            var c2Buy = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = c1Buy.PositionId,
                Symbol = "HRHO",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 30m,
                FeeAmount = 10m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-5)
            });

            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, c1Buy.PositionId!.Value, new UpdatePositionValuationRequest
            {
                CurrentPrice = 40m
            });

            var mid2 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pMid2 = Assert.Single(mid2.Summary.Positions);
            Assert.Equal(10m, pMid2.Quantity);
            Assert.True(pMid2.HasKnownCostBasis);
            Assert.Equal(31m, pMid2.AverageCostPerUnit);
            Assert.Equal(90m, pMid2.UnrealizedPnL); // (40 - 31) * 10
            Assert.True(mid2.Summary.HasFullCostBasis);
            Assert.Equal(90m, mid2.Summary.UnrealizedPnL);
            // Historical Cycle 1 unknown-cost sell keeps portfolio RealizedPnL partial!
            Assert.Equal("partial", mid2.Summary.RealizedPnLStatus);
            Assert.Equal("unknown_cost", mid2.Summary.RealizedPnLIncompleteReason);
            Assert.Null(mid2.Summary.RealizedPnL);

            // Partial sell in Cycle 2: 4 @ 40 - 4 fee -> (40-31)*4 - 4 = 32 EGP
            var c2Sell = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = c1Buy.PositionId,
                Symbol = "HRHO",
                Quantity = 4m,
                UnitPrice = 40m,
                FeeAmount = 4m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-2)
            });
            Assert.Equal(32m, c2Sell.RealizedPnL);

            // Edit Cycle 1 Sell from 100 -> 90 so qty no longer reaches 0 before Cycle 2 Buy!
            await svc.UpdateTransactionAsync(userId, portfolio.AccountId, c1Sell.Id, new UpdatePortfolioTransactionRequest
            {
                Quantity = 90m
            });

            var afterEditC1 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pAfterEdit = Assert.Single(afterEditC1.Summary.Positions);
            Assert.Equal(16m, pAfterEdit.Quantity); // (100 - 90) + 10 - 4
            Assert.False(pAfterEdit.HasKnownCostBasis);
            Assert.Null(pAfterEdit.AverageCostPerUnit);
            Assert.Null(pAfterEdit.UnrealizedPnL);

            // Delete Cycle 1 Sell & Cycle 1 Buy -> Cycle 2 becomes complete and clean!
            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, c1Sell.Id);
            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, c1Buy.Id);

            var afterDelC1 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pAfterDel = Assert.Single(afterDelC1.Summary.Positions);
            Assert.Equal(6m, pAfterDel.Quantity);
            Assert.True(pAfterDel.HasKnownCostBasis);
            Assert.Equal(31m, pAfterDel.AverageCostPerUnit);
            Assert.Equal("complete", afterDelC1.Summary.RealizedPnLStatus);
            Assert.Equal(32m, afterDelC1.Summary.RealizedPnL);
        }

        [Fact]
        public async Task KnownCostCycle1_FullSell_ThenUnknownCostCycle2_KeepsCycle1RealizedPnL_AndDoesNotInheritOldCost()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-cycle-known-to-unknown";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Reverse Cycle",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 10000m
            });

            // Cycle 1: Buy 10 @ 100, full Sell 10 @ 130 -> +300 EGP realized
            var c1Buy = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 100m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-10)
            });

            await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = c1Buy.PositionId,
                Symbol = "COMI",
                Quantity = 10m,
                UnitPrice = 130m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-8)
            });

            // Cycle 2: Unknown cost entry (5 shares @ 140 = 700 EGP)
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = c1Buy.PositionId,
                Symbol = "COMI",
                Currency = "EGP",
                EntryMode = "current_value",
                TotalValue = 700m,
                UnitPrice = 140m,
                ConfirmEstimatedQuantity = true,
                SettlementMode = "already_owned",
                TransactionDate = DateTime.UtcNow.AddDays(-3)
            });

            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pos = Assert.Single(details.Summary.Positions);
            Assert.Equal(5m, pos.Quantity);
            Assert.False(pos.HasKnownCostBasis);
            Assert.Null(pos.AverageCostPerUnit);
            Assert.Null(pos.UnrealizedPnL);
            // Cycle 1 realized profit remains known and complete!
            Assert.Equal("complete", details.Summary.RealizedPnLStatus);
            Assert.Equal(300m, details.Summary.RealizedPnL);
        }

        [Fact]
        public async Task OpeningHolding_UnknownQuantity_ShowsValueInHomeDetailsNetWorth_RequiresConfirmBeforeSell_PreservesManualValuationAfterPartialSell()
        {
            var (conn, db, svc, accSvc, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-opening-holding";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 0m
            });

            // 1. Create OpeningHolding with known value 15,000 EGP and unknown quantity
            var openTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "FWRY",
                Name = "Fawry",
                AssetClass = "stock",
                Market = "EGX",
                Currency = "EGP",
                EntryMode = "current_value",
                TotalValue = 15000m,
                SettlementMode = "already_owned",
                UserReportedChange = 1200m,
                TransactionDate = DateTime.UtcNow.AddDays(-5)
            });

            Assert.Equal("OpeningHolding", openTx.Type);
            Assert.Null(openTx.Quantity);

            var details1 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(15000m, details1.Summary.WorthNow);
            Assert.Equal(15000m, details1.Summary.OpeningValue);
            Assert.Equal(0m, details1.Summary.PutIn);
            Assert.Null(details1.Summary.SimpleReturn);

            var pos1 = Assert.Single(details1.Summary.Positions);
            Assert.True(pos1.IsQuantityUnknown);
            Assert.Equal(0m, pos1.Quantity);
            Assert.Equal(15000m, pos1.MarketValue);
            Assert.Equal(1200m, pos1.UserReportedChange);
            Assert.Null(pos1.UnrealizedPnL);

            var wealth1 = await accSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(15000m, wealth1.NetWorth);
            var home1 = Assert.Single(await accSvc.GetAccountsAsync(userId), a => a.Id == portfolio.AccountId);
            Assert.Equal(15000m, home1.Balance);

            // Sell must fail before confirming quantity
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
                {
                    PositionId = pos1.Id,
                    Symbol = "FWRY",
                    Quantity = 20m,
                    UnitPrice = 160m,
                    SettlementMode = "portfolio_cash"
                }));

            // 2. Confirm quantity = 100 -> ManualUnitPrice = 150, MarketValue = 15,000
            var confirmed = await svc.ConfirmPositionQuantityAsync(userId, portfolio.AccountId, pos1.Id,
                new ConfirmPositionQuantityRequest { Quantity = 100m, IsConfirmed = true });
            Assert.False(confirmed.IsQuantityUnknown);
            Assert.Equal(100m, confirmed.Quantity);
            Assert.Equal(150m, confirmed.ManualUnitPrice);
            Assert.Equal(15000m, confirmed.MarketValue);
            Assert.False(confirmed.HasKnownCostBasis);

            // 3. Partial sell 20 shares @ 160 -> remaining 80 * 150 = 12,000 (NOT 15,000 and NOT 80 * 160)
            var sellTx = await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                PositionId = pos1.Id,
                Symbol = "FWRY",
                Quantity = 20m,
                UnitPrice = 160m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-2)
            });

            var details2 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pos2 = Assert.Single(details2.Summary.Positions);
            Assert.Equal(80m, pos2.Quantity);
            Assert.Equal(150m, pos2.ManualUnitPrice);
            Assert.Equal(12000m, pos2.MarketValue);
            Assert.Equal(3200m, details2.Summary.CashBalance);
            Assert.Equal(15200m, details2.Summary.WorthNow);
            Assert.Equal("partial", details2.Summary.RealizedPnLStatus);

            // 4. Delete sell -> reverts to 100 * 150 = 15,000
            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, sellTx.Id);
            var details3 = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pos3 = Assert.Single(details3.Summary.Positions);
            Assert.Equal(100m, pos3.Quantity);
            Assert.Equal(15000m, pos3.MarketValue);
            Assert.Equal(0m, details3.Summary.CashBalance);
        }

        [Fact]
        public async Task PutIn_TookOut_SimpleReturn_NoInitialCashDoubleCount()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-putin-no-double";

            var bank = new Account { UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 20000m, Status = "active" };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            // 1. Initial cash = 5,000 (creates 1 TopUp row + InitialBalance = 5,000)
            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 5000m
            });

            // 2. Buy 3,000 from portfolio_cash (internal conversion -> must NOT add to PutIn)
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 30m,
                UnitPrice = 100m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-5)
            });

            // 3. Buy 2,000 from liquid_account (Bank -> must add +2,000 to PutIn)
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "ETEL",
                Name = "Telecom Egypt",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 20m,
                UnitPrice = 100m,
                SettlementMode = "liquid_account",
                FundingAccountId = bank.Id,
                TransactionDate = DateTime.UtcNow.AddDays(-4)
            });

            // 4. Already owned known cost 4,000 (must add +4,000 once to PutIn)
            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "HRHO",
                Name = "EFG",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 40m,
                UnitPrice = 100m,
                SettlementMode = "already_owned",
                TransactionDate = DateTime.UtcNow.AddDays(-3)
            });

            // Sell 10 COMI @ 120 to portfolio_cash (stays inside -> TookOut must remain 0)
            await svc.SellPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Quantity = 10m,
                UnitPrice = 120m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-2)
            });

            // Withdraw 500 to Bank (TookOut = 500)
            await svc.WithdrawCashAsync(userId, portfolio.AccountId, new PortfolioCashTransferRequest
            {
                Amount = 500m,
                FundingAccountId = bank.Id,
                TransactionDate = DateTime.UtcNow.AddDays(-1)
            });

            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(11000m, details.Summary.PutIn); // 5,000 + 0 + 2,000 + 4,000
            Assert.Equal(500m, details.Summary.TookOut);
            Assert.Equal(0m, details.Summary.OpeningValue);
            // Cash: 5,000 - 3,000 + 1,200 - 500 = 2,700
            // Positions at cost fallback: COMI (20*100=2,000) + ETEL (20*100=2,000) + HRHO (40*100=4,000) = 8,000
            // WorthNow = 10,700; SimpleReturn = 10,700 + 500 - 11,000 = +200
            Assert.Equal(10700m, details.Summary.WorthNow);
            Assert.Equal(200m, details.Summary.SimpleReturn);
        }

        [Fact]
        public async Task Lifecycle_ArchiveStaysInNetWorth_CloseRequiresZeroAndLocksHistory_WriteOffExcludesFromNetWorth()
        {
            var (conn, db, svc, accSvc, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-lifecycle";

            var bank = new Account { UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 10000m, Status = "active" };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 2000m,
                FundingAccountId = bank.Id
            });

            // Archive -> stays in Net Worth, hidden from active portfolios, mutations locked
            var archived = await svc.CloseOrArchivePortfolioAsync(userId, portfolio.AccountId, new ClosePortfolioRequest { Mode = "archive" });
            Assert.Equal("archived", archived.Status);
            Assert.True(archived.IsReadOnly);
            Assert.Empty(await svc.GetPortfoliosAsync(userId));
            Assert.Equal(10000m, (await accSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                svc.TopUpCashAsync(userId, portfolio.AccountId, new PortfolioCashTransferRequest { Amount = 500m, FundingAccountId = bank.Id }));

            // Unarchive -> back to active, cannot close while Cash > 0
            await svc.CloseOrArchivePortfolioAsync(userId, portfolio.AccountId, new ClosePortfolioRequest { Mode = "unarchive" });
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                svc.CloseOrArchivePortfolioAsync(userId, portfolio.AccountId, new ClosePortfolioRequest { Mode = "close" }));

            // Withdraw remaining 2,000 -> Close succeeds -> removed from Net Worth, bank stays 10,000, history locked
            await svc.WithdrawCashAsync(userId, portfolio.AccountId, new PortfolioCashTransferRequest { Amount = 2000m, FundingAccountId = bank.Id });
            var closed = await svc.CloseOrArchivePortfolioAsync(userId, portfolio.AccountId, new ClosePortfolioRequest { Mode = "close" });
            Assert.Equal("closed", closed.Status);
            Assert.True(closed.IsReadOnly);
            Assert.All( (await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId)).Transactions, tx => Assert.True(tx.IsLocked) );
            Assert.Equal(10000m, (await accSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);

            // Second portfolio Write-off -> removed from Net Worth without touching Bank balance!
            var p2 = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Dead Exchange",
                BrokerPlatform = "Other",
                Currency = "EGP",
                InitialCash = 1000m,
                FundingAccountId = bank.Id
            });
            Assert.Equal(10000m, (await accSvc.GetTotalWealthSummaryAsync(userId)).NetWorth); // 9000 bank + 1000 p2
            var writtenOff = await svc.CloseOrArchivePortfolioAsync(userId, p2.AccountId, new ClosePortfolioRequest { Mode = "write_off" });
            Assert.Equal("written_off", writtenOff.Status);
            Assert.Equal(9000m, (await accSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);
            Assert.Equal(9000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
        }

        [Fact]
        public async Task Chart_SingleValuationFromDaysAgo_DoesNotCountCarriedAsTwoRealPoints_AndBuyDoesNotCreateValuationPoint()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-chart-real";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 10000m
            });

            // Buy 100 shares @ 50 EGP 5 days ago (execution price is NOT a valuation/market point)
            var buyTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "FWRY",
                Name = "Fawry",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 100m,
                UnitPrice = 50m,
                SettlementMode = "portfolio_cash",
                TransactionDate = DateTime.UtcNow.AddDays(-5)
            });

            var detailsOnlyBuy = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Empty(detailsOnlyBuy.Summary.ChartSeries);

            // Add ONE manual valuation 4 days ago -> carried points to today must NOT count as >= 2 real points
            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, buyTx.PositionId!.Value,
                new UpdatePositionValuationRequest
                {
                    CurrentPrice = 55m,
                    RecordedAt = DateTime.UtcNow.AddDays(-4)
                });

            var detailsOneVal = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Empty(detailsOneVal.Summary.ChartSeries);

            // Add SECOND manual valuation today -> now >= 2 real points -> ChartSeries populated
            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, buyTx.PositionId!.Value,
                new UpdatePositionValuationRequest
                {
                    CurrentPrice = 60m,
                    RecordedAt = DateTime.UtcNow
                });

            var detailsTwoVals = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.NotEmpty(detailsTwoVals.Summary.ChartSeries);
            Assert.Contains(detailsTwoVals.Summary.ChartSeries, p => p.PointType == "user_valuation");
            Assert.Contains(detailsTwoVals.Summary.ChartSeries, p => p.PointType == "carried");
        }

        [Fact]
        public async Task WalletService_BlocksEditAndDeleteOfTransfer_WhenLinkedPortfolioIsClosedOrWrittenOff()
        {
            var (conn, db, svc, _, walletSvc) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-wallet-lock";

            var bank = new Account { UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 10000m, Status = "active" };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 2000m,
                FundingAccountId = bank.Id
            });

            // Withdraw all 2000 back so we can close the portfolio
            await svc.WithdrawCashAsync(userId, portfolio.AccountId, new PortfolioCashTransferRequest
            {
                Amount = 2000m,
                FundingAccountId = bank.Id
            });
            await svc.CloseOrArchivePortfolioAsync(userId, portfolio.AccountId, new ClosePortfolioRequest { Mode = "close" });

            var walletTxs = await walletSvc.GetTransactionsAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransactionFilterDto());
            Assert.Equal(2, walletTxs.Transactions.Count);
            var transferTx = walletTxs.Transactions[0];

            // Attempt to edit or delete via WalletService directly must throw and NOT change bank balance
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.UpdateTransactionAsync(transferTx.Id, userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = transferTx.Title,
                    Type = transferTx.Type,
                    Amount = 9999m,
                    Currency = "EGP",
                    AccountId = transferTx.AccountId,
                    ToAccountId = transferTx.ToAccountId,
                    TransactionDate = transferTx.TransactionDate
                }));

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.DeleteTransactionAsync(transferTx.Id, userId));

            // Bank balance & historical read remain intact
            Assert.Equal(10000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            Assert.Equal(2, (await walletSvc.GetTransactionsAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransactionFilterDto())).Transactions.Count);
        }

        [Fact]
        public async Task Chart_SameDayMarketAndUserValuation_UsesLatestByTimestamp_AndMatchesPointType()
        {
            var day1 = DateTime.UtcNow.Date.AddDays(-2);
            var day2 = DateTime.UtcNow.Date.AddDays(-1);
            var mockMd = new Mock<IMarketDataService>();
            mockMd.Setup(m => m.GetHistoryAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string?>(), It.IsAny<int>(), It.IsAny<CancellationToken>()))
                .ReturnsAsync(new List<MarketPricePointDto>
                {
                    // Day1: Market at 10:00 = 55; Day2: Market at 16:00 = 65
                    new() { Timestamp = day1.AddHours(10), Price = 55m, Source = "market" },
                    new() { Timestamp = day2.AddHours(16), Price = 65m, Source = "market" }
                });

            var (conn, db, svc, _, _) = CreateHarness(mockMd.Object);
            using var _ = conn;
            using var __ = db;
            const string userId = "user-chart-same-day";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 0m
            });

            var buyTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "FWRY",
                Name = "Fawry",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 50m,
                SettlementMode = "already_owned",
                TransactionDate = day1.AddHours(9)
            });

            // Day1: User Valuation at 14:00 (62) is NEWER than Market at 10:00 (55) -> uses 62 & "user_valuation"
            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, buyTx.PositionId!.Value,
                new UpdatePositionValuationRequest
                {
                    CurrentPrice = 62m,
                    RecordedAt = day1.AddHours(14)
                });

            // Day2: User Valuation at 10:00 (58) is OLDER than Market at 16:00 (65) -> uses 65 & "market"
            await svc.UpdatePositionValuationAsync(userId, portfolio.AccountId, buyTx.PositionId!.Value,
                new UpdatePositionValuationRequest
                {
                    CurrentPrice = 58m,
                    RecordedAt = day2.AddHours(10)
                });

            var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var pt1 = details.Summary.ChartSeries.Single(p => p.Date.Date == day1);
            var pt2 = details.Summary.ChartSeries.Single(p => p.Date.Date == day2);

            Assert.Equal(620m, pt1.Value);
            Assert.Equal("user_valuation", pt1.PointType);

            Assert.Equal(650m, pt2.Value);
            Assert.Equal("market", pt2.PointType);
        }

        [Fact]
        public async Task WalletService_RejectsActivePortfolioMutationsAndDirectTransfers_PreservesBalancesPutInTookOutAndNetWorth()
        {
            var (conn, db, svc, accSvc, walletSvc) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-wallet-guard-active";

            var bank = new Account { UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 10000m, Status = "active" };
            var cash = new Account { UserId = userId, Name = "Cash", Type = "cash", Currency = "EGP", Balance = 5000m, Status = "active" };
            db.Accounts.AddRange(bank, cash);
            await db.SaveChangesAsync();

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Thndr Active",
                BrokerPlatform = "Thndr",
                Currency = "EGP",
                InitialCash = 2000m,
                FundingAccountId = bank.Id
            });

            var buyTx = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "COMI",
                Name = "CIB",
                Currency = "EGP",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 100m,
                SettlementMode = "liquid_account",
                FundingAccountId = bank.Id
            });

            // Normal transfer between liquid accounts
            var normalTransfer = await walletSvc.TransferAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransferRequestDto
            {
                FromAccountId = bank.Id,
                ToAccountId = cash.Id,
                Amount = 500m
            });

            // Baseline assertions: Bank = 10000 - 2000 - 1000 - 500 = 6500; Cash = 5500; Portfolio Cash = 2000; Holding = 1000 -> NetWorth = 15000
            async Task AssertBaselineUnchangedAsync()
            {
                Assert.Equal(6500m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
                Assert.Equal(5500m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
                Assert.Equal(2000m, (await db.Accounts.FindAsync(portfolio.AccountId))!.Balance);

                var details = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
                Assert.Equal(3000m, details.Summary.PutIn);
                Assert.Equal(0m, details.Summary.TookOut);
                Assert.Equal(2, details.Transactions.Count);

                var wealth = await accSvc.GetTotalWealthSummaryAsync(userId);
                Assert.Equal(15000m, wealth.NetWorth);
            }

            await AssertBaselineUnchangedAsync();

            var walletTxs = (await walletSvc.GetTransactionsAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransactionFilterDto())).Transactions;
            var topUpWalletTx = walletTxs.Single(t => t.Title.Contains("Portfolio Top-Up"));
            var buyWalletTx = walletTxs.Single(t => t.Title.Contains("Buy COMI"));

            // 1. Reject editing & deleting TopUp WalletTransaction on active portfolio
            var ex1 = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.UpdateTransactionAsync(topUpWalletTx.Id, userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = topUpWalletTx.Title,
                    Type = topUpWalletTx.Type,
                    Amount = 9999m,
                    Currency = "EGP",
                    AccountId = topUpWalletTx.AccountId,
                    ToAccountId = topUpWalletTx.ToAccountId
                }));
            Assert.Contains("portfolio", ex1.Message, StringComparison.OrdinalIgnoreCase);
            await AssertBaselineUnchangedAsync();

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.DeleteTransactionAsync(topUpWalletTx.Id, userId));
            await AssertBaselineUnchangedAsync();

            // 2. Reject editing & deleting liquid-funded Buy WalletTransaction on active portfolio
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.UpdateTransactionAsync(buyWalletTx.Id, userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = buyWalletTx.Title,
                    Type = buyWalletTx.Type,
                    Amount = 4444m,
                    Currency = "EGP",
                    AccountId = buyWalletTx.AccountId,
                    ToAccountId = buyWalletTx.ToAccountId
                }));
            await AssertBaselineUnchangedAsync();

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.DeleteTransactionAsync(buyWalletTx.Id, userId));
            await AssertBaselineUnchangedAsync();

            // 3. Reject general TransferAsync to or from portfolio
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.TransferAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransferRequestDto
                {
                    FromAccountId = bank.Id,
                    ToAccountId = portfolio.AccountId,
                    Amount = 300m
                }));
            await AssertBaselineUnchangedAsync();

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.TransferAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransferRequestDto
                {
                    FromAccountId = portfolio.AccountId,
                    ToAccountId = bank.Id,
                    Amount = 300m
                }));
            await AssertBaselineUnchangedAsync();

            // 4. Reject AddTransactionAsync touching portfolio (source or destination)
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.AddTransactionAsync(userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = "Bypass deposit",
                    Type = "Deposit",
                    Amount = 500m,
                    Currency = "EGP",
                    AccountId = portfolio.AccountId
                }));
            await AssertBaselineUnchangedAsync();

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.AddTransactionAsync(userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = "Bypass transfer",
                    Type = "Transfer",
                    Amount = 500m,
                    Currency = "EGP",
                    AccountId = bank.Id,
                    ToAccountId = portfolio.AccountId
                }));
            await AssertBaselineUnchangedAsync();

            // 5. Reject editing a normal transfer to redirect destination or source to portfolio
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.UpdateTransactionAsync(normalTransfer.Id, userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = normalTransfer.Title,
                    Type = "Transfer",
                    Amount = 500m,
                    Currency = "EGP",
                    AccountId = bank.Id,
                    ToAccountId = portfolio.AccountId
                }));
            await AssertBaselineUnchangedAsync();

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletSvc.UpdateTransactionAsync(normalTransfer.Id, userId, new Mahfazti.Core.DTOs.Wallet.AddTransactionDto
                {
                    Title = normalTransfer.Title,
                    Type = "Transfer",
                    Amount = 500m,
                    Currency = "EGP",
                    AccountId = portfolio.AccountId,
                    ToAccountId = cash.Id
                }));
            await AssertBaselineUnchangedAsync();

            // Historical transactions remain readable
            Assert.Equal(3, (await walletSvc.GetTransactionsAsync(userId, new Mahfazti.Core.DTOs.Wallet.TransactionFilterDto())).Transactions.Count);

            // 6. Valid edit & delete through PortfolioService still update BOTH sides atomically
            var pDetailsBefore = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            var topUpPortfolioTx = pDetailsBefore.Transactions.Single(t => t.Type == "TopUp");

            await svc.UpdateTransactionAsync(userId, portfolio.AccountId, topUpPortfolioTx.Id, new UpdatePortfolioTransactionRequest
            {
                GrossAmount = 2500m
            });
            Assert.Equal(6000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            Assert.Equal(2500m, (await db.Accounts.FindAsync(portfolio.AccountId))!.Balance);
            var detailsAfterEdit = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(3500m, detailsAfterEdit.Summary.PutIn);
            Assert.Equal(15000m, (await accSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);

            await svc.DeleteTransactionAsync(userId, portfolio.AccountId, topUpPortfolioTx.Id);
            Assert.Equal(8500m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            Assert.Equal(0m, (await db.Accounts.FindAsync(portfolio.AccountId))!.Balance);
            var detailsAfterDelete = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId);
            Assert.Equal(1000m, detailsAfterDelete.Summary.PutIn);
            Assert.Equal(15000m, (await accSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);
        }

        [Fact]
        public async Task StaleCachedMarketPrice_ExceedingMarketWindow_ForcesPartialValuationAndNullReturn()
        {
            var (conn, db, svc, _, _) = CreateHarness();
            using var _ = conn;
            using var __ = db;
            const string userId = "user-stale-cached";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "US Stale Test",
                BrokerPlatform = "IBKR",
                Currency = "USD"
            });

            var buy = await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "AAPL",
                Name = "Apple",
                Currency = "USD",
                EntryMode = "quantity_price",
                Quantity = 10m,
                UnitPrice = 300m,
                SettlementMode = "already_owned"
            });

            var pos = (await db.PortfolioPositions.FindAsync(buy.PositionId!.Value))!;
            // 2-day-old cached equity price (within 5-day weekend/holiday tolerance) -> still valued
            pos.CurrentPrice = 350m;
            pos.PriceStatus = "cached";
            pos.PriceSource = "twelvedata";
            pos.MarketPriceUpdatedAt = DateTime.UtcNow.AddDays(-2);
            pos.PriceUpdatedAt = pos.MarketPriceUpdatedAt;
            await db.SaveChangesAsync();

            var validSummary = (await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId)).Summary;
            Assert.Equal("complete", validSummary.ValuationStatus);
            Assert.Equal(3500m, validSummary.WorthNow);

            // 7-day-old cached equity price (> 5-day threshold) -> partial valuation, WorthNow = null, SimpleReturn = null
            pos.MarketPriceUpdatedAt = DateTime.UtcNow.AddDays(-7);
            pos.PriceUpdatedAt = pos.MarketPriceUpdatedAt;
            await db.SaveChangesAsync();

            var staleSummary = (await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId)).Summary;
            Assert.Equal("partial", staleSummary.ValuationStatus);
            Assert.Null(staleSummary.WorthNow);
            Assert.Null(staleSummary.SimpleReturn);
            Assert.Contains("AAPL", staleSummary.UnpricedSymbols);
        }

        [Fact]
        public async Task SahmkQuoteWithoutUpdatedAt_DoesNotFakeUtcNow_ValuesWhileFreshDelayed_BecomesPartialWhenCached()
        {
            var mockMd = new Mock<IMarketDataService>();
            // 1. Fresh delayed SAHMK quote with NULL PriceUpdatedAt (missing updated_at)
            mockMd.Setup(m => m.GetQuoteAsync("2222", "TADAWUL", "SAR", null, It.IsAny<CancellationToken>()))
                .ReturnsAsync(new Mahfazti.Core.DTOs.MarketQuoteDto
                {
                    Symbol = "2222",
                    Market = "TADAWUL",
                    Currency = "SAR",
                    Price = 27.50m,
                    PriceStatus = "delayed",
                    PriceSource = "sahmk",
                    PriceUpdatedAt = null,
                    HistoricalSupported = false
                });
            mockMd.Setup(m => m.GetHistoryAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string?>(), It.IsAny<int>(), It.IsAny<CancellationToken>()))
                .ReturnsAsync(new List<Mahfazti.Core.DTOs.MarketPricePointDto>());

            var (conn, db, svc, _, _) = CreateHarness(mockMd.Object);
            using var _ = conn;
            using var __ = db;
            const string userId = "user-sahmk-null-ts";

            var portfolio = await svc.CreatePortfolioAsync(userId, new CreatePortfolioRequest
            {
                Name = "Saudi Portfolio",
                BrokerPlatform = "AlRajhi",
                Currency = "SAR"
            });

            await svc.BuyPositionAsync(userId, portfolio.AccountId, new PortfolioTradeRequest
            {
                Symbol = "2222",
                Name = "Saudi Aramco",
                Market = "TADAWUL",
                Currency = "SAR",
                EntryMode = "quantity_price",
                Quantity = 100m,
                UnitPrice = 25m,
                SettlementMode = "already_owned"
            });

            var freshDetails = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId, refreshLiveQuotes: true);
            var posDto = Assert.Single(freshDetails.Summary.Positions);
            Assert.Null(posDto.PriceUpdatedAt);
            Assert.Null(posDto.MarketPriceUpdatedAt);
            Assert.Equal("delayed", posDto.PriceStatus);
            Assert.Equal("sahmk", posDto.PriceSource);
            Assert.Equal("complete", freshDetails.Summary.ValuationStatus);
            Assert.Equal(2750m, freshDetails.Summary.WorthNow);

            // Immediate read WITHOUT refreshLiveQuotes -> still valid while within fetch cache TTL
            var immediateRead = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId, refreshLiveQuotes: false);
            Assert.Equal("complete", immediateRead.Summary.ValuationStatus);
            Assert.Equal(2750m, immediateRead.Summary.WorthNow);
            Assert.Null(Assert.Single(immediateRead.Summary.Positions).PriceUpdatedAt);

            // Simulate TTL expiry (> 6h) and read WITHOUT refreshLiveQuotes -> becomes partial!
            var trackedPos = (await db.PortfolioPositions.FindAsync(posDto.Id))!;
            trackedPos.MarketPriceFetchedAtUtc = DateTime.UtcNow.AddHours(-7);
            await db.SaveChangesAsync();

            var expiredNoRefresh = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId, refreshLiveQuotes: false);
            Assert.Equal("partial", expiredNoRefresh.Summary.ValuationStatus);
            Assert.Null(expiredNoRefresh.Summary.WorthNow);
            Assert.Contains("2222", expiredNoRefresh.Summary.UnpricedSymbols);

            // New fetch restores complete valuation while PriceUpdatedAt remains null
            var recovered = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId, refreshLiveQuotes: true);
            Assert.Equal("complete", recovered.Summary.ValuationStatus);
            Assert.Equal(2750m, recovered.Summary.WorthNow);
            Assert.Null(Assert.Single(recovered.Summary.Positions).PriceUpdatedAt);

            // 2. After restart / outage, provider returns cached quote with NULL PriceUpdatedAt -> treated as stale/unpriced (partial)
            mockMd.Setup(m => m.GetQuoteAsync("2222", "TADAWUL", "SAR", null, It.IsAny<CancellationToken>()))
                .ReturnsAsync(new Mahfazti.Core.DTOs.MarketQuoteDto
                {
                    Symbol = "2222",
                    Market = "TADAWUL",
                    Currency = "SAR",
                    Price = 27.50m,
                    PriceStatus = "cached",
                    PriceSource = "sahmk",
                    PriceUpdatedAt = null,
                    HistoricalSupported = false
                });

            var cachedDetails = await svc.GetPortfolioDetailsAsync(userId, portfolio.AccountId, refreshLiveQuotes: true);
            var cachedPos = Assert.Single(cachedDetails.Summary.Positions);
            Assert.Null(cachedPos.PriceUpdatedAt);
            Assert.Equal("cached", cachedPos.PriceStatus);
            Assert.Equal("partial", cachedDetails.Summary.ValuationStatus);
            Assert.Null(cachedDetails.Summary.WorthNow);
        }
    }
}
