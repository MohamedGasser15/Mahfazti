using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace Mahfazti.UnitTests.Services;

public sealed class CloudflareEmbeddingMatcherTests
{
    private static IConfiguration BuildConfig(
        bool enabled = true,
        string? accountId = "test-account",
        string? apiToken = "test-token",
        double? minSimilarity = 0.72,
        double? minMargin = 0.05)
    {
        var values = new Dictionary<string, string?>
        {
            ["CloudflareAi:Enabled"] = enabled.ToString(),
            ["CloudflareAi:AccountId"] = accountId,
            ["CloudflareAi:ApiToken"] = apiToken,
            ["CloudflareAi:EmbeddingModel"] = "@cf/baai/bge-m3",
            ["CloudflareAi:MinSimilarity"] = minSimilarity?.ToString(System.Globalization.CultureInfo.InvariantCulture),
            ["CloudflareAi:MinMargin"] = minMargin?.ToString(System.Globalization.CultureInfo.InvariantCulture)
        };
        return new ConfigurationBuilder().AddInMemoryCollection(values).Build();
    }

    private sealed class StubHttpMessageHandler : HttpMessageHandler
    {
        private readonly Func<HttpRequestMessage, CancellationToken, Task<HttpResponseMessage>> _handler;
        public List<List<string>> SentTextBatches { get; } = [];
        public int CallCount { get; private set; }

        public StubHttpMessageHandler(Func<HttpRequestMessage, CancellationToken, Task<HttpResponseMessage>> handler)
        {
            _handler = handler;
        }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            CallCount++;
            if (request.Content != null)
            {
                var body = await request.Content.ReadAsStringAsync(cancellationToken);
                using var doc = JsonDocument.Parse(body);
                if (doc.RootElement.TryGetProperty("text", out var textArr))
                {
                    SentTextBatches.Add(textArr.EnumerateArray().Select(e => e.GetString() ?? "").ToList());
                }
            }
            return await _handler(request, cancellationToken);
        }
    }

    private static HttpResponseMessage JsonEmbeddingsResponse(params float[][] vectors) =>
        new(HttpStatusCode.OK)
        {
            Content = JsonContent.Create(new
            {
                success = true,
                result = new { data = vectors }
            })
        };

    [Fact]
    public async Task HighConfidenceSemanticMatch_SelectsExpectedCategory()
    {
        var handler = new StubHttpMessageHandler((_, _) => Task.FromResult(
            JsonEmbeddingsResponse(
                [1f, 0f, 0f],     // query: "دفعت 300 على الكاوتش"
                [0.95f, 0.31f, 0f], // category 1: "مايكروباص" (cos ~= 0.95)
                [0f, 1f, 0f]      // category 2: "أكل" (cos = 0)
            )));
        var matcher = new CloudflareEmbeddingMatcher(
            new HttpClient(handler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 1, NameAr = "مايكروباص", NameEn = "Microbus" },
            new Category { Id = 2, NameAr = "أكل", NameEn = "Food" }
        };

        var match = await matcher.MatchAsync("دفعت 300 على الكاوتش", categories);

        Assert.NotNull(match);
        Assert.Equal(1, match!.CategoryId);
        Assert.True(match.Similarity >= 0.9);
        Assert.Equal(1, handler.CallCount);
    }

    [Fact]
    public async Task AmbiguousOrLowConfidence_ReturnsNull()
    {
        var tieHandler = new StubHttpMessageHandler((_, _) => Task.FromResult(
            JsonEmbeddingsResponse(
                [1f, 0f],
                [0.90f, 0.435f], // cos ~= 0.90
                [0.88f, 0.475f]  // cos ~= 0.88 (margin 0.02 < 0.05)
            )));
        var tieMatcher = new CloudflareEmbeddingMatcher(
            new HttpClient(tieHandler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(minSimilarity: 0.72, minMargin: 0.05),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 1, NameAr = "مايكروباص" },
            new Category { Id = 2, NameAr = "عربية" }
        };

        Assert.Null(await tieMatcher.MatchAsync("دفعت 300", categories));

        var lowHandler = new StubHttpMessageHandler((_, _) => Task.FromResult(
            JsonEmbeddingsResponse(
                [1f, 0f],
                [0.5f, 0.866f], // cos = 0.50 < 0.72
                [0f, 1f]        // cos = 0
            )));
        var lowMatcher = new CloudflareEmbeddingMatcher(
            new HttpClient(lowHandler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(minSimilarity: 0.72, minMargin: 0.05),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);

        Assert.Null(await lowMatcher.MatchAsync("دفعت 300", categories));
    }

    [Fact]
    public async Task DisabledOrMissingCredentialsOrHttpFailureOrTimeout_ReturnsNullWithoutThrowing()
    {
        var categories = new[] { new Category { Id = 1, NameAr = "مايكروباص" } };

        var neverCalledHandler = new StubHttpMessageHandler((_, _) =>
            throw new InvalidOperationException("Should not be called"));

        var disabledMatcher = new CloudflareEmbeddingMatcher(
            new HttpClient(neverCalledHandler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(enabled: false),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);
        Assert.Null(await disabledMatcher.MatchAsync("دفعت 300 على الكاوتش", categories));
        Assert.Equal(0, neverCalledHandler.CallCount);

        var missingTokenMatcher = new CloudflareEmbeddingMatcher(
            new HttpClient(neverCalledHandler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(enabled: true, apiToken: ""),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);
        Assert.Null(await missingTokenMatcher.MatchAsync("دفعت 300 على الكاوتش", categories));
        Assert.Equal(0, neverCalledHandler.CallCount);

        var errorHandler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(new HttpResponseMessage(HttpStatusCode.InternalServerError)));
        var errorMatcher = new CloudflareEmbeddingMatcher(
            new HttpClient(errorHandler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);
        Assert.Null(await errorMatcher.MatchAsync("دفعت 300 على الكاوتش", categories));

        var timeoutHandler = new StubHttpMessageHandler((_, _) =>
            throw new TaskCanceledException("Simulated timeout"));
        var timeoutMatcher = new CloudflareEmbeddingMatcher(
            new HttpClient(timeoutHandler),
            new MemoryCache(new MemoryCacheOptions()),
            BuildConfig(),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);
        Assert.Null(await timeoutMatcher.MatchAsync("دفعت 300 على الكاوتش", categories));
    }

    [Fact]
    public async Task CachesCategoryEmbeddings_SecondCallOnlySendsQueryText()
    {
        var call = 0;
        var handler = new StubHttpMessageHandler((_, _) =>
        {
            call++;
            return Task.FromResult(
                JsonEmbeddingsResponse(
                    call == 1
                        ? [[1f, 0f], [0.95f, 0.31f], [0f, 1f]]
                        : [[1f, 0f]]));
        });
        var cache = new MemoryCache(new MemoryCacheOptions());
        var matcher = new CloudflareEmbeddingMatcher(
            new HttpClient(handler),
            cache,
            BuildConfig(),
            NullLogger<CloudflareEmbeddingMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 1, NameAr = "مايكروباص", NameEn = "Microbus" },
            new Category { Id = 2, NameAr = "أكل", NameEn = "Food" }
        };

        var first = await matcher.MatchAsync("دفعت 300 على الكاوتش", categories);
        var second = await matcher.MatchAsync("صلحت فردة كاوتش", categories);

        Assert.NotNull(first);
        Assert.NotNull(second);
        Assert.Equal(1, first!.CategoryId);
        Assert.Equal(1, second!.CategoryId);
        Assert.Equal(2, handler.CallCount);
        Assert.Equal(3, handler.SentTextBatches[0].Count); // query + 2 categories
        Assert.Single(handler.SentTextBatches[1]);         // query only (categories cached!)
    }

    [Fact]
    public async Task AiFinancialService_UsesSemanticMatchBeforeCloudGateway_AndFallsBackWhenNull()
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        var microbus = new Category { UserId = "u1", NameAr = "مايكروباص", NameEn = "Microbus", IsActive = true };
        db.Categories.Add(microbus);
        await db.SaveChangesAsync();

        var fakeVoice = new StubVoiceExpenseService(new VoiceExpenseResultDto
        {
            IsSuccess = true,
            Amount = 300m,
            TransactionType = "Withdrawal",
            Title = "الكاوتش",
            HasCategoryEvidence = false
        });
        var fakeGateway = new RecordingAiGateway();
        var semantic = new StubSemanticMatcher(new SemanticCategoryMatch(microbus.Id, 0.89));

        var service = CreateAiService(db, fakeVoice, fakeGateway, semantic);
        var parsed = await service.ParseVoiceExpenseAsync("u1", "دفعت 300 على الكاوتش", "ar");

        Assert.Equal("semantic", parsed.ParseSource);
        Assert.Equal(microbus.Id, parsed.CategoryId);
        Assert.Equal(300m, parsed.Amount);
        Assert.Equal(0, fakeGateway.GenerateCalls);
        Assert.Equal("semantic", fakeGateway.LastRecordedSource);

        // When semantic matcher returns null, it falls through to cloud gateway.
        var fallbackGateway = new RecordingAiGateway
        {
            NextResponse = new AiGatewayResult($$"""{"title":"الكاوتش","amount":300,"type":"Withdrawal","categoryId":{{microbus.Id}},"currency":"EGP","transactionDate":null}""", "gemini-test", 10, 10, 42)
        };
        var fallbackService = CreateAiService(db, fakeVoice, fallbackGateway, new StubSemanticMatcher(null));
        var cloudParsed = await fallbackService.ParseVoiceExpenseAsync("u1", "دفعت 300 على الكاوتش", "ar");

        Assert.Equal("cloud", cloudParsed.ParseSource);
        Assert.Equal(1, fallbackGateway.GenerateCalls);
    }

    private static AiFinancialService CreateAiService(
        ApplicationDbContext db,
        IVoiceExpenseService voice,
        IAiGateway gateway,
        ISemanticCategoryMatcher semantic) =>
        new(
            new HttpClient(),
            new Repository<AiConversation>(db, NullLogger<Repository<AiConversation>>.Instance),
            new Repository<AiMessage>(db, NullLogger<Repository<AiMessage>>.Instance),
            new Repository<Account>(db, NullLogger<Repository<Account>>.Instance),
            new Repository<WalletTransaction>(db, NullLogger<Repository<WalletTransaction>>.Instance),
            new Repository<Category>(db, NullLogger<Repository<Category>>.Instance),
            new Repository<UserBudget>(db, NullLogger<Repository<UserBudget>>.Instance),
            voice,
            new ConfigurationBuilder().Build(),
            NullLogger<AiFinancialService>.Instance,
            historyMatcher: null,
            gateway: gateway,
            semanticMatcher: semantic);

    private sealed class StubVoiceExpenseService(VoiceExpenseResultDto result) : IVoiceExpenseService
    {
        public Task<VoiceExpenseResultDto> ParseVoiceTextAsync(string voiceText, string language = "ar", CancellationToken cancellationToken = default)
            => Task.FromResult(result);
    }

    private sealed class StubSemanticMatcher(SemanticCategoryMatch? match) : ISemanticCategoryMatcher
    {
        public Task<SemanticCategoryMatch?> MatchAsync(string text, IReadOnlyCollection<Category> categories, CancellationToken cancellationToken = default)
            => Task.FromResult(match);
    }

    private sealed class RecordingAiGateway : IAiGateway
    {
        public int GenerateCalls { get; private set; }
        public string? LastRecordedSource { get; private set; }
        public AiGatewayResult? NextResponse { get; set; }

        public Task<AiGatewayResult?> GenerateAsync(
            string userId, string feature, string prompt, bool requireJson,
            CancellationToken cancellationToken = default, Func<string, bool>? validator = null, string? clientRequestId = null)
        {
            GenerateCalls++;
            return Task.FromResult(NextResponse);
        }

        public Task<long> RecordLocalAsync(
            string userId, string feature, string source, int? proposedCategoryId, int? suggestedAccountId,
            CancellationToken cancellationToken = default, string? clientRequestId = null)
        {
            LastRecordedSource = source;
            return Task.FromResult(1L);
        }

        public Task SetProposalAsync(string userId, long usageId, int? categoryId, int? suggestedAccountId, CancellationToken cancellationToken = default)
            => Task.CompletedTask;

        public Task ConfirmAsync(string userId, long usageId, int transactionId, int? categoryId, int? accountId, CancellationToken cancellationToken = default)
            => Task.CompletedTask;

        public Task ReconcileConfirmedAsync(string userId, int transactionId, int? categoryId, int? accountId, bool deleted = false, CancellationToken cancellationToken = default)
            => Task.CompletedTask;
    }
}
