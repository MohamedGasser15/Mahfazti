using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Moq;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;

namespace Mahfazti.UnitTests.Services;

public class BudgetServiceTests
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

    private static BudgetService CreateService(ApplicationDbContext db)
    {
        return new BudgetService(
            CreateRepo<UserBudget>(db),
            CreateRepo<WalletTransaction>(db),
            CreateRepo<Category>(db),
            CreateRepo<CategoryBudget>(db),
            Mock.Of<ILogger<BudgetService>>(),
            CreateRepo<GroupBudget>(db),
            CreateRepo<UserCategoryGroup>(db),
            CreateRepo<BudgetBillingCycleRule>(db));
    }

    [Fact]
    public async Task GetBudgetAsync_WithNoSavedBudget_ShouldReturnAllCategoriesWithZeroLimits()
    {
        using var db = CreateDbContext();
        db.Categories.AddRange(
            new Category { Id = 1, NameAr = "طعام", NameEn = "Food", Type = "Expense", IsActive = true },
            new Category { Id = 2, NameAr = "مواصلات", NameEn = "Transport", Type = "Expense", IsActive = true },
            new Category { Id = 3, NameAr = "راتب", NameEn = "Salary", Type = "Income", IsActive = true }
        );
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        var result = await sut.GetBudgetAsync("user1", month: 12, year: 2026);

        Assert.Equal(0m, result.MonthlyBudget);
        Assert.False(result.IsMonthlyBudgetSet);
        Assert.Equal(0m, result.CurrentSpending);
        Assert.Equal(2, result.CategoryBudgets.Count);
        Assert.Equal(2, result.UnbudgetedCategoriesCount);
    }

    [Fact]
    public async Task UpdateCategoryBudgetAsync_WithoutMonthlyBudget_ShouldSucceedAndKeepAllCategoriesVisible()
    {
        using var db = CreateDbContext();
        db.Categories.AddRange(
            new Category { Id = 1, NameAr = "قهوة", NameEn = "Coffee", Type = "Expense", IsActive = true },
            new Category { Id = 2, NameAr = "بقالة", NameEn = "Groceries", Type = "Expense", IsActive = true },
            new Category { Id = 3, NameAr = "مواصلات", NameEn = "Transport", Type = "Expense", IsActive = true }
        );
        await db.SaveChangesAsync();

        var sut = CreateService(db);

        // Set category budget without setting any monthly total budget first
        await sut.UpdateCategoryBudgetAsync("user1", categoryId: 1, budgetAmount: 500m, month: 12, year: 2026);

        var result = await sut.GetBudgetAsync("user1", month: 12, year: 2026);

        Assert.False(result.IsMonthlyBudgetSet);
        Assert.Equal(0m, result.MonthlyBudget);
        // All 3 expense categories must remain visible, with no duplicate CategoryIds
        Assert.Equal(3, result.CategoryBudgets.Count);
        Assert.Equal(3, result.CategoryBudgets.Select(c => c.CategoryId).Distinct().Count());
        Assert.Equal(500m, result.CategoryBudgets.Single(c => c.CategoryId == 1).BudgetAmount);
        Assert.Equal(0m, result.CategoryBudgets.Single(c => c.CategoryId == 2).BudgetAmount);
        Assert.Equal(2, result.UnbudgetedCategoriesCount);
    }

    [Fact]
    public async Task GetBudgetAsync_SameCategoryNamesWithDistinctIds_PreservesBothWithoutMergingByName()
    {
        using var db = CreateDbContext();
        db.Categories.AddRange(
            new Category { Id = 2, UserId = null, NameAr = "مواصلات", NameEn = "Transport", Type = "Expense", IsActive = true },
            new Category { Id = 51, UserId = "user1", NameAr = "مواصلات", NameEn = "Transport", Type = "Expense", IsActive = true }
        );
        // Legacy transaction referencing system CategoryId = 2 must preserve both IDs without merging by name.
        db.WalletTransactions.Add(new WalletTransaction
        {
            Id = 100,
            UserId = "user1",
            Title = "Legacy Bus",
            Amount = 50m,
            Type = "Expense",
            CategoryId = 2,
            TransactionDate = new DateTime(2026, 12, 5, 10, 0, 0, DateTimeKind.Utc)
        });
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        var result = await sut.GetBudgetAsync("user1", month: 12, year: 2026);

        Assert.Equal(2, result.CategoryBudgets.Count);
        Assert.Contains(result.CategoryBudgets, c => c.CategoryId == 2 && !c.IsCustomCategory);
        Assert.Contains(result.CategoryBudgets, c => c.CategoryId == 51 && c.IsCustomCategory);
    }

    [Fact]
    public async Task GetBudgetAsync_UserHasOwnCategories_DoesNotDuplicateUnusedSystemDefaults()
    {
        using var db = CreateDbContext();
        db.Categories.AddRange(
            new Category { Id = 1, UserId = null, NameAr = "طعام ومشروبات", NameEn = "Food & Dining", Type = "Expense", IsActive = true },
            new Category { Id = 51, UserId = "user1", NameAr = "طعام ومشروبات", NameEn = "Food & Dining", Type = "Expense", IsActive = true }
        );
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        var result = await sut.GetBudgetAsync("user1", month: 12, year: 2026);

        Assert.Single(result.CategoryBudgets);
        Assert.Equal(51, result.CategoryBudgets[0].CategoryId);
    }

    [Fact]
    public async Task EnsureDefaultGroupsForUserAsync_OrganizesDefaultCategoriesIdempotentlyWithoutOverwritingExisting()
    {
        using var db = CreateDbContext();
        db.Categories.AddRange(
            new Category { Id = 10, UserId = "user1", NameAr = "طعام ومشروبات", NameEn = "Food & Dining", Type = "Expense", IsActive = true },
            new Category { Id = 11, UserId = "user1", NameAr = "قهوة", NameEn = "Coffee", Type = "Expense", IsActive = true },
            new Category { Id = 12, UserId = "user1", NameAr = "مواصلات ووقود", NameEn = "Transport & Fuel", Type = "Expense", IsActive = true },
            new Category { Id = 13, UserId = "user1", NameAr = "فئة مخصصة", NameEn = "My Custom", Type = "Expense", IsActive = true }
        );
        await db.SaveChangesAsync();

        var groupService = new CategoryGroupService(
            CreateRepo<UserCategoryGroup>(db),
            CreateRepo<Category>(db),
            Mock.Of<ILogger<CategoryGroupService>>());

        await groupService.EnsureDefaultGroupsForUserAsync("user1");
        await groupService.EnsureDefaultGroupsForUserAsync("user1"); // idempotent second call

        var groups = await groupService.GetGroupsAsync("user1");
        Assert.Equal(2, groups.Count); // Food & Drinks + Transport
        var foodGroup = groups.Single(g => g.Name == "Food & Drinks");
        Assert.Contains(10, foodGroup.CategoryIds);
        Assert.Contains(11, foodGroup.CategoryIds);
        var transportGroup = groups.Single(g => g.Name == "Transport");
        Assert.Contains(12, transportGroup.CategoryIds);

        // Custom category keeps GroupId == null and IDs are preserved
        var customCat = await db.Categories.FindAsync(13);
        Assert.Null(customCat!.GroupId);
    }

    [Fact]
    public async Task ExistingUser_GetsMissingDefaultsOnce_WithoutRestoringHiddenCategoriesOrChangingCustomGroups()
    {
        using var db = CreateDbContext();
        db.UserCategoryGroups.Add(new UserCategoryGroup
        {
            Id = "custom-group", UserId = "user1", Name = "My Group", CreatedAt = DateTime.UtcNow
        });
        db.Categories.AddRange(
            new Category { Id = 10, UserId = "user1", NameAr = "طعام", NameEn = "Food & Dining", Type = "Expense", IsActive = true },
            new Category { Id = 11, UserId = "user1", NameAr = "قهوة", NameEn = "Coffee", Type = "Expense", IsActive = false },
            new Category { Id = 12, UserId = "user1", NameAr = "خاص", NameEn = "My Custom", Type = "Expense", GroupId = "custom-group", IsActive = true }
        );
        await db.SaveChangesAsync();

        var categoryService = new CategoryService(
            CreateRepo<Category>(db), Mock.Of<ILogger<CategoryService>>(), CreateRepo<UserPreference>(db));
        var groupService = new CategoryGroupService(
            CreateRepo<UserCategoryGroup>(db), CreateRepo<Category>(db),
            Mock.Of<ILogger<CategoryGroupService>>(), CreateRepo<UserPreference>(db), categoryService);

        await groupService.EnsureDefaultGroupsForUserAsync("user1");
        var countAfterFirst = db.Categories.Count(c => c.UserId == "user1");
        await groupService.EnsureDefaultGroupsForUserAsync("user1");

        Assert.Equal(countAfterFirst, db.Categories.Count(c => c.UserId == "user1"));
        Assert.False(db.Categories.Single(c => c.Id == 11).IsActive);
        Assert.Equal("custom-group", db.Categories.Single(c => c.Id == 12).GroupId);
        Assert.StartsWith("grp_user1_food_drinks", db.Categories.Single(c => c.Id == 10).GroupId);
        Assert.Equal(1, db.UserPreferences.Single(p => p.UserId == "user1").DefaultBudgetGroupsVersion);
        Assert.Equal(1, db.UserPreferences.Single(p => p.UserId == "user1").DefaultBudgetCategoriesVersion);

        var groceries = db.Categories.Single(c => c.UserId == "user1" && c.NameEn == "Groceries");
        groceries.NameEn = "Market";
        await db.SaveChangesAsync();
        await categoryService.SeedDefaultCategoriesForUserAsync("user1");
        Assert.DoesNotContain(db.Categories, c => c.UserId == "user1" && c.NameEn == "Groceries");

        // A later user decision to ungroup a default must not be undone on next read.
        db.Categories.Single(c => c.Id == 10).GroupId = null;
        await db.SaveChangesAsync();
        await groupService.EnsureDefaultGroupsForUserAsync("user1");
        Assert.Null(db.Categories.Single(c => c.Id == 10).GroupId);
    }

    [Fact]
    public async Task UpdateMonthlyBudgetAsync_ThisMonthOnlyVsFromNowOn_RespectsHistoricalMonths()
    {
        using var db = CreateDbContext();
        var sut = CreateService(db);

        // Set December 2026 from_now_on to 8000
        await sut.UpdateMonthlyBudgetAsync("user1", 8000m, month: 12, year: 2026, scope: "from_now_on");

        // November 2026 (past month before rule) must NOT be backfilled!
        var nov = await sut.GetBudgetAsync("user1", month: 11, year: 2026);
        Assert.False(nov.IsMonthlyBudgetSet);
        Assert.Equal(0m, nov.MonthlyBudget);

        // December 2026 and January 2027 inherit 8000
        var dec = await sut.GetBudgetAsync("user1", month: 12, year: 2026);
        var jan27 = await sut.GetBudgetAsync("user1", month: 1, year: 2027);
        Assert.Equal(8000m, dec.MonthlyBudget);
        Assert.Equal(8000m, jan27.MonthlyBudget);

        // Change December 2026 to 6000 for "this_month" only -> January 2027 stays 8000
        await sut.UpdateMonthlyBudgetAsync("user1", 6000m, month: 12, year: 2026, scope: "this_month");
        dec = await sut.GetBudgetAsync("user1", month: 12, year: 2026);
        jan27 = await sut.GetBudgetAsync("user1", month: 1, year: 2027);
        Assert.Equal(6000m, dec.MonthlyBudget);
        Assert.Equal(8000m, jan27.MonthlyBudget);

        // Change January 2027 to 9500 "from_now_on" -> Feb 2027 inherits 9500, Dec 2026 stays 6000
        await sut.UpdateMonthlyBudgetAsync("user1", 9500m, month: 1, year: 2027, scope: "from_now_on");
        dec = await sut.GetBudgetAsync("user1", month: 12, year: 2026);
        var feb27 = await sut.GetBudgetAsync("user1", month: 2, year: 2027);
        Assert.Equal(6000m, dec.MonthlyBudget);
        Assert.Equal(9500m, feb27.MonthlyBudget);
    }

    [Fact]
    public async Task CategoryAndGroupThisMonthEdits_DoNotChangeFollowingMonth()
    {
        using var db = CreateDbContext();
        db.UserCategoryGroups.Add(new UserCategoryGroup { Id = "g1", UserId = "user1", Name = "Food" });
        db.Categories.Add(new Category
        {
            Id = 1, UserId = "user1", NameAr = "قهوة", NameEn = "Coffee",
            Type = "Expense", IsActive = true, GroupId = "g1"
        });
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        await sut.UpdateMonthlyBudgetAsync("user1", 8000m, month: 12, year: 2026, scope: "from_now_on");
        await sut.UpdateCategoryBudgetAsync("user1", 1, 500m, month: 12, year: 2026, scope: "from_now_on");
        await sut.UpdateGroupBudgetAsync("user1", "g1", 2000m, month: 12, year: 2026, scope: "from_now_on");

        await sut.UpdateCategoryBudgetAsync("user1", 1, 300m, month: 12, year: 2026, scope: "this_month");
        var december = await sut.GetBudgetAsync("user1", month: 12, year: 2026);
        var january = await sut.GetBudgetAsync("user1", month: 1, year: 2027);
        Assert.Equal(300m, Assert.Single(december.CategoryBudgets).BudgetAmount);
        Assert.Equal(500m, Assert.Single(january.CategoryBudgets).BudgetAmount);
        Assert.Equal(8000m, january.MonthlyBudget);

        await sut.UpdateGroupBudgetAsync("user1", "g1", 1200m, month: 1, year: 2027, scope: "this_month");
        january = await sut.GetBudgetAsync("user1", month: 1, year: 2027);
        var february = await sut.GetBudgetAsync("user1", month: 2, year: 2027);
        Assert.Equal(1200m, Assert.Single(january.GroupBudgets).BudgetAmount);
        Assert.Equal(2000m, Assert.Single(february.GroupBudgets).BudgetAmount);
        Assert.Equal(500m, Assert.Single(february.CategoryBudgets).BudgetAmount);
        Assert.Equal(8000m, february.MonthlyBudget);
    }

    [Fact]
    public async Task ThisMonthEdit_PreservesLaterOneMonthOverrideAndOngoingRule()
    {
        using var db = CreateDbContext();
        db.Categories.Add(new Category
        {
            Id = 1, UserId = "user1", NameAr = "قهوة", NameEn = "Coffee",
            Type = "Expense", IsActive = true
        });
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        await sut.UpdateCategoryBudgetAsync("user1", 1, 500m, month: 12, year: 2026, scope: "from_now_on");
        await sut.UpdateCategoryBudgetAsync("user1", 1, 700m, month: 1, year: 2027, scope: "this_month");
        await sut.UpdateCategoryBudgetAsync("user1", 1, 300m, month: 12, year: 2026, scope: "this_month");

        Assert.Equal(300m, Assert.Single((await sut.GetBudgetAsync("user1", 12, 2026)).CategoryBudgets).BudgetAmount);
        Assert.Equal(700m, Assert.Single((await sut.GetBudgetAsync("user1", 1, 2027)).CategoryBudgets).BudgetAmount);
        Assert.Equal(500m, Assert.Single((await sut.GetBudgetAsync("user1", 2, 2027)).CategoryBudgets).BudgetAmount);
    }

    [Fact]
    public async Task GroupBudget_IsIndependentFromChildCategoryBudgetsAndDoesNotDoubleCountSpending()
    {
        using var db = CreateDbContext();
        var group = new UserCategoryGroup { Id = "g1", UserId = "user1", Name = "Food & Drinks" };
        db.UserCategoryGroups.Add(group);
        db.Categories.AddRange(
            new Category { Id = 1, UserId = "user1", NameAr = "قهوة", NameEn = "Coffee", Type = "Expense", IsActive = true, GroupId = "g1" },
            new Category { Id = 2, UserId = "user1", NameAr = "بقالة", NameEn = "Groceries", Type = "Expense", IsActive = true, GroupId = "g1" }
        );
        db.WalletTransactions.AddRange(
            new WalletTransaction { Id = 1, UserId = "user1", CategoryId = 1, Amount = 125m, Type = "Withdrawal", Currency = "EGP", TransactionDate = new DateTime(2026, 12, 5, 12, 0, 0, DateTimeKind.Utc) },
            new WalletTransaction { Id = 2, UserId = "user1", CategoryId = 2, Amount = 250m, Type = "Expense", Currency = "EGP", TransactionDate = new DateTime(2026, 12, 6, 12, 0, 0, DateTimeKind.Utc) }
        );
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        await sut.UpdateMonthlyBudgetAsync("user1", 8000m, month: 12, year: 2026);
        await sut.UpdateGroupBudgetAsync("user1", "g1", 2000m, month: 12, year: 2026);
        await sut.UpdateCategoryBudgetAsync("user1", 1, 400m, month: 12, year: 2026);

        var result = await sut.GetBudgetAsync("user1", month: 12, year: 2026);

        Assert.Equal(375m, result.CurrentSpending);
        Assert.Equal(7625m, result.RemainingToSpend);
        var groupDto = Assert.Single(result.GroupBudgets);
        Assert.Equal(2000m, groupDto.BudgetAmount);
        Assert.Equal(375m, groupDto.Spent);
        // Unassigned = 8000 - 2000 (group cap covers its child categories without double-counting 400)
        Assert.Equal(6000m, result.UnassignedBudgetAmount);
    }

    [Fact]
    public async Task BillingCycle_Day31_ClampsShortMonthsProperly()
    {
        var (janStart, janEndExcl) = BudgetService.ComputeCycleBoundsLocal(2026, 1, 31);
        Assert.Equal(new DateTime(2026, 1, 31), janStart);
        Assert.Equal(new DateTime(2026, 2, 28), janEndExcl);

        var (febStart, febEndExcl) = BudgetService.ComputeCycleBoundsLocal(2026, 2, 31);
        Assert.Equal(new DateTime(2026, 2, 28), febStart);
        Assert.Equal(new DateTime(2026, 3, 31), febEndExcl);

        var (aprStart, aprEndExcl) = BudgetService.ComputeCycleBoundsLocal(2026, 4, 31);
        Assert.Equal(new DateTime(2026, 4, 30), aprStart);
        Assert.Equal(new DateTime(2026, 5, 31), aprEndExcl);
        await Task.CompletedTask;
    }

    [Fact]
    public async Task SpendingCalculation_SubtractsRefunds_ExcludesTransfersAndDeleted_ConvertsForeignCurrency()
    {
        using var db = CreateDbContext();
        db.Categories.Add(new Category { Id = 1, NameAr = "تسوق", NameEn = "Shopping", Type = "Expense", IsActive = true });
        db.WalletTransactions.AddRange(
            // 1000 EGP expense
            new WalletTransaction { Id = 1, UserId = "user1", CategoryId = 1, Amount = 1000m, Type = "Withdrawal", Currency = "EGP", TransactionDate = new DateTime(2026, 12, 5, 10, 0, 0, DateTimeKind.Utc) },
            // 200 EGP refund on same expense category
            new WalletTransaction { Id = 2, UserId = "user1", CategoryId = 1, Amount = 200m, Type = "Deposit", Tags = "refund", Currency = "EGP", TransactionDate = new DateTime(2026, 12, 6, 10, 0, 0, DateTimeKind.Utc) },
            // 10 USD * 50 = 500 EGP expense
            new WalletTransaction { Id = 3, UserId = "user1", CategoryId = 1, Amount = 10m, Type = "Expense", Currency = "USD", ExchangeRate = 50m, TransactionDate = new DateTime(2026, 12, 6, 11, 0, 0, DateTimeKind.Utc) },
            // Deleted expense (must be ignored)
            new WalletTransaction { Id = 4, UserId = "user1", CategoryId = 1, Amount = 9999m, Type = "Withdrawal", Currency = "EGP", IsDeleted = true, TransactionDate = new DateTime(2026, 12, 6, 12, 0, 0, DateTimeKind.Utc) },
            // Transfer (must be ignored)
            new WalletTransaction { Id = 5, UserId = "user1", CategoryId = 1, Amount = 5000m, Type = "Transfer", Currency = "EGP", TransactionDate = new DateTime(2026, 12, 6, 13, 0, 0, DateTimeKind.Utc) }
        );
        await db.SaveChangesAsync();

        var sut = CreateService(db);
        var result = await sut.GetBudgetAsync("user1", month: 12, year: 2026);

        // Net = 1000 - 200 + 500 = 1300 EGP
        Assert.Equal(1300m, result.CurrentSpending);
        Assert.Equal(1300m, result.CategoryBudgets.Single(c => c.CategoryId == 1).Spent);
    }
}
