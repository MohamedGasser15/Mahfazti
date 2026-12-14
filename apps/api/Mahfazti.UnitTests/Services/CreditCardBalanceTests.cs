using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class CreditCardBalanceTests
    {
        private readonly Mock<IRepository<Account>> _accountRepoMock = new();
        private readonly Mock<IRepository<FinancialInstitution>> _institutionRepoMock = new();
        private readonly Mock<IRepository<WalletTransaction>> _txRepoMock = new();
        private readonly Mock<IRepository<Category>> _catRepoMock = new();
        private readonly Mock<ILogger<AccountService>> _accountLoggerMock = new();
        private readonly Mock<ILogger<WalletService>> _walletLoggerMock = new();

        private readonly List<Account> _accountsDb = new();
        private readonly List<WalletTransaction> _txsDb = new();
        private int _nextTxId = 1;
        private int _nextAccId = 100;

        private readonly AccountService _accountService;
        private readonly WalletService _walletService;

        [Fact]
        public async Task CreditCardPurchase_UsesAvailableLimitInsteadOfCurrentDebt()
        {
            const string userId = "user-cc-available";
            var card = new Account
            {
                Id = 90,
                UserId = userId,
                Name = "Test credit card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 9000m,
                Balance = 0m
            };
            _accountsDb.Add(card);

            var purchase = await _walletService.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = card.Id,
                Amount = 6000m,
                Type = "Expense",
                Currency = "EGP"
            });
            Assert.Equal(6000m, card.Balance);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.AddTransactionAsync(userId, new AddTransactionDto
                {
                    AccountId = card.Id,
                    Amount = 3001m,
                    Type = "Expense",
                    Currency = "EGP"
                }));
            Assert.Equal(6000m, card.Balance);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.UpdateTransactionAsync(purchase.Id, userId, new UpdateTransactionDto
                {
                    AccountId = card.Id,
                    Amount = 9001m,
                    Type = "Expense",
                    Currency = "EGP"
                }));
            Assert.Equal(6000m, card.Balance);
        }

        public CreditCardBalanceTests()
        {
            _accountRepoMock.Setup(r => r.GetAllAsync(
                It.IsAny<Expression<Func<Account, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<Func<IQueryable<Account>, IOrderedQueryable<Account>>>(),
                It.IsAny<int?>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<Account, bool>>? predicate, string? _, bool __, Func<IQueryable<Account>, IOrderedQueryable<Account>>? orderBy, int? take, CancellationToken ___) =>
                {
                    var query = _accountsDb.AsQueryable();
                    if (predicate != null) query = query.Where(predicate);
                    if (orderBy != null) query = orderBy(query);
                    if (take.HasValue) query = query.Take(take.Value);
                    return query.ToList();
                });

            _accountRepoMock.Setup(r => r.GetAsync(
                It.IsAny<Expression<Func<Account, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<Account, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                    _accountsDb.AsQueryable().FirstOrDefault(predicate));

            _accountRepoMock.Setup(r => r.CreateAsync(It.IsAny<Account>(), It.IsAny<CancellationToken>()))
                .Callback<Account, CancellationToken>((acc, _) =>
                {
                    if (acc.Id == 0) acc.Id = _nextAccId++;
                    _accountsDb.Add(acc);
                })
                .Returns(Task.CompletedTask);

            _accountRepoMock.Setup(r => r.UpdateAsync(It.IsAny<Account>(), It.IsAny<CancellationToken>()))
                .Returns(Task.CompletedTask);

            _accountRepoMock.Setup(r => r.SaveAsync(It.IsAny<CancellationToken>()))
                .Returns(Task.CompletedTask);

            _accountRepoMock.Setup(r => r.BeginTransactionAsync(It.IsAny<CancellationToken>()))
                .ReturnsAsync(() => Mock.Of<IDbContextTransaction>());

            _txRepoMock.Setup(r => r.GetAllAsync(
                It.IsAny<Expression<Func<WalletTransaction, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<Func<IQueryable<WalletTransaction>, IOrderedQueryable<WalletTransaction>>?>(),
                It.IsAny<int?>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<WalletTransaction, bool>>? predicate, string? _, bool __, Func<IQueryable<WalletTransaction>, IOrderedQueryable<WalletTransaction>>? orderBy, int? take, CancellationToken ___) =>
                {
                    var query = _txsDb.AsQueryable();
                    if (predicate != null) query = query.Where(predicate);
                    if (orderBy != null) query = orderBy(query);
                    if (take.HasValue) query = query.Take(take.Value);
                    return query.ToList();
                });

            _txRepoMock.Setup(r => r.GetAsync(
                It.IsAny<Expression<Func<WalletTransaction, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<WalletTransaction, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                    _txsDb.AsQueryable().FirstOrDefault(predicate));

            _txRepoMock.Setup(r => r.CreateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
                .Callback<WalletTransaction, CancellationToken>((tx, _) =>
                {
                    if (tx.Id == 0) tx.Id = _nextTxId++;
                    _txsDb.Add(tx);
                })
                .Returns(Task.CompletedTask);

            _txRepoMock.Setup(r => r.UpdateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
                .Returns(Task.CompletedTask);

            _txRepoMock.Setup(r => r.SaveAsync(It.IsAny<CancellationToken>()))
                .Returns(Task.CompletedTask);

            _accountService = new AccountService(
                _accountRepoMock.Object,
                _institutionRepoMock.Object,
                _accountLoggerMock.Object);

            _walletService = new WalletService(
                _txRepoMock.Object,
                _catRepoMock.Object,
                _accountRepoMock.Object,
                _walletLoggerMock.Object);
        }

        [Fact]
        public async Task CreditCard_Purchase_Repayment_Edit_Delete_SeparatesAllAccountsFromDebtAndNetWorth()
        {
            const string userId = "user-cc-1";

            // Limit = 50,000, Available = 45,000 => initial debt Balance = 5,000; Cash = 20,000
            var card = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "CIB Platinum",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m
            };
            var cash = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Cash Wallet",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m
            };
            _accountsDb.Add(card);
            _accountsDb.Add(cash);

            // Initial: All Accounts (spendable) = 20,000; You owe = 5,000; Net Worth = 15,000; Spent = 0
            var initialBalance = await _walletService.GetBalanceAsync(userId);
            var initialNetWorth = await _accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(5000m, card.Balance);
            Assert.Equal(45000m, 50000m - card.Balance);
            Assert.Equal(20000m, initialBalance.TotalBalance);
            Assert.Equal(20000m, initialNetWorth.TotalLiquidBalance);
            Assert.Equal(5000m, initialNetWorth.TotalDebtsAndCredit);
            Assert.Equal(15000m, initialNetWorth.NetWorth);

            // 1. Purchase on credit card (Expense = 1,500)
            // All Accounts stays 20,000; You owe = 6,500; Net Worth = 13,500; Spent = 1,500
            var purchase = await _walletService.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = card.Id,
                Title = "Groceries",
                Amount = 1500m,
                Type = "Expense",
                Currency = "EGP",
                TransactionDate = DateTime.UtcNow
            });

            Assert.Equal(6500m, card.Balance);
            Assert.Equal(20000m, cash.Balance);

            var afterPurchaseBalance = await _walletService.GetBalanceAsync(userId);
            Assert.Equal(1500m, afterPurchaseBalance.TotalWithdrawals);
            Assert.Equal(20000m, afterPurchaseBalance.TotalBalance);

            var afterPurchaseNetWorth = await _accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(6500m, afterPurchaseNetWorth.TotalDebtsAndCredit);
            Assert.Equal(13500m, afterPurchaseNetWorth.NetWorth);

            // 2. Repay credit card from Cash wallet (Transfer = 2,000)
            // All Accounts drops to 18,000; You owe drops to 4,500; Net Worth stays 13,500; Spent stays 1,500
            var repayment = await _walletService.TransferAsync(userId, new TransferRequestDto
            {
                FromAccountId = cash.Id,
                ToAccountId = card.Id,
                Amount = 2000m,
                TransactionDate = DateTime.UtcNow
            });

            Assert.Equal(18000m, cash.Balance);
            Assert.Equal(4500m, card.Balance);

            var afterRepaymentBalance = await _walletService.GetBalanceAsync(userId);
            Assert.Equal(1500m, afterRepaymentBalance.TotalWithdrawals);
            Assert.Equal(18000m, afterRepaymentBalance.TotalBalance);

            var afterRepaymentNetWorth = await _accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(18000m, afterRepaymentNetWorth.TotalLiquidBalance);
            Assert.Equal(4500m, afterRepaymentNetWorth.TotalDebtsAndCredit);
            Assert.Equal(13500m, afterRepaymentNetWorth.NetWorth);

            // 3. Edit purchase from 1,500 to 2,200 => All Accounts stays 18,000; You owe = 5,200; Net Worth = 12,800; Spent = 2,200
            await _walletService.UpdateTransactionAsync(purchase.Id, userId, new UpdateTransactionDto
            {
                AccountId = card.Id,
                Title = "Groceries",
                Amount = 2200m,
                Type = "Expense",
                Currency = "EGP",
                TransactionDate = purchase.TransactionDate
            });

            Assert.Equal(5200m, card.Balance);
            var afterEditBalance = await _walletService.GetBalanceAsync(userId);
            Assert.Equal(2200m, afterEditBalance.TotalWithdrawals);
            Assert.Equal(18000m, afterEditBalance.TotalBalance);
            Assert.Equal(12800m, (await _accountService.GetTotalWealthSummaryAsync(userId)).NetWorth);

            // 4. Delete repayment => All Accounts returns to 20,000; You owe = 7,200; Net Worth stays 12,800
            Assert.True(await _walletService.DeleteTransactionAsync(repayment.Id, userId));
            Assert.Equal(20000m, cash.Balance);
            Assert.Equal(7200m, card.Balance);
            Assert.Equal(20000m, (await _walletService.GetBalanceAsync(userId)).TotalBalance);
            Assert.Equal(12800m, (await _accountService.GetTotalWealthSummaryAsync(userId)).NetWorth);

            // 5. Delete purchase => All Accounts = 20,000; You owe = 5,000; Net Worth = 15,000; Spent = 0
            Assert.True(await _walletService.DeleteTransactionAsync(purchase.Id, userId));
            Assert.Equal(5000m, card.Balance);

            var finalBalance = await _walletService.GetBalanceAsync(userId);
            Assert.Equal(0m, finalBalance.TotalWithdrawals);
            Assert.Equal(20000m, finalBalance.TotalBalance);

            var finalNetWorth = await _accountService.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(5000m, finalNetWorth.TotalDebtsAndCredit);
            Assert.Equal(15000m, finalNetWorth.NetWorth);
        }

        [Fact]
        public async Task CreditCard_RepaymentExceedingDebt_IsRejectedWithNoPartialSideEffects()
        {
            const string userId = "user-cc-overpay";
            var card = new Account
            {
                Id = 10,
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m
            };
            var cash = new Account
            {
                Id = 11,
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m
            };
            _accountsDb.Add(card);
            _accountsDb.Add(cash);

            // TransferAsync overpayment (6,000 > 5,000 debt)
            var ex1 = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.TransferAsync(userId, new TransferRequestDto
                {
                    FromAccountId = cash.Id,
                    ToAccountId = card.Id,
                    Amount = 6000m,
                    TransactionDate = DateTime.UtcNow
                }));
            Assert.Contains("exceeds current debt", ex1.Message, StringComparison.OrdinalIgnoreCase);
            Assert.Equal(20000m, cash.Balance);
            Assert.Equal(5000m, card.Balance);
            Assert.Empty(_txsDb);

            // AddTransactionAsync Transfer overpayment (6,000 > 5,000 debt)
            var ex2 = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.AddTransactionAsync(userId, new AddTransactionDto
                {
                    AccountId = cash.Id,
                    ToAccountId = card.Id,
                    Title = "Overpay",
                    Amount = 6000m,
                    Type = "Transfer",
                    Currency = "EGP",
                    TransactionDate = DateTime.UtcNow
                }));
            Assert.Contains("exceeds current debt", ex2.Message, StringComparison.OrdinalIgnoreCase);
            Assert.Equal(20000m, cash.Balance);
            Assert.Equal(5000m, card.Balance);
            Assert.Empty(_txsDb);

            // AddTransactionAsync Income directly onto card exceeding debt (6,000 > 5,000)
            var ex3 = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.AddTransactionAsync(userId, new AddTransactionDto
                {
                    AccountId = card.Id,
                    Title = "Refund",
                    Amount = 6000m,
                    Type = "Income",
                    Currency = "EGP",
                    TransactionDate = DateTime.UtcNow
                }));
            Assert.Contains("exceeds current debt", ex3.Message, StringComparison.OrdinalIgnoreCase);
            Assert.Equal(5000m, card.Balance);
            Assert.Empty(_txsDb);
        }

        [Fact]
        public async Task CreditCard_CreateAndUpdateValidation_RejectsInvalidLimitsAndSilentBalanceEdits()
        {
            const string userId = "user-cc-val";

            // Invalid: available > limit => negative debt (-5,000)
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _accountService.CreateAccountAsync(userId, new CreateAccountDto
                {
                    Name = "Invalid Over Available",
                    Type = "credit_card",
                    Currency = "EGP",
                    CreditLimit = 50000m,
                    Balance = -5000m
                }));

            // Invalid: negative credit limit
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _accountService.CreateAccountAsync(userId, new CreateAccountDto
                {
                    Name = "Invalid Negative Limit",
                    Type = "credit_card",
                    Currency = "EGP",
                    CreditLimit = -100m,
                    Balance = 0m
                }));

            // Invalid: debt > credit limit (available < 0)
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _accountService.CreateAccountAsync(userId, new CreateAccountDto
                {
                    Name = "Invalid Over Limit",
                    Type = "credit_card",
                    Currency = "EGP",
                    CreditLimit = 50000m,
                    Balance = 55000m
                }));

            // Boundary valid: available == limit (debt 0)
            var zeroDebt = await _accountService.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Zero Debt Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 0m
            });
            Assert.Equal(0m, zeroDebt.Balance);

            // Boundary valid: available == 0 (debt == limit)
            var maxedOut = await _accountService.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Maxed Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 50000m
            });
            Assert.Equal(50000m, maxedOut.Balance);

            // Boundary valid: limit == 0, debt == 0
            var zeroLimit = await _accountService.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Zero Limit Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 0m,
                Balance = 0m
            });
            Assert.Equal(0m, zeroLimit.Balance);

            // UpdateAccountAsync: changing Balance silently on existing credit_card must be rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _accountService.UpdateAccountAsync(maxedOut.Id, userId, new UpdateAccountDto
                {
                    Name = "Maxed Card Renamed",
                    Type = "credit_card",
                    Currency = "EGP",
                    CreditLimit = 50000m,
                    Balance = 10000m
                }));
            Assert.Equal(50000m, _accountsDb.First(a => a.Id == maxedOut.Id).Balance);

            // UpdateAccountAsync: renaming / updating limit without changing Balance succeeds
            var renamed = await _accountService.UpdateAccountAsync(maxedOut.Id, userId, new UpdateAccountDto
            {
                Name = "Maxed Card Updated",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 60000m,
                Balance = 50000m
            });
            Assert.NotNull(renamed);
            Assert.Equal("Maxed Card Updated", renamed!.Name);
            Assert.Equal(50000m, renamed.Balance);
        }

        [Fact]
        public async Task UpdateTransactionAsync_WhenEditedRepaymentExceedsDebt_LeavesTransactionAndBothBalancesUnchanged()
        {
            const string userId = "user-cc-update-fail";
            var card = new Account
            {
                Id = 30,
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m
            };
            var cash = new Account
            {
                Id = 31,
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m
            };
            _accountsDb.Add(card);
            _accountsDb.Add(cash);

            // Existing valid repayment Transfer of 2,000 => Cash = 18,000, Card debt = 3,000
            var repayment = await _walletService.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = cash.Id,
                ToAccountId = card.Id,
                Title = "Repayment",
                Amount = 2000m,
                Type = "Transfer",
                Currency = "EGP",
                TransactionDate = DateTime.UtcNow
            });

            Assert.Equal(18000m, cash.Balance);
            Assert.Equal(3000m, card.Balance);

            // Try editing that Transfer from 2,000 to 6,000 (exceeds initial 5,000 debt!)
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.UpdateTransactionAsync(repayment.Id, userId, new UpdateTransactionDto
                {
                    AccountId = cash.Id,
                    ToAccountId = card.Id,
                    Title = "Repayment",
                    Amount = 6000m,
                    Type = "Transfer",
                    Currency = "EGP",
                    TransactionDate = repayment.TransactionDate
                }));

            // Both balances and stored transaction must remain completely unchanged
            Assert.Equal(18000m, cash.Balance);
            Assert.Equal(3000m, card.Balance);
            var storedTx = _txsDb.Single(t => t.Id == repayment.Id);
            Assert.Equal(2000m, storedTx.Amount);
            Assert.Equal("Transfer", storedTx.Type);
        }

        [Fact]
        public async Task UpdateAccountAsync_InvalidCreditCardEditWithIsMainTrue_DoesNotChangeExistingMainAccount()
        {
            const string userId = "user-cc-ismain-fail";
            var mainCash = new Account
            {
                Id = 40,
                UserId = userId,
                Name = "Main Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 10000m,
                IsMain = true
            };
            var card = new Account
            {
                Id = 41,
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m,
                IsMain = false
            };
            _accountsDb.Add(mainCash);
            _accountsDb.Add(card);

            // Attempt invalid balance edit AND set IsMain = true
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _accountService.UpdateAccountAsync(card.Id, userId, new UpdateAccountDto
                {
                    Name = "CIB Renamed",
                    Type = "credit_card",
                    Currency = "EGP",
                    CreditLimit = 50000m,
                    Balance = 1000m,
                    IsMain = true
                }));

            Assert.True(mainCash.IsMain);
            Assert.False(card.IsMain);
            Assert.Equal("CIB Card", card.Name);
            Assert.Equal(5000m, card.Balance);

            // Attempt invalid CreditLimit < Balance AND set IsMain = true
            await Assert.ThrowsAsync<ArgumentException>(() =>
                _accountService.UpdateAccountAsync(card.Id, userId, new UpdateAccountDto
                {
                    Name = "CIB Limit Too Low",
                    Type = "credit_card",
                    Currency = "EGP",
                    CreditLimit = 2000m,
                    Balance = 5000m,
                    IsMain = true
                }));

            Assert.True(mainCash.IsMain);
            Assert.False(card.IsMain);
            Assert.Equal(50000m, card.CreditLimit);
        }

        [Fact]
        public async Task UpdateTransactionAsync_WhenSaveFailsMidway_RollsBackAndDisposesTransactionAndAllowsSubsequentOperation()
        {
            const string userId = "user-cc-tx-rollback";
            var dbTxMock = new Mock<IDbContextTransaction>();
            dbTxMock.Setup(t => t.DisposeAsync()).Returns(ValueTask.CompletedTask);
            _accountRepoMock.Setup(r => r.BeginTransactionAsync(It.IsAny<CancellationToken>()))
                .ReturnsAsync(dbTxMock.Object);

            var card = new Account
            {
                Id = 50,
                UserId = userId,
                Name = "CIB Card",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m
            };
            var cash = new Account
            {
                Id = 51,
                UserId = userId,
                Name = "Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m
            };
            _accountsDb.Add(card);
            _accountsDb.Add(cash);

            // 1. Success path: Commit + DisposeAsync called, Rollback NOT called
            var purchase = await _walletService.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = card.Id,
                Title = "Purchase",
                Amount = 1000m,
                Type = "Expense",
                Currency = "EGP",
                TransactionDate = DateTime.UtcNow
            });
            _accountRepoMock.Verify(r => r.CommitTransactionAsync(It.IsAny<CancellationToken>()), Times.Once);
            _accountRepoMock.Verify(r => r.RollbackTransactionAsync(It.IsAny<CancellationToken>()), Times.Never);
            dbTxMock.Verify(t => t.DisposeAsync(), Times.Once);

            // 2. Failure path: preserve original exception, call Rollback + DisposeAsync, do NOT call Commit
            _txRepoMock.Setup(r => r.UpdateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new InvalidOperationException("Simulated DB write failure"));

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() =>
                _walletService.UpdateTransactionAsync(purchase.Id, userId, new UpdateTransactionDto
                {
                    AccountId = card.Id,
                    Title = "Purchase",
                    Amount = 1500m,
                    Type = "Expense",
                    Currency = "EGP",
                    TransactionDate = purchase.TransactionDate
                }));

            Assert.Equal("Simulated DB write failure", ex.Message);
            _accountRepoMock.Verify(r => r.RollbackTransactionAsync(It.IsAny<CancellationToken>()), Times.Once);
            _accountRepoMock.Verify(r => r.CommitTransactionAsync(It.IsAny<CancellationToken>()), Times.Once);
            dbTxMock.Verify(t => t.DisposeAsync(), Times.Exactly(2));

            // 3. Subsequent operation in the SAME WalletService instance succeeds cleanly
            _txRepoMock.Setup(r => r.UpdateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
                .Returns(Task.CompletedTask);

            var updated = await _walletService.UpdateTransactionAsync(purchase.Id, userId, new UpdateTransactionDto
            {
                AccountId = card.Id,
                Title = "Purchase",
                Amount = 1500m,
                Type = "Expense",
                Currency = "EGP",
                TransactionDate = purchase.TransactionDate
            });

            Assert.Equal(1500m, updated.Amount);
            _accountRepoMock.Verify(r => r.CommitTransactionAsync(It.IsAny<CancellationToken>()), Times.Exactly(2));
            dbTxMock.Verify(t => t.DisposeAsync(), Times.Exactly(3));
        }

        [Fact]
        public async Task GetBalanceAsync_And_GetHomeDataAsync_MultiCurrencySpendableAccounts_PropagateConversionStatusAndBalancesByCurrency()
        {
            const string userId = "user-multicurrency-all";
            _accountsDb.Add(new Account
            {
                Id = 60,
                UserId = userId,
                Name = "EGP Cash",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m
            });
            _accountsDb.Add(new Account
            {
                Id = 61,
                UserId = userId,
                Name = "USD Bank",
                Type = "bank",
                Currency = "USD",
                Balance = 100m
            });
            _accountsDb.Add(new Account
            {
                Id = 62,
                UserId = userId,
                Name = "EGP Credit",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m
            });

            // 1. Without exchange rate service: both GetBalanceAsync and GetHomeDataAsync report partial status & separate currencies
            var partial = await _walletService.GetBalanceAsync(userId);
            Assert.Equal("partial", partial.ConversionStatus);
            Assert.Contains("USD", partial.UnconvertedCurrencies);
            Assert.Equal(20000m, partial.TotalBalance);
            Assert.Equal(20000m, partial.BalancesByCurrency["EGP"]);
            Assert.Equal(100m, partial.BalancesByCurrency["USD"]);

            var partialHome = await _walletService.GetHomeDataAsync(userId);
            Assert.Equal("EGP", partialHome.Balance.BaseCurrency);
            Assert.Equal("partial", partialHome.Balance.ConversionStatus);
            Assert.Contains("USD", partialHome.Balance.UnconvertedCurrencies);
            Assert.Equal(20000m, partialHome.Balance.TotalBalance);
            Assert.Equal(20000m, partialHome.Balance.BalancesByCurrency["EGP"]);
            Assert.Equal(100m, partialHome.Balance.BalancesByCurrency["USD"]);

            // 2. With trusted USD->EGP rate (50.0): both return 25,000 EGP and complete status
            var metalsMock = new Mock<IPreciousMetalsService>();
            metalsMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP"))
                .ReturnsAsync(50m);

            var walletWithRates = new WalletService(
                _txRepoMock.Object,
                _catRepoMock.Object,
                _accountRepoMock.Object,
                _walletLoggerMock.Object,
                metalsService: metalsMock.Object);

            var complete = await walletWithRates.GetBalanceAsync(userId);
            Assert.Equal("complete", complete.ConversionStatus);
            Assert.Empty(complete.UnconvertedCurrencies);
            Assert.Equal(25000m, complete.TotalBalance);

            var completeHome = await walletWithRates.GetHomeDataAsync(userId);
            Assert.Equal("complete", completeHome.Balance.ConversionStatus);
            Assert.Empty(completeHome.Balance.UnconvertedCurrencies);
            Assert.Equal(25000m, completeHome.Balance.TotalBalance);
        }
    }
}
