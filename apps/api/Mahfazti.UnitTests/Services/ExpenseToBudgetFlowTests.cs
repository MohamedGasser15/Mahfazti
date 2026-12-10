using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Moq;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;

namespace Mahfazti.UnitTests.Services;

public class ExpenseToBudgetFlowTests
{
    private static ApplicationDbContext CreateDbContext()
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        return new ApplicationDbContext(options);
    }

    private static Repository<T> CreateRepo<T>(ApplicationDbContext db) where T : class =>
        new(db, Mock.Of<ILogger<Repository<T>>>());

    private static (WalletService wallet, BudgetService budget, RecurringBillService bills) CreateServices(ApplicationDbContext db)
    {
        var wallet = new WalletService(
            CreateRepo<WalletTransaction>(db),
            CreateRepo<Category>(db),
            CreateRepo<Account>(db),
            Mock.Of<ILogger<WalletService>>(),
            currencyRepository: CreateRepo<Currency>(db),
            dailyRateHistoryRepo: CreateRepo<DailyExchangeRateHistory>(db));

        var budget = new BudgetService(
            CreateRepo<UserBudget>(db),
            CreateRepo<WalletTransaction>(db),
            CreateRepo<Category>(db),
            CreateRepo<CategoryBudget>(db),
            Mock.Of<ILogger<BudgetService>>(),
            CreateRepo<GroupBudget>(db),
            CreateRepo<UserCategoryGroup>(db),
            CreateRepo<BudgetBillingCycleRule>(db));

        var bills = new RecurringBillService(
            CreateRepo<UserRecurringBill>(db),
            CreateRepo<Account>(db),
            CreateRepo<WalletTransaction>(db),
            Mock.Of<ILogger<RecurringBillService>>(),
            currencyRepo: CreateRepo<Currency>(db));

        return (wallet, budget, bills);
    }

    private static async Task SeedBaseDataAsync(ApplicationDbContext db)
    {
        db.Currencies.AddRange(
            new Currency { Code = "EGP", NameEn = "Egyptian Pound", NameAr = "جنيه", Symbol = "EGP", ExchangeRateToEgp = 1m, IsDefault = true, IsActive = true },
            new Currency { Code = "USD", NameEn = "US Dollar", NameAr = "دولار", Symbol = "$", ExchangeRateToEgp = 50m, IsActive = true });

        db.Accounts.AddRange(
            new Account { Id = 1, UserId = "u1", Name = "Cash EGP", Type = "cash", Currency = "EGP", Balance = 10000m },
            new Account { Id = 2, UserId = "u1", Name = "Bank USD", Type = "bank", Currency = "USD", Balance = 500m },
            new Account { Id = 3, UserId = "u1", Name = "Credit Card", Type = "credit_card", Currency = "EGP", Balance = 1000m, CreditLimit = 10000m });

        db.UserCategoryGroups.AddRange(
            new UserCategoryGroup { Id = "grp-food", UserId = "u1", Name = "Food & Drinks", DisplayOrder = 0 },
            new UserCategoryGroup { Id = "grp-transport", UserId = "u1", Name = "Transport", DisplayOrder = 1 });

        db.Categories.AddRange(
            new Category { Id = 1, NameAr = "طعام", NameEn = "Food", Type = "Expense", GroupId = "grp-food", IsActive = true },
            new Category { Id = 2, NameAr = "قهوة", NameEn = "Coffee", Type = "Expense", GroupId = "grp-food", IsActive = true },
            new Category { Id = 3, NameAr = "مواصلات", NameEn = "Transport", Type = "Expense", GroupId = "grp-transport", IsActive = true },
            new Category { Id = 4, NameAr = "راتب", NameEn = "Salary", Type = "Income", IsActive = true });

        await db.SaveChangesAsync();
    }

    [Fact]
    public async Task AddEditMoveDeleteExpense_UpdatesBalanceAndBudgetConsistentlyWithoutDoubleCounting()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);

        await budget.UpdateGroupBudgetAsync("u1", "grp-food", 2000m, 5, 2026);
        await budget.UpdateCategoryBudgetAsync("u1", 1, 1000m, 5, 2026);
        // Category 2 (Coffee) intentionally has NO category budget

        // 1. Add expense to unbudgeted category 2 in grp-food
        var added = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            CategoryId = 2,
            Amount = 250m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        Assert.Equal(9750m, (await db.Accounts.FindAsync(1))!.Balance);
        var may1 = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(250m, may1.CurrentSpending);
        Assert.Equal(250m, may1.CategoryBudgets.Single(c => c.CategoryId == 2).Spent);
        Assert.Equal(250m, may1.GroupBudgets.Single(g => g.GroupId == "grp-food").Spent);

        // 2. Edit amount 250 -> 400
        await wallet.UpdateTransactionAsync(added.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 1,
            CategoryId = 2,
            Amount = 400m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        Assert.Equal(9600m, (await db.Accounts.FindAsync(1))!.Balance);
        var may2 = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(400m, may2.CurrentSpending);
        Assert.Equal(400m, may2.CategoryBudgets.Single(c => c.CategoryId == 2).Spent);
        Assert.Equal(400m, may2.GroupBudgets.Single(g => g.GroupId == "grp-food").Spent);

        // 3. Move category 2 (grp-food) -> category 3 (grp-transport)
        await wallet.UpdateTransactionAsync(added.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 1,
            CategoryId = 3,
            Amount = 400m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        var may3 = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(400m, may3.CurrentSpending);
        Assert.Equal(0m, may3.CategoryBudgets.Single(c => c.CategoryId == 2).Spent);
        Assert.Equal(0m, may3.GroupBudgets.Single(g => g.GroupId == "grp-food").Spent);
        Assert.Equal(400m, may3.CategoryBudgets.Single(c => c.CategoryId == 3).Spent);
        Assert.Equal(400m, may3.GroupBudgets.Single(g => g.GroupId == "grp-transport").Spent);

        // 4. Move month May -> June
        await wallet.UpdateTransactionAsync(added.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 1,
            CategoryId = 3,
            Amount = 400m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 6, 1, 0, 0, 0, DateTimeKind.Unspecified)
        });

        var mayAfterMove = await budget.GetBudgetAsync("u1", 5, 2026);
        var juneAfterMove = await budget.GetBudgetAsync("u1", 6, 2026);
        Assert.Equal(0m, mayAfterMove.CurrentSpending);
        Assert.Equal(400m, juneAfterMove.CurrentSpending);
        Assert.Equal(400m, juneAfterMove.GroupBudgets.Single(g => g.GroupId == "grp-transport").Spent);

        // 5. Delete expense -> balance restored & budget zeroed
        var deleted = await wallet.DeleteTransactionAsync(added.Id, "u1");
        Assert.True(deleted);
        Assert.Equal(10000m, (await db.Accounts.FindAsync(1))!.Balance);
        var juneAfterDelete = await budget.GetBudgetAsync("u1", 6, 2026);
        Assert.Equal(0m, juneAfterDelete.CurrentSpending);
        Assert.Equal(0m, juneAfterDelete.CategoryBudgets.Single(c => c.CategoryId == 3).Spent);
    }

    [Fact]
    public async Task ForeignCurrencyExpense_ResolvesAccountCurrencyAndExchangeRateForBudget()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);

        // Add current-day expense on USD account (id=2) without specifying currency or exchangeRate
        var now = DateTime.UtcNow;
        var added = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2,
            CategoryId = 1,
            Amount = 100m,
            Type = "Withdrawal",
            TransactionDate = now
        });

        Assert.Equal("USD", added.Currency);
        Assert.Equal(50m, added.ExchangeRate);
        Assert.Equal(400m, (await db.Accounts.FindAsync(2))!.Balance);

        var current = await budget.GetBudgetAsync("u1", now.Month, now.Year);
        Assert.Equal(5000m, current.CurrentSpending);
        Assert.Equal(5000m, current.CategoryBudgets.Single(c => c.CategoryId == 1).Spent);
    }

    [Fact]
    public async Task TransfersRepaymentsAndDeposits_AreExcludedFromBudget_WhileRecurringBillOnCardCounts()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, bills) = CreateServices(db);

        // Transfer between EGP account and USD account
        await wallet.TransferAsync("u1", new TransferRequestDto
        {
            FromAccountId = 1,
            ToAccountId = 2,
            Amount = 500m,
        });

        // Credit card repayment
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            ToAccountId = 3,
            Amount = 300m,
            Type = "Transfer",
            Tags = "cc_repayment"
        });

        // Salary Deposit (Income)
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            CategoryId = 4,
            Amount = 5000m,
            Type = "Deposit"
        });

        var now = DateTime.UtcNow;
        var beforeBill = await budget.GetBudgetAsync("u1", now.Month, now.Year);
        Assert.Equal(0m, beforeBill.CurrentSpending);

        // Recurring bill paid with Credit Card (id=3, initial debt 1000 - 300 repayment = 700)
        db.UserRecurringBills.Add(new UserRecurringBill
        {
            Id = 10,
            UserId = "u1",
            Title = "Netflix",
            Amount = 200m,
            Currency = "EGP",
            AccountId = 3,
            CategoryId = 1,
            BillingCycle = "monthly",
            RenewalDay = 15,
            NextDueDate = now
        });
        await db.SaveChangesAsync();

        var paid = await bills.MarkBillPaidAsync(10, "u1");
        Assert.True(paid);
        // Credit card debt increased: 700 + 200 = 900
        Assert.Equal(900m, (await db.Accounts.FindAsync(3))!.Balance);

        var afterBill = await budget.GetBudgetAsync("u1", now.Month, now.Year);
        Assert.Equal(200m, afterBill.CurrentSpending);
    }

    [Fact]
    public async Task MissingExchangeRate_DoesNotFabricateOneToOneRate_AndFlagsUnconvertedInBudget()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        db.Accounts.Add(new Account { Id = 4, UserId = "u1", Name = "JPY Account", Type = "bank", Currency = "JPY", Balance = 1000m });
        await db.SaveChangesAsync();

        var (wallet, budget, bills) = CreateServices(db);

        var added = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 4,
            CategoryId = 1,
            Amount = 100m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        Assert.Equal("JPY", added.Currency);
        Assert.Equal(0m, added.ExchangeRate);
        Assert.Equal(900m, (await db.Accounts.FindAsync(4))!.Balance);

        // Editing without a rate also must not fabricate 1.0m
        var updated = await wallet.UpdateTransactionAsync(added.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 4,
            CategoryId = 1,
            Amount = 150m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });
        Assert.Equal(0m, updated.ExchangeRate);
        Assert.Equal(850m, (await db.Accounts.FindAsync(4))!.Balance);

        // Recurring bill in unconfigured currency JPY also records ExchangeRate = 0m
        db.UserRecurringBills.Add(new UserRecurringBill
        {
            Id = 20,
            UserId = "u1",
            Title = "Tokyo Pass",
            Amount = 50m,
            Currency = "JPY",
            AccountId = 4,
            CategoryId = 1,
            BillingCycle = "monthly",
            RenewalDay = 10,
            NextDueDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });
        await db.SaveChangesAsync();
        Assert.True(await bills.MarkBillPaidAsync(20, "u1"));
        Assert.Equal(800m, (await db.Accounts.FindAsync(4))!.Balance);

        var may = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.True(may.HasUnconvertedCurrencies);
        Assert.Equal(0m, may.CurrentSpending);
    }

    [Fact]
    public async Task RecurringBill_UsesLiveRateWhenConfiguredRateIsMissing()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        db.Accounts.Add(new Account { Id = 4, UserId = "u1", Name = "JPY Account", Type = "bank", Currency = "JPY", Balance = 1000m });
        db.UserRecurringBills.Add(new UserRecurringBill
        {
            Id = 21, UserId = "u1", Title = "Tokyo Pass", Amount = 50m,
            Currency = "JPY", AccountId = 4, CategoryId = 1,
            BillingCycle = "monthly", RenewalDay = 10, NextDueDate = DateTime.UtcNow
        });
        await db.SaveChangesAsync();

        var rates = new Mock<IPreciousMetalsService>();
        rates.Setup(s => s.GetExchangeRateAsync("JPY", "EGP"))
            .ReturnsAsync((decimal?)0.2m);
        var bills = new RecurringBillService(
            CreateRepo<UserRecurringBill>(db), CreateRepo<Account>(db),
            CreateRepo<WalletTransaction>(db), Mock.Of<ILogger<RecurringBillService>>(),
            currencyRepo: CreateRepo<Currency>(db), metalsService: rates.Object);

        Assert.True(await bills.MarkBillPaidAsync(21, "u1"));
        var transaction = db.WalletTransactions.Single(t => t.RecurringBillId == 21);
        Assert.Equal(0.2m, transaction.ExchangeRate);
        Assert.Equal(950m, (await db.Accounts.FindAsync(4))!.Balance);
        var budget = CreateServices(db).budget;
        var now = DateTime.UtcNow;
        Assert.Equal(10m, (await budget.GetBudgetAsync("u1", now.Month, now.Year)).CurrentSpending);
    }

    [Fact]
    public async Task UncategorizedAndHiddenCategorySpending_IsReturnedSeparatelyFromVisibleCategories()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        db.Categories.Add(new Category
        {
            Id = 5, UserId = "u1", NameAr = "مخفية", NameEn = "Hidden",
            Type = "Expense", IsActive = false
        });
        await db.SaveChangesAsync();
        var (wallet, budget, _) = CreateServices(db);
        var date = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc);
        foreach (var (categoryId, amount) in new (int?, decimal)[]
                 { (1, 100m), (5, 70m), (null, 30m) })
        {
            await wallet.AddTransactionAsync("u1", new AddTransactionDto
            {
                AccountId = 1, CategoryId = categoryId, Amount = amount,
                Type = "Withdrawal", TransactionDate = date
            });
        }

        var may = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(200m, may.CurrentSpending);
        Assert.Equal(100m, may.OtherSpending);
        Assert.DoesNotContain(may.CategoryBudgets, c => c.CategoryId == 5);
        Assert.Equal(may.CurrentSpending,
            may.CategoryBudgets.Sum(c => c.Spent) + may.OtherSpending);
    }

    [Fact]
    public async Task ForeignIncomeWithoutRate_DoesNotTriggerBudgetExpenseWarning()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        db.Accounts.Add(new Account
        {
            Id = 4, UserId = "u1", Name = "JPY Account",
            Type = "bank", Currency = "JPY", Balance = 1000m
        });
        await db.SaveChangesAsync();
        var (wallet, budget, _) = CreateServices(db);
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 4, CategoryId = 4, Amount = 100m,
            Type = "Deposit",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        var may = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.False(may.HasUnconvertedCurrencies);
        Assert.Equal(0m, may.CurrentSpending);
    }

    [Fact]
    public async Task Refunds_ExceedingCategoryOrOnZeroSpendCategory_KeepTotalsConsistent()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);

        // Category 1 (Food, grp-food): 100 expense, 300 refund (refund > spend)
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1, CategoryId = 1, Amount = 100m, Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1, CategoryId = 1, Amount = 300m, Type = "Deposit", Tags = "refund",
            TransactionDate = new DateTime(2026, 5, 11, 12, 0, 0, DateTimeKind.Utc)
        });

        // Category 2 (Coffee, grp-food): 0 expense, 200 refund (refund on zero-spend category)
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1, CategoryId = 2, Amount = 200m, Type = "Deposit", Tags = "refund",
            TransactionDate = new DateTime(2026, 5, 12, 12, 0, 0, DateTimeKind.Utc)
        });

        // Category 3 (Transport, grp-transport): 500 expense
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1, CategoryId = 3, Amount = 500m, Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 13, 12, 0, 0, DateTimeKind.Utc)
        });

        // Account balance reflects all cash movements: 10000 - 100 + 300 + 200 - 500 = 9900
        Assert.Equal(9900m, (await db.Accounts.FindAsync(1))!.Balance);

        var may = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(0m, may.CategoryBudgets.Single(c => c.CategoryId == 1).Spent);
        Assert.Equal(0m, may.CategoryBudgets.Single(c => c.CategoryId == 2).Spent);
        Assert.Equal(500m, may.CategoryBudgets.Single(c => c.CategoryId == 3).Spent);
        Assert.Equal(0m, may.GroupBudgets.Single(g => g.GroupId == "grp-food").Spent);
        Assert.Equal(500m, may.GroupBudgets.Single(g => g.GroupId == "grp-transport").Spent);
        Assert.Equal(500m, may.CurrentSpending);
        Assert.Equal(may.CategoryBudgets.Sum(c => c.Spent), may.CurrentSpending);
    }

    [Fact]
    public async Task CairoMidnightBoundary_AddAndUpdate_PlacesTransactionInIntendedBudgetMonth()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);

        // 2026-06-01 00:30 Cairo (UTC+2) == 2026-05-31 22:30:00Z UTC -> belongs to June in Cairo
        var added = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 350m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 31, 22, 30, 0, DateTimeKind.Utc)
        });

        var may1 = await budget.GetBudgetAsync("u1", 5, 2026, tzOffsetMinutes: 120);
        var june1 = await budget.GetBudgetAsync("u1", 6, 2026, tzOffsetMinutes: 120);
        Assert.Equal(0m, may1.CurrentSpending);
        Assert.Equal(350m, june1.CurrentSpending);

        // Update to 2026-05-31 23:30 Cairo (UTC+2) == 2026-05-31 21:30:00Z UTC -> moves to May in Cairo
        await wallet.UpdateTransactionAsync(added.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 350m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 31, 21, 30, 0, DateTimeKind.Utc)
        });

        var may2 = await budget.GetBudgetAsync("u1", 5, 2026, tzOffsetMinutes: 120);
        var june2 = await budget.GetBudgetAsync("u1", 6, 2026, tzOffsetMinutes: 120);
        Assert.Equal(350m, may2.CurrentSpending);
        Assert.Equal(0m, june2.CurrentSpending);
    }

    [Fact]
    public async Task BackdatedForeignExpense_UsesHistoricalRateIfPresent_AndNeverUsesTodaysLiveRateWhenMissing()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        // Today's live rate in Currencies is 50m, while historical rate on 2026-04-10 was 48.50m
        db.DailyExchangeRateHistories.Add(new DailyExchangeRateHistory
        {
            CurrencyCode = "USD",
            ExchangeRateToEgp = 48.50m,
            RateDate = new DateTime(2026, 4, 10, 0, 0, 0, DateTimeKind.Utc)
        });
        await db.SaveChangesAsync();

        var (wallet, budget, _) = CreateServices(db);

        // 1. Backdated expense on 2026-04-10 (historical rate exists -> 48.50m, NOT 50m)
        var withHistory = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2,
            CategoryId = 1,
            Amount = 10m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 4, 10, 12, 0, 0, DateTimeKind.Utc)
        });
        Assert.Equal(48.50m, withHistory.ExchangeRate);

        // 2. Backdated expense on 2026-04-05 (no historical rate -> 0m, NOT today's 50m and NOT 1.0m)
        var withoutHistory = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2,
            CategoryId = 1,
            Amount = 20m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 4, 5, 12, 0, 0, DateTimeKind.Utc)
        });
        Assert.Equal(0m, withoutHistory.ExchangeRate);

        // Account balance in native USD reflects both deductions: 500 - 10 - 20 = 470
        Assert.Equal(470m, (await db.Accounts.FindAsync(2))!.Balance);

        var april = await budget.GetBudgetAsync("u1", 4, 2026);
        Assert.True(april.HasUnconvertedCurrencies);
        Assert.Equal(485m, april.CurrentSpending);
        Assert.Equal(485m, april.CategoryBudgets.Single(c => c.CategoryId == 1).Spent);
    }

    [Fact]
    public async Task BackdatedForeignExpense_CarriesHistoricalRateFourDaysButNotFive()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        db.DailyExchangeRateHistories.Add(new DailyExchangeRateHistory
        {
            CurrencyCode = "USD",
            ExchangeRateToEgp = 48.50m,
            RateDate = new DateTime(2026, 4, 10, 0, 0, 0, DateTimeKind.Utc)
        });
        await db.SaveChangesAsync();
        var (wallet, budget, _) = CreateServices(db);

        var withinWindow = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2, CategoryId = 1, Amount = 10m, Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 4, 12, 12, 0, 0, DateTimeKind.Utc)
        });
        var atWindowEnd = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2, CategoryId = 1, Amount = 10m, Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 4, 14, 12, 0, 0, DateTimeKind.Utc)
        });
        var expired = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2, CategoryId = 1, Amount = 10m, Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 4, 15, 12, 0, 0, DateTimeKind.Utc)
        });

        Assert.Equal(48.50m, withinWindow.ExchangeRate);
        Assert.Equal(48.50m, atWindowEnd.ExchangeRate);
        Assert.Equal(0m, expired.ExchangeRate);
        Assert.Equal(470m, (await db.Accounts.FindAsync(2))!.Balance);
        var april = await budget.GetBudgetAsync("u1", 4, 2026);
        Assert.Equal(970m, april.CurrentSpending);
        Assert.True(april.HasUnconvertedCurrencies);
    }

    [Fact]
    public async Task TransferFee_InExpenseTransferAndCardRepayment_MatchesBalanceAndOtherSpending()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);

        // 1. Expense 100 + fee 5 -> deducts 105 from cash, adds 105 to Category 1
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 100m,
            TransferFee = 5m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        // 2. Transfer 1000 + fee 10 -> principal excluded, fee 10 added to OtherSpending
        await wallet.TransferAsync("u1", new TransferRequestDto
        {
            FromAccountId = 1,
            ToAccountId = 2,
            Amount = 1000m,
            TransferFee = 10m,
            TransactionDate = new DateTime(2026, 5, 11, 12, 0, 0, DateTimeKind.Utc)
        });

        // 3. Card repayment 300 + fee 15 -> principal excluded, fee 15 added to OtherSpending
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            ToAccountId = 3,
            Amount = 300m,
            TransferFee = 15m,
            Type = "Transfer",
            Tags = "cc_repayment",
            TransactionDate = new DateTime(2026, 5, 12, 12, 0, 0, DateTimeKind.Utc)
        });

        // Cash: 10000 - 105 - 1010 - 315 = 8570; Card debt: 1000 - 300 = 700
        Assert.Equal(8570m, (await db.Accounts.FindAsync(1))!.Balance);
        Assert.Equal(700m, (await db.Accounts.FindAsync(3))!.Balance);

        var may = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(105m, may.CategoryBudgets.Single(c => c.CategoryId == 1).Spent);
        Assert.Equal(105m, may.GroupBudgets.Single(g => g.GroupId == "grp-food").Spent);
        Assert.Equal(25m, may.OtherSpending); // 10 + 15
        Assert.Equal(130m, may.CurrentSpending); // 105 + 25
        Assert.Equal(may.CategoryBudgets.Sum(c => c.Spent) + may.OtherSpending, may.CurrentSpending);
    }

    [Fact]
    public async Task CurrencyRounding_EditCategoryAndMonth_Refund_AndDelete_KeepTotalsExact()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);

        // 10.15 USD * 49.333 = 500.72995 -> rounds to 500.73 EGP
        var tx = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2,
            CategoryId = 1,
            Amount = 10.15m,
            ExchangeRate = 49.333m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        var may1 = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(500.73m, may1.CurrentSpending);
        Assert.Equal(500.73m, may1.CategoryBudgets.Single(c => c.CategoryId == 1).Spent);

        // Partial refund of 2.15 USD * 49.333 = 106.06595 -> rounds to 106.07 EGP
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 2,
            CategoryId = 1,
            Amount = 2.15m,
            ExchangeRate = 49.333m,
            Type = "Deposit",
            Tags = "refund",
            TransactionDate = new DateTime(2026, 5, 11, 12, 0, 0, DateTimeKind.Utc)
        });

        var may2 = await budget.GetBudgetAsync("u1", 5, 2026);
        Assert.Equal(394.66m, may2.CurrentSpending); // 500.73 - 106.07
        Assert.Equal(may2.CategoryBudgets.Sum(c => c.Spent) + may2.OtherSpending, may2.CurrentSpending);

        // Move expense to Category 3 in June
        await wallet.UpdateTransactionAsync(tx.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 2,
            CategoryId = 3,
            Amount = 10.15m,
            ExchangeRate = 49.333m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 6, 2, 12, 0, 0, DateTimeKind.Utc)
        });

        var may3 = await budget.GetBudgetAsync("u1", 5, 2026);
        var june3 = await budget.GetBudgetAsync("u1", 6, 2026);
        Assert.Equal(0m, may3.CurrentSpending);
        Assert.Equal(500.73m, june3.CurrentSpending);
        Assert.Equal(500.73m, june3.GroupBudgets.Single(g => g.GroupId == "grp-transport").Spent);

        // Delete expense -> June returns to 0, USD balance reflects only the +2.15 refund
        Assert.True(await wallet.DeleteTransactionAsync(tx.Id, "u1"));
        Assert.Equal(502.15m, (await db.Accounts.FindAsync(2))!.Balance);
        var june4 = await budget.GetBudgetAsync("u1", 6, 2026);
        Assert.Equal(0m, june4.CurrentSpending);
    }

    [Fact]
    public async Task BudgetAndSummary_AgreeOnDepositWithoutRefundTag_EditDeleteMoveMonth_AndExcessRefund()
    {
        using var db = CreateDbContext();
        await SeedBaseDataAsync(db);
        var (wallet, budget, _) = CreateServices(db);
        var mayStart = new DateTime(2026, 5, 1, 0, 0, 0, DateTimeKind.Utc);
        var mayEnd = new DateTime(2026, 5, 31, 23, 59, 59, DateTimeKind.Utc);
        var juneStart = new DateTime(2026, 6, 1, 0, 0, 0, DateTimeKind.Utc);
        var juneEnd = new DateTime(2026, 6, 30, 23, 59, 59, DateTimeKind.Utc);

        static decimal ReadTotalExpenses(object summary) =>
            (decimal)summary.GetType().GetProperty("TotalExpenses")!.GetValue(summary)!;

        // 1. Expense 300 + 20 fee in Food (cat 1, Type="Expense") in May
        await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 300m,
            TransferFee = 20m,
            Type = "Withdrawal",
            TransactionDate = new DateTime(2026, 5, 10, 12, 0, 0, DateTimeKind.Utc)
        });

        // 2. Deposit 50 on Food WITHOUT "refund" tag -> both Budget and Summary treat it as refund
        var refundTx = await wallet.AddTransactionAsync("u1", new AddTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 50m,
            Type = "Deposit",
            Tags = null,
            TransactionDate = new DateTime(2026, 5, 12, 12, 0, 0, DateTimeKind.Utc)
        });

        var mayBudget1 = await budget.GetBudgetAsync("u1", 5, 2026);
        var maySummary1 = await wallet.GetSummaryAsync("u1", mayStart, mayEnd);
        Assert.Equal(270m, mayBudget1.CurrentSpending);
        Assert.Equal(270m, ReadTotalExpenses(maySummary1));

        // 3. Edit refund to 400 (> 320 expense) -> clamped at 0 in both Budget and Summary
        await wallet.UpdateTransactionAsync(refundTx.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 400m,
            Type = "Deposit",
            Tags = null,
            TransactionDate = new DateTime(2026, 5, 12, 12, 0, 0, DateTimeKind.Utc)
        });

        var mayBudget2 = await budget.GetBudgetAsync("u1", 5, 2026);
        var maySummary2 = await wallet.GetSummaryAsync("u1", mayStart, mayEnd);
        Assert.Equal(0m, mayBudget2.CurrentSpending);
        Assert.Equal(0m, ReadTotalExpenses(maySummary2));

        // 4. Move refund to June -> May restores to 320, June clamps at 0 in both
        await wallet.UpdateTransactionAsync(refundTx.Id, "u1", new UpdateTransactionDto
        {
            AccountId = 1,
            CategoryId = 1,
            Amount = 400m,
            Type = "Deposit",
            Tags = null,
            TransactionDate = new DateTime(2026, 6, 3, 12, 0, 0, DateTimeKind.Utc)
        });

        var mayBudget3 = await budget.GetBudgetAsync("u1", 5, 2026);
        var maySummary3 = await wallet.GetSummaryAsync("u1", mayStart, mayEnd);
        var juneBudget3 = await budget.GetBudgetAsync("u1", 6, 2026);
        var juneSummary3 = await wallet.GetSummaryAsync("u1", juneStart, juneEnd);
        Assert.Equal(320m, mayBudget3.CurrentSpending);
        Assert.Equal(320m, ReadTotalExpenses(maySummary3));
        Assert.Equal(0m, juneBudget3.CurrentSpending);
        Assert.Equal(0m, ReadTotalExpenses(juneSummary3));

        // 5. Delete refund -> May remains 320, June remains 0
        Assert.True(await wallet.DeleteTransactionAsync(refundTx.Id, "u1"));
        var mayBudget4 = await budget.GetBudgetAsync("u1", 5, 2026);
        var maySummary4 = await wallet.GetSummaryAsync("u1", mayStart, mayEnd);
        Assert.Equal(320m, mayBudget4.CurrentSpending);
        Assert.Equal(320m, ReadTotalExpenses(maySummary4));
    }
}
