using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;

namespace Mahfazti.UnitTests.Services;

public class OpeningBalanceLedgerTests
{
    private static Repository<T> Repo<T>(ApplicationDbContext db) where T : class =>
        new(db, NullLogger<Repository<T>>.Instance);

    [Fact]
    public async Task OpeningTransfer_DeleteRestoresBothAccounts_WithoutIncomeOrSpending()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        const string user = "opening-transfer-test";
        var source = new Account
        {
            UserId = user, Name = "Source", Type = "cash", Currency = "EGP",
            Balance = 1000m, InitialBalance = 1000m, IsMain = true
        };
        db.Accounts.Add(source);
        await db.SaveChangesAsync();

        var accounts = new AccountService(
            Repo<Account>(db), Repo<FinancialInstitution>(db),
            null!, null!, Repo<WalletTransaction>(db), null!,
            NullLogger<AccountService>.Instance);
        var wallet = new WalletService(
            Repo<WalletTransaction>(db), Repo<Category>(db), Repo<Account>(db),
            NullLogger<WalletService>.Instance);

        var created = await accounts.CreateAccountAsync(user, new CreateAccountDto
        {
            Name = "New wallet", Type = "cash", Currency = "EGP",
            Balance = 200m, InitialFinancialAccountId = source.Id
        });
        var opening = Assert.Single(db.WalletTransactions.Where(t => t.UserId == user));
        Assert.Equal("Transfer", opening.Type);
        Assert.Equal(source.Id, opening.AccountId);
        Assert.Equal(created.Id, opening.ToAccountId);
        Assert.Equal(800m, (await db.Accounts.FindAsync(source.Id))!.Balance);
        Assert.Equal(200m, (await db.Accounts.FindAsync(created.Id))!.Balance);

        var totals = await wallet.GetTransactionsAsync(user, new());
        Assert.Equal(0m, totals.TotalSpent);
        Assert.Equal(0m, totals.TotalReceived);
        Assert.Empty((await wallet.GetTransactionsAsync(user,
            new TransactionFilterDto { Type = "Deposit" })).Transactions);

        Assert.True(await wallet.DeleteTransactionAsync(opening.Id, user));
        Assert.Equal(1000m, (await db.Accounts.FindAsync(source.Id))!.Balance);
        Assert.Equal(0m, (await db.Accounts.FindAsync(created.Id))!.Balance);
        Assert.Equal(0m, (await db.Accounts.FindAsync(created.Id))!.InitialBalance);

        await accounts.UpdateAccountAsync(created.Id, user, new UpdateAccountDto
        {
            Name = "New wallet", Type = "cash", Currency = "EGP",
            Balance = 150m, InitialFinancialAccountId = source.Id,
            IsMain = created.IsMain
        });
        var linkedAdjustment = Assert.Single(db.WalletTransactions.Where(t =>
            t.UserId == user && !t.IsDeleted));
        Assert.Equal("Transfer", linkedAdjustment.Type);
        Assert.Equal(source.Id, linkedAdjustment.AccountId);
        Assert.Equal(created.Id, linkedAdjustment.ToAccountId);
        Assert.Equal(850m, (await db.Accounts.FindAsync(source.Id))!.Balance);
        Assert.Equal(150m, (await db.Accounts.FindAsync(created.Id))!.Balance);
        Assert.True(await wallet.DeleteTransactionAsync(linkedAdjustment.Id, user));
        Assert.Equal(1000m, (await db.Accounts.FindAsync(source.Id))!.Balance);
        Assert.Equal(0m, (await db.Accounts.FindAsync(created.Id))!.Balance);
    }

    [Fact]
    public async Task UnlinkedOpeningAndAdjustment_DeleteReversesOnlyTheirOwnDelta()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        const string user = "opening-adjustment-test";
        var accounts = new AccountService(
            Repo<Account>(db), Repo<FinancialInstitution>(db),
            null!, null!, Repo<WalletTransaction>(db), null!,
            NullLogger<AccountService>.Instance);
        var wallet = new WalletService(
            Repo<WalletTransaction>(db), Repo<Category>(db), Repo<Account>(db),
            NullLogger<WalletService>.Instance);

        var created = await accounts.CreateAccountAsync(user, new CreateAccountDto
        {
            Name = "Cash", Type = "cash", Currency = "EGP", Balance = 200m
        });
        var opening = Assert.Single(db.WalletTransactions.Where(t => t.UserId == user));
        await accounts.UpdateAccountAsync(created.Id, user, new UpdateAccountDto
        {
            Name = "Cash", Type = "cash", Currency = "EGP", Balance = 350m,
            IsMain = created.IsMain
        });
        var adjustment = Assert.Single(db.WalletTransactions.Where(t =>
            t.UserId == user && t.Id != opening.Id));
        Assert.Equal(150m, adjustment.Amount);
        Assert.Equal("Deposit", adjustment.Type);
        Assert.Equal(350m, (await db.Accounts.FindAsync(created.Id))!.Balance);
        Assert.Empty((await wallet.GetTransactionsAsync(user,
            new TransactionFilterDto { Type = "Deposit" })).Transactions);

        Assert.True(await wallet.DeleteTransactionAsync(adjustment.Id, user));
        Assert.Equal(200m, (await db.Accounts.FindAsync(created.Id))!.Balance);
        await accounts.UpdateAccountAsync(created.Id, user, new UpdateAccountDto
        {
            Name = "Cash", Type = "cash", Currency = "EGP", Balance = 120m,
            IsMain = created.IsMain
        });
        var downwardAdjustment = Assert.Single(db.WalletTransactions.Where(t =>
            t.UserId == user && !t.IsDeleted && t.Id != opening.Id));
        Assert.Equal("Withdrawal", downwardAdjustment.Type);
        Assert.Equal(80m, downwardAdjustment.Amount);
        Assert.True(await wallet.DeleteTransactionAsync(downwardAdjustment.Id, user));
        Assert.Equal(200m, (await db.Accounts.FindAsync(created.Id))!.Balance);
        Assert.True(await wallet.DeleteTransactionAsync(opening.Id, user));
        Assert.Equal(0m, (await db.Accounts.FindAsync(created.Id))!.Balance);
    }
}
