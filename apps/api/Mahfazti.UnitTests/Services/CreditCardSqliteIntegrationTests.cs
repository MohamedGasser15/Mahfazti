using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class CreditCardSqliteIntegrationTests
    {
        private sealed class FailOnUpdateTransactionRepository : IRepository<WalletTransaction>
        {
            private readonly IRepository<WalletTransaction> _inner;
            public bool ShouldThrowOnUpdate { get; set; }

            public FailOnUpdateTransactionRepository(IRepository<WalletTransaction> inner)
            {
                _inner = inner;
            }

            public Task<IAsyncDisposable?> BeginTransactionAsync(CancellationToken cancellationToken = default)
                => _inner.BeginTransactionAsync(cancellationToken);

            public Task CommitTransactionAsync(CancellationToken cancellationToken = default)
                => _inner.CommitTransactionAsync(cancellationToken);

            public Task RollbackTransactionAsync(CancellationToken cancellationToken = default)
                => _inner.RollbackTransactionAsync(cancellationToken);

            public Task CreateAsync(WalletTransaction entity, CancellationToken cancellationToken = default)
                => _inner.CreateAsync(entity, cancellationToken);

            public Task DeleteAsync(WalletTransaction entity, CancellationToken cancellationToken = default)
                => _inner.DeleteAsync(entity, cancellationToken);

            public Task DeleteRangeAsync(IEnumerable<WalletTransaction> entities, CancellationToken cancellationToken = default)
                => _inner.DeleteRangeAsync(entities, cancellationToken);

            public Task UpdateAsync(WalletTransaction entity, CancellationToken cancellationToken = default)
            {
                if (ShouldThrowOnUpdate)
                {
                    throw new InvalidOperationException("Simulated mid-save DB failure on transaction update");
                }
                return _inner.UpdateAsync(entity, cancellationToken);
            }

            public Task SaveAsync(CancellationToken cancellationToken = default)
                => _inner.SaveAsync(cancellationToken);

            public Task<List<WalletTransaction>> GetAllAsync(
                Expression<Func<WalletTransaction, bool>>? filter = null,
                string? includeProperties = null,
                bool isTracking = false,
                Func<IQueryable<WalletTransaction>, IOrderedQueryable<WalletTransaction>>? orderBy = null,
                int? take = null,
                CancellationToken cancellationToken = default)
                => _inner.GetAllAsync(filter, includeProperties, isTracking, orderBy, take, cancellationToken);

            public Task<WalletTransaction?> GetAsync(
                Expression<Func<WalletTransaction, bool>> filter,
                string? includeProperties = null,
                bool isTracking = false,
                CancellationToken cancellationToken = default)
                => _inner.GetAsync(filter, includeProperties, isTracking, cancellationToken);

            public Task<bool> AnyAsync(Expression<Func<WalletTransaction, bool>> filter, CancellationToken cancellationToken = default)
                => _inner.AnyAsync(filter, cancellationToken);
        }

        [Fact]
        public async Task UpdateTransactionAsync_RealSqliteRollback_RevertsBothAccountsAndTransactionWhenSecondSaveFails()
        {
            await using var connection = new SqliteConnection("DataSource=:memory:");
            await connection.OpenAsync();

            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(connection)
                .Options;

            await using var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            const string userId = "1";
            db.Users.Add(new ApplicationUser
            {
                Id = 1,
                UserName = "sqlite-user",
                Email = "sqlite@test.local"
            });

            var card = new Account
            {
                UserId = userId,
                Name = "CIB Platinum",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m,
                InitialBalance = 5000m,
                CreditBalanceConfirmed = true
            };
            var cash = new Account
            {
                UserId = userId,
                Name = "Cash Wallet",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m,
                InitialBalance = 20000m,
                IsMain = true
            };
            db.Accounts.AddRange(card, cash);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var innerTxRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var txRepo = new FailOnUpdateTransactionRepository(innerTxRepo);
            var walletService = new WalletService(
                txRepo,
                catRepo,
                accountRepo,
                Mock.Of<ILogger<WalletService>>());

            // 1. Create a valid Transfer repayment of 2,000 => Cash = 18,000, Card debt = 3,000
            var repayment = await walletService.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = cash.Id,
                ToAccountId = card.Id,
                Title = "Card repayment",
                Amount = 2000m,
                Type = "Transfer",
                Currency = "EGP",
                TransactionDate = DateTime.UtcNow
            });

            // Clear change tracker so subsequent reads verify persisted SQLite rows
            db.ChangeTracker.Clear();

            // 2. Now fail AFTER both accounts are saved in SQLite during UpdateTransactionAsync
            txRepo.ShouldThrowOnUpdate = true;

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletService.UpdateTransactionAsync(repayment.Id, userId, new UpdateTransactionDto
                {
                    AccountId = cash.Id,
                    ToAccountId = card.Id,
                    Title = "Card repayment edited",
                    Amount = 2500m,
                    Type = "Transfer",
                    Currency = "EGP",
                    TransactionDate = repayment.TransactionDate
                }));

            Assert.Equal("Simulated mid-save DB failure on transaction update", ex.Message);

            // 3. Verify via fresh NoTracking queries on SQLite that BOTH accounts and the transaction rolled back
            db.ChangeTracker.Clear();
            var persistedCard = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id);
            var persistedCash = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == cash.Id);
            var persistedTx = await db.WalletTransactions.AsNoTracking().SingleAsync(t => t.Id == repayment.Id);

            Assert.Equal(3000m, persistedCard.Balance);
            Assert.Equal(18000m, persistedCash.Balance);
            Assert.Equal(2000m, persistedTx.Amount);
            Assert.Equal("Card repayment", persistedTx.Title);
        }

        private sealed class FailOnSecondPlanCreateRepository : IRepository<CreditCardInstallmentPlan>
        {
            private readonly IRepository<CreditCardInstallmentPlan> _inner;
            public int FailAfterCount { get; set; } = 0;
            private int _count = 0;

            public FailOnSecondPlanCreateRepository(IRepository<CreditCardInstallmentPlan> inner) => _inner = inner;

            public Task<IAsyncDisposable?> BeginTransactionAsync(CancellationToken ct = default) => _inner.BeginTransactionAsync(ct);
            public Task CommitTransactionAsync(CancellationToken ct = default) => _inner.CommitTransactionAsync(ct);
            public Task RollbackTransactionAsync(CancellationToken ct = default) => _inner.RollbackTransactionAsync(ct);
            public Task DeleteAsync(CreditCardInstallmentPlan e, CancellationToken ct = default) => _inner.DeleteAsync(e, ct);
            public Task DeleteRangeAsync(IEnumerable<CreditCardInstallmentPlan> e, CancellationToken ct = default) => _inner.DeleteRangeAsync(e, ct);
            public Task UpdateAsync(CreditCardInstallmentPlan e, CancellationToken ct = default) => _inner.UpdateAsync(e, ct);
            public Task SaveAsync(CancellationToken ct = default) => _inner.SaveAsync(ct);
            public Task<List<CreditCardInstallmentPlan>> GetAllAsync(Expression<Func<CreditCardInstallmentPlan, bool>>? f = null, string? i = null, bool t = false, Func<IQueryable<CreditCardInstallmentPlan>, IOrderedQueryable<CreditCardInstallmentPlan>>? o = null, int? take = null, CancellationToken ct = default) => _inner.GetAllAsync(f, i, t, o, take, ct);
            public Task<CreditCardInstallmentPlan?> GetAsync(Expression<Func<CreditCardInstallmentPlan, bool>> f, string? i = null, bool t = false, CancellationToken ct = default) => _inner.GetAsync(f, i, t, ct);
            public Task<bool> AnyAsync(Expression<Func<CreditCardInstallmentPlan, bool>> f, CancellationToken ct = default) => _inner.AnyAsync(f, ct);

            public Task CreateAsync(CreditCardInstallmentPlan entity, CancellationToken cancellationToken = default)
            {
                _count++;
                if (_count > FailAfterCount)
                {
                    throw new InvalidOperationException("Simulated plan persistence failure");
                }
                return _inner.CreateAsync(entity, cancellationToken);
            }
        }

        [Fact]
        public async Task TrackInstallment_And_SplitExistingBalance_RealSqliteRollback_LeavesNoPartialExpenseDebtStatementOrPlan()
        {
            await using var connection = new SqliteConnection("DataSource=:memory:");
            await connection.OpenAsync();

            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(connection)
                .Options;

            await using var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            const string userId = "1";
            db.Users.Add(new ApplicationUser { Id = 1, UserName = "u", Email = "u@test.local" });
            var card = new Account
            {
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m,
                InitialBalance = 5000m,
                CreditBalanceConfirmed = false
            };
            db.Accounts.Add(card);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var innerPlanRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var failingPlanRepo = new FailOnSecondPlanCreateRepository(innerPlanRepo) { FailAfterCount = 0 };
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var walletService = new WalletService(txRepo, catRepo, accountRepo, Mock.Of<ILogger<WalletService>>());
            var ccService = new CreditCardService(accountRepo, txRepo, stmtRepo, failingPlanRepo, itemRepo, walletService, Mock.Of<ILogger<CreditCardService>>());

            // 1. TrackInstallment add_purchase fails when creating plan AFTER WalletService created Expense => must roll back Expense & debt!
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                ccService.TrackInstallmentAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.TrackInstallmentDto
                {
                    Title = "Laptop",
                    TotalAmount = 3000m,
                    InstallmentCount = 3,
                    StartDate = DateTime.UtcNow.AddDays(10),
                    Mode = "add_purchase"
                }));

            db.ChangeTracker.Clear();
            Assert.Equal(5000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);
            Assert.Empty(await db.WalletTransactions.AsNoTracking().ToListAsync());
            Assert.Empty(await db.CreditCardInstallmentPlans.AsNoTracking().ToListAsync());

            // 2. SplitExistingBalanceAsync creates statement + 1st plan, then fails on 2nd plan => must roll back statement + 1st plan + confirmation!
            failingPlanRepo.FailAfterCount = 1;
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                ccService.SplitExistingBalanceAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.SplitExistingCreditBalanceDto
                {
                    PreviousStatementAmount = 2000m,
                    InstallmentPlans = new List<Mahfazti.Core.DTOs.CreditCards.TrackInstallmentDto>
                    {
                        new() { Title = "P1", TotalAmount = 1000m, InstallmentCount = 2, StartDate = DateTime.UtcNow.AddDays(5) },
                        new() { Title = "P2", TotalAmount = 1000m, InstallmentCount = 2, StartDate = DateTime.UtcNow.AddDays(5) }
                    }
                }));

            db.ChangeTracker.Clear();
            var reloadedCard = await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id);
            Assert.False(reloadedCard.CreditBalanceConfirmed);
            Assert.Empty(await db.CreditCardStatements.AsNoTracking().ToListAsync());
            Assert.Empty(await db.CreditCardInstallmentPlans.AsNoTracking().ToListAsync());
        }

        [Fact]
        public async Task UnifiedStatementAndInstallmentAllocation_HandlesBothDirections_PartialPay_Edit_Delete_And_ReadOnlyGet()
        {
            await using var connection = new SqliteConnection("DataSource=:memory:");
            await connection.OpenAsync();

            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(connection)
                .Options;

            await using var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            const string userId = "1";
            db.Users.Add(new ApplicationUser { Id = 1, UserName = "u", Email = "u@test.local" });
            var card = new Account
            {
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 500m,
                InitialBalance = 500m,
                CreditBalanceConfirmed = true
            };
            var cash = new Account
            {
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 2000m,
                InitialBalance = 2000m,
                IsMain = true
            };
            db.Accounts.AddRange(card, cash);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var reconciler = new CreditCardInstallmentReconciler(accountRepo, txRepo, stmtRepo, planRepo, itemRepo);
            var walletService = new WalletService(txRepo, catRepo, accountRepo, Mock.Of<ILogger<WalletService>>(), ccReconciler: reconciler);
            var ccService = new CreditCardService(accountRepo, txRepo, stmtRepo, planRepo, itemRepo, walletService, Mock.Of<ILogger<CreditCardService>>(), reconciler: reconciler);

            // Statement closes Nov 30 with DueDate Dec 20, and includes Installment due Dec 20 (same due date, after closing date!)
            var closingNov30 = new DateTime(2026, 11, 30, 0, 0, 0, DateTimeKind.Utc);
            var dueDec20 = new DateTime(2026, 12, 20, 0, 0, 0, DateTimeKind.Utc);
            var stmt = await ccService.AddStatementBillAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.AddCreditCardStatementDto
            {
                CycleStartDate = new DateTime(2026, 11, 1, 0, 0, 0, DateTimeKind.Utc),
                ClosingDate = closingNov30,
                DueDate = dueDec20,
                StatementAmount = 100m
            });
            var plan = await ccService.TrackInstallmentAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.TrackInstallmentDto
            {
                Title = "Included Inst",
                TotalAmount = 100m,
                InstallmentCount = 1,
                StartDate = dueDec20,
                Mode = "already_included"
            });
            var itemId = plan.Items[0].Id;

            // Count SaveChanges during GET requests
            int saveChangesCount = 0;
            db.SavingChanges += (_, _) => saveChangesCount++;

            // Case A: Pay 100 to Statement => BOTH Statement AND included Installment become paid; Upcoming is empty; debt reduced once (500 -> 400)
            var payStmt = await ccService.PayCardAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 100m,
                StatementId = stmt.Id
            });

            saveChangesCount = 0;
            var detailsA = await ccService.GetCreditCardDetailsAsync(userId, card.Id);
            var upcomingA = await ccService.GetUpcomingCreditCardItemsAsync(userId);
            Assert.Equal(0, saveChangesCount); // GET performs zero DB writes!
            Assert.Equal(400m, detailsA.TotalYouOwe);
            Assert.Equal("paid_in_full", detailsA.CurrentStatement!.Status);
            Assert.Equal("paid", detailsA.InstallmentPlans[0].Items[0].Status);
            Assert.Empty(upcomingA);

            // Delete repayment => BOTH Statement and Installment revert to unpaid/upcoming
            Assert.True(await walletService.DeleteTransactionAsync(payStmt.TransactionId, userId));
            saveChangesCount = 0;
            var detailsAfterDelete = await ccService.GetCreditCardDetailsAsync(userId, card.Id);
            Assert.Equal(0, saveChangesCount);
            Assert.Equal(500m, detailsAfterDelete.TotalYouOwe);
            Assert.Equal("unpaid", detailsAfterDelete.CurrentStatement!.Status);
            Assert.Equal("upcoming", detailsAfterDelete.InstallmentPlans[0].Items[0].Status);
            Assert.Null(detailsAfterDelete.InstallmentPlans[0].Items[0].PaidDate);

            // Case B: Pay 40 (partial) toward InstallmentItemId => both stay partially_paid/upcoming with 60 remaining (Upcoming shows 60 once, not 120!)
            var payInst = await ccService.PayCardAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 40m,
                InstallmentItemId = itemId
            });

            saveChangesCount = 0;
            var detailsPartial = await ccService.GetCreditCardDetailsAsync(userId, card.Id);
            var upcomingPartial = await ccService.GetUpcomingCreditCardItemsAsync(userId);
            Assert.Equal(0, saveChangesCount);
            Assert.Equal(460m, detailsPartial.TotalYouOwe);
            Assert.Equal("partially_paid", detailsPartial.CurrentStatement!.Status);
            Assert.Equal(60m, detailsPartial.CurrentStatement.RemainingAmount);
            Assert.Equal("upcoming", detailsPartial.InstallmentPlans[0].Items[0].Status);
            Assert.Equal(60m, detailsPartial.InstallmentPlans[0].Items[0].RemainingAmount);
            Assert.Single(upcomingPartial);
            Assert.Equal(60m, upcomingPartial[0].Amount);

            // Edit that repayment from 40 to 100 => BOTH Statement (paid_in_full) AND Installment (paid) flip cleanly!
            await walletService.UpdateTransactionAsync(payInst.TransactionId, userId, new Mahfazti.Core.DTOs.Wallet.UpdateTransactionDto
            {
                AccountId = cash.Id,
                ToAccountId = card.Id,
                Title = "Repayment updated",
                Amount = 100m,
                DestinationAmount = 100m,
                Type = "Transfer",
                Currency = "EGP",
                Tags = $"cc_repayment;inst:{itemId}",
                TransactionDate = DateTime.UtcNow
            });

            saveChangesCount = 0;
            var detailsEdited = await ccService.GetCreditCardDetailsAsync(userId, card.Id);
            var upcomingEdited = await ccService.GetUpcomingCreditCardItemsAsync(userId);
            Assert.Equal(0, saveChangesCount);
            Assert.Equal(400m, detailsEdited.TotalYouOwe);
            Assert.Equal("paid_in_full", detailsEdited.CurrentStatement!.Status);
            Assert.Equal("paid", detailsEdited.InstallmentPlans[0].Items[0].Status);
            Assert.Empty(upcomingEdited);

            // Backdated statement added AFTER item was linked to the newer Dec 20 statement:
            // Oct 31 closing / Nov 20 due statement claims an installment due Nov 15 and updates both statements cleanly.
            var nov15Plan = await ccService.TrackInstallmentAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.TrackInstallmentDto
            {
                Title = "Nov 15 Inst",
                TotalAmount = 100m,
                InstallmentCount = 1,
                StartDate = new DateTime(2026, 11, 15, 0, 0, 0, DateTimeKind.Utc),
                Mode = "already_included"
            });
            var nov15ItemId = nov15Plan.Items[0].Id;
            Assert.Equal(stmt.Id, (await db.CreditCardInstallmentItems.AsNoTracking().SingleAsync(i => i.Id == nov15ItemId)).StatementId);

            // Now add the backdated Oct 31 / Nov 20 statement => Nov 15 item re-links to this earlier statement!
            var backdatedStmt = await ccService.AddStatementBillAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.AddCreditCardStatementDto
            {
                CycleStartDate = new DateTime(2026, 10, 1, 0, 0, 0, DateTimeKind.Utc),
                ClosingDate = new DateTime(2026, 10, 31, 0, 0, 0, DateTimeKind.Utc),
                DueDate = new DateTime(2026, 11, 20, 0, 0, 0, DateTimeKind.Utc),
                StatementAmount = 100m
            });
            db.ChangeTracker.Clear();
            Assert.Equal(backdatedStmt.Id, (await db.CreditCardInstallmentItems.AsNoTracking().SingleAsync(i => i.Id == nov15ItemId)).StatementId);
        }

        [Fact]
        public async Task CrossCurrencyRepayment_EditPreservesStoredRateAndRounding_AndDeleteReversesExactAmounts()
        {
            await using var connection = new SqliteConnection("DataSource=:memory:");
            await connection.OpenAsync();

            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(connection)
                .Options;

            await using var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            const string userId = "1";
            db.Users.Add(new ApplicationUser { Id = 1, UserName = "u2", Email = "u2@test.local" });
            var usdBank = new Account { UserId = userId, Name = "USD Bank", Type = "bank", Currency = "USD", Balance = 100m, InitialBalance = 100m };
            var card = new Account
            {
                UserId = userId,
                Name = "EGP Card",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 5000m,
                InitialBalance = 5000m,
                CreditLimit = 50000m,
                CreditBalanceConfirmed = true
            };
            db.Accounts.AddRange(usdBank, card);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var reconciler = new CreditCardInstallmentReconciler(accountRepo, txRepo, stmtRepo, planRepo, itemRepo);
            var walletService = new WalletService(txRepo, catRepo, accountRepo, Mock.Of<ILogger<WalletService>>(), ccReconciler: reconciler);
            var ccService = new CreditCardService(accountRepo, txRepo, stmtRepo, planRepo, itemRepo, walletService, Mock.Of<ILogger<CreditCardService>>(), reconciler: reconciler);

            // Pay 1,000 EGP at 0.02 (50 EGP/USD) => deducts 20 USD, card debt becomes 4,000 EGP
            await ccService.PayCardAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.PayCreditCardDto
            {
                FromAccountId = usdBank.Id,
                AmountInCardCurrency = 1000m,
                ExchangeRate = 0.02m,
                TransactionDate = new DateTime(2026, 11, 20, 0, 0, 0, DateTimeKind.Utc)
            });

            var payTx = await db.WalletTransactions.AsNoTracking()
                .SingleAsync(t => t.ToAccountId == card.Id && !t.IsDeleted);
            Assert.Equal(20m, payTx.Amount);
            Assert.Equal(1000m, payTx.DestinationAmount);
            Assert.Equal(0.02m, payTx.ExchangeRate);
            Assert.Equal("USD", payTx.Currency);

            // Edit to 10 USD WITHOUT sending currency/exchangeRate/destinationAmount (simulating partial client DTO)
            var updatedDto = await walletService.UpdateTransactionAsync(payTx.Id, userId, new AddTransactionDto
            {
                Amount = 10m,
                Type = "Transfer",
                AccountId = usdBank.Id,
                ToAccountId = card.Id
            });

            Assert.Equal(10m, updatedDto.Amount);
            Assert.Equal(500m, updatedDto.DestinationAmount);
            Assert.Equal(0.02m, updatedDto.ExchangeRate);
            Assert.Equal("USD", updatedDto.Currency);

            db.ChangeTracker.Clear();
            Assert.Equal(90m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdBank.Id)).Balance);
            Assert.Equal(4500m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);

            // Rounding check: edit to 10.33 USD at explicit 0.01995m => 10.33 / 0.01995 = 517.794486... => 517.79 EGP
            var roundedDto = await walletService.UpdateTransactionAsync(payTx.Id, userId, new AddTransactionDto
            {
                Amount = 10.33m,
                Type = "Transfer",
                AccountId = usdBank.Id,
                ToAccountId = card.Id,
                Currency = "USD",
                ExchangeRate = 0.01995m,
                DestinationAmount = Math.Round(10.33m / 0.01995m, 2, MidpointRounding.AwayFromZero)
            });

            Assert.Equal(517.79m, roundedDto.DestinationAmount);
            db.ChangeTracker.Clear();
            Assert.Equal(89.67m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdBank.Id)).Balance);
            Assert.Equal(4482.21m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);

            // Delete repayment => both accounts revert accurately to 100 USD and 5,000 EGP
            await walletService.DeleteTransactionAsync(payTx.Id, userId);
            db.ChangeTracker.Clear();
            Assert.Equal(100m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdBank.Id)).Balance);
            Assert.Equal(5000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);
        }

        [Fact]
        public async Task CrossCurrencyRepayment_EditWithDestinationAmountOnly_PreservesStoredRate_RejectsConflict_AndDeletesCleanly()
        {
            await using var connection = new SqliteConnection("DataSource=:memory:");
            await connection.OpenAsync();

            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(connection)
                .Options;

            await using var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            const string userId = "1";
            db.Users.Add(new ApplicationUser { Id = 1, UserName = "u3", Email = "u3@test.local" });
            var usdBank = new Account { UserId = userId, Name = "USD Bank", Type = "bank", Currency = "USD", Balance = 100m, InitialBalance = 100m };
            var card = new Account
            {
                UserId = userId,
                Name = "EGP Card",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 5000m,
                InitialBalance = 5000m,
                CreditLimit = 50000m,
                CreditBalanceConfirmed = true
            };
            db.Accounts.AddRange(usdBank, card);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var reconciler = new CreditCardInstallmentReconciler(accountRepo, txRepo, stmtRepo, planRepo, itemRepo);
            var walletService = new WalletService(txRepo, catRepo, accountRepo, Mock.Of<ILogger<WalletService>>(), ccReconciler: reconciler);
            var ccService = new CreditCardService(accountRepo, txRepo, stmtRepo, planRepo, itemRepo, walletService, Mock.Of<ILogger<CreditCardService>>(), reconciler: reconciler);

            // Pay 1,000 EGP at 0.02 (50 EGP/USD) => deducts 20 USD
            await ccService.PayCardAsync(userId, card.Id, new Mahfazti.Core.DTOs.CreditCards.PayCreditCardDto
            {
                FromAccountId = usdBank.Id,
                AmountInCardCurrency = 1000m,
                ExchangeRate = 0.02m,
                TransactionDate = new DateTime(2026, 11, 20, 0, 0, 0, DateTimeKind.Utc)
            });

            var payTx = await db.WalletTransactions.AsNoTracking()
                .SingleAsync(t => t.ToAccountId == card.Id && !t.IsDeleted);

            // Edit 1: send Amount = 10 USD + DestinationAmount = 500 EGP WITHOUT ExchangeRate (ExchangeRate == null)
            var afterFirstEdit = await walletService.UpdateTransactionAsync(payTx.Id, userId, new AddTransactionDto
            {
                Amount = 10m,
                DestinationAmount = 500m,
                Type = "Transfer",
                AccountId = usdBank.Id,
                ToAccountId = card.Id
            });

            // Stored ExchangeRate must NOT become 1!
            Assert.Equal(0.02m, afterFirstEdit.ExchangeRate);
            Assert.Equal(500m, afterFirstEdit.DestinationAmount);
            db.ChangeTracker.Clear();
            var storedAfterFirstEdit = await db.WalletTransactions.AsNoTracking().SingleAsync(t => t.Id == payTx.Id);
            Assert.Equal(0.02m, storedAfterFirstEdit.ExchangeRate);
            Assert.Equal(90m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdBank.Id)).Balance);
            Assert.Equal(4500m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);

            // Conflicting DestinationAmount (e.g. 900 EGP for 10 USD with stored 0.02) must be rejected
            await Assert.ThrowsAsync<ArgumentException>(() =>
                walletService.UpdateTransactionAsync(payTx.Id, userId, new AddTransactionDto
                {
                    Amount = 10m,
                    DestinationAmount = 900m,
                    Type = "Transfer",
                    AccountId = usdBank.Id,
                    ToAccountId = card.Id
                }));

            // Edit 2: edit Amount to 10.33 USD without DestinationAmount or ExchangeRate => uses preserved 0.02 => 516.50 EGP
            var afterSecondEdit = await walletService.UpdateTransactionAsync(payTx.Id, userId, new AddTransactionDto
            {
                Amount = 10.33m,
                Type = "Transfer",
                AccountId = usdBank.Id,
                ToAccountId = card.Id
            });

            Assert.Equal(0.02m, afterSecondEdit.ExchangeRate);
            Assert.Equal(516.50m, afterSecondEdit.DestinationAmount);
            db.ChangeTracker.Clear();
            Assert.Equal(89.67m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdBank.Id)).Balance);
            Assert.Equal(4483.50m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);

            // Delete repayment => reverts accurately to 100 USD and 5,000 EGP
            await walletService.DeleteTransactionAsync(payTx.Id, userId);
            db.ChangeTracker.Clear();
            Assert.Equal(100m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdBank.Id)).Balance);
            Assert.Equal(5000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == card.Id)).Balance);
        }

        [Fact]
        public async Task DefaultPaymentAccount_CreateSkipValidateChangeAndDeletedLifecycle()
        {
            const string userId = "cc-default-pay-user";
            const string otherUserId = "cc-default-pay-other";
            using var conn = new SqliteConnection("DataSource=:memory:");
            await conn.OpenAsync();
            var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(conn).Options;
            await using var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            var bank = new Account { UserId = userId, Name = "CIB Checking", Type = "bank", Currency = "EGP", Balance = 10000m, IsMain = true };
            var usdWallet = new Account { UserId = userId, Name = "USD Cash", Type = "cash", Currency = "USD", Balance = 500m };
            var goldAccount = new Account { UserId = userId, Name = "Gold Bar", Type = "gold", Currency = "EGP", Balance = 25000m };
            var foreignBank = new Account { UserId = otherUserId, Name = "Foreign Bank", Type = "bank", Currency = "EGP", Balance = 5000m };
            db.Accounts.AddRange(bank, usdWallet, goldAccount, foreignBank);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());
            var reconciler = new CreditCardInstallmentReconciler(accountRepo, txRepo, stmtRepo, planRepo, itemRepo);
            var walletService = new WalletService(txRepo, catRepo, accountRepo, Mock.Of<ILogger<WalletService>>(), ccReconciler: reconciler);
            var accountService = new AccountService(accountRepo, instRepo, Mock.Of<ILogger<AccountService>>());
            var ccService = new CreditCardService(accountRepo, txRepo, stmtRepo, planRepo, itemRepo, walletService, Mock.Of<ILogger<CreditCardService>>(), reconciler: reconciler);

            // 1. Create with valid liquid default payment account -> deducts 0
            var createdWithDefault = await accountService.CreateAccountAsync(userId, new Mahfazti.Core.DTOs.Accounts.CreateAccountDto
            {
                Name = "Visa Platinum",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 1000m,
                CreditLimit = 20000m,
                DefaultPaymentAccountId = bank.Id
            });
            Assert.Equal(bank.Id, createdWithDefault.DefaultPaymentAccountId);
            Assert.Equal(10000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == bank.Id)).Balance);

            var details = await ccService.GetCreditCardDetailsAsync(userId, createdWithDefault.Id);
            Assert.Equal(bank.Id, details.DefaultPaymentAccountId);
            Assert.Equal("CIB Checking", details.DefaultPaymentAccountName);
            Assert.Equal("EGP", details.DefaultPaymentAccountCurrency);
            Assert.True(details.DefaultPaymentAccountValid);

            // 2. Skip default on create -> null
            var skippedCard = await accountService.CreateAccountAsync(userId, new Mahfazti.Core.DTOs.Accounts.CreateAccountDto
            {
                Name = "Mastercard Titanium",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 500m,
                CreditLimit = 10000m,
                DefaultPaymentAccountId = null
            });
            Assert.Null(skippedCard.DefaultPaymentAccountId);
            var skippedDetails = await ccService.GetCreditCardDetailsAsync(userId, skippedCard.Id);
            Assert.Null(skippedDetails.DefaultPaymentAccountId);
            Assert.False(skippedDetails.DefaultPaymentAccountValid);

            // 3. Reject non-liquid (gold) & foreign user account on create and set-default
            await Assert.ThrowsAsync<ArgumentException>(() => accountService.CreateAccountAsync(userId, new Mahfazti.Core.DTOs.Accounts.CreateAccountDto
            {
                Name = "Bad Card",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 0m,
                CreditLimit = 5000m,
                DefaultPaymentAccountId = goldAccount.Id
            }));
            await Assert.ThrowsAsync<ArgumentException>(() => accountService.CreateAccountAsync(userId, new Mahfazti.Core.DTOs.Accounts.CreateAccountDto
            {
                Name = "Bad Card 2",
                Type = "credit_card",
                Currency = "EGP",
                Balance = 0m,
                CreditLimit = 5000m,
                DefaultPaymentAccountId = foreignBank.Id
            }));
            await Assert.ThrowsAsync<ArgumentException>(() => ccService.SetDefaultPaymentAccountAsync(userId, createdWithDefault.Id, new Mahfazti.Core.DTOs.CreditCards.SetDefaultPaymentAccountDto
            {
                DefaultPaymentAccountId = createdWithDefault.Id
            }));

            // 4. Change default to cross-currency USD cash account
            var changed = await ccService.SetDefaultPaymentAccountAsync(userId, createdWithDefault.Id, new Mahfazti.Core.DTOs.CreditCards.SetDefaultPaymentAccountDto
            {
                DefaultPaymentAccountId = usdWallet.Id
            });
            Assert.Equal(usdWallet.Id, changed.DefaultPaymentAccountId);
            Assert.Equal("USD Cash", changed.DefaultPaymentAccountName);
            Assert.Equal("USD", changed.DefaultPaymentAccountCurrency);
            Assert.True(changed.DefaultPaymentAccountValid);

            // 5. Delete USD cash account -> details flags DefaultPaymentAccountValid == false; PayCardAsync(FromAccountId: 0) rejects cleanly
            await accountService.DeleteAccountAsync(usdWallet.Id, userId);
            var afterDeleteDetails = await ccService.GetCreditCardDetailsAsync(userId, createdWithDefault.Id);
            Assert.Equal(usdWallet.Id, afterDeleteDetails.DefaultPaymentAccountId);
            Assert.False(afterDeleteDetails.DefaultPaymentAccountValid);
            Assert.Null(afterDeleteDetails.DefaultPaymentAccountName);

            await Assert.ThrowsAsync<KeyNotFoundException>(() => ccService.PayCardAsync(userId, createdWithDefault.Id, new Mahfazti.Core.DTOs.CreditCards.PayCreditCardDto
            {
                FromAccountId = 0,
                AmountInCardCurrency = 200m
            }));

            // 6. Set back to CIB Checking and pay with FromAccountId = 0 => uses CIB Checking
            await ccService.SetDefaultPaymentAccountAsync(userId, createdWithDefault.Id, new Mahfazti.Core.DTOs.CreditCards.SetDefaultPaymentAccountDto
            {
                DefaultPaymentAccountId = bank.Id
            });
            var payResult = await ccService.PayCardAsync(userId, createdWithDefault.Id, new Mahfazti.Core.DTOs.CreditCards.PayCreditCardDto
            {
                FromAccountId = 0,
                AmountInCardCurrency = 200m
            });
            Assert.Equal(bank.Id, payResult.FromAccountId);
            Assert.Equal(800m, payResult.RemainingCardDebt);
        }
    }
}
