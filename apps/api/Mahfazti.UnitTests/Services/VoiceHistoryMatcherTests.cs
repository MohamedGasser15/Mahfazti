using Mahfazti.Core.Entities;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;

namespace Mahfazti.UnitTests.Services;

public sealed class VoiceHistoryMatcherTests
{
    [Fact]
    public async Task MatchesConfirmedMerchantWithinOneUserAndIgnoresDeletedRows()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();
        var coffee = new Category { NameAr = "قهوة", NameEn = "Coffee" };
        var other = new Category { NameAr = "تسوق", NameEn = "Shopping" };
        var account = new Account { UserId = "u1", Name = "محفظة كاش" };
        db.AddRange(coffee, other, account);
        await db.SaveChangesAsync();
        db.WalletTransactions.AddRange(
            new WalletTransaction { UserId = "u1", Type = "Withdrawal", Amount = 50,
                Title = "ستاربكس", Description = "قهوة ستاربكس", CategoryId = coffee.Id,
                AccountId = account.Id },
            new WalletTransaction { UserId = "u2", Type = "Withdrawal", Amount = 90,
                Title = "ستاربكس", Description = "قهوة ستاربكس", CategoryId = other.Id });
        await db.SaveChangesAsync();
        var repo = new Repository<WalletTransaction>(db, NullLogger<Repository<WalletTransaction>>.Instance);
        var matcher = new VoiceHistoryMatcher(repo);
        var match = await matcher.MatchAsync("u1", "جبت قهوة من ستاربكس ب80 جنيه",
            "Withdrawal", [coffee, other], [account]);
        Assert.Equal(coffee.Id, match.CategoryId);
        Assert.Equal(account.Id, match.SuggestedAccountId);

        var old = await db.WalletTransactions.FirstAsync(t => t.UserId == "u1");
        old.IsDeleted = true;
        await db.SaveChangesAsync();
        var deletedMatch = await matcher.MatchAsync("u1", "جبت قهوة من ستاربكس ب80 جنيه",
            "Withdrawal", [coffee, other], [account]);
        Assert.Null(deletedMatch.CategoryId);
    }

    [Fact]
    public async Task ConflictingCategoriesDeletedAccountAndOldTransactionsAreHandledSafely()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        var coffee = new Category { NameAr = "قهوة", NameEn = "Coffee" };
        var entertainment = new Category { NameAr = "ترفيه", NameEn = "Entertainment" };
        var deletedAccount = new Account { UserId = "u1", Name = "محفظة قديمة", IsDeleted = true };
        db.AddRange(coffee, entertainment, deletedAccount);
        await db.SaveChangesAsync();

        db.WalletTransactions.AddRange(
            new WalletTransaction
            {
                UserId = "u1", Type = "Withdrawal", Amount = 50,
                Title = "ستاربكس", Description = "ستاربكس", CategoryId = coffee.Id,
                AccountId = deletedAccount.Id, CreatedAt = DateTime.UtcNow.AddDays(-2)
            },
            new WalletTransaction
            {
                UserId = "u1", Type = "Withdrawal", Amount = 120,
                Title = "ستاربكس", Description = "ستاربكس", CategoryId = entertainment.Id,
                AccountId = deletedAccount.Id, CreatedAt = DateTime.UtcNow.AddDays(-1)
            },
            new WalletTransaction
            {
                UserId = "u1", Type = "Withdrawal", Amount = 40,
                Title = "كارفور", Description = "كارفور", CategoryId = coffee.Id,
                CreatedAt = DateTime.UtcNow.AddYears(-3)
            });
        await db.SaveChangesAsync();

        var repo = new Repository<WalletTransaction>(db, NullLogger<Repository<WalletTransaction>>.Instance);
        var matcher = new VoiceHistoryMatcher(repo);

        var conflictMatch = await matcher.MatchAsync("u1", "ستاربكس 80 جنيه",
            "Withdrawal", [coffee, entertainment], []);
        Assert.Null(conflictMatch.CategoryId);
        Assert.Null(conflictMatch.SuggestedAccountId);

        var oldMatch = await matcher.MatchAsync("u1", "كارفور 100 جنيه",
            "Withdrawal", [coffee, entertainment], []);
        Assert.Null(oldMatch.CategoryId);
    }
}
