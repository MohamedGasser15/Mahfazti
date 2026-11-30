using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Net.Http;
using System.Text.Json;
using System.Threading.Tasks;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class MetalHistoricalDataService : IMetalHistoricalDataService
    {
        private const decimal GramsPerOunce = 31.1034768m;
        private readonly HttpClient _http;
        private readonly IMemoryCache _cache;
        private readonly ILogger<MetalHistoricalDataService> _logger;

        public MetalHistoricalDataService(HttpClient http, IMemoryCache cache, ILogger<MetalHistoricalDataService> logger)
        {
            _http = http;
            _cache = cache;
            _logger = logger;
        }

        public async Task<IReadOnlyList<MetalHistoricalPricePoint>> GetPricesAsync(string metalType, string currency, DateTime from)
        {
            var metal = metalType.Equals("silver", StringComparison.OrdinalIgnoreCase) ? "XAG" : "XAU";
            currency = currency.ToUpperInvariant();
            var age = DateTime.UtcNow - from.Date;
            var range = age.TotalDays <= 27 ? "1m" : age.TotalDays <= 85 ? "3m"
                : age.TotalDays <= 350 ? "1y" : age.TotalDays <= 1750 ? "5y" : "max";
            try
            {
                var usdPrices = await _cache.GetOrCreateAsync($"metal-history:{metal}:{range}", async entry =>
                {
                    entry.AbsoluteExpirationRelativeToNow = TimeSpan.FromHours(6);
                    using var response = await _http.GetAsync($"https://standardbullion.com/api/v1/market/history?metal={metal}&range={range}");
                    response.EnsureSuccessStatusCode();
                    using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
                    if (json.RootElement.GetProperty("metal").GetString() != metal)
                        throw new InvalidOperationException("Historical metal response did not match the requested metal");
                    return json.RootElement.GetProperty("points").EnumerateArray()
                        .Select(p => new { Date = p.GetProperty("t").GetDateTime().Date,
                            Price = p.GetProperty("price").GetDecimal() })
                        .Where(p => p.Price > 0 && p.Date <= DateTime.UtcNow.Date)
                        .GroupBy(p => p.Date).Select(g => g.Last())
                        .OrderBy(p => p.Date).ToDictionary(p => p.Date, p => p.Price);
                }) ?? new Dictionary<DateTime, decimal>();

                var relevantPrices = usdPrices.Where(p => p.Key >= from.Date)
                    .ToDictionary(p => p.Key, p => p.Value);
                if (relevantPrices.Count == 0) return Array.Empty<MetalHistoricalPricePoint>();
                Dictionary<DateTime, decimal> fx;
                if (currency == "USD")
                {
                    fx = relevantPrices.Keys.ToDictionary(d => d, _ => 1m);
                }
                else
                {
                    fx = await _cache.GetOrCreateAsync($"metal-history-fx:{currency}:{relevantPrices.Keys.Min():yyyy-MM-dd}", async entry =>
                    {
                        entry.AbsoluteExpirationRelativeToNow = TimeSpan.FromHours(6);
                        var firstDate = relevantPrices.Keys.Min().ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
                        var url = $"https://api.frankfurter.dev/v2/rates?from={firstDate}&base=USD&quotes={Uri.EscapeDataString(currency)}";
                        using var response = await _http.GetAsync(url);
                        response.EnsureSuccessStatusCode();
                        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
                        return json.RootElement.EnumerateArray()
                            .Where(r => r.GetProperty("quote").GetString()?.Equals(currency, StringComparison.OrdinalIgnoreCase) == true)
                            .Select(r => new { Date = r.GetProperty("date").GetDateTime().Date,
                                Rate = r.GetProperty("rate").GetDecimal() })
                            .Where(r => r.Rate > 0)
                            .GroupBy(r => r.Date).Select(g => g.Last())
                            .ToDictionary(r => r.Date, r => r.Rate);
                    }) ?? new Dictionary<DateTime, decimal>();
                }

                return relevantPrices.Where(p => fx.ContainsKey(p.Key))
                    .Select(p => new MetalHistoricalPricePoint(p.Key, p.Value, fx[p.Key]))
                    .ToList();
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Historical metal prices unavailable for {Metal} in {Currency}", metal, currency);
                return Array.Empty<MetalHistoricalPricePoint>();
            }
        }

        public async Task<decimal?> GetPricePerGramOnDateAsync(string metalType, string karat, string currency, DateTime date)
        {
            if (date.Date >= DateTime.UtcNow.Date) return null;
            var points = await GetPricesAsync(metalType, currency, date.AddDays(-4));
            var point = points.LastOrDefault(p => p.Date <= date.Date && p.Date >= date.Date.AddDays(-4));
            if (point == null) return null;
            if (!decimal.TryParse(karat, NumberStyles.Number, CultureInfo.InvariantCulture, out var purity)) return null;
            var divisor = metalType.Equals("silver", StringComparison.OrdinalIgnoreCase) ? 999m : 24m;
            if (purity <= 0 || purity > divisor) return null;
            return Math.Round(point.UsdPerOunce / GramsPerOunce * purity / divisor * point.UsdToCurrency, 2);
        }
    }
}
