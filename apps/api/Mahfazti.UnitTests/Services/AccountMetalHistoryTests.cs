using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public class AccountMetalHistoryTests
{
    [Fact]
    public async Task HistoricalMarketHistory_UsesOwnedGramsAndChangesAfterSale()
    {
        var account = new Account { Id = 7, UserId = "owner", Type = "gold", Currency = "EGP" };
        var accounts = new Mock<IRepository<Account>>();
        accounts.Setup(r => r.GetAsync(It.IsAny<Expression<Func<Account, bool>>>(),
                It.IsAny<string?>(), It.IsAny<bool>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync(account);
        var transactions = new List<AccountMetalTransaction>
        {
            new() { Id = 1, AccountId = 7, UserId = "owner", Type = "Buy", Karat = "24", WeightGrams = 10, TransactionDate = DateTime.UtcNow.Date.AddDays(-10) },
            new() { Id = 2, AccountId = 7, UserId = "owner", Type = "Sell", Karat = "24", WeightGrams = 4, TransactionDate = DateTime.UtcNow.Date.AddDays(-8) }
        };
        var metalRepo = new Mock<IRepository<AccountMetalTransaction>>();
        metalRepo.Setup(r => r.GetAllAsync(It.IsAny<Expression<Func<AccountMetalTransaction, bool>>>(),
                It.IsAny<string?>(), It.IsAny<bool>(),
                It.IsAny<Func<IQueryable<AccountMetalTransaction>, IOrderedQueryable<AccountMetalTransaction>>>(),
                It.IsAny<int?>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<AccountMetalTransaction, bool>> filter, string? _, bool __,
                Func<IQueryable<AccountMetalTransaction>, IOrderedQueryable<AccountMetalTransaction>>? orderBy,
                int? take, CancellationToken ___) =>
            {
                IQueryable<AccountMetalTransaction> query = transactions.AsQueryable().Where(filter);
                if (orderBy != null) query = orderBy(query);
                return query.ToList();
            });
        var historical = new Mock<IMetalHistoricalDataService>();
        historical.Setup(s => s.GetPricesAsync("gold", "EGP", It.IsAny<DateTime>()))
            .ReturnsAsync(new List<MetalHistoricalPricePoint>
            {
                new(DateTime.UtcNow.Date.AddDays(-9), 3110.34768m, 1m),
                new(DateTime.UtcNow.Date.AddDays(-7), 3110.34768m, 1m)
            });
        var service = new AccountService(accounts.Object,
            Mock.Of<IRepository<FinancialInstitution>>(), metalRepo.Object,
            Mock.Of<IRepository<AccountAssetTransaction>>(), Mock.Of<IRepository<WalletTransaction>>(),
            Mock.Of<IPreciousMetalsService>(), Mock.Of<ILogger<AccountService>>(),
            null, historical.Object);

        var points = await service.GetMetalValuationHistoryAsync(7, "owner", "1M");

        Assert.Equal(2, points!.Count);
        Assert.Equal(1000m, points[0].Value);
        Assert.Equal(600m, points[1].Value);
        Assert.All(points, p => Assert.Equal("historical_market", p.ValuationMethod));
    }

    [Fact]
    public async Task History_FiltersOwnerCurrencyAndRange_ThenKeepsLastValuePerDay()
    {
        var now = DateTime.UtcNow;
        var account = new Account { Id = 7, UserId = "owner", Type = "gold", Currency = "EGP" };
        var accounts = new Mock<IRepository<Account>>();
        accounts.Setup(r => r.GetAsync(It.IsAny<Expression<Func<Account, bool>>>(),
                It.IsAny<string?>(), It.IsAny<bool>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<Account, bool>> filter, string? _, bool __, CancellationToken ___) =>
                filter.Compile()(account) ? account : null);

        var snapshots = new List<AccountMetalValuationSnapshot>
        {
            new() { Id = 1, AccountId = 7, UserId = "owner", Currency = "EGP", RecordedAt = now.AddMonths(-2), Value = 100 },
            new() { Id = 2, AccountId = 7, UserId = "owner", Currency = "EGP", RecordedAt = now.Date.AddHours(9), Value = 110 },
            new() { Id = 3, AccountId = 7, UserId = "owner", Currency = "EGP", RecordedAt = now.Date.AddHours(12), Value = 120 },
            new() { Id = 4, AccountId = 7, UserId = "owner", Currency = "USD", RecordedAt = now, Value = 5 },
            new() { Id = 5, AccountId = 7, UserId = "other", Currency = "EGP", RecordedAt = now, Value = 999 }
        };
        var snapshotRepo = new Mock<IRepository<AccountMetalValuationSnapshot>>();
        snapshotRepo.Setup(r => r.GetAllAsync(
                It.IsAny<Expression<Func<AccountMetalValuationSnapshot, bool>>>(),
                It.IsAny<string?>(), It.IsAny<bool>(),
                It.IsAny<Func<IQueryable<AccountMetalValuationSnapshot>, IOrderedQueryable<AccountMetalValuationSnapshot>>>(),
                It.IsAny<int?>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync((Expression<Func<AccountMetalValuationSnapshot, bool>> filter, string? _, bool __,
                Func<IQueryable<AccountMetalValuationSnapshot>, IOrderedQueryable<AccountMetalValuationSnapshot>>? orderBy,
                int? take, CancellationToken ___) =>
            {
                IQueryable<AccountMetalValuationSnapshot> query = snapshots.AsQueryable().Where(filter);
                if (orderBy != null) query = orderBy(query);
                if (take.HasValue) query = query.Take(take.Value);
                return query.ToList();
            });

        var service = new AccountService(accounts.Object,
            Mock.Of<IRepository<FinancialInstitution>>(),
            Mock.Of<IRepository<AccountMetalTransaction>>(),
            Mock.Of<IRepository<AccountAssetTransaction>>(),
            Mock.Of<IRepository<WalletTransaction>>(),
            Mock.Of<IPreciousMetalsService>(),
            Mock.Of<ILogger<AccountService>>(), snapshotRepo.Object);

        var month = await service.GetMetalValuationHistoryAsync(7, "owner", "1M");
        var all = await service.GetMetalValuationHistoryAsync(7, "owner", "ALL");

        Assert.Single(month!);
        Assert.Equal(120, month![0].Value);
        Assert.Equal(2, all!.Count);
        Assert.Equal(100, all[0].Value);
        Assert.Null(await service.GetMetalValuationHistoryAsync(7, "other", "ALL"));
        await Assert.ThrowsAsync<ArgumentException>(() =>
            service.GetMetalValuationHistoryAsync(7, "owner", "bad"));
    }
}
