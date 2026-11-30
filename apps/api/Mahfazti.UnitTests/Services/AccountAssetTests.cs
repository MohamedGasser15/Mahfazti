using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Api.Services;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class AccountAssetTests
    {
        private readonly Mock<IRepository<Account>> _accountRepoMock = new();
        private readonly Mock<IRepository<FinancialInstitution>> _institutionRepoMock = new();
        private readonly Mock<IRepository<AccountMetalTransaction>> _metalTxRepoMock = new();
        private readonly Mock<IRepository<AccountAssetTransaction>> _assetTxRepoMock = new();
        private readonly Mock<IRepository<WalletTransaction>> _walletTxRepoMock = new();
        private readonly Mock<IPreciousMetalsService> _metalsServiceMock = new();
        private readonly Mock<ILogger<AccountService>> _loggerMock = new();

        private readonly List<Account> _accountsDb = new();
        private readonly List<AccountAssetTransaction> _assetTxsDb = new();
        private readonly List<WalletTransaction> _walletTxsDb = new();

        private readonly AccountService _sut;

        public AccountAssetTests()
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
                {
                    return _accountsDb.AsQueryable().FirstOrDefault(predicate);
                });

            _accountRepoMock.Setup(r => r.CreateAsync(It.IsAny<Account>(), It.IsAny<CancellationToken>()))
                .Callback<Account, CancellationToken>((acc, _) =>
                {
                    if (acc.Id == 0) acc.Id = _accountsDb.Count + 1;
                    _accountsDb.Add(acc);
                });

            _accountRepoMock.Setup(r => r.UpdateAsync(It.IsAny<Account>(), It.IsAny<CancellationToken>()))
                .Callback<Account, CancellationToken>((acc, _) =>
                {
                    var idx = _accountsDb.FindIndex(a => a.Id == acc.Id);
                    if (idx >= 0) _accountsDb[idx] = acc;
                });

            _assetTxRepoMock.Setup(r => r.GetAllAsync(
                It.IsAny<Expression<Func<AccountAssetTransaction, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<Func<IQueryable<AccountAssetTransaction>, IOrderedQueryable<AccountAssetTransaction>>>(),
                It.IsAny<int?>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<AccountAssetTransaction, bool>>? predicate, string? _, bool __, Func<IQueryable<AccountAssetTransaction>, IOrderedQueryable<AccountAssetTransaction>>? orderBy, int? take, CancellationToken ___) =>
                {
                    var query = _assetTxsDb.AsQueryable();
                    if (predicate != null) query = query.Where(predicate);
                    if (orderBy != null) query = orderBy(query);
                    if (take.HasValue) query = query.Take(take.Value);
                    return query.ToList();
                });

            _assetTxRepoMock.Setup(r => r.GetAsync(
                It.IsAny<Expression<Func<AccountAssetTransaction, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<AccountAssetTransaction, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                {
                    return _assetTxsDb.AsQueryable().FirstOrDefault(predicate);
                });

            _assetTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<AccountAssetTransaction>(), It.IsAny<CancellationToken>()))
                .Callback<AccountAssetTransaction, CancellationToken>((tx, _) =>
                {
                    if (tx.Id == 0) tx.Id = _assetTxsDb.Count + 1;
                    _assetTxsDb.Add(tx);
                });

            _assetTxRepoMock.Setup(r => r.UpdateAsync(It.IsAny<AccountAssetTransaction>(), It.IsAny<CancellationToken>()))
                .Callback<AccountAssetTransaction, CancellationToken>((tx, _) =>
                {
                    var idx = _assetTxsDb.FindIndex(t => t.Id == tx.Id);
                    if (idx >= 0) _assetTxsDb[idx] = tx;
                });

            _walletTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
                .Callback<WalletTransaction, CancellationToken>((tx, _) =>
                {
                    if (tx.Id == 0) tx.Id = _walletTxsDb.Count + 1;
                    _walletTxsDb.Add(tx);
                });

            _walletTxRepoMock.Setup(r => r.GetAsync(
                It.IsAny<Expression<Func<WalletTransaction, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<CancellationToken>()))
                .ReturnsAsync((Expression<Func<WalletTransaction, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                {
                    return _walletTxsDb.AsQueryable().FirstOrDefault(predicate);
                });

            _walletTxRepoMock.Setup(r => r.UpdateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
                .Callback<WalletTransaction, CancellationToken>((tx, _) =>
                {
                    var idx = _walletTxsDb.FindIndex(t => t.Id == tx.Id);
                    if (idx >= 0) _walletTxsDb[idx] = tx;
                });

            var snapshotAccounts = new List<Account>();
            var snapshotAssetTxs = new List<AccountAssetTransaction>();
            var snapshotWalletTxs = new List<WalletTransaction>();

            _accountRepoMock.Setup(r => r.BeginTransactionAsync(It.IsAny<CancellationToken>()))
                .ReturnsAsync(() =>
                {
                    snapshotAccounts = _accountsDb.Select(a => new Account
                    {
                        Id = a.Id,
                        UserId = a.UserId,
                        Name = a.Name,
                        Balance = a.Balance,
                        InitialBalance = a.InitialBalance,
                        Type = a.Type,
                        PropertyCategory = a.PropertyCategory,
                        Currency = a.Currency,
                        IsDeleted = a.IsDeleted,
                        Note = a.Note,
                        PurchasePrice = a.PurchasePrice,
                        TotalInvestedAmount = a.TotalInvestedAmount
                    }).ToList();
                    snapshotAssetTxs = _assetTxsDb.Select(t => new AccountAssetTransaction
                    {
                        Id = t.Id,
                        AccountId = t.AccountId,
                        UserId = t.UserId,
                        Amount = t.Amount,
                        OldValue = t.OldValue,
                        Type = t.Type,
                        Currency = t.Currency,
                        IsDeleted = t.IsDeleted
                    }).ToList();
                    snapshotWalletTxs = _walletTxsDb.Select(w => new WalletTransaction
                    {
                        Id = w.Id,
                        AccountId = w.AccountId,
                        UserId = w.UserId,
                        Amount = w.Amount,
                        Type = w.Type,
                        IsDeleted = w.IsDeleted
                    }).ToList();
                    return Mock.Of<IAsyncDisposable>();
                });

            _accountRepoMock.Setup(r => r.RollbackTransactionAsync(It.IsAny<CancellationToken>()))
                .Callback(() =>
                {
                    foreach (var snap in snapshotAccounts)
                    {
                        var acc = _accountsDb.FirstOrDefault(a => a.Id == snap.Id);
                        if (acc != null)
                        {
                            acc.Balance = snap.Balance;
                            acc.InitialBalance = snap.InitialBalance;
                            acc.IsDeleted = snap.IsDeleted;
                            acc.Note = snap.Note;
                            acc.PurchasePrice = snap.PurchasePrice;
                            acc.TotalInvestedAmount = snap.TotalInvestedAmount;
                        }
                    }
                    _accountsDb.RemoveAll(a => !snapshotAccounts.Any(s => s.Id == a.Id));
                    _assetTxsDb.Clear();
                    _assetTxsDb.AddRange(snapshotAssetTxs);
                    _walletTxsDb.Clear();
                    _walletTxsDb.AddRange(snapshotWalletTxs);
                })
                .Returns(Task.CompletedTask);

            _accountRepoMock.Setup(r => r.CommitTransactionAsync(It.IsAny<CancellationToken>()))
                .Returns(Task.CompletedTask);

            _sut = new AccountService(
                _accountRepoMock.Object,
                _institutionRepoMock.Object,
                _metalTxRepoMock.Object,
                _assetTxRepoMock.Object,
                _walletTxRepoMock.Object,
                _metalsServiceMock.Object,
                _loggerMock.Object
            );
        }

        [Fact]
        public async Task CreateAsset_WithInitialFinancialAccount_DeductsFromFinancialAccount_AndCreatesLinkedWalletTx()
        {
            var userId = "user1";
            var bank = new Account
            {
                Id = 10,
                UserId = userId,
                Name = "Bank Misr",
                Type = "bank",
                Currency = "EGP",
                Balance = 500000m
            };
            _accountsDb.Add(bank);

            var createDto = new CreateAccountDto
            {
                Name = "Toyota Microbus",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 350000m,
                PurchasePrice = 350000m,
                InitialFinancialAccountId = 10
            };

            var asset = await _sut.CreateAccountAsync(userId, createDto);

            Assert.Equal("car", asset.PropertyCategory);
            Assert.Equal(350000m, asset.Balance);
            // Bank balance should be deducted by 350,000 -> 150,000
            Assert.Equal(150000m, bank.Balance);

            // Linked wallet tx should be recorded with asset_purchase tag
            var walletTx = _walletTxsDb.FirstOrDefault(t => t.AccountId == 10);
            Assert.NotNull(walletTx);
            Assert.Equal(350000m, walletTx.Amount);
            Assert.Contains("asset_purchase", walletTx.Tags);

            // Asset buy transaction in asset ledger
            var assetTx = _assetTxsDb.FirstOrDefault(t => t.AccountId == asset.Id);
            Assert.NotNull(assetTx);
            Assert.Equal("Buy", assetTx.Type);
            Assert.Equal(350000m, assetTx.Amount);
        }

        [Fact]
        public async Task HomeTotalBalance_ExcludesAssets_AndWealthSummaryIncludesThem()
        {
            var userId = "user_totals";
            var cash = new Account { Id = 1, UserId = userId, Name = "Cash", Type = "cash", Balance = 20000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 300000m };
            var apt = new Account { Id = 3, UserId = userId, Name = "Apt", Type = "investment", PropertyCategory = "apartment", Balance = 1500000m };
            _accountsDb.AddRange(new[] { cash, car, apt });

            // WalletService Home total balance should be strictly Cash (20,000)
            var walletService = new WalletService(
                _walletTxRepoMock.Object,
                new Mock<IRepository<Category>>().Object,
                _accountRepoMock.Object,
                Mock.Of<ILogger<WalletService>>());

            var homeData = await walletService.GetHomeDataAsync(userId);
            Assert.Equal(20000m, homeData.Balance.TotalBalance);

            // Wealth summary includes all: Cash (20k) + Car (300k) + Apt (1.5M) = 1,820,000
            var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(1820000m, wealth.NetWorth);
            Assert.Equal(20000m, wealth.TotalLiquidBalance);
            Assert.Equal(1800000m, wealth.TotalAssetsValue);
        }

        [Fact]
        public async Task HideFromTotals_NetWorth_ExcludesAssetFromWealthOnly()
        {
            var userId = "user_hide";
            var cash = new Account { Id = 1, UserId = userId, Name = "Cash", Type = "cash", Balance = 50000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 250000m, ExcludeFromTotal = true };
            _accountsDb.AddRange(new[] { cash, car });

            var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
            // Because car has ExcludeFromTotal = true, wealth should only be 50,000
            Assert.Equal(50000m, wealth.NetWorth);

            // But the car still exists and is retrieved in accounts list
            var accounts = await _sut.GetAccountsAsync(userId);
            Assert.Contains(accounts, a => a.Id == 2);
        }

        [Fact]
        public async Task RecordIncome_AndExpense_DoesNotChangeAssetValue_UpdatesFinancialAccountAndOperatingProfit()
        {
            var userId = "user_inc_exp";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Balance = 10000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 200000m };
            _accountsDb.AddRange(new[] { bank, car });

            // 1. Record microbus income: 5,000 EGP deposited into Bank
            var incomeTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 5000m,
                FinancialAccountId = bank.Id,
                Title = "إيراد ميكروباص"
            });

            Assert.Equal(200000m, car.Balance); // Value untouched!
            Assert.Equal(15000m, bank.Balance); // Bank + 5,000

            // 2. Record maintenance expense: 1,500 EGP paid from Bank
            var expenseTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Expense",
                Amount = 1500m,
                FinancialAccountId = bank.Id,
                Title = "صيانة وتغيير زيت"
            });

            Assert.Equal(200000m, car.Balance); // Value untouched!
            Assert.Equal(13500m, bank.Balance); // Bank - 1,500

            // 3. Check asset details summary
            var details = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.NotNull(details);
            Assert.Equal(200000m, details.CurrentValue);
            Assert.Equal(5000m, details.TotalRevenues);
            Assert.Equal(1500m, details.TotalExpenses);
            Assert.Equal(3500m, details.NetOperatingProfit); // 5000 - 1500 = 3500
            Assert.Equal(0, details.ValueHistory.Count); // Operating cash flow never becomes an asset valuation.
        }

        [Fact]
        public async Task UpdateValuation_RecordsHistory_AndChangesAssetCurrentValue()
        {
            var userId = "user_val";
            var car = new Account { Id = 1, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 200000m, InitialBalance = 200000m, CreatedAt = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc) };
            _accountsDb.Add(car);

            var valTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 230000m,
                Notes = "تقدير السوق بعد زيادة الأسعار"
            });

            Assert.Equal(230000m, car.Balance);
            Assert.Equal(200000m, valTx.OldValue);

            var details = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.Equal(230000m, details!.CurrentValue);
            Assert.Equal(new[] { 200000m, 230000m }, details.ValueHistory.Select(p => p.Value));
            Assert.Equal(car.CreatedAt, details.ValueHistory[0].Date);
            Assert.Equal(valTx.CreatedAt, details.ValueHistory[1].Date);
        }

        [Fact]
        public async Task MoneyMarketFund_TopUp_And_Withdraw_MovesMoneyWithoutDistortingIncomeOrExpense()
        {
            var userId = "user_mmf";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Balance = 100000m };
            var fund = new Account { Id = 2, UserId = userId, Name = "MMF Fund", Type = "investment", PropertyCategory = "fund", Balance = 50000m, TotalInvestedAmount = 50000m };
            _accountsDb.AddRange(new[] { bank, fund });

            // Top up 30,000 from Bank
            await _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "TopUp",
                Amount = 30000m,
                FinancialAccountId = bank.Id
            });

            Assert.Equal(70000m, bank.Balance);
            Assert.Equal(80000m, fund.Balance);
            Assert.Equal(80000m, fund.TotalInvestedAmount);

            // Withdraw 10,000 to Bank
            await _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = 10000m,
                FinancialAccountId = bank.Id
            });

            Assert.Equal(80000m, bank.Balance);
            Assert.Equal(70000m, fund.Balance);

            // Both wallet transactions should have asset_transfer tag
            var mmfWalletTxs = _walletTxsDb.Where(t => t.Tags != null && t.Tags.Contains("asset_transfer")).ToList();
            Assert.Equal(2, mmfWalletTxs.Count);
        }

        [Fact]
        public async Task Business_AddCapital_And_WithdrawCapital_MaintainsNetWorthConsistency()
        {
            var userId = "user_biz";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Balance = 80000m };
            var biz = new Account { Id = 2, UserId = userId, Name = "Barbershop", Type = "investment", PropertyCategory = "business", Balance = 200000m, TotalInvestedAmount = 200000m };
            _accountsDb.AddRange(new[] { bank, biz });

            var initialWealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(280000m, initialWealth.NetWorth);

            // Add 20,000 capital from bank -> updates invested capital, bank, and displayed asset Balance (+20,000), PendingCapitalAdjustment stays 0
            await _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 20000m,
                FinancialAccountId = bank.Id
            });

            Assert.Equal(60000m, bank.Balance);
            Assert.Equal(220000m, biz.Balance);
            Assert.Equal(220000m, biz.TotalInvestedAmount);
            Assert.Equal(0m, biz.PendingCapitalAdjustment);

            // Net worth must NOT change on pure capital transfer! (60k + 220k = 280k)
            var midWealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(280000m, midWealth.NetWorth);

            // Withdraw 15,000 capital to bank -> recoverable capital drops to 205,000, bank rises to 75,000, asset Balance drops to 205,000, PendingCapitalAdjustment stays 0
            await _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 15000m,
                FinancialAccountId = bank.Id
            });

            Assert.Equal(75000m, bank.Balance);
            Assert.Equal(205000m, biz.Balance);
            Assert.Equal(205000m, biz.TotalInvestedAmount);
            Assert.Equal(0m, biz.PendingCapitalAdjustment);

            var finalWealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(280000m, finalWealth.NetWorth);
        }

        [Fact]
        public async Task SellAsset_TransfersProceedsToFinancialAccount_SetsAssetBalanceToZero_PreservesHistory()
        {
            var userId = "user_sell";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Balance = 20000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 300000m };
            _accountsDb.AddRange(new[] { bank, car });

            await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 320000m, // Sold for 320k
                FinancialAccountId = bank.Id
            });

            Assert.Equal(340000m, bank.Balance); // 20k + 320k
            Assert.Equal(0m, car.Balance);
            Assert.Equal("sold", car.Status);
            Assert.Equal(320000m, car.SoldPrice);
            Assert.NotNull(car.ArchivedAt);
            Assert.False(car.IsDeleted);

            // Wallet transaction marked with asset_sale tag
            var saleTx = _walletTxsDb.FirstOrDefault(t => t.Tags != null && t.Tags.Contains("asset_sale"));
            Assert.NotNull(saleTx);
            Assert.Equal(320000m, saleTx.Amount);
        }

        [Fact]
        public async Task DeleteAsset_Option1_TransfersValueToDefaultWallet_ThenDeletes()
        {
            var userId = "user_del1";
            var mainAcc = new Account { Id = 1, UserId = userId, Name = "Main", Type = "cash", Balance = 10000m, IsMain = true };
            var apt = new Account { Id = 2, UserId = userId, Name = "Apartment", Type = "investment", PropertyCategory = "apartment", Balance = 700000m };
            _accountsDb.AddRange(new[] { mainAcc, apt });

            var res = await _sut.DeleteAssetWithOptionAsync(apt.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault"
            });

            Assert.True(res);
            Assert.False(apt.IsDeleted);
            Assert.Equal("sold", apt.Status);
            Assert.Equal(700000m, apt.SoldPrice);
            Assert.NotNull(apt.ArchivedAt);
            Assert.Equal(0m, apt.Balance);
            // Main account received the 700,000 value once
            Assert.Equal(710000m, mainAcc.Balance);

            var liqTx = _walletTxsDb.FirstOrDefault(t => t.Tags != null && t.Tags.Contains("asset_liquidation"));
            Assert.NotNull(liqTx);
            Assert.Equal(700000m, liqTx.Amount);

            var sellAssetTx = _assetTxsDb.FirstOrDefault(t => t.AccountId == apt.Id && t.Type == "Sell");
            Assert.NotNull(sellAssetTx);
            Assert.Equal(liqTx.Id, sellAssetTx.LinkedWalletTransactionId);
        }

        [Fact]
        public async Task DeleteAsset_Option2_WriteOff_DeletesWithoutAddingMoneyToAnyAccount()
        {
            var userId = "user_del2";
            var mainAcc = new Account { Id = 1, UserId = userId, Name = "Main", Type = "cash", Balance = 10000m, IsMain = true };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 250000m };
            _accountsDb.AddRange(new[] { mainAcc, car });

            var res = await _sut.DeleteAssetWithOptionAsync(car.Id, userId, new DeleteAssetRequestDto
            {
                Option = "writeOff"
            });

            Assert.True(res);
            Assert.True(car.IsDeleted);
            Assert.Equal(0m, car.Balance);
            // Main account balance remains unchanged
            Assert.Equal(10000m, mainAcc.Balance);
        }

        [Fact]
        public async Task DeleteAsset_InvalidOption_ThrowsArgumentException_DoesNotDelete()
        {
            var userId = "user_invalid_opt";
            var apt = new Account { Id = 10, UserId = userId, Name = "Apt", Type = "investment", PropertyCategory = "apartment", Balance = 500000m };
            _accountsDb.Add(apt);

            // Null option
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.DeleteAssetWithOptionAsync(apt.Id, userId, new DeleteAssetRequestDto
            {
                Option = null!
            }));

            // Empty / whitespace option
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.DeleteAssetWithOptionAsync(apt.Id, userId, new DeleteAssetRequestDto
            {
                Option = "   "
            }));

            // Unknown option (e.g. "deleteOnly")
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.DeleteAssetWithOptionAsync(apt.Id, userId, new DeleteAssetRequestDto
            {
                Option = "deleteOnly"
            }));

            // Verify account was NOT deleted and balance is intact
            Assert.False(apt.IsDeleted);
            Assert.Equal(500000m, apt.Balance);
            Assert.Empty(_walletTxsDb);
        }

        [Fact]
        public async Task DeleteAsset_TargetFinancialAccountIdNotFound_ThrowsArgumentException_DoesNotFallBack()
        {
            var userId = "user_target_missing";
            var defaultMain = new Account { Id = 1, UserId = userId, Name = "Default Main", Type = "cash", Balance = 20000m, IsMain = true };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 350000m };
            _accountsDb.AddRange(new[] { defaultMain, car });

            // Send non-existent TargetFinancialAccountId (e.g. 9999)
            var ex = await Assert.ThrowsAsync<ArgumentException>(() => _sut.DeleteAssetWithOptionAsync(car.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault",
                TargetFinancialAccountId = 9999
            }));

            Assert.Contains("9999", ex.Message);

            // Verify asset is NOT deleted and balance is intact
            Assert.False(car.IsDeleted);
            Assert.Equal(350000m, car.Balance);

            // Verify default main account balance was NOT modified (did not fall back silently)
            Assert.Equal(20000m, defaultMain.Balance);
            Assert.Empty(_walletTxsDb);
        }

        [Fact]
        public async Task DeleteAsset_TransferToDefault_NoValidFinancialAccount_ThrowsInvalidOperationException_RollsBackAll()
        {
            var userId = "user_no_fin_acc";
            // User ONLY has an asset and a gold account (no liquid financial accounts)
            var gold = new Account { Id = 1, UserId = userId, Name = "Gold", Type = "gold", Balance = 100000m };
            var business = new Account { Id = 2, UserId = userId, Name = "Business", Type = "investment", PropertyCategory = "business", Balance = 400000m };
            _accountsDb.AddRange(new[] { gold, business });

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(business.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault"
            }));

            Assert.Contains("No eligible default financial wallet found", ex.Message);

            // Verify business asset remains intact
            Assert.False(business.IsDeleted);
            Assert.Equal(400000m, business.Balance);
            Assert.Empty(_walletTxsDb);
        }

        [Fact]
        public async Task AtomicTransaction_RollsBackAllChanges_WhenFailureOccursMidway()
        {
            var userId = "user_atomic";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 100000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 300000m };
            _accountsDb.AddRange(new[] { bank, car });

            // Simulate database error when saving asset transaction midway
            _assetTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<AccountAssetTransaction>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new InvalidOperationException("Simulated DB failure while saving asset tx"));

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 5000m,
                FinancialAccountId = bank.Id
            }));

            // Verify financial account was rolled back to exactly 100,000 EGP
            Assert.Equal(100000m, bank.Balance);
            // Verify no wallet transaction was persisted
            Assert.Empty(_walletTxsDb.Where(w => w.AccountId == bank.Id));
            // Verify no asset transaction was persisted
            Assert.Empty(_assetTxsDb.Where(a => a.AccountId == car.Id));
        }

        [Fact]
        public async Task Withdraw_ExceedingAvailableBalance_ThrowsInvalidOperationException_AndDoesNotCreateMoney()
        {
            var userId = "user_no_money_creation";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 10000m };
            var fund = new Account { Id = 2, UserId = userId, Name = "Cash Fund", Type = "investment", PropertyCategory = "fund", Currency = "EGP", Balance = 10000m };
            _accountsDb.AddRange(new[] { bank, fund });

            // Attempt to withdraw 50,000 when only 10,000 is available
            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = 50000m,
                FinancialAccountId = bank.Id
            }));

            Assert.Contains("cannot exceed available asset balance", ex.Message);
            // Neither account changed
            Assert.Equal(10000m, fund.Balance);
            Assert.Equal(10000m, bank.Balance);
            Assert.Empty(_walletTxsDb);
            Assert.Empty(_assetTxsDb);
        }

        [Fact]
        public async Task Withdraw_ZeroOrNegativeAmount_ThrowsArgumentException()
        {
            var userId = "user_invalid_amount";
            var fund = new Account { Id = 2, UserId = userId, Name = "Fund", Type = "investment", PropertyCategory = "fund", Currency = "EGP", Balance = 10000m };
            _accountsDb.Add(fund);

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = 0m
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = -500m
            }));
        }

        [Fact]
        public async Task FinancialAccount_MustBeLiquidFinancialAccount_NotAnotherAssetOrGold()
        {
            var userId = "user_invalid_fin_acc";
            var gold = new Account { Id = 1, UserId = userId, Name = "Gold Card", Type = "gold", Currency = "EGP", Balance = 50000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 200000m };
            _accountsDb.AddRange(new[] { gold, car });

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 1000m,
                FinancialAccountId = gold.Id
            }));

            Assert.Contains("must be a liquid financial account", ex.Message);
        }

        [Fact]
        public async Task AccountTypeProtection_RejectsAssetOperations_OnRegularBankAccount()
        {
            var userId = "user_protect";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 50000m };
            _accountsDb.Add(bank);

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(bank.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 60000m
            }));

            Assert.Contains("not an asset or investment account", ex.Message);
        }

        [Fact]
        public async Task AccountTypeProtection_RejectsUnknownTransactionType()
        {
            var userId = "user_unknown_type";
            var car = new Account { Id = 1, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 200000m };
            _accountsDb.Add(car);

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "UnknownFakeType",
                Amount = 1000m
            }));
        }

        [Fact]
        public async Task CategoryValidation_RejectsIncompatibleTypes_ForFundAndCar()
        {
            var userId = "user_cat_val";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 50000m };
            var fund = new Account { Id = 2, UserId = userId, Name = "Fund", Type = "investment", PropertyCategory = "fund", Currency = "EGP", Balance = 50000m };
            var car = new Account { Id = 3, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 200000m };
            _accountsDb.AddRange(new[] { bank, fund, car });

            // 1. Income on Fund -> rejected
            var exFund = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 1000m,
                FinancialAccountId = bank.Id
            }));
            Assert.Contains("not supported for Money Market Funds", exFund.Message);

            // 2. TopUp on Car -> normalized to AddCapital (updates TotalInvestedAmount, bank, and car Balance directly)
            var carTopUp = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "TopUp",
                Amount = 5000m,
                FinancialAccountId = bank.Id
            });
            Assert.Equal("AddCapital", carTopUp.Type);
            Assert.Equal(45000m, bank.Balance);
            Assert.Equal(205000m, car.Balance);
            Assert.Equal(5000m, car.TotalInvestedAmount);
        }

        [Fact]
        public async Task DeleteValuation_RebuildsState_FromRemainingTransactions_PreservingNewerValuation()
        {
            var userId = "user_val_seq";
            var car = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 50000m,
                PurchasePrice = 50000m,
                CreatedAt = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc)
            };
            _accountsDb.Add(car);

            // 1. Valuation 1: 100,000 on Jan 10
            var v1 = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 100000m,
                TransactionDate = new DateTime(2026, 1, 10, 0, 0, 0, DateTimeKind.Utc)
            });
            Assert.Equal(100000m, car.Balance);

            // 2. Valuation 2: 120,000 on Jan 20
            var v2 = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 120000m,
                TransactionDate = new DateTime(2026, 1, 20, 0, 0, 0, DateTimeKind.Utc)
            });
            Assert.Equal(120000m, car.Balance);

            // 3. Delete Valuation 1 (the older one)
            var deleted = await _sut.DeleteAssetTransactionAsync(car.Id, v1.Id, userId);
            Assert.True(deleted);

            // The asset balance MUST remain 120,000 (Valuation 2 preserved)!
            Assert.Equal(120000m, car.Balance);
            Assert.Equal(new DateTime(2026, 1, 20, 0, 0, 0, DateTimeKind.Utc), car.LastValuationDate);
        }

        [Fact]
        public async Task DeleteSale_RestoresAssetValuationBeforeSale_NotSalePrice()
        {
            var userId = "user_sell_del";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 20000m };
            var car = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 100000m,
                PurchasePrice = 100000m
            };
            _accountsDb.AddRange(new[] { bank, car });

            // Sell car for 160,000 (sale price differs from asset value)
            var sellTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 160000m,
                FinancialAccountId = bank.Id
            });

            Assert.Equal(180000m, bank.Balance);
            Assert.Equal(0m, car.Balance);
            Assert.Equal("sold", car.Status);

            // Now delete the sale
            var deleted = await _sut.DeleteAssetTransactionAsync(car.Id, sellTx.Id, userId);
            Assert.True(deleted);

            // Bank balance refunded: 180,000 - 160,000 = 20,000
            Assert.Equal(20000m, bank.Balance);
            // Asset balance restored to 100,000 (its valuation before sale, NOT 160,000!)
            Assert.Equal(100000m, car.Balance);
            Assert.Equal("active", car.Status);
            Assert.Null(car.SoldPrice);
            Assert.Null(car.SoldDate);
            Assert.Null(car.ArchivedAt);
        }

        [Fact]
        public async Task DeleteTopUp_And_Withdraw_RecomputesStateCorrectly_WithSubsequentValuation()
        {
            var userId = "user_fund_recompute";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 50000m };
            var fund = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "MMF",
                Type = "investment",
                PropertyCategory = "fund",
                Currency = "EGP",
                Balance = 100000m,
                PurchasePrice = 100000m,
                TotalInvestedAmount = 100000m,
                CreatedAt = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc)
            };
            _accountsDb.AddRange(new[] { bank, fund });

            // Valuation on Jan 10: 100,000
            await _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 100000m,
                TransactionDate = new DateTime(2026, 1, 10, 0, 0, 0, DateTimeKind.Utc)
            });

            // TopUp on Jan 15: 20,000
            var topUpTx = await _sut.AddAssetTransactionAsync(fund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "TopUp",
                Amount = 20000m,
                FinancialAccountId = bank.Id,
                TransactionDate = new DateTime(2026, 1, 15, 0, 0, 0, DateTimeKind.Utc)
            });

            Assert.Equal(120000m, fund.Balance);
            Assert.Equal(30000m, bank.Balance);

            // Delete TopUp
            await _sut.DeleteAssetTransactionAsync(fund.Id, topUpTx.Id, userId);

            // Fund balance returns to 100,000, bank refunded to 50,000
            Assert.Equal(100000m, fund.Balance);
            Assert.Equal(50000m, bank.Balance);
        }

        [Fact]
        public async Task CurrencyConversion_InitialPurchase_WithExchangeRate_DebitsCorrectAmount()
        {
            var userId = "user_fx_create";
            var egpBank = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 200000m };
            _accountsDb.Add(egpBank);

            // Create USD Fund of $1,000, funded from EGP bank with explicit rate 50.0
            var created = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "USD Offshore Fund",
                Type = "investment",
                PropertyCategory = "fund",
                AnnualYieldRate = 20m,
                Currency = "USD",
                Balance = 1000m,
                PurchasePrice = 1000m,
                InitialFinancialAccountId = egpBank.Id,
                ExchangeRate = 50.0m
            });

            Assert.Equal(1000m, created.Balance);
            // Bank debited 1,000 * 50.0 = 50,000 EGP (200k - 50k = 150k)
            Assert.Equal(150000m, egpBank.Balance);

            // Verify AccountAssetTransaction recorded exchange rate and financial amount
            var buyTx = _assetTxsDb.FirstOrDefault(t => t.AccountId == created.Id);
            Assert.NotNull(buyTx);
            Assert.Equal(50.0m, buyTx.ExchangeRate);
            Assert.Equal(50000m, buyTx.FinancialAccountAmount);
            Assert.Equal("USD", buyTx.Currency);
        }

        [Fact]
        public async Task CurrencyConversion_InitialPurchase_ThrowsWhenRateUnavailable()
        {
            var userId = "user_fx_fail";
            var eurBank = new Account { Id = 1, UserId = userId, Name = "EUR Bank", Type = "bank", Currency = "EUR", Balance = 10000m };
            _accountsDb.Add(eurBank);

            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EUR")).ReturnsAsync((decimal?)null);

            // Do not provide exchange rate, metals service fails -> MUST throw (never default to 1!)
            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "USD Asset",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 1000m,
                PurchasePrice = 1000m,
                InitialFinancialAccountId = eurBank.Id
            }));

            Assert.Contains("Could not determine exchange rate", ex.Message);
            Assert.Equal(10000m, eurBank.Balance); // Untouched
        }

        [Fact]
        public async Task CurrencyConversion_WithdrawAndDeletion_WithTwoCurrencies_ReversesAccurately()
        {
            var userId = "user_fx_withdraw";
            var egpBank = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 100000m };
            var usdFund = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "USD MMF",
                Type = "investment",
                PropertyCategory = "fund",
                Currency = "USD",
                Balance = 5000m,
                PurchasePrice = 5000m
            };
            _accountsDb.AddRange(new[] { egpBank, usdFund });

            // Withdraw $1,000 at rate 50.0 to EGP bank
            var tx = await _sut.AddAssetTransactionAsync(usdFund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = 1000m,
                FinancialAccountId = egpBank.Id,
                ExchangeRate = 50.0m
            });

            Assert.Equal(4000m, usdFund.Balance);
            Assert.Equal(150000m, egpBank.Balance); // 100k + 50k
            Assert.Equal(50.0m, tx.ExchangeRate);
            Assert.Equal(50000m, tx.FinancialAccountAmount);

            // Now delete the withdrawal: must reverse 50,000 EGP accurately without currency drift
            var deleted = await _sut.DeleteAssetTransactionAsync(usdFund.Id, tx.Id, userId);
            Assert.True(deleted);

            Assert.Equal(100000m, egpBank.Balance);
            Assert.Equal(5000m, usdFund.Balance);
        }

        [Fact]
        public async Task OperatingIncomeOrExpense_WithoutFinancialAccountId_ThrowsArgumentException()
        {
            var userId = "user_missing_wallet";
            var car = new Account { Id = 1, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 200000m };
            _accountsDb.Add(car);

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 1000m,
                FinancialAccountId = null
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Expense",
                Amount = 500m,
                FinancialAccountId = null
            }));

            Assert.Empty(_assetTxsDb);
            Assert.Empty(_walletTxsDb);
        }

        [Fact]
        public async Task DeleteAssetOperatingTransaction_RevertsWallet_AndKeepsAssetValueUntouched()
        {
            var userId = "user_del_asset_op";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Balance = 10000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 200000m };
            _accountsDb.AddRange(new[] { bank, car });

            var incTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 3000m,
                FinancialAccountId = bank.Id
            });
            Assert.Equal(13000m, bank.Balance);
            Assert.Equal(200000m, car.Balance);

            var deleted = await _sut.DeleteAssetTransactionAsync(car.Id, incTx.Id, userId);
            Assert.True(deleted);
            Assert.Equal(10000m, bank.Balance);
            Assert.Equal(200000m, car.Balance);
            Assert.True(_walletTxsDb.Single().IsDeleted);
        }

        [Fact]
        public async Task WalletServiceDeleteTransaction_SoftDeletesLinkedAssetOperatingTransaction()
        {
            var userId = "user_del_wallet_op";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Balance = 10000m };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Balance = 200000m };
            _accountsDb.AddRange(new[] { bank, car });

            var expTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Expense",
                Amount = 1200m,
                FinancialAccountId = bank.Id
            });
            Assert.Equal(8800m, bank.Balance);
            Assert.NotNull(expTx.LinkedWalletTransactionId);

            var walletService = new WalletService(
                _walletTxRepoMock.Object,
                new Mock<IRepository<Category>>().Object,
                _accountRepoMock.Object,
                new Mock<ILogger<WalletService>>().Object,
                _assetTxRepoMock.Object
            );

            var deleted = await walletService.DeleteTransactionAsync(expTx.LinkedWalletTransactionId!.Value, userId);
            Assert.True(deleted);
            Assert.Equal(10000m, bank.Balance);
            Assert.Equal(200000m, car.Balance);
            Assert.True(_assetTxsDb.Single().IsDeleted);
        }

        [Fact]
        public async Task CrossCurrencyOperatingIncomeAndExpense_UsesExplicitRate_SavesWalletAmount_AndReversesSavedAmountOnDelete()
        {
            var userId = "user_fx_op";
            var egpWallet = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 10000m };
            var usdApt = new Account { Id = 2, UserId = userId, Name = "USD Apt", Type = "investment", PropertyCategory = "apartment", Currency = "USD", Balance = 100000m };
            _accountsDb.AddRange(new[] { egpWallet, usdApt });

            // 1. Income: 100 USD at custom rate 55 -> +5,500 EGP in wallet, asset stays 100,000 USD
            var incTx = await _sut.AddAssetTransactionAsync(usdApt.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 100m,
                FinancialAccountId = egpWallet.Id,
                ExchangeRate = 55m,
                Title = "USD Rent"
            });

            Assert.Equal(100m, incTx.Amount);
            Assert.Equal(55m, incTx.ExchangeRate);
            Assert.Equal(5500m, incTx.FinancialAccountAmount);
            Assert.Equal(15500m, egpWallet.Balance);
            Assert.Equal(100000m, usdApt.Balance);

            // 2. Expense: 20 USD at custom rate 50 -> -1,000 EGP in wallet, asset stays 100,000 USD
            var expTx = await _sut.AddAssetTransactionAsync(usdApt.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Expense",
                Amount = 20m,
                FinancialAccountId = egpWallet.Id,
                ExchangeRate = 50m,
                Title = "USD Maintenance"
            });

            Assert.Equal(20m, expTx.Amount);
            Assert.Equal(50m, expTx.ExchangeRate);
            Assert.Equal(1000m, expTx.FinancialAccountAmount);
            Assert.Equal(14500m, egpWallet.Balance);
            Assert.Equal(100000m, usdApt.Balance);

            // Even if live FX rate changes to 60 today, deleting Income reverses the SAVED 5,500 EGP!
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(60m);

            var deletedInc = await _sut.DeleteAssetTransactionAsync(usdApt.Id, incTx.Id, userId);
            Assert.True(deletedInc);
            Assert.Equal(9000m, egpWallet.Balance); // 14,500 - 5,500
            Assert.Equal(100000m, usdApt.Balance);

            var deletedExp = await _sut.DeleteAssetTransactionAsync(usdApt.Id, expTx.Id, userId);
            Assert.True(deletedExp);
            Assert.Equal(10000m, egpWallet.Balance); // 9,000 + 1,000
            Assert.Equal(100000m, usdApt.Balance);
        }

        [Fact]
        public async Task SellAsset_DifferentFromLastValuation_UsesPurchasePriceForRealizedPnL_AndExcludesFromActiveAndWealth()
        {
            var userId = "user_sell_pnl";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 10000m, IsMain = true };
            var car = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "BMW",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 500000m, // latest estimated valuation
                PurchasePrice = 400000m,
                HasExplicitPurchasePrice = true
            };
            _accountsDb.AddRange(new[] { bank, car });

            var soldAt = new DateTime(2026, 11, 20, 12, 0, 0, DateTimeKind.Utc);
            await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 460000m, // different from 500k valuation!
                FinancialAccountId = bank.Id,
                TransactionDate = soldAt
            });

            // Excluded from active accounts and wealth summary
            var activeAccounts = await _sut.GetAccountsAsync(userId, includeArchived: false);
            Assert.DoesNotContain(activeAccounts, a => a.Id == car.Id);

            var allWithArchived = await _sut.GetAccountsAsync(userId, includeArchived: true);
            var archivedCar = allWithArchived.FirstOrDefault(a => a.Id == car.Id);
            Assert.NotNull(archivedCar);
            Assert.Equal("sold", archivedCar.Status);
            Assert.Equal(460000m, archivedCar.SoldPrice);

            var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(470000m, wealth.TotalLiquidBalance);
            Assert.Equal(0m, wealth.TotalAssetsValue);

            // Realized P&L is vs PurchasePrice (460k - 400k = +60k), NOT vs valuation (500k)
            var details = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.NotNull(details);
            Assert.True(details.HasReliableCostBasis);
            Assert.Equal(60000m, details.RealizedProfitLoss);
            Assert.Equal(460000m, details.SoldPrice);
            Assert.Equal(soldAt, details.SoldDate);
        }

        [Fact]
        public async Task SellAsset_WithoutPurchasePrice_MarksCostBasisUnreliable_NoMisleadingPnL()
        {
            var userId = "user_no_cost_basis";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 5000m, IsMain = true };
            var item = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Watch",
                Type = "investment",
                PropertyCategory = "other",
                Currency = "EGP",
                Balance = 50000m,
                InitialBalance = 0m,
                PurchasePrice = null
            };
            _accountsDb.AddRange(new[] { bank, item });

            await _sut.AddAssetTransactionAsync(item.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 55000m,
                FinancialAccountId = bank.Id
            });

            var details = await _sut.GetAssetAccountDetailsAsync(item.Id, userId);
            Assert.NotNull(details);
            Assert.False(details.HasReliableCostBasis);
            Assert.Null(details.RealizedProfitLoss);
        }

        [Fact]
        public async Task SellAsset_BlocksDoubleSell_PartialSell_AndAddingTxAfterArchived()
        {
            var userId = "user_sell_guards";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 5000m, IsMain = true };
            var biz = new Account { Id = 2, UserId = userId, Name = "Shop", Type = "investment", PropertyCategory = "business", Currency = "EGP", Balance = 200000m, PurchasePrice = 150000m };
            _accountsDb.AddRange(new[] { bank, biz });

            // Partial sale rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 50000m,
                FinancialAccountId = bank.Id,
                IsPartialSale = true
            }));
            Assert.Equal("active", biz.Status);
            Assert.Equal(200000m, biz.Balance);

            // Full sale succeeds
            await _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 220000m,
                FinancialAccountId = bank.Id
            });

            // Double sell blocked
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 100000m,
                FinancialAccountId = bank.Id
            }));

            // Adding any transaction to archived/sold asset blocked
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 1000m,
                FinancialAccountId = bank.Id
            }));

            // Re-running DeleteAssetWithOption also blocked
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(biz.Id, userId, new DeleteAssetRequestDto
            {
                Option = "writeOff"
            }));
        }

        [Fact]
        public async Task DeleteAsset_TransferToDefault_FailsWhenZeroValue_OrNonMainFallbackOnly_OrMissingFxRate()
        {
            var userId = "user_del_guards";
            var secondaryWallet = new Account { Id = 1, UserId = userId, Name = "Secondary Cash", Type = "cash", Currency = "EGP", Balance = 1000m, IsMain = false };
            var zeroCar = new Account { Id = 2, UserId = userId, Name = "Zero Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 0m };
            var usdCar = new Account { Id = 3, UserId = userId, Name = "USD Car", Type = "investment", PropertyCategory = "car", Currency = "USD", Balance = 10000m };
            _accountsDb.AddRange(new[] { secondaryWallet, zeroCar, usdCar });

            // Zero value blocked
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(zeroCar.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault"
            }));
            Assert.Equal("active", zeroCar.Status);

            // Non-main wallet is NOT silently chosen when no IsMain exists!
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(usdCar.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault"
            }));
            Assert.Equal("active", usdCar.Status);
            Assert.Equal(1000m, secondaryWallet.Balance);

            // Now add a real IsMain EGP wallet, but make FX unavailable -> still fails and rolls back
            var mainWallet = new Account { Id = 4, UserId = userId, Name = "Main EGP", Type = "bank", Currency = "EGP", Balance = 5000m, IsMain = true };
            _accountsDb.Add(mainWallet);
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync((decimal?)null);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(usdCar.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault"
            }));
            Assert.Equal("active", usdCar.Status);
            Assert.Equal(10000m, usdCar.Balance);
            Assert.Equal(5000m, mainWallet.Balance);
            Assert.Empty(_walletTxsDb);
        }

        [Fact]
        public async Task DeleteAsset_Option2_WriteOff_ArchivesRemovedWhenHasHistory()
        {
            var userId = "user_writeoff_history";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 5000m, IsMain = true };
            var car = new Account { Id = 2, UserId = userId, Name = "Old Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 120000m };
            _accountsDb.AddRange(new[] { bank, car });

            await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 130000m
            });

            var res = await _sut.DeleteAssetWithOptionAsync(car.Id, userId, new DeleteAssetRequestDto
            {
                Option = "writeOff"
            });

            Assert.True(res);
            Assert.False(car.IsDeleted);
            Assert.Equal("removed", car.Status);
            Assert.NotNull(car.ArchivedAt);
            Assert.Equal(0m, car.Balance);
            Assert.Equal(5000m, bank.Balance);
        }

        [Fact]
        public async Task UndoCrossCurrencySale_ReversesExactSavedProceedsAmount_AndRestoresStatusAndValue()
        {
            var userId = "user_undo_fx_sale";
            var egpWallet = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 10000m, IsMain = true };
            var usdCar = new Account { Id = 2, UserId = userId, Name = "USD Car", Type = "investment", PropertyCategory = "car", Currency = "USD", Balance = 20000m, PurchasePrice = 18000m };
            _accountsDb.AddRange(new[] { egpWallet, usdCar });

            var sellTx = await _sut.AddAssetTransactionAsync(usdCar.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 21000m,
                FinancialAccountId = egpWallet.Id,
                ExchangeRate = 50m // 21,000 * 50 = 1,050,000 EGP
            });

            Assert.Equal(1060000m, egpWallet.Balance);
            Assert.Equal("sold", usdCar.Status);
            Assert.Equal(0m, usdCar.Balance);

            // Change FX rate to 60 — undo MUST reverse exact 1,050,000 EGP
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(60m);

            var undone = await _sut.DeleteAssetTransactionAsync(usdCar.Id, sellTx.Id, userId);
            Assert.True(undone);
            Assert.Equal(10000m, egpWallet.Balance);
            Assert.Equal("active", usdCar.Status);
            Assert.Null(usdCar.SoldPrice);
            Assert.Null(usdCar.SoldDate);
            Assert.Null(usdCar.ArchivedAt);
            Assert.Equal(20000m, usdCar.Balance);
        }

        [Fact]
        public async Task AtomicRollback_OnMidwayFailure_DuringTransferToDefault_LeavesAllUntouched()
        {
            var userId = "user_atomic_liq";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 10000m, IsMain = true };
            var car = new Account { Id = 2, UserId = userId, Name = "Car", Type = "investment", PropertyCategory = "car", Currency = "EGP", Balance = 250000m };
            _accountsDb.AddRange(new[] { bank, car });

            _assetTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<AccountAssetTransaction>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new InvalidOperationException("Simulated DB failure"));

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(car.Id, userId, new DeleteAssetRequestDto
            {
                Option = "transferToDefault"
            }));

            Assert.Equal(10000m, bank.Balance);
            Assert.Equal(250000m, car.Balance);
            Assert.Equal("active", car.Status);
            Assert.Null(car.ArchivedAt);
            Assert.False(car.IsDeleted);
        }

        [Fact]
        public async Task CreateAssetWithoutPurchasePrice_DoesNotCopyBalanceToPurchasePrice_AndMarksCostBasisUnreliable()
        {
            var userId = "user_no_copy_purchase";
            var created = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Estimated Apartment",
                Type = "investment",
                PropertyCategory = "apartment",
                Currency = "EGP",
                Balance = 2000000m,
                PurchasePrice = null
            });

            Assert.Null(created.PurchasePrice);
            Assert.False(created.HasExplicitPurchasePrice);

            var details = await _sut.GetAssetAccountDetailsAsync(created.Id, userId);
            Assert.NotNull(details);
            Assert.Null(details.PurchasePrice);
            Assert.False(details.HasReliableCostBasis);
        }

        [Fact]
        public async Task LegacyAssetWithCopiedPurchasePriceEqualToInitialBalance_IsTreatedAsUnreliable()
        {
            var userId = "user_legacy_copied";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 1000m, IsMain = true };
            var legacyCar = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Legacy Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 400000m,
                InitialBalance = 400000m,
                PurchasePrice = 400000m,
                HasExplicitPurchasePrice = false
            };
            _accountsDb.AddRange(new[] { bank, legacyCar });

            await _sut.AddAssetTransactionAsync(legacyCar.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 450000m,
                FinancialAccountId = bank.Id
            });

            var details = await _sut.GetAssetAccountDetailsAsync(legacyCar.Id, userId);
            Assert.NotNull(details);
            Assert.False(details.HasReliableCostBasis);
            Assert.Null(details.RealizedProfitLoss);
        }

        [Fact]
        public async Task DeleteAssetWithOption_ExpectedValueOrRateMismatch_ThrowsWithoutMutating()
        {
            var userId = "user_drift_guard";
            var mainWallet = new Account { Id = 1, UserId = userId, Name = "Main EGP", Type = "cash", Currency = "EGP", Balance = 1000m, IsMain = true };
            var usdCar = new Account { Id = 2, UserId = userId, Name = "USD Car", Type = "investment", PropertyCategory = "car", Currency = "USD", Balance = 10000m };
            _accountsDb.AddRange(new[] { mainWallet, usdCar });
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(50m);

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(
                usdCar.Id,
                userId,
                new DeleteAssetRequestDto
                {
                    Option = "transferToDefault",
                    ExchangeRate = 50m,
                    ExpectedAssetValue = 9500m,
                    ExpectedExchangeRate = 50m
                }));

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetWithOptionAsync(
                usdCar.Id,
                userId,
                new DeleteAssetRequestDto
                {
                    Option = "transferToDefault",
                    ExchangeRate = 45m,
                    ExpectedAssetValue = 10000m,
                    ExpectedExchangeRate = 45m
                }));

            Assert.Equal("active", usdCar.Status);
            Assert.Equal(10000m, usdCar.Balance);
            Assert.Equal(1000m, mainWallet.Balance);
        }

        [Fact]
        public async Task WalletService_DeleteAssetSaleTransaction_ReversesExactProceedsAndRestoresAsset()
        {
            var userId = "user_wallet_undo_sale";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 5000m, IsMain = true };
            var usdCar = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "USD Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 10000m
            };
            _accountsDb.AddRange(new[] { bank, usdCar });

            await _sut.AddAssetTransactionAsync(usdCar.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 12000m,
                ExchangeRate = 50m,
                FinancialAccountId = bank.Id
            });

            Assert.Equal("sold", usdCar.Status);
            Assert.Equal(0m, usdCar.Balance);
            Assert.Equal(605000m, bank.Balance);

            var walletTx = _walletTxsDb.Single();

            var walletServiceWithoutAssetRepo = new WalletService(
                _walletTxRepoMock.Object,
                new Mock<IRepository<Category>>().Object,
                _accountRepoMock.Object,
                new Mock<ILogger<WalletService>>().Object,
                assetTxRepo: null);

            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                walletServiceWithoutAssetRepo.DeleteTransactionAsync(walletTx.Id, userId));
            Assert.Equal("sold", usdCar.Status);
            Assert.Equal(605000m, bank.Balance);

            var walletService = new WalletService(
                _walletTxRepoMock.Object,
                new Mock<IRepository<Category>>().Object,
                _accountRepoMock.Object,
                new Mock<ILogger<WalletService>>().Object,
                _assetTxRepoMock.Object);

            var deleted = await walletService.DeleteTransactionAsync(walletTx.Id, userId);
            Assert.True(deleted);
            Assert.True(walletTx.IsDeleted);
            Assert.True(_assetTxsDb.Single().IsDeleted);
            Assert.Equal("active", usdCar.Status);
            Assert.Equal(10000m, usdCar.Balance);
            Assert.Null(usdCar.SoldDate);
            Assert.Null(usdCar.SoldPrice);
            Assert.Equal(5000m, bank.Balance);
        }

        [Fact]
        public async Task CreateAsset_PaidFromSameCurrencyWallet_DeductsPurchasePriceAndLinksNonConsumerTransactions()
        {
            var userId = "user_create_same_curr";
            var bank = new Account { Id = 1, UserId = userId, Name = "Main Bank", Type = "bank", Currency = "EGP", Balance = 500000m, IsMain = true };
            _accountsDb.Add(bank);

            var created = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Sedan Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 450000m, // current market estimate
                PurchasePrice = 400000m, // actual paid
                InitialFinancialAccountId = bank.Id
            });

            Assert.Equal(450000m, created.Balance);
            Assert.Equal(400000m, created.PurchasePrice);
            Assert.True(created.HasExplicitPurchasePrice);
            Assert.Equal(100000m, bank.Balance); // 500k - 400k (purchasePrice, NOT 450k balance!)

            var wTx = Assert.Single(_walletTxsDb);
            Assert.Equal("Withdrawal", wTx.Type);
            Assert.Equal(400000m, wTx.Amount);
            Assert.Contains("asset_purchase", wTx.Tags);

            var aTx = Assert.Single(_assetTxsDb);
            Assert.Equal("Buy", aTx.Type);
            Assert.Equal(400000m, aTx.Amount);
            Assert.Equal(wTx.Id, aTx.LinkedWalletTransactionId);

            var details = await _sut.GetAssetAccountDetailsAsync(created.Id, userId);
            Assert.NotNull(details);
            Assert.True(details.HasReliableCostBasis);
            Assert.Equal(50000m, details.ValueDifference);
        }

        [Fact]
        public async Task CreateAsset_PaidFromDifferentCurrencyWallet_ConvertsAndDeductsAtFxRate()
        {
            var userId = "user_create_diff_curr";
            var egpBank = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 1000000m, IsMain = true };
            _accountsDb.Add(egpBank);
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(50m);

            var created = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "US Fund",
                Type = "investment",
                PropertyCategory = "fund",
                AnnualYieldRate = 20m,
                Currency = "USD",
                Balance = 10000m,
                PurchasePrice = 10000m,
                InitialFinancialAccountId = egpBank.Id
            });

            Assert.Equal(500000m, egpBank.Balance); // 1,000,000 - (10,000 * 50)
            var wTx = Assert.Single(_walletTxsDb);
            Assert.Equal(500000m, wTx.Amount);
            Assert.Equal("EGP", wTx.Currency);

            var aTx = Assert.Single(_assetTxsDb);
            Assert.Equal("TopUp", aTx.Type);
            Assert.Equal(50m, aTx.ExchangeRate);
            Assert.Equal(500000m, aTx.FinancialAccountAmount);
            Assert.True(created.HasExplicitPurchasePrice);
        }

        [Fact]
        public async Task CreateAsset_NotFromAccount_WithAndWithoutCost_UsesOpeningValuationNotBuy()
        {
            var userId = "user_external_owned";
            var bank = new Account { Id = 1, UserId = userId, Name = "Main Bank", Type = "bank", Currency = "EGP", Balance = 50000m, IsMain = true };
            _accountsDb.Add(bank);

            // 1. Owned previously WITH known purchase price
            var knownCostApt = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Owned Apt Known Cost",
                Type = "investment",
                PropertyCategory = "apartment",
                Currency = "EGP",
                Balance = 2500000m,
                PurchasePrice = 1800000m,
                InitialFinancialAccountId = null
            });

            Assert.Equal(50000m, bank.Balance);
            Assert.Empty(_walletTxsDb);
            var tx1 = Assert.Single(_assetTxsDb, t => t.AccountId == knownCostApt.Id);
            Assert.Equal("Valuation", tx1.Type);
            Assert.Equal("تقييم افتتاحي", tx1.Title);
            var details1 = await _sut.GetAssetAccountDetailsAsync(knownCostApt.Id, userId);
            Assert.True(details1!.HasReliableCostBasis);
            Assert.Equal(1800000m, details1.PurchasePrice);

            // 2. Owned previously WITHOUT known purchase price
            var unknownCostCar = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Inherited Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 350000m,
                PurchasePrice = null,
                InitialFinancialAccountId = null
            });

            Assert.Empty(_walletTxsDb);
            var tx2 = Assert.Single(_assetTxsDb, t => t.AccountId == unknownCostCar.Id);
            Assert.Equal("Valuation", tx2.Type);
            Assert.Equal("تقييم افتتاحي", tx2.Title);
            var details2 = await _sut.GetAssetAccountDetailsAsync(unknownCostCar.Id, userId);
            Assert.False(details2!.HasReliableCostBasis);
            Assert.Null(details2.PurchasePrice);
        }

        [Fact]
        public async Task CreateAsset_MissingPaidAmountOrMissingFxOrMidSaveFailure_ThrowsAndRollsBack()
        {
            var userId = "user_create_guards";
            var egpBank = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 200000m, IsMain = true };
            _accountsDb.Add(egpBank);

            // 1. Wallet selected without purchasePrice -> ArgumentException
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "No Paid Amount",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 100000m,
                PurchasePrice = null,
                InitialFinancialAccountId = egpBank.Id
            }));
            Assert.Equal(200000m, egpBank.Balance);
            Assert.Empty(_walletTxsDb);

            // 2. FX rate unavailable -> InvalidOperationException
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync((decimal?)null);
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "USD Car No FX",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 5000m,
                PurchasePrice = 5000m,
                InitialFinancialAccountId = egpBank.Id
            }));
            Assert.Equal(200000m, egpBank.Balance);
            Assert.Empty(_walletTxsDb);

            // 3. Failure mid-operation when saving initial asset tx -> transaction rolls back
            _assetTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<AccountAssetTransaction>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new InvalidOperationException("Simulated asset tx save error"));

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Rollback Business",
                Type = "investment",
                PropertyCategory = "business",
                Currency = "EGP",
                Balance = 100000m,
                PurchasePrice = 80000m,
                InitialFinancialAccountId = egpBank.Id
            }));
            _accountRepoMock.Verify(r => r.RollbackTransactionAsync(It.IsAny<CancellationToken>()), Times.Exactly(3));
        }

        [Fact]
        public async Task BusinessAndFund_InitialFundingNotDoubleCounted_AndRejectsWrongCurrencyPairRate()
        {
            var userId = "user_no_double_count";
            var egpBank = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 500000m, IsMain = true };
            _accountsDb.Add(egpBank);
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(50m);

            // 1. Business (same currency): worth 120k, paid 100k at creation, then +20k AddCapital -> TotalInvestedCapital == 120k (NOT 220k!)
            var biz = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Cafe",
                Type = "investment",
                PropertyCategory = "business",
                Currency = "EGP",
                Balance = 120000m,
                PurchasePrice = 100000m,
                InitialFinancialAccountId = egpBank.Id
            });

            var addCapTx = await _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 20000m,
                FinancialAccountId = egpBank.Id
            });

            var bizDetails = await _sut.GetAssetAccountDetailsAsync(biz.Id, userId);
            Assert.NotNull(bizDetails);
            Assert.Equal(120000m, bizDetails.TotalInvestedCapital);
            Assert.True(bizDetails.HasReliableCostBasis);

            // Delete subsequent 20k AddCapital -> TotalInvestedCapital returns cleanly to 100k
            await _sut.DeleteAssetTransactionAsync(biz.Id, addCapTx.Id, userId);
            var bizAfterUndo = await _sut.GetAssetAccountDetailsAsync(biz.Id, userId);
            Assert.Equal(100000m, bizAfterUndo!.TotalInvestedCapital);

            // 2. Fund (cross-currency USD -> EGP): paid 1,000 USD at creation, then +200 USD TopUp -> TotalInvestedCapital == 1,200 USD
            var usdFund = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "USD MMF",
                Type = "investment",
                PropertyCategory = "fund",
                AnnualYieldRate = 20m,
                Currency = "USD",
                Balance = 1200m,
                PurchasePrice = 1000m,
                ExchangeRate = 50m,
                InitialFinancialAccountId = egpBank.Id
            });

            await _sut.AddAssetTransactionAsync(usdFund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "TopUp",
                Amount = 200m,
                ExchangeRate = 50m,
                FinancialAccountId = egpBank.Id
            });

            var fundDetails = await _sut.GetAssetAccountDetailsAsync(usdFund.Id, userId);
            Assert.Equal(1200m, fundDetails!.TotalInvestedCapital);

            // Sell for 1,500 USD -> Realized P&L = 1,500 - 1,200 = +300 USD
            await _sut.AddAssetTransactionAsync(usdFund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Sell",
                Amount = 1500m,
                ExchangeRate = 50m,
                FinancialAccountId = egpBank.Id
            });
            var soldDetails = await _sut.GetAssetAccountDetailsAsync(usdFund.Id, userId);
            Assert.Equal(300m, soldDetails!.RealizedProfitLoss);

            // 3. Stale/mismatched FX rates rejected by backend
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Same Curr Wrong Rate",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 10000m,
                PurchasePrice = 10000m,
                ExchangeRate = 50m,
                InitialFinancialAccountId = egpBank.Id
            }));

            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Wrong Pair Rate",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 1000m,
                PurchasePrice = 1000m,
                ExchangeRate = 10m, // live rate is 50m
                InitialFinancialAccountId = egpBank.Id
            }));
        }

        [Fact]
        public async Task BusinessAndFund_DeleteSubsequentCapitalOrTopUp_DoesNotDoubleCountInitialFunding_AndBlocksDeletingInitialFunding()
        {
            var userId = "user_del_sub_tx";
            var egpBank = new Account { Id = 1, UserId = userId, Name = "EGP Bank", Type = "bank", Currency = "EGP", Balance = 500000m };
            _accountsDb.Add(egpBank);

            // 1. Same-currency Business: worth 120,000, paid 100,000 from EGP Bank
            var biz = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Coffee Shop",
                Type = "investment",
                PropertyCategory = "business",
                Currency = "EGP",
                Balance = 120000m,
                PurchasePrice = 100000m,
                InitialFinancialAccountId = egpBank.Id,
                ExchangeRate = 1.0m
            });
            Assert.Equal(400000m, egpBank.Balance);

            // Add subsequent AddCapital 20,000 -> Balance 140,000, TotalInvestedAmount 120,000, Bank 380,000
            var addCapTx = await _sut.AddAssetTransactionAsync(biz.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 20000m,
                FinancialAccountId = egpBank.Id,
                TransactionDate = DateTime.UtcNow.AddMinutes(5)
            });
            var bizEntity = _accountsDb.First(a => a.Id == biz.Id);
            Assert.Equal(140000m, bizEntity.Balance);
            Assert.Equal(120000m, bizEntity.TotalInvestedAmount);
            Assert.Equal(380000m, egpBank.Balance);

            // Delete subsequent AddCapital -> Market Balance remains 120,000,
            // TotalInvestedCapital = 100,000, Bank refunded to 400,000
            var deletedBizTx = await _sut.DeleteAssetTransactionAsync(biz.Id, addCapTx.Id, userId);
            Assert.True(deletedBizTx);
            Assert.Equal(120000m, bizEntity.Balance);
            Assert.Equal(100000m, bizEntity.TotalInvestedAmount);
            Assert.Equal(400000m, egpBank.Balance);
            var bizDetails = await _sut.GetAssetAccountDetailsAsync(biz.Id, userId);
            Assert.Equal(100000m, bizDetails!.TotalInvestedCapital);

            // Attempting to delete the initial funding tx directly must throw and leave balances intact
            var initBizTx = bizDetails.Transactions.First(t => t.IsInitialFunding);
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetTransactionAsync(biz.Id, initBizTx.Id, userId));
            Assert.Equal(120000m, bizEntity.Balance);
            Assert.Equal(100000m, bizEntity.TotalInvestedAmount);
            Assert.Equal(400000m, egpBank.Balance);

            // 2. Cross-currency Fund (USD) funded from EGP Bank (rate 50.0):
            // Paid 1,000 USD (50,000 EGP) -> Bank 350,000
            var usdFund = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "USD Money Market",
                Type = "investment",
                PropertyCategory = "fund",
                AnnualYieldRate = 20m,
                Currency = "USD",
                Balance = 1000m,
                PurchasePrice = 1000m,
                InitialFinancialAccountId = egpBank.Id,
                ExchangeRate = 50m
            });
            var usdFundEntity = _accountsDb.First(a => a.Id == usdFund.Id);
            Assert.Equal(350000m, egpBank.Balance);

            // Subsequent TopUp 200 USD (10,000 EGP) -> Fund 1,200 USD, Bank 340,000 EGP
            var topUpTx = await _sut.AddAssetTransactionAsync(usdFund.Id, userId, new CreateAssetTransactionDto
            {
                Type = "TopUp",
                Amount = 200m,
                ExchangeRate = 50m,
                FinancialAccountId = egpBank.Id,
                TransactionDate = DateTime.UtcNow.AddMinutes(10)
            });
            Assert.Equal(1200m, usdFundEntity.Balance);
            Assert.Equal(340000m, egpBank.Balance);

            // Delete subsequent TopUp -> Fund returns to 1,000 USD, Invested = 1,000 USD, Bank refunded to 350,000 EGP
            var deletedFundTx = await _sut.DeleteAssetTransactionAsync(usdFund.Id, topUpTx.Id, userId);
            Assert.True(deletedFundTx);
            Assert.Equal(1000m, usdFundEntity.Balance);
            Assert.Equal(1000m, usdFundEntity.TotalInvestedAmount);
            Assert.Equal(350000m, egpBank.Balance);
            var fundDetails = await _sut.GetAssetAccountDetailsAsync(usdFund.Id, userId);
            Assert.Equal(1000m, fundDetails!.TotalInvestedCapital);

            // Attempting to delete initial funding tx of fund must also throw
            var initFundTx = fundDetails.Transactions.First(t => t.IsInitialFunding);
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.DeleteAssetTransactionAsync(usdFund.Id, initFundTx.Id, userId));
            Assert.Equal(1000m, usdFundEntity.Balance);
            Assert.Equal(350000m, egpBank.Balance);
        }

        [Fact]
        public async Task LegacyBusinessAndFund_BeforeIsInitialFunding_MigrationBackfill_PreventsDoubleCountingAndProtectsSubsequentDelete()
        {
            var userId = "user_legacy_migration";
            var t0 = new DateTime(2025, 6, 1, 10, 0, 0, DateTimeKind.Utc);

            // Bank starts at 500,000; after 100k+20k (biz) and 100k+20k (fund) and 50k (unfunded biz addCap) = 210,000
            var bank = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "Legacy Bank",
                Type = "bank",
                Currency = "EGP",
                Balance = 210000m,
                InitialBalance = 500000m,
                CreatedAt = t0.AddDays(-10)
            };

            // 1. Legacy Business funded at creation (HasExplicitPurchasePrice=false, IsInitialFunding=false)
            var legacyBiz = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Legacy Business",
                Type = "investment",
                PropertyCategory = "business",
                Currency = "EGP",
                Balance = 120000m,
                InitialBalance = 100000m,
                PurchasePrice = 100000m,
                HasExplicitPurchasePrice = false,
                PurchaseDate = t0,
                TotalInvestedAmount = 120000m,
                CreatedAt = t0
            };

            // 2. Legacy Fund funded at creation (HasExplicitPurchasePrice=false, IsInitialFunding=false)
            var legacyFund = new Account
            {
                Id = 3,
                UserId = userId,
                Name = "Legacy MMF",
                Type = "investment",
                PropertyCategory = "fund",
                Currency = "EGP",
                Balance = 120000m,
                InitialBalance = 100000m,
                PurchasePrice = 100000m,
                HasExplicitPurchasePrice = false,
                PurchaseDate = t0,
                TotalInvestedAmount = 120000m,
                CreatedAt = t0
            };

            // 3. Legacy Car with estimated value copied into PurchasePrice (must stay HasExplicitPurchasePrice=false)
            var legacyEstCar = new Account
            {
                Id = 4,
                UserId = userId,
                Name = "Estimated Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 300000m,
                InitialBalance = 300000m,
                PurchasePrice = 300000m,
                HasExplicitPurchasePrice = false,
                CreatedAt = t0
            };

            // 4. Legacy Business owned beforehand (opening Valuation, no initial funding), then first AddCapital later
            var legacyOwnedBiz = new Account
            {
                Id = 5,
                UserId = userId,
                Name = "Owned Business",
                Type = "investment",
                PropertyCategory = "business",
                Currency = "EGP",
                Balance = 150000m,
                InitialBalance = 100000m,
                PurchasePrice = null,
                HasExplicitPurchasePrice = false,
                CreatedAt = t0
            };

            _accountsDb.AddRange(new[] { bank, legacyBiz, legacyFund, legacyEstCar, legacyOwnedBiz });

            var wtBizInit = new WalletTransaction { Id = 101, UserId = userId, AccountId = bank.Id, Type = "Withdrawal", Amount = 100000m, Currency = "EGP", Tags = $"asset_capital,asset_inject,asset_id:{legacyBiz.Id}", TransactionDate = t0, CreatedAt = t0 };
            var wtBizLater = new WalletTransaction { Id = 102, UserId = userId, AccountId = bank.Id, Type = "Withdrawal", Amount = 20000m, Currency = "EGP", Tags = $"asset_capital,asset_inject,asset_id:{legacyBiz.Id}", TransactionDate = t0.AddDays(1), CreatedAt = t0.AddDays(1) };
            var wtFundInit = new WalletTransaction { Id = 103, UserId = userId, AccountId = bank.Id, Type = "Withdrawal", Amount = 100000m, Currency = "EGP", Tags = $"asset_transfer,asset_topup,asset_id:{legacyFund.Id}", TransactionDate = t0, CreatedAt = t0 };
            var wtFundLater = new WalletTransaction { Id = 104, UserId = userId, AccountId = bank.Id, Type = "Withdrawal", Amount = 20000m, Currency = "EGP", Tags = $"asset_transfer,asset_topup,asset_id:{legacyFund.Id}", TransactionDate = t0.AddDays(1), CreatedAt = t0.AddDays(1) };
            var wtOwnedLater = new WalletTransaction { Id = 105, UserId = userId, AccountId = bank.Id, Type = "Withdrawal", Amount = 50000m, Currency = "EGP", Tags = $"asset_capital,asset_inject,asset_id:{legacyOwnedBiz.Id}", TransactionDate = t0.AddDays(2), CreatedAt = t0.AddDays(2) };
            _walletTxsDb.AddRange(new[] { wtBizInit, wtBizLater, wtFundInit, wtFundLater, wtOwnedLater });

            var txBizInit = new AccountAssetTransaction { Id = 201, AccountId = legacyBiz.Id, UserId = userId, Type = "AddCapital", Amount = 100000m, OldValue = null, Currency = "EGP", FinancialAccountId = bank.Id, LinkedWalletTransactionId = wtBizInit.Id, IsInitialFunding = false, TransactionDate = t0, CreatedAt = t0 };
            var txBizLater = new AccountAssetTransaction { Id = 202, AccountId = legacyBiz.Id, UserId = userId, Type = "AddCapital", Amount = 20000m, OldValue = 100000m, Currency = "EGP", FinancialAccountId = bank.Id, LinkedWalletTransactionId = wtBizLater.Id, IsInitialFunding = false, TransactionDate = t0.AddDays(1), CreatedAt = t0.AddDays(1) };
            var txFundInit = new AccountAssetTransaction { Id = 203, AccountId = legacyFund.Id, UserId = userId, Type = "TopUp", Amount = 100000m, OldValue = null, Currency = "EGP", FinancialAccountId = bank.Id, LinkedWalletTransactionId = wtFundInit.Id, IsInitialFunding = false, TransactionDate = t0, CreatedAt = t0 };
            var txFundLater = new AccountAssetTransaction { Id = 204, AccountId = legacyFund.Id, UserId = userId, Type = "TopUp", Amount = 20000m, OldValue = 100000m, Currency = "EGP", FinancialAccountId = bank.Id, LinkedWalletTransactionId = wtFundLater.Id, IsInitialFunding = false, TransactionDate = t0.AddDays(1), CreatedAt = t0.AddDays(1) };
            var txCarEst = new AccountAssetTransaction { Id = 205, AccountId = legacyEstCar.Id, UserId = userId, Type = "Valuation", Amount = 300000m, OldValue = null, Currency = "EGP", Notes = "أصل مملوك مسبقًا (قيمة تقديرية)", TransactionDate = t0, CreatedAt = t0 };
            var txOwnedVal = new AccountAssetTransaction { Id = 206, AccountId = legacyOwnedBiz.Id, UserId = userId, Type = "Valuation", Amount = 100000m, OldValue = null, Currency = "EGP", Notes = "أصل مملوك مسبقًا (قيمة تقديرية)", TransactionDate = t0, CreatedAt = t0 };
            var txOwnedLater = new AccountAssetTransaction { Id = 207, AccountId = legacyOwnedBiz.Id, UserId = userId, Type = "AddCapital", Amount = 50000m, OldValue = 100000m, Currency = "EGP", FinancialAccountId = bank.Id, LinkedWalletTransactionId = wtOwnedLater.Id, IsInitialFunding = false, TransactionDate = t0.AddDays(2), CreatedAt = t0.AddDays(2) };
            _assetTxsDb.AddRange(new[] { txBizInit, txBizLater, txFundInit, txFundLater, txCarEst, txOwnedVal, txOwnedLater });

            // Apply migration backfill
            LegacyAssetMigrationBackfill.Apply(_accountsDb, _assetTxsDb, _walletTxsDb);

            // Verify flags after migration
            Assert.True(legacyBiz.HasExplicitPurchasePrice);
            Assert.True(legacyFund.HasExplicitPurchasePrice);
            Assert.False(legacyEstCar.HasExplicitPurchasePrice); // estimated value NOT treated as confirmed cost
            Assert.False(legacyOwnedBiz.HasExplicitPurchasePrice);

            Assert.True(txBizInit.IsInitialFunding);
            Assert.False(txBizLater.IsInitialFunding); // subsequent AddCapital NOT marked initial
            Assert.True(txFundInit.IsInitialFunding);
            Assert.False(txFundLater.IsInitialFunding); // subsequent TopUp NOT marked initial
            Assert.False(txOwnedLater.IsInitialFunding); // first AddCapital on owned business NOT marked initial

            // Before deleting subsequent deposits: invested = 120,000 (not 220,000)
            var bizBefore = await _sut.GetAssetAccountDetailsAsync(legacyBiz.Id, userId);
            var fundBefore = await _sut.GetAssetAccountDetailsAsync(legacyFund.Id, userId);
            Assert.Equal(120000m, bizBefore!.CurrentValue);
            Assert.Equal(120000m, bizBefore.TotalInvestedCapital);
            Assert.Equal(120000m, fundBefore!.CurrentValue);
            Assert.Equal(120000m, fundBefore.TotalInvestedCapital);
            Assert.Equal(210000m, bank.Balance);

            // Delete subsequent AddCapital & TopUp
            Assert.True(await _sut.DeleteAssetTransactionAsync(legacyBiz.Id, txBizLater.Id, userId));
            Assert.True(await _sut.DeleteAssetTransactionAsync(legacyFund.Id, txFundLater.Id, userId));

            // After deletion: balance returns to 100,000 (not 200,000), invested = 100,000, bank refunded +40,000 -> 250,000
            var bizAfter = await _sut.GetAssetAccountDetailsAsync(legacyBiz.Id, userId);
            var fundAfter = await _sut.GetAssetAccountDetailsAsync(legacyFund.Id, userId);
            Assert.Equal(100000m, legacyBiz.Balance);
            Assert.Equal(100000m, bizAfter!.TotalInvestedCapital);
            Assert.Equal(100000m, legacyFund.Balance);
            Assert.Equal(100000m, fundAfter!.TotalInvestedCapital);
            Assert.Equal(250000m, bank.Balance);
        }

        [Fact]
        public async Task CarValuationPreferences_YearlyEstimate_ProjectsSeparateEstimatedValue_WithoutChangingRecordedBalance()
        {
            var userId = "user_val_prefs";
            var car = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Daily Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 800000m,
                AutoEstimateValue = true,
                EstimateRateYearly = 10m,
                EstimateDirection = "down",
                ReminderFrequency = "3_months",
                LastValuationDate = DateTime.UtcNow.AddDays(-365)
            });

            var details = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.NotNull(details);
            Assert.Equal(800000m, details!.CurrentValue); // Recorded balance unchanged
            Assert.NotNull(details.EstimatedValue);
            Assert.InRange(details.EstimatedValue!.Value, 719000m, 721000m); // 800k * (1 - 0.10)^1
            Assert.Equal("3_months", details.Account.ReminderFrequency);

            // Invalid EstimateDirection or ReminderFrequency rejected
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.UpdateAccountAsync(car.Id, userId, new UpdateAccountDto
            {
                Name = "Daily Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 800000m,
                EstimateDirection = "sideways"
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.UpdateAccountAsync(car.Id, userId, new UpdateAccountDto
            {
                Name = "Daily Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 800000m,
                ReminderFrequency = "weekly"
            }));
        }

        [Fact]
        public async Task AssetValuationReminders_NextReminderAt_PreferenceChangeGuard_AndSendOnlyMarksOnSuccess()
        {
            var baseDate = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);

            // 1. NextReminderAt for monthly, 3_months, 6_months, never
            var monthlyAcc = new Account { Id = 1, Type = "investment", Status = "active", ReminderFrequency = "monthly", CreatedAt = baseDate };
            var threeMonthAcc = new Account { Id = 2, Type = "investment", Status = "active", ReminderFrequency = "3_months", CreatedAt = baseDate };
            var sixMonthAcc = new Account { Id = 3, Type = "investment", Status = "active", ReminderFrequency = "6_months", CreatedAt = baseDate };
            var neverAcc = new Account { Id = 4, Type = "investment", Status = "active", ReminderFrequency = "never", CreatedAt = baseDate };

            Assert.Equal(baseDate.AddMonths(1), AssetValuationReminderBackgroundService.NextReminderAt(monthlyAcc));
            Assert.Equal(baseDate.AddMonths(3), AssetValuationReminderBackgroundService.NextReminderAt(threeMonthAcc));
            Assert.Equal(baseDate.AddMonths(6), AssetValuationReminderBackgroundService.NextReminderAt(sixMonthAcc));
            Assert.Null(AssetValuationReminderBackgroundService.NextReminderAt(neverAcc));

            // 2. After recording a new valuation vs after sending a previous reminder
            var newValDate = baseDate.AddDays(40);
            monthlyAcc.LastValuationDate = newValDate;
            monthlyAcc.LastAssetReminderSentAt = baseDate.AddDays(31);
            Assert.Equal(newValDate.AddMonths(1), AssetValuationReminderBackgroundService.NextReminderAt(monthlyAcc));

            var laterReminder = baseDate.AddDays(75);
            monthlyAcc.LastAssetReminderSentAt = laterReminder;
            Assert.Equal(laterReminder.AddMonths(1), AssetValuationReminderBackgroundService.NextReminderAt(monthlyAcc));

            // 3. Archived or deleted accounts never produce a NextReminderAt
            var archivedAcc = new Account { Id = 5, Type = "investment", Status = "sold", ReminderFrequency = "monthly", CreatedAt = baseDate };
            var deletedAcc = new Account { Id = 6, Type = "investment", Status = "active", IsDeleted = true, ReminderFrequency = "monthly", CreatedAt = baseDate };
            Assert.Null(AssetValuationReminderBackgroundService.NextReminderAt(archivedAcc));
            Assert.Null(AssetValuationReminderBackgroundService.NextReminderAt(deletedAcc));

            // 4. Changing ReminderFrequency on an older asset must NOT trigger an immediate unexpected reminder
            var oldCar = new Account
            {
                Id = 50,
                UserId = "u_rem_guard",
                Name = "Old Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 500000m,
                Status = "active",
                ReminderFrequency = "never",
                CreatedAt = DateTime.UtcNow.AddMonths(-5),
                LastValuationDate = DateTime.UtcNow.AddMonths(-5)
            };
            _accountsDb.Add(oldCar);

            await _sut.UpdateAccountAsync(oldCar.Id, "u_rem_guard", new UpdateAccountDto
            {
                Name = "Old Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 500000m,
                ReminderFrequency = "monthly"
            });
            var nextAfterEnable = AssetValuationReminderBackgroundService.NextReminderAt(oldCar);
            Assert.NotNull(nextAfterEnable);
            Assert.True(nextAfterEnable! > DateTime.UtcNow.AddDays(25));
            Assert.NotNull(oldCar.AssetReminderConfiguredAt);
            Assert.Null(oldCar.LastAssetReminderSentAt); // Must NOT be set when no notification was sent

            // 5. SendDueRemindersAsync only marks LastAssetReminderSentAt when SendToUserAsync succeeds
            var dueAcc = new Account
            {
                Id = 51,
                UserId = "u_rem_send",
                Name = "Due Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 600000m,
                Status = "active",
                ReminderFrequency = "monthly",
                CreatedAt = DateTime.UtcNow.AddMonths(-2),
                LastValuationDate = DateTime.UtcNow.AddMonths(-2)
            };
            _accountsDb.Add(dueAcc);

            var notifMock = new Mock<IFirebaseNotificationService>();
            var services = new ServiceCollection();
            services.AddSingleton(_accountRepoMock.Object);
            services.AddSingleton(notifMock.Object);
            using var provider = services.BuildServiceProvider();
            var bgService = new AssetValuationReminderBackgroundService(
                provider.GetRequiredService<IServiceScopeFactory>(),
                new Mock<ILogger<AssetValuationReminderBackgroundService>>().Object);

            // First attempt fails (returns false) -> LastAssetReminderSentAt must remain null
            notifMock.Setup(n => n.SendToUserAsync(
                "u_rem_send",
                It.IsAny<string>(),
                It.IsAny<string>(),
                It.IsAny<Dictionary<string, string>>())).ReturnsAsync(false);
            var sentFail = await bgService.SendDueRemindersAsync();
            Assert.Equal(0, sentFail);
            Assert.Null(dueAcc.LastAssetReminderSentAt);

            // Second attempt succeeds (returns true) -> LastAssetReminderSentAt is updated
            notifMock.Setup(n => n.SendToUserAsync(
                "u_rem_send",
                It.IsAny<string>(),
                It.IsAny<string>(),
                It.Is<Dictionary<string, string>>(d =>
                    d["type"] == "asset_valuation_reminder" && d["accountId"] == "51"))).ReturnsAsync(true);
            var sentOk = await bgService.SendDueRemindersAsync();
            Assert.Equal(1, sentOk);
            Assert.NotNull(dueAcc.LastAssetReminderSentAt);
        }

        [Theory]
        [InlineData("car")]
        [InlineData("apartment")]
        [InlineData("business")]
        [InlineData("other")]
        public async Task FourAssetCategories_CapitalSeparatesFromMarketValue_AtomicValuation_AndGuards(string category)
        {
            var userId = $"user_{category}_cap";
            var bank = new Account { Id = 1, UserId = userId, Name = "Main Bank", Type = "bank", Currency = "EGP", Balance = 500000m };
            var archivedBank = new Account { Id = 2, UserId = userId, Name = "Old Bank", Type = "bank", Currency = "EGP", Balance = 100000m, Status = "archived", ArchivedAt = DateTime.UtcNow };
            var goldAsset = new Account { Id = 3, UserId = userId, Name = "Gold", Type = "investment", PropertyCategory = "gold", Currency = "EGP", Balance = 50000m };
            _accountsDb.AddRange(new[] { bank, archivedBank, goldAsset });

            var asset = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = $"My {category}",
                Type = "investment",
                PropertyCategory = category,
                Currency = "EGP",
                Balance = 100000m,
                PurchasePrice = 100000m,
                InitialFinancialAccountId = bank.Id,
                ExchangeRate = 1m
            });
            Assert.Equal(400000m, bank.Balance);

            // 1. Operating Income & Expense -> alter bank & NetOperatingProfit, NEVER alter market value or TotalInvestedCapital
            await _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Income",
                Amount = 15000m,
                FinancialAccountId = bank.Id
            });
            await _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Expense",
                Amount = 5000m,
                FinancialAccountId = bank.Id
            });
            var assetEntity = _accountsDb.First(a => a.Id == asset.Id);
            Assert.Equal(410000m, bank.Balance);
            Assert.Equal(100000m, assetEntity.Balance);
            Assert.Equal(100000m, assetEntity.TotalInvestedAmount);

            // 2. TopUp without NewAssetValue -> adds 40k to Balance & TotalInvestedCapital, deducts bank, PendingCapitalAdjustment stays 0, Net Worth unchanged (560k)
            await _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "TopUp",
                Amount = 40000m,
                FinancialAccountId = bank.Id
            });
            Assert.Equal(370000m, bank.Balance);
            Assert.Equal(140000m, assetEntity.Balance);
            Assert.Equal(140000m, assetEntity.TotalInvestedAmount);
            Assert.Equal(0m, assetEntity.PendingCapitalAdjustment);
            var midWealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(560000m, midWealth.NetWorth);

            // 3. Withdraw with optional NewAssetValue -> atomically updates TotalInvestedCapital, bank, records linked Valuation, and resets PendingCapitalAdjustment
            var withdrawTx = await _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = 20000m,
                FinancialAccountId = bank.Id,
                NewAssetValue = 135000m
            });
            Assert.Equal(390000m, bank.Balance);
            Assert.Equal(135000m, assetEntity.Balance);
            Assert.Equal(120000m, assetEntity.TotalInvestedAmount);
            Assert.Equal(0m, assetEntity.PendingCapitalAdjustment);
            Assert.NotNull(withdrawTx.LinkedAssetTransactionId);

            var details = await _sut.GetAssetAccountDetailsAsync(asset.Id, userId);
            Assert.NotNull(details);
            Assert.Equal(135000m, details!.CurrentValue);
            Assert.Equal(120000m, details.TotalInvestedCapital);
            Assert.Equal(10000m, details.NetOperatingProfit);
            Assert.Contains(details.Transactions, t => t.Type == "Valuation" && t.Amount == 135000m && t.LinkedAssetTransactionId == withdrawTx.Id);

            // Wealth summary uses bank (390k) + market value (135k) + goldAsset (50k) = 575k
            var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(575000m, wealth.NetWorth);

            // Deleting the Withdraw tx also removes its linked Valuation, reverses bank to 370k, restores Balance to 140k & PendingCapitalAdjustment to 0!
            Assert.True(await _sut.DeleteAssetTransactionAsync(asset.Id, withdrawTx.Id, userId));
            Assert.Equal(370000m, bank.Balance);
            Assert.Equal(140000m, assetEntity.Balance);
            Assert.Equal(140000m, assetEntity.TotalInvestedAmount);
            Assert.Equal(0m, assetEntity.PendingCapitalAdjustment);
            var afterDelDetails = await _sut.GetAssetAccountDetailsAsync(asset.Id, userId);
            Assert.DoesNotContain(afterDelDetails!.Transactions, t => t.Id == withdrawTx.LinkedAssetTransactionId);

            // Re-apply Withdraw with NewAssetValue so guardrails test 120k recoverable capital
            await _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Withdraw",
                Amount = 20000m,
                FinancialAccountId = bank.Id,
                NewAssetValue = 135000m
            });

            // 4. Guardrails: over-withdrawal > recoverable capital (120k), archived wallet, non-financial account, negative NewAssetValue
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 120001m,
                FinancialAccountId = bank.Id
            }));
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 1000m,
                FinancialAccountId = archivedBank.Id
            }));
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 1000m,
                FinancialAccountId = goldAsset.Id
            }));
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.AddAssetTransactionAsync(asset.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 1000m,
                FinancialAccountId = bank.Id,
                NewAssetValue = -1m
            }));
        }

        [Fact]
        public async Task StocksCrypto_IsIsolated_AndRejectsCapitalTransfers()
        {
            var userId = "user_stocks_iso";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 100000m };
            var stocks = new Account { Id = 2, UserId = userId, Name = "EGX", Type = "investment", PropertyCategory = "stocks_crypto", InvestmentPlatform = "egx", Currency = "EGP", Balance = 50000m };
            _accountsDb.AddRange(new[] { bank, stocks });

            foreach (var badType in new[] { "TopUp", "Withdraw", "AddCapital", "WithdrawCapital" })
            {
                await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(stocks.Id, userId, new CreateAssetTransactionDto
                {
                    Type = badType,
                    Amount = 5000m,
                    FinancialAccountId = bank.Id
                }));
            }
        }

        [Fact]
        public async Task WithdrawCapital_WhenMarketValueBelowInvestedCapital_PreventsPhantomNetWorth()
        {
            var userId = "user_low_mkt";
            var bank = new Account { Id = 1, UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 100000m };
            // Car bought for 100k, depreciated to 60k market value
            var car = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 60000m,
                PurchasePrice = 100000m,
                HasExplicitPurchasePrice = true,
                TotalInvestedAmount = 100000m
            };
            _accountsDb.AddRange(new[] { bank, car });

            var before = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(160000m, before.NetWorth);

            // Attempting to withdraw 80k (> 60k current Net Worth contribution) without NewAssetValue must be rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 80000m,
                FinancialAccountId = bank.Id
            }));
            Assert.Equal(100000m, bank.Balance);
            Assert.Equal(60000m, car.Balance);

            // Withdrawing 60k (<= current Balance & recoverable capital) without NewAssetValue reduces Balance to 0 and preserves Net Worth at 160k (no phantom gain!)
            await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 60000m,
                FinancialAccountId = bank.Id
            });
            Assert.Equal(160000m, bank.Balance);
            Assert.Equal(0m, car.Balance);
            Assert.Equal(0m, car.PendingCapitalAdjustment);
            Assert.Equal(40000m, car.TotalInvestedAmount);

            var after = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(160000m, after.NetWorth);

            // Further withdrawal without NewAssetValue when Balance is 0 must be rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 10000m,
                FinancialAccountId = bank.Id
            }));

            // If legacy caller explicitly provides NewAssetValue (e.g., 10k remaining after 40k withdrawal), Net Worth updates cleanly
            await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 40000m,
                FinancialAccountId = bank.Id,
                NewAssetValue = 10000m
            });
            Assert.Equal(200000m, bank.Balance);
            Assert.Equal(10000m, car.Balance);
            Assert.Equal(0m, car.PendingCapitalAdjustment);
            Assert.Equal(0m, car.TotalInvestedAmount);

            var finalWealth = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(210000m, finalWealth.NetWorth);
        }

        [Fact]
        public async Task GetTotalWealthSummaryAsync_MultiCurrencyUsdAssetAndEgpWallet_UnifiesInEgpAndPreservesNetWorthAcrossCapitalTransfer()
        {
            const string userId = "user-fx-wealth";
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(50m);

            var egpWallet = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "EGP Bank",
                Type = "bank",
                Currency = "EGP",
                Balance = 100000m,
                Status = "active"
            };
            var usdCar = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "USD Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 1000m,
                PurchasePrice = 1000m,
                HasExplicitPurchasePrice = true,
                TotalInvestedAmount = 1000m,
                Status = "active"
            };
            _accountsDb.AddRange(new[] { egpWallet, usdCar });

            var before = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal("EGP", before.BaseCurrency);
            Assert.Equal("complete", before.ConversionStatus);
            Assert.Empty(before.UnconvertedCurrencies);
            Assert.Equal(100000m, before.TotalLiquidBalance);
            Assert.Equal(50000m, before.TotalAssetsValue);
            Assert.Equal(150000m, before.NetWorth);

            // Deposit 500 USD capital from EGP wallet at 50 EGP/USD (= 25,000 EGP)
            await _sut.AddAssetTransactionAsync(usdCar.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 500m,
                FinancialAccountId = egpWallet.Id,
                ExchangeRate = 50m
            });

            Assert.Equal(75000m, egpWallet.Balance);
            Assert.Equal(1500m, usdCar.Balance);
            Assert.Equal(0m, usdCar.PendingCapitalAdjustment);
            Assert.Equal(1500m, usdCar.TotalInvestedAmount);

            var afterDeposit = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(75000m, afterDeposit.TotalLiquidBalance);
            Assert.Equal(75000m, afterDeposit.TotalAssetsValue);
            Assert.Equal(150000m, afterDeposit.NetWorth);

            // Withdraw 300 USD capital back to EGP wallet at 50 EGP/USD (= 15,000 EGP)
            var withdrawTx = await _sut.AddAssetTransactionAsync(usdCar.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 300m,
                FinancialAccountId = egpWallet.Id,
                ExchangeRate = 50m
            });

            Assert.Equal(90000m, egpWallet.Balance);
            Assert.Equal(1200m, usdCar.Balance);
            Assert.Equal(0m, usdCar.PendingCapitalAdjustment);
            Assert.Equal(1200m, usdCar.TotalInvestedAmount);

            var afterWithdraw = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(90000m, afterWithdraw.TotalLiquidBalance);
            Assert.Equal(60000m, afterWithdraw.TotalAssetsValue);
            Assert.Equal(150000m, afterWithdraw.NetWorth);

            // Delete the 300 USD withdrawal -> wallet reverses to 75,000 EGP, USD car restores to 1,500 USD, Net Worth stays 150,000 EGP
            Assert.True(await _sut.DeleteAssetTransactionAsync(usdCar.Id, withdrawTx.Id, userId));
            Assert.Equal(75000m, egpWallet.Balance);
            Assert.Equal(1500m, usdCar.Balance);
            Assert.Equal(0m, usdCar.PendingCapitalAdjustment);
            Assert.Equal(1500m, usdCar.TotalInvestedAmount);

            var afterDelete = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(75000m, afterDelete.TotalLiquidBalance);
            Assert.Equal(75000m, afterDelete.TotalAssetsValue);
            Assert.Equal(150000m, afterDelete.NetWorth);
        }

        [Fact]
        public async Task GetTotalWealthSummaryAsync_WhenExchangeRateUnavailable_DoesNotAssumeOneToOneAndReportsPartialStatus()
        {
            const string userId = "user-fx-missing";
            _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync((decimal?)null);

            var egpWallet = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "EGP Wallet",
                Type = "bank",
                Currency = "EGP",
                Balance = 10000m,
                Status = "active"
            };
            var usdCar = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "USD Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 500m,
                Status = "active"
            };
            _accountsDb.AddRange(new[] { egpWallet, usdCar });

            var summary = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(10000m, summary.TotalLiquidBalance);
            Assert.Equal(0m, summary.TotalAssetsValue);
            Assert.Equal(10000m, summary.NetWorth);
            Assert.Equal("partial", summary.ConversionStatus);
            Assert.Contains("USD", summary.UnconvertedCurrencies);
        }

        [Fact]
        public async Task AddCapital_InsufficientConvertedBalance_RejectsWithoutMutatingAccountsOrCreatingTransactions()
        {
            const string userId = "user-insufficient-cap";
            var egpWallet = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "EGP Wallet",
                Type = "bank",
                Currency = "EGP",
                Balance = 20000m,
                Status = "active"
            };
            var usdCar = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "USD Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "USD",
                Balance = 1000m,
                TotalInvestedAmount = 1000m,
                Status = "active"
            };
            _accountsDb.AddRange(new[] { egpWallet, usdCar });

            // 500 USD * 50 EGP/USD = 25,000 EGP > 20,000 EGP wallet balance
            var ex = await Assert.ThrowsAsync<InvalidOperationException>(() => _sut.AddAssetTransactionAsync(usdCar.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 500m,
                FinancialAccountId = egpWallet.Id,
                ExchangeRate = 50m
            }));

            Assert.Contains("Insufficient balance", ex.Message);
            Assert.Equal(20000m, egpWallet.Balance);
            Assert.Equal(1000m, usdCar.Balance);
            Assert.Equal(1000m, usdCar.TotalInvestedAmount);
            Assert.Equal(0m, usdCar.PendingCapitalAdjustment);
            Assert.Empty(_assetTxsDb);
            Assert.Empty(_walletTxsDb);
        }

        [Fact]
        public async Task RecordingOrder_DeterminesValueAndChart_EvenWithBackdatedCapitalAndDeletion()
        {
            const string userId = "user-recording-order";
            var bank = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "Bank",
                Type = "bank",
                Currency = "EGP",
                Balance = 200000m,
                Status = "active"
            };
            var car1 = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Car 1",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 50000m,
                InitialBalance = 50000m,
                PurchasePrice = 50000m,
                HasExplicitPurchasePrice = true,
                TotalInvestedAmount = 50000m,
                Status = "active",
                CreatedAt = DateTime.UtcNow.AddDays(-10)
            };
            var car2 = new Account
            {
                Id = 3,
                UserId = userId,
                Name = "Car 2",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 50000m,
                InitialBalance = 50000m,
                PurchasePrice = 50000m,
                HasExplicitPurchasePrice = true,
                TotalInvestedAmount = 50000m,
                Status = "active",
                CreatedAt = DateTime.UtcNow.AddDays(-10)
            };
            _accountsDb.AddRange(new[] { bank, car1, car2 });

            var today = DateTime.UtcNow.Date.AddHours(12);
            var yesterday = today.AddDays(-1);
            var twoDaysAgo = today.AddDays(-2);

            // Scenario 1: Deposit 9,000 first, then Record value 100,000 -> current value & chart end at 100,000
            await _sut.AddAssetTransactionAsync(car1.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 9000m,
                FinancialAccountId = bank.Id,
                TransactionDate = today
            });
            await Task.Delay(5);
            await _sut.AddAssetTransactionAsync(car1.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 100000m,
                TransactionDate = today
            });
            Assert.Equal(100000m, car1.Balance);
            var car1Details = await _sut.GetAssetAccountDetailsAsync(car1.Id, userId);
            Assert.Equal(100000m, car1Details!.CurrentValue);
            Assert.Equal(100000m, car1Details.ValueHistory.Last().Value);

            // Scenario 2: Record value 100,000 first (today), then Deposit 9,000 with TransactionDate = yesterday -> 109,000
            await _sut.AddAssetTransactionAsync(car2.Id, userId, new CreateAssetTransactionDto
            {
                Type = "Valuation",
                Amount = 100000m,
                TransactionDate = today
            });
            await Task.Delay(5);
            var backdatedDeposit = await _sut.AddAssetTransactionAsync(car2.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 9000m,
                FinancialAccountId = bank.Id,
                TransactionDate = yesterday
            });

            Assert.Equal(109000m, car2.Balance);
            var car2DetailsAfterDep = await _sut.GetAssetAccountDetailsAsync(car2.Id, userId);
            Assert.Equal(109000m, car2DetailsAfterDep!.CurrentValue);
            Assert.Equal(109000m, car2DetailsAfterDep.ValueHistory.Last().Value);
            // Chart dates must be monotonic and never show a retroactive 109,000 before today's 100,000 valuation
            for (var i = 1; i < car2DetailsAfterDep.ValueHistory.Count; i++)
            {
                Assert.True(car2DetailsAfterDep.ValueHistory[i].Date >= car2DetailsAfterDep.ValueHistory[i - 1].Date);
            }
            Assert.DoesNotContain(car2DetailsAfterDep.ValueHistory, p => p.Date.Date == yesterday.Date && p.Value == 109000m);

            var wealthAfterDep = await _sut.GetTotalWealthSummaryAsync(userId);
            // bank (200k - 9k - 9k = 182k) + car1 (100k) + car2 (109k) = 391k
            Assert.Equal(182000m + 100000m + 109000m, wealthAfterDep.NetWorth);

            // Withdraw 4,000 with TransactionDate = 2 days ago -> 105,000
            await Task.Delay(5);
            await _sut.AddAssetTransactionAsync(car2.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 4000m,
                FinancialAccountId = bank.Id,
                TransactionDate = twoDaysAgo
            });
            Assert.Equal(105000m, car2.Balance);
            var car2DetailsAfterWith = await _sut.GetAssetAccountDetailsAsync(car2.Id, userId);
            Assert.Equal(105000m, car2DetailsAfterWith!.ValueHistory.Last().Value);

            var wealthAfterWith = await _sut.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(186000m + 100000m + 105000m, wealthAfterWith.NetWorth);

            // Delete the backdated 9,000 deposit -> car2 reconstructs in recording order: 100,000 - 4,000 = 96,000
            Assert.True(await _sut.DeleteAssetTransactionAsync(car2.Id, backdatedDeposit.Id, userId));
            Assert.Equal(96000m, car2.Balance);
            var car2DetailsAfterDel = await _sut.GetAssetAccountDetailsAsync(car2.Id, userId);
            Assert.Equal(96000m, car2DetailsAfterDel!.CurrentValue);
            Assert.Equal(96000m, car2DetailsAfterDel.ValueHistory.Last().Value);

            var wealthAfterDel = await _sut.GetTotalWealthSummaryAsync(userId);
            // bank (186k + 9k = 195k) + car1 (100k) + car2 (96k) = 391k
            Assert.Equal(195000m + 100000m + 96000m, wealthAfterDel.NetWorth);
        }

        [Fact]
        public async Task BackdatedCapital_WithoutNewerValuation_PlotsChartAtCreatedAtToday_NotOldTransactionDate()
        {
            const string userId = "user-backdated-no-val";
            var bank = new Account
            {
                Id = 1,
                UserId = userId,
                Name = "Bank",
                Type = "bank",
                Currency = "EGP",
                Balance = 100000m,
                Status = "active"
            };
            var car = new Account
            {
                Id = 2,
                UserId = userId,
                Name = "Old Car",
                Type = "investment",
                PropertyCategory = "car",
                Currency = "EGP",
                Balance = 50000m,
                InitialBalance = 50000m,
                PurchasePrice = 50000m,
                HasExplicitPurchasePrice = true,
                TotalInvestedAmount = 50000m,
                Status = "active",
                CreatedAt = DateTime.UtcNow.AddDays(-15)
            };
            _accountsDb.AddRange(new[] { bank, car });

            var tenDaysAgo = DateTime.UtcNow.Date.AddDays(-10);
            var twelveDaysAgo = DateTime.UtcNow.Date.AddDays(-12);

            // Deposit 9,000 recorded today with TransactionDate = 10 days ago (no newer valuation)
            var depTx = await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "AddCapital",
                Amount = 9000m,
                FinancialAccountId = bank.Id,
                TransactionDate = tenDaysAgo
            });

            var detailsAfterDep = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.Equal(59000m, detailsAfterDep!.CurrentValue);
            Assert.Equal(59000m, detailsAfterDep.ValueHistory.Last().Value);
            // Chart point must be dated today (CreatedAt), NOT 10 days ago, so Recent (7d) includes it
            Assert.Equal(DateTime.UtcNow.Date, detailsAfterDep.ValueHistory.Last().Date.Date);
            Assert.DoesNotContain(detailsAfterDep.ValueHistory, p => p.Date.Date == tenDaysAgo.Date && p.Value == 59000m);
            // Transaction history still preserves user's TransactionDate
            Assert.Equal(tenDaysAgo, detailsAfterDep.Transactions.First(t => t.Id == depTx.Id).TransactionDate);

            // Withdraw 4,000 recorded today with TransactionDate = 12 days ago -> 55,000 at today
            await Task.Delay(5);
            await _sut.AddAssetTransactionAsync(car.Id, userId, new CreateAssetTransactionDto
            {
                Type = "WithdrawCapital",
                Amount = 4000m,
                FinancialAccountId = bank.Id,
                TransactionDate = twelveDaysAgo
            });

            var detailsAfterWith = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.Equal(55000m, detailsAfterWith!.CurrentValue);
            Assert.Equal(55000m, detailsAfterWith.ValueHistory.Last().Value);
            Assert.Equal(DateTime.UtcNow.Date, detailsAfterWith.ValueHistory.Last().Date.Date);

            // Delete backdated deposit -> 46,000
            Assert.True(await _sut.DeleteAssetTransactionAsync(car.Id, depTx.Id, userId));
            var detailsAfterDel = await _sut.GetAssetAccountDetailsAsync(car.Id, userId);
            Assert.Equal(46000m, detailsAfterDel!.CurrentValue);
            Assert.Equal(46000m, detailsAfterDel.ValueHistory.Last().Value);
        }

        [Fact]
        public async Task Fund_CreateAndUpdate_ValidatesAnnualYieldRate_AllowsZero_AndReadsLegacyNull()
        {
            const string userId = "user-fund-yield";

            // Empty / out-of-range rates rejected on create
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "No Rate Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = null
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Negative Rate Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = -0.5m
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Over 100 Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = 100.5m
            }));

            // Explicit 0% is valid on create
            var zeroFund = await _sut.CreateAccountAsync(userId, new CreateAccountDto
            {
                Name = "Zero Yield Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = 0m
            });
            Assert.Equal(0m, zeroFund.AnnualYieldRate);

            // Empty / out-of-range rates rejected on update
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.UpdateAccountAsync(zeroFund.Id, userId, new UpdateAccountDto
            {
                Name = "Zero Yield Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = null
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.UpdateAccountAsync(zeroFund.Id, userId, new UpdateAccountDto
            {
                Name = "Zero Yield Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = 120m
            }));

            // Valid update succeeds
            var updated = await _sut.UpdateAccountAsync(zeroFund.Id, userId, new UpdateAccountDto
            {
                Name = "Zero Yield Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 10000m,
                AnnualYieldRate = 21.5m
            });
            Assert.Equal(21.5m, updated!.AnnualYieldRate);

            // Legacy fund saved in DB without AnnualYieldRate still reads cleanly
            var legacyFund = new Account
            {
                Id = 999,
                UserId = userId,
                Name = "Legacy Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Currency = "EGP",
                Balance = 50000m,
                AnnualYieldRate = null,
                Status = "active"
            };
            _accountsDb.Add(legacyFund);

            var all = await _sut.GetAccountsAsync(userId);
            Assert.Contains(all, a => a.Id == 999 && a.AnnualYieldRate == null);
            var legacyById = await _sut.GetAccountByIdAsync(999, userId);
            Assert.NotNull(legacyById);
            Assert.Null(legacyById!.AnnualYieldRate);
            var legacyDetails = await _sut.GetAssetAccountDetailsAsync(999, userId);
            Assert.NotNull(legacyDetails);
        }

        [Fact]
        public async Task Fund_UpdateWithInvalidAnnualYieldRateAndIsMain_DoesNotMutateExistingMainAccount()
        {
            var userId = "user_fund_main_guard";
            var existingMain = new Account
            {
                Id = 701,
                UserId = userId,
                Name = "Primary Bank",
                Type = "bank",
                Currency = "EGP",
                Balance = 50000m,
                IsMain = true,
                Status = "active"
            };
            var fund = new Account
            {
                Id = 702,
                UserId = userId,
                Name = "Legacy Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Currency = "EGP",
                Balance = 10000m,
                AnnualYieldRate = 18m,
                IsMain = false,
                Status = "active"
            };
            _accountsDb.Add(existingMain);
            _accountsDb.Add(fund);

            // Attempt to update fund with invalid yield (-1 or null) AND IsMain = true
            await Assert.ThrowsAsync<ArgumentException>(() => _sut.UpdateAccountAsync(fund.Id, userId, new UpdateAccountDto
            {
                Name = "Renamed Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 99999m,
                IsMain = true,
                AnnualYieldRate = null
            }));

            await Assert.ThrowsAsync<ArgumentException>(() => _sut.UpdateAccountAsync(fund.Id, userId, new UpdateAccountDto
            {
                Name = "Renamed Fund",
                Type = "investment",
                PropertyCategory = "fund",
                Balance = 99999m,
                IsMain = true,
                AnnualYieldRate = 150m
            }));

            // Existing main account and fund must remain completely untouched
            Assert.True(existingMain.IsMain);
            Assert.Equal(50000m, existingMain.Balance);
            Assert.False(fund.IsMain);
            Assert.Equal("Legacy Fund", fund.Name);
            Assert.Equal(10000m, fund.Balance);
            Assert.Equal(18m, fund.AnnualYieldRate);
        }
    }
}
