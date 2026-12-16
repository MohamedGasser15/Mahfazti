using System.Reflection;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;

namespace Mahfazti.UnitTests.Services;

public class AiFinancialContextParityTests
{
    private static Repository<T> Repo<T>(ApplicationDbContext db) where T : class =>
        new(db, NullLogger<Repository<T>>.Instance);

    [Fact]
    public async Task Context_Uses_Wallet_Cashflow_Rules_For_Income_Refund_Fees_And_Unconverted_Currency()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        const string userId = "ai-parity-user";
        var date = new DateTime(DateTime.UtcNow.Year, DateTime.UtcNow.Month, 5, 12, 0, 0, DateTimeKind.Utc);
        var account = new Account { UserId = userId, Name = "Cash", Type = "cash", Currency = "EGP", Balance = 1000m };
        var category = new Category { UserId = userId, NameAr = "قهوة", NameEn = "Coffee", IsActive = true };
        db.Accounts.Add(account);
        db.Categories.Add(category);
        await db.SaveChangesAsync();

        db.WalletTransactions.AddRange(
            new WalletTransaction { UserId = userId, AccountId = account.Id, CategoryId = category.Id, Type = "Deposit", Amount = 100m, Currency = "EGP", Title = "Coffee income", TransactionDate = date },
            new WalletTransaction { UserId = userId, AccountId = account.Id, CategoryId = category.Id, Type = "Withdrawal", Amount = 100m, Currency = "EGP", Title = "Coffee expense", TransactionDate = date },
            new WalletTransaction { UserId = userId, AccountId = account.Id, CategoryId = category.Id, Type = "Deposit", Amount = 100m, Currency = "EGP", Tags = "promo, refund", Title = "Refund", TransactionDate = date },
            new WalletTransaction { UserId = userId, AccountId = account.Id, Type = "Transfer", Amount = 50m, TransferFee = 25m, Currency = "EGP", Title = "Transfer", TransactionDate = date },
            new WalletTransaction { UserId = userId, AccountId = account.Id, CategoryId = category.Id, Type = "Withdrawal", Amount = 50m, Currency = "USD", ExchangeRate = 0m, Title = "Unconverted", TransactionDate = date }
        );
        await db.SaveChangesAsync();

        using var http = new HttpClient();
        var service = new AiFinancialService(
            http, Repo<AiConversation>(db), Repo<AiMessage>(db), Repo<Account>(db),
            Repo<WalletTransaction>(db), Repo<Category>(db), Repo<UserBudget>(db),
            Mock.Of<IVoiceExpenseService>(), new ConfigurationBuilder().Build(),
            NullLogger<AiFinancialService>.Instance);
        var method = typeof(AiFinancialService).GetMethod("BuildUserFinancialContextAsync", BindingFlags.Instance | BindingFlags.NonPublic)!;
        var context = await (Task<string>)method.Invoke(service, new object[] { userId })!;

        Assert.Contains("دخل هذا الشهر (الاعتيادي): 100 جنيه", context);
        Assert.Contains("مصاريف هذا الشهر (الاستهلاكية): 25 جنيه", context);
        Assert.Contains("أخرى: 25 جنيه", context);
        Assert.DoesNotContain("قهوة: 100 جنيه", context);
        Assert.Contains("غير مكتملة", context);
        Assert.Contains("USD", context);
    }
}
