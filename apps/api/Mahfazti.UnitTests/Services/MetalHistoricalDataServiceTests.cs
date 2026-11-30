using System;
using System.Net;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Services;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace Mahfazti.UnitTests.Services;

public class MetalHistoricalDataServiceTests
{
    [Fact]
    public async Task HistoricalQuote_JoinsMetalAndFxOnDate_ThenAppliesPurity()
    {
        var date = DateTime.UtcNow.Date.AddDays(-10);
        var day = date.ToString("yyyy-MM-dd");
        using var http = new HttpClient(new Handler(url => url.Contains("standardbullion")
            ? $"{{\"metal\":\"XAU\",\"points\":[{{\"t\":\"{day}T00:00:00Z\",\"price\":3110.34768}}]}}"
            : $"[{{\"date\":\"{day}\",\"base\":\"USD\",\"quote\":\"EGP\",\"rate\":50}}]"));
        using var cache = new MemoryCache(new MemoryCacheOptions());
        var service = new MetalHistoricalDataService(http, cache,
            NullLogger<MetalHistoricalDataService>.Instance);

        var price = await service.GetPricePerGramOnDateAsync("gold", "21", "EGP", date);

        Assert.Equal(4375m, price);
    }

    private sealed class Handler(Func<string, string> reply) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,
            CancellationToken cancellationToken) => Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = new StringContent(reply(request.RequestUri!.ToString()))
            });
    }
}
