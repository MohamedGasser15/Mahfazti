using Microsoft.Extensions.Logging;
using Moq;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;

namespace Mahfazti.UnitTests.Services;

public class WalletServiceTests
{
    private readonly Mock<IRepository<WalletTransaction>> _txRepoMock;
    private readonly Mock<IRepository<Category>> _catRepoMock;
    private readonly Mock<IRepository<Account>> _accountRepoMock;
    private readonly Mock<ILogger<WalletService>> _loggerMock;
    private readonly WalletService _sut;

    public WalletServiceTests()
    {
        _txRepoMock = new Mock<IRepository<WalletTransaction>>();
        _catRepoMock = new Mock<IRepository<Category>>();
        _accountRepoMock = new Mock<IRepository<Account>>();
        _accountRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<Account, bool>>>(),
                It.IsAny<string>(), It.IsAny<bool>(), null, null, default))
            .ReturnsAsync(new List<Account>());
        _loggerMock = new Mock<ILogger<WalletService>>();
        _sut = new WalletService(_txRepoMock.Object, _catRepoMock.Object, _accountRepoMock.Object, _loggerMock.Object);
    }

    [Fact]
    public async Task UpdateBalanceAdjustmentMetadataAsync_ChangesOnlyTextAndDate()
    {
        var transaction = new WalletTransaction
        {
            Id = 7, UserId = "user1", AccountId = 1, ToAccountId = 2,
            Title = "Initial Balance", Description = "Old note", Amount = 200m,
            Type = "Transfer", Currency = "EGP", Tags = "opening_balance,balance_adjustment",
            TransactionDate = new DateTime(2026, 12, 14, 10, 0, 0, DateTimeKind.Utc)
        };
        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string>(), It.IsAny<bool>(), default))
            .ReturnsAsync(transaction);

        var result = await _sut.UpdateBalanceAdjustmentMetadataAsync(7, "user1",
            new UpdateBalanceAdjustmentMetadataDto
            {
                Title = "Opening wallet", Description = "Updated note",
                TransactionDate = new DateTime(2026, 12, 15, 10, 0, 0, DateTimeKind.Utc)
            });

        Assert.Equal("Opening wallet", result.Title);
        Assert.Equal("Updated note", result.Description);
        Assert.Equal(200m, result.Amount);
        Assert.Equal(1, result.AccountId);
        Assert.Equal(2, result.ToAccountId);
        Assert.Equal("opening_balance,balance_adjustment", result.Tags);
        Assert.Equal(15, result.TransactionDate.Day);
        _accountRepoMock.Verify(x => x.UpdateAsync(It.IsAny<Account>(), default), Times.Never);
        _txRepoMock.Verify(x => x.UpdateAsync(transaction, default), Times.Once);
    }

    [Fact]
    public async Task UpdateBalanceAdjustmentMetadataAsync_RejectsOrdinaryTransaction()
    {
        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string>(), It.IsAny<bool>(), default))
            .ReturnsAsync(new WalletTransaction
            {
                Id = 8, UserId = "user1", Title = "Coffee", Amount = 20m,
                Type = "Withdrawal", TransactionDate = DateTime.UtcNow
            });

        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            _sut.UpdateBalanceAdjustmentMetadataAsync(8, "user1",
                new UpdateBalanceAdjustmentMetadataDto
                {
                    Title = "Changed", TransactionDate = DateTime.UtcNow
                }));
        _txRepoMock.Verify(x => x.UpdateAsync(It.IsAny<WalletTransaction>(), default), Times.Never);
    }

    [Theory]
    [InlineData(101, 0)]
    [InlineData(100, 1)]
    public async Task TransferAsync_RejectsAmountAndFeeAboveSourceBalance_WithoutWriting(
        decimal amount, decimal fee)
    {
        var source = new Account { Id = 1, UserId = "user1", Name = "Main Wallet", Type = "cash", Currency = "EGP", Balance = 100m };
        var destination = new Account { Id = 2, UserId = "user1", Name = "Other Wallet", Type = "cash", Currency = "EGP", Balance = 20m };
        _accountRepoMock.SetupSequence(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<Account, bool>>>(),
                null, true, default))
            .ReturnsAsync(source)
            .ReturnsAsync(destination);

        var error = await Assert.ThrowsAsync<InvalidOperationException>(() =>
            _sut.TransferAsync("user1", new TransferRequestDto
            {
                FromAccountId = source.Id,
                ToAccountId = destination.Id,
                Amount = amount,
                TransferFee = fee
            }));

        Assert.Contains("Insufficient balance", error.Message);
        Assert.Equal(100m, source.Balance);
        Assert.Equal(20m, destination.Balance);
        _accountRepoMock.Verify(x => x.UpdateAsync(It.IsAny<Account>(), default), Times.Never);
        _txRepoMock.Verify(x => x.CreateAsync(It.IsAny<WalletTransaction>(), default), Times.Never);
    }

    [Fact]
    public async Task GetBalanceAsync_WithTransactions_ShouldCalculateCorrectly()
    {
        var userId = "user1";
        var transactions = new List<WalletTransaction>
        {
            new() { UserId = userId, Type = "Deposit", Amount = 1000, IsDeleted = false },
            new() { UserId = userId, Type = "Deposit", Amount = 500, IsDeleted = false },
            new() { UserId = userId, Type = "Withdrawal", Amount = 300, IsDeleted = false },
            new() { UserId = userId, Type = "Withdrawal", Amount = 200, IsDeleted = false },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.Is<string?>(s => s == null || s == "Category"), false, null, null, default))
            .ReturnsAsync(transactions);

        var result = await _sut.GetBalanceAsync(userId);

        Assert.Equal(1500m, result.TotalDeposits);
        Assert.Equal(500m, result.TotalWithdrawals);
        Assert.Equal(1000m, result.TotalBalance);
    }

    [Fact]
    public async Task GetBalanceAsync_WithNoTransactions_ShouldReturnZero()
    {
        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                null, false, null, null, default))
            .ReturnsAsync(new List<WalletTransaction>());

        var result = await _sut.GetBalanceAsync("user1");

        Assert.Equal(0, result.TotalBalance);
        Assert.Equal(0, result.TotalDeposits);
        Assert.Equal(0, result.TotalWithdrawals);
    }

    [Fact]
    public async Task GetHomeDataAsync_ShouldReturnBalanceAndRecentTransactions()
    {
        var userId = "user1";
        var transactions = new List<WalletTransaction>
        {
            new() { Id = 1, UserId = userId, Type = "Deposit", Amount = 500, Title = "Income", TransactionDate = DateTime.UtcNow, IsDeleted = false, Category = new Category { Id = 1, NameAr = "راتب", NameEn = "Salary" } },
            new() { Id = 2, UserId = userId, Type = "Withdrawal", Amount = 100, Title = "Food", TransactionDate = DateTime.UtcNow.AddHours(-1), IsDeleted = false, Category = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" } },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.Is<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(e => true),
                It.Is<string?>(s => s == null || s == "Category"), false, null, null, default))
            .ReturnsAsync(transactions);

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string?>(),
                false,
                It.IsAny<System.Func<IQueryable<WalletTransaction>, IOrderedQueryable<WalletTransaction>>?>(),
                5,
                default))
            .ReturnsAsync(transactions.OrderByDescending(t => t.TransactionDate).Take(5).ToList());

        var result = await _sut.GetHomeDataAsync(userId);

        Assert.NotNull(result);
        Assert.Equal(2, result.TotalTransactionCount);
        Assert.Equal(400m, result.Balance.TotalBalance);
    }

    [Fact]
    public async Task GetHomeDataAsync_WithCustomDates_ShouldFilterTransactions()
    {
        var userId = "user1";
        var from = new DateTime(2026, 10, 1, 0, 0, 0, DateTimeKind.Utc);
        var to = new DateTime(2026, 10, 31, 23, 59, 59, DateTimeKind.Utc);

        var octTx = new List<WalletTransaction>
        {
            new() { Id = 1, UserId = userId, Type = "Deposit", Amount = 1000, TransactionDate = new DateTime(2026, 10, 10, 0, 0, 0, DateTimeKind.Utc), IsDeleted = false },
            new() { Id = 2, UserId = userId, Type = "Withdrawal", Amount = 250, TransactionDate = new DateTime(2026, 10, 12, 0, 0, 0, DateTimeKind.Utc), IsDeleted = false }
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.Is<string?>(s => s == null || s == "Category"), false, null, null, default))
            .ReturnsAsync(octTx);

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string?>(),
                false,
                It.IsAny<System.Func<IQueryable<WalletTransaction>, IOrderedQueryable<WalletTransaction>>?>(),
                5,
                default))
            .ReturnsAsync(octTx);

        var result = await _sut.GetHomeDataAsync(userId, null, from, to);

        Assert.NotNull(result);
        Assert.Equal(2, result.TotalTransactionCount);
        Assert.Equal(1000m, result.Balance.TotalDeposits);
        Assert.Equal(250m, result.Balance.TotalWithdrawals);
    }

    [Fact]
    public async Task GetTransactionByIdAsync_WhenExists_ShouldReturnTransaction()
    {
        var tx = new WalletTransaction
        {
            Id = 1, UserId = "user1", Title = "Test", Amount = 100, Type = "Withdrawal",
            IsDeleted = false, Category = new Category { Id = 1, NameAr = "طعام", NameEn = "Food" }
        };

        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string>(), false, default))
            .ReturnsAsync(tx);

        var result = await _sut.GetTransactionByIdAsync(1, "user1");

        Assert.NotNull(result);
        Assert.Equal(100, result.Amount);
        Assert.Equal("Food", result.CategoryNameEn);
    }

    [Fact]
    public async Task GetTransactionByIdAsync_WhenNotExists_ShouldReturnNull()
    {
        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string>(), false, default))
            .ReturnsAsync((WalletTransaction?)null);

        var result = await _sut.GetTransactionByIdAsync(999, "user1");

        Assert.Null(result);
    }

    [Fact]
    public async Task AddTransactionAsync_ShouldCreateAndReturnTransaction()
    {
        var userId = "user1";
        var dto = new AddTransactionDto { Amount = 200, Type = "Withdrawal", CategoryId = 1, Description = "Lunch" };
        var category = new Category { Id = 1, NameAr = "طعام", NameEn = "Food" };

        _catRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<Category, bool>>>(),
                null, false, default))
            .ReturnsAsync(category);

        WalletTransaction? created = null;
        _txRepoMock.Setup(x => x.CreateAsync(It.IsAny<WalletTransaction>(), default))
            .Callback<WalletTransaction, CancellationToken>((tx, _) => { tx.Id = 1; created = tx; })
            .Returns(Task.CompletedTask);

        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, default))
            .ReturnsAsync(() => created!);

        var result = await _sut.AddTransactionAsync(userId, dto);

        Assert.NotNull(result);
        Assert.Equal(200, result.Amount);
        Assert.Equal("Withdrawal", result.Type);
    }

    [Fact]
    public async Task DeleteTransactionAsync_WhenExists_ShouldSoftDelete()
    {
        var tx = new WalletTransaction { Id = 1, UserId = "user1", IsDeleted = false };
        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                null, true, default))
            .ReturnsAsync(tx);
        _txRepoMock.Setup(x => x.SaveAsync(default)).Returns(Task.CompletedTask);

        var result = await _sut.DeleteTransactionAsync(1, "user1");

        Assert.True(result);
        Assert.True(tx.IsDeleted);
    }

    [Fact]
    public async Task DeleteTransactionAsync_WhenNotExists_ShouldReturnFalse()
    {
        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                null, true, default))
            .ReturnsAsync((WalletTransaction?)null);

        var result = await _sut.DeleteTransactionAsync(999, "user1");

        Assert.False(result);
    }

    [Fact]
    public async Task UpdateTransactionAsync_WhenExists_ShouldUpdate()
    {
        var existing = new WalletTransaction
        {
            Id = 1, UserId = "user1", Title = "Old", Amount = 50, Type = "Withdrawal",
            CategoryId = 1, IsDeleted = false
        };

        var dto = new AddTransactionDto { Amount = 100, Type = "Withdrawal", CategoryId = 2, Description = "Updated" };
        var category = new Category { Id = 2, NameAr = "مواصلات", NameEn = "Transport" };

        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                null, true, default))
            .ReturnsAsync(existing);

        _catRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<Category, bool>>>(),
                null, false, default))
            .ReturnsAsync(category);

        _txRepoMock.Setup(x => x.SaveAsync(default)).Returns(Task.CompletedTask);

        _txRepoMock.Setup(x => x.GetAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, default))
            .ReturnsAsync(existing);
        existing.Category = category;

        var result = await _sut.UpdateTransactionAsync(1, "user1", dto);

        Assert.NotNull(result);
        Assert.Equal("Transport", result.CategoryNameEn);
    }

    [Fact]
    public async Task GetTransactionsAsync_WithFilters_ShouldFilterCorrectly()
    {
        var userId = "user1";
        var filter = new TransactionFilterDto { Type = "Withdrawal", Page = 1, PageSize = 10 };

        var allTxs = new List<WalletTransaction>
        {
            new() { Id = 1, UserId = userId, Type = "Withdrawal", Amount = 100, IsDeleted = false, TransactionDate = DateTime.UtcNow },
            new() { Id = 2, UserId = userId, Type = "Deposit", Amount = 300, IsDeleted = false, TransactionDate = DateTime.UtcNow },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                null, false, null, null, default))
            .ReturnsAsync(allTxs);

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string>(),
                false,
                It.IsAny<System.Func<IQueryable<WalletTransaction>, IOrderedQueryable<WalletTransaction>>?>(),
                null,
                default))
            .ReturnsAsync(allTxs.OrderByDescending(t => t.TransactionDate).ToList());

        var result = await _sut.GetTransactionsAsync(userId, filter);

        Assert.NotNull(result);
        Assert.Equal(2, result.TotalCount);
    }

    [Fact]
    public async Task GetSummaryAsync_ShouldAggregateCorrectly()
    {
        var userId = "user1";
        var transactions = new List<WalletTransaction>
        {
            new() { UserId = userId, Type = "Deposit", Amount = 1000, IsDeleted = false, TransactionDate = DateTime.UtcNow, CategoryId = 1, Category = new Category { Id = 1, NameAr = "راتب", NameEn = "Salary" } },
            new() { UserId = userId, Type = "Deposit", Amount = 200, IsDeleted = false, TransactionDate = DateTime.UtcNow, CategoryId = 1, Category = new Category { Id = 1, NameAr = "راتب", NameEn = "Salary" } },
            new() { UserId = userId, Type = "Withdrawal", Amount = 300, IsDeleted = false, TransactionDate = DateTime.UtcNow, CategoryId = 2, Category = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" } },
            new() { UserId = userId, Type = "Withdrawal", Amount = 150, IsDeleted = false, TransactionDate = DateTime.UtcNow, CategoryId = 3, Category = new Category { Id = 3, NameAr = "مواصلات", NameEn = "Transport" } },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, null, null, default))
            .ReturnsAsync(transactions);

        var result = await _sut.GetSummaryAsync(userId, null, null);

        var dict = ((object)result).GetType().GetProperties()
            .ToDictionary(p => p.Name, p => p.GetValue(result));

        Assert.Equal(1200m, dict["TotalIncome"]);
        Assert.Equal(450m, dict["TotalExpenses"]);
        Assert.Equal(750m, dict["NetSavings"]);
        Assert.Equal(4, dict["TransactionCount"]);
    }

    [Fact]
    public async Task GetSummaryAsync_ReconcilesFeesRefundsExcludedTagsAndPartialCurrencies()
    {
        var userId = "user1";
        var now = DateTime.UtcNow;
        var transactions = new List<WalletTransaction>
        {
            // EGP expense 300 + 20 fee in Food (cat 2) = 320
            new() { UserId = userId, Type = "Withdrawal", Amount = 300m, TransferFee = 20m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" } },
            // Refund 50 EGP in Food -> Food net = 270
            new() { UserId = userId, Type = "Deposit", Amount = 50m, Tags = "refund", Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" } },
            // USD expense 10 * 50 = 500 EGP in Shopping (cat 3)
            new() { UserId = userId, Type = "Withdrawal", Amount = 10m, Currency = "USD", ExchangeRate = 50m, IsDeleted = false, TransactionDate = now, CategoryId = 3, Category = new Category { Id = 3, NameAr = "تسوق", NameEn = "Shopping" } },
            // EUR expense 25 with missing rate (0) -> excluded, marked partial
            new() { UserId = userId, Type = "Withdrawal", Amount = 25m, Currency = "EUR", ExchangeRate = 0m, IsDeleted = false, TransactionDate = now, CategoryId = 3, Category = new Category { Id = 3, NameAr = "تسوق", NameEn = "Shopping" } },
            // Transfer principal 1000 excluded, TransferFee 15 EGP counted once under Transfer Fees (-1)
            new() { UserId = userId, Type = "Transfer", Amount = 1000m, TransferFee = 15m, Currency = "EGP", IsDeleted = false, TransactionDate = now },
            // balance_adjustment excluded from both total and categories
            new() { UserId = userId, Type = "Withdrawal", Amount = 999m, Tags = "balance_adjustment", Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" } },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, null, null, default))
            .ReturnsAsync(transactions);

        var result = await _sut.GetSummaryAsync(userId, null, null);
        var dict = ((object)result).GetType().GetProperties()
            .ToDictionary(p => p.Name, p => p.GetValue(result));

        // 270 (Food) + 500 (Shopping) + 15 (Transfer Fees) = 785
        var totalExpenses = (decimal)dict["TotalExpenses"]!;
        var byCat = ((System.Collections.IEnumerable)dict["ExpensesByCategory"]!)
            .Cast<object>()
            .Select(item => item.GetType().GetProperties().ToDictionary(p => p.Name, p => p.GetValue(item)))
            .ToList();

        Assert.Equal(785m, totalExpenses);
        Assert.Equal(totalExpenses, byCat.Sum(c => (decimal)c["Total"]!));
        Assert.Equal(0m, dict["TotalIncome"]);
        Assert.Equal("EGP", dict["BaseCurrency"]);
        Assert.Equal("partial", dict["ConversionStatus"]);
        var unconverted = (List<string>)dict["UnconvertedCurrencies"]!;
        Assert.Single(unconverted);
        Assert.Equal("EUR", unconverted[0]);
    }

    [Fact]
    public async Task GetSummaryAsync_CountsDepositWithoutRefundTagAsIncome_AndClampsExplicitRefundAtZero()
    {
        var userId = "user1";
        var now = DateTime.UtcNow;
        var foodCat = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" };
        var transportCat = new Category { Id = 3, NameAr = "مواصلات", NameEn = "Transport" };

        var transactions = new List<WalletTransaction>
        {
            // Food: 300 + 20 fee = 320 expense; 50 Deposit (NO "refund" tag) + 30 Deposit ("refunded" non-exact tag) = 80 income
            new() { UserId = userId, Type = "Withdrawal", Amount = 300m, TransferFee = 20m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = foodCat },
            new() { UserId = userId, Type = "Deposit", Amount = 50m, Tags = null, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = foodCat },
            new() { UserId = userId, Type = "Deposit", Amount = 30m, Tags = "refunded", Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = foodCat },
            // Transport: 100 - 300 Deposit (explicit "refund" tag) = clamped at 0
            new() { UserId = userId, Type = "Withdrawal", Amount = 100m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 3, Category = transportCat },
            new() { UserId = userId, Type = "Deposit", Amount = 300m, Tags = "refund", Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 3, Category = transportCat },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, null, null, default))
            .ReturnsAsync(transactions);

        var result = await _sut.GetSummaryAsync(userId, null, null);
        var dict = ((object)result).GetType().GetProperties()
            .ToDictionary(p => p.Name, p => p.GetValue(result));

        Assert.Equal(320m, dict["TotalExpenses"]);
        Assert.Equal(80m, dict["TotalIncome"]);
        var byCat = ((System.Collections.IEnumerable)dict["ExpensesByCategory"]!)
            .Cast<object>()
            .Select(item => item.GetType().GetProperties().ToDictionary(p => p.Name, p => p.GetValue(item)))
            .ToList();
        Assert.Single(byCat);
        Assert.Equal(2, byCat[0]["CategoryId"]);
        Assert.Equal(320m, byCat[0]["Total"]);
        Assert.Equal(320m, byCat[0]["GrossTotal"]);
        Assert.Equal(0m, byCat[0]["RefundTotal"]);
    }

    [Fact]
    public async Task GetSummaryAsync_AccountScope_AttributesTransferFeeToSourceOnly_AndExcludesNonOperating()
    {
        var userId = "user1";
        var now = new DateTime(2026, 12, 10, 12, 0, 0, DateTimeKind.Utc);
        var salaryCat = new Category { Id = 1, NameAr = "راتب", NameEn = "Salary" };
        var foodCat = new Category { Id = 2, NameAr = "طعام", NameEn = "Food" };

        // Cash (AccountId=1): Income 15,000, Expense 250, Refund 50 -> Net Out 200, In 15,000, Kept 14,800
        // Bank (AccountId=2): Income 8,000, Expense 1,000, Transfer Bank->Cash 5,000 (fee 25), CC Repayment 1,200 (fee 10)
        //   -> Net Out 1,035 (1,000 + 25 + 10), In 8,000, Kept 6,965
        // Excluded: opening_balance, balance_adjustment, asset_sale, goal_top_up (Transfer)
        var transactions = new List<WalletTransaction>
        {
            new() { Id = 1, UserId = userId, AccountId = 1, Type = "Income", Amount = 15000m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 1, Category = salaryCat },
            new() { Id = 2, UserId = userId, AccountId = 1, Type = "Expense", Amount = 250m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = foodCat },
            new() { Id = 3, UserId = userId, AccountId = 1, Type = "Deposit", Amount = 50m, Tags = "refund", Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = foodCat },

            new() { Id = 4, UserId = userId, AccountId = 2, Type = "Income", Amount = 8000m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 1, Category = salaryCat },
            new() { Id = 5, UserId = userId, AccountId = 2, Type = "Expense", Amount = 1000m, Currency = "EGP", IsDeleted = false, TransactionDate = now, CategoryId = 2, Category = foodCat },
            // Transfer Bank (2) -> Cash (1) with fee 25: principal excluded; fee belongs ONLY to Bank (2), NOT Cash (1)
            new() { Id = 6, UserId = userId, AccountId = 2, ToAccountId = 1, Type = "Transfer", Amount = 5000m, TransferFee = 25m, Currency = "EGP", IsDeleted = false, TransactionDate = now },
            // Credit card repayment from Bank (2) -> Card (3) with fee 10
            new() { Id = 7, UserId = userId, AccountId = 2, ToAccountId = 3, Type = "Transfer", Amount = 1200m, TransferFee = 10m, Tags = "cc_repayment", Currency = "EGP", IsDeleted = false, TransactionDate = now },

            // Non-operating excluded transactions
            new() { Id = 8, UserId = userId, AccountId = 1, Type = "Deposit", Amount = 4000m, Tags = "opening_balance", Currency = "EGP", IsDeleted = false, TransactionDate = now },
            new() { Id = 9, UserId = userId, AccountId = 1, Type = "Deposit", Amount = 900m, Tags = "asset_sale", Currency = "EGP", IsDeleted = false, TransactionDate = now },
            new() { Id = 10, UserId = userId, AccountId = 2, Type = "Withdrawal", Amount = 500m, Tags = "balance_adjustment", Currency = "EGP", IsDeleted = false, TransactionDate = now },
            new() { Id = 11, UserId = userId, AccountId = 2, Type = "Transfer", Amount = 700m, Tags = "goal:1;goal_top_up", Currency = "EGP", IsDeleted = false, TransactionDate = now },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, null, null, default))
            .ReturnsAsync((
                System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>> filter,
                string? _, bool _,
                System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>? _,
                int? _, System.Threading.CancellationToken _) =>
                transactions.Where(filter.Compile()).ToList());

        static Dictionary<string, object?> ToDict(object res) =>
            res.GetType().GetProperties().ToDictionary(p => p.Name, p => p.GetValue(res));

        // 1. Cash only (AccountId = 1)
        var cash = ToDict(await _sut.GetSummaryAsync(userId, null, null, accountId: 1));
        Assert.Equal(15000m, cash["TotalIncome"]);
        Assert.Equal(200m, cash["TotalExpenses"]);
        Assert.Equal(14800m, cash["NetSavings"]);

        // 2. Bank only (AccountId = 2)
        var bank = ToDict(await _sut.GetSummaryAsync(userId, null, null, accountId: 2));
        Assert.Equal(8000m, bank["TotalIncome"]);
        Assert.Equal(1035m, bank["TotalExpenses"]);
        Assert.Equal(6965m, bank["NetSavings"]);

        // 3. All Accounts (accountId = null)
        var all = ToDict(await _sut.GetSummaryAsync(userId, null, null, accountId: null));
        Assert.Equal(23000m, all["TotalIncome"]);
        Assert.Equal(1235m, all["TotalExpenses"]);
        Assert.Equal(21765m, all["NetSavings"]);
    }

    [Fact]
    public async Task GetHomeDataAsync_SingleAccount_DoesNotCountInternalTransferPrincipalAsSpending()
    {
        var userId = "user1";
        var now = DateTime.UtcNow;
        var transactions = new List<WalletTransaction>
        {
            new() { Id = 1, UserId = userId, AccountId = 1, Type = "Expense", Amount = 39014m, Currency = "EGP", IsDeleted = false, TransactionDate = now },
            new() { Id = 2, UserId = userId, AccountId = 1, ToAccountId = 2, Type = "Transfer", Amount = 42877m, TransferFee = 10m, Currency = "EGP", IsDeleted = false, TransactionDate = now },
            new() { Id = 3, UserId = userId, AccountId = 1, Type = "Income", Amount = 5000m, Currency = "EGP", IsDeleted = false, TransactionDate = now },
            new() { Id = 4, UserId = userId, AccountId = 1, Type = "Withdrawal", Amount = 10000m, Tags = "asset_purchase", Currency = "EGP", IsDeleted = false, TransactionDate = now },
        };

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.Is<string?>(s => s == null || s == "Category"), false, null, null, default))
            .ReturnsAsync((
                System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>> filter,
                string? _, bool _,
                System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>? _,
                int? _, System.Threading.CancellationToken _) =>
                transactions.Where(filter.Compile()).ToList());

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.IsAny<string?>(), false,
                It.IsAny<System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>?>(),
                5, default))
            .ReturnsAsync(transactions.Take(4).ToList());

        var result = await _sut.GetHomeDataAsync(userId, accountId: 1);

        Assert.Equal(39024m, result.Balance.TotalWithdrawals); // 39,014 expense + 10 transfer fee (NOT +42,877 transfer principal)
        Assert.Equal(5000m, result.Balance.TotalDeposits);
    }

    [Fact]
    public async Task GetTransactionsAsync_ReturnsPaginationIndependentTotalsUsingAccountingRules()
    {
        var userId = "user1";
        var now = DateTime.UtcNow;
        var transactions = Enumerable.Range(1, 25)
            .Select(i => new WalletTransaction
            {
                Id = i,
                UserId = userId,
                AccountId = 1,
                Type = "Expense",
                Amount = 100m,
                Currency = "EGP",
                IsDeleted = false,
                TransactionDate = now.AddMinutes(-i),
            })
            .ToList();
        transactions.Add(new WalletTransaction
        {
            Id = 26,
            UserId = userId,
            AccountId = 1,
            Type = "Income",
            Amount = 5000m,
            Currency = "EGP",
            IsDeleted = false,
            TransactionDate = now,
        });
        transactions.Add(new WalletTransaction
        {
            Id = 27,
            UserId = userId,
            AccountId = 1,
            Type = "Withdrawal",
            Amount = 99999m,
            Tags = "asset_purchase",
            Currency = "EGP",
            IsDeleted = false,
            TransactionDate = now,
        });
        transactions.Add(new WalletTransaction
        {
            Id = 28, UserId = userId, AccountId = 1, Type = "Expense",
            Amount = 100m, Currency = "USD", ExchangeRate = 0m,
            TransactionDate = now, IsDeleted = false,
        });
        transactions.Add(new WalletTransaction
        {
            Id = 29, UserId = userId, AccountId = 1, Type = "Expense",
            Amount = 2m, Currency = "USD", ExchangeRate = 50m,
            TransactionDate = now, IsDeleted = false,
        });

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                It.Is<string?>(s => s == null || s == "Category"), false, null, null, default))
            .ReturnsAsync((
                System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>> filter,
                string? _, bool _,
                System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>? _,
                int? _, System.Threading.CancellationToken _) =>
                transactions.Where(filter.Compile()).ToList());

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category,Account,ToAccount", false,
                It.IsAny<System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>?>(),
                null, default))
            .ReturnsAsync((
                System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>> filter,
                string? _, bool _,
                System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>? _,
                int? _, System.Threading.CancellationToken _) =>
                transactions.Where(filter.Compile()).ToList());

        var page1 = await _sut.GetTransactionsAsync(userId, new TransactionFilterDto { Page = 1, PageSize = 20 });
        var page2 = await _sut.GetTransactionsAsync(userId, new TransactionFilterDto { Page = 2, PageSize = 20 });

        Assert.Equal(20, page1.Transactions.Count);
        Assert.Equal(9, page2.Transactions.Count);
        Assert.Equal(2600m, page1.TotalSpent);
        Assert.Equal(5000m, page1.TotalReceived);
        Assert.Equal(page1.TotalSpent, page2.TotalSpent);
        Assert.Equal(page1.TotalReceived, page2.TotalReceived);
        Assert.Equal(new[] { "USD" }, page1.UnconvertedCurrencies);
        Assert.Equal(page1.UnconvertedCurrencies, page2.UnconvertedCurrencies);
    }

    [Fact]
    public async Task GetHomeDataAsync_And_GetTransactionsAsync_RefundOnExpenseCategory_And_TransferFee_Match()
    {
        var userId = "user-refund-parity";
        var now = DateTime.UtcNow;
        var monthStart = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc);
        var monthEnd = monthStart.AddMonths(1).AddTicks(-1);

        var expenseCat = new Category { Id = 1, NameEn = "Food", NameAr = "طعام" };
        var incomeCat = new Category { Id = 2, NameEn = "Salary", NameAr = "راتب" };

        var transactions = new List<WalletTransaction>
        {
            new WalletTransaction
            {
                Id = 1, UserId = userId, AccountId = 2, CategoryId = 2, Category = incomeCat,
                Type = "Deposit", Amount = 5000m, Currency = "EGP", ExchangeRate = 1m,
                IsDeleted = false, TransactionDate = monthStart.AddDays(1)
            },
            new WalletTransaction
            {
                Id = 2, UserId = userId, AccountId = 2, CategoryId = 1, Category = expenseCat,
                Type = "Withdrawal", Amount = 1700m, Currency = "EGP", ExchangeRate = 1m,
                IsDeleted = false, TransactionDate = monthStart.AddDays(2)
            },
            new WalletTransaction
            {
                Id = 3, UserId = userId, AccountId = 2, CategoryId = 1, Category = expenseCat,
                Type = "Deposit", Amount = 200m, Currency = "EGP", ExchangeRate = 1m,
                IsDeleted = false, TransactionDate = monthStart.AddDays(3)
            },
            new WalletTransaction
            {
                Id = 4, UserId = userId, AccountId = 2, ToAccountId = 1,
                Type = "Transfer", Amount = 500m, TransferFee = 25m, Currency = "EGP", ExchangeRate = 1m,
                IsDeleted = false, TransactionDate = monthStart.AddDays(4)
            },
            new WalletTransaction
            {
                Id = 5, UserId = userId, AccountId = 1, CategoryId = 1, Category = expenseCat,
                Type = "Withdrawal", Amount = 300m, Currency = "EGP", ExchangeRate = 1m,
                IsDeleted = false, TransactionDate = monthStart.AddDays(4)
            },
        };

        _accountRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<Account, bool>>>(),
                null, false, null, null, default))
            .ReturnsAsync(new List<Account>
            {
                new Account { Id = 1, UserId = userId, Name = "Main", Type = "cash", Currency = "EGP", Balance = 50500m },
                new Account { Id = 2, UserId = userId, Name = "Single", Type = "bank", Currency = "EGP", Balance = 12975m },
            });

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category", false, null, null, default))
            .ReturnsAsync((
                System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>> filter,
                string? _, bool _,
                System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>? _,
                int? _, System.Threading.CancellationToken _) =>
                transactions.Where(filter.Compile()).ToList());

        _txRepoMock.Setup(x => x.GetAllAsync(
                It.IsAny<System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>>>(),
                "Category,Account,ToAccount", false,
                It.IsAny<System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>?>(),
                It.IsAny<int?>(), default))
            .ReturnsAsync((
                System.Linq.Expressions.Expression<System.Func<WalletTransaction, bool>> filter,
                string? _, bool _,
                System.Func<System.Linq.IQueryable<WalletTransaction>, System.Linq.IOrderedQueryable<WalletTransaction>>? _,
                int? take, System.Threading.CancellationToken _) =>
                transactions.Where(filter.Compile()).Take(take ?? int.MaxValue).ToList());

        var homeAll = await _sut.GetHomeDataAsync(userId, null, monthStart, monthEnd);
        var txAll = await _sut.GetTransactionsAsync(userId, new TransactionFilterDto { FromDate = monthStart, ToDate = monthEnd });

        Assert.Equal(5200m, homeAll.Balance.TotalDeposits);
        Assert.Equal(2025m, homeAll.Balance.TotalWithdrawals);
        Assert.Equal(txAll.TotalReceived, homeAll.Balance.TotalDeposits);
        Assert.Equal(txAll.TotalSpent, homeAll.Balance.TotalWithdrawals);

        var homeSingle = await _sut.GetHomeDataAsync(userId, 2, monthStart, monthEnd);
        var txSingle = await _sut.GetTransactionsAsync(userId, new TransactionFilterDto { AccountId = 2, FromDate = monthStart, ToDate = monthEnd });

        Assert.Equal(5200m, homeSingle.Balance.TotalDeposits);
        Assert.Equal(1725m, homeSingle.Balance.TotalWithdrawals);
        Assert.Equal(txSingle.TotalReceived, homeSingle.Balance.TotalDeposits);
        Assert.Equal(txSingle.TotalSpent, homeSingle.Balance.TotalWithdrawals);
    }
}
