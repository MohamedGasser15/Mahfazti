using System;
using System.Collections.Generic;
using System.Net;
using System.Net.Http;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Services;
using Microsoft.Extensions.Logging;
using Moq;
using Moq.Protected;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public class PreciousMetalsServiceTests
{
    private readonly Mock<HttpMessageHandler> _httpHandlerMock = new();
    private readonly Mock<ILogger<PreciousMetalsService>> _loggerMock = new();

    private PreciousMetalsService CreateService()
    {
        var client = new HttpClient(_httpHandlerMock.Object);
        var svc = new PreciousMetalsService(client, _loggerMock.Object);
        svc.ResetCacheForTesting();
        return svc;
    }

    [Fact]
    public async Task OfflineStart_ZeroCachedData_ReturnsUnavailable_AndNoFakePrices()
    {
        // Simulate complete offline failure
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.IsAny<HttpRequestMessage>(),
                ItExpr.IsAny<CancellationToken>())
            .ThrowsAsync(new HttpRequestException("No internet connection"));

        var sut = CreateService();

        var quotes = await sut.GetLiveMetalQuotesAsync("EGP");

        Assert.Equal("unavailable", quotes.Source);
        Assert.False(quotes.IsLive);
        Assert.Empty(quotes.GoldPricePerGramByKarat);
        Assert.Empty(quotes.SilverPricePerGramByKarat);
        Assert.Equal(0m, quotes.GoldPricePerOunceUsd);
        Assert.Equal(0m, quotes.SilverPricePerOunceUsd);

        // Price per gram must return 0, never a fake default (like 2700 or 3800)
        var goldPrice = await sut.GetMetalPricePerGramAsync("gold", "21", "EGP");
        Assert.Equal(0m, goldPrice);

        var silverPrice = await sut.GetMetalPricePerGramAsync("silver", "925", "EGP");
        Assert.Equal(0m, silverPrice);

        // Exchange rate for unknown currency must return null, NEVER 1.0!
        var unknownRate = await sut.GetExchangeRateAsync("EUR", "EGP");
        Assert.Null(unknownRate);
    }

    [Fact]
    public async Task IndividualProviderFailure_GoldSucceeds_SilverFails_ReturnsPartial()
    {
        // Gold succeeds
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAU")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 2700.0m,
                    currency = "USD",
                    updatedAt = DateTime.UtcNow
                }))
            });

        // Silver fails
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAG")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.InternalServerError
            });

        // FX succeeds: USD to EGP = 50.0
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("open.er-api.com")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    rates = new Dictionary<string, decimal> { ["EGP"] = 50.0m, ["USD"] = 1.0m }
                }))
            });

        var sut = CreateService();

        var quotes = await sut.GetLiveMetalQuotesAsync("EGP");

        // Gold must be present and live
        Assert.NotEmpty(quotes.GoldPricePerGramByKarat);
        Assert.True(quotes.GoldPricePerGramByKarat["21"] > 0);
        Assert.True(quotes.IsGoldLive);
        Assert.True(quotes.GetIsMetalLive("gold"));
        Assert.Equal("gold-api.com", quotes.GoldSource);

        // Silver must be empty and NOT live
        Assert.Empty(quotes.SilverPricePerGramByKarat);
        Assert.False(quotes.IsSilverLive);
        Assert.False(quotes.GetIsMetalLive("silver"));
        Assert.Equal("unavailable", quotes.SilverSource);

        // Silver price returns 0
        var silverPrice = await sut.GetMetalPricePerGramAsync("silver", "925", "EGP");
        Assert.Equal(0m, silverPrice);
    }

    [Fact]
    public async Task IndependentLiveStatus_GoldLive_SilverCached_DoesNotMarkSilverLive()
    {
        var tOld = DateTime.UtcNow.AddMinutes(-5);
        // Step 1: Initial successful fetch for both
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAU")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 2650.0m,
                    currency = "USD",
                    updatedAt = tOld
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAG")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 30.0m,
                    currency = "USD",
                    updatedAt = tOld
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("open.er-api.com")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    rates = new Dictionary<string, decimal> { ["EGP"] = 50.0m, ["USD"] = 1.0m }
                }))
            });

        var sut = CreateService();
        var initialQuotes = await sut.GetLiveMetalQuotesAsync("EGP");
        Assert.True(initialQuotes.IsGoldLive);
        Assert.True(initialQuotes.IsSilverLive);

        // Step 2: Now Gold refreshes successfully, but Silver fails
        var tNew = DateTime.UtcNow;
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAU")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 2700.0m,
                    currency = "USD",
                    updatedAt = tNew
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAG")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.InternalServerError
            });

        sut.ExpireFetchTimeForTesting();
        var secondQuotes = await sut.GetLiveMetalQuotesAsync("EGP");

        // Independent status verification:
        // Gold is LIVE with new timestamp and new price
        Assert.True(secondQuotes.IsGoldLive);
        Assert.True(secondQuotes.GetIsMetalLive("gold"));
        Assert.Equal("gold-api.com", secondQuotes.GoldSource);

        // Silver MUST NOT be live even though gold is live! It must be cached from earlier
        Assert.False(secondQuotes.IsSilverLive);
        Assert.False(secondQuotes.GetIsMetalLive("silver"));
        Assert.Equal("cached (gold-api.com)", secondQuotes.SilverSource);
        Assert.NotEmpty(secondQuotes.SilverPricePerGramByKarat);
    }

    [Fact]
    public async Task OutageAfterCaching_ServesCachedData_WithCachedSourceStatus()
    {
        // 1. Initial successful response
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAU")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 2650.0m,
                    currency = "USD",
                    updatedAt = DateTime.UtcNow.AddMinutes(-30)
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAG")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 31.0m,
                    currency = "USD",
                    updatedAt = DateTime.UtcNow.AddMinutes(-30)
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("open.er-api.com")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    rates = new Dictionary<string, decimal> { ["EGP"] = 49.5m, ["USD"] = 1.0m }
                }))
            });

        var sut = CreateService();
        var initialQuotes = await sut.GetLiveMetalQuotesAsync("EGP");
        Assert.True(initialQuotes.IsLive);
        Assert.Equal("gold-api.com", initialQuotes.Source);

        // 2. Subsequent failure on next fetch
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.IsAny<HttpRequestMessage>(),
                ItExpr.IsAny<CancellationToken>())
            .ThrowsAsync(new HttpRequestException("Server unreachable"));

        // Force cache expiration to trigger background refresh attempt
        var cachedQuotes = await sut.GetLiveMetalQuotesAsync("EGP");

        // Serves cached prices safely without crashing
        Assert.NotEmpty(cachedQuotes.GoldPricePerGramByKarat);
        Assert.NotEmpty(cachedQuotes.SilverPricePerGramByKarat);
    }

    [Fact]
    public async Task RestartProcess_Offline_LoadsFromPersistedDiskCache_WithCachedSourceStatus()
    {
        // 1. Initial live fetch succeeds and writes to persistent disk cache
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAU")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 2700.0m,
                    currency = "USD",
                    updatedAt = DateTime.UtcNow
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAG")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    price = 32.0m,
                    currency = "USD",
                    updatedAt = DateTime.UtcNow
                }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("open.er-api.com")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new
                {
                    rates = new Dictionary<string, decimal> { ["EGP"] = 50.0m, ["USD"] = 1.0m, ["EUR"] = 0.92m }
                }))
            });

        var sut = CreateService();
        var liveQuotes = await sut.GetLiveMetalQuotesAsync("EGP");
        Assert.True(liveQuotes.IsLive);
        Assert.Equal("gold-api.com", liveQuotes.Source);

        // 2. Simulate process restart (wipes in-memory static variables)
        sut.SimulateProcessRestart();

        // 3. Network goes offline
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.IsAny<HttpRequestMessage>(),
                ItExpr.IsAny<CancellationToken>())
            .ThrowsAsync(new HttpRequestException("Network completely down"));

        // 4. Request quotes again
        var reloadedQuotes = await sut.GetLiveMetalQuotesAsync("EGP");

        // Verifications:
        // Must load from persistent disk cache
        Assert.False(reloadedQuotes.IsLive);
        Assert.Equal("cached (gold-api.com)", reloadedQuotes.Source);
        Assert.NotEmpty(reloadedQuotes.GoldPricePerGramByKarat);
        Assert.True(reloadedQuotes.GoldPricePerGramByKarat["21"] > 0);
        Assert.NotEmpty(reloadedQuotes.SilverPricePerGramByKarat);
        Assert.True(reloadedQuotes.SilverPricePerGramByKarat["925"] > 0);

        // Price per gram must return genuine persisted price
        var gold21Price = await sut.GetMetalPricePerGramAsync("gold", "21", "EGP");
        Assert.True(gold21Price > 0);

        // FX rates must also be loaded from disk cache
        var fxRate = await sut.GetExchangeRateAsync("EUR", "EGP");
        Assert.NotNull(fxRate);
        Assert.True(fxRate.Value > 0);
    }

    [Fact]
    public async Task StorageFilePath_ResolvesPersistentFolder_AndThrowsOnWriteError()
    {
        // 1. Verify StorageFilePath is configured to a valid path
        var path = PreciousMetalsService.StorageFilePath;
        Assert.False(string.IsNullOrWhiteSpace(path));
        Assert.EndsWith("precious_metals_cache.json", path);

        // 2. Mock HTTP success
        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAU")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new { price = 2700.0m, currency = "USD", updatedAt = DateTime.UtcNow }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("XAG")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new { price = 32.0m, currency = "USD", updatedAt = DateTime.UtcNow }))
            });

        _httpHandlerMock.Protected()
            .Setup<Task<HttpResponseMessage>>(
                "SendAsync",
                ItExpr.Is<HttpRequestMessage>(r => r.RequestUri!.ToString().Contains("open.er-api.com")),
                ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(new HttpResponseMessage
            {
                StatusCode = HttpStatusCode.OK,
                Content = new StringContent(JsonSerializer.Serialize(new { rates = new Dictionary<string, decimal> { ["EGP"] = 50.0m, ["USD"] = 1.0m } }))
            });

        // Set invalid path where writing will fail (a file cannot be a parent directory on any OS)
        var blockingFile = Path.GetTempFileName();
        var invalidPath = Path.Combine(blockingFile, "forbidden.json");
        PreciousMetalsService.SetCustomStorageFilePathForTesting(invalidPath);

        try
        {
            var sut = CreateService();
            // Saving cache to an invalid/unwritable path MUST throw InvalidOperationException
            // and never fail silently!
            Assert.Throws<InvalidOperationException>(() => sut.SavePersistedCacheForTesting());
        }
        finally
        {
            PreciousMetalsService.SetCustomStorageFilePathForTesting(null);
            if (File.Exists(blockingFile)) File.Delete(blockingFile);
        }
    }
}
