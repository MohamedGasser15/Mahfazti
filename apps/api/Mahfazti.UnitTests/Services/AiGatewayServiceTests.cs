using System.Linq.Expressions;
using System.Net;
using System.Text;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Mahfazti.Infrastructure.Services;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;

namespace Mahfazti.UnitTests.Services;

public sealed class AiGatewayServiceTests
{
    [Fact]
    public async Task FallbackCountsOneUserRequestAndTwoProviderAttempts()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();
        var key = Convert.ToBase64String(Enumerable.Range(0, 32).Select(x => (byte)x).ToArray());
        var settings = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["AiGateway:MasterKey"] = key
        }).Build();
        var handler = new ReplyHandler();
        var service = new AiGatewayService(db, new HttpClient(handler), settings,
            NullLogger<AiGatewayService>.Instance);
        var credential = new AiGatewayCredential
        {
            Name = "test", ProjectId = "paid-test", IsPaidVerified = true,
            EncryptedKey = service.EncryptKey("test-key-123456789")
        };
        var modelA = new AiGatewayModel { ProviderModelId = "gemma-test-a", SupportsJson = true };
        var modelB = new AiGatewayModel { ProviderModelId = "gemma-test-b", SupportsJson = true };
        var cloudSetting = new AiGatewaySetting { CloudEnabled = false };
        db.AddRange(credential, modelA, modelB, cloudSetting);
        await db.SaveChangesAsync();
        db.AiGatewayRoutes.AddRange(
            new AiGatewayRoute { Feature = "voice", PlanId = "plan-free", Role = "primary", CredentialId = credential.Id,
                ModelId = modelA.Id, UserDailyLimit = 1, UserMonthlyLimit = 1, GlobalDailyLimit = 10, GlobalDailyBudgetUsd = 1,
                Rpm = 5, Rpd = 10, Tpm = 250000 },
            new AiGatewayRoute { Feature = "voice", PlanId = "plan-free", Role = "fallback", CredentialId = credential.Id,
                ModelId = modelB.Id, UserDailyLimit = 1, UserMonthlyLimit = 1, GlobalDailyLimit = 10, GlobalDailyBudgetUsd = 1,
                Rpm = 5, Rpd = 10, Tpm = 250000 });
        await db.SaveChangesAsync();

        Assert.Null(await service.GenerateAsync("12", "voice", "spent 50", true));
        Assert.Equal(0, handler.Calls);
        cloudSetting.CloudEnabled = true;
        await db.SaveChangesAsync();

        var result = await service.GenerateAsync("12", "voice", "spent 50", true);
        Assert.NotNull(result);
        Assert.Equal("gemma-test-b", result.ModelId);
        Assert.Equal(1, await db.AiGatewayUsages.CountAsync());
        Assert.Equal(2, await db.AiGatewayAttempts.CountAsync());
        Assert.Equal(1, await db.AiGatewayAttempts.CountAsync(a => a.FallbackReason == "rate-limit"));
        Assert.Null(await service.GenerateAsync("12", "voice", "spent 80", true));
        Assert.Equal(2, handler.Calls);
        Assert.DoesNotContain("spent 50", string.Join(" ", await db.AiGatewayUsages.Select(u => u.Source).ToListAsync()));
    }

    private sealed class ReplyHandler : HttpMessageHandler
    {
        public int Calls { get; private set; }
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Calls++;
            Assert.True(request.Headers.Contains("x-goog-api-key"));
            Assert.DoesNotContain("key=", request.RequestUri!.Query);
            if (Calls == 1) return Task.FromResult(new HttpResponseMessage(HttpStatusCode.TooManyRequests));
            var body = "{\"candidates\":[{\"content\":{\"parts\":[{\"text\":\"{\\\"amount\\\":50}\"}]}}],\"usageMetadata\":{\"promptTokenCount\":12,\"candidatesTokenCount\":8}}";
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            { Content = new StringContent(body, Encoding.UTF8, "application/json") });
        }
    }

    [Fact]
    public async Task ParseVoiceExpenseRejectsMultipleSpokenAmountsAndInvalidCloudProposals()
    {
        var food = new Category { Id = 2, NameAr = "طعام", NameEn = "Food", IsActive = true };
        var catRepo = new Mock<IRepository<Category>>();
        catRepo.Setup(x => x.GetAllAsync(It.IsAny<Expression<Func<Category, bool>>>(), null, false, null, null, default))
            .ReturnsAsync([food]);
        catRepo.Setup(x => x.GetAsync(It.IsAny<Expression<Func<Category, bool>>>(), null, false, default))
            .ReturnsAsync(food);
        var accRepo = new Mock<IRepository<Account>>();
        accRepo.Setup(x => x.GetAllAsync(It.IsAny<Expression<Func<Account, bool>>>(), null, false, null, null, default))
            .ReturnsAsync([new Account { Id = 7, UserId = "u1", Name = "محفظة كاش" }]);
        var gateway = new Mock<IAiGateway>();
        var voiceService = new VoiceExpenseService(catRepo.Object, NullLogger<VoiceExpenseService>.Instance);
        var financial = new AiFinancialService(
            new HttpClient(), Mock.Of<IRepository<AiConversation>>(), Mock.Of<IRepository<AiMessage>>(),
            accRepo.Object, Mock.Of<IRepository<WalletTransaction>>(), catRepo.Object,
            Mock.Of<IRepository<UserBudget>>(), voiceService, new ConfigurationBuilder().Build(),
            NullLogger<AiFinancialService>.Instance, gateway: gateway.Object);

        var multiSpoken = await financial.ParseVoiceExpenseAsync("u1", "دفعت خمسين أكل وتلاتين مواصلات", "ar");
        Assert.Equal("incomplete-local", multiSpoken.ParseSource);
        gateway.Verify(g => g.GenerateAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>(),
            It.IsAny<bool>(), It.IsAny<CancellationToken>(), It.IsAny<Func<string, bool>?>()), Times.Never);

        var compoundSpoken = await financial.ParseVoiceExpenseAsync("u1", "دفعت ألف ومتين وخمسة وعشرين جنيه طعام", "ar");
        Assert.Equal("local", compoundSpoken.ParseSource);
        Assert.Equal(1225m, compoundSpoken.Amount);
        gateway.Verify(g => g.GenerateAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>(),
            It.IsAny<bool>(), It.IsAny<CancellationToken>(), It.IsAny<Func<string, bool>?>()), Times.Never);

        var transfer = await financial.ParseVoiceExpenseAsync("u1", "حولت 500 من المحفظة للبنك", "ar");
        Assert.Equal("incomplete-local", transfer.ParseSource);
        gateway.Verify(g => g.GenerateAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string>(),
            It.IsAny<bool>(), It.IsAny<CancellationToken>(), It.IsAny<Func<string, bool>?>()), Times.Never);

        Func<string, bool>? capturedValidator = null;
        gateway.Setup(g => g.GenerateAsync("u1", "voice", It.IsAny<string>(), true,
                It.IsAny<CancellationToken>(), It.IsAny<Func<string, bool>?>(), It.IsAny<string?>()))
            .Callback<string, string, string, bool, CancellationToken, Func<string, bool>?, string?>((_, _, _, _, _, v, _) => capturedValidator = v)
            .ReturnsAsync(new AiGatewayResult("{\"title\":\"ستاربكس\",\"amount\":80,\"type\":\"Withdrawal\",\"categoryId\":2,\"accountId\":7,\"currency\":\"egp\",\"transactionDate\":null}", "gemma", 10, 10, 99));

        var cloud = await financial.ParseVoiceExpenseAsync("u1", "محل مجهول ب 80 جنيه من محفظة كاش", "ar");
        Assert.Equal("cloud", cloud.ParseSource);
        Assert.Equal("طعام", cloud.CategoryName);
        Assert.Equal(7, cloud.SuggestedAccountId);
        Assert.Null(cloud.AccountId);
        Assert.Equal("EGP", cloud.Currency);
        Assert.Equal(99, cloud.AnalysisId);
        Assert.NotNull(capturedValidator);
        Assert.False(capturedValidator!("not-json"));
        Assert.False(capturedValidator!("{\"amount\":999,\"type\":\"Withdrawal\",\"categoryId\":2}"));
        Assert.False(capturedValidator!("{\"amount\":80,\"type\":\"Transfer\",\"categoryId\":2}"));
        Assert.False(capturedValidator!("{\"amount\":80,\"type\":\"Withdrawal\",\"categoryId\":999}"));
        Assert.False(capturedValidator!("{\"amount\":80,\"type\":\"Withdrawal\",\"categoryId\":2,\"accountId\":999}"));
        Assert.False(capturedValidator!("{\"amount\":80,\"type\":\"Withdrawal\",\"categoryId\":2,\"transactionDate\":\"2020-01-01\"}"));

        var multiEnglish = await financial.ParseVoiceExpenseAsync("u1", "spent fifty on food and thirty on taxi", "en");
        Assert.Equal("incomplete-local", multiEnglish.ParseSource);

        var compoundEnglish = await financial.ParseVoiceExpenseAsync("u1", "spent one hundred and fifty on food", "en");
        Assert.Equal("local", compoundEnglish.ParseSource);
        Assert.Equal(150m, compoundEnglish.Amount);
    }

    [Fact]
    public async Task GenerateAsync_WithSameClientRequestId_IsIdempotentAndDoesNotDoubleCharge()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();
        var key = Convert.ToBase64String(Enumerable.Range(0, 32).Select(x => (byte)x).ToArray());
        var settings = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["AiGateway:MasterKey"] = key
        }).Build();
        var handler = new ReplyHandler();
        using var cache = new MemoryCache(new MemoryCacheOptions());
        var service = new AiGatewayService(db, new HttpClient(handler), settings,
            NullLogger<AiGatewayService>.Instance, cache);
        var credential = new AiGatewayCredential
        {
            Name = "test", ProjectId = "paid-test", IsPaidVerified = true,
            EncryptedKey = service.EncryptKey("test-key-123456789")
        };
        var model = new AiGatewayModel { ProviderModelId = "gemma-test-b", SupportsJson = true };
        var cloudSetting = new AiGatewaySetting { CloudEnabled = true };
        db.AddRange(credential, model, cloudSetting);
        await db.SaveChangesAsync();
        db.AiGatewayRoutes.Add(new AiGatewayRoute
        {
            Feature = "voice", PlanId = "plan-free", Role = "primary",
            CredentialId = credential.Id, ModelId = model.Id,
            UserDailyLimit = 1, UserMonthlyLimit = 1, GlobalDailyLimit = 10, GlobalDailyBudgetUsd = 1,
            Rpm = 5, Rpd = 10, Tpm = 250000
        });
        await db.SaveChangesAsync();

        // First call fails with 429 on handler Call 1? ReplyHandler returns 429 on Call 1 and 200 on Call 2;
        // Let's use a 2-route setup or just call once when Call 1 is 429 -> wait: ReplyHandler has 1 route so Call 1 fails,
        // so let's add a fallback route or call with a fresh handler. Actually ReplyHandler fails Call 1 and succeeds Call 2!
        // Let's test idempotency after a successful call:
        db.AiGatewayRoutes.Add(new AiGatewayRoute
        {
            Feature = "voice", PlanId = "plan-free", Role = "fallback",
            CredentialId = credential.Id, ModelId = model.Id,
            UserDailyLimit = 1, UserMonthlyLimit = 1, GlobalDailyLimit = 10, GlobalDailyBudgetUsd = 1,
            Rpm = 5, Rpd = 10, Tpm = 250000
        });
        await db.SaveChangesAsync();

        var first = await service.GenerateAsync("12", "voice", "spent 50", true, clientRequestId: "req-abc-123");
        var retry = await service.GenerateAsync("12", "voice", "spent 50", true, clientRequestId: "req-abc-123");
        var mismatch = await service.GenerateAsync("12", "voice", "spent 999", true, clientRequestId: "req-abc-123");

        Assert.NotNull(first);
        Assert.NotNull(retry);
        Assert.Null(mismatch); // Same ClientRequestId with different payload must not return cached result
        Assert.Equal(first.UsageId, retry.UsageId);
        Assert.Equal(first.Text, retry.Text);
        Assert.Equal(2, handler.Calls); // 1 primary 429 + 1 fallback 200; retry & mismatch made 0 provider calls
        Assert.Equal(1, await db.AiGatewayUsages.CountAsync());

        // Atomic ConfirmAsync: second confirmation does not overwrite the first
        await service.ConfirmAsync("12", first.UsageId, transactionId: 101, categoryId: 2, accountId: 5);
        await service.ConfirmAsync("12", first.UsageId, transactionId: 202, categoryId: 3, accountId: 6);
        var confirmed = await db.AiGatewayUsages.AsNoTracking().SingleAsync();
        Assert.Equal(101, confirmed.ConfirmedTransactionId);
        Assert.Equal(2, confirmed.ConfirmedCategoryId);

        // Quota exhaustion releases pending RequestKey without calling provider
        var exhausted = await service.GenerateAsync("12", "voice", "spent 70", true, clientRequestId: "req-exhausted");
        Assert.Null(exhausted);
        Assert.Equal(2, handler.Calls);
        Assert.Equal(1, await db.AiGatewayUsages.CountAsync());
    }
}
