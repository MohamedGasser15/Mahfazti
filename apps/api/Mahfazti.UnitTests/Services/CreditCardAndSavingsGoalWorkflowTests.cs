using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.CreditCards;
using Mahfazti.Core.DTOs.Goals;
using Mahfazti.Core.DTOs.Wallet;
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
    public class CreditCardAndSavingsGoalWorkflowTests
    {
        private static async Task<(SqliteConnection Conn, ApplicationDbContext Db)> CreateSqliteDbAsync()
        {
            var conn = new SqliteConnection("DataSource=:memory:");
            await conn.OpenAsync();
            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(conn)
                .Options;
            var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();
            return (conn, db);
        }

        private static (
            AccountService AccountSvc,
            CreditCardService CardSvc,
            SavingsGoalService GoalSvc,
            CertificateService CertSvc) BuildServices(ApplicationDbContext db)
        {
            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var metalTxRepo = new Repository<AccountMetalTransaction>(db, Mock.Of<ILogger<Repository<AccountMetalTransaction>>>());
            var assetTxRepo = new Repository<AccountAssetTransaction>(db, Mock.Of<ILogger<Repository<AccountAssetTransaction>>>());
            var walletTxRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var goalRepo = new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>());
            var certGoalLinkRepo = new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>());
            var goldGoalLinkRepo = new Repository<GoldGoalLink>(db, Mock.Of<ILogger<Repository<GoldGoalLink>>>());
            var goalTxRepo = new Repository<SavingsGoalTransaction>(db, Mock.Of<ILogger<Repository<SavingsGoalTransaction>>>());
            var categoryRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var payoutRepo = new Repository<CertificatePayout>(db, Mock.Of<ILogger<Repository<CertificatePayout>>>());
            var matTxRepo = new Repository<CertificateMaturityTransfer>(db, Mock.Of<ILogger<Repository<CertificateMaturityTransfer>>>());
            var currencyRepo = new Repository<Currency>(db, Mock.Of<ILogger<Repository<Currency>>>());

            var reconciler = new CreditCardInstallmentReconciler(
                accountRepo, walletTxRepo, stmtRepo, planRepo, itemRepo);

            var cardSvc = new CreditCardService(
                accountRepo,
                walletTxRepo,
                stmtRepo,
                planRepo,
                itemRepo,
                Mock.Of<IWalletService>(),
                Mock.Of<ILogger<CreditCardService>>(),
                reconciler: reconciler);

            var goalSvc = new SavingsGoalService(
                goalRepo, accountRepo, certGoalLinkRepo, goldGoalLinkRepo, walletTxRepo, goalTxRepo, categoryRepo);

            var certSvc = new CertificateService(
                accountRepo,
                walletTxRepo,
                payoutRepo,
                instRepo,
                Mock.Of<ILogger<CertificateService>>(),
                maturityTransferRepo: matTxRepo,
                goalLinkRepo: certGoalLinkRepo,
                savingsGoalRepo: goalRepo);

            var accountSvc = new AccountService(
                accountRepo,
                instRepo,
                metalTxRepo,
                assetTxRepo,
                walletTxRepo,
                null!,
                Mock.Of<ILogger<AccountService>>(),
                currencyRepo: currencyRepo,
                goalLinkRepo: certGoalLinkRepo,
                savingsGoalRepo: goalRepo);

            return (accountSvc, cardSvc, goalSvc, certSvc);
        }

        [Fact]
        public async Task SplitExistingBalance_UnpaidStatementAndInstallment_ShowsInDetailsAndUpcoming_WithoutDoubleCountingDebtOrNetWorth()
        {
            const string userId = "user-cc-1";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;

            var cash = new Account
            {
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m,
                InitialBalance = 20000m,
                IsMain = true
            };
            var card = new Account
            {
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 10000m,
                InitialBalance = 10000m,
                BillingDay = 25,
                DueDay = 15,
                CreditBalanceConfirmed = false
            };
            db.Accounts.AddRange(cash, card);
            await db.SaveChangesAsync();

            var (accountSvc, cardSvc, _, _) = BuildServices(db);

            var closing = DateTime.UtcNow.Date.AddDays(-5);
            var due = DateTime.UtcNow.Date.AddDays(15);

            var details = await cardSvc.SplitExistingBalanceAsync(userId, card.Id, new SplitExistingCreditBalanceDto
            {
                PreviousStatementAmount = 3000m,
                PreviousStatementPaid = false,
                ClosingDate = closing,
                DueDate = due,
                InstallmentPlans = new List<TrackInstallmentDto>
                {
                    new()
                    {
                        Title = "Laptop",
                        TotalAmount = 6000m,
                        InstallmentCount = 6,
                        StartDate = DateTime.UtcNow.Date.AddDays(20),
                        Mode = "already_included"
                    }
                }
            });

            Assert.True(details.CreditBalanceConfirmed);
            Assert.Equal(10000m, details.TotalYouOwe);
            Assert.Equal(40000m, details.AvailableCredit);
            Assert.NotNull(details.CurrentStatement);
            Assert.Equal(3000m, details.CurrentStatement!.RemainingAmount);
            Assert.Equal("unpaid", details.CurrentStatement.Status);
            Assert.Single(details.InstallmentPlans);
            Assert.Equal(6000m, details.InstallmentPlans[0].RemainingAmount);

            var upcoming = await cardSvc.GetUpcomingCreditCardItemsAsync(userId);
            Assert.Contains(upcoming, u => u.Kind == "statement_due" && u.Amount == 3000m);
            Assert.Contains(upcoming, u => u.Kind == "installment_due" && u.Amount == 1000m);

            // Net worth must be Cash (20,000) - Card Debt (10,000) = 10,000 (no double-counting!)
            var summary = await accountSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(10000m, summary.NetWorth);
            Assert.Equal(10000m, summary.TotalDebtsAndCredit);

            // No fake WalletTransactions created
            Assert.Empty(await db.WalletTransactions.ToListAsync());
        }

        [Fact]
        public async Task SplitExistingBalance_PaidStatement_MarksPaidInFull_ExcludedFromUpcomingAndOverDebtCap()
        {
            const string userId = "user-cc-2";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;

            var card = new Account
            {
                UserId = userId,
                Name = "NBE Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 30000m,
                Balance = 6000m, // Only installment debt remains; last bill 4,000 was already paid!
                InitialBalance = 6000m,
                BillingDay = 25,
                DueDay = 15,
                CreditBalanceConfirmed = false
            };
            db.Accounts.Add(card);
            await db.SaveChangesAsync();

            var (_, cardSvc, _, _) = BuildServices(db);

            var details = await cardSvc.SplitExistingBalanceAsync(userId, card.Id, new SplitExistingCreditBalanceDto
            {
                PreviousStatementAmount = 4000m,
                PreviousStatementPaid = true,
                ClosingDate = DateTime.UtcNow.Date.AddDays(-10),
                DueDate = DateTime.UtcNow.Date.AddDays(10),
                InstallmentPlans = new List<TrackInstallmentDto>
                {
                    new()
                    {
                        Title = "Phone",
                        TotalAmount = 6000m,
                        InstallmentCount = 6,
                        StartDate = DateTime.UtcNow.Date.AddDays(15),
                        Mode = "already_included"
                    }
                }
            });

            Assert.Equal(6000m, details.TotalYouOwe);
            Assert.Equal(24000m, details.AvailableCredit);
            Assert.NotNull(details.CurrentStatement);
            Assert.Equal("paid_in_full", details.CurrentStatement!.Status);
            Assert.Equal(0m, details.CurrentStatement.RemainingAmount);
            Assert.Equal(4000m, details.CurrentStatement.PaidAmount);

            var upcoming = await cardSvc.GetUpcomingCreditCardItemsAsync(userId);
            Assert.DoesNotContain(upcoming, u => u.Kind == "statement_due");
            Assert.Contains(upcoming, u => u.Kind == "installment_due" && u.Amount == 1000m);
            Assert.Empty(await db.WalletTransactions.ToListAsync());
        }

        [Fact]
        public async Task SplitExistingBalance_ExceedingCardDebt_ThrowsAndRollsBackCleanly()
        {
            const string userId = "user-cc-3";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;

            var card = new Account
            {
                UserId = userId,
                Name = "QNB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 20000m,
                Balance = 2000m,
                InitialBalance = 2000m,
                CreditBalanceConfirmed = false
            };
            db.Accounts.Add(card);
            await db.SaveChangesAsync();

            var (_, cardSvc, _, _) = BuildServices(db);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                cardSvc.SplitExistingBalanceAsync(userId, card.Id, new SplitExistingCreditBalanceDto
                {
                    PreviousStatementAmount = 1500m,
                    PreviousStatementPaid = false,
                    InstallmentPlans = new List<TrackInstallmentDto>
                    {
                        new()
                        {
                            Title = "TV",
                            TotalAmount = 1000m,
                            InstallmentCount = 2,
                            StartDate = DateTime.UtcNow.Date.AddDays(5),
                            Mode = "already_included"
                        }
                    }
                }));

            db.ChangeTracker.Clear();
            var reloadedCard = await db.Accounts.FindAsync(card.Id);
            Assert.False(reloadedCard!.CreditBalanceConfirmed);
            Assert.Empty(await db.CreditCardStatements.ToListAsync());
            Assert.Empty(await db.CreditCardInstallmentPlans.ToListAsync());
        }

        [Fact]
        public async Task SavingsGoal_CreateWithTargetDate_UpdateAndClearTargetDate_PersistsCorrectly()
        {
            const string userId = "user-goal-1";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;

            var (_, _, goalSvc, _) = BuildServices(db);
            var targetDate = new DateTime(2027, 6, 15, 0, 0, 0, DateTimeKind.Utc);

            var created = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Emergency Fund",
                Currency = "EGP",
                TargetAmount = 50000m,
                TargetDate = targetDate
            });

            Assert.Equal(targetDate.Date, created.TargetDate?.Date);

            var newTargetDate = new DateTime(2027, 12, 1, 0, 0, 0, DateTimeKind.Utc);
            var updated = await goalSvc.UpdateGoalAsync(userId, created.Id, new UpdateSavingsGoalDto
            {
                Name = "Emergency Fund+",
                TargetAmount = 60000m,
                TargetDate = newTargetDate
            });

            Assert.Equal("Emergency Fund+", updated.Name);
            Assert.Equal(newTargetDate.Date, updated.TargetDate?.Date);

            var cleared = await goalSvc.UpdateGoalAsync(userId, created.Id, new UpdateSavingsGoalDto
            {
                Name = "Emergency Fund+",
                TargetAmount = 60000m,
                ClearTargetDate = true
            });

            Assert.Null(cleared.TargetDate);
        }

        [Fact]
        public async Task SavingsGoal_FundedFromCash_DeductsCashAndPreservesNetWorth_WithoutDoubleCounting()
        {
            const string userId = "user-goal-2";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;

            var cash = new Account
            {
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 15000m,
                InitialBalance = 15000m,
                IsMain = true
            };
            db.Accounts.Add(cash);
            await db.SaveChangesAsync();

            var (accountSvc, _, goalSvc, _) = BuildServices(db);

            var goal = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Car Goal",
                Currency = "EGP",
                TargetAmount = 100000m
            });

            var funded = await goalSvc.AddContributionAsync(userId, goal.Id, new AddGoalContributionDto
            {
                Amount = 5000m,
                SourceAccountId = cash.Id
            });

            db.ChangeTracker.Clear();
            var reloadedCash = await db.Accounts.FindAsync(cash.Id);
            Assert.Equal(10000m, reloadedCash!.Balance);
            Assert.Equal(5000m, funded.ContributedAmount);
            Assert.Equal(5000m, funded.TotalProgressAmount);

            // Net worth remains 15,000 (10,000 liquid + 5,000 earmarked in goal)
            var summary = await accountSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(15000m, summary.NetWorth);
            Assert.Equal(10000m, summary.TotalLiquidBalance);
            Assert.Equal(5000m, summary.TotalAssetsValue);

            var txs = await db.WalletTransactions.ToListAsync();
            Assert.Single(txs);
            Assert.Equal(5000m, txs[0].Amount);
        }

        [Fact]
        public async Task SavingsGoal_FundingFailure_RollsBackSourceDebitAndGoalProgress()
        {
            const string userId = "user-goal-rollback";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var connection = conn;
            await using var context = db;

            var cash = new Account
            {
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 1000m,
                InitialBalance = 1000m
            };
            db.Accounts.Add(cash);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var goalRepo = new Repository<SavingsGoal>(db, Mock.Of<ILogger<Repository<SavingsGoal>>>());
            var linkRepo = new Repository<CertificateGoalLink>(db, Mock.Of<ILogger<Repository<CertificateGoalLink>>>());
            var failingWalletRepo = new Mock<IRepository<WalletTransaction>>();
            failingWalletRepo.Setup(r => r.CreateAsync(It.IsAny<WalletTransaction>(), default))
                .Returns(Task.CompletedTask);
            failingWalletRepo.Setup(r => r.SaveAsync(default))
                .ThrowsAsync(new InvalidOperationException("Wallet write failed"));

            var service = new SavingsGoalService(
                goalRepo, accountRepo, linkRepo, walletTxRepo: failingWalletRepo.Object);
            var goal = await service.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Emergency fund", Currency = "EGP", TargetAmount = 5000m
            });

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                service.AddContributionAsync(userId, goal.Id, new AddGoalContributionDto
                {
                    Amount = 250m, SourceAccountId = cash.Id
                }));

            db.ChangeTracker.Clear();
            Assert.Equal(1000m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
            Assert.Equal(0m, (await db.SavingsGoals.FindAsync(goal.Id))!.ContributedAmount);
            Assert.Empty(await db.WalletTransactions.ToListAsync());
        }

        [Fact]
        public async Task SavingsGoal_LinkGoldAndCertificate_ChangesProgressOnly_PreservesGoldAndNetWorth_AndSharesAcrossGoals()
        {
            const string userId = "user-goal-3";
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;

            var gold = new Account
            {
                UserId = userId,
                Name = "Gold 21K",
                Type = "gold",
                Currency = "EGP",
                Balance = 50000m,
                InitialBalance = 50000m,
                MetalKarat = "21K",
                MetalWeightGrams = 10m,
                MetalPurchasePricePerGram = 5000m,
                AutoUpdateMetalPrice = false,
                UseManualSellingPrice = true,
                ManualSellingPricePerGram = 5000m
            };
            var cert = new Account
            {
                UserId = userId,
                Name = "NBE 27% Cert",
                Type = "certificate",
                Currency = "EGP",
                Balance = 100000m,
                InitialBalance = 100000m,
                Status = "active"
            };
            db.Accounts.AddRange(gold, cert);
            await db.SaveChangesAsync();

            var (accountSvc, _, goalSvc, certSvc) = BuildServices(db);

            var g1 = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Goal 1",
                Currency = "EGP",
                TargetAmount = 200000m
            });
            var g2 = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Goal 2",
                Currency = "EGP",
                TargetAmount = 200000m
            });

            await goalSvc.LinkGoldToGoalAsync(userId, g1.Id, gold.Id);
            await goalSvc.LinkGoldToGoalAsync(userId, g2.Id, gold.Id);
            await certSvc.LinkCertificateToGoalAsync(userId, cert.Id, g1.Id, "savings_goal");

            var fetchedG1 = await goalSvc.GetGoalByIdAsync(userId, g1.Id);
            var fetchedG2 = await goalSvc.GetGoalByIdAsync(userId, g2.Id);

            // Gold (50,000) shared across 2 goals => 25,000 each; Cert (100,000) on Goal 1 => 100,000
            Assert.Equal(25000m, fetchedG1.LinkedGoldBalance);
            Assert.Equal(100000m, fetchedG1.LinkedCertificatesBalance);
            Assert.Equal(125000m, fetchedG1.TotalProgressAmount);
            Assert.Equal(0m, fetchedG1.ContributedAmount);

            Assert.Equal(25000m, fetchedG2.LinkedGoldBalance);
            Assert.Equal(25000m, fetchedG2.TotalProgressAmount);

            // Gold & Cert balances untouched; Net Worth = 50,000 + 100,000 = 150,000 (ZERO double-counting!)
            var summary = await accountSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(150000m, summary.NetWorth);
            Assert.Empty(await db.WalletTransactions.ToListAsync());
        }

        [Fact]
        public async Task PersonalGoal_TopUp_Withdraw_Spend_And_WealthConsistency()
        {
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;
            var (accountSvc, _, goalSvc, _) = BuildServices(db);
            const string userId = "goal-ledger-user";

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 15000m };
            var gold = new Account
            {
                UserId = userId,
                Name = "Gold Bar",
                Type = "gold",
                Currency = "EGP",
                Balance = 20000m,
                InitialBalance = 20000m,
                MetalKarat = "21K",
                MetalWeightGrams = 4m,
                MetalPurchasePricePerGram = 5000m,
                AutoUpdateMetalPrice = false,
                UseManualSellingPrice = true,
                ManualSellingPricePerGram = 5000m
            };
            var cat = new Category { NameAr = "سفر", NameEn = "Travel", Type = "Expense", IsActive = true };
            db.Accounts.AddRange(bank, gold);
            db.Categories.Add(cat);
            await db.SaveChangesAsync();

            var goal = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Vacation",
                Currency = "EGP",
                TargetAmount = 10000m,
                TargetDate = new DateTime(2027, 6, 1)
            });
            Assert.Equal(0m, goal.ContributedAmount);

            // Link gold (20,000) -> Net Worth becomes 35,000 (15k bank + 20k gold)
            await goalSvc.LinkGoldToGoalAsync(userId, goal.Id, gold.Id);

            // 1. Top up 5,000 from 15,000 bank -> 10,000 Spendable, 5,000 Goal direct cash, Net Worth stays 35,000
            goal = await goalSvc.TopUpGoalAsync(userId, goal.Id, new TopUpGoalDto
            {
                Amount = 5000m,
                SourceAccountId = bank.Id,
                Note = "Initial funding",
                IdempotencyKey = "topup-1"
            });
            Assert.Equal(5000m, goal.ContributedAmount);
            Assert.Equal(25000m, goal.TotalProgressAmount);
            Assert.Equal(10000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);

            var w1 = await accountSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(10000m, w1.TotalLiquidBalance);
            Assert.Equal(35000m, w1.NetWorth);

            // Cannot withdraw or spend linked gold backing (> 5,000 direct cash)
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                goalSvc.WithdrawFromGoalAsync(userId, goal.Id, new WithdrawGoalDto
                {
                    Amount = 6000m,
                    DestinationAccountId = bank.Id
                }));
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                goalSvc.SpendFromGoalAsync(userId, goal.Id, new SpendGoalDto
                {
                    Amount = 6000m,
                    CategoryId = cat.Id
                }));

            // 2. Partial withdraw 2,000 back to bank -> 12,000 Spendable, 3,000 Goal, Net Worth stays 35,000
            goal = await goalSvc.WithdrawFromGoalAsync(userId, goal.Id, new WithdrawGoalDto
            {
                Amount = 2000m,
                DestinationAccountId = bank.Id,
                IdempotencyKey = "withdraw-1"
            });
            Assert.Equal(3000m, goal.ContributedAmount);
            Assert.Equal(12000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            var w2 = await accountSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(12000m, w2.TotalLiquidBalance);
            Assert.Equal(35000m, w2.NetWorth);

            // 3. Spend 1,000 directly from goal -> 2,000 Goal, 12,000 Spendable, Net Worth drops to 34,000 + Expense recorded
            goal = await goalSvc.SpendFromGoalAsync(userId, goal.Id, new SpendGoalDto
            {
                Amount = 1000m,
                CategoryId = cat.Id,
                Note = "Flight ticket",
                IdempotencyKey = "spend-1"
            });
            Assert.Equal(2000m, goal.ContributedAmount);
            var w3 = await accountSvc.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(12000m, w3.TotalLiquidBalance);
            Assert.Equal(34000m, w3.NetWorth);

            var expenseTx = await db.WalletTransactions.FirstOrDefaultAsync(t => t.Type == "Expense" && !t.IsDeleted);
            Assert.NotNull(expenseTx);
            Assert.Equal(1000m, expenseTx!.Amount);
            Assert.Equal(cat.Id, expenseTx.CategoryId);

            var ledger = await goalSvc.GetGoalTransactionsAsync(userId, goal.Id);
            Assert.Equal(3, ledger.Count);
        }

        [Fact]
        public async Task PersonalGoal_Idempotency_CrossCurrency_Reverse_And_SafeDelete()
        {
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;
            var (_, _, goalSvc, _) = BuildServices(db);
            const string userId = "goal-edge-user";

            var bankEgp = new Account { UserId = userId, Name = "NBE", Type = "bank", Currency = "EGP", Balance = 10000m };
            var goldUsd = new Account
            {
                UserId = userId,
                Name = "USD Gold",
                Type = "gold",
                Currency = "USD",
                Balance = 500m,
                InitialBalance = 500m,
                MetalKarat = "24K",
                MetalWeightGrams = 5m,
                MetalPurchasePricePerGram = 100m,
                AutoUpdateMetalPrice = false,
                UseManualSellingPrice = true,
                ManualSellingPricePerGram = 100m
            };
            db.Accounts.AddRange(bankEgp, goldUsd);
            await db.SaveChangesAsync();

            var goalUsd = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Laptop",
                Currency = "USD",
                TargetAmount = 1000m
            });
            await goalSvc.LinkGoldToGoalAsync(userId, goalUsd.Id, goldUsd.Id);

            // Cross-currency top-up: 100 USD from EGP bank @ rate 50 -> 5,000 EGP debited
            var afterTopUp = await goalSvc.TopUpGoalAsync(userId, goalUsd.Id, new TopUpGoalDto
            {
                Amount = 100m,
                SourceAccountId = bankEgp.Id,
                ExchangeRate = 50m,
                IdempotencyKey = "usd-topup-1"
            });
            Assert.Equal(100m, afterTopUp.ContributedAmount);
            Assert.Equal(5000m, (await db.Accounts.FindAsync(bankEgp.Id))!.Balance);

            // Idempotent retry returns same state without double-debiting
            var retry = await goalSvc.TopUpGoalAsync(userId, goalUsd.Id, new TopUpGoalDto
            {
                Amount = 100m,
                SourceAccountId = bankEgp.Id,
                ExchangeRate = 50m,
                IdempotencyKey = "usd-topup-1"
            });
            Assert.Equal(100m, retry.ContributedAmount);
            Assert.Equal(5000m, (await db.Accounts.FindAsync(bankEgp.Id))!.Balance);

            // Reusing same IdempotencyKey with different amount is rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                goalSvc.TopUpGoalAsync(userId, goalUsd.Id, new TopUpGoalDto
                {
                    Amount = 200m,
                    SourceAccountId = bankEgp.Id,
                    ExchangeRate = 50m,
                    IdempotencyKey = "usd-topup-1"
                }));

            // Reverse contribution restores bank balance and goal balance
            var ledger = await goalSvc.GetGoalTransactionsAsync(userId, goalUsd.Id);
            var reversed = await goalSvc.ReverseGoalTransactionAsync(userId, goalUsd.Id, ledger.Single().Id);
            Assert.Equal(0m, reversed.ContributedAmount);
            Assert.Equal(10000m, (await db.Accounts.FindAsync(bankEgp.Id))!.Balance);

            // Re-fund 50 USD -> 2,500 EGP debited (7,500 left)
            await goalSvc.TopUpGoalAsync(userId, goalUsd.Id, new TopUpGoalDto
            {
                Amount = 50m,
                SourceAccountId = bankEgp.Id,
                ExchangeRate = 50m,
                IdempotencyKey = "usd-topup-2"
            });

            // Safe delete: fails without destinationAccountId when ContributedAmount > 0
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                goalSvc.DeleteGoalAsync(userId, goalUsd.Id));

            // Safe delete with destinationAccountId returns remaining cash to bank & unlinks gold without touching gold balance
            var deleted = await goalSvc.DeleteGoalAsync(userId, goalUsd.Id, bankEgp.Id, 50m);
            Assert.True(deleted);
            Assert.Equal(10000m, (await db.Accounts.FindAsync(bankEgp.Id))!.Balance);
            Assert.Equal(500m, (await db.Accounts.FindAsync(goldUsd.Id))!.Balance);
            Assert.Empty(await db.GoldGoalLinks.Where(l => l.SavingsGoalId == goalUsd.Id).ToListAsync());
        }

        [Fact]
        public async Task PersonalGoal_RejectsDirectContributedAmountUpdate_AndNegativeContributionWithoutAccount()
        {
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;
            var (accountSvc, _, goalSvc, _) = BuildServices(db);
            const string userId = "goal-bypass-guard";

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 10000m };
            db.Accounts.Add(bank);
            await db.SaveChangesAsync();

            var goal = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
            {
                Name = "Car Fund",
                Currency = "EGP",
                TargetAmount = 20000m
            });
            await goalSvc.TopUpGoalAsync(userId, goal.Id, new TopUpGoalDto
            {
                Amount = 2000m,
                SourceAccountId = bank.Id,
                IdempotencyKey = "init-2k"
            });

            // PUT update cannot change ContributedAmount directly
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                goalSvc.UpdateGoalAsync(userId, goal.Id, new UpdateSavingsGoalDto
                {
                    Name = "Car Fund",
                    TargetAmount = 20000m,
                    ContributedAmount = 9999m
                }));

            // Negative contribution without destination account must be rejected
            await Assert.ThrowsAsync<ArgumentException>(() =>
                goalSvc.AddContributionAsync(userId, goal.Id, new AddGoalContributionDto
                {
                    Amount = -500m,
                    SourceAccountId = null
                }));

            var fetched = await goalSvc.GetGoalByIdAsync(userId, goal.Id);
            Assert.Equal(2000m, fetched.ContributedAmount);
            Assert.Equal(10000m, (await accountSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);
        }

        [Fact]
        public async Task PersonalGoal_LegacySavings_UnifiedWithdrawSpendHistory_And_SafeDelete()
        {
            var (conn, db) = await CreateSqliteDbAsync();
            await using var _ = conn;
            await using var __ = db;
            var (accountSvc, _, goalSvc, _) = BuildServices(db);
            const string userId = "goal-legacy-unified";

            var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 10000m };
            var legacySavings = new Account { UserId = userId, Name = "Old Box", Type = "savings", Currency = "EGP", Balance = 3000m, TargetSavingsGoal = 8000m };
            var category = new Category { NameAr = "سفر", NameEn = "Travel", Type = "Expense", IsActive = true };
            db.Accounts.AddRange(bank, legacySavings);
            db.Categories.Add(category);
            await db.SaveChangesAsync();

            db.WalletTransactions.Add(new WalletTransaction
            {
                UserId = userId,
                AccountId = legacySavings.Id,
                Amount = 3000m,
                Currency = "EGP",
                Type = "Deposit",
                Title = "Initial old deposit",
                TransactionDate = DateTime.UtcNow.AddDays(-10),
                CreatedAt = DateTime.UtcNow.AddDays(-10)
            });
            await db.SaveChangesAsync();

            // Sync creates unified SavingsGoal with LegacyAccountBalance = 3000, ContributedAmount = 0
            var goals = await goalSvc.GetGoalsAsync(userId);
            var goal = Assert.Single(goals);
            Assert.Equal(legacySavings.Id, goal.LegacySavingsAccountId);
            Assert.Equal(3000m, goal.LegacyAccountBalance);
            Assert.Equal(0m, goal.ContributedAmount);
            Assert.Equal(3000m, goal.TotalContributedAmount);

            // Top up 1,000 new cash from bank (10,000 -> 9,000)
            goal = await goalSvc.TopUpGoalAsync(userId, goal.Id, new TopUpGoalDto
            {
                Amount = 1000m,
                SourceAccountId = bank.Id,
                IdempotencyKey = "legacy-topup-1"
            });
            Assert.Equal(1000m, goal.ContributedAmount);
            Assert.Equal(3000m, goal.LegacyAccountBalance);
            Assert.Equal(4000m, goal.TotalContributedAmount);
            Assert.Equal(13000m, (await accountSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);

            // Withdraw 2,500 -> consumes 1,000 new first, then 1,500 from legacy savings (leaving 1,500 legacy)
            goal = await goalSvc.WithdrawFromGoalAsync(userId, goal.Id, new WithdrawGoalDto
            {
                Amount = 2500m,
                DestinationAccountId = bank.Id,
                IdempotencyKey = "legacy-withdraw-1"
            });
            Assert.Equal(0m, goal.ContributedAmount);
            Assert.Equal(1500m, goal.LegacyAccountBalance);
            Assert.Equal(1500m, goal.TotalContributedAmount);
            Assert.Equal(11500m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            Assert.Equal(13000m, (await accountSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);

            var withdrawalLedger = Assert.Single(await db.SavingsGoalTransactions.Where(t => t.Type == "withdraw" && !t.IsDeleted).ToListAsync());
            var newCashEntry = (await db.WalletTransactions.FindAsync(withdrawalLedger.WalletTransactionId))!;
            var legacyCashEntry = (await db.WalletTransactions.FindAsync(withdrawalLedger.SecondaryWalletTransactionId))!;
            Assert.Null(newCashEntry.AccountId);
            Assert.Equal(1000m, newCashEntry.Amount);
            Assert.Equal(1000m, newCashEntry.DestinationAmount);
            Assert.Equal(legacySavings.Id, legacyCashEntry.AccountId);
            Assert.Equal(1500m, legacyCashEntry.Amount);
            Assert.Equal(1500m, legacyCashEntry.DestinationAmount);

            var walletSvc = new WalletService(
                new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>()),
                new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>()),
                new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>()),
                Mock.Of<ILogger<WalletService>>(),
                goalTxRepo: new Repository<SavingsGoalTransaction>(db, Mock.Of<ILogger<Repository<SavingsGoalTransaction>>>()));
            foreach (var entry in new[] { newCashEntry, legacyCashEntry })
            {
                await Assert.ThrowsAsync<InvalidOperationException>(() => walletSvc.DeleteTransactionAsync(entry.Id, userId));
                await Assert.ThrowsAsync<InvalidOperationException>(() => walletSvc.UpdateTransactionAsync(
                    entry.Id, userId, new AddTransactionDto { Amount = entry.Amount, Type = entry.Type }));
            }
            Assert.Equal(11500m, (await db.Accounts.FindAsync(bank.Id))!.Balance);

            // History shows merged goal ledger + legacy account transaction without duplicates
            var history = await goalSvc.GetGoalTransactionsAsync(userId, goal.Id);
            Assert.Equal(3, history.Count); // withdraw, top_up, legacy_in
            var legacyEntry = Assert.Single(history, h => h.SourceKind == "legacy_account");
            Assert.False(legacyEntry.IsReversible);
            Assert.Equal("legacy_in", legacyEntry.Type);
            Assert.Equal(3000m, legacyEntry.Amount);

            // Reverse the 2,500 withdrawal -> restores 1,000 new + 1,500 legacy accurately
            var withdrawEntry = Assert.Single(history, h => h.Type == "withdraw");
            goal = await goalSvc.ReverseGoalTransactionAsync(userId, goal.Id, withdrawEntry.Id);
            Assert.Equal(1000m, goal.ContributedAmount);
            Assert.Equal(3000m, goal.LegacyAccountBalance);
            Assert.Equal(9000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            Assert.True((await db.WalletTransactions.FindAsync(newCashEntry.Id))!.IsDeleted);
            Assert.True((await db.WalletTransactions.FindAsync(legacyCashEntry.Id))!.IsDeleted);

            // A mixed expense also records only the portion actually charged to the legacy account.
            goal = await goalSvc.SpendFromGoalAsync(userId, goal.Id, new SpendGoalDto
            {
                Amount = 1250m,
                CategoryId = category.Id,
                IdempotencyKey = "legacy-mixed-spend"
            });
            Assert.Equal(0m, goal.ContributedAmount);
            Assert.Equal(2750m, goal.LegacyAccountBalance);
            var expenseLedger = Assert.Single(await db.SavingsGoalTransactions.Where(t => t.Type == "spend" && !t.IsDeleted).ToListAsync());
            var newExpense = (await db.WalletTransactions.FindAsync(expenseLedger.WalletTransactionId))!;
            var legacyExpense = (await db.WalletTransactions.FindAsync(expenseLedger.SecondaryWalletTransactionId))!;
            Assert.Null(newExpense.AccountId);
            Assert.Equal(1000m, newExpense.Amount);
            Assert.Equal(legacySavings.Id, legacyExpense.AccountId);
            Assert.Equal(250m, legacyExpense.Amount);
            await Assert.ThrowsAsync<InvalidOperationException>(() => walletSvc.DeleteTransactionAsync(legacyExpense.Id, userId));
            goal = await goalSvc.ReverseGoalTransactionAsync(userId, goal.Id, expenseLedger.Id);
            Assert.Equal(1000m, goal.ContributedAmount);
            Assert.Equal(3000m, goal.LegacyAccountBalance);
            Assert.True((await db.WalletTransactions.FindAsync(newExpense.Id))!.IsDeleted);
            Assert.True((await db.WalletTransactions.FindAsync(legacyExpense.Id))!.IsDeleted);

            // Deleting funded legacy goal without destination fails; with destination returns all 4,000 to bank
            await Assert.ThrowsAsync<InvalidOperationException>(() => goalSvc.DeleteGoalAsync(userId, goal.Id));
            var deleted = await goalSvc.DeleteGoalAsync(userId, goal.Id, bank.Id);
            Assert.True(deleted);
            Assert.Equal(13000m, (await db.Accounts.FindAsync(bank.Id))!.Balance);
            Assert.True((await db.Accounts.FindAsync(legacySavings.Id))!.IsDeleted);
            Assert.Equal(13000m, (await accountSvc.GetTotalWealthSummaryAsync(userId)).NetWorth);
        }

        [Fact]
        public async Task PersonalGoal_ConcurrentIdempotency_DoesNotDoubleDebit()
        {
            var dbPath = System.IO.Path.Combine(System.IO.Path.GetTempPath(), $"mahfazti_goal_conc_{Guid.NewGuid():N}.db");
            try
            {
                var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                    .UseSqlite($"Data Source={dbPath}")
                    .Options;

                int bankId;
                int goalId;
                const string userId = "goal-conc-user";

                await using (var setupDb = new ApplicationDbContext(options))
                {
                    await setupDb.Database.EnsureCreatedAsync();
                    var bank = new Account { UserId = userId, Name = "CIB", Type = "bank", Currency = "EGP", Balance = 10000m };
                    setupDb.Accounts.Add(bank);
                    await setupDb.SaveChangesAsync();
                    bankId = bank.Id;

                    var (_, _, goalSvc, _) = BuildServices(setupDb);
                    var goal = await goalSvc.CreateGoalAsync(userId, new CreateSavingsGoalDto
                    {
                        Name = "Concurrent",
                        Currency = "EGP",
                        TargetAmount = 5000m
                    });
                    goalId = goal.Id;
                }

                async Task RunTopUpAsync()
                {
                    await using var db = new ApplicationDbContext(options);
                    var (_, _, svc, _) = BuildServices(db);
                    await svc.TopUpGoalAsync(userId, goalId, new TopUpGoalDto
                    {
                        Amount = 1000m,
                        SourceAccountId = bankId,
                        IdempotencyKey = "same-concurrent-key"
                    });
                }

                await Task.WhenAll(RunTopUpAsync(), RunTopUpAsync());

                await using var verifyDb = new ApplicationDbContext(options);
                var bankAfter = await verifyDb.Accounts.FindAsync(bankId);
                var goalAfter = await verifyDb.SavingsGoals.FindAsync(goalId);
                Assert.Equal(9000m, bankAfter!.Balance);
                Assert.Equal(1000m, goalAfter!.ContributedAmount);
            }
            finally
            {
                Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();
                if (System.IO.File.Exists(dbPath)) System.IO.File.Delete(dbPath);
            }
        }
    }
}
