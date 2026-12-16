using System.Security.Claims;
using Mahfazti.Api.Controllers;
using Mahfazti.Core.DTOs.Budget;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public sealed class BudgetCategoryMutationSqliteTests
{
    [Fact]
    public async Task Category_creation_group_assignment_and_budgets_commit_or_roll_back_together()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        Repository<T> Repo<T>() where T : class => new(db, Mock.Of<ILogger<Repository<T>>>());
        var categoryService = new CategoryService(Repo<Category>(), Mock.Of<ILogger<CategoryService>>());
        var groupService = new CategoryGroupService(
            Repo<UserCategoryGroup>(), Repo<Category>(), Mock.Of<ILogger<CategoryGroupService>>());
        var budgetService = new BudgetService(
            Repo<UserBudget>(), Repo<WalletTransaction>(), Repo<Category>(), Repo<CategoryBudget>(),
            Mock.Of<ILogger<BudgetService>>(), Repo<GroupBudget>(), Repo<UserCategoryGroup>(),
            Repo<BudgetBillingCycleRule>());
        var controller = new BudgetController(budgetService, categoryService, groupService, db)
        {
            ControllerContext = new ControllerContext
            {
                HttpContext = new DefaultHttpContext
                {
                    User = new ClaimsPrincipal(new ClaimsIdentity(
                        new[] { new Claim(ClaimTypes.NameIdentifier, "user1") }, "test"))
                }
            }
        };

        db.UserCategoryGroups.Add(new UserCategoryGroup
        {
            Id = "food", UserId = "user1", Name = "Food & Drinks", CreatedAt = DateTime.UtcNow
        });
        await db.SaveChangesAsync();

        var mismatched = await controller.ApplyCategoryMutation(new ApplyBudgetCategoryMutationDto
        {
            NameAr = "مخبوزات", NameEn = "Bakery", ChangeGroup = true,
            GroupId = "food", CategoryBudget = 50m,
            GroupBudgetGroupId = "missing-group", GroupBudget = 100m,
            Month = 12, Year = 2026
        });
        Assert.IsType<BadRequestObjectResult>(mismatched);

        var rejected = await controller.ApplyCategoryMutation(new ApplyBudgetCategoryMutationDto
        {
            NameAr = "مخبوزات", NameEn = "Bakery", ChangeGroup = false,
            CategoryBudget = 50m,
            GroupBudgetGroupId = "missing-group", GroupBudget = 100m,
            Month = 12, Year = 2026
        });
        Assert.IsType<NotFoundObjectResult>(rejected);
        db.ChangeTracker.Clear();
        Assert.False(await db.Categories.AnyAsync(c => c.UserId == "user1"));
        Assert.False(await db.CategoryBudgets.AnyAsync());

        var saved = await controller.ApplyCategoryMutation(new ApplyBudgetCategoryMutationDto
        {
            NameAr = "مخبوزات", NameEn = "Bakery", ChangeGroup = true,
            GroupId = "food", CategoryBudget = 50m,
            GroupBudgetGroupId = "food", GroupBudget = 100m,
            Month = 12, Year = 2026
        });
        Assert.IsType<OkObjectResult>(saved);
        db.ChangeTracker.Clear();
        var category = await db.Categories.SingleAsync(c => c.UserId == "user1" && c.NameEn == "Bakery");
        Assert.Equal("food", category.GroupId);
        Assert.Equal(50m, (await db.CategoryBudgets.SingleAsync()).BudgetAmount);
        Assert.Equal(100m, (await db.GroupBudgets.SingleAsync()).BudgetAmount);

        var income = new Category
        {
            UserId = "user1", NameAr = "دخل", NameEn = "Income", IsActive = true
        };
        db.Categories.Add(income);
        await db.SaveChangesAsync();
        Assert.IsType<OkObjectResult>(await controller.ApplyCategoryMutation(new ApplyBudgetCategoryMutationDto
        {
            CategoryId = income.Id, NameAr = "راتب", NameEn = "Salary"
        }));
        db.ChangeTracker.Clear();
        var updatedCategory = await db.Categories.SingleAsync(c => c.Id == income.Id);
        Assert.Equal("Salary", updatedCategory.NameEn);
        Assert.Equal("راتب", updatedCategory.NameAr);
    }
}
