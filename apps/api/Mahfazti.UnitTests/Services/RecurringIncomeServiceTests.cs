using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public class RecurringIncomeServiceTests
{
    private static (ApplicationDbContext Db, RecurringIncomeService Sut) CreateSut(
        Dictionary<string, decimal>? liveRates = null)
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase($"RecurringIncomeTests_{Guid.NewGuid()}")
            .Options;
        var db = new ApplicationDbContext(options);

        var rateMock = new Mock<IExchangeRateService>();
        rateMock.Setup(x => x.FetchLiveRatesAgainstEgpAsync())
            .ReturnsAsync(liveRates);

        var sut = new RecurringIncomeService(
            new Repository<RecurringIncomeSource>(db, NullLogger<Repository<RecurringIncomeSource>>.Instance),
            new Repository<RecurringIncomePayout>(db, NullLogger<Repository<RecurringIncomePayout>>.Instance),
            new Repository<Account>(db, NullLogger<Repository<Account>>.Instance),
            new Repository<Category>(db, NullLogger<Repository<Category>>.Instance),
            new Repository<WalletTransaction>(db, NullLogger<Repository<WalletTransaction>>.Instance),
            NullLogger<RecurringIncomeService>.Instance,
            rateMock.Object);

        return (db, sut);
    }

    private static async Task<(Account Cash, Account UsdBank, Account Cert, Category Salary)> SeedAsync(
        ApplicationDbContext db, string userId = "u1")
    {
        var cash = new Account { UserId = userId, Name = "Cash", Type = "cash", Currency = "EGP", Balance = 1000m };
        var usdBank = new Account { UserId = userId, Name = "USD Bank", Type = "bank", Currency = "USD", Balance = 100m };
        var cert = new Account { UserId = userId, Name = "CD 27%", Type = "certificate", Currency = "EGP", Balance = 50000m };
        var salary = new Category { UserId = userId, NameAr = "راتب", NameEn = "Salary", Type = "Income" };

        db.Accounts.AddRange(cash, usdBank, cert);
        db.Categories.Add(salary);
        await db.SaveChangesAsync();
        return (cash, usdBank, cert, salary);
    }

    [Fact]
    public async Task CreateSource_SaveSourceOnly_DoesNotCreateTransactionOrChangeBalance()
    {
        var (db, sut) = CreateSut();
        var (cash, _, _, salary) = await SeedAsync(db);

        var created = await sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "Salary",
            ExpectedAmount = 15000m,
            Currency = "EGP",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 12, 25),
            RecordingMode = "manual",
            RecordTodayPayment = false,
        });

        Assert.Equal("Salary", created.Name);
        Assert.Equal(15000m, created.ExpectedAmount);
        Assert.Null(created.LastPayoutDate);

        var reloadedCash = await db.Accounts.FindAsync(cash.Id);
        Assert.Equal(1000m, reloadedCash!.Balance);
        Assert.Empty(db.WalletTransactions.ToList());
        Assert.Empty(db.RecurringIncomePayouts.ToList());
    }

    [Fact]
    public async Task CreateSource_SaveAndRecordToday_CreditsAccountOnce_AndRecordPaymentWithActualAmount()
    {
        var (db, sut) = CreateSut();
        var (cash, _, _, salary) = await SeedAsync(db);

        var created = await sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "Freelance",
            ExpectedAmount = 5000m,
            Currency = "EGP",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 12, 1),
            RecordingMode = "manual",
            RecordTodayPayment = true,
            TodayPaymentAmount = 5500m,
            TodayPaymentDate = new DateTime(2026, 12, 9),
        });

        Assert.Equal(5500m, created.LastPayoutAmount);
        Assert.Equal(6500m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
        Assert.Single(db.WalletTransactions.ToList());

        // Record a second payment with a different actual amount
        var payout = await sut.RecordPaymentAsync("u1", created.Id, new RecordRecurringIncomePaymentDto
        {
            ActualAmount = 4800m,
            PaymentDate = new DateTime(2027, 1, 2),
        });

        Assert.Equal(4800m, payout.CreditedAmount);
        Assert.Equal(11300m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
        Assert.Equal(2, db.WalletTransactions.Count());
    }

    [Fact]
    public void Schedule_WeeklyMonthlyEndOfMonthAndLeapYear_AdvancesWithoutUtcShift()
    {
        // End of month: Jan 31 -> Feb 28 (non-leap) -> Mar 31 (anchor preserved)
        var jan31 = new DateTime(2025, 1, 31, 23, 30, 0, DateTimeKind.Local);
        var feb = RecurringIncomeSchedule.AdvanceNextDate(jan31, "monthly", anchorDay: 31);
        Assert.Equal(new DateTime(2025, 2, 28, 0, 0, 0, DateTimeKind.Utc), feb);

        var mar = RecurringIncomeSchedule.AdvanceNextDate(feb, "monthly", anchorDay: 31);
        Assert.Equal(new DateTime(2025, 3, 31, 0, 0, 0, DateTimeKind.Utc), mar);

        // Leap year: Feb 29, 2024 + 1 year -> Feb 28, 2025 -> + 3 years -> Feb 29, 2028
        var leapDay = new DateTime(2024, 2, 29, 0, 0, 0, DateTimeKind.Utc);
        var y2025 = RecurringIncomeSchedule.AdvanceNextDate(leapDay, "yearly", anchorDay: 29);
        Assert.Equal(new DateTime(2025, 2, 28, 0, 0, 0, DateTimeKind.Utc), y2025);

        // Weekly
        var w = RecurringIncomeSchedule.AdvanceNextDate(new DateTime(2026, 12, 1), "weekly", 1);
        Assert.Equal(new DateTime(2026, 12, 8, 0, 0, 0, DateTimeKind.Utc), w);

        // Custom every 2 weeks
        var c = RecurringIncomeSchedule.AdvanceNextDate(new DateTime(2026, 12, 1), "custom", 1, 2, "weeks");
        Assert.Equal(new DateTime(2026, 12, 15, 0, 0, 0, DateTimeKind.Utc), c);
    }

    [Fact]
    public async Task AutoAdd_RecordsOncePerDueDate_ManualNeverAutoPosts_AndPauseStopsAuto()
    {
        var (db, sut) = CreateSut();
        var (cash, _, _, salary) = await SeedAsync(db);
        var dueDate = new DateTime(2026, 12, 9, 0, 0, 0, DateTimeKind.Utc);

        var autoSrc = await sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "Auto Salary",
            ExpectedAmount = 10000m,
            Currency = "EGP",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = dueDate,
            RecordingMode = "auto",
        });

        await sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "Manual Bonus",
            ExpectedAmount = 3000m,
            Currency = "EGP",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = dueDate,
            RecordingMode = "manual",
        });

        // Concurrent/repeated calls on the same due date must record Auto Salary ONLY ONCE and never Manual Bonus
        var r1 = await sut.ProcessDueAutoPayoutsAsync(dueDate);
        var r2 = await sut.ProcessDueAutoPayoutsAsync(dueDate);

        Assert.Equal(1, r1);
        Assert.Equal(0, r2);
        Assert.Equal(11000m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
        Assert.Single(db.WalletTransactions.ToList());

        // Pause Auto Salary and advance to next month -> must NOT auto-post
        await sut.ToggleStatusAsync("u1", autoSrc.Id, false);
        var r3 = await sut.ProcessDueAutoPayoutsAsync(new DateTime(2027, 1, 9, 0, 0, 0, DateTimeKind.Utc));
        Assert.Equal(0, r3);

        // Resume -> now posts for Jan 9
        await sut.ToggleStatusAsync("u1", autoSrc.Id, true);
        var r4 = await sut.ProcessDueAutoPayoutsAsync(new DateTime(2027, 1, 9, 0, 0, 0, DateTimeKind.Utc));
        Assert.Equal(1, r4);
        Assert.Equal(21000m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
    }

    [Fact]
    public async Task UpdateSource_AffectsFutureOnly_AndDeletePreservesHistory()
    {
        var (db, sut) = CreateSut();
        var (cash, _, _, salary) = await SeedAsync(db);

        var src = await sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "Salary",
            ExpectedAmount = 10000m,
            Currency = "EGP",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 12, 1),
            RecordingMode = "manual",
            RecordTodayPayment = true,
            TodayPaymentAmount = 10000m,
        });

        await sut.UpdateSourceAsync("u1", src.Id, new UpdateRecurringIncomeDto
        {
            Name = "Salary Updated",
            ExpectedAmount = 12000m,
            Currency = "EGP",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2027, 1, 1),
            RecordingMode = "manual",
        });

        // Historical transaction remains 10,000
        var tx = db.WalletTransactions.Single();
        Assert.Equal(10000m, tx.Amount);

        // Delete source preserving history
        await sut.DeleteSourceAsync("u1", src.Id, deletePastTransactions: false);
        Assert.Equal(11000m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
        Assert.Single(db.WalletTransactions.ToList());
    }

    [Fact]
    public async Task MultiCurrency_RequiresExplicitOrLiveRate_AndRejectsCertificateAccount()
    {
        var (db, sut) = CreateSut(liveRates: null);
        var (cash, usdBank, cert, salary) = await SeedAsync(db);

        // Certificate account cannot be used as deposit account for general recurring income
        await Assert.ThrowsAsync<ArgumentException>(() => sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "Duplicate Cert",
            ExpectedAmount = 1000m,
            Currency = "EGP",
            DepositAccountId = cert.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 12, 10),
        }));

        // USD source into EGP Cash without rate must fail (never assumes 1:1)
        await Assert.ThrowsAsync<ArgumentException>(() => sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "USD Gig",
            ExpectedAmount = 100m,
            Currency = "USD",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 12, 10),
            RecordTodayPayment = true,
        }));

        // With explicit rate 50: 100 USD -> 5,000 EGP credited to Cash
        await sut.CreateSourceAsync("u1", new CreateRecurringIncomeDto
        {
            Name = "USD Gig",
            ExpectedAmount = 100m,
            Currency = "USD",
            CategoryId = salary.Id,
            DepositAccountId = cash.Id,
            Frequency = "monthly",
            NextExpectedDate = new DateTime(2026, 12, 10),
            RecordTodayPayment = true,
            ExchangeRate = 50m,
        });

        Assert.Equal(6000m, (await db.Accounts.FindAsync(cash.Id))!.Balance);
    }
}
