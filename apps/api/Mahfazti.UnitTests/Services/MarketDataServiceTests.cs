using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class MarketDataServiceTests
    {
        private sealed class StubHttpHandler : HttpMessageHandler
        {
            private readonly Func<HttpRequestMessage, HttpResponseMessage> _handler;
            public int CallCount => _callCount;
            private int _callCount;

            public StubHttpHandler(Func<HttpRequestMessage, HttpResponseMessage> handler)
            {
                _handler = handler;
            }

            protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
            {
                Interlocked.Increment(ref _callCount);
                return Task.FromResult(_handler(request));
            }
        }

        private static (SqliteConnection Conn, ServiceProvider Provider, ApplicationDbContext Db) CreateDbScope()
        {
            var conn = new SqliteConnection("DataSource=:memory:");
            conn.Open();

            var services = new ServiceCollection();
            services.AddLogging();
            services.AddDbContext<ApplicationDbContext>(opts => opts.UseSqlite(conn));
            services.AddScoped(typeof(IRepository<>), typeof(Repository<>));
            var sp = services.BuildServiceProvider();

            var db = sp.GetRequiredService<ApplicationDbContext>();
            db.Database.EnsureCreated();
            return (conn, sp, db);
        }

        private static IConfiguration BuildConfig() => new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["MarketData:CoinGeckoDemoApiKey"] = "test-cg",
                ["MarketData:TwelveDataApiKey"] = "test-td",
                ["MarketData:SahmkApiKey"] = "test-sahmk",
                ["MarketData:EodhdApiKey"] = "test-eodhd",
            })
            .Build();

        [Fact]
        public async Task ConcurrentRequests_CoalesceIntoSingleUpstreamCall_AndSurviveRestartViaDbCache()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            var handler = new StubHttpHandler(req =>
            {
                if (req.RequestUri!.Host.Contains("twelvedata.com"))
                {
                    return new HttpResponseMessage(HttpStatusCode.OK)
                    {
                        Content = new StringContent(
                            """{"symbol":"AAPL","currency":"USD","close":"354.10","timestamp":1796049000,"is_market_open":false}""",
                            Encoding.UTF8, "application/json")
                    };
                }
                return new HttpResponseMessage(HttpStatusCode.NotFound);
            });

            var svc1 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());

            var tasks = new Task<Mahfazti.Core.DTOs.MarketQuoteDto>[8];
            for (var i = 0; i < tasks.Length; i++)
                tasks[i] = svc1.GetQuoteAsync("AAPL", "US", "USD");

            var results = await Task.WhenAll(tasks);
            Assert.All(results, r =>
            {
                Assert.Equal(354.10m, r.Price);
                Assert.Equal("twelvedata", r.PriceSource);
                Assert.Equal("last_close", r.PriceStatus);
            });
            Assert.Equal(1, handler.CallCount);

            // Simulate backend restart: new MarketDataService instance with failing upstream still serves persisted DB quote
            var failingHandler = new StubHttpHandler(_ => new HttpResponseMessage(HttpStatusCode.ServiceUnavailable));
            var svc2 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(failingHandler), sp.GetRequiredService<IServiceScopeFactory>());

            var afterRestart = await svc2.GetQuoteAsync("AAPL", "US", "USD");
            Assert.Equal(354.10m, afterRestart.Price);
            Assert.Equal("twelvedata", afterRestart.PriceSource);
            Assert.Equal(0, failingHandler.CallCount);
        }

        [Fact]
        public async Task RateLimit429_RespectsRetryAfter_StopsRetrying_AndFallsBackToCachedQuote()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            // Seed an older (stale) persisted quote in DB
            db.MarketQuoteCaches.Add(new MarketQuoteCache
            {
                CacheKey = "sahmk:TADAWUL:2222:SAR:quote",
                Provider = "sahmk",
                Market = "TADAWUL",
                Symbol = "2222",
                Currency = "SAR",
                Price = 26.98m,
                PriceStatus = "delayed",
                PriceSource = "sahmk",
                PriceUpdatedAtUtc = DateTime.UtcNow.AddHours(-10),
                FetchedAtUtc = DateTime.UtcNow.AddHours(-10),
                HistoricalSupported = false
            });
            await db.SaveChangesAsync();

            var handler = new StubHttpHandler(_ =>
            {
                var resp = new HttpResponseMessage((HttpStatusCode)429);
                resp.Headers.Add("Retry-After", "120");
                return resp;
            });

            var svc = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());

            var q1 = await svc.GetQuoteAsync("2222", "TADAWUL", "SAR");
            Assert.Equal(26.98m, q1.Price);
            Assert.Equal("cached", q1.PriceStatus);
            Assert.Equal("sahmk", q1.PriceSource);
            Assert.Equal(1, handler.CallCount);

            // Second call must NOT hit upstream because Retry-After is active
            var q2 = await svc.GetQuoteAsync("2222", "TADAWUL", "SAR");
            Assert.Equal(26.98m, q2.Price);
            Assert.Equal("cached", q2.PriceStatus);
            Assert.Equal(1, handler.CallCount);
        }

        [Fact]
        public async Task BinanceUsdt_PreservesUsdtCurrency_AndEodhdResolvesGbxVsGbpVsUnknown()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            var handler = new StubHttpHandler(req =>
            {
                if (req.RequestUri!.Host.Contains("binance.com"))
                {
                    return new HttpResponseMessage(HttpStatusCode.OK)
                    {
                        Content = new StringContent(
                            """{"symbol":"BTCUSDT","lastPrice":"58903.17","closeTime":1796075403013}""",
                            Encoding.UTF8, "application/json")
                    };
                }
                if (req.RequestUri!.Host.Contains("eodhd.com") && req.RequestUri.AbsolutePath.Contains("/api/search/"))
                {
                    if (req.RequestUri.AbsolutePath.Contains("HSBA"))
                        return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""[{"Code":"HSBA","Exchange":"LSE","Currency":"GBX"}]""", Encoding.UTF8, "application/json") };
                    if (req.RequestUri.AbsolutePath.Contains("VUAG"))
                        return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""[{"Code":"VUAG","Exchange":"LSE","Currency":"GBP"}]""", Encoding.UTF8, "application/json") };
                    return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""[]""", Encoding.UTF8, "application/json") };
                }
                if (req.RequestUri!.Host.Contains("eodhd.com") && req.RequestUri.AbsolutePath.Contains("/api/eod/"))
                {
                    if (req.RequestUri.AbsolutePath.Contains("HSBA.LSE"))
                        return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""[{"date":"2026-11-30","close":1283.4}]""", Encoding.UTF8, "application/json") };
                    if (req.RequestUri.AbsolutePath.Contains("VUAG.LSE"))
                        return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""[{"date":"2026-11-30","close":109.08}]""", Encoding.UTF8, "application/json") };
                    if (req.RequestUri.AbsolutePath.Contains("UNKN.LSE"))
                        return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""[{"date":"2026-11-30","close":500.0}]""", Encoding.UTF8, "application/json") };
                }
                return new HttpResponseMessage(HttpStatusCode.NotFound);
            });

            var svc = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());

            var btcUsdt = await svc.GetQuoteAsync("BTC", "CRYPTO", "USDT");
            Assert.Equal(58903.17m, btcUsdt.Price);
            Assert.Equal("USDT", btcUsdt.Currency);
            Assert.Equal("binance_spot", btcUsdt.PriceSource);

            // GBX symbol normalized / 100
            var hsbaGbp = await svc.GetQuoteAsync("HSBA", "LSE", "GBP");
            Assert.Equal(12.834m, hsbaGbp.Price);
            Assert.Equal("GBP", hsbaGbp.Currency);

            // GBP symbol stays unscaled
            var vuagGbp = await svc.GetQuoteAsync("VUAG", "LSE", "GBP");
            Assert.Equal(109.08m, vuagGbp.Price);
            Assert.Equal("GBP", vuagGbp.Currency);

            // Unknown LSE unit is rejected instead of risking 100x error
            var unknownLse = await svc.GetQuoteAsync("UNKN", "LSE", "GBP");
            Assert.Null(unknownLse.Price);
            Assert.Equal("unavailable", unknownLse.PriceStatus);
        }

        [Fact]
        public async Task Sahmk_UsesUpdatedAtAndIsDelayed_NullWhenMissing_AndEnforces10PerMin()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            var handler = new StubHttpHandler(req =>
            {
                if (req.RequestUri!.AbsolutePath.Contains("/2222/"))
                {
                    return new HttpResponseMessage(HttpStatusCode.OK)
                    {
                        Content = new StringContent(
                            """{"symbol":"2222","price":26.98,"updated_at":"2026-12-01T12:19:15+00:00","is_delayed":true}""",
                            Encoding.UTF8, "application/json")
                    };
                }
                // Missing updated_at and is_delayed:false
                return new HttpResponseMessage(HttpStatusCode.OK)
                {
                    Content = new StringContent(
                        """{"symbol":"1120","price":61.35,"is_delayed":false}""",
                        Encoding.UTF8, "application/json")
                };
            });

            var svc = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());

            var q2222 = await svc.GetQuoteAsync("2222", "TADAWUL", "SAR");
            Assert.Equal(26.98m, q2222.Price);
            Assert.Equal("delayed", q2222.PriceStatus);
            Assert.Equal(new DateTime(2026, 12, 1, 12, 19, 15, DateTimeKind.Utc), q2222.PriceUpdatedAt);

            var q1120 = await svc.GetQuoteAsync("1120", "TADAWUL", "SAR");
            Assert.Equal(61.35m, q1120.Price);
            Assert.Equal("live", q1120.PriceStatus);
            Assert.Null(q1120.PriceUpdatedAt); // Never fabricated as DateTime.UtcNow

            // Exhaust remaining 8 of 10/min SAHMK slots -> 11th symbol is blocked without calling upstream
            for (var s = 1001; s <= 1008; s++)
                await svc.GetQuoteAsync(s.ToString(), "TADAWUL", "SAR");
            Assert.Equal(10, handler.CallCount);

            var throttled = await svc.GetQuoteAsync("9999", "TADAWUL", "SAR");
            Assert.Equal("unavailable", throttled.PriceStatus);
            Assert.Equal(10, handler.CallCount);
        }

        [Fact]
        public async Task UsFallbackToEodhd_PersistsUnderEodhdKeyAndSource_AndRecoversToTwelveDataAfterRestart()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            var recentDate = DateTime.UtcNow.AddDays(-2).ToString("yyyy-MM-dd");
            var latestDate = DateTime.UtcNow.AddDays(-1).ToString("yyyy-MM-dd");
            var tdFailHandler = new StubHttpHandler(req =>
            {
                if (req.RequestUri!.Host.Contains("twelvedata.com"))
                    return new HttpResponseMessage(HttpStatusCode.ServiceUnavailable);
                if (req.RequestUri!.Host.Contains("eodhd.com") && req.RequestUri.AbsolutePath.Contains("AAPL.US"))
                    return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent($$"""[{"date":"{{recentDate}}","close":354.0}]""", Encoding.UTF8, "application/json") };
                return new HttpResponseMessage(HttpStatusCode.NotFound);
            });

            var svc1 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(tdFailHandler), sp.GetRequiredService<IServiceScopeFactory>());
            var fbQuote = await svc1.GetQuoteAsync("AAPL", "US", "USD");
            Assert.Equal(354.0m, fbQuote.Price);
            Assert.Equal("eodhd", fbQuote.PriceSource);
            Assert.Equal("last_close", fbQuote.PriceStatus);

            var fbHist = await svc1.GetHistoryAsync("AAPL", "US", "USD", days: 10);
            Assert.Single(fbHist);
            Assert.Equal("eodhd", fbHist[0].Source);

            // Verify DB stored under eodhd key, NOT twelvedata key
            Assert.NotNull(await db.MarketQuoteCaches.SingleOrDefaultAsync(q => q.CacheKey == "eodhd:US:AAPL:USD:quote"));
            Assert.Null(await db.MarketQuoteCaches.SingleOrDefaultAsync(q => q.CacheKey == "twelvedata:US:AAPL:USD:quote"));

            // Restart backend while TwelveData is STILL down -> serves EODHD source (never mislabeled twelvedata)
            var svc2 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(tdFailHandler), sp.GetRequiredService<IServiceScopeFactory>());
            var afterRestart = await svc2.GetQuoteAsync("AAPL", "US", "USD");
            Assert.Equal("eodhd", afterRestart.PriceSource);

            // Restart backend when TwelveData RECOVERS -> TwelveData is tried first and served!
            var tdOkHandler = new StubHttpHandler(req =>
            {
                if (req.RequestUri!.Host.Contains("twelvedata.com") && req.RequestUri.AbsolutePath.Contains("quote"))
                    return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("""{"symbol":"AAPL","currency":"USD","close":"355.50","timestamp":1796134553,"is_market_open":true}""", Encoding.UTF8, "application/json") };
                if (req.RequestUri!.Host.Contains("twelvedata.com") && req.RequestUri.AbsolutePath.Contains("time_series"))
                    return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent($$"""{"values":[{"datetime":"{{latestDate}}","close":"355.50"}]}""", Encoding.UTF8, "application/json") };
                return new HttpResponseMessage(HttpStatusCode.NotFound);
            });
            var svc3 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(tdOkHandler), sp.GetRequiredService<IServiceScopeFactory>());
            var recovered = await svc3.GetQuoteAsync("AAPL", "US", "USD");
            Assert.Equal(355.50m, recovered.Price);
            Assert.Equal("twelvedata", recovered.PriceSource);
            Assert.Equal("live", recovered.PriceStatus);
        }

        [Fact]
        public async Task HistoryExpansion_7To30To365_BackfillsOlderRangeAcrossRestarts_AndShortRequestAfterLongUsesZeroCalls()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            var today = DateTime.UtcNow.Date;
            var requestedRanges = new List<(string? Start, string? End)>();

            var handler = new StubHttpHandler(req =>
            {
                var q = System.Web.HttpUtility.ParseQueryString(req.RequestUri!.Query);
                var startStr = q["start_date"];
                var endStr = q["end_date"];
                requestedRanges.Add((startStr, endStr));

                var startDt = DateTime.Parse(startStr!).Date;
                var endDt = string.IsNullOrEmpty(endStr) ? today : DateTime.Parse(endStr).Date;

                var values = new List<string>();
                for (var d = startDt; d <= endDt; d = d.AddDays(1))
                {
                    values.Add($"{{\"datetime\":\"{d:yyyy-MM-dd}\",\"close\":\"100.0\"}}");
                }
                var payload = $"{{\"values\":[{string.Join(",", values)}]}}";
                return new HttpResponseMessage(HttpStatusCode.OK)
                {
                    Content = new StringContent(payload, Encoding.UTF8, "application/json")
                };
            });

            var svc1 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            var h7 = await svc1.GetHistoryAsync("AAPL", "US", "USD", days: 7);
            Assert.Equal(8, h7.Count); // [today-7 .. today] inclusive
            Assert.Single(requestedRanges);
            Assert.Null(requestedRanges[0].End);

            // Restart backend -> request 30 days -> backfills ONLY older [today-30 .. today-8]
            var svc2 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            var h30 = await svc2.GetHistoryAsync("AAPL", "US", "USD", days: 30);
            Assert.Equal(31, h30.Count);
            Assert.Equal(2, requestedRanges.Count);
            Assert.Equal(today.AddDays(-30).ToString("yyyy-MM-dd"), requestedRanges[1].Start);
            Assert.Equal(today.AddDays(-8).ToString("yyyy-MM-dd"), requestedRanges[1].End);

            // Restart backend -> request 365 days -> backfills ONLY older [today-365 .. today-31]
            var svc3 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            var h365 = await svc3.GetHistoryAsync("AAPL", "US", "USD", days: 365);
            Assert.Equal(366, h365.Count);
            Assert.Equal(3, requestedRanges.Count);
            Assert.Equal(today.AddDays(-365).ToString("yyyy-MM-dd"), requestedRanges[2].Start);
            Assert.Equal(today.AddDays(-31).ToString("yyyy-MM-dd"), requestedRanges[2].End);

            // Request short duration (7 days) after 365 days -> 0 upstream calls!
            var h7After = await svc3.GetHistoryAsync("AAPL", "US", "USD", days: 7);
            Assert.Equal(8, h7After.Count);
            Assert.Equal(3, handler.CallCount);
        }

        [Fact]
        public async Task HistorySync_HolidayEmptyForwardSync_UpdatesLastSynced_AndEmptyOlderRangeDoesNotAdvanceCoveredFrom()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            var today = DateTime.UtcNow.Date;
            var returnEmpty = false;

            var handler = new StubHttpHandler(req =>
            {
                if (returnEmpty)
                {
                    return new HttpResponseMessage(HttpStatusCode.OK)
                    {
                        Content = new StringContent("""{"values":[]}""", Encoding.UTF8, "application/json")
                    };
                }
                var q = System.Web.HttpUtility.ParseQueryString(req.RequestUri!.Query);
                var startDt = DateTime.Parse(q["start_date"]!).Date;
                var endStr = q["end_date"];
                var endDt = string.IsNullOrEmpty(endStr) ? today.AddDays(-1) : DateTime.Parse(endStr).Date;
                var values = new List<string>();
                for (var d = startDt; d <= endDt; d = d.AddDays(1))
                    values.Add($"{{\"datetime\":\"{d:yyyy-MM-dd}\",\"close\":\"150.0\"}}");
                return new HttpResponseMessage(HttpStatusCode.OK)
                {
                    Content = new StringContent($"{{\"values\":[{string.Join(",", values)}]}}", Encoding.UTF8, "application/json")
                };
            });

            var svc1 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            var h7 = await svc1.GetHistoryAsync("AAPL", "US", "USD", days: 7);
            Assert.Equal(7, h7.Count);
            Assert.Equal(1, handler.CallCount);

            // Simulate TTL expiry (>12h) on a market holiday -> forward sync returns 200 empty []
            var covRow = await db.MarketSearchCaches.SingleAsync(s => s.CacheKey == "cov:twelvedata:US:AAPL:USD:history");
            covRow.PayloadJson = System.Text.Json.JsonSerializer.Serialize(new
            {
                CoveredFromUtc = today.AddDays(-7),
                LastSyncedUtc = DateTime.UtcNow.AddHours(-13),
                LastEmptyBackfillAttemptUtc = (DateTime?)null
            });
            await db.SaveChangesAsync();

            returnEmpty = true;
            var svc2 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            var h7Holiday = await svc2.GetHistoryAsync("AAPL", "US", "USD", days: 7);
            Assert.Equal(7, h7Holiday.Count);
            Assert.Equal(2, handler.CallCount);

            // Subsequent call after restart within TTL must make 0 calls (LastSyncedUtc was updated despite empty [])
            var svc3 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            await svc3.GetHistoryAsync("AAPL", "US", "USD", days: 7);
            Assert.Equal(2, handler.CallCount);

            // Request 30 days while older range returns empty -> CoveredFromUtc stays at today-7 (NOT today-30!)
            await svc3.GetHistoryAsync("AAPL", "US", "USD", days: 30);
            Assert.Equal(3, handler.CallCount);
            var covAfterEmptyBackfill = await db.MarketSearchCaches.AsNoTracking().SingleAsync(s => s.CacheKey == "cov:twelvedata:US:AAPL:USD:history");
            Assert.Contains(today.AddDays(-7).ToString("yyyy-MM-dd"), covAfterEmptyBackfill.PayloadJson);

            // Cooldown prevents immediate retry within TTL
            await svc3.GetHistoryAsync("AAPL", "US", "USD", days: 30);
            Assert.Equal(3, handler.CallCount);

            // After cooldown expires & provider recovers -> retrying 30 -> 365 works!
            covRow = await db.MarketSearchCaches.SingleAsync(s => s.CacheKey == "cov:twelvedata:US:AAPL:USD:history");
            covRow.PayloadJson = System.Text.Json.JsonSerializer.Serialize(new
            {
                CoveredFromUtc = today.AddDays(-7),
                LastSyncedUtc = DateTime.UtcNow,
                LastEmptyBackfillAttemptUtc = DateTime.UtcNow.AddHours(-13)
            });
            await db.SaveChangesAsync();

            returnEmpty = false;
            var svc4 = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());
            var h30Recovered = await svc4.GetHistoryAsync("AAPL", "US", "USD", days: 30);
            Assert.Equal(30, h30Recovered.Count);
            var h365Recovered = await svc4.GetHistoryAsync("AAPL", "US", "USD", days: 365);
            Assert.Equal(365, h365Recovered.Count);
        }

        [Fact]
        public async Task SearchHeadroomExhausted_BlocksSearchButAllowsPortfolioHoldingQuote()
        {
            var (conn, sp, db) = CreateDbScope();
            using var _ = conn;
            using var __ = sp;
            using var ___ = db;

            // TwelveData max/day=800, reserved=120 -> search stops at 680, portfolio quote allowed up to 800
            db.MarketProviderQuotaStates.AddRange(
                new MarketProviderQuotaState
                {
                    Provider = "twelvedata",
                    WindowDateUtc = DateTime.UtcNow.Date,
                    DayUsed = 685,
                    MonthBucket = DateTime.UtcNow.ToString("yyyy-MM"),
                    MonthUsed = 685,
                    MinuteWindowStartUtc = DateTime.UtcNow.AddMinutes(-5),
                    MinuteUsed = 0,
                    UpdatedAtUtc = DateTime.UtcNow
                },
                new MarketProviderQuotaState
                {
                    Provider = "eodhd",
                    WindowDateUtc = DateTime.UtcNow.Date,
                    DayUsed = 16,
                    MonthBucket = DateTime.UtcNow.ToString("yyyy-MM"),
                    MonthUsed = 16,
                    MinuteWindowStartUtc = DateTime.UtcNow.AddMinutes(-5),
                    MinuteUsed = 0,
                    UpdatedAtUtc = DateTime.UtcNow
                });
            await db.SaveChangesAsync();

            var handler = new StubHttpHandler(req =>
            {
                if (req.RequestUri!.AbsolutePath.Contains("quote"))
                {
                    return new HttpResponseMessage(HttpStatusCode.OK)
                    {
                        Content = new StringContent("""{"symbol":"MSFT","currency":"USD","close":"420.5","is_market_open":true}""", Encoding.UTF8, "application/json")
                    };
                }
                return new HttpResponseMessage(HttpStatusCode.OK)
                {
                    Content = new StringContent("""{"data":[{"symbol":"XYZ","instrument_name":"XYZ Corp","country":"United States","currency":"USD"}]}""", Encoding.UTF8, "application/json")
                };
            });

            var svc = new MarketDataService(BuildConfig(), Mock.Of<ILogger<MarketDataService>>(), new HttpClient(handler), sp.GetRequiredService<IServiceScopeFactory>());

            // Search must NOT call TwelveData because headroom is reserved
            var search = await svc.SearchAssetsAsync("XYZ", "stock", "USD");
            Assert.Empty(search);
            Assert.Equal(0, handler.CallCount);

            // Portfolio holding quote STILL succeeds using reserved headroom
            var quote = await svc.GetQuoteAsync("MSFT", "US", "USD");
            Assert.Equal(420.5m, quote.Price);
            Assert.Equal("live", quote.PriceStatus);
            Assert.Equal(1, handler.CallCount);
        }
    }
}
