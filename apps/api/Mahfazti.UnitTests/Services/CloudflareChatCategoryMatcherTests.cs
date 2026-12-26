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
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace Mahfazti.UnitTests.Services;

public sealed class CloudflareChatCategoryMatcherTests
{
    private static IConfiguration BuildConfig(
        bool enabled = true,
        string? accountId = "test-account",
        string? apiToken = "test-token",
        string? chatModel = null)
    {
        var values = new Dictionary<string, string?>
        {
            ["CloudflareAi:Enabled"] = enabled.ToString(),
            ["CloudflareAi:AccountId"] = accountId,
            ["CloudflareAi:ApiToken"] = apiToken,
            ["CloudflareAi:ChatModel"] = chatModel
        };
        return new ConfigurationBuilder().AddInMemoryCollection(values).Build();
    }

    private sealed class StubHttpMessageHandler(
        Func<HttpRequestMessage, CancellationToken, Task<HttpResponseMessage>> handler) : HttpMessageHandler
    {
        public int CallCount { get; private set; }
        public Uri? LastRequestUri { get; private set; }
        public string? LastRequestBody { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            CallCount++;
            LastRequestUri = request.RequestUri;
            LastRequestBody = request.Content != null
                ? await request.Content.ReadAsStringAsync(cancellationToken)
                : null;
            return await handler(request, cancellationToken);
        }
    }

    private static HttpResponseMessage JsonChatResponse(string modelText) =>
        new(HttpStatusCode.OK)
        {
            Content = JsonContent.Create(new
            {
                success = true,
                result = new { response = modelText }
            })
        };

    [Fact]
    public async Task ValidJsonResponse_SelectsExistingCategoryAndUsesCompactSettings()
    {
        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(JsonChatResponse("{\"categoryId\":2}")));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 1, UserId = null, NameAr = "ترفيه وأنشطة", NameEn = "Entertainment" },
            new Category { Id = 2, UserId = "u1", NameAr = "مايكروباص", NameEn = "Microbus", Keywords = "كاوتش,سرفيس" }
        };

        var match = await matcher.MatchAsync("دفعت 300 على تغيير كاوتش", categories);

        Assert.NotNull(match);
        Assert.Equal(2, match!.CategoryId);
        Assert.Equal(1, handler.CallCount);
        Assert.Contains("@cf/meta/llama-3.1-8b-instruct-fp8-fast", handler.LastRequestUri!.ToString());

        using var doc = JsonDocument.Parse(handler.LastRequestBody!);
        Assert.Equal(0.0, doc.RootElement.GetProperty("temperature").GetDouble());
        Assert.Equal(40, doc.RootElement.GetProperty("max_tokens").GetInt32());

        // Custom category (id=2) must appear before system category (id=1).
        var userContent = doc.RootElement.GetProperty("messages")[1].GetProperty("content").GetString()!;
        Assert.True(userContent.IndexOf("2:", StringComparison.Ordinal) < userContent.IndexOf("1:", StringComparison.Ordinal));
    }

    [Fact]
    public async Task ChoicesMessageContent_TakesPriorityOverFallbackResponse()
    {
        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = JsonContent.Create(new
                {
                    success = true,
                    result = new
                    {
                        choices = new[]
                        {
                            new { message = new { content = "{\"categoryId\":2}" } }
                        },
                        response = "{\"categoryId\":1}"
                    }
                })
            }));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 1, NameAr = "ترفيه وأنشطة" },
            new Category { Id = 2, NameAr = "مايكروباص" }
        };

        var match = await matcher.MatchAsync("تغيير كاوتش", categories);

        Assert.NotNull(match);
        Assert.Equal(2, match!.CategoryId);
    }

    [Fact]
    public async Task RealCloudflarePayloadWithObjectResponseField_ParsesSuccessfully()
    {
        // Cloudflare's llama-3.1-8b-instruct returns result.response as a JSON OBJECT (not a string).
        const string realJson = """
            {"result":{"id":"chatcmpl-test","object":"chat.completion","choices":[{"index":0,"message":{"role":"assistant","content":"{\"categoryId\":6}"}}],"response":{"categoryId":6}},"success":true,"errors":[],"messages":[]}
            """;

        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = new StringContent(realJson, System.Text.Encoding.UTF8, "application/json")
            }));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 1, NameAr = "أكل ومشروبات" },
            new Category { Id = 6, NameAr = "منزل", NameEn = "Home" }
        };

        var match = await matcher.MatchAsync("دفعت 250 على إسطوانة بوتاجاز", categories);

        Assert.NotNull(match);
        Assert.Equal(6, match!.CategoryId);
    }

    [Fact]
    public async Task OmittedSuccessFieldAndStringCategoryId_AreAccepted()
    {
        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = new StringContent(
                    """{"result":{"id":"chatcmpl-123","choices":[{"message":{"role":"assistant","content":"{\"categoryId\": \"6\"}"}}]}}""",
                    System.Text.Encoding.UTF8,
                    "application/json")
            }));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 6, NameAr = "فواتير", NameEn = "Bills" }
        };

        var match = await matcher.MatchAsync("دفعت 250 على إسطوانة بوتاجاز", categories);

        Assert.NotNull(match);
        Assert.Equal(6, match!.CategoryId);
    }

    [Fact]
    public async Task ExplicitSuccessFalse_ReturnsNull()
    {
        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = new StringContent(
                    """{"success":false,"result":{"choices":[{"message":{"content":"{\"categoryId\": 6}"}}]}}""",
                    System.Text.Encoding.UTF8,
                    "application/json")
            }));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[] { new Category { Id = 6, NameAr = "فواتير" } };

        Assert.Null(await matcher.MatchAsync("دفعت 250 على إسطوانة بوتاجاز", categories));
    }

    [Fact]
    public async Task MarkdownFencedJson_IsCleanedAndParsed()
    {
        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(JsonChatResponse("```json\n{\"categoryId\": 7}\n```")));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(chatModel: "@cf/meta/llama-3.1-8b-instruct"),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[]
        {
            new Category { Id = 7, NameAr = "عناية شخصية", NameEn = "Personal Care" }
        };

        var match = await matcher.MatchAsync("قص شعر", categories);

        Assert.NotNull(match);
        Assert.Equal(7, match!.CategoryId);
        Assert.Contains("@cf/meta/llama-3.1-8b-instruct", handler.LastRequestUri!.ToString());
    }

    [Theory]
    [InlineData("{\"categoryId\":999}")]
    [InlineData("{\"categoryId\":null}")]
    [InlineData("not json at all")]
    [InlineData("{\"categoryId\":\"abc\"}")]
    public async Task UnknownNullOrMalformedOutput_ReturnsNullSilently(string modelOutput)
    {
        var handler = new StubHttpMessageHandler((_, _) =>
            Task.FromResult(JsonChatResponse(modelOutput)));

        var matcher = new CloudflareChatCategoryMatcher(
            new HttpClient(handler),
            BuildConfig(),
            NullLogger<CloudflareChatCategoryMatcher>.Instance);

        var categories = new[] { new Category { Id = 1, NameAr = "فواتير", NameEn = "Bills" } };

        Assert.Null(await matcher.MatchAsync("إسطوانة بوتاجاز", categories));
    }

    [Fact]
    public async Task DisabledOrMissingCredentialsOrHttpErrorsOrTimeout_ReturnsNullWithoutThrowing()
    {
        var categories = new[] { new Category { Id = 1, NameAr = "فواتير" } };

        var neverCalled = new StubHttpMessageHandler((_, _) =>
            throw new InvalidOperationException("Should not be called"));

        var disabled = new CloudflareChatCategoryMatcher(
            new HttpClient(neverCalled), BuildConfig(enabled: false), NullLogger<CloudflareChatCategoryMatcher>.Instance);
        Assert.Null(await disabled.MatchAsync("إسطوانة بوتاجاز", categories));
        Assert.Equal(0, neverCalled.CallCount);

        var missingToken = new CloudflareChatCategoryMatcher(
            new HttpClient(neverCalled), BuildConfig(enabled: true, apiToken: ""), NullLogger<CloudflareChatCategoryMatcher>.Instance);
        Assert.Null(await missingToken.MatchAsync("إسطوانة بوتاجاز", categories));
        Assert.Equal(0, neverCalled.CallCount);

        foreach (var status in new[] { HttpStatusCode.TooManyRequests, HttpStatusCode.InternalServerError })
        {
            var errHandler = new StubHttpMessageHandler((_, _) =>
                Task.FromResult(new HttpResponseMessage(status)));
            var errMatcher = new CloudflareChatCategoryMatcher(
                new HttpClient(errHandler), BuildConfig(), NullLogger<CloudflareChatCategoryMatcher>.Instance);
            Assert.Null(await errMatcher.MatchAsync("إسطوانة بوتاجاز", categories));
        }

        var timeoutHandler = new StubHttpMessageHandler((_, _) =>
            throw new TaskCanceledException("Simulated timeout"));
        var timeoutMatcher = new CloudflareChatCategoryMatcher(
            new HttpClient(timeoutHandler), BuildConfig(), NullLogger<CloudflareChatCategoryMatcher>.Instance);
        Assert.Null(await timeoutMatcher.MatchAsync("إسطوانة بوتاجاز", categories));
    }

    [Theory]
    [InlineData("دفعت 250 على إسطوانة بوتاجاز", 250)]
    [InlineData("دفعت 300 على خط السرفيس", 300)]
    [InlineData("دفعت 180 على قص شعر", 180)]
    public async Task LocalVoiceParser_ExtractsAmountAndTypeForTargetPhrases_SoSemanticMatcherRuns(string phrase, double expectedAmount)
    {
        await using var connection = new SqliteConnection("DataSource=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();

        var cat = new Category { UserId = "u1", NameAr = "فواتير", NameEn = "Bills", IsActive = true };
        db.Categories.Add(cat);
        await db.SaveChangesAsync();

        var localVoice = new VoiceExpenseService(
            new Repository<Category>(db, NullLogger<Repository<Category>>.Instance),
            NullLogger<VoiceExpenseService>.Instance);

        var localResult = await localVoice.ParseVoiceTextAsync(phrase, "ar");
        Assert.True(localResult.IsSuccess);
        Assert.Equal((decimal)expectedAmount, localResult.Amount);
        Assert.Equal("Withdrawal", localResult.TransactionType);
    }

    [Fact]
    public async Task AiFinancialService_RecordsSemanticSourceAndFallsBackWhenNull()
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
            Title = "تغيير كاوتش",
            HasCategoryEvidence = false
        });
        var fakeGateway = new RecordingAiGateway();
        var semantic = new StubSemanticMatcher(new SemanticCategoryMatch(microbus.Id, 0.85));

        var service = CreateAiService(db, fakeVoice, fakeGateway, semantic);
        var parsed = await service.ParseVoiceExpenseAsync("u1", "دفعت 300 تغيير كاوتش", "ar");

        Assert.Equal("semantic", parsed.ParseSource);
        Assert.Equal(microbus.Id, parsed.CategoryId);
        Assert.Equal(300m, parsed.Amount);
        Assert.Equal(0, fakeGateway.GenerateCalls);
        Assert.Equal("semantic", fakeGateway.LastRecordedSource);

        var fallbackGateway = new RecordingAiGateway
        {
            NextResponse = new AiGatewayResult(
                $$"""{"title":"تغيير كاوتش","amount":300,"type":"Withdrawal","categoryId":{{microbus.Id}},"currency":"EGP","transactionDate":null}""",
                "gemini-test", 10, 10, 42)
        };
        var fallbackService = CreateAiService(db, fakeVoice, fallbackGateway, new StubSemanticMatcher(null));
        var cloudParsed = await fallbackService.ParseVoiceExpenseAsync("u1", "دفعت 300 تغيير كاوتش", "ar");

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
