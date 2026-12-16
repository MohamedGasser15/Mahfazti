using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;

namespace Mahfazti.UnitTests.Services;

public class CategoryTypeRemovalParityTests
{
    private static Repository<T> CreateRepo<T>(ApplicationDbContext db) where T : class =>
        new(db, NullLogger<Repository<T>>.Instance);

    private static (
        SqliteConnection Connection,
        ApplicationDbContext Db,
        WalletService Wallet,
        BudgetService Budget,
        RecurringIncomeService Recurring) CreateIsolatedSqliteStack()
    {
        var connection = new SqliteConnection("Data Source=:memory:");
        connection.Open();

        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseSqlite(connection)
            .Options;
        var db = new ApplicationDbContext(options);
        db.Database.EnsureCreated();

        var wallet = new WalletService(
            CreateRepo<WalletTransaction>(db),
            CreateRepo<Category>(db),
            CreateRepo<Account>(db),
            NullLogger<WalletService>.Instance,
            currencyRepository: CreateRepo<Currency>(db),
            dailyRateHistoryRepo: CreateRepo<DailyExchangeRateHistory>(db));

        var budget = new BudgetService(
            CreateRepo<UserBudget>(db),
            CreateRepo<WalletTransaction>(db),
            CreateRepo<Category>(db),
            CreateRepo<CategoryBudget>(db),
            NullLogger<BudgetService>.Instance,
            CreateRepo<GroupBudget>(db),
            CreateRepo<UserCategoryGroup>(db),
            CreateRepo<BudgetBillingCycleRule>(db));

        var recurring = new RecurringIncomeService(
            CreateRepo<RecurringIncomeSource>(db),
            CreateRepo<RecurringIncomePayout>(db),
            CreateRepo<Account>(db),
            CreateRepo<Category>(db),
            CreateRepo<WalletTransaction>(db),
            NullLogger<RecurringIncomeService>.Instance);

        return (connection, db, wallet, budget, recurring);
    }

    [Fact]
    public async Task AllBackendServices_Agree_OnDepositWithoutRefundTag_ExplicitRefund_TransferFee_Scope_And_UnconvertedCurrency()
    {
        var (connection, db, wallet, budget, recurring) = CreateIsolatedSqliteStack();
        await using var _conn = connection;
        await using var _db = db;

        const string userId = "parity-user";
        var monthStart = new DateTime(2026, 11, 1, 0, 0, 0, DateTimeKind.Utc);
        var monthEnd = new DateTime(2026, 11, 30, 23, 59, 59, DateTimeKind.Utc);

        var acc1 = new Account { UserId = userId, Name = "Main", Type = "cash", Currency = "EGP", Balance = 1000m };
        var acc2 = new Account { UserId = userId, Name = "Savings", Type = "bank", Currency = "EGP", Balance = 500m };
        db.Accounts.AddRange(acc1, acc2);

        var coffee = new Category { UserId = userId, NameAr = "قهوة", NameEn = "Coffee", IsActive = true };
        db.Categories.Add(coffee);
        await db.SaveChangesAsync();

        db.RecurringIncomeSources.Add(new RecurringIncomeSource
        {
            UserId = userId,
            DepositAccountId = acc1.Id,
            CategoryId = coffee.Id,
            Name = "Monthly Coffee Bonus",
            ExpectedAmount = 100m,
            Currency = "EGP",
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 11, 25, 0, 0, 0, DateTimeKind.Utc),
            IsActive = true,
        });
        await db.SaveChangesAsync();

        // Core scenario: +100 Deposit (no tag), -100 Withdrawal, +100 Deposit (non-exact "refunded" tag)
        var dep1 = new WalletTransaction
        {
            UserId = userId, AccountId = acc1.Id, CategoryId = coffee.Id, Type = "Deposit",
            Amount = 100m, Currency = "EGP", ExchangeRate = 1m, Title = "Coffee Income 1",
            Tags = null, TransactionDate = new DateTime(2026, 11, 5, 10, 0, 0, DateTimeKind.Utc)
        };
        var exp1 = new WalletTransaction
        {
            UserId = userId, AccountId = acc1.Id, CategoryId = coffee.Id, Type = "Withdrawal",
            Amount = 100m, Currency = "EGP", ExchangeRate = 1m, Title = "Coffee Expense",
            TransactionDate = new DateTime(2026, 11, 6, 10, 0, 0, DateTimeKind.Utc)
        };
        var dep2 = new WalletTransaction
        {
            UserId = userId, AccountId = acc1.Id, CategoryId = coffee.Id, Type = "Deposit",
            Amount = 100m, Currency = "EGP", ExchangeRate = 1m, Title = "Coffee Income 2",
            Tags = "refunded", TransactionDate = new DateTime(2026, 11, 7, 10, 0, 0, DateTimeKind.Utc)
        };
        db.WalletTransactions.AddRange(dep1, exp1, dep2);
        await db.SaveChangesAsync();

        // 1. Verify core scenario across Home, Transactions, Summary, Budget, RecurringIncome
        var home1 = await wallet.GetHomeDataAsync(userId, accountId: acc1.Id, fromDate: monthStart, toDate: monthEnd);
        var tx1 = await wallet.GetTransactionsAsync(userId, new TransactionFilterDto { AccountId = acc1.Id, FromDate = monthStart, ToDate = monthEnd });
        var summary1 = await wallet.GetSummaryAsync(userId, monthStart, monthEnd, accountId: acc1.Id);
        var budget1 = await budget.GetBudgetAsync(userId, month: 11, year: 2026);
        var rec1 = await recurring.GetOverviewAsync(userId, accountId: acc1.Id, month: 11, year: 2026);

        Assert.Equal(200m, home1.Balance.TotalDeposits);
        Assert.Equal(100m, home1.Balance.TotalWithdrawals);
        Assert.Equal(200m, tx1.TotalReceived);
        Assert.Equal(100m, tx1.TotalSpent);

        var summary1Props = ((object)summary1).GetType().GetProperties().ToDictionary(p => p.Name, p => p.GetValue(summary1));
        Assert.Equal(200m, summary1Props["TotalIncome"]);
        Assert.Equal(100m, summary1Props["TotalExpenses"]);

        Assert.Equal(100m, budget1.CurrentSpending);
        Assert.Equal(100m, budget1.CategoryBudgets.Single(c => c.CategoryId == coffee.Id).Spent);
        Assert.Equal(200m, rec1.ReceivedThisCycle);
        Assert.Equal(100m, rec1.SpentThisCycle);

        // 2. Mark dep2 with exact "refund" tag + add transfer with 25 fee + add Oct tx + add unconverted USD tx
        dep2.Tags = "promo, refund";
        db.WalletTransactions.AddRange(
            new WalletTransaction
            {
                UserId = userId, AccountId = acc1.Id, ToAccountId = acc2.Id, Type = "Transfer",
                Amount = 500m, TransferFee = 25m, Currency = "EGP", ExchangeRate = 1m,
                Title = "Transfer to Savings", TransactionDate = new DateTime(2026, 11, 8, 10, 0, 0, DateTimeKind.Utc)
            },
            new WalletTransaction
            {
                UserId = userId, AccountId = acc1.Id, CategoryId = coffee.Id, Type = "Withdrawal",
                Amount = 400m, Currency = "EGP", ExchangeRate = 1m, Title = "October Expense",
                TransactionDate = new DateTime(2026, 10, 15, 10, 0, 0, DateTimeKind.Utc)
            },
            new WalletTransaction
            {
                UserId = userId, AccountId = acc1.Id, CategoryId = coffee.Id, Type = "Withdrawal",
                Amount = 50m, Currency = "USD", ExchangeRate = 0m, Title = "Unconverted USD",
                TransactionDate = new DateTime(2026, 11, 9, 10, 0, 0, DateTimeKind.Utc)
            }
        );
        await db.SaveChangesAsync();

        // Now for November Account 1:
        // Income = 100 (dep1 only; dep2 is explicit refund)
        // Spent = max(0, 100 - 100) + 25 (transfer fee) = 25
        // Unconverted = ["USD"]
        var home2 = await wallet.GetHomeDataAsync(userId, accountId: acc1.Id, fromDate: monthStart, toDate: monthEnd);
        var tx2 = await wallet.GetTransactionsAsync(userId, new TransactionFilterDto { AccountId = acc1.Id, FromDate = monthStart, ToDate = monthEnd });
        var summary2 = await wallet.GetSummaryAsync(userId, monthStart, monthEnd, accountId: acc1.Id);
        var budget2 = await budget.GetBudgetAsync(userId, month: 11, year: 2026);
        var rec2 = await recurring.GetOverviewAsync(userId, accountId: acc1.Id, month: 11, year: 2026);

        Assert.Equal(100m, home2.Balance.TotalDeposits);
        Assert.Equal(25m, home2.Balance.TotalWithdrawals);

        Assert.Equal(100m, tx2.TotalReceived);
        Assert.Equal(25m, tx2.TotalSpent);
        Assert.Equal(new[] { "USD" }, tx2.UnconvertedCurrencies);

        var summary2Props = ((object)summary2).GetType().GetProperties().ToDictionary(p => p.Name, p => p.GetValue(summary2));
        Assert.Equal(100m, summary2Props["TotalIncome"]);
        Assert.Equal(25m, summary2Props["TotalExpenses"]);
        Assert.Equal(new[] { "USD" }, summary2Props["UnconvertedCurrencies"]);

        Assert.Equal(25m, budget2.CurrentSpending);
        Assert.True(budget2.HasUnconvertedCurrencies);
        Assert.Equal(100m, rec2.ReceivedThisCycle);
        Assert.Equal(25m, rec2.SpentThisCycle);

        // Account 2 (destination of transfer) should NOT be charged the 25 transfer fee
        var txAcc2 = await wallet.GetTransactionsAsync(userId, new TransactionFilterDto { AccountId = acc2.Id, FromDate = monthStart, ToDate = monthEnd });
        Assert.Equal(0m, txAcc2.TotalReceived);
        Assert.Equal(0m, txAcc2.TotalSpent);
    }
}
