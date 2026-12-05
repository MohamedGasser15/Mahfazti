using Mahfazti.Core.Entities;
using Mahfazti.Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Mahfazti.Api.Services;

public sealed class AccountClosureService(
    ApplicationDbContext db,
    UserManager<ApplicationUser> userManager)
{
    public async Task<bool?> RequiresPasswordAsync(int userId)
    {
        var user = await userManager.FindByIdAsync(userId.ToString());
        return user == null ? null : await userManager.HasPasswordAsync(user);
    }

    public async Task<bool> CloseAsync(int userId, string? password, CancellationToken cancellationToken)
    {
        var user = await userManager.FindByIdAsync(userId.ToString());
        if (user == null) return false;

        if (await userManager.HasPasswordAsync(user) &&
            (string.IsNullOrWhiteSpace(password) ||
             !await userManager.CheckPasswordAsync(user, password)))
        {
            throw new UnauthorizedAccessException("Current password is required and must be correct.");
        }

        var owner = userId.ToString();
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);

        // Dependents are removed first, including soft-deleted rows hidden by query filters.
        await db.SavingsGoalTransactions.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.CertificatePayouts.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.PortfolioTransactions.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.CertificateMaturityTransfers.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.CertificateGoalLinks.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.GoldGoalLinks.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);

        await db.CreditCardInstallmentItems
            .Where(x => db.CreditCardInstallmentPlans.Any(p => p.Id == x.PlanId && p.UserId == owner))
            .ExecuteDeleteAsync(cancellationToken);
        await db.CreditCardInstallmentPlans.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.CreditCardStatements.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);

        await db.AccountMetalValuationSnapshots.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.AccountMetalTransactions.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.AccountAssetTransactions.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.PortfolioPositions.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.WalletTransactions.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.SavingsGoals.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.UserRecurringBills.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.Accounts.IgnoreQueryFilters().Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);

        await db.CategoryBudgets
            .Where(x => db.UserBudgets.Any(b => b.Id == x.UserBudgetId && b.UserId == owner))
            .ExecuteDeleteAsync(cancellationToken);
        await db.UserBudgets.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.Categories.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.UserCategoryGroups.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.UserPreferences.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);

        await db.AiMessages
            .Where(x => db.AiConversations.Any(c => c.Id == x.ConversationId && c.UserId == owner))
            .ExecuteDeleteAsync(cancellationToken);
        await db.AiConversations.Where(x => x.UserId == owner).ExecuteDeleteAsync(cancellationToken);
        await db.PaymentLogs.Where(x => x.UserId == userId || x.UserEmail == user.Email).ExecuteDeleteAsync(cancellationToken);
        await db.UserSubscriptions.Where(x => x.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        await db.RefreshTokens.Where(x => x.UserId == userId).ExecuteDeleteAsync(cancellationToken);

        if (user.Email is { } email)
        {
            await db.EmailVerifications.Where(x => x.Email == email).ExecuteDeleteAsync(cancellationToken);
            await db.PasswordResetVerifications.Where(x => x.Email == email).ExecuteDeleteAsync(cancellationToken);
        }

        var result = await userManager.DeleteAsync(user);
        if (!result.Succeeded)
            throw new InvalidOperationException("Could not close account: " + string.Join("; ", result.Errors.Select(e => e.Description)));

        await transaction.CommitAsync(cancellationToken);
        return true;
    }
}
