using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public class AccountMetalTests
{
    private readonly Mock<IRepository<Account>> _accountRepoMock = new();
    private readonly Mock<IRepository<FinancialInstitution>> _instRepoMock = new();
    private readonly Mock<IRepository<AccountMetalTransaction>> _metalTxRepoMock = new();
    private readonly Mock<IRepository<WalletTransaction>> _walletTxRepoMock = new();
    private readonly Mock<IPreciousMetalsService> _metalsServiceMock = new();
    private readonly Mock<ILogger<AccountService>> _loggerMock = new();

    private readonly List<Account> _accountsDb = new();
    private readonly List<AccountMetalTransaction> _metalTxsDb = new();
    private readonly List<WalletTransaction> _walletTxsDb = new();

    private readonly AccountService _sut;

    public AccountMetalTests()
    {
        // Wire in-memory mock repository actions
        _accountRepoMock.Setup(r => r.GetAsync(
            It.IsAny<Expression<Func<Account, bool>>>(),
            It.IsAny<string?>(),
            It.IsAny<bool>(),
            It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<Account, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                _accountsDb.AsQueryable().FirstOrDefault(predicate));

        _accountRepoMock.Setup(r => r.GetAllAsync(
            It.IsAny<Expression<Func<Account, bool>>>(),
            It.IsAny<string?>(),
            It.IsAny<bool>(),
            It.IsAny<Func<IQueryable<Account>, IOrderedQueryable<Account>>>(),
            It.IsAny<int?>(),
            It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<Account, bool>>? predicate, string? _, bool __, Func<IQueryable<Account>, IOrderedQueryable<Account>>? orderBy, int? take, CancellationToken ___) =>
            {
                var q = predicate != null ? _accountsDb.AsQueryable().Where(predicate) : _accountsDb.AsQueryable();
                if (orderBy != null) q = orderBy(q);
                if (take.HasValue) q = q.Take(take.Value);
                return q.ToList();
            });

        _accountRepoMock.Setup(r => r.CreateAsync(It.IsAny<Account>(), It.IsAny<CancellationToken>()))
            .Callback<Account, CancellationToken>((acc, _) =>
            {
                if (acc.Id == 0) acc.Id = _accountsDb.Count + 1;
                _accountsDb.Add(acc);
            })
            .Returns(Task.CompletedTask);

        _accountRepoMock.Setup(r => r.UpdateAsync(It.IsAny<Account>(), It.IsAny<CancellationToken>()))
            .Returns(Task.CompletedTask);

        _metalTxRepoMock.Setup(r => r.GetAsync(
            It.IsAny<Expression<Func<AccountMetalTransaction, bool>>>(),
            It.IsAny<string?>(),
            It.IsAny<bool>(),
            It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<AccountMetalTransaction, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                _metalTxsDb.AsQueryable().FirstOrDefault(predicate));

        _metalTxRepoMock.Setup(r => r.GetAllAsync(
            It.IsAny<Expression<Func<AccountMetalTransaction, bool>>>(),
            It.IsAny<string?>(),
            It.IsAny<bool>(),
            It.IsAny<Func<IQueryable<AccountMetalTransaction>, IOrderedQueryable<AccountMetalTransaction>>>(),
            It.IsAny<int?>(),
            It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<AccountMetalTransaction, bool>>? predicate, string? _, bool __, Func<IQueryable<AccountMetalTransaction>, IOrderedQueryable<AccountMetalTransaction>>? orderBy, int? take, CancellationToken ___) =>
            {
                var q = predicate != null ? _metalTxsDb.AsQueryable().Where(predicate) : _metalTxsDb.AsQueryable();
                if (orderBy != null) q = orderBy(q);
                if (take.HasValue) q = q.Take(take.Value);
                return q.ToList();
            });

        _metalTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<AccountMetalTransaction>(), It.IsAny<CancellationToken>()))
            .Callback<AccountMetalTransaction, CancellationToken>((tx, _) =>
            {
                if (tx.Id == 0) tx.Id = _metalTxsDb.Count + 1;
                _metalTxsDb.Add(tx);
            })
            .Returns(Task.CompletedTask);

        _walletTxRepoMock.Setup(r => r.GetAsync(
            It.IsAny<Expression<Func<WalletTransaction, bool>>>(),
            It.IsAny<string?>(),
            It.IsAny<bool>(),
            It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<WalletTransaction, bool>> predicate, string? _, bool __, CancellationToken ___) =>
                _walletTxsDb.AsQueryable().FirstOrDefault(predicate));

        _walletTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
            .Callback<WalletTransaction, CancellationToken>((w, _) =>
            {
                if (w.Id == 0) w.Id = _walletTxsDb.Count + 1;
                _walletTxsDb.Add(w);
            })
            .Returns(Task.CompletedTask);

        _walletTxRepoMock.Setup(r => r.UpdateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
            .Returns(Task.CompletedTask);

        // Mock metal prices: Gold 21k = 3800 EGP, 24k = 4342 EGP, Silver 925 = 52 EGP
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(
            It.Is<string>(s => s.Equals("gold", StringComparison.OrdinalIgnoreCase)),
            It.Is<string>(k => k == "21"),
            It.IsAny<string>()))
            .ReturnsAsync(3800.0m);

        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(
            It.Is<string>(s => s.Equals("gold", StringComparison.OrdinalIgnoreCase)),
            It.Is<string>(k => k == "24"),
            It.IsAny<string>()))
            .ReturnsAsync(4342.0m);

        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(
            It.Is<string>(s => s.Equals("silver", StringComparison.OrdinalIgnoreCase)),
            It.Is<string>(k => k == "925"),
            It.IsAny<string>()))
            .ReturnsAsync(52.0m);

        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync(It.IsAny<string>()))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = true,
                Source = "gold-api.com",
                UpdatedAt = DateTime.UtcNow
            });

        _sut = new AccountService(
            _accountRepoMock.Object,
            _instRepoMock.Object,
            _metalTxRepoMock.Object,
            _walletTxRepoMock.Object,
            _metalsServiceMock.Object,
            _loggerMock.Object);
    }

    [Fact]
    public async Task TwoIndependentCards_CanBeCreatedAndTrackSeparately()
    {
        var userId = "test-user";
        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Savings",
            Type = "gold",
            Currency = "EGP"
        });

        var silverCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Silver Coins",
            Type = "silver",
            Currency = "EGP"
        });

        Assert.NotEqual(goldCard.Id, silverCard.Id);
        Assert.Equal("gold", goldCard.Type);
        Assert.Equal("silver", silverCard.Type);

        // Add 10g to goldCard and 50g to silverCard
        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 3800
        });

        await _sut.AddMetalTransactionAsync(silverCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "925",
            WeightGrams = 50,
            PricePerGram = 50
        });

        var goldDetails = await _sut.GetMetalAccountDetailsAsync(goldCard.Id, userId);
        var silverDetails = await _sut.GetMetalAccountDetailsAsync(silverCard.Id, userId);

        Assert.NotNull(goldDetails);
        Assert.NotNull(silverDetails);
        Assert.Equal(10m, goldDetails.TotalWeightGrams);
        Assert.Equal(50m, silverDetails.TotalWeightGrams);
        Assert.Equal(38000m, goldDetails.CurrentEstimatedValue);
        Assert.Equal(2600m, silverDetails.CurrentEstimatedValue); // 50 * 52 EGP
    }

    [Fact]
    public async Task MultiplePurchases_DifferentKaratsInSameCard_AggregatesBreakdownCorrectly()
    {
        var userId = "test-user";
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "My Jewelry & Bullion",
            Type = "gold",
            Currency = "EGP"
        });

        // 1. Buy 10g 21k at 3800
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 3800
        });

        // 2. Buy 5g 24k at 4300
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "24",
            WeightGrams = 5,
            PricePerGram = 4300
        });

        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(15m, details.TotalWeightGrams);
        Assert.Equal(2, details.KaratBreakdown.Count);

        var k21 = details.KaratBreakdown.First(k => k.Karat == "21");
        Assert.Equal(10m, k21.WeightGrams);
        Assert.Equal(3800m, k21.CurrentPricePerGram);
        Assert.Equal(38000m, k21.CurrentValue);

        var k24 = details.KaratBreakdown.First(k => k.Karat == "24");
        Assert.Equal(5m, k24.WeightGrams);
        Assert.Equal(4342m, k24.CurrentPricePerGram);
        Assert.Equal(21710m, k24.CurrentValue);

        Assert.Equal(59710m, details.CurrentEstimatedValue);
    }

    [Fact]
    public async Task PartialSale_CalculatesWeightedAverageCostBasisAndRealizedPnL()
    {
        var userId = "test-user";
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Bar",
            Type = "gold",
            Currency = "EGP"
        });

        // Buy 10g at 3000 EGP = 30,000 EGP
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 3000
        });

        // Buy 10g at 4000 EGP = 40,000 EGP
        // Total = 20g, total cost = 70,000 EGP -> avg cost = 3,500 EGP/g
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 4000
        });

        // Sell 5g at 4200 EGP = 21,000 EGP proceeds
        var sellTx = await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 5,
            PricePerGram = 4200
        });

        Assert.NotNull(sellTx);
        Assert.Equal(5m, sellTx.WeightGrams);
        Assert.Equal(21000m, sellTx.TotalAmount);

        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(15m, details.TotalWeightGrams);

        var k21 = details.KaratBreakdown.First(k => k.Karat == "21");
        Assert.Equal(3500m, k21.AvgCostPerGram);
        Assert.Equal(52500m, k21.TotalCostBasis); // 15g * 3500

        var sellDetailsTx = details.Transactions.First(t => t.Type == "Sell");
        Assert.Equal(17500m, sellDetailsTx.CostBasisForSoldPortion); // 5g * 3500
        Assert.Equal(3500m, sellDetailsTx.RealizedGainLoss); // 21000 - 17500
    }

    [Fact]
    public async Task SellOrDisposal_MoreThanAvailableWeight_ThrowsException()
    {
        var userId = "test-user";
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Coins",
            Type = "gold",
            Currency = "EGP"
        });

        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 3800
        });

        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
            {
                Type = "Sell",
                Karat = "21",
                WeightGrams = 15, // Only 10 available!
                PricePerGram = 3900
            }));
    }

    [Fact]
    public async Task FinancialAccountLink_DebitsAndCreditsBalance_AndDoesNotDoubleCount()
    {
        var userId = "test-user";
        var bankAcc = new Account
        {
            Id = 100,
            UserId = userId,
            Name = "CIB Bank",
            Type = "bank",
            Currency = "EGP",
            Balance = 100000m
        };
        _accountsDb.Add(bankAcc);

        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Investment",
            Type = "gold",
            Currency = "EGP"
        });

        // 1. Buy 10g at 3800 = 38,000 EGP, paid from bank account
        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 3800,
            FinancialAccountId = bankAcc.Id
        });

        // Bank balance should be 100,000 - 38,000 = 62,000
        Assert.Equal(62000m, bankAcc.Balance);

        // WalletTransaction should exist and have asset_purchase tag
        var buyWalletTx = _walletTxsDb.FirstOrDefault(w => w.AccountId == bankAcc.Id && w.Type == "Withdrawal");
        Assert.NotNull(buyWalletTx);
        Assert.Equal(38000m, buyWalletTx.Amount);
        Assert.Contains("asset_purchase", buyWalletTx.Tags);

        // 2. Sell 5g at 4000 = 20,000 EGP proceeds into bank account
        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 5,
            PricePerGram = 4000,
            FinancialAccountId = bankAcc.Id
        });

        // Bank balance should be 62,000 + 20,000 = 82,000
        Assert.Equal(82000m, bankAcc.Balance);

        var sellWalletTx = _walletTxsDb.FirstOrDefault(w => w.AccountId == bankAcc.Id && w.Type == "Deposit");
        Assert.NotNull(sellWalletTx);
        Assert.Equal(20000m, sellWalletTx.Amount);
        Assert.Contains("asset_sale", sellWalletTx.Tags);
    }

    [Fact]
    public async Task FreeDisposal_GivenAway_ReducesQuantityWithZeroProceeds()
    {
        var userId = "test-user";
        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gift Gold",
            Type = "gold",
            Currency = "EGP"
        });

        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 20,
            PricePerGram = 3800
        });

        // Dispose 5g (e.g. gifted to sister) - no financial account
        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Disposal",
            Karat = "21",
            WeightGrams = 5,
            Notes = "هدية للزواج"
        });

        var details = await _sut.GetMetalAccountDetailsAsync(goldCard.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(15m, details.TotalWeightGrams);
        Assert.Empty(_walletTxsDb); // No money moved
    }

    [Fact]
    public async Task HideFromTotals_NetWorthToggling_ProperlyExcludedOrIncluded()
    {
        var userId = "test-user";
        var cashAcc = new Account
        {
            Id = 1,
            UserId = userId,
            Name = "Cash",
            Type = "cash",
            Balance = 10000m,
            Currency = "EGP",
            IsMain = true
        };
        _accountsDb.Add(cashAcc);

        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Secret Gold Bullion",
            Type = "gold",
            Currency = "EGP",
            ExcludeFromTotal = false
        });

        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10,
            PricePerGram = 3800
        });

        // 1. When ExcludeFromTotal is false: NetWorth = 10,000 cash + 38,000 gold = 48,000
        var summary1 = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(48000m, summary1.NetWorth);
        Assert.Equal(38000m, summary1.TotalAssetsValue);
        Assert.Equal(10000m, summary1.TotalLiquidBalance);

        // 2. When ExcludeFromTotal is true: NetWorth = 10,000 cash only
        await _sut.UpdateMetalSettingsAsync(goldCard.Id, userId, new UpdateMetalSettingsDto { ExcludeFromTotal = true });
        var summary2 = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(10000m, summary2.NetWorth);
        Assert.Equal(0m, summary2.TotalAssetsValue);
        Assert.Equal(10000m, summary2.TotalLiquidBalance);

        // The gold card itself still exists in accounts
        var allAccounts = await _sut.GetAccountsAsync(userId);
        Assert.Contains(allAccounts, a => a.Id == goldCard.Id);
    }

    [Fact]
    public async Task WalletService_HomeTotalBalance_ExcludesMetalsByType()
    {
        var userId = "test-user";
        var cashAcc = new Account
        {
            Id = 1,
            UserId = userId,
            Name = "Cash in Hand",
            Type = "cash",
            Balance = 5000m,
            ExcludeFromTotal = false
        };
        var bankAcc = new Account
        {
            Id = 2,
            UserId = userId,
            Name = "Bank Account",
            Type = "bank",
            Balance = 25000m,
            ExcludeFromTotal = false
        };
        var goldAcc = new Account
        {
            Id = 3,
            UserId = userId,
            Name = "Gold Savings",
            Type = "gold",
            Balance = 380000m, // Large asset balance
            ExcludeFromTotal = false // Even if ExcludeFromTotal is false!
        };

        var accountRepo = new Mock<IRepository<Account>>();
        accountRepo.Setup(r => r.GetAllAsync(
            It.IsAny<Expression<Func<Account, bool>>>(),
            null, false, null, null, default))
            .ReturnsAsync(new List<Account> { cashAcc, bankAcc, goldAcc });

        var walletService = new WalletService(
            new Mock<IRepository<WalletTransaction>>().Object,
            new Mock<IRepository<Category>>().Object,
            accountRepo.Object,
            Mock.Of<ILogger<WalletService>>());

        var homeData = await walletService.GetHomeDataAsync(userId);

        // Total Home Hero Balance MUST strictly be cash + bank = 30,000 EGP.
        // Gold (380,000 EGP) must NEVER enter the Hero balance!
        Assert.Equal(30000m, homeData.Balance.TotalBalance);
    }

    [Fact]
    public async Task FullSell_And_FullDisposal_RemainZero_WithoutResurrectingLegacyWeight()
    {
        var userId = "test-user";
        // Create account with initial legacy scalar fields
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Family Gold",
            Type = "gold",
            Currency = "EGP",
            MetalKarat = "21",
            MetalWeightGrams = 10m,
            MetalPurchasePricePerGram = 3500m
        });

        // Initial transaction was recorded: 10g @ 3500
        var initialDetails = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(initialDetails);
        Assert.Equal(10m, initialDetails.TotalWeightGrams);

        // 1. Sell the ENTIRE quantity (10g)
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 4000m
        });

        // Details must show 0 weight and 0 estimated value
        var detailsAfterSell = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(detailsAfterSell);
        Assert.Equal(0m, detailsAfterSell.TotalWeightGrams);
        Assert.Equal(0m, detailsAfterSell.CurrentEstimatedValue);
        Assert.Equal(0m, detailsAfterSell.TotalCostBasis);

        // Reopening Accounts list and Wealth Summary: weight and balance must remain 0
        var accounts = await _sut.GetAccountsAsync(userId);
        var refreshedCard = accounts.First(a => a.Id == card.Id);
        Assert.Equal(0m, refreshedCard.MetalWeightGrams);
        Assert.Equal(0m, refreshedCard.Balance);

        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(0m, wealth.TotalAssetsValue);

        // 2. Buy again 5g then full disposal
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 5m,
            PricePerGram = 3800m
        });

        var detailsBeforeDisposal = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.Equal(5m, detailsBeforeDisposal!.TotalWeightGrams);

        // Full disposal of all 5g
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Disposal",
            Karat = "21",
            WeightGrams = 5m,
            Notes = "Donated entire quantity"
        });

        var detailsAfterDisposal = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.Equal(0m, detailsAfterDisposal!.TotalWeightGrams);
        Assert.Equal(0m, detailsAfterDisposal.CurrentEstimatedValue);
        Assert.Equal(0m, detailsAfterDisposal.TotalCostBasis);

        var wealthAfterDisposal = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(0m, wealthAfterDisposal.TotalAssetsValue);
    }

    [Fact]
    public async Task CrossCurrency_BuyAndSell_ConvertsProperly_AndReversalRestoresExactAmount()
    {
        var userId = "test-user";

        // Setup FX rates: USD -> EGP = 50.0, USD -> EUR = 0.92
        _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP"))
            .ReturnsAsync(50.0m);
        _metalsServiceMock.Setup(m => m.GetExchangeRateAsync("USD", "EUR"))
            .ReturnsAsync(0.92m);

        // Financial account in EUR
        var eurBank = new Account
        {
            Id = 200,
            UserId = userId,
            Name = "Deutsche Bank EUR",
            Type = "bank",
            Currency = "EUR",
            Balance = 2000m
        };
        _accountsDb.Add(eurBank);

        // Metal account in EGP
        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Swiss Gold Bullion",
            Type = "gold",
            Currency = "EGP"
        });

        // Buy 10g in USD ($80/g = $800 USD) paid from EUR bank account
        var buyTx = await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "24",
            WeightGrams = 10m,
            PricePerGram = 80m,
            TotalAmount = 800m,
            Currency = "USD",
            FinancialAccountId = eurBank.Id
        });

        // 1. Exchange rate to metal account currency (EGP) should be recorded as 50
        Assert.Equal(50.0m, buyTx.ExchangeRateToAccountCurrency);

        // 2. EUR Bank account should be debited in EUR: 800 USD * 0.92 = 736 EUR
        // New EUR balance: 2000 - 736 = 1264 EUR
        Assert.Equal(1264m, eurBank.Balance);

        // 3. Wallet transaction amount is recorded in EUR
        var walletTx = _walletTxsDb.FirstOrDefault(w => w.Id == buyTx.LinkedWalletTransactionId);
        Assert.NotNull(walletTx);
        Assert.Equal(736m, walletTx.Amount);
        Assert.Equal("EUR", walletTx.Currency);

        // 4. Metal cost basis in EGP: 800 USD * 50 = 40,000 EGP
        var details = await _sut.GetMetalAccountDetailsAsync(goldCard.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(40000m, details.TotalCostBasis);

        // 5. Delete transaction: must revert EXACTLY 736 EUR to EUR bank account
        var deleted = await _sut.DeleteMetalTransactionAsync(goldCard.Id, buyTx.Id, userId);
        Assert.True(deleted);

        Assert.Equal(2000m, eurBank.Balance); // Exact reversal!
        Assert.True(walletTx.IsDeleted);

        var detailsAfterDelete = await _sut.GetMetalAccountDetailsAsync(goldCard.Id, userId);
        Assert.Equal(0m, detailsAfterDelete!.TotalWeightGrams);
        Assert.Equal(0m, detailsAfterDelete.TotalCostBasis);
    }

    [Fact]
    public async Task ManualSellingPrice_IsPreviewOnly_NeverAltersAccountBalanceOrNetWorth()
    {
        var userId = "test-user";
        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Investment Gold",
            Type = "gold",
            Currency = "EGP"
        });

        // Buy 10g 21k (market price is 3800 EGP/g -> 38,000 EGP)
        await _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 3500m
        });

        // Set manual selling price @ 3200 EGP/g (expected preview proceeds = 32,000 EGP)
        await _sut.UpdateMetalSettingsAsync(goldCard.Id, userId, new UpdateMetalSettingsDto
        {
            UseManualSellingPrice = true,
            ManualSellingPricePerGram = 3200m
        });

        var details = await _sut.GetMetalAccountDetailsAsync(goldCard.Id, userId);
        Assert.NotNull(details);

        // CurrentEstimatedValue MUST be live market value: 38,000 EGP
        Assert.Equal(38000m, details.CurrentEstimatedValue);

        // ManualEstimatedValue is preview-only: 32,000 EGP
        Assert.Equal(32000m, details.ManualEstimatedValue);

        // Unrealized gain/loss is strictly based on market: 38,000 - 35,000 = 3,000
        Assert.Equal(3000m, details.UnrealizedGainLoss);

        // Account.Balance in database and in GetAccountsAsync MUST be market value (38,000 EGP)
        var accounts = await _sut.GetAccountsAsync(userId);
        var acc = accounts.First(a => a.Id == goldCard.Id);
        Assert.Equal(38000m, acc.Balance);

        // Wealth summary MUST be market value (38,000 EGP), NEVER manual price
        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(38000m, wealth.TotalAssetsValue);
        Assert.Equal(38000m, wealth.NetWorth);
    }

    [Fact]
    public async Task MovingWeightedAverageCost_FullSaleResetsBasis_SubsequentPurchaseHasNewCost()
    {
        var userId = "test-user";
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Trading Gold",
            Type = "gold",
            Currency = "EGP"
        });

        // 1. Buy 10g @ 3000 EGP/g = 30,000 EGP
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 3000m,
            TransactionDate = new DateTime(2026, 1, 1)
        });

        // 2. Full sale: Sell 10g @ 3600 EGP/g = 36,000 EGP
        var sellTx = await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 3600m,
            TransactionDate = new DateTime(2026, 2, 1)
        });

        var detailsAfterFullSale = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.Equal(0m, detailsAfterFullSale!.TotalWeightGrams);
        Assert.Equal(0m, detailsAfterFullSale.TotalCostBasis);

        var recordedSellTx = detailsAfterFullSale.Transactions.First(t => t.Id == sellTx.Id);
        Assert.Equal(30000m, recordedSellTx.CostBasisForSoldPortion);
        Assert.Equal(6000m, recordedSellTx.RealizedGainLoss); // 36,000 - 30,000

        // 3. Subsequent Buy: 10g @ 5000 EGP/g = 50,000 EGP
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 5000m,
            TransactionDate = new DateTime(2026, 3, 1)
        });

        var detailsAfterNewBuy = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.Equal(10m, detailsAfterNewBuy!.TotalWeightGrams);
        Assert.Equal(50000m, detailsAfterNewBuy.TotalCostBasis);

        // Average cost per gram MUST be exactly 5000 EGP, NOT mixed with past 3000 EGP!
        var k21 = detailsAfterNewBuy.KaratBreakdown.First(k => k.Karat == "21");
        Assert.Equal(5000m, k21.AvgCostPerGram);

        // 4. Partial sale: Sell 4g @ 5500 EGP/g = 22,000 EGP
        var partialSellTx = await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 4m,
            PricePerGram = 5500m,
            TransactionDate = new DateTime(2026, 4, 1)
        });

        // 5. Subsequent Buy: 4g @ 6000 EGP/g = 24,000 EGP
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 4m,
            PricePerGram = 6000m,
            TransactionDate = new DateTime(2026, 5, 1)
        });

        var finalDetails = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        // Remaining: 10 - 4 + 4 = 10g
        // Cost basis: remaining 6g @ 5000 = 30,000 + new 4g @ 6000 = 24,000 -> Total = 54,000 EGP
        // Avg cost: 54,000 / 10 = 5400 EGP/g
        Assert.Equal(10m, finalDetails!.TotalWeightGrams);
        Assert.Equal(54000m, finalDetails.TotalCostBasis);
        var finalK21 = finalDetails.KaratBreakdown.First(k => k.Karat == "21");
        Assert.Equal(5400m, finalK21.AvgCostPerGram);
    }

    [Fact]
    public async Task AtomicTransaction_RollbackOnMidwayFailure_LeavesStateIntact()
    {
        var userId = "test-user";
        var bankAcc = new Account
        {
            Id = 300,
            UserId = userId,
            Name = "Savings Bank",
            Type = "bank",
            Currency = "EGP",
            Balance = 50000m
        };
        _accountsDb.Add(bankAcc);

        var goldCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Bar",
            Type = "gold",
            Currency = "EGP"
        });

        // Setup mock: BeginTransaction returns disposable
        _accountRepoMock.Setup(r => r.BeginTransactionAsync(It.IsAny<CancellationToken>()))
            .ReturnsAsync(Mock.Of<IAsyncDisposable>());

        // Force wallet transaction repo to throw error midway
        _walletTxRepoMock.Setup(r => r.CreateAsync(It.IsAny<WalletTransaction>(), It.IsAny<CancellationToken>()))
            .ThrowsAsync(new InvalidOperationException("Simulated DB connection failure midway"));

        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            _sut.AddMetalTransactionAsync(goldCard.Id, userId, new CreateMetalTransactionDto
            {
                Type = "Buy",
                Karat = "21",
                WeightGrams = 10m,
                PricePerGram = 3800m,
                FinancialAccountId = bankAcc.Id
            }));

        // Verify RollbackTransactionAsync was called
        _accountRepoMock.Verify(r => r.RollbackTransactionAsync(It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task OfflineOutage_PreservesExistingCardBalance_WhenWeightGreaterThanZero()
    {
        var userId = "offline-user";
        // Create an existing card with 10g weight and previous valuation of 40,000 EGP
        var existingCard = new Account
        {
            Id = 501,
            UserId = userId,
            Name = "My Gold",
            Type = "gold",
            Currency = "EGP",
            Balance = 40000m,
            MetalWeightGrams = 10m,
            MetalKarat = "21"
        };
        _accountsDb.Add(existingCard);

        _metalTxsDb.Add(new AccountMetalTransaction
        {
            Id = 1,
            AccountId = existingCard.Id,
            UserId = userId,
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 3500m,
            TotalAmount = 35000m,
            Currency = "EGP",
            ExchangeRateToAccountCurrency = 1.0m,
            TransactionDate = DateTime.UtcNow.AddMonths(-1)
        });

        // Offline outage: metals service serves cached price of 4000 EGP/g
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>()))
            .ReturnsAsync(4000m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync(It.IsAny<string>()))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                Source = "unavailable",
                UpdatedAt = DateTime.UtcNow.AddDays(-2)
            });

        // 1. Check GetAccountsAsync (used by Home Screen)
        var accounts = await _sut.GetAccountsAsync(userId);
        var homeCard = accounts.First(a => a.Id == existingCard.Id);
        Assert.Equal(40000m, homeCard.Balance); // PRESERVED! Not zeroed out!
        Assert.Equal(10m, homeCard.MetalWeightGrams);

        // 2. Check GetTotalWealthSummaryAsync (used by Wealth / Net Worth)
        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(40000m, wealth.TotalAssetsValue);
        Assert.Equal(40000m, wealth.NetWorth);

        // 3. Check GetMetalAccountDetailsAsync (used by Modal Sheet)
        var details = await _sut.GetMetalAccountDetailsAsync(existingCard.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(40000m, details.CurrentEstimatedValue);
        Assert.False(details.IsPriceLive);
        Assert.Equal("unavailable", details.PriceSource);
    }

    [Fact]
    public async Task OfflineOutage_NewCardCreated_TakesCostBasis_NotZeroedOut()
    {
        var userId = "new-card-offline-user";

        // Offline outage: price service returns 0m
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>()))
            .ReturnsAsync(0m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync(It.IsAny<string>()))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                Source = "unavailable",
                UpdatedAt = DateTime.UtcNow
            });

        // User creates card during outage with 5g @ 4000 EGP purchase price (total cost 20,000 EGP)
        var newCard = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "New Gold Card During Outage",
            Type = "gold",
            Currency = "EGP",
            Balance = 20000m,
            MetalWeightGrams = 5m,
            MetalKarat = "21",
            MetalPurchasePricePerGram = 4000m,
            MetalPurchaseDate = DateTime.UtcNow
        });

        // The card balance must be based on cost basis (20,000 EGP) and NOT 0!
        var fetched = await _sut.GetAccountByIdAsync(newCard.Id, userId);
        Assert.NotNull(fetched);
        Assert.Equal(20000m, fetched.Balance);
        Assert.Equal(5m, fetched.MetalWeightGrams);

        var details = await _sut.GetMetalAccountDetailsAsync(newCard.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(20000m, details.CurrentEstimatedValue);
        Assert.Equal(20000m, details.TotalCostBasis);
    }

    [Fact]
    public async Task FullSaleOrDisposal_WeightZero_BalanceBecomesZero()
    {
        var userId = "full-sale-user";
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>()))
            .ReturnsAsync(4000m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync(It.IsAny<string>()))
            .ReturnsAsync(new MetalPriceQuotesDto { Currency = "EGP", IsLive = true, Source = "gold-api.com", UpdatedAt = DateTime.UtcNow });

        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold To Sell All",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 10m,
            MetalKarat = "21",
            MetalPurchasePricePerGram = 3500m
        });

        // Sell all 10 grams
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 4200m
        });

        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(0m, details.TotalWeightGrams);
        Assert.Equal(0m, details.CurrentEstimatedValue);
        Assert.Equal(0m, details.TotalCostBasis);

        var account = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(account);
        Assert.Equal(0m, account.Balance);
        Assert.Equal(0m, account.MetalWeightGrams);

        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(0m, wealth.TotalAssetsValue);
    }

    [Fact]
    public async Task CardCurrencyChange_RevaluesInNewCurrency()
    {
        var userId = "currency-change-user";

        // Setup mock prices: 4000 EGP/g for EGP, 80 USD/g for USD
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "21", "EGP"))
            .ReturnsAsync(4000m);
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "21", "USD"))
            .ReturnsAsync(80m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync("EGP"))
            .ReturnsAsync(new MetalPriceQuotesDto { Currency = "EGP", IsLive = true, Source = "gold-api.com", UpdatedAt = DateTime.UtcNow });
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync("USD"))
            .ReturnsAsync(new MetalPriceQuotesDto { Currency = "USD", IsLive = true, Source = "gold-api.com", UpdatedAt = DateTime.UtcNow });

        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold EGP Card",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 10m,
            MetalKarat = "21",
            MetalPurchasePricePerGram = 3800m
        });

        // Initial balance: 10g * 4000 EGP = 40,000 EGP
        var initialAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.Equal(40000m, initialAcc!.Balance);

        // User updates currency to USD
        await _sut.UpdateAccountAsync(card.Id, userId, new UpdateAccountDto
        {
            Name = "Gold EGP Card",
            Type = "gold",
            Currency = "USD"
        });

        // Revalues in USD: 10g * 80 USD = 800 USD
        var updatedAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(updatedAcc);
        Assert.Equal("USD", updatedAcc.Currency);
        Assert.Equal(800m, updatedAcc.Balance);

        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal("USD", details.Currency);
        Assert.Equal(800m, details.CurrentEstimatedValue);
    }

    [Fact]
    public async Task OfflinePartialSell_RecalculatesBalance_UsingCachedPrice_AndReflectsInWealth()
    {
        var userId = "offline-partial-sell-user";

        // Cached price: 3100 EGP/g, offline source
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "21", "EGP"))
            .ReturnsAsync(3100m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync("EGP"))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                IsGoldLive = false,
                Source = "cached (gold-api.com)",
                GoldSource = "cached (gold-api.com)",
                UpdatedAt = DateTime.UtcNow.AddHours(-3)
            });

        // 1. Initial purchase: 50g @ 3000 EGP
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Offline Sell",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 50m,
            MetalKarat = "21",
            MetalPurchasePricePerGram = 3000m
        });

        // Initial balance: 50 * 3100 = 155,000 EGP
        var initialAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.Equal(155000m, initialAcc!.Balance);
        Assert.Equal(50m, initialAcc.MetalWeightGrams);

        // 2. Partial sell: sell 20g (leaving 30g) during offline outage
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 20m,
            PricePerGram = 3200m
        });

        // 3. Balance MUST be recalculated for remaining 30g: 30 * 3100 = 93,000 EGP!
        // It must NOT keep the old 155,000 EGP balance!
        var updatedAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(updatedAcc);
        Assert.Equal(30m, updatedAcc.MetalWeightGrams);
        Assert.Equal(93000m, updatedAcc.Balance);

        // 4. Details must match
        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(30m, details.TotalWeightGrams);
        Assert.Equal(93000m, details.CurrentEstimatedValue);
        Assert.Equal("cached", details.OverallValuationMethod);
        Assert.Single(details.KaratBreakdown);
        Assert.Equal("cached", details.KaratBreakdown[0].ValuationMethod);
        Assert.Equal(93000m, details.KaratBreakdown[0].CurrentValue);

        // 5. Total wealth reflects 93,000 EGP
        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(93000m, wealth.TotalAssetsValue);
    }

    [Fact]
    public async Task TwoKarats_OneWithKnownPrice_OneWithout_UsesCostBasisForUnpricedKarat()
    {
        var userId = "two-karats-unpriced-user";

        // Setup mock prices:
        // Karat 21 has live market price: 3200 EGP/g
        // Karat 14 has NO market price available (returns 0m)
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "21", "EGP"))
            .ReturnsAsync(3200m);
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "14", "EGP"))
            .ReturnsAsync(0m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync("EGP"))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = true,
                IsGoldLive = true,
                Source = "gold-api.com",
                GoldSource = "gold-api.com",
                UpdatedAt = DateTime.UtcNow
            });

        // 1. Create card with 10g of 21k @ 3000 EGP
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Multi Karat Card",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 10m,
            MetalKarat = "21",
            MetalPurchasePricePerGram = 3000m
        });

        // 2. Buy 5g of 14k @ 2000 EGP/g (cost basis = 10,000 EGP)
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "14",
            WeightGrams = 5m,
            PricePerGram = 2000m
        });

        // 3. Get details
        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(15m, details.TotalWeightGrams);

        // Karat 21 valuation: 10g * 3200 = 32,000 EGP (live)
        var kb21 = details.KaratBreakdown.First(k => k.Karat == "21");
        Assert.Equal(10m, kb21.WeightGrams);
        Assert.Equal(32000m, kb21.CurrentValue);
        Assert.Equal("live", kb21.ValuationMethod);
        Assert.NotNull(kb21.UnrealizedGainLoss);

        // Karat 14 valuation: 5g * 2000 = 10,000 EGP (cost_basis)
        var kb14 = details.KaratBreakdown.First(k => k.Karat == "14");
        Assert.Equal(5m, kb14.WeightGrams);
        Assert.Equal(10000m, kb14.CurrentValue);
        Assert.Equal("cost_basis", kb14.ValuationMethod);
        Assert.Null(kb14.UnrealizedGainLoss); // No fake 0 or -100% loss!

        // Card Total: 32,000 + 10,000 = 42,000 EGP
        Assert.Equal(42000m, details.CurrentEstimatedValue);
        Assert.Equal("mixed", details.OverallValuationMethod);

        // 4. Account balance & Wealth match the exact sum
        var acc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(acc);
        Assert.Equal(42000m, acc.Balance);

        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(42000m, wealth.TotalAssetsValue);
    }

    [Fact]
    public async Task OfflinePartialBuy_RecalculatesBalance_WithRemainingQuantities()
    {
        var userId = "offline-partial-buy-user";

        // Cached price: 3000 EGP/g
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "21", "EGP"))
            .ReturnsAsync(3000m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync("EGP"))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                IsGoldLive = false,
                Source = "cached (gold-api.com)",
                GoldSource = "cached (gold-api.com)",
                UpdatedAt = DateTime.UtcNow.AddDays(-1)
            });

        // 1. Initial 10g of 21k @ 3000 EGP
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Gold Offline Buy",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 10m,
            MetalKarat = "21",
            MetalPurchasePricePerGram = 3000m
        });

        var acc1 = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.Equal(30000m, acc1!.Balance);

        // 2. Buy additional 5g of 21k @ 3200 EGP while offline
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 5m,
            PricePerGram = 3200m
        });

        // 3. Balance recalculates: 15g * 3000 cached = 45,000 EGP
        var acc2 = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(acc2);
        Assert.Equal(15m, acc2.MetalWeightGrams);
        Assert.Equal(45000m, acc2.Balance);

        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(45000m, details.CurrentEstimatedValue);
        Assert.Equal("cached", details.OverallValuationMethod);

        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(45000m, wealth.TotalAssetsValue);
    }

    [Fact]
    public async Task BuyTwoKarats_SellPartDuringOutage_CardBalanceMatchesKaratSumAndWealth()
    {
        var userId = "two-karats-outage-user";

        // Setup mock prices:
        // 24k cached at 3600 EGP/g, 21k cached at 3100 EGP/g
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "24", "EGP"))
            .ReturnsAsync(3600m);
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync("gold", "21", "EGP"))
            .ReturnsAsync(3100m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync("EGP"))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                IsGoldLive = false,
                Source = "cached (gold-api.com)",
                GoldSource = "cached (gold-api.com)",
                UpdatedAt = DateTime.UtcNow.AddHours(-4)
            });

        // 1. Create card initially with 10g of 24k @ 3500
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Two Karats Card",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 10m,
            MetalKarat = "24",
            MetalPurchasePricePerGram = 3500m
        });

        // 2. Buy 20g of 21k @ 3000
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Buy",
            Karat = "21",
            WeightGrams = 20m,
            PricePerGram = 3000m
        });

        // Pre-sell verification: 10*3600 + 20*3100 = 36,000 + 62,000 = 98,000 EGP
        var preSellAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(preSellAcc);
        Assert.Equal(30m, preSellAcc.MetalWeightGrams);
        Assert.Equal(98000m, preSellAcc.Balance);

        // 3. Sell 8g of 21k during outage (leaves 12g of 21k and 10g of 24k, total 22g)
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "21",
            WeightGrams = 8m,
            PricePerGram = 3200m
        });

        // 4. Verification:
        // Karat 24: 10g * 3600 = 36,000 EGP
        // Karat 21: 12g * 3100 = 37,200 EGP
        // Total Expected Value = 36,000 + 37,200 = 73,200 EGP
        var details = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(22m, details.TotalWeightGrams);
        Assert.Equal(73200m, details.CurrentEstimatedValue);

        var kb24 = details.KaratBreakdown.First(k => k.Karat == "24");
        Assert.Equal(10m, kb24.WeightGrams);
        Assert.Equal(36000m, kb24.CurrentValue);

        var kb21 = details.KaratBreakdown.First(k => k.Karat == "21");
        Assert.Equal(12m, kb21.WeightGrams);
        Assert.Equal(37200m, kb21.CurrentValue);

        // Sum of karats matches card total exactly
        var sumOfKarats = details.KaratBreakdown.Sum(k => k.CurrentValue ?? 0);
        Assert.Equal(details.CurrentEstimatedValue, sumOfKarats);

        // 5. Account balance matches
        var updatedAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(updatedAcc);
        Assert.Equal(22m, updatedAcc.MetalWeightGrams);
        Assert.Equal(73200m, updatedAcc.Balance);

        // 6. Home accounts list matches
        var homeAccounts = await _sut.GetAccountsAsync(userId);
        var homeCard = homeAccounts.First(a => a.Id == card.Id);
        Assert.Equal(73200m, homeCard.Balance);

        // 7. Wealth / Net worth matches
        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(73200m, wealth.TotalAssetsValue);
    }

    [Fact]
    public async Task NoSavedPrice_PartialSell_RecalculatesRemainingCostBasis_NoFakePnL()
    {
        var userId = "no-price-partial-sell-user";

        // No market price available in quotes or cache
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>()))
            .ReturnsAsync(0m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync(It.IsAny<string>()))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                Source = "unavailable",
                UpdatedAt = DateTime.UtcNow
            });

        // 1. Buy 15g of 14k @ 2000 EGP/g (cost basis = 30,000 EGP)
        var card = await _sut.CreateAccountAsync(userId, new CreateAccountDto
        {
            Name = "Unpriced Karat Card",
            Type = "gold",
            Currency = "EGP",
            MetalWeightGrams = 15m,
            MetalKarat = "14",
            MetalPurchasePricePerGram = 2000m
        });

        // Initial balance: 30,000 EGP
        var initialAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.Equal(30000m, initialAcc!.Balance);

        var initialDetails = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(initialDetails);
        Assert.Equal(30000m, initialDetails.CurrentEstimatedValue);
        Assert.Equal("cost_basis", initialDetails.OverallValuationMethod);
        Assert.Null(initialDetails.UnrealizedGainLoss); // NO misleading PnL!

        // 2. Sell 5g @ 2100 EGP/g (leaving 10g)
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "14",
            WeightGrams = 5m,
            PricePerGram = 2100m
        });

        // 3. Balance must recalculate to remaining cost basis: 10g * 2000 = 20,000 EGP
        // Must NOT keep the old 30,000 EGP balance!
        var updatedAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(updatedAcc);
        Assert.Equal(10m, updatedAcc.MetalWeightGrams);
        Assert.Equal(20000m, updatedAcc.Balance);

        var updatedDetails = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(updatedDetails);
        Assert.Equal(10m, updatedDetails.TotalWeightGrams);
        Assert.Equal(20000m, updatedDetails.CurrentEstimatedValue);
        Assert.Equal("cost_basis", updatedDetails.OverallValuationMethod);
        Assert.Null(updatedDetails.UnrealizedGainLoss);

        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(20000m, wealth.TotalAssetsValue);

        // 4. Sell the entire remaining 10g
        await _sut.AddMetalTransactionAsync(card.Id, userId, new CreateMetalTransactionDto
        {
            Type = "Sell",
            Karat = "14",
            WeightGrams = 10m,
            PricePerGram = 2100m
        });

        // 5. Total weight is zero -> balance is definitively 0
        var finalAcc = await _sut.GetAccountByIdAsync(card.Id, userId);
        Assert.NotNull(finalAcc);
        Assert.Equal(0m, finalAcc.MetalWeightGrams);
        Assert.Equal(0m, finalAcc.Balance);

        var finalDetails = await _sut.GetMetalAccountDetailsAsync(card.Id, userId);
        Assert.NotNull(finalDetails);
        Assert.Equal(0m, finalDetails.TotalWeightGrams);
        Assert.Equal(0m, finalDetails.CurrentEstimatedValue);
        Assert.Equal("zero", finalDetails.OverallValuationMethod);

        var finalWealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(0m, finalWealth.TotalAssetsValue);
    }

    [Fact]
    public async Task WeightUnchanged_PriceBecomesUnavailable_OldBalanceDiffersFromKaratSum_CardRevaluesToKaratSum_AndMatchesHomeAndWealth()
    {
        var userId = "unchanged-weight-diff-balance-user";

        // Create an existing card with 10g weight and an OLD balance of 50,000 EGP
        // (which differs from the actual purchase cost basis of 35,000 EGP)
        var existingCard = new Account
        {
            Id = 777,
            UserId = userId,
            Name = "My Stored Gold",
            Type = "gold",
            Currency = "EGP",
            Balance = 50000m,
            MetalWeightGrams = 10m,
            MetalKarat = "21"
        };
        _accountsDb.Add(existingCard);

        _metalTxsDb.Add(new AccountMetalTransaction
        {
            Id = 888,
            AccountId = existingCard.Id,
            UserId = userId,
            Type = "Buy",
            Karat = "21",
            WeightGrams = 10m,
            PricePerGram = 3500m,
            TotalAmount = 35000m,
            Currency = "EGP",
            ExchangeRateToAccountCurrency = 1.0m,
            TransactionDate = DateTime.UtcNow.AddMonths(-2)
        });

        // Price outage: no market price or cached price is available
        _metalsServiceMock.Setup(m => m.GetMetalPricePerGramAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>()))
            .ReturnsAsync(0m);
        _metalsServiceMock.Setup(m => m.GetLiveMetalQuotesAsync(It.IsAny<string>()))
            .ReturnsAsync(new MetalPriceQuotesDto
            {
                Currency = "EGP",
                IsLive = false,
                Source = "unavailable",
                UpdatedAt = DateTime.UtcNow.AddDays(-3)
            });

        // 1. Verify Details Modal:
        // Weight has NOT changed (still 10g), but price is unavailable and old balance (50k) differed.
        // Card CurrentEstimatedValue MUST equal the sum of karat valuations (10g @ 3500 = 35,000 EGP),
        // NEVER retaining the arbitrary old 50,000 EGP balance!
        var details = await _sut.GetMetalAccountDetailsAsync(existingCard.Id, userId);
        Assert.NotNull(details);
        Assert.Equal(10m, details.TotalWeightGrams);
        Assert.Equal(35000m, details.CurrentEstimatedValue);
        Assert.Equal("cost_basis", details.OverallValuationMethod);
        Assert.Null(details.UnrealizedGainLoss); // NO misleading PnL when valued at cost basis

        // Karat breakdown check
        Assert.Single(details.KaratBreakdown);
        var kb = details.KaratBreakdown[0];
        Assert.Equal("21", kb.Karat);
        Assert.Equal(10m, kb.WeightGrams);
        Assert.Equal(35000m, kb.CurrentValue);
        Assert.Equal("cost_basis", kb.ValuationMethod);
        Assert.Null(kb.UnrealizedGainLoss);

        // Card value MUST match the sum of karat valuations exactly
        var sumOfKarats = details.KaratBreakdown.Sum(k => k.CurrentValue ?? 0);
        Assert.Equal(details.CurrentEstimatedValue, sumOfKarats);

        // 2. Verify Home Screen (GetAccountsAsync) matches 35,000 EGP
        var homeAccounts = await _sut.GetAccountsAsync(userId);
        var homeCard = homeAccounts.First(a => a.Id == existingCard.Id);
        Assert.Equal(35000m, homeCard.Balance);
        Assert.Equal(10m, homeCard.MetalWeightGrams);

        // 3. Verify Wealth / Net Worth (GetTotalWealthSummaryAsync) matches 35,000 EGP
        var wealth = await _sut.GetTotalWealthSummaryAsync(userId);
        Assert.Equal(35000m, wealth.TotalAssetsValue);
        Assert.Equal(35000m, wealth.NetWorth);

        // 4. Verify Single Account Query (GetAccountByIdAsync) matches 35,000 EGP
        var singleAcc = await _sut.GetAccountByIdAsync(existingCard.Id, userId);
        Assert.NotNull(singleAcc);
        Assert.Equal(35000m, singleAcc.Balance);
        Assert.Equal(10m, singleAcc.MetalWeightGrams);
    }
}
