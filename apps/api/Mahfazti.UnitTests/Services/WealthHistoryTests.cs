using System;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class WealthHistoryTests
    {
        private static (
            SqliteConnection Conn,
            ApplicationDbContext Db,
            AccountService AccountService
        ) CreateHarness()
        {
            var conn = new SqliteConnection("DataSource=:memory:");
            conn.Open();
            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(conn)
                .Options;
            var db = new ApplicationDbContext(options);
            db.Database.EnsureCreated();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var metalTxRepo = new Repository<AccountMetalTransaction>(db, Mock.Of<ILogger<Repository<AccountMetalTransaction>>>());
            var assetTxRepo = new Repository<AccountAssetTransaction>(db, Mock.Of<ILogger<Repository<AccountAssetTransaction>>>());
            var walletTxRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var metalSnapRepo = new Repository<AccountMetalValuationSnapshot>(db, Mock.Of<ILogger<Repository<AccountMetalValuationSnapshot>>>());
            var posRepo = new Repository<PortfolioPosition>(db, Mock.Of<ILogger<Repository<PortfolioPosition>>>());
            var currRepo = new Repository<Currency>(db, Mock.Of<ILogger<Repository<Currency>>>());
            var goalLinkRepo = new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>());
            var goalRepo = new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>());
            var portTxRepo = new Repository<PortfolioTransaction>(db, Mock.Of<ILogger<Repository<PortfolioTransaction>>>());
            var goalTxRepo = new Repository<SavingsGoalTransaction>(db, Mock.Of<ILogger<Repository<SavingsGoalTransaction>>>());
            var dailyFxRepo = new Repository<DailyExchangeRateHistory>(db, Mock.Of<ILogger<Repository<DailyExchangeRateHistory>>>());
            var marketHistRepo = new Repository<MarketHistoryPointCache>(db, Mock.Of<ILogger<Repository<MarketHistoryPointCache>>>());
            var wealthSnapRepo = new Repository<WealthSnapshot>(db, Mock.Of<ILogger<Repository<WealthSnapshot>>>());

            var svc = new AccountService(
                accountRepo,
                instRepo,
                metalTxRepo,
                assetTxRepo,
                walletTxRepo,
                Mock.Of<IPreciousMetalsService>(),
                Mock.Of<ILogger<AccountService>>(),
                metalSnapshotRepo: metalSnapRepo,
                historicalMetalsService: null,
                portfolioPositionRepo: posRepo,
                currencyRepo: currRepo,
                goalLinkRepo: goalLinkRepo,
                savingsGoalRepo: goalRepo,
                portfolioTxRepo: portTxRepo,
                savingsGoalTxRepo: goalTxRepo,
                dailyFxRepo: dailyFxRepo,
                marketHistoryRepo: marketHistRepo,
                wealthSnapshotRepo: wealthSnapRepo);

            return (conn, db, svc);
        }

        [Fact]
        public async Task NewUser_WithNoAccounts_ReturnsNoHistory()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var result = await svc.GetWealthHistoryAsync("new-user", "1M");
            Assert.False(result.HasHistory);
            Assert.Empty(result.Points);
            Assert.Equal("EGP", result.BaseCurrency);
        }

        [Fact]
        public async Task AccountWithDatedTransactions_ReplaysHistoryAndHandlesEditsAndDeletes()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-tx-history";
            var today = DateTime.UtcNow.Date;
            var dStart = today.AddDays(-5);
            var dDeposit = today.AddDays(-3);
            var dExpense = today.AddDays(-1);

            var bank = new Account
            {
                UserId = userId,
                Name = "CIB",
                Type = "bank",
                Currency = "EGP",
                Balance = 1300m,
                InitialBalance = 1000m,
                CreatedAt = dStart
            };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            var depTx = new WalletTransaction
            {
                UserId = userId,
                AccountId = bank.Id,
                Title = "Salary",
                Type = "Deposit",
                Amount = 500m,
                Currency = "EGP",
                TransactionDate = dDeposit
            };
            var expTx = new WalletTransaction
            {
                UserId = userId,
                AccountId = bank.Id,
                Title = "Groceries",
                Type = "Expense",
                Amount = 200m,
                Currency = "EGP",
                TransactionDate = dExpense
            };
            db.WalletTransactions.AddRange(depTx, expTx);
            await db.SaveChangesAsync();

            var history = await svc.GetWealthHistoryAsync(userId, "1M");
            Assert.True(history.HasHistory);
            Assert.Equal(1000m, history.Points.First(p => p.Date.Date == dStart).NetWorth);
            Assert.Equal(1500m, history.Points.First(p => p.Date.Date == dDeposit).NetWorth);
            Assert.Equal(1300m, history.Points.First(p => p.Date.Date == dExpense).NetWorth);
            Assert.Equal(1300m, history.Points.Last().NetWorth);

            // Soft-delete the expense and update balance -> historical points update immediately
            expTx.IsDeleted = true;
            expTx.UpdatedAt = DateTime.UtcNow;
            bank.Balance = 1500m;
            bank.UpdatedAt = DateTime.UtcNow;
            await db.SaveChangesAsync();

            var afterDelete = await svc.GetWealthHistoryAsync(userId, "1M");
            Assert.Equal(1500m, afterDelete.Points.First(p => p.Date.Date == dExpense).NetWorth);
            Assert.Equal(1500m, afterDelete.Points.Last().NetWorth);
        }

        [Fact]
        public async Task CreditCardDebtAndNegativeNetWorth_AreTrackedAccurately()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-cc";
            var today = DateTime.UtcNow.Date;
            var dStart = today.AddDays(-4);
            var dPurchase = today.AddDays(-2);
            var dRepay = today.AddDays(-1);

            var bank = new Account
            {
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 1000m, // started 2000, paid 1000 to card
                CreatedAt = dStart
            };
            var card = new Account
            {
                UserId = userId,
                Name = "Visa",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 2500m, // +3500 purchase, -1000 repayment
                CreatedAt = dStart
            };
            db.Accounts.AddRange(bank, card);
            await db.SaveChangesAsync();

            db.WalletTransactions.AddRange(
                new WalletTransaction
                {
                    UserId = userId,
                    AccountId = card.Id,
                    Title = "Laptop",
                    Type = "Expense",
                    Amount = 3500m,
                    Currency = "EGP",
                    TransactionDate = dPurchase
                },
                new WalletTransaction
                {
                    UserId = userId,
                    AccountId = bank.Id,
                    ToAccountId = card.Id,
                    Title = "Card Payment",
                    Type = "Transfer",
                    Amount = 1000m,
                    Currency = "EGP",
                    TransactionDate = dRepay
                });
            await db.SaveChangesAsync();

            var history = await svc.GetWealthHistoryAsync(userId, "1M");
            var pStart = history.Points.First(p => p.Date.Date == dStart);
            var pPurchase = history.Points.First(p => p.Date.Date == dPurchase);
            var pRepay = history.Points.First(p => p.Date.Date == dRepay);

            Assert.Equal(2000m, pStart.NetWorth);
            Assert.Equal(0m, pStart.TotalDebtsAndCredit);

            Assert.Equal(3500m, pPurchase.TotalDebtsAndCredit);
            Assert.Equal(-1500m, pPurchase.NetWorth); // 2000 cash - 3500 debt

            Assert.Equal(2500m, pRepay.TotalDebtsAndCredit);
            Assert.Equal(-1500m, pRepay.NetWorth); // 1000 cash - 2500 debt (transfer preserves NetWorth)
        }

        [Fact]
        public async Task AssetValuationChangeAndLinkedCertificateGoal_DoNotDoubleCount()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-asset-goal";
            var today = DateTime.UtcNow.Date;
            var dStart = today.AddDays(-6);
            var dVal = today.AddDays(-2);

            var prop = new Account
            {
                UserId = userId,
                Name = "Apartment",
                Type = "investment",
                Currency = "EGP",
                Balance = 120000m,
                CreatedAt = dStart
            };
            var cert = new Account
            {
                UserId = userId,
                Name = "27% Cert",
                Type = "certificate",
                Currency = "EGP",
                Balance = 50000m,
                CreatedAt = dStart
            };
            db.Accounts.AddRange(prop, cert);
            await db.SaveChangesAsync();

            db.AccountAssetTransactions.Add(new AccountAssetTransaction
            {
                AccountId = prop.Id,
                UserId = userId,
                Type = "Valuation",
                Amount = 120000m,
                OldValue = 100000m,
                Currency = "EGP",
                Title = "Revaluation",
                TransactionDate = dVal
            });

            var goal = new SavingsGoal
            {
                UserId = userId,
                Name = "Emergency",
                Currency = "EGP",
                TargetAmount = 100000m,
                ContributedAmount = 10000m,
                CreatedAt = dStart
            };
            db.SavingsGoals.Add(goal);
            await db.SaveChangesAsync();

            db.CertificateGoalLinks.Add(new CertificateGoalLink
            {
                UserId = userId,
                CertificateAccountId = cert.Id,
                SavingsGoalId = goal.Id
            });
            db.SavingsGoalTransactions.Add(new SavingsGoalTransaction
            {
                UserId = userId,
                SavingsGoalId = goal.Id,
                Type = "TopUp",
                Amount = 10000m,
                FromNewContributedAmount = 10000m,
                Currency = "EGP",
                Date = dStart
            });
            await db.SaveChangesAsync();

            var history = await svc.GetWealthHistoryAsync(userId, "1M");
            var beforeVal = history.Points.First(p => p.Date.Date == dStart);
            var afterVal = history.Points.First(p => p.Date.Date == dVal);

            // Before valuation: 100,000 prop + 50,000 cert + 10,000 goal cash = 160,000 (no cert double-count)
            Assert.Equal(160000m, beforeVal.TotalAssetsValue);
            // After valuation: 120,000 prop + 50,000 cert + 10,000 goal cash = 180,000
            Assert.Equal(180000m, afterVal.TotalAssetsValue);

            var summary = await svc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(summary.NetWorth, history.Points.Last().NetWorth);
        }

        [Fact]
        public async Task MissingHistoricalFx_MarksPartialWithoutUsingCurrentRate()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-fx";
            var today = DateTime.UtcNow.Date;
            var dMissingFx = today.AddDays(-3);
            var dHasFx = today.AddDays(-1);

            db.Currencies.Add(new Currency
            {
                Code = "USD",
                NameEn = "US Dollar",
                NameAr = "دولار أمريكي",
                Symbol = "$",
                ExchangeRateToEgp = 50m,
                LastUpdated = DateTime.UtcNow
            });
            db.DailyExchangeRateHistories.Add(new DailyExchangeRateHistory
            {
                CurrencyCode = "USD",
                ExchangeRateToEgp = 48m,
                RateDate = dHasFx
            });
            db.Accounts.AddRange(
                new Account
                {
                    UserId = userId,
                    Name = "EGP Wallet",
                    Type = "cash",
                    Currency = "EGP",
                    Balance = 1000m,
                    CreatedAt = dMissingFx
                },
                new Account
                {
                    UserId = userId,
                    Name = "USD Bank",
                    Type = "bank",
                    Currency = "USD",
                    Balance = 100m,
                    CreatedAt = dMissingFx
                });
            await db.SaveChangesAsync();

            var history = await svc.GetWealthHistoryAsync(userId, "1M");
            Assert.True(history.IsPartialHistory);
            Assert.Contains("missing_historical_fx", history.PartialReasonCodes);
            Assert.Contains("USD", history.UnconvertedCurrencies);

            var pMissing = history.Points.First(p => p.Date.Date == dMissingFx);
            Assert.True(pMissing.IsPartial);
            Assert.Contains("USD", pMissing.UnconvertedCurrencies);
            Assert.Equal(1000m, pMissing.NetWorth); // Does NOT use today's 50 EGP rate!

            var pHas = history.Points.First(p => p.Date.Date == dHasFx);
            Assert.False(pHas.IsPartial);
            Assert.Equal(1000m + 4800m, pHas.NetWorth);

            var pToday = history.Points.Last();
            Assert.False(pToday.IsPartial);
            Assert.Equal(1000m + 5000m, pToday.NetWorth);
        }

        [Fact]
        public async Task BackdatedTransactionAddedLater_ExtendsWindowAndFlatSeriesPreserved()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-backdated";
            var today = DateTime.UtcNow.Date;
            var dBackdated = today.AddDays(-10);

            var acc = new Account
            {
                UserId = userId,
                Name = "Main",
                Type = "cash",
                Currency = "EGP",
                Balance = 2000m,
                CreatedAt = today
            };
            db.Accounts.Add(acc);
            await db.SaveChangesAsync();

            // Initially flat at 2000 on today only (1 point)
            var h1 = await svc.GetWealthHistoryAsync(userId, "1M");
            Assert.Single(h1.Points);

            // Add backdated deposit 10 days ago
            db.WalletTransactions.Add(new WalletTransaction
            {
                UserId = userId,
                AccountId = acc.Id,
                Title = "Backdated",
                Type = "Deposit",
                Amount = 500m,
                Currency = "EGP",
                TransactionDate = dBackdated
            });
            acc.Balance = 2500m;
            await db.SaveChangesAsync();

            var h2 = await svc.GetWealthHistoryAsync(userId, "1M");
            Assert.Equal(dBackdated, h2.FromDate?.Date);
            Assert.Equal(2500m, h2.Points.First().NetWorth);
            Assert.Equal(2500m, h2.Points.Last().NetWorth);
            Assert.True(h2.Points.All(p => p.NetWorth == 2500m)); // Flat series preserved
        }

        [Fact]
        public async Task GetTotalWealthSummaryAsync_RecordsDailyWealthSnapshot()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-snap";
            db.Accounts.Add(new Account
            {
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 4200m
            });
            await db.SaveChangesAsync();

            var summary = await svc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(4200m, summary.NetWorth);

            var snap = await db.WealthSnapshots.FirstOrDefaultAsync(s => s.UserId == userId);
            Assert.NotNull(snap);
            Assert.Equal(4200m, snap!.NetWorth);
            Assert.Equal(DateTime.UtcNow.Date, snap.SnapshotDate);
        }

        [Fact]
        public async Task WealthSnapshot_RemainsValidAfterLaterDayTransaction_ButInvalidatesOnBackdatedMutation()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-snap-valid";
            var today = DateTime.UtcNow.Date;
            var dSnap = today.AddDays(-2);
            var dBackdated = today.AddDays(-3);
            var snapSavedAt = DateTime.UtcNow.AddHours(-2);

            var usdAcc = new Account
            {
                UserId = userId,
                Name = "USD",
                Type = "bank",
                Currency = "USD",
                Balance = 100m,
                CreatedAt = dBackdated
            };
            db.Accounts.Add(usdAcc);
            db.Currencies.Add(new Currency
            {
                Code = "USD",
                NameEn = "US Dollar",
                NameAr = "دولار",
                Symbol = "$",
                ExchangeRateToEgp = 50m,
                LastUpdated = DateTime.UtcNow
            });
            // Historical FX for dSnap is intentionally missing so the snapshot is the only complete record for dSnap
            db.WealthSnapshots.Add(new WealthSnapshot
            {
                UserId = userId,
                SnapshotDate = dSnap,
                BaseCurrency = "EGP",
                NetWorth = 4900m,
                TotalLiquidBalance = 4900m,
                TotalAssetsValue = 0m,
                TotalDebtsAndCredit = 0m,
                ConversionStatus = "complete",
                CreatedAt = snapSavedAt,
                UpdatedAt = snapSavedAt
            });
            await db.SaveChangesAsync();

            // Add a transaction TODAY (after dSnap) with CreatedAt > snapSavedAt
            db.WalletTransactions.Add(new WalletTransaction
            {
                UserId = userId,
                AccountId = usdAcc.Id,
                Title = "Today deposit",
                Type = "Deposit",
                Amount = 50m,
                Currency = "USD",
                TransactionDate = today,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            });
            usdAcc.Balance = 150m;
            usdAcc.UpdatedAt = DateTime.UtcNow;
            await db.SaveChangesAsync();

            // Snapshot for dSnap MUST still be used because today's transaction does not affect dSnap
            var h1 = await svc.GetWealthHistoryAsync(userId, "1M");
            var pSnap = h1.Points.First(p => p.Date.Date == dSnap);
            Assert.Equal("snapshot", pSnap.CoverageSource);
            Assert.False(pSnap.IsPartial);
            Assert.Equal(4900m, pSnap.NetWorth);

            // Now add a BACKDATED transaction on dBackdated (<= dSnap) after snapSavedAt
            db.WalletTransactions.Add(new WalletTransaction
            {
                UserId = userId,
                AccountId = usdAcc.Id,
                Title = "Backdated",
                Type = "Deposit",
                Amount = 20m,
                Currency = "USD",
                TransactionDate = dBackdated,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            });
            await db.SaveChangesAsync();

            // Snapshot for dSnap MUST now be invalidated and fall back to ledger reconstruction
            var h2 = await svc.GetWealthHistoryAsync(userId, "1M");
            var pInvalidated = h2.Points.First(p => p.Date.Date == dSnap);
            Assert.Equal("ledger", pInvalidated.CoverageSource);
            Assert.True(pInvalidated.IsPartial);
        }

        [Fact]
        public async Task DeletedAccount_PreservesHistoricalBalanceBeforeDeletion_WithoutDoubleCounting()
        {
            var (conn, db, svc) = CreateHarness();
            using var _ = conn;
            using var __ = db;

            var userId = "u-deleted-acc";
            var today = DateTime.UtcNow.Date;
            var dCreated = today.AddDays(-6);
            var dDeleted = today.AddDays(-2);

            var receivingBank = new Account
            {
                UserId = userId,
                Name = "Main Bank",
                Type = "bank",
                Currency = "EGP",
                Balance = 5000m,
                CreatedAt = dCreated
            };
            var deletedVault = new Account
            {
                UserId = userId,
                Name = "Old Vault",
                Type = "cash",
                Currency = "EGP",
                Balance = 0m, // Transferred out before deletion
                CreatedAt = dCreated,
                UpdatedAt = dDeleted,
                IsDeleted = true
            };
            db.Accounts.AddRange(receivingBank, deletedVault);
            await db.SaveChangesAsync();

            // Transfer 5000 from Old Vault to Main Bank on dDeleted before deleting Old Vault
            db.WalletTransactions.Add(new WalletTransaction
            {
                UserId = userId,
                AccountId = deletedVault.Id,
                ToAccountId = receivingBank.Id,
                Title = "Close vault",
                Type = "Transfer",
                Amount = 5000m,
                Currency = "EGP",
                TransactionDate = dDeleted
            });
            await db.SaveChangesAsync();

            var history = await svc.GetWealthHistoryAsync(userId, "1M");
            var beforeDelete = history.Points.First(p => p.Date.Date == dCreated);
            var onDelete = history.Points.First(p => p.Date.Date == dDeleted);
            var onToday = history.Points.Last();

            // Before deletion: Old Vault had 5,000 and Main Bank had 0 -> total 5,000
            Assert.Equal(5000m, beforeDelete.NetWorth);
            // On/after deletion: Main Bank has 5,000 and Old Vault is 0 -> still 5,000 (no double-count, no sudden jump!)
            Assert.Equal(5000m, onDelete.NetWorth);
            Assert.Equal(5000m, onToday.NetWorth);
        }
    }
}
