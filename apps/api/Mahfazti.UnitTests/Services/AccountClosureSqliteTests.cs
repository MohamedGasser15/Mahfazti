using Mahfazti.Api.Services;
using Mahfazti.Core.Entities;
using Mahfazti.Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public sealed class AccountClosureSqliteTests
{
    [Fact]
    public async Task Closing_account_requires_password_and_removes_only_owners_data()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddDbContext<ApplicationDbContext>(options => options.UseSqlite(connection));
        services.AddIdentityCore<ApplicationUser>()
            .AddRoles<ApplicationRole>()
            .AddEntityFrameworkStores<ApplicationDbContext>();
        services.AddScoped<AccountClosureService>();
        using var provider = services.BuildServiceProvider();
        using var scope = provider.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        var users = scope.ServiceProvider.GetRequiredService<UserManager<ApplicationUser>>();
        var service = scope.ServiceProvider.GetRequiredService<AccountClosureService>();
        await db.Database.EnsureCreatedAsync();

        var owner = new ApplicationUser { UserName = "close@example.com", Email = "close@example.com" };
        var other = new ApplicationUser { UserName = "other@example.com", Email = "other@example.com" };
        var external = new ApplicationUser { UserName = "external@example.com", Email = "external@example.com" };
        Assert.True((await users.CreateAsync(owner, "Password123!")).Succeeded);
        Assert.True((await users.CreateAsync(other, "Password123!")).Succeeded);
        Assert.True((await users.CreateAsync(external)).Succeeded);
        Assert.True(await service.RequiresPasswordAsync(owner.Id));
        Assert.False(await service.RequiresPasswordAsync(external.Id));
        var account = new Account { UserId = owner.Id.ToString(), Name = "Bank", Type = "bank" };
        var otherAccount = new Account { UserId = other.Id.ToString(), Name = "Other", Type = "bank" };
        var portfolio = new Account { UserId = owner.Id.ToString(), Name = "Broker", Type = "investment" };
        db.Accounts.AddRange(account, otherAccount, portfolio);
        await db.SaveChangesAsync();
        db.WalletTransactions.Add(new WalletTransaction { UserId = owner.Id.ToString(), AccountId = account.Id, Title = "Old transaction", Amount = 5 });
        var goal = new SavingsGoal { UserId = owner.Id.ToString(), Name = "Goal", TargetAmount = 100 };
        db.SavingsGoals.Add(goal);
        var plan = new CreditCardInstallmentPlan { UserId = owner.Id.ToString(), AccountId = account.Id, Title = "Plan", InstallmentCount = 2 };
        db.CreditCardInstallmentPlans.Add(plan);
        var position = new PortfolioPosition { UserId = owner.Id.ToString(), PortfolioAccountId = portfolio.Id, Symbol = "AAPL", Name = "Apple" };
        db.PortfolioPositions.Add(position);
        var conversation = new AiConversation { UserId = owner.Id.ToString(), Title = "Private chat" };
        db.AiConversations.Add(conversation);
        db.EmailVerifications.Add(new EmailVerification { Email = owner.Email!, CodeHash = "hash" });
        await db.SaveChangesAsync();
        db.SavingsGoalTransactions.Add(new SavingsGoalTransaction { UserId = owner.Id.ToString(), SavingsGoalId = goal.Id, SourceAccountId = account.Id, Amount = 5 });
        db.CreditCardInstallmentItems.Add(new CreditCardInstallmentItem { PlanId = plan.Id, InstallmentNumber = 1 });
        db.PortfolioTransactions.Add(new PortfolioTransaction { UserId = owner.Id.ToString(), PortfolioAccountId = portfolio.Id, PositionId = position.Id });
        db.AiMessages.Add(new AiMessage { ConversationId = conversation.Id, Content = "Private details" });
        await db.SaveChangesAsync();

        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => service.CloseAsync(owner.Id, "wrong", CancellationToken.None));
        Assert.NotNull(await users.FindByIdAsync(owner.Id.ToString()));
        Assert.True(await db.Accounts.AnyAsync(x => x.UserId == owner.Id.ToString()));

        Assert.True(await service.CloseAsync(owner.Id, "Password123!", CancellationToken.None));
        db.ChangeTracker.Clear();
        Assert.Null(await users.FindByIdAsync(owner.Id.ToString()));
        Assert.False(await db.Accounts.IgnoreQueryFilters().AnyAsync(x => x.UserId == owner.Id.ToString()));
        Assert.False(await db.WalletTransactions.IgnoreQueryFilters().AnyAsync(x => x.UserId == owner.Id.ToString()));
        Assert.False(await db.SavingsGoals.AnyAsync(x => x.UserId == owner.Id.ToString()));
        Assert.False(await db.SavingsGoalTransactions.AnyAsync(x => x.UserId == owner.Id.ToString()));
        Assert.False(await db.CreditCardInstallmentItems.AnyAsync());
        Assert.False(await db.PortfolioTransactions.AnyAsync(x => x.UserId == owner.Id.ToString()));
        Assert.False(await db.AiMessages.AnyAsync());
        Assert.False(await db.EmailVerifications.AnyAsync(x => x.Email == "close@example.com"));
        Assert.True(await db.Accounts.AnyAsync(x => x.UserId == other.Id.ToString()));
        Assert.NotNull(await users.FindByIdAsync(other.Id.ToString()));
        Assert.True(await service.CloseAsync(external.Id, null, CancellationToken.None));
        Assert.Null(await users.FindByIdAsync(external.Id.ToString()));
    }
}
