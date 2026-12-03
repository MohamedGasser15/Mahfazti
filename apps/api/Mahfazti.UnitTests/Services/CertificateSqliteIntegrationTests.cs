using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Certificates;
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
    public class CertificateSqliteIntegrationTests
    {
        private static (
            SqliteConnection Conn,
            ApplicationDbContext Db,
            CertificateService CertService,
            WalletService WalletService,
            AccountService AccountService
        ) CreateHarness(IPreciousMetalsService? metalsService = null)
        {
            var conn = new SqliteConnection("DataSource=:memory:");
            conn.Open();
            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(conn)
                .Options;
            var db = new ApplicationDbContext(options);
            db.Database.EnsureCreated();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var payoutRepo = new Repository<CertificatePayout>(db, Mock.Of<ILogger<Repository<CertificatePayout>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var reconciler = new CreditCardInstallmentReconciler(accountRepo, txRepo, stmtRepo, planRepo, itemRepo);

            var walletService = new WalletService(
                txRepo,
                catRepo,
                accountRepo,
                Mock.Of<ILogger<WalletService>>(),
                metalsService: metalsService,
                ccReconciler: reconciler);

            var accountService = new AccountService(
                accountRepo,
                instRepo,
                Mock.Of<ILogger<AccountService>>());

            var certService = new CertificateService(
                accountRepo,
                txRepo,
                payoutRepo,
                instRepo,
                Mock.Of<ILogger<CertificateService>>(),
                metalsService: metalsService);

            return (conn, db, certService, walletService, accountService);
        }

        [Fact]
        public async Task Certificate_100k_20Percent_MonthlyAndOtherFrequencies_FundingAndWealth()
        {
            const string userId = "cert-user-1";
            var (conn, db, certService, walletService, accountService) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "NBE Bank", Type = "bank", Currency = "EGP", Balance = 150000m, IsMain = true };
            var cash = new Account { UserId = userId, Name = "Cash", Type = "cash", Currency = "EGP", Balance = 5000m };
            db.Accounts.AddRange(bank, cash);
            await db.SaveChangesAsync();

            // 1. Preview & create 100,000 EGP / 20% / monthly funded from NBE Bank
            var createDto = new CreateCertificateDto
            {
                Name = "NBE 20% Monthly",
                Currency = "EGP",
                PrincipalAmount = 100000m,
                AnnualYieldRate = 20m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = true,
                FundingSource = "from_account",
                SourceAccountId = bank.Id
            };

            var preview = await certService.PreviewCertificateAsync(userId, createDto);
            Assert.Equal(1666.67m, preview.ExpectedPayoutPerPeriod);
            Assert.Equal(1666.67m, preview.ExpectedMonthlyEquivalent);
            Assert.Equal(100000m, preview.SourceDeductionAmount);
            Assert.Equal(0m, preview.NetWorthImpactInCertCurrency);

            var cert = await certService.CreateCertificateAsync(userId, createDto);
            Assert.Equal(100000m, cert.PrincipalAmount);
            Assert.Equal(1666.67m, cert.ExpectedPayoutPerPeriod);

            // Bank deducted by 100k (50k left), NOT counted as Expense in Money Flow
            db.ChangeTracker.Clear();
            Assert.Equal(50000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id)).Balance);
            var homeBeforePayout = await walletService.GetHomeDataAsync(userId);
            Assert.Equal(0m, homeBeforePayout.Balance.TotalDeposits);
            Assert.Equal(0m, homeBeforePayout.Balance.TotalWithdrawals);

            // Net Worth = 50k bank + 5k cash + 100k cert = 155,000; Liquid = 55,000
            var wealth = await accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(155000m, wealth.NetWorth);
            Assert.Equal(55000m, wealth.TotalLiquidBalance);
            Assert.Equal(100000m, wealth.TotalAssetsValue);

            // 2. Quarterly, Semi-annual, Annual calculations + already_in_bank funding
            var qCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Quarterly Cert",
                Currency = "EGP",
                PrincipalAmount = 100000m,
                AnnualYieldRate = 20m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "quarterly",
                DepositAccountId = cash.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });
            Assert.Equal(5000.00m, qCert.ExpectedPayoutPerPeriod);
            Assert.Equal(5000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == cash.Id)).Balance);

            var saPreview = await certService.PreviewCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Semi",
                Currency = "EGP",
                PrincipalAmount = 100000m,
                AnnualYieldRate = 20m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "semi_annual",
                DepositAccountId = cash.Id,
                FundingSource = "already_in_bank"
            });
            Assert.Equal(10000.00m, saPreview.ExpectedPayoutPerPeriod);

            var annPreview = await certService.PreviewCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Annual",
                Currency = "EGP",
                PrincipalAmount = 100000m,
                AnnualYieldRate = 20m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "annual",
                DepositAccountId = cash.Id,
                FundingSource = "already_in_bank"
            });
            Assert.Equal(20000.00m, annPreview.ExpectedPayoutPerPeriod);
        }

        [Fact]
        public async Task Certificate_AutoAdd_Idempotency_ManualRecord_Edit_Delete_And_BackdatedNoFakeHistory()
        {
            const string userId = "cert-user-2";
            var (conn, db, certService, walletService, _) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "CIB EGP", Type = "bank", Currency = "EGP", Balance = 10000m, IsMain = true };
            var cash = new Account { UserId = userId, Name = "Cash EGP", Type = "cash", Currency = "EGP", Balance = 1000m };
            db.Accounts.AddRange(bank, cash);
            await db.SaveChangesAsync();

            // Backdated start date (3 months ago) => NextExpectedDate is in the future => 0 fake historical payouts created!
            var backdated = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Old Start Cert",
                Currency = "EGP",
                PrincipalAmount = 100000m,
                AnnualYieldRate = 20m,
                StartDate = DateTime.UtcNow.Date.AddMonths(-3),
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = true,
                FundingSource = "already_in_bank"
            });
            Assert.True(backdated.NextExpectedDate!.Value.Date > DateTime.UtcNow.Date);

            var zeroProcessed = await certService.ProcessDueAutoPayoutsAsync(DateTime.UtcNow);
            Assert.Equal(0, zeroProcessed);
            Assert.Equal(10000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id)).Balance);

            // Process auto-add when due date arrives (asOf = NextExpectedDate)
            var dueDate = backdated.NextExpectedDate!.Value;
            var processed1 = await certService.ProcessDueAutoPayoutsAsync(dueDate);
            Assert.Equal(1, processed1);

            // Re-running for the same date must be idempotent (0 new payouts)
            var processed2 = await certService.ProcessDueAutoPayoutsAsync(dueDate);
            Assert.Equal(0, processed2);

            db.ChangeTracker.Clear();
            Assert.Equal(11666.67m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id)).Balance);

            // Trying to manually record for the same ScheduledDate must be rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => certService.RecordIncomeAsync(userId, backdated.AccountId, new RecordCertificateIncomeDto
            {
                Amount = 1666.67m,
                DepositAccountId = bank.Id,
                ScheduledDate = dueDate
            }));

            // Manual record for the new NextExpectedDate
            var detailsAfterAuto = await certService.GetCertificateDetailsAsync(userId, backdated.AccountId);
            Assert.Single(detailsAfterAuto.PaymentHistory);
            Assert.Equal("auto", detailsAfterAuto.PaymentHistory[0].Source);
            Assert.Equal(1666.67m, detailsAfterAuto.TotalEarned);

            var manualPayout = await certService.RecordIncomeAsync(userId, backdated.AccountId, new RecordCertificateIncomeDto
            {
                Amount = 1666.67m,
                DepositAccountId = bank.Id,
                ScheduledDate = detailsAfterAuto.NextExpectedDate
            });
            Assert.Equal("manual", manualPayout.Source);
            db.ChangeTracker.Clear();
            Assert.Equal(13333.34m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id)).Balance);

            // Edit manual payout: change amount to 1700 and move to Cash account
            var edited = await certService.UpdateIncomeAsync(userId, backdated.AccountId, manualPayout.Id, new UpdateCertificateIncomeDto
            {
                Amount = 1700m,
                DepositAccountId = cash.Id,
                Note = "Adjusted payout"
            });
            Assert.Equal(1700m, edited.Amount);
            db.ChangeTracker.Clear();
            Assert.Equal(11666.67m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id)).Balance);
            Assert.Equal(2700m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == cash.Id)).Balance);

            // Delete manual payout => reverts Cash back to 1000
            var deleted = await certService.DeleteIncomeAsync(userId, backdated.AccountId, manualPayout.Id);
            Assert.True(deleted);
            db.ChangeTracker.Clear();
            Assert.Equal(1000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == cash.Id)).Balance);

            // Change rate to 25% & deposit account to Cash => affects future payouts, preserves old auto payout
            var updatedCert = await certService.UpdateCertificateAsync(userId, backdated.AccountId, new UpdateCertificateDto
            {
                AnnualYieldRate = 25m,
                DepositAccountId = cash.Id
            });
            Assert.Equal(2083.33m, updatedCert.ExpectedPayoutPerPeriod);
            Assert.Single(updatedCert.PaymentHistory);
            Assert.Equal(1666.67m, updatedCert.PaymentHistory[0].Amount);

            // Delete Subscription => stops schedule & removes from Upcoming, keeps 100k principal intact
            var stopped = await certService.DeleteSubscriptionAsync(userId, backdated.AccountId);
            Assert.False(stopped.SubscriptionActive);
            Assert.False(stopped.AutoAddIncome);
            Assert.Null(stopped.NextExpectedDate);
            Assert.Equal(100000m, stopped.PrincipalAmount);
            Assert.Empty(await certService.GetUpcomingCertificatePayoutsAsync(userId));
        }

        [Fact]
        public async Task Certificate_CrossCurrency_RequiresReliableRate_And_ConvertsAccurately()
        {
            const string userId = "cert-user-fx";
            var metalsMock = new Mock<IPreciousMetalsService>();
            // No live rate available initially
            metalsMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync((decimal?)null);

            var (conn, db, certService, _, _) = CreateHarness(metalsMock.Object);
            await using var _ = conn;
            await using var __ = db;

            var egpBank = new Account { UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 200000m, IsMain = true };
            db.Accounts.Add(egpBank);
            await db.SaveChangesAsync();

            // Rejects cross-currency funding when no rate is available
            await Assert.ThrowsAsync<InvalidOperationException>(() => certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "USD Cert",
                Currency = "USD",
                PrincipalAmount = 1000m,
                AnnualYieldRate = 5m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "monthly",
                DepositAccountId = egpBank.Id,
                FundingSource = "from_account",
                SourceAccountId = egpBank.Id
            }));

            // Succeeds with explicit reliable rate (1 USD = 50 EGP => deducts 50,000 EGP)
            var usdCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "USD Cert",
                Currency = "USD",
                PrincipalAmount = 1000m,
                AnnualYieldRate = 6m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "monthly",
                DepositAccountId = egpBank.Id,
                AutoAddIncome = false,
                FundingSource = "from_account",
                SourceAccountId = egpBank.Id,
                ExchangeRate = 50m
            });

            Assert.Equal(1000m, usdCert.PrincipalAmount);
            Assert.Equal(5.00m, usdCert.ExpectedPayoutPerPeriod);
            db.ChangeTracker.Clear();
            Assert.Equal(150000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == egpBank.Id)).Balance);
        }
    }
}
