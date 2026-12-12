using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Certificates;
using Mahfazti.Core.DTOs.Goals;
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
            var maturityTransferRepo = new Repository<CertificateMaturityTransfer>(db, Mock.Of<ILogger<Repository<CertificateMaturityTransfer>>>());
            var goalLinkRepo = new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>());
            var savingsGoalRepo = new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>());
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
                null!,
                null!,
                txRepo,
                metalsService!,
                Mock.Of<ILogger<AccountService>>(),
                goalLinkRepo: goalLinkRepo);

            var certService = new CertificateService(
                accountRepo,
                txRepo,
                payoutRepo,
                instRepo,
                Mock.Of<ILogger<CertificateService>>(),
                metalsService: metalsService,
                maturityTransferRepo: maturityTransferRepo,
                goalLinkRepo: goalLinkRepo,
                savingsGoalRepo: savingsGoalRepo);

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

        [Fact]
        public async Task Certificate_Weekly_FirstPayout_MaturityCutoff_And_AcknowledgeMaturity_WorkEndToEnd()
        {
            const string userId = "cert-user-weekly";
            var (conn, db, certService, _, _) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "CIB Bank", Type = "bank", Currency = "EGP", Balance = 100000m, IsMain = true };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            var today = DateTime.UtcNow.Date;
            var firstPayout = today;
            var maturityDate = today.AddDays(7);

            // 52,000 EGP at 10% weekly => 5200 / 52 = 100.00 EGP per week
            var created = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Weekly Cert",
                Currency = "EGP",
                PrincipalAmount = 52000m,
                AnnualYieldRate = 10m,
                StartDate = today.AddDays(-7),
                FirstPayoutDate = firstPayout,
                MaturityDate = maturityDate,
                PayoutFrequency = "weekly",
                DepositAccountId = bank.Id,
                AutoAddIncome = true,
                FundingSource = "already_in_bank"
            });

            Assert.Equal("weekly", created.PayoutFrequency);
            Assert.Equal(100.00m, created.ExpectedPayoutPerPeriod);
            Assert.Equal(firstPayout, created.NextExpectedDate?.Date);
            Assert.Equal(maturityDate, created.MaturityDate?.Date);
            Assert.True(created.IsDueToday);
            Assert.False(created.IsMatured);
            Assert.Equal("active", created.LifecycleStatus);

            // Process auto-payout on firstPayout => pays 100, advances by +7 days to maturityDate
            var processed1 = await certService.ProcessDueAutoPayoutsAsync(firstPayout);
            Assert.Equal(1, processed1);
            var afterFirst = await certService.GetCertificateDetailsAsync(userId, created.AccountId);
            Assert.Equal(maturityDate, afterFirst.NextExpectedDate?.Date);
            Assert.Single(afterFirst.PaymentHistory);

            // Running again for same date is idempotent (no duplicate)
            var processedDup = await certService.ProcessDueAutoPayoutsAsync(firstPayout);
            Assert.Equal(0, processedDup);

            // Process auto-payout on maturityDate => pays 100, reaches maturity, clears NextExpectedDate
            var processed2 = await certService.ProcessDueAutoPayoutsAsync(maturityDate);
            Assert.Equal(1, processed2);
            var matured = await certService.GetCertificateDetailsAsync(userId, created.AccountId);
            Assert.True(matured.IsMatured);
            Assert.Equal("matured", matured.LifecycleStatus);
            Assert.Null(matured.NextExpectedDate);
            Assert.Equal(200.00m, matured.TotalEarned);
            Assert.Equal(2, matured.PaymentHistory.Count);

            // Running after maturity produces 0 payouts (no post-maturity or duplicate payouts)
            var processedAfterMaturity = await certService.ProcessDueAutoPayoutsAsync(maturityDate.AddDays(7));
            Assert.Equal(0, processedAfterMaturity);

            // Acknowledge maturity ("Leave it"): keeps 52,000 principal and marks schedule stopped without transferring principal
            var acknowledged = await certService.AcknowledgeMaturityAsync(userId, created.AccountId);
            Assert.Equal("matured", acknowledged.LifecycleStatus);
            Assert.True(acknowledged.MaturityAcknowledged);
            Assert.False(acknowledged.SubscriptionActive);
            Assert.Equal(52000m, acknowledged.PrincipalAmount);

            db.ChangeTracker.Clear();
            var bankAfter = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id);
            Assert.Equal(100200m, bankAfter.Balance);
        }

        [Fact]
        public async Task Certificate_MaturityBetweenPayouts_And_FundingNewCertificateFromMatured_WorkCorrectly()
        {
            const string userId = "cert-user-mat-edge";
            var (conn, db, certService, _, _) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "QNB", Type = "bank", Currency = "EGP", Balance = 50000m, IsMain = true };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            var today = DateTime.UtcNow.Date;
            var cert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Mid-Period Matured Cert",
                Currency = "EGP",
                PrincipalAmount = 10000m,
                AnnualYieldRate = 12m,
                StartDate = today.AddDays(-10),
                FirstPayoutDate = today.AddDays(10),
                MaturityDate = today.AddDays(20),
                PayoutFrequency = "weekly",
                DepositAccountId = bank.Id,
                AutoAddIncome = true,
                FundingSource = "already_in_bank"
            });

            // Shorten MaturityDate to today+5 (before NextPayoutDate today+10) => schedule must deactivate immediately
            var updated = await certService.UpdateCertificateAsync(userId, cert.AccountId, new UpdateCertificateDto
            {
                MaturityDate = today.AddDays(5)
            });
            Assert.False(updated.SubscriptionActive);
            Assert.Null(updated.NextExpectedDate);
            Assert.Equal("stopped", updated.LifecycleStatus);

            var upcoming = await certService.GetUpcomingCertificatePayoutsAsync(userId);
            Assert.Empty(upcoming);

            // Recording income after MaturityDate must fail
            await Assert.ThrowsAsync<InvalidOperationException>(() => certService.RecordIncomeAsync(userId, cert.AccountId, new RecordCertificateIncomeDto
            {
                Amount = 100m,
                ScheduledDate = today.AddDays(6)
            }));

            // Also test ProcessDueAutoPayoutsAsync when maturity occurs between payouts while subscription is active
            var dbCert = await db.Accounts.SingleAsync(a => a.Id == cert.AccountId);
            dbCert.CertificateSubscriptionActive = true;
            dbCert.CertificateAutoAddIncome = true;
            dbCert.CertificateNextPayoutDate = today.AddDays(10);
            dbCert.CertificateMaturityDate = today.AddDays(5);
            dbCert.Status = "active";
            await db.SaveChangesAsync();

            var processedBetween = await certService.ProcessDueAutoPayoutsAsync(today.AddDays(5));
            Assert.Equal(0, processedBetween);

            var maturedDetails = await certService.GetCertificateDetailsAsync(userId, cert.AccountId);
            Assert.True(maturedDetails.IsMatured);
            Assert.False(maturedDetails.SubscriptionActive);
            Assert.Null(maturedDetails.NextExpectedDate);
            Assert.False(maturedDetails.MaturityAcknowledged);

            // Fund a new certificate from the matured certificate's principal
            var renewed = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Renewed Cert",
                Currency = "EGP",
                PrincipalAmount = 10000m,
                AnnualYieldRate = 18m,
                StartDate = today,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = true,
                FundingSource = "from_account",
                SourceAccountId = cert.AccountId
            });

            Assert.Equal(10000m, renewed.PrincipalAmount);
            var oldCertAfter = await certService.GetCertificateDetailsAsync(userId, cert.AccountId);
            Assert.Equal(0m, oldCertAfter.PrincipalAmount);
            Assert.True(oldCertAfter.MaturityAcknowledged);
        }

        [Fact]
        public async Task Certificate_TransferMaturedPrincipalToGoal_IsAtomic_Idempotent_And_ValidatesOwnershipCurrencyAndBalance()
        {
            const string userId = "cert-user-goal-atomic";
            const string otherUserId = "other-user";
            var (conn, db, certService, _, _) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 100000m, IsMain = true };
            var goalEgp = new Account { UserId = userId, Name = "House Goal", Type = "savings", Currency = "EGP", Balance = 10000m };
            var goalUsd = new Account { UserId = userId, Name = "USD Goal", Type = "savings", Currency = "USD", Balance = 1000m };
            var otherGoal = new Account { UserId = otherUserId, Name = "Other Goal", Type = "savings", Currency = "EGP", Balance = 5000m };
            db.Accounts.AddRange(bank, goalEgp, goalUsd, otherGoal);
            await db.SaveChangesAsync();

            var today = DateTime.UtcNow.Date;
            var maturedCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Matured Atomic Cert",
                Currency = "EGP",
                PrincipalAmount = 20000m,
                AnnualYieldRate = 15m,
                StartDate = today.AddDays(-30),
                MaturityDate = today,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // 0. Failure: missing IdempotencyKey -> rejected
            await Assert.ThrowsAsync<ArgumentException>(() =>
                certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
                {
                    ToAccountId = goalEgp.Id,
                    Amount = 20000m
                }));

            // 1. Failure: currency mismatch -> atomic rollback (no balance or maturityAcknowledged change)
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
                {
                    ToAccountId = goalUsd.Id,
                    Amount = 20000m,
                    ExpectedAvailablePrincipal = 20000m,
                    IdempotencyKey = "k-1"
                }));

            // 2. Failure: unowned destination account -> no change
            await Assert.ThrowsAsync<KeyNotFoundException>(() =>
                certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
                {
                    ToAccountId = otherGoal.Id,
                    Amount = 20000m,
                    ExpectedAvailablePrincipal = 20000m,
                    IdempotencyKey = "k-2"
                }));

            // 3. Failure: balance changed between screen open and confirm -> rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
                {
                    ToAccountId = goalEgp.Id,
                    Amount = 20000m,
                    ExpectedAvailablePrincipal = 25000m,
                    IdempotencyKey = "k-3"
                }));

            // 4. Failure: negative/overdraft guard -> cannot exceed principal
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
                {
                    ToAccountId = goalEgp.Id,
                    Amount = 25000m,
                    IdempotencyKey = "k-4"
                }));

            var afterFailures = await certService.GetCertificateDetailsAsync(userId, maturedCert.AccountId);
            Assert.Equal(20000m, afterFailures.PrincipalAmount);
            Assert.False(afterFailures.MaturityAcknowledged);

            // 5. Success: atomic transfer + maturity acknowledgment in one call
            var transferred = await certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
            {
                ToAccountId = goalEgp.Id,
                Amount = 20000m,
                ExpectedAvailablePrincipal = 20000m,
                IdempotencyKey = "k-5",
                Note = "Move matured principal"
            });

            Assert.Equal(0m, transferred.PrincipalAmount);
            Assert.True(transferred.MaturityAcknowledged);
            Assert.False(transferred.SubscriptionActive);

            db.ChangeTracker.Clear();
            var goalAfter = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == goalEgp.Id);
            Assert.Equal(30000m, goalAfter.Balance);

            var transferTx = await db.WalletTransactions.AsNoTracking()
                .SingleAsync(t => t.AccountId == maturedCert.AccountId && t.ToAccountId == goalEgp.Id);
            Assert.Equal("Transfer", transferTx.Type);
            Assert.Equal(20000m, transferTx.Amount);

            // 6. Duplicate/retry request with different IdempotencyKey: blocked cleanly without double-transfer
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
                {
                    ToAccountId = goalEgp.Id,
                    Amount = 20000m,
                    IdempotencyKey = "k-6"
                }));

            db.ChangeTracker.Clear();
            Assert.Equal(30000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == goalEgp.Id)).Balance);
        }

        [Fact]
        public async Task Certificate_GeneralTransferAndDirectEdits_AreGuarded_And_Idempotency_Concurrency_Rollback_Work()
        {
            const string userId = "cert-user-guards";
            var (conn, db, certService, walletService, accountService) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 100000m, IsMain = true };
            var goal = new Account { UserId = userId, Name = "Goal", Type = "savings", Currency = "EGP", Balance = 5000m };
            var otherGoal = new Account { UserId = userId, Name = "Goal 2", Type = "savings", Currency = "EGP", Balance = 2000m };
            db.Accounts.AddRange(bank, goal, otherGoal);
            await db.SaveChangesAsync();

            var today = DateTime.UtcNow.Date;
            var activeCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Active Cert",
                Currency = "EGP",
                PrincipalAmount = 30000m,
                AnnualYieldRate = 18m,
                StartDate = today,
                MaturityDate = today.AddDays(30),
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // 1. General transfer from active certificate BEFORE maturity -> rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => walletService.TransferAsync(userId, new Core.DTOs.Wallet.TransferRequestDto
            {
                FromAccountId = activeCert.AccountId,
                ToAccountId = goal.Id,
                Amount = 5000m
            }));

            // 2. Direct transaction & direct balance edit on certificate -> rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => walletService.AddTransactionAsync(userId, new Core.DTOs.Wallet.AddTransactionDto
            {
                AccountId = activeCert.AccountId,
                Amount = 1000m,
                Type = "Expense",
                Currency = "EGP"
            }));
            await Assert.ThrowsAsync<InvalidOperationException>(() => accountService.UpdateAccountAsync(activeCert.AccountId, userId, new Core.DTOs.Accounts.UpdateAccountDto
            {
                Name = "Active Cert",
                Type = "certificate",
                Currency = "EGP",
                Balance = 1000m
            }));

            // 2b. Account type change guards (certificate -> bank, and bank -> certificate) -> rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => accountService.UpdateAccountAsync(activeCert.AccountId, userId, new Core.DTOs.Accounts.UpdateAccountDto
            {
                Name = "Active Cert",
                Type = "bank",
                Currency = "EGP",
                Balance = 30000m
            }));
            await Assert.ThrowsAsync<InvalidOperationException>(() => accountService.UpdateAccountAsync(bank.Id, userId, new Core.DTOs.Accounts.UpdateAccountDto
            {
                Name = "CIB",
                Type = "certificate",
                Currency = "EGP",
                Balance = 100000m
            }));

            // Verify certificate cannot still be transferred via general transfer after failed type change
            await Assert.ThrowsAsync<InvalidOperationException>(() => walletService.TransferAsync(userId, new Core.DTOs.Wallet.TransferRequestDto
            {
                FromAccountId = activeCert.AccountId,
                ToAccountId = goal.Id,
                Amount = 5000m
            }));

            // Matured cert for transfer tests
            var maturedCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Matured Cert",
                Currency = "EGP",
                PrincipalAmount = 20000m,
                AnnualYieldRate = 15m,
                StartDate = today.AddDays(-30),
                MaturityDate = today,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // 3. General transfer exceeding matured certificate balance -> rejected (no negative balance)
            await Assert.ThrowsAsync<InvalidOperationException>(() => walletService.TransferAsync(userId, new Core.DTOs.Wallet.TransferRequestDto
            {
                FromAccountId = maturedCert.AccountId,
                ToAccountId = goal.Id,
                Amount = 25000m
            }));

            // 4. Idempotent retry with same IdempotencyKey -> returns success without double-deducting
            const string idemKey = "req-idem-1";
            var firstRes = await certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
            {
                ToAccountId = goal.Id,
                Amount = 20000m,
                IdempotencyKey = idemKey,
                Note = "Initial"
            });
            Assert.Equal(0m, firstRes.PrincipalAmount);
            Assert.True(firstRes.MaturityAcknowledged);

            var retryRes = await certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
            {
                ToAccountId = goal.Id,
                Amount = 20000m,
                IdempotencyKey = idemKey,
                Note = "Initial"
            });
            Assert.Equal(0m, retryRes.PrincipalAmount);
            Assert.True(retryRes.MaturityAcknowledged);

            db.ChangeTracker.Clear();
            Assert.Equal(25000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == goal.Id)).Balance);

            // 5. Reusing same IdempotencyKey with different data -> rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => certService.TransferMaturedPrincipalToGoalAsync(userId, maturedCert.AccountId, new TransferMaturedPrincipalDto
            {
                ToAccountId = otherGoal.Id,
                Amount = 20000m,
                IdempotencyKey = idemKey,
                Note = "Initial"
            }));

            // 6. Failure AFTER starting to save changes (after accounts updated inside transaction) -> full rollback
            var rollbackCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Rollback Cert",
                Currency = "EGP",
                PrincipalAmount = 15000m,
                AnnualYieldRate = 12m,
                StartDate = today.AddDays(-30),
                MaturityDate = today,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var payoutRepo = new Repository<CertificatePayout>(db, Mock.Of<ILogger<Repository<CertificatePayout>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var maturityRepo = new Repository<CertificateMaturityTransfer>(db, Mock.Of<ILogger<Repository<CertificateMaturityTransfer>>>());
            var failingTxRepo = new Mock<IRepository<WalletTransaction>>();
            failingTxRepo.Setup(r => r.CreateAsync(It.IsAny<WalletTransaction>(), default))
                .ThrowsAsync(new InvalidOperationException("Simulated DB failure after saving accounts"));

            var failingCertService = new CertificateService(
                accountRepo,
                failingTxRepo.Object,
                payoutRepo,
                instRepo,
                Mock.Of<ILogger<CertificateService>>(),
                maturityTransferRepo: maturityRepo);

            await Assert.ThrowsAsync<InvalidOperationException>(() => failingCertService.TransferMaturedPrincipalToGoalAsync(userId, rollbackCert.AccountId, new TransferMaturedPrincipalDto
            {
                ToAccountId = otherGoal.Id,
                Amount = 15000m,
                IdempotencyKey = "req-rollback"
            }));

            db.ChangeTracker.Clear();
            var rollbackCertAfter = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == rollbackCert.AccountId);
            var otherGoalAfter = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == otherGoal.Id);
            Assert.Equal(15000m, rollbackCertAfter.Balance);
            Assert.False(rollbackCertAfter.CertificateMaturityAcknowledged);
            Assert.Equal(2000m, otherGoalAfter.Balance);
        }

        [Fact]
        public async Task Certificate_ConcurrentTransferMaturedPrincipal_OnlyDebitsOnce()
        {
            const string userId = "cert-user-concurrent";
            var tempDbPath = System.IO.Path.Combine(System.IO.Path.GetTempPath(), $"mahfazti_cert_{Guid.NewGuid():N}.db");
            try
            {
                var connStr = $"Data Source={tempDbPath};Default Timeout=5";
                var setupOptions = new DbContextOptionsBuilder<ApplicationDbContext>()
                    .UseSqlite(connStr)
                    .Options;

                int certId;
                int goalId;
                await using (var setupDb = new ApplicationDbContext(setupOptions))
                {
                    await setupDb.Database.EnsureCreatedAsync();
                    await setupDb.Database.ExecuteSqlRawAsync("PRAGMA journal_mode=WAL;");
                    var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 50000m, IsMain = true };
                    var goal = new Account { UserId = userId, Name = "Goal", Type = "savings", Currency = "EGP", Balance = 1000m };
                    setupDb.Accounts.AddRange(bank, goal);
                    await setupDb.SaveChangesAsync();

                    var setupSvc = new CertificateService(
                        new Repository<Account>(setupDb, Mock.Of<ILogger<Repository<Account>>>()),
                        new Repository<WalletTransaction>(setupDb, Mock.Of<ILogger<Repository<WalletTransaction>>>()),
                        new Repository<CertificatePayout>(setupDb, Mock.Of<ILogger<Repository<CertificatePayout>>>()),
                        new Repository<FinancialInstitution>(setupDb, Mock.Of<ILogger<Repository<FinancialInstitution>>>()),
                        Mock.Of<ILogger<CertificateService>>(),
                        maturityTransferRepo: new Repository<CertificateMaturityTransfer>(setupDb, Mock.Of<ILogger<Repository<CertificateMaturityTransfer>>>()));

                    var created = await setupSvc.CreateCertificateAsync(userId, new CreateCertificateDto
                    {
                        Name = "Concurrent Cert",
                        Currency = "EGP",
                        PrincipalAmount = 10000m,
                        AnnualYieldRate = 15m,
                        StartDate = DateTime.UtcNow.Date.AddDays(-30),
                        MaturityDate = DateTime.UtcNow.Date,
                        PayoutFrequency = "monthly",
                        DepositAccountId = bank.Id,
                        AutoAddIncome = false,
                        FundingSource = "already_in_bank"
                    });
                    certId = created.AccountId;
                    goalId = goal.Id;
                }

                async Task<bool> RunTransferAsync(string key)
                {
                    await using var conn = new SqliteConnection(connStr);
                    await conn.OpenAsync();
                    var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                        .UseSqlite(conn)
                        .Options;
                    await using var db = new ApplicationDbContext(options);
                    var svc = new CertificateService(
                        new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>()),
                        new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>()),
                        new Repository<CertificatePayout>(db, Mock.Of<ILogger<Repository<CertificatePayout>>>()),
                        new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>()),
                        Mock.Of<ILogger<CertificateService>>(),
                        maturityTransferRepo: new Repository<CertificateMaturityTransfer>(db, Mock.Of<ILogger<Repository<CertificateMaturityTransfer>>>()));

                    try
                    {
                        await svc.TransferMaturedPrincipalToGoalAsync(userId, certId, new TransferMaturedPrincipalDto
                        {
                            ToAccountId = goalId,
                            Amount = 10000m,
                            IdempotencyKey = key
                        });
                        return true;
                    }
                    catch (Exception ex) when (ex is InvalidOperationException or SqliteException)
                    {
                        return false;
                    }
                }

                var results = await Task.WhenAll(RunTransferAsync("conc-1"), RunTransferAsync("conc-2"));
                Assert.Equal(1, results.Count(r => r));

                await using var verifyDb = new ApplicationDbContext(setupOptions);
                var finalCert = await verifyDb.Accounts.AsNoTracking().SingleAsync(a => a.Id == certId);
                var finalGoal = await verifyDb.Accounts.AsNoTracking().SingleAsync(a => a.Id == goalId);
                var txCount = await verifyDb.WalletTransactions.AsNoTracking()
                    .CountAsync(t => t.AccountId == certId && t.ToAccountId == goalId);
                Assert.Equal(0m, finalCert.Balance);
                Assert.True(finalCert.CertificateMaturityAcknowledged);
                Assert.Equal(11000m, finalGoal.Balance);
                Assert.Equal(1, txCount);
            }
            finally
            {
                Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();
                if (System.IO.File.Exists(tempDbPath))
                    System.IO.File.Delete(tempDbPath);
            }
        }

        [Fact]
        public async Task Certificate_GoalLinking_TracksProgressWithoutMovingMoneyOrDoubleCounting()
        {
            const string userId = "cert-user-goal-link";
            var (conn, db, certService, _, accountService) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 0m, IsMain = true };
            var goalEgp = new Account { UserId = userId, Name = "House Goal", Type = "savings", Currency = "EGP", Balance = 10000m, TargetSavingsGoal = 50000m };
            var goalUsd = new Account { UserId = userId, Name = "USD Goal", Type = "savings", Currency = "USD", Balance = 500m, TargetSavingsGoal = 2000m };
            db.Accounts.AddRange(bank, goalEgp, goalUsd);
            await db.SaveChangesAsync();

            var cert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Backed Cert",
                Currency = "EGP",
                PrincipalAmount = 30000m,
                AnnualYieldRate = 18m,
                StartDate = DateTime.UtcNow.Date,
                MaturityDate = DateTime.UtcNow.Date.AddDays(30),
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // Currency mismatch & non-savings goal rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                certService.LinkCertificateToGoalAsync(userId, cert.AccountId, goalUsd.Id));
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                certService.LinkCertificateToGoalAsync(userId, cert.AccountId, bank.Id));

            // Link EGP certificate to EGP savings goal without moving funds
            var linked = await certService.LinkCertificateToGoalAsync(userId, cert.AccountId, goalEgp.Id);
            Assert.Single(linked.LinkedGoals);
            Assert.Equal(30000m, linked.LinkedGoals[0].LinkedPrincipalContribution);
            Assert.Equal(10000m, linked.LinkedGoals[0].GoalBalance);
            Assert.Equal(50000m, linked.LinkedGoals[0].TargetSavingsGoal);
            Assert.Equal(30000m, linked.PrincipalAmount);

            // Accounts list shows backing on goal, and Net Worth does NOT double-count (30,000 + 10,000 + 0 = 40,000 EGP; ignore USD or check single-currency)
            var accounts = await accountService.GetAccountsAsync(userId);
            var goalDto = accounts.Single(a => a.Id == goalEgp.Id);
            Assert.Equal(10000m, goalDto.Balance);
            Assert.Equal(30000m, goalDto.LinkedCertificatesBalance);

            // Remove USD goal so single-currency NetWorth is exact
            db.Accounts.Remove(goalUsd);
            await db.SaveChangesAsync();
            var summary = await accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(40000m, summary.NetWorth);

            // Unlink removes backing cleanly without altering balances
            var unlinked = await certService.UnlinkCertificateFromGoalAsync(userId, cert.AccountId, goalEgp.Id);
            Assert.Empty(unlinked.LinkedGoals);
            var accountsAfterUnlink = await accountService.GetAccountsAsync(userId);
            Assert.Equal(0m, accountsAfterUnlink.Single(a => a.Id == goalEgp.Id).LinkedCertificatesBalance);
            Assert.Equal(10000m, accountsAfterUnlink.Single(a => a.Id == goalEgp.Id).Balance);
        }

        [Fact]
        public async Task Certificate_MultiGoalProRata_MultiCertSum_And_MaturityTransferOrDeletion_UpdateGoalProgress()
        {
            const string userId = "cert-user-goal-prorata";
            var (conn, db, certService, _, accountService) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 0m, IsMain = true };
            var goal1 = new Account { UserId = userId, Name = "House Goal", Type = "savings", Currency = "EGP", Balance = 5000m, TargetSavingsGoal = 50000m };
            var goal2 = new Account { UserId = userId, Name = "Car Goal", Type = "savings", Currency = "EGP", Balance = 0m, TargetSavingsGoal = 30000m };
            db.Accounts.AddRange(bank, goal1, goal2);
            await db.SaveChangesAsync();

            var today = DateTime.UtcNow.Date;
            var cert1 = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Cert 1",
                Currency = "EGP",
                PrincipalAmount = 30000m,
                AnnualYieldRate = 18m,
                StartDate = today.AddDays(-30),
                MaturityDate = today,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });
            var cert2 = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Cert 2",
                Currency = "EGP",
                PrincipalAmount = 10000m,
                AnnualYieldRate = 15m,
                StartDate = today,
                MaturityDate = today.AddDays(30),
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // Link cert1 (30,000) to BOTH goal1 and goal2 => pro-rata split 15,000 each (never 60,000!)
            await certService.LinkCertificateToGoalAsync(userId, cert1.AccountId, goal1.Id);
            await certService.LinkCertificateToGoalAsync(userId, cert1.AccountId, goal2.Id);
            // Also link cert2 (10,000) to goal1 => goal1 gets 15,000 + 10,000 = 25,000
            await certService.LinkCertificateToGoalAsync(userId, cert2.AccountId, goal1.Id);

            var accounts = await accountService.GetAccountsAsync(userId);
            var g1 = accounts.Single(a => a.Id == goal1.Id);
            var g2 = accounts.Single(a => a.Id == goal2.Id);
            Assert.Equal(25000m, g1.LinkedCertificatesBalance);
            Assert.Equal(15000m, g2.LinkedCertificatesBalance);
            Assert.Equal(2, g1.LinkedCertificates.Count);

            // Net Worth must equal 5,000 + 0 + 30,000 + 10,000 = 45,000 (zero double-counting!)
            var summary = await accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(45000m, summary.NetWorth);

            // When matured cert1's principal is transferred to goal2, cert1.Balance becomes 0 => goal1 drops to 10,000 (from cert2 only), goal2 cash becomes 20,000? (30,000 transferred, linked backing becomes 0!)
            await certService.TransferMaturedPrincipalToGoalAsync(userId, cert1.AccountId, new TransferMaturedPrincipalDto
            {
                ToAccountId = goal2.Id,
                Amount = 30000m,
                IdempotencyKey = "prorata-transfer-1"
            });

            db.ChangeTracker.Clear();
            var afterTransfer = await accountService.GetAccountsAsync(userId);
            Assert.Equal(10000m, afterTransfer.Single(a => a.Id == goal1.Id).LinkedCertificatesBalance);
            Assert.Equal(0m, afterTransfer.Single(a => a.Id == goal2.Id).LinkedCertificatesBalance);
            Assert.Equal(30000m, afterTransfer.Single(a => a.Id == goal2.Id).Balance);

            // Soft-deleting cert2 removes its backing from goal1
            await accountService.DeleteAccountAsync(cert2.AccountId, userId);
            db.ChangeTracker.Clear();
            var afterDelete = await accountService.GetAccountsAsync(userId);
            Assert.Equal(0m, afterDelete.Single(a => a.Id == goal1.Id).LinkedCertificatesBalance);
        }

        [Fact]
        public async Task SavingsGoal_IndependentModel_ExactSmallestUnitSplit_SpendableExclusion_And_LegacyMigration()
        {
            const string userId = "cert-user-indep-goals";
            var (conn, db, certService, _, accountService) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var goalRepo = new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>());
            var accRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var linkRepo = new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>());
            var goalService = new SavingsGoalService(goalRepo, accRepo, linkRepo);

            // Spendable bank (10,000) + Legacy savings account (20,000 with legacy numeric target in AccountNumber)
            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 10000m, IsMain = true };
            var legacySavings = new Account { UserId = userId, Name = "Legacy Goal", Type = "savings", Currency = "EGP", Balance = 20000m, AccountNumber = "50000" };
            db.Accounts.AddRange(bank, legacySavings);
            await db.SaveChangesAsync();

            var today = DateTime.UtcNow.Date;
            // 1. Test 0.01 across 2 goals => 0.01 + 0.00 (never 0.02!)
            var pennyCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Penny Cert",
                Currency = "EGP",
                PrincipalAmount = 0.01m,
                AnnualYieldRate = 10m,
                StartDate = today,
                MaturityDate = today.AddDays(30),
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // 2. Test 100.00 across 3 goals => 33.34 + 33.33 + 33.33 = 100.00
            var hundredCert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Hundred Cert",
                Currency = "EGP",
                PrincipalAmount = 100.00m,
                AnnualYieldRate = 10m,
                StartDate = today,
                MaturityDate = today.AddDays(30),
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // Spendable & Net Worth BEFORE linking:
            // Spendable = 10,000 (bank ONLY; excludes legacySavings 20,000 and certs 100.01)
            // Net Worth = 10,000 + 20,000 + 100.01 = 30,100.01
            var wealthBefore = await accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(10000m, wealthBefore.TotalLiquidBalance);
            Assert.Equal(30100.01m, wealthBefore.NetWorth);

            // Create 3 independent SavingsGoals
            var g1 = await goalService.CreateGoalAsync(userId, new CreateSavingsGoalDto { Name = "Goal 1", Currency = "EGP", TargetAmount = 1000m, InitialContributedAmount = 50m });
            var g2 = await goalService.CreateGoalAsync(userId, new CreateSavingsGoalDto { Name = "Goal 2", Currency = "EGP", TargetAmount = 1000m });
            var g3 = await goalService.CreateGoalAsync(userId, new CreateSavingsGoalDto { Name = "Goal 3", Currency = "EGP", TargetAmount = 1000m });

            // Link pennyCert (0.01) to g1 and g2
            await certService.LinkCertificateToGoalAsync(userId, pennyCert.AccountId, g1.Id);
            await certService.LinkCertificateToGoalAsync(userId, pennyCert.AccountId, g2.Id);

            // Link hundredCert (100.00) to g1, g2, g3
            await certService.LinkCertificateToGoalAsync(userId, hundredCert.AccountId, g1.Id);
            await certService.LinkCertificateToGoalAsync(userId, hundredCert.AccountId, g2.Id);
            await certService.LinkCertificateToGoalAsync(userId, hundredCert.AccountId, g3.Id);

            // Verify exact allocation in CertificateDetailsDto AND SavingsGoalService!
            var pennyDetails = await certService.GetCertificateDetailsAsync(userId, pennyCert.AccountId);
            Assert.Equal(0.01m, pennyDetails.LinkedGoals.Sum(x => x.LinkedPrincipalContribution));
            Assert.Equal(0.01m, pennyDetails.LinkedGoals.Single(x => x.GoalAccountId == g1.Id).LinkedPrincipalContribution);
            Assert.Equal(0.00m, pennyDetails.LinkedGoals.Single(x => x.GoalAccountId == g2.Id).LinkedPrincipalContribution);

            var hundredDetails = await certService.GetCertificateDetailsAsync(userId, hundredCert.AccountId);
            Assert.Equal(100.00m, hundredDetails.LinkedGoals.Sum(x => x.LinkedPrincipalContribution));
            Assert.Equal(33.34m, hundredDetails.LinkedGoals.Single(x => x.GoalAccountId == g1.Id).LinkedPrincipalContribution);
            Assert.Equal(33.33m, hundredDetails.LinkedGoals.Single(x => x.GoalAccountId == g2.Id).LinkedPrincipalContribution);
            Assert.Equal(33.33m, hundredDetails.LinkedGoals.Single(x => x.GoalAccountId == g3.Id).LinkedPrincipalContribution);

            var allGoals = await goalService.GetGoalsAsync(userId);
            var sg1 = allGoals.Single(x => x.Id == g1.Id);
            var sg2 = allGoals.Single(x => x.Id == g2.Id);
            var sg3 = allGoals.Single(x => x.Id == g3.Id);
            Assert.Equal(33.35m, sg1.LinkedCertificatesBalance); // 0.01 + 33.34
            Assert.Equal(33.33m, sg2.LinkedCertificatesBalance); // 0.00 + 33.33
            Assert.Equal(33.33m, sg3.LinkedCertificatesBalance); // 33.33
            Assert.Equal(100.01m, sg1.LinkedCertificatesBalance + sg2.LinkedCertificatesBalance + sg3.LinkedCertificatesBalance);

            // Legacy savings goal was auto-synced without moving money and preserved target 50,000 + balance 20,000!
            var syncedLegacy = allGoals.Single(x => x.LegacySavingsAccountId == legacySavings.Id);
            Assert.Equal(50000m, syncedLegacy.TargetAmount);
            Assert.Equal(20000m, syncedLegacy.LegacyAccountBalance);

            // Spendable & Net Worth AFTER linking & goal creation remain unchanged!
            var wealthAfter = await accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(10000m, wealthAfter.TotalLiquidBalance);
            Assert.Equal(30100.01m, wealthAfter.NetWorth);
        }

        [Fact]
        public async Task DeletedLegacySavingsGoal_DoesNotReturnOnNextSync()
        {
            const string userId = "deleted-legacy-goal";
            var (conn, db, _, _, _) = CreateHarness();
            await using var connection = conn;
            await using var context = db;

            var bank = new Account
            {
                UserId = userId,
                Name = "CIB",
                Type = "bank",
                Currency = "EGP",
                Balance = 500m
            };
            var account = new Account
            {
                UserId = userId,
                Name = "Old savings",
                Type = "savings",
                Currency = "EGP",
                Balance = 100m
            };
            db.Accounts.AddRange(bank, account);
            await db.SaveChangesAsync();

            var service = new SavingsGoalService(
                new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>()),
                new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>()),
                new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>()),
                walletTxRepo: new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>()));

            var goal = (await service.GetGoalsAsync(userId)).Single();
            await Assert.ThrowsAsync<InvalidOperationException>(() => service.DeleteGoalAsync(userId, goal.Id));
            Assert.True(await service.DeleteGoalAsync(userId, goal.Id, bank.Id));
            Assert.Empty(await service.GetGoalsAsync(userId));
            Assert.Single(db.SavingsGoals.Where(g => g.LegacySavingsAccountId == account.Id));
            Assert.Equal(600m, db.Accounts.Single(a => a.Id == bank.Id).Balance);
            Assert.True(db.Accounts.IgnoreQueryFilters().Single(a => a.Id == account.Id).IsDeleted);
        }

        [Fact]
        public async Task Certificate_IdCollisionBetweenSavingsGoalAndLegacyAccount_RoutesExplicitlyByTargetKind()
        {
            const string userId = "cert-user-id-collision";
            var (conn, db, certService, _, _) = CreateHarness();
            await using var _ = conn;
            await using var __ = db;

            var bank = new Account { Id = 1, UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 50000m, IsMain = true };
            var legacySavings50 = new Account { Id = 50, UserId = userId, Name = "Legacy Account #50", Type = "savings", Currency = "EGP", Balance = 10000m };
            var indepGoal50 = new SavingsGoal { Id = 50, UserId = userId, Name = "Independent Goal #50", Currency = "EGP", TargetAmount = 40000m, ContributedAmount = 5000m };
            db.Accounts.AddRange(bank, legacySavings50);
            db.SavingsGoals.Add(indepGoal50);
            await db.SaveChangesAsync();

            var cert = await certService.CreateCertificateAsync(userId, new CreateCertificateDto
            {
                Name = "Collision Test Cert",
                Currency = "EGP",
                PrincipalAmount = 20000m,
                AnnualYieldRate = 18m,
                StartDate = DateTime.UtcNow.Date,
                PayoutFrequency = "monthly",
                DepositAccountId = bank.Id,
                AutoAddIncome = false,
                FundingSource = "already_in_bank"
            });

            // Sync legacy savings account #50 into its own SavingsGoal (which gets a different SavingsGoal.Id != 50)
            var goalService = new SavingsGoalService(
                new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>()),
                new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>()),
                new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>()));
            await goalService.EnsureLegacySavingsGoalsSyncedAsync(userId);

            // 1. Link explicitly using targetKind: "legacy_account" with ID 50 => must link Legacy Account #50, NOT Independent Goal #50
            var afterLegacyLink = await certService.LinkCertificateToGoalAsync(userId, cert.AccountId, 50, targetKind: "legacy_account");
            Assert.Single(afterLegacyLink.LinkedGoals);
            Assert.Equal("Legacy Account #50", afterLegacyLink.LinkedGoals[0].GoalName);

            // 2. Link explicitly using targetKind: "savings_goal" with ID 50 => must also link Independent Goal #50
            var afterIndepLink = await certService.LinkCertificateToGoalAsync(userId, cert.AccountId, 50, targetKind: "savings_goal");
            Assert.Equal(2, afterIndepLink.LinkedGoals.Count);
            Assert.Contains(afterIndepLink.LinkedGoals, g => g.GoalName == "Legacy Account #50");
            Assert.Contains(afterIndepLink.LinkedGoals, g => g.GoalName == "Independent Goal #50");

            // 3. Unlink explicitly targetKind: "legacy_account" with ID 50 => removes ONLY Legacy Account #50
            var afterLegacyUnlink = await certService.UnlinkCertificateFromGoalAsync(userId, cert.AccountId, 50, targetKind: "legacy_account");
            Assert.Single(afterLegacyUnlink.LinkedGoals);
            Assert.Equal("Independent Goal #50", afterLegacyUnlink.LinkedGoals[0].GoalName);
        }
    }
}
