using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class MarketDataService : IMarketDataService
    {
        private readonly HttpClient _httpClient;
        private readonly IConfiguration _configuration;
        private readonly ILogger<MarketDataService> _logger;
        private readonly IServiceScopeFactory? _scopeFactory;

        private sealed record CachedQuote(MarketQuoteDto Quote, DateTime FetchedAtUtc);
        private sealed record CachedHistory(List<MarketPricePointDto> Points, DateTime FetchedAtUtc);
        private sealed record CachedSearch(List<MarketAssetSearchItemDto> Items, DateTime FetchedAtUtc);
        private sealed record HistoryFetchResult(bool Success, List<MarketPricePointDto> Points);
        private sealed class HistoryCoverageState
        {
            public DateTime CoveredFromUtc { get; set; }
            public DateTime LastSyncedUtc { get; set; }
            public DateTime? LastEmptyBackfillAttemptUtc { get; set; }
        }

        private sealed record QuotaPolicy(int MaxPerMinute, int MaxPerDay, int MaxPerMonth, int ReservedHeadroomDay);

        private sealed class RuntimeQuotaState
        {
            public DateTime WindowDateUtc { get; set; } = DateTime.UtcNow.Date;
            public int DayUsed { get; set; }
            public string MonthBucket { get; set; } = DateTime.UtcNow.ToString("yyyy-MM", CultureInfo.InvariantCulture);
            public int MonthUsed { get; set; }
            public DateTime MinuteWindowStartUtc { get; set; } = DateTime.UtcNow;
            public int MinuteUsed { get; set; }
            public DateTime? RetryAfterUntilUtc { get; set; }
            public bool LoadedFromDb { get; set; }
        }

        private readonly ConcurrentDictionary<string, CachedQuote> _quoteCache = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, CachedHistory> _historyCache = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, HistoryCoverageState> _historyCoverage = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, CachedSearch> _searchCache = new(StringComparer.OrdinalIgnoreCase);

        private readonly ConcurrentDictionary<string, Lazy<Task<MarketQuoteDto>>> _inFlightQuotes = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, Lazy<Task<List<MarketPricePointDto>>>> _inFlightHistory = new(StringComparer.OrdinalIgnoreCase);
        private readonly ConcurrentDictionary<string, Lazy<Task<List<MarketAssetSearchItemDto>>>> _inFlightSearch = new(StringComparer.OrdinalIgnoreCase);

        private readonly ConcurrentDictionary<string, RuntimeQuotaState> _quotaStates = new(StringComparer.OrdinalIgnoreCase);
        private readonly SemaphoreSlim _quotaLock = new(1, 1);

        private static readonly TimeSpan CryptoQuoteTtl = TimeSpan.FromMinutes(15);
        private static readonly TimeSpan BinanceQuoteTtl = TimeSpan.FromMinutes(5);
        private static readonly TimeSpan CryptoHistoryTtl = TimeSpan.FromHours(6);
        private static readonly TimeSpan EquityMarketHoursQuoteTtl = TimeSpan.FromMinutes(15);
        private static readonly TimeSpan EquityOffHoursQuoteTtl = TimeSpan.FromHours(6);
        private static readonly TimeSpan EquityHistoryTtl = TimeSpan.FromHours(12);
        private static readonly TimeSpan SearchTtl = TimeSpan.FromHours(24);
        private static readonly TimeSpan CryptoStaleMaxAge = TimeSpan.FromHours(24);
        private static readonly TimeSpan EquityStaleMaxAge = TimeSpan.FromDays(5);

        private static readonly Dictionary<string, QuotaPolicy> Policies = new(StringComparer.OrdinalIgnoreCase)
        {
            ["coingecko"] = new(30, 330, 10000, 50),
            ["binance"] = new(1200, 100000, 3000000, 0),
            ["twelvedata"] = new(8, 800, 24000, 120),
            ["sahmk"] = new(10, 100, 3000, 20),
            ["eodhd"] = new(60, 20, 600, 5),
            ["tradingview"] = new(30, 500, 15000, 50)
        };

        private static readonly List<(string Symbol, string Name, string AssetClass, string Market, string Currency, string? ExternalId)> KnownCatalog = new()
        {
            // EGX equities
            ("COMI", "CIB Egypt", "stock", "EGX", "EGP", null),
            ("HRHO", "EFG Holding", "stock", "EGX", "EGP", null),
            ("TMGH", "Talaat Moustafa", "stock", "EGX", "EGP", null),
            ("FWRY", "Fawry", "stock", "EGX", "EGP", null),
            ("ETEL", "Telecom Egypt (WE)", "stock", "EGX", "EGP", null),
            ("SWDY", "Elsewedy Electric", "stock", "EGX", "EGP", null),
            ("ABUK", "Abu Qir", "stock", "EGX", "EGP", null),
            ("ORAS", "Orascom", "stock", "EGX", "EGP", null),
            ("EAST", "Eastern Co.", "stock", "EGX", "EGP", null),
            ("EMFD", "Emaar Misr", "stock", "EGX", "EGP", null),
            // Saudi Tadawul equities
            ("2222", "Saudi Aramco", "stock", "TADAWUL", "SAR", null),
            ("1120", "Al Rajhi Bank", "stock", "TADAWUL", "SAR", null),
            ("1180", "SNB", "stock", "TADAWUL", "SAR", null),
            ("2010", "SABIC", "stock", "TADAWUL", "SAR", null),
            ("7010", "stc", "stock", "TADAWUL", "SAR", null),
            // US equities & ETFs
            ("AAPL", "Apple", "stock", "US", "USD", null),
            ("MSFT", "Microsoft", "stock", "US", "USD", null),
            ("NVDA", "NVIDIA", "stock", "US", "USD", null),
            ("AMZN", "Amazon", "stock", "US", "USD", null),
            ("GOOGL", "Alphabet", "stock", "US", "USD", null),
            ("VOO", "Vanguard S&P 500", "etf", "US", "USD", null),
            ("SPY", "SPDR S&P 500", "etf", "US", "USD", null),
            ("QQQ", "Invesco QQQ", "etf", "US", "USD", null),
            // Major Crypto (CoinGecko IDs)
            ("BTC", "Bitcoin", "crypto", "CRYPTO", "USD", "bitcoin"),
            ("ETH", "Ethereum", "crypto", "CRYPTO", "USD", "ethereum"),
            ("USDT", "Tether", "crypto", "CRYPTO", "USD", "tether"),
            ("SOL", "Solana", "crypto", "CRYPTO", "USD", "solana"),
            ("BNB", "BNB", "crypto", "CRYPTO", "USD", "binancecoin"),
            ("XRP", "XRP", "crypto", "CRYPTO", "USD", "ripple")
        };

        private static readonly string[] PopularSymbols =
        {
            "COMI", "FWRY", "TMGH", "HRHO", "ETEL",
            "AAPL", "NVDA", "VOO",
            "BTC", "ETH"
        };

        public MarketDataService(
            IConfiguration configuration,
            ILogger<MarketDataService> logger,
            HttpClient? httpClient = null,
            IServiceScopeFactory? scopeFactory = null)
        {
            _configuration = configuration;
            _logger = logger;
            _httpClient = httpClient ?? new HttpClient { Timeout = TimeSpan.FromSeconds(10) };
            _scopeFactory = scopeFactory;
        }

        public async Task<List<MarketAssetSearchItemDto>> SearchAssetsAsync(
            string query,
            string? assetClass = null,
            string currency = "USD",
            CancellationToken ct = default)
        {
            var trimmed = (query ?? string.Empty).Trim();
            var normCurrency = string.IsNullOrWhiteSpace(currency) ? "USD" : currency.Trim().ToUpperInvariant();
            var normClass = string.IsNullOrWhiteSpace(assetClass) ? null : assetClass.Trim().ToLowerInvariant();
            var searchCacheKey = $"search:v4:{normClass ?? "all"}:{normCurrency}:{trimmed.ToLowerInvariant()}";

            var effectiveSearchTtl = string.IsNullOrEmpty(trimmed)
                ? TimeSpan.FromMinutes(15)
                : SearchTtl;

            if (_searchCache.TryGetValue(searchCacheKey, out var memSearch) &&
                DateTime.UtcNow - memSearch.FetchedAtUtc <= effectiveSearchTtl)
            {
                return memSearch.Items;
            }

            var dbSearch = await TryReadSearchCacheFromDbAsync(searchCacheKey, effectiveSearchTtl, ct);
            if (dbSearch != null)
            {
                _searchCache[searchCacheKey] = new CachedSearch(dbSearch, DateTime.UtcNow);
                return dbSearch;
            }

            return await RunSingleFlightAsync(_inFlightSearch, searchCacheKey, async () =>
            {
                var isPopularQuery = string.IsNullOrEmpty(trimmed);
                var results = new List<MarketAssetSearchItemDto>();
                var localMatches = isPopularQuery
                    ? PopularSymbols
                        .Select(sym => KnownCatalog.FirstOrDefault(item =>
                            item.Symbol.Equals(sym, StringComparison.OrdinalIgnoreCase) &&
                            (normClass == null || item.AssetClass.Equals(normClass, StringComparison.OrdinalIgnoreCase))))
                        .Where(item => !string.IsNullOrEmpty(item.Symbol))
                        .Take(10)
                        .ToList()
                    : KnownCatalog.Where(item =>
                        (normClass == null || item.AssetClass.Equals(normClass, StringComparison.OrdinalIgnoreCase)) &&
                        (item.Symbol.Contains(trimmed, StringComparison.OrdinalIgnoreCase) ||
                         item.Name.Contains(trimmed, StringComparison.OrdinalIgnoreCase)))
                        .Take(10)
                        .ToList();

                var ratesToEgp = await LoadExchangeRatesToEgpAsync(ct);

                // Batch CoinGecko quotes for local crypto matches so we use 1 call instead of N calls
                var cryptoLocals = localMatches.Where(m => m.Market == "CRYPTO" && !string.IsNullOrEmpty(m.ExternalId)).ToList();
                var batchCryptoQuotes = new Dictionary<string, MarketQuoteDto>(StringComparer.OrdinalIgnoreCase);
                if (cryptoLocals.Count > 0 && normCurrency != "USDT")
                {
                    batchCryptoQuotes = await GetBatchCoinGeckoQuotesAsync(cryptoLocals, normCurrency, ct);
                }

                // Batch TradingView EGX quotes so all EGX matches load in 1 call
                var egxLocals = localMatches.Where(m => m.Market == "EGX").Select(m => m.Symbol).ToList();
                var batchEgxQuotes = egxLocals.Count > 0
                    ? await GetBatchTradingViewEgxQuotesAsync(egxLocals, ct)
                    : new Dictionary<string, MarketQuoteDto>(StringComparer.OrdinalIgnoreCase);

                foreach (var item in localMatches)
                {
                    var targetCurr = item.Market == "CRYPTO" ? normCurrency : item.Currency;
                    if (item.Market == "CRYPTO" && !string.IsNullOrEmpty(item.ExternalId))
                    {
                        MarketQuoteDto quote;
                        if (normCurrency != "USDT" && batchCryptoQuotes.TryGetValue(item.ExternalId!, out var batched))
                        {
                            quote = batched;
                        }
                        else
                        {
                            quote = await GetQuoteInternalAsync(item.Symbol, item.Market, targetCurr, item.ExternalId, isPortfolioPriority: false, ct);
                        }

                        var (dispPrice, dispCurr) = ConvertForDisplay(quote.Price, quote.Currency, normCurrency, ratesToEgp);
                        results.Add(new MarketAssetSearchItemDto
                        {
                            Symbol = item.Symbol,
                            Name = item.Name,
                            ExternalId = item.ExternalId,
                            AssetClass = item.AssetClass,
                            Market = item.Market,
                            Currency = quote.Currency,
                            Price = quote.Price,
                            DisplayPrice = dispPrice,
                            DisplayCurrency = dispCurr,
                            PriceStatus = quote.PriceStatus,
                            PriceSource = quote.PriceSource,
                            PriceUpdatedAt = quote.PriceUpdatedAt,
                            Note = quote.Note,
                            LogoUrl = ResolveKnownLogoUrl(item.Symbol, item.Market, item.ExternalId)
                        });
                    }
                    else
                    {
                        var cachedLocal = await TryReadAnyFreshOrCachedQuoteAsync(item.Symbol, item.Market, item.Currency, item.ExternalId, ct);
                        if ((cachedLocal == null || !cachedLocal.Price.HasValue) &&
                            item.Market == "EGX" &&
                            batchEgxQuotes.TryGetValue(item.Symbol, out var egxBatched) &&
                            egxBatched.Price.HasValue)
                        {
                            cachedLocal = egxBatched;
                        }
                        else if ((cachedLocal == null || !cachedLocal.Price.HasValue) && isPopularQuery && item.Market != "EGX")
                        {
                            var warmed = await GetQuoteInternalAsync(item.Symbol, item.Market, item.Currency, item.ExternalId, isPortfolioPriority: false, ct);
                            if (warmed.Price.HasValue && warmed.PriceStatus != "unavailable")
                            {
                                cachedLocal = warmed;
                            }
                        }

                        var rawPrice = cachedLocal?.Price;
                        var rawCurr = cachedLocal?.Currency ?? item.Currency;
                        var (dispPrice, dispCurr) = ConvertForDisplay(rawPrice, rawCurr, normCurrency, ratesToEgp);
                        results.Add(new MarketAssetSearchItemDto
                        {
                            Symbol = item.Symbol,
                            Name = item.Name,
                            ExternalId = item.ExternalId,
                            AssetClass = item.AssetClass,
                            Market = item.Market,
                            Currency = rawCurr,
                            Price = rawPrice,
                            DisplayPrice = dispPrice,
                            DisplayCurrency = dispCurr,
                            PriceStatus = cachedLocal?.PriceStatus ?? "unavailable",
                            PriceSource = cachedLocal?.PriceSource,
                            PriceUpdatedAt = cachedLocal?.PriceUpdatedAt,
                            Note = cachedLocal?.Note ?? (item.Market == "EGX"
                                ? "EGX automatic feed unavailable on free plan; enter manual price."
                                : "Select asset to load live/EOD quote or enter manual price."),
                            LogoUrl = ResolveKnownLogoUrl(item.Symbol, item.Market, item.ExternalId)
                        });
                    }
                }

                // External search only when user types a query (run providers in parallel for low latency)
                if (!string.IsNullOrEmpty(trimmed))
                {
                    var tasks = new List<Task<List<MarketAssetSearchItemDto>>>();
                    if (normClass == null || normClass == "crypto")
                    {
                        tasks.Add(Task.Run(async () =>
                        {
                            var list = new List<MarketAssetSearchItemDto>();
                            await AppendCoinGeckoSearchAsync(trimmed, normCurrency, list, ct);
                            return list;
                        }, ct));
                    }

                    if (normClass == null || normClass == "stock" || normClass == "etf")
                    {
                        tasks.Add(Task.Run(async () =>
                        {
                            var list = new List<MarketAssetSearchItemDto>();
                            await AppendTwelveDataSearchAsync(trimmed, list, ct);
                            return list;
                        }, ct));
                        tasks.Add(Task.Run(async () =>
                        {
                            var list = new List<MarketAssetSearchItemDto>();
                            await AppendSahmkExactLookupAsync(trimmed, list, ct);
                            return list;
                        }, ct));
                        tasks.Add(Task.Run(async () =>
                        {
                            var list = new List<MarketAssetSearchItemDto>();
                            await AppendEodhdSearchAsync(trimmed, list, ct);
                            return list;
                        }, ct));
                    }

                    if (tasks.Count > 0)
                    {
                        var batches = await Task.WhenAll(tasks);
                        foreach (var batch in batches)
                        {
                            foreach (var ext in batch)
                            {
                                var exists = results.Any(r =>
                                    r.Symbol.Equals(ext.Symbol, StringComparison.OrdinalIgnoreCase) &&
                                    r.Market.Equals(ext.Market, StringComparison.OrdinalIgnoreCase));
                                if (!exists)
                                {
                                    results.Add(ext);
                                }
                            }
                        }
                    }
                }

                if (results.Count > 0)
                {
                    _searchCache[searchCacheKey] = new CachedSearch(results, DateTime.UtcNow);
                    await PersistSearchCacheAsync(searchCacheKey, "aggregated", results, ct);
                }

                return results;
            });
        }

        public Task<MarketQuoteDto> GetQuoteAsync(
            string symbol,
            string market,
            string currency,
            string? externalId = null,
            CancellationToken ct = default)
        {
            return GetQuoteInternalAsync(symbol, market, currency, externalId, isPortfolioPriority: true, ct);
        }

        private async Task<MarketQuoteDto> GetQuoteInternalAsync(
            string symbol,
            string market,
            string currency,
            string? externalId,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            var normSymbol = (symbol ?? string.Empty).Trim().ToUpperInvariant();
            var normMarket = NormalizeMarket(market);
            var normCurrency = string.IsNullOrWhiteSpace(currency) ? "USD" : currency.Trim().ToUpperInvariant();
            var primaryProvider = ResolvePrimaryQuoteProvider(normMarket, normCurrency);
            var idOrSym = normMarket == "CRYPTO"
                ? ResolveCryptoId(normSymbol, externalId) ?? normSymbol
                : normSymbol;

            var primaryKey = BuildCacheKey(primaryProvider, normMarket, idOrSym, normCurrency, "quote");
            var primaryTtl = ResolveQuoteTtl(primaryProvider, normMarket);
            var staleMaxAge = ResolveStaleMaxAge(normMarket);

            if (_quoteCache.TryGetValue(primaryKey, out var memCached) &&
                DateTime.UtcNow - memCached.FetchedAtUtc <= primaryTtl)
            {
                return memCached.Quote;
            }

            return await RunSingleFlightAsync(_inFlightQuotes, primaryKey, async () =>
            {
                if (_quoteCache.TryGetValue(primaryKey, out var doubleCheck) &&
                    DateTime.UtcNow - doubleCheck.FetchedAtUtc <= primaryTtl)
                {
                    return doubleCheck.Quote;
                }

                // 1. Check primary provider DB cache before hitting upstream
                var primaryDbRow = await TryReadQuoteFromDbAsync(primaryKey, ct);
                if (primaryDbRow != null && DateTime.UtcNow - primaryDbRow.FetchedAtUtc <= primaryTtl)
                {
                    var hydrated = MapDbQuote(primaryDbRow, isStale: false);
                    _quoteCache[primaryKey] = new CachedQuote(hydrated, primaryDbRow.FetchedAtUtc);
                    return hydrated;
                }

                // 2. Fetch primary provider
                MarketQuoteDto? freshPrimary = null;
                if (normMarket == "CRYPTO")
                {
                    freshPrimary = await FetchCryptoQuoteAsync(normSymbol, normCurrency, idOrSym, isPortfolioPriority, ct);
                }
                else if (normMarket == "US")
                {
                    freshPrimary = await FetchTwelveDataQuoteAsync(normSymbol, normMarket, normCurrency, isPortfolioPriority, ct);
                }
                else if (normMarket == "TADAWUL")
                {
                    freshPrimary = await FetchSahmkQuoteAsync(normSymbol, normMarket, normCurrency, isPortfolioPriority, ct);
                }
                else if (normMarket == "EGX")
                {
                    freshPrimary = await FetchTradingViewEgxQuoteAsync(normSymbol, normCurrency, isPortfolioPriority, ct);
                }
                else if (normMarket != "OTHER")
                {
                    var exch = MapMarketToEodhdExchange(normMarket);
                    if (!string.IsNullOrEmpty(exch))
                    {
                        freshPrimary = await FetchEodhdEodQuoteAsync(normSymbol, exch, normMarket, normCurrency, isPortfolioPriority, ct);
                    }
                }

                if (freshPrimary != null && freshPrimary.Price.HasValue)
                {
                    var now = DateTime.UtcNow;
                    _quoteCache[primaryKey] = new CachedQuote(freshPrimary, now);
                    await PersistQuoteToDbAsync(primaryKey, primaryProvider, normMarket, normSymbol, externalId, freshPrimary, now, ct);
                    return freshPrimary;
                }

                // 3. Fallback provider for US: EODHD stored under its OWN key and source ("eodhd")
                MarketQuoteCache? fallbackDbRow = null;
                if (normMarket == "US")
                {
                    var fallbackKey = BuildCacheKey("eodhd", normMarket, idOrSym, normCurrency, "quote");
                    var fallbackTtl = ResolveQuoteTtl("eodhd", normMarket);
                    if (_quoteCache.TryGetValue(fallbackKey, out var fbMem) &&
                        DateTime.UtcNow - fbMem.FetchedAtUtc <= fallbackTtl)
                    {
                        return fbMem.Quote;
                    }

                    fallbackDbRow = await TryReadQuoteFromDbAsync(fallbackKey, ct);
                    if (fallbackDbRow != null && DateTime.UtcNow - fallbackDbRow.FetchedAtUtc <= fallbackTtl)
                    {
                        var hydratedFb = MapDbQuote(fallbackDbRow, isStale: false);
                        _quoteCache[fallbackKey] = new CachedQuote(hydratedFb, fallbackDbRow.FetchedAtUtc);
                        return hydratedFb;
                    }

                    var freshFallback = await FetchEodhdEodQuoteAsync(normSymbol, "US", normMarket, normCurrency, isPortfolioPriority, ct);
                    if (freshFallback != null && freshFallback.Price.HasValue)
                    {
                        var now = DateTime.UtcNow;
                        _quoteCache[fallbackKey] = new CachedQuote(freshFallback, now);
                        await PersistQuoteToDbAsync(fallbackKey, "eodhd", normMarket, normSymbol, externalId, freshFallback, now, ct);
                        return freshFallback;
                    }
                }

                // 4. Stale DB fallback ONLY within market-aware age window (24h Crypto / 5d Equities)
                var bestStale = PickFreshestValidStaleQuote(primaryDbRow, fallbackDbRow, staleMaxAge);
                if (bestStale != null)
                {
                    return MapDbQuote(bestStale, isStale: true);
                }

                return new MarketQuoteDto
                {
                    Symbol = normSymbol,
                    Market = normMarket,
                    Currency = normCurrency,
                    Price = null,
                    PriceStatus = "unavailable",
                    PriceSource = null,
                    PriceUpdatedAt = null,
                    HistoricalSupported = false,
                    Note = "Market quote unavailable or stale; enter manual price."
                };
            });
        }

        public async Task<List<MarketPricePointDto>> GetHistoryAsync(
            string symbol,
            string market,
            string currency,
            string? externalId = null,
            int days = 30,
            CancellationToken ct = default)
        {
            var normSymbol = (symbol ?? string.Empty).Trim().ToUpperInvariant();
            var normMarket = NormalizeMarket(market);
            var normCurrency = string.IsNullOrWhiteSpace(currency) ? "USD" : currency.Trim().ToUpperInvariant();
            var clampedDays = Math.Clamp(days, 1, 365);

            var provider = ResolvePrimaryHistoryProvider(normMarket, normCurrency);
            if (provider == "none")
            {
                return new List<MarketPricePointDto>();
            }

            var idOrSym = normMarket == "CRYPTO"
                ? ResolveCryptoId(normSymbol, externalId) ?? normSymbol
                : normSymbol;

            var seriesKey = BuildCacheKey(provider, normMarket, idOrSym, normCurrency, "history");
            var memKey = $"{seriesKey}:{clampedDays}";
            var ttl = normMarket == "CRYPTO" ? CryptoHistoryTtl : EquityHistoryTtl;
            var requestedFromUtc = DateTime.UtcNow.Date.AddDays(-clampedDays);

            if (_historyCache.TryGetValue(memKey, out var memHist) &&
                DateTime.UtcNow - memHist.FetchedAtUtc <= ttl &&
                _historyCoverage.TryGetValue(seriesKey, out var memCov) &&
                requestedFromUtc >= memCov.CoveredFromUtc)
            {
                return memHist.Points;
            }

            return await RunSingleFlightAsync(_inFlightHistory, memKey, async () =>
            {
                var primaryPoints = await FetchAndMergeHistorySeriesAsync(
                    seriesKey, provider, normMarket, normSymbol, idOrSym, normCurrency, clampedDays, requestedFromUtc, ttl, ct);

                if (primaryPoints.Count > 0)
                {
                    _historyCache[memKey] = new CachedHistory(primaryPoints, DateTime.UtcNow);
                    return primaryPoints;
                }

                // Fallback for US stocks to EODHD under its own seriesKey and source ("eodhd")
                if (normMarket == "US")
                {
                    var fbSeriesKey = BuildCacheKey("eodhd", normMarket, idOrSym, normCurrency, "history");
                    var fbPoints = await FetchAndMergeHistorySeriesAsync(
                        fbSeriesKey, "eodhd", normMarket, normSymbol, idOrSym, normCurrency, clampedDays, requestedFromUtc, EquityHistoryTtl, ct);
                    if (fbPoints.Count > 0)
                    {
                        _historyCache[memKey] = new CachedHistory(fbPoints, DateTime.UtcNow);
                        return fbPoints;
                    }
                }

                return new List<MarketPricePointDto>();
            });
        }

        private async Task<List<MarketPricePointDto>> FetchAndMergeHistorySeriesAsync(
            string seriesKey,
            string provider,
            string normMarket,
            string normSymbol,
            string idOrSym,
            string normCurrency,
            int clampedDays,
            DateTime requestedFromUtc,
            TimeSpan ttl,
            CancellationToken ct)
        {
            var now = DateTime.UtcNow;
            var coverage = await LoadHistoryCoverageAsync(seriesKey, ct);
            var existingDbPoints = await TryReadHistoryFromDbAsync(seriesKey, ct);

            var emptyBackfillCooldownActive = coverage?.LastEmptyBackfillAttemptUtc.HasValue == true &&
                                              now - coverage!.LastEmptyBackfillAttemptUtc!.Value <= ttl;
            var needsBackfill = coverage == null ||
                                (requestedFromUtc < coverage.CoveredFromUtc && !emptyBackfillCooldownActive);
            var needsForwardSync = coverage == null || now - coverage.LastSyncedUtc > ttl;

            if (!needsBackfill && !needsForwardSync && existingDbPoints.Count > 0)
            {
                return existingDbPoints
                    .Where(p => p.TimestampUtc >= requestedFromUtc)
                    .OrderBy(p => p.TimestampUtc)
                    .Select(p => new MarketPricePointDto { Timestamp = p.TimestampUtc, Price = p.Price, Source = p.Source })
                    .ToList();
            }

            var newlyFetched = new List<MarketPricePointDto>();
            var newCoveredFrom = coverage?.CoveredFromUtc;
            var newLastSynced = coverage?.LastSyncedUtc;
            var newEmptyBackfillAt = coverage?.LastEmptyBackfillAttemptUtc;
            var shouldPersistCoverage = false;

            if (needsBackfill)
            {
                DateTime? backfillEndUtc = coverage != null ? coverage.CoveredFromUtc.AddDays(-1) : null;
                var backfillDays = backfillEndUtc.HasValue
                    ? Math.Clamp((int)(backfillEndUtc.Value.Date - requestedFromUtc.Date).TotalDays + 1, 1, 365)
                    : clampedDays;

                var backfillRes = await DispatchHistoryFetchAsync(
                    provider, normMarket, normSymbol, idOrSym, normCurrency,
                    backfillDays, startDate: requestedFromUtc, endDate: backfillEndUtc, ct);

                if (backfillRes.Success)
                {
                    shouldPersistCoverage = true;
                    if (backfillRes.Points.Count > 0)
                    {
                        newlyFetched.AddRange(backfillRes.Points);
                        newCoveredFrom = newCoveredFrom.HasValue
                            ? (requestedFromUtc < newCoveredFrom.Value ? requestedFromUtc : newCoveredFrom.Value)
                            : requestedFromUtc;
                        newEmptyBackfillAt = null;
                    }
                    else
                    {
                        // Do NOT mark requestedFromUtc as covered when 0 points returned; cooldown prevents immediate repeat spam
                        newCoveredFrom ??= now.Date;
                        newEmptyBackfillAt = now;
                    }

                    if (coverage == null)
                    {
                        newLastSynced = now;
                    }
                }
            }

            if (needsForwardSync && coverage != null)
            {
                var lastSavedDate = existingDbPoints.Count > 0
                    ? existingDbPoints.Max(p => p.PointDateUtc.Date)
                    : (DateTime?)null;
                var forwardStart = lastSavedDate?.AddDays(1) ?? requestedFromUtc;
                if (forwardStart <= now.Date)
                {
                    var forwardDays = Math.Clamp((int)(now.Date - forwardStart.Date).TotalDays + 1, 1, 365);
                    var forwardRes = await DispatchHistoryFetchAsync(
                        provider, normMarket, normSymbol, idOrSym, normCurrency,
                        forwardDays, startDate: forwardStart, endDate: null, ct);

                    if (forwardRes.Success)
                    {
                        // Record successful sync even if 0 new candles (e.g., market holiday / non-trading day)
                        newLastSynced = now;
                        shouldPersistCoverage = true;
                        if (forwardRes.Points.Count > 0)
                        {
                            newlyFetched.AddRange(forwardRes.Points);
                        }
                    }
                }
                else
                {
                    newLastSynced = now;
                    shouldPersistCoverage = true;
                }
            }

            if (newlyFetched.Count > 0)
            {
                await PersistHistoryPointsToDbAsync(seriesKey, provider, normMarket, normSymbol, normCurrency, newlyFetched, ct);
            }

            if (shouldPersistCoverage)
            {
                var updatedCov = new HistoryCoverageState
                {
                    CoveredFromUtc = newCoveredFrom ?? requestedFromUtc,
                    LastSyncedUtc = newLastSynced ?? now,
                    LastEmptyBackfillAttemptUtc = newEmptyBackfillAt
                };
                _historyCoverage[seriesKey] = updatedCov;
                await PersistHistoryCoverageAsync(seriesKey, provider, updatedCov, ct);
            }

            var merged = newlyFetched.Count > 0
                ? await TryReadHistoryFromDbAsync(seriesKey, ct)
                : existingDbPoints;

            var sourceList = merged.Count > 0
                ? merged.Select(p => new MarketPricePointDto { Timestamp = p.TimestampUtc, Price = p.Price, Source = p.Source })
                : newlyFetched;

            return sourceList
                .Where(p => p.Timestamp >= requestedFromUtc)
                .OrderBy(p => p.Timestamp)
                .ToList();
        }

        private Task<HistoryFetchResult> DispatchHistoryFetchAsync(
            string provider,
            string normMarket,
            string normSymbol,
            string idOrSym,
            string normCurrency,
            int days,
            DateTime? startDate,
            DateTime? endDate,
            CancellationToken ct)
        {
            if (provider == "binance")
                return FetchBinanceHistoryAsync(normSymbol, days, startDate, endDate, ct);
            if (provider == "coingecko")
                return FetchCoinGeckoHistoryAsync(idOrSym, normCurrency, days, ct);
            if (provider == "twelvedata")
                return FetchTwelveDataHistoryAsync(normSymbol, days, startDate, endDate, ct);
            if (provider == "eodhd")
            {
                var exch = MapMarketToEodhdExchange(normMarket);
                if (!string.IsNullOrEmpty(exch))
                    return FetchEodhdHistoryAsync(normSymbol, exch, normCurrency, days, startDate, endDate, ct);
            }
            return Task.FromResult(new HistoryFetchResult(false, new List<MarketPricePointDto>()));
        }

        private async Task<HistoryCoverageState?> LoadHistoryCoverageAsync(string seriesKey, CancellationToken ct)
        {
            if (_historyCoverage.TryGetValue(seriesKey, out var mem)) return mem;
            if (_scopeFactory == null) return null;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketSearchCache>>();
                if (repo == null) return null;
                var row = await repo.GetAsync(s => s.CacheKey == $"cov:{seriesKey}", isTracking: false, cancellationToken: ct);
                if (row == null) return null;
                var parsed = JsonSerializer.Deserialize<HistoryCoverageState>(row.PayloadJson);
                if (parsed != null) _historyCoverage[seriesKey] = parsed;
                return parsed;
            }
            catch
            {
                return null;
            }
        }

        private async Task PersistHistoryCoverageAsync(string seriesKey, string provider, HistoryCoverageState cov, CancellationToken ct)
        {
            if (_scopeFactory == null) return;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketSearchCache>>();
                if (repo == null) return;
                var covKey = $"cov:{seriesKey}";
                var json = JsonSerializer.Serialize(cov);
                var existing = await repo.GetAsync(s => s.CacheKey == covKey, isTracking: true, cancellationToken: ct);
                if (existing == null)
                {
                    await repo.CreateAsync(new MarketSearchCache
                    {
                        CacheKey = covKey,
                        Provider = provider,
                        PayloadJson = json,
                        FetchedAtUtc = DateTime.UtcNow
                    }, ct);
                }
                else
                {
                    existing.PayloadJson = json;
                    existing.FetchedAtUtc = DateTime.UtcNow;
                    await repo.UpdateAsync(existing, ct);
                }
                await repo.SaveAsync(ct);
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "History coverage persist failed for {SeriesKey}", seriesKey);
            }
        }

        // =====================================================================
        // PROVIDER FETCHERS
        // =====================================================================

        private async Task<MarketQuoteDto?> FetchCryptoQuoteAsync(
            string symbol,
            string currency,
            string coinId,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            if (currency == "USDT")
            {
                return await FetchBinanceQuoteAsync(symbol, isPortfolioPriority, ct);
            }

            if (string.IsNullOrWhiteSpace(coinId)) return null;
            var map = await FetchCoinGeckoSimplePricesAsync(coinId, currency, isPortfolioPriority, ct);
            if (map.TryGetValue(coinId, out var quote))
            {
                quote.Symbol = symbol;
                quote.Market = "CRYPTO";
                quote.HistoricalSupported = true;
                return quote;
            }
            return null;
        }

        private async Task<Dictionary<string, MarketQuoteDto>> GetBatchCoinGeckoQuotesAsync(
            List<(string Symbol, string Name, string AssetClass, string Market, string Currency, string? ExternalId)> items,
            string currency,
            CancellationToken ct)
        {
            var result = new Dictionary<string, MarketQuoteDto>(StringComparer.OrdinalIgnoreCase);
            var missingIds = new List<string>();
            foreach (var it in items)
            {
                if (string.IsNullOrWhiteSpace(it.ExternalId)) continue;
                var key = BuildCacheKey("coingecko", "CRYPTO", it.ExternalId!, currency, "quote");
                if (_quoteCache.TryGetValue(key, out var mem) && DateTime.UtcNow - mem.FetchedAtUtc <= CryptoQuoteTtl)
                {
                    result[it.ExternalId!] = mem.Quote;
                }
                else
                {
                    missingIds.Add(it.ExternalId!);
                }
            }

            if (missingIds.Count == 0) return result;
            var fetched = await FetchCoinGeckoSimplePricesAsync(string.Join(",", missingIds.Distinct()), currency, isPortfolioPriority: false, ct);
            var now = DateTime.UtcNow;
            foreach (var kv in fetched)
            {
                result[kv.Key] = kv.Value;
                var match = items.FirstOrDefault(x => string.Equals(x.ExternalId, kv.Key, StringComparison.OrdinalIgnoreCase));
                var sym = match.Symbol ?? kv.Value.Symbol;
                kv.Value.Symbol = sym;
                var key = BuildCacheKey("coingecko", "CRYPTO", kv.Key, currency, "quote");
                _quoteCache[key] = new CachedQuote(kv.Value, now);
                await PersistQuoteToDbAsync(key, "coingecko", "CRYPTO", sym, kv.Key, kv.Value, now, ct);
            }

            return result;
        }

        private async Task<Dictionary<string, MarketQuoteDto>> FetchCoinGeckoSimplePricesAsync(
            string idsCsv,
            string currency,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            var result = new Dictionary<string, MarketQuoteDto>(StringComparer.OrdinalIgnoreCase);
            if (!await TryAcquireQuotaSlotAsync("coingecko", isPortfolioPriority, ct)) return result;

            var vsCurr = currency.Trim().ToLowerInvariant();
            var url = $"{GetCoinGeckoBaseUrl()}/simple/price?ids={Uri.EscapeDataString(idsCsv)}&vs_currencies={Uri.EscapeDataString(vsCurr)}&include_last_updated_at=true";
            using var req = CreateCoinGeckoRequest(url);
            using var resp = await SendWithQuotaHandlingAsync("coingecko", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return result;

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            foreach (var prop in doc.RootElement.EnumerateObject())
            {
                if (prop.Value.ValueKind != JsonValueKind.Object) continue;
                if (!prop.Value.TryGetProperty(vsCurr, out var priceEl) || priceEl.ValueKind != JsonValueKind.Number)
                    continue;

                var price = priceEl.GetDecimal();
                var updatedAt = DateTime.UtcNow;
                if (prop.Value.TryGetProperty("last_updated_at", out var tsEl) && tsEl.ValueKind == JsonValueKind.Number)
                {
                    updatedAt = DateTimeOffset.FromUnixTimeSeconds(tsEl.GetInt64()).UtcDateTime;
                }

                result[prop.Name] = new MarketQuoteDto
                {
                    Symbol = prop.Name.ToUpperInvariant(),
                    Market = "CRYPTO",
                    Currency = currency.ToUpperInvariant(),
                    Price = price,
                    PriceStatus = "live",
                    PriceSource = "coingecko",
                    PriceUpdatedAt = updatedAt,
                    HistoricalSupported = true,
                    Note = "Data provided by CoinGecko."
                };
            }
            return result;
        }

        private async Task<MarketQuoteDto?> FetchBinanceQuoteAsync(
            string symbol,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            if (symbol == "USDT") return null;
            if (!await TryAcquireQuotaSlotAsync("binance", isPortfolioPriority, ct)) return null;

            var pair = $"{symbol}USDT";
            using var req = new HttpRequestMessage(HttpMethod.Get, $"https://api.binance.com/api/v3/ticker/24hr?symbol={Uri.EscapeDataString(pair)}");
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            using var resp = await SendWithQuotaHandlingAsync("binance", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return null;

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            if (!doc.RootElement.TryGetProperty("lastPrice", out var priceEl) ||
                !decimal.TryParse(priceEl.GetString(), NumberStyles.Any, CultureInfo.InvariantCulture, out var price))
            {
                return null;
            }

            var updatedAt = DateTime.UtcNow;
            if (doc.RootElement.TryGetProperty("closeTime", out var ctEl) && ctEl.ValueKind == JsonValueKind.Number)
            {
                updatedAt = DateTimeOffset.FromUnixTimeMilliseconds(ctEl.GetInt64()).UtcDateTime;
            }

            return new MarketQuoteDto
            {
                Symbol = symbol,
                Market = "CRYPTO",
                Currency = "USDT",
                Price = price,
                PriceStatus = "live",
                PriceSource = "binance_spot",
                PriceUpdatedAt = updatedAt,
                HistoricalSupported = true,
                Note = "Binance spot USDT pair."
            };
        }

        private async Task<HistoryFetchResult> FetchCoinGeckoHistoryAsync(
            string coinId,
            string currency,
            int days,
            CancellationToken ct)
        {
            var list = new List<MarketPricePointDto>();
            if (string.IsNullOrWhiteSpace(coinId) || !await TryAcquireQuotaSlotAsync("coingecko", isPortfolioPriority: true, ct))
                return new HistoryFetchResult(false, list);

            var vsCurr = currency.Trim().ToLowerInvariant();
            using var req = CreateCoinGeckoRequest($"{GetCoinGeckoBaseUrl()}/coins/{Uri.EscapeDataString(coinId)}/market_chart?vs_currency={Uri.EscapeDataString(vsCurr)}&days={days}");
            using var resp = await SendWithQuotaHandlingAsync("coingecko", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return new HistoryFetchResult(false, list);

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            if (doc.RootElement.TryGetProperty("prices", out var pricesEl) && pricesEl.ValueKind == JsonValueKind.Array)
            {
                foreach (var pt in pricesEl.EnumerateArray())
                {
                    if (pt.ValueKind == JsonValueKind.Array && pt.GetArrayLength() >= 2)
                    {
                        var ms = pt[0].GetInt64();
                        var price = pt[1].GetDecimal();
                        if (price > 0)
                        {
                            list.Add(new MarketPricePointDto
                            {
                                Timestamp = DateTimeOffset.FromUnixTimeMilliseconds(ms).UtcDateTime,
                                Price = price,
                                Source = "coingecko"
                            });
                        }
                    }
                }
            }
            return new HistoryFetchResult(true, list);
        }

        private async Task<HistoryFetchResult> FetchBinanceHistoryAsync(
            string symbol,
            int days,
            DateTime? startDate,
            DateTime? endDate,
            CancellationToken ct)
        {
            var list = new List<MarketPricePointDto>();
            if (symbol == "USDT" || !await TryAcquireQuotaSlotAsync("binance", isPortfolioPriority: true, ct))
                return new HistoryFetchResult(false, list);

            var pair = $"{symbol}USDT";
            var limit = Math.Clamp(days + 2, 1, 1000);
            var url = $"https://api.binance.com/api/v3/klines?symbol={Uri.EscapeDataString(pair)}&interval=1d&limit={limit}";
            if (startDate.HasValue)
            {
                var startMs = new DateTimeOffset(startDate.Value.Date, TimeSpan.Zero).ToUnixTimeMilliseconds();
                url += $"&startTime={startMs}";
            }
            if (endDate.HasValue)
            {
                var endMs = new DateTimeOffset(endDate.Value.Date.AddDays(1).AddTicks(-1), TimeSpan.Zero).ToUnixTimeMilliseconds();
                url += $"&endTime={endMs}";
            }

            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            using var resp = await SendWithQuotaHandlingAsync("binance", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return new HistoryFetchResult(false, list);

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            if (doc.RootElement.ValueKind != JsonValueKind.Array) return new HistoryFetchResult(false, list);

            foreach (var k in doc.RootElement.EnumerateArray())
            {
                if (k.ValueKind == JsonValueKind.Array && k.GetArrayLength() >= 5)
                {
                    var openMs = k[0].GetInt64();
                    if (decimal.TryParse(k[4].GetString(), NumberStyles.Any, CultureInfo.InvariantCulture, out var close) && close > 0)
                    {
                        list.Add(new MarketPricePointDto
                        {
                            Timestamp = DateTimeOffset.FromUnixTimeMilliseconds(openMs).UtcDateTime,
                            Price = close,
                            Source = "binance_spot"
                        });
                    }
                }
            }
            return new HistoryFetchResult(true, list);
        }

        private async Task<MarketQuoteDto?> FetchTwelveDataQuoteAsync(
            string symbol,
            string market,
            string targetCurrency,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            var apiKey = _configuration["MarketData:TwelveDataApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey) || !await TryAcquireQuotaSlotAsync("twelvedata", isPortfolioPriority, ct))
                return null;

            var url = $"https://api.twelvedata.com/quote?symbol={Uri.EscapeDataString(symbol)}&apikey={Uri.EscapeDataString(apiKey)}";
            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            using var resp = await SendWithQuotaHandlingAsync("twelvedata", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return null;

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            var root = doc.RootElement;
            if (root.TryGetProperty("status", out var stEl) && stEl.GetString() == "error") return null;

            if (!root.TryGetProperty("close", out var closeEl) ||
                !decimal.TryParse(closeEl.GetString(), NumberStyles.Any, CultureInfo.InvariantCulture, out var price) ||
                price <= 0)
            {
                return null;
            }

            var rawCurr = root.TryGetProperty("currency", out var cEl) ? (cEl.GetString() ?? targetCurrency) : targetCurrency;
            price = NormalizeCurrencyUnit(price, rawCurr, targetCurrency, out var normalizedCurrency);

            var updatedAt = DateTime.UtcNow;
            if (root.TryGetProperty("timestamp", out var tsEl) && tsEl.ValueKind == JsonValueKind.Number)
            {
                updatedAt = DateTimeOffset.FromUnixTimeSeconds(tsEl.GetInt64()).UtcDateTime;
            }
            else if (root.TryGetProperty("datetime", out var dtEl) && DateTime.TryParse(dtEl.GetString(), CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var dtParsed))
            {
                updatedAt = dtParsed.ToUniversalTime();
            }

            var isOpen = root.TryGetProperty("is_market_open", out var openEl) && openEl.ValueKind == JsonValueKind.True;
            return new MarketQuoteDto
            {
                Symbol = symbol,
                Market = market,
                Currency = normalizedCurrency,
                Price = price,
                PriceStatus = isOpen ? "live" : "last_close",
                PriceSource = "twelvedata",
                PriceUpdatedAt = updatedAt,
                HistoricalSupported = true,
                Note = isOpen ? "Twelve Data market quote." : "Twelve Data last close."
            };
        }

        private async Task<HistoryFetchResult> FetchTwelveDataHistoryAsync(
            string symbol,
            int days,
            DateTime? startDate,
            DateTime? endDate,
            CancellationToken ct)
        {
            var list = new List<MarketPricePointDto>();
            var apiKey = _configuration["MarketData:TwelveDataApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey) || !await TryAcquireQuotaSlotAsync("twelvedata", isPortfolioPriority: true, ct))
                return new HistoryFetchResult(false, list);

            var url = $"https://api.twelvedata.com/time_series?symbol={Uri.EscapeDataString(symbol)}&interval=1day&outputsize={Math.Clamp(days + 5, 1, 5000)}&apikey={Uri.EscapeDataString(apiKey)}";
            if (startDate.HasValue)
            {
                url += $"&start_date={startDate.Value:yyyy-MM-dd}";
            }
            if (endDate.HasValue)
            {
                url += $"&end_date={endDate.Value:yyyy-MM-dd}";
            }

            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            using var resp = await SendWithQuotaHandlingAsync("twelvedata", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return new HistoryFetchResult(false, list);

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            if (doc.RootElement.TryGetProperty("status", out var stEl) && stEl.GetString() == "error")
            {
                var msg = doc.RootElement.TryGetProperty("message", out var mEl) ? (mEl.GetString() ?? "") : "";
                if (msg.Contains("No data is available", StringComparison.OrdinalIgnoreCase))
                    return new HistoryFetchResult(true, list);
                return new HistoryFetchResult(false, list);
            }
            if (!doc.RootElement.TryGetProperty("values", out var valuesEl) || valuesEl.ValueKind != JsonValueKind.Array)
                return new HistoryFetchResult(true, list);

            foreach (var v in valuesEl.EnumerateArray())
            {
                if (v.TryGetProperty("datetime", out var dtEl) &&
                    v.TryGetProperty("close", out var clEl) &&
                    DateTime.TryParse(dtEl.GetString(), CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var dt) &&
                    decimal.TryParse(clEl.GetString(), NumberStyles.Any, CultureInfo.InvariantCulture, out var close) &&
                    close > 0)
                {
                    list.Add(new MarketPricePointDto
                    {
                        Timestamp = DateTime.SpecifyKind(dt.Date, DateTimeKind.Utc),
                        Price = close,
                        Source = "twelvedata"
                    });
                }
            }

            return new HistoryFetchResult(true, list.OrderBy(p => p.Timestamp).ToList());
        }

        private async Task<MarketQuoteDto?> FetchSahmkQuoteAsync(
            string symbol,
            string market,
            string targetCurrency,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            var apiKey = _configuration["MarketData:SahmkApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey) || !await TryAcquireQuotaSlotAsync("sahmk", isPortfolioPriority, ct))
                return null;

            using var req = new HttpRequestMessage(HttpMethod.Get, $"https://api.sahmk.sa/api/v1/quote/{Uri.EscapeDataString(symbol)}/");
            req.Headers.TryAddWithoutValidation("X-API-Key", apiKey);
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");

            using var resp = await SendWithQuotaHandlingAsync("sahmk", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return null;

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            var root = doc.RootElement;
            if (!root.TryGetProperty("price", out var priceEl) || priceEl.ValueKind != JsonValueKind.Number)
                return null;

            var price = priceEl.GetDecimal();
            if (price <= 0) return null;

            DateTime? updatedAt = null;
            if (root.TryGetProperty("updated_at", out var uaEl) &&
                uaEl.ValueKind == JsonValueKind.String &&
                DateTime.TryParse(uaEl.GetString(), CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal, out var parsedTs))
            {
                updatedAt = parsedTs;
            }

            var isDelayed = !root.TryGetProperty("is_delayed", out var delEl) || delEl.ValueKind != JsonValueKind.False;

            return new MarketQuoteDto
            {
                Symbol = symbol,
                Market = market,
                Currency = string.IsNullOrWhiteSpace(targetCurrency) ? "SAR" : targetCurrency,
                Price = price,
                PriceStatus = isDelayed ? "delayed" : "live",
                PriceSource = "sahmk",
                PriceUpdatedAt = updatedAt,
                HistoricalSupported = false,
                Note = isDelayed ? "SAHMK Tadawul delayed quote." : "SAHMK Tadawul live quote."
            };
        }

        private async Task<MarketQuoteDto?> FetchTradingViewEgxQuoteAsync(
            string symbol,
            string targetCurrency,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            var batch = await GetBatchTradingViewEgxQuotesAsync(new[] { symbol }, ct, isPortfolioPriority);
            return batch.TryGetValue(symbol, out var q) ? q : null;
        }

        private async Task<Dictionary<string, MarketQuoteDto>> GetBatchTradingViewEgxQuotesAsync(
            IEnumerable<string> symbols,
            CancellationToken ct,
            bool isPortfolioPriority = false)
        {
            var result = new Dictionary<string, MarketQuoteDto>(StringComparer.OrdinalIgnoreCase);
            var cleanSymbols = symbols
                .Where(s => !string.IsNullOrWhiteSpace(s))
                .Select(s => s.Trim().ToUpperInvariant())
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToList();
            if (cleanSymbols.Count == 0) return result;

            try
            {
                if (!await TryAcquireQuotaSlotAsync("tradingview", isPortfolioPriority, ct))
                    return result;

                var payload = JsonSerializer.Serialize(new
                {
                    symbols = new
                    {
                        tickers = cleanSymbols.Select(s => $"EGX:{s}").ToArray()
                    },
                    columns = new[] { "name", "close", "currency" }
                });

                using var req = new HttpRequestMessage(HttpMethod.Post, "https://scanner.tradingview.com/egypt/scan")
                {
                    Content = new StringContent(payload, System.Text.Encoding.UTF8, "application/json")
                };
                req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
                using var resp = await SendWithQuotaHandlingAsync("tradingview", req, ct);
                if (!resp.IsSuccessStatusCode) return result;

                await using var stream = await resp.Content.ReadAsStreamAsync(ct);
                using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: ct);
                if (!doc.RootElement.TryGetProperty("data", out var dataArr) ||
                    dataArr.ValueKind != JsonValueKind.Array)
                {
                    return result;
                }

                var now = DateTime.UtcNow;
                foreach (var row in dataArr.EnumerateArray())
                {
                    if (!row.TryGetProperty("d", out var cols) ||
                        cols.ValueKind != JsonValueKind.Array ||
                        cols.GetArrayLength() < 2)
                    {
                        continue;
                    }

                    var sym = cols[0].GetString()?.Trim().ToUpperInvariant();
                    if (string.IsNullOrEmpty(sym)) continue;
                    if (cols[1].ValueKind != JsonValueKind.Number || !cols[1].TryGetDecimal(out var price) || price <= 0) continue;
                    var curr = cols.GetArrayLength() > 2 && cols[2].ValueKind == JsonValueKind.String
                        ? (cols[2].GetString()?.Trim().ToUpperInvariant() ?? "EGP")
                        : "EGP";

                    var quote = new MarketQuoteDto
                    {
                        Symbol = sym,
                        Market = "EGX",
                        Currency = curr,
                        Price = price,
                        PriceStatus = "delayed",
                        PriceSource = "tradingview",
                        PriceUpdatedAt = now,
                        HistoricalSupported = false,
                        Note = "EGX quote via TradingView."
                    };
                    result[sym] = quote;

                    var cacheKey = BuildCacheKey("tradingview", "EGX", sym, curr, "quote");
                    _quoteCache[cacheKey] = new CachedQuote(quote, now);
                    await PersistQuoteToDbAsync(cacheKey, "tradingview", "EGX", sym, null, quote, now, ct);
                }
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "TradingView EGX batch quote fetch failed.");
            }

            return result;
        }

        private async Task<MarketQuoteDto?> FetchEodhdEodQuoteAsync(
            string symbol,
            string exchange,
            string market,
            string targetCurrency,
            bool isPortfolioPriority,
            CancellationToken ct)
        {
            var hist = await FetchEodhdHistoryAsync(symbol, exchange, targetCurrency, days: 14, startDate: null, endDate: null, ct, isPortfolioPriority);
            if (!hist.Success || hist.Points.Count == 0) return null;

            var latest = hist.Points.OrderByDescending(p => p.Timestamp).First();
            return new MarketQuoteDto
            {
                Symbol = symbol,
                Market = market,
                Currency = targetCurrency,
                Price = latest.Price,
                PriceStatus = "last_close",
                PriceSource = "eodhd",
                PriceUpdatedAt = latest.Timestamp,
                HistoricalSupported = true,
                Note = "EODHD EOD close."
            };
        }

        private async Task<HistoryFetchResult> FetchEodhdHistoryAsync(
            string symbol,
            string exchange,
            string targetCurrency,
            int days,
            DateTime? startDate,
            DateTime? endDate,
            CancellationToken ct,
            bool isPortfolioPriority = true)
        {
            var list = new List<MarketPricePointDto>();
            var apiKey = _configuration["MarketData:EodhdApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey)) return new HistoryFetchResult(false, list);

            // For LSE, resolve exact symbol currency unit (GBX vs GBP) before fetching/converting
            string? resolvedRawCurrency = null;
            if (exchange == "LSE")
            {
                resolvedRawCurrency = await ResolveEodhdSymbolCurrencyAsync(symbol, exchange, apiKey, ct);
                if (string.IsNullOrWhiteSpace(resolvedRawCurrency))
                {
                    _logger.LogWarning("Skipping LSE EODHD quote/history for {Symbol}: unable to verify GBX vs GBP unit.", symbol);
                    return new HistoryFetchResult(false, list);
                }
            }

            if (!await TryAcquireQuotaSlotAsync("eodhd", isPortfolioPriority, ct))
                return new HistoryFetchResult(false, list);

            var fromDate = startDate?.Date ?? DateTime.UtcNow.Date.AddDays(-days);
            var ticker = $"{symbol}.{exchange}";
            var url = $"https://eodhd.com/api/eod/{Uri.EscapeDataString(ticker)}?api_token={Uri.EscapeDataString(apiKey)}&fmt=json&period=d&from={fromDate:yyyy-MM-dd}";
            if (endDate.HasValue)
            {
                url += $"&to={endDate.Value:yyyy-MM-dd}";
            }

            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            using var resp = await SendWithQuotaHandlingAsync("eodhd", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return new HistoryFetchResult(false, list);

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            if (doc.RootElement.ValueKind != JsonValueKind.Array) return new HistoryFetchResult(false, list);

            var rawCurrency = resolvedRawCurrency ?? targetCurrency;
            foreach (var row in doc.RootElement.EnumerateArray())
            {
                if (row.TryGetProperty("date", out var dateEl) &&
                    row.TryGetProperty("close", out var closeEl) &&
                    closeEl.ValueKind == JsonValueKind.Number &&
                    DateTime.TryParse(dateEl.GetString(), CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out var dt))
                {
                    var rawPrice = closeEl.GetDecimal();
                    if (rawPrice <= 0) continue;
                    var normalized = NormalizeCurrencyUnit(rawPrice, rawCurrency, targetCurrency, out _);
                    list.Add(new MarketPricePointDto
                    {
                        Timestamp = DateTime.SpecifyKind(dt.Date, DateTimeKind.Utc),
                        Price = normalized,
                        Source = "eodhd"
                    });
                }
            }
            return new HistoryFetchResult(true, list.OrderBy(p => p.Timestamp).ToList());
        }

        private async Task<string?> ResolveEodhdSymbolCurrencyAsync(
            string symbol,
            string exchange,
            string apiKey,
            CancellationToken ct)
        {
            var metaKey = $"eodhd:meta:{symbol.ToUpperInvariant()}:{exchange.ToUpperInvariant()}";
            if (_searchCache.TryGetValue(metaKey, out var memMeta) &&
                DateTime.UtcNow - memMeta.FetchedAtUtc <= SearchTtl &&
                memMeta.Items.Count > 0)
            {
                return memMeta.Items[0].Currency;
            }

            if (!await TryAcquireQuotaSlotAsync("eodhd", isPortfolioPriority: true, ct))
                return null;

            var url = $"https://eodhd.com/api/search/{Uri.EscapeDataString(symbol)}?api_token={Uri.EscapeDataString(apiKey)}&fmt=json&limit=10";
            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            using var resp = await SendWithQuotaHandlingAsync("eodhd", req, ct);
            if (resp == null || !resp.IsSuccessStatusCode) return null;

            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);
            if (doc.RootElement.ValueKind != JsonValueKind.Array) return null;

            foreach (var item in doc.RootElement.EnumerateArray())
            {
                var code = item.TryGetProperty("Code", out var cEl) ? cEl.GetString() : null;
                var exch = item.TryGetProperty("Exchange", out var eEl) ? eEl.GetString() : null;
                var curr = item.TryGetProperty("Currency", out var curEl) ? curEl.GetString() : null;
                if (string.Equals(code, symbol, StringComparison.OrdinalIgnoreCase) &&
                    string.Equals(exch, exchange, StringComparison.OrdinalIgnoreCase) &&
                    !string.IsNullOrWhiteSpace(curr))
                {
                    var normCurr = curr!.Trim().ToUpperInvariant();
                    _searchCache[metaKey] = new CachedSearch(new List<MarketAssetSearchItemDto>
                    {
                        new() { Symbol = symbol, Market = exchange, Currency = normCurr }
                    }, DateTime.UtcNow);
                    return normCurr;
                }
            }
            return null;
        }

        // =====================================================================
        // SEARCH APPENDERS
        // =====================================================================

        private async Task AppendCoinGeckoSearchAsync(
            string query,
            string normCurrency,
            List<MarketAssetSearchItemDto> results,
            CancellationToken ct)
        {
            if (!await TryAcquireQuotaSlotAsync("coingecko", isPortfolioPriority: false, ct)) return;
            try
            {
                using var req = CreateCoinGeckoRequest($"{GetCoinGeckoBaseUrl()}/search?query={Uri.EscapeDataString(query)}");
                using var resp = await SendWithQuotaHandlingAsync("coingecko", req, ct);
                if (resp == null || !resp.IsSuccessStatusCode) return;

                var json = await resp.Content.ReadAsStringAsync(ct);
                using var doc = JsonDocument.Parse(json);
                if (!doc.RootElement.TryGetProperty("coins", out var coins) || coins.ValueKind != JsonValueKind.Array)
                    return;

                var extraCoins = new List<(string Id, string Symbol, string Name, string? Thumb)>();
                foreach (var c in coins.EnumerateArray().Take(6))
                {
                    var id = c.TryGetProperty("id", out var idEl) ? idEl.GetString() : null;
                    var sym = c.TryGetProperty("symbol", out var symEl) ? symEl.GetString()?.ToUpperInvariant() : null;
                    var name = c.TryGetProperty("name", out var nameEl) ? nameEl.GetString() : null;
                    var thumb = c.TryGetProperty("thumb", out var thEl) ? thEl.GetString() : null;
                    if (!string.IsNullOrWhiteSpace(id) && !string.IsNullOrWhiteSpace(sym) && !string.IsNullOrWhiteSpace(name))
                    {
                        if (!results.Any(r => string.Equals(r.ExternalId, id, StringComparison.OrdinalIgnoreCase)))
                        {
                            extraCoins.Add((id!, sym!, name!, thumb));
                        }
                    }
                }

                if (extraCoins.Count > 0 && normCurrency != "USDT")
                {
                    var prices = await FetchCoinGeckoSimplePricesAsync(string.Join(",", extraCoins.Select(x => x.Id)), normCurrency, isPortfolioPriority: false, ct);
                    foreach (var ec in extraCoins)
                    {
                        prices.TryGetValue(ec.Id, out var q);
                        results.Add(new MarketAssetSearchItemDto
                        {
                            Symbol = ec.Symbol,
                            Name = ec.Name,
                            ExternalId = ec.Id,
                            AssetClass = "crypto",
                            Market = "CRYPTO",
                            Currency = normCurrency,
                            Price = q?.Price,
                            PriceStatus = q?.PriceStatus ?? "unavailable",
                            PriceSource = q?.PriceSource,
                            PriceUpdatedAt = q?.PriceUpdatedAt,
                            Note = q?.Note,
                            LogoUrl = !string.IsNullOrWhiteSpace(ec.Thumb) && ec.Thumb!.StartsWith("http", StringComparison.OrdinalIgnoreCase)
                                ? ec.Thumb
                                : null
                        });
                    }
                }
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "CoinGecko search failed for {Query}", query);
            }
        }

        private async Task AppendTwelveDataSearchAsync(
            string query,
            List<MarketAssetSearchItemDto> results,
            CancellationToken ct)
        {
            var apiKey = _configuration["MarketData:TwelveDataApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey) || !await TryAcquireQuotaSlotAsync("twelvedata", isPortfolioPriority: false, ct))
                return;

            try
            {
                var url = $"https://api.twelvedata.com/symbol_search?symbol={Uri.EscapeDataString(query)}&outputsize=8&apikey={Uri.EscapeDataString(apiKey)}";
                using var req = new HttpRequestMessage(HttpMethod.Get, url);
                req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
                using var resp = await SendWithQuotaHandlingAsync("twelvedata", req, ct);
                if (resp == null || !resp.IsSuccessStatusCode) return;

                var json = await resp.Content.ReadAsStringAsync(ct);
                using var doc = JsonDocument.Parse(json);
                if (!doc.RootElement.TryGetProperty("data", out var dataEl) || dataEl.ValueKind != JsonValueKind.Array)
                    return;

                foreach (var item in dataEl.EnumerateArray())
                {
                    var country = item.TryGetProperty("country", out var coEl) ? coEl.GetString() : null;
                    if (!string.Equals(country, "United States", StringComparison.OrdinalIgnoreCase))
                        continue; // Twelve Data Basic covers US equities/ETFs cleanly

                    var sym = item.TryGetProperty("symbol", out var sEl) ? sEl.GetString()?.ToUpperInvariant() : null;
                    var name = item.TryGetProperty("instrument_name", out var nEl) ? nEl.GetString() : null;
                    var type = item.TryGetProperty("instrument_type", out var tEl) ? tEl.GetString() : null;
                    var curr = item.TryGetProperty("currency", out var cEl) ? (cEl.GetString()?.ToUpperInvariant() ?? "USD") : "USD";
                    if (string.IsNullOrWhiteSpace(sym) || string.IsNullOrWhiteSpace(name)) continue;

                    if (results.Any(r => r.Symbol.Equals(sym, StringComparison.OrdinalIgnoreCase) && r.Market == "US"))
                        continue;

                    results.Add(new MarketAssetSearchItemDto
                    {
                        Symbol = sym!,
                        Name = name!,
                        AssetClass = (type ?? "").Contains("ETF", StringComparison.OrdinalIgnoreCase) ? "etf" : "stock",
                        Market = "US",
                        Currency = curr,
                        PriceStatus = "unavailable",
                        PriceSource = "twelvedata",
                        Note = "US market (Twelve Data).",
                        LogoUrl = ResolveKnownLogoUrl(sym!, "US", null)
                    });
                }
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Twelve Data search failed for {Query}", query);
            }
        }

        private async Task AppendSahmkExactLookupAsync(
            string query,
            List<MarketAssetSearchItemDto> results,
            CancellationToken ct)
        {
            if (query.Length != 4 || !query.All(char.IsDigit)) return;
            if (results.Any(r => r.Symbol.Equals(query, StringComparison.OrdinalIgnoreCase) && r.Market == "TADAWUL"))
                return;

            var quote = await FetchSahmkQuoteAsync(query, "TADAWUL", "SAR", isPortfolioPriority: false, ct);
            if (quote != null && quote.Price.HasValue)
            {
                results.Add(new MarketAssetSearchItemDto
                {
                    Symbol = query,
                    Name = $"{query} (Tadawul)",
                    AssetClass = "stock",
                    Market = "TADAWUL",
                    Currency = "SAR",
                    Price = quote.Price,
                    PriceStatus = quote.PriceStatus,
                    PriceSource = quote.PriceSource,
                    PriceUpdatedAt = quote.PriceUpdatedAt,
                    Note = quote.Note
                });
            }
        }

        private async Task AppendEodhdSearchAsync(
            string query,
            List<MarketAssetSearchItemDto> results,
            CancellationToken ct)
        {
            var apiKey = _configuration["MarketData:EodhdApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey) || !await TryAcquireQuotaSlotAsync("eodhd", isPortfolioPriority: false, ct))
                return;

            try
            {
                var url = $"https://eodhd.com/api/search/{Uri.EscapeDataString(query)}?api_token={Uri.EscapeDataString(apiKey)}&fmt=json&limit=5";
                using var req = new HttpRequestMessage(HttpMethod.Get, url);
                req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
                using var resp = await SendWithQuotaHandlingAsync("eodhd", req, ct);
                if (resp == null || !resp.IsSuccessStatusCode) return;

                var json = await resp.Content.ReadAsStringAsync(ct);
                using var doc = JsonDocument.Parse(json);
                if (doc.RootElement.ValueKind != JsonValueKind.Array) return;

                foreach (var item in doc.RootElement.EnumerateArray())
                {
                    var code = item.TryGetProperty("Code", out var cEl) ? cEl.GetString()?.ToUpperInvariant() : null;
                    var exch = item.TryGetProperty("Exchange", out var eEl) ? eEl.GetString()?.ToUpperInvariant() : null;
                    var name = item.TryGetProperty("Name", out var nEl) ? nEl.GetString() : null;
                    var curr = item.TryGetProperty("Currency", out var curEl) ? (curEl.GetString()?.ToUpperInvariant() ?? "USD") : "USD";
                    if (string.IsNullOrWhiteSpace(code) || string.IsNullOrWhiteSpace(exch) || string.IsNullOrWhiteSpace(name))
                        continue;

                    if (exch != "EGX" && exch != "LSE" && exch != "XETRA" && exch != "PA" && exch != "TO")
                        continue;

                    if (curr == "GBX") curr = "GBP";
                    var market = exch == "XETRA" ? "XETR" : exch;
                    if (results.Any(r => r.Symbol.Equals(code, StringComparison.OrdinalIgnoreCase) && r.Market.Equals(market, StringComparison.OrdinalIgnoreCase)))
                        continue;

                    results.Add(new MarketAssetSearchItemDto
                    {
                        Symbol = code!,
                        Name = name!,
                        AssetClass = "stock",
                        Market = market!,
                        Currency = curr,
                        PriceStatus = "unavailable",
                        PriceSource = "eodhd",
                        Note = $"Global EOD ({market})."
                    });
                }
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "EODHD search failed for {Query}", query);
            }
        }

        // =====================================================================
        // QUOTA, SINGLE-FLIGHT, DB PERSISTENCE & HELPERS
        // =====================================================================

        private async Task<HttpResponseMessage?> SendWithQuotaHandlingAsync(
            string provider,
            HttpRequestMessage req,
            CancellationToken ct)
        {
            var resp = await _httpClient.SendAsync(req, ct);
            if (resp.StatusCode == (HttpStatusCode)429)
            {
                var retryAfter = ParseRetryAfter(resp) ?? TimeSpan.FromSeconds(60);
                await SetRetryAfterAsync(provider, DateTime.UtcNow.Add(retryAfter), ct);
                _logger.LogWarning("Provider {Provider} returned 429; pausing requests for {Seconds}s", provider, retryAfter.TotalSeconds);
            }
            return resp;
        }

        private static TimeSpan? ParseRetryAfter(HttpResponseMessage resp)
        {
            if (resp.Headers.RetryAfter == null) return null;
            if (resp.Headers.RetryAfter.Delta.HasValue && resp.Headers.RetryAfter.Delta.Value > TimeSpan.Zero)
                return resp.Headers.RetryAfter.Delta.Value;
            if (resp.Headers.RetryAfter.Date.HasValue)
            {
                var delta = resp.Headers.RetryAfter.Date.Value.UtcDateTime - DateTime.UtcNow;
                return delta > TimeSpan.Zero ? delta : TimeSpan.FromSeconds(30);
            }
            return null;
        }

        private async Task SetRetryAfterAsync(string provider, DateTime untilUtc, CancellationToken ct)
        {
            await _quotaLock.WaitAsync(ct);
            try
            {
                var state = await GetOrLoadQuotaStateAsync(provider, ct);
                state.RetryAfterUntilUtc = untilUtc;
                await PersistQuotaStateAsync(provider, state, ct);
            }
            finally
            {
                _quotaLock.Release();
            }
        }

        private async Task<bool> TryAcquireQuotaSlotAsync(string provider, bool isPortfolioPriority, CancellationToken ct)
        {
            if (!Policies.TryGetValue(provider, out var policy)) return true;

            await _quotaLock.WaitAsync(ct);
            try
            {
                var now = DateTime.UtcNow;
                var state = await GetOrLoadQuotaStateAsync(provider, ct);

                if (state.RetryAfterUntilUtc.HasValue && now < state.RetryAfterUntilUtc.Value)
                {
                    return false;
                }

                if (state.WindowDateUtc.Date != now.Date)
                {
                    state.WindowDateUtc = now.Date;
                    state.DayUsed = 0;
                }

                var month = now.ToString("yyyy-MM", CultureInfo.InvariantCulture);
                if (!string.Equals(state.MonthBucket, month, StringComparison.Ordinal))
                {
                    state.MonthBucket = month;
                    state.MonthUsed = 0;
                }

                if (now - state.MinuteWindowStartUtc >= TimeSpan.FromMinutes(1))
                {
                    state.MinuteWindowStartUtc = now;
                    state.MinuteUsed = 0;
                }

                var effectiveDailyLimit = isPortfolioPriority
                    ? policy.MaxPerDay
                    : Math.Max(1, policy.MaxPerDay - policy.ReservedHeadroomDay);

                if (state.MinuteUsed >= policy.MaxPerMinute ||
                    state.DayUsed >= effectiveDailyLimit ||
                    state.MonthUsed >= policy.MaxPerMonth)
                {
                    return false;
                }

                state.MinuteUsed++;
                state.DayUsed++;
                state.MonthUsed++;
                await PersistQuotaStateAsync(provider, state, ct);
                return true;
            }
            finally
            {
                _quotaLock.Release();
            }
        }

        private async Task<RuntimeQuotaState> GetOrLoadQuotaStateAsync(string provider, CancellationToken ct)
        {
            var state = _quotaStates.GetOrAdd(provider, _ => new RuntimeQuotaState());
            if (state.LoadedFromDb || _scopeFactory == null)
            {
                state.LoadedFromDb = true;
                return state;
            }

            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketProviderQuotaState>>();
                if (repo != null)
                {
                    var dbState = await repo.GetAsync(q => q.Provider == provider, isTracking: false, cancellationToken: ct);
                    if (dbState != null)
                    {
                        state.WindowDateUtc = dbState.WindowDateUtc;
                        state.DayUsed = dbState.DayUsed;
                        state.MonthBucket = dbState.MonthBucket;
                        state.MonthUsed = dbState.MonthUsed;
                        state.MinuteWindowStartUtc = dbState.MinuteWindowStartUtc;
                        state.MinuteUsed = dbState.MinuteUsed;
                        state.RetryAfterUntilUtc = dbState.RetryAfterUntilUtc;
                    }
                }
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "Quota DB load skipped for {Provider}", provider);
            }

            state.LoadedFromDb = true;
            return state;
        }

        private async Task PersistQuotaStateAsync(string provider, RuntimeQuotaState state, CancellationToken ct)
        {
            if (_scopeFactory == null) return;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketProviderQuotaState>>();
                if (repo == null) return;

                var entity = await repo.GetAsync(q => q.Provider == provider, isTracking: true, cancellationToken: ct);
                if (entity == null)
                {
                    await repo.CreateAsync(new MarketProviderQuotaState
                    {
                        Provider = provider,
                        WindowDateUtc = state.WindowDateUtc,
                        DayUsed = state.DayUsed,
                        MonthBucket = state.MonthBucket,
                        MonthUsed = state.MonthUsed,
                        MinuteWindowStartUtc = state.MinuteWindowStartUtc,
                        MinuteUsed = state.MinuteUsed,
                        RetryAfterUntilUtc = state.RetryAfterUntilUtc,
                        UpdatedAtUtc = DateTime.UtcNow
                    }, ct);
                }
                else
                {
                    entity.WindowDateUtc = state.WindowDateUtc;
                    entity.DayUsed = state.DayUsed;
                    entity.MonthBucket = state.MonthBucket;
                    entity.MonthUsed = state.MonthUsed;
                    entity.MinuteWindowStartUtc = state.MinuteWindowStartUtc;
                    entity.MinuteUsed = state.MinuteUsed;
                    entity.RetryAfterUntilUtc = state.RetryAfterUntilUtc;
                    entity.UpdatedAtUtc = DateTime.UtcNow;
                    await repo.UpdateAsync(entity, ct);
                }
                await repo.SaveAsync(ct);
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "Quota DB persist failed for {Provider}", provider);
            }
        }

        private async Task<T> RunSingleFlightAsync<T>(
            ConcurrentDictionary<string, Lazy<Task<T>>> map,
            string key,
            Func<Task<T>> factory)
        {
            var lazy = map.GetOrAdd(key, _ => new Lazy<Task<T>>(factory, LazyThreadSafetyMode.ExecutionAndPublication));
            try
            {
                return await lazy.Value;
            }
            finally
            {
                map.TryRemove(new KeyValuePair<string, Lazy<Task<T>>>(key, lazy));
            }
        }

        private async Task<MarketQuoteCache?> TryReadQuoteFromDbAsync(string cacheKey, CancellationToken ct)
        {
            if (_scopeFactory == null) return null;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketQuoteCache>>();
                if (repo == null) return null;
                return await repo.GetAsync(q => q.CacheKey == cacheKey, isTracking: false, cancellationToken: ct);
            }
            catch
            {
                return null;
            }
        }

        private async Task<MarketQuoteDto?> TryReadAnyFreshOrCachedQuoteAsync(
            string symbol,
            string market,
            string currency,
            string? externalId,
            CancellationToken ct)
        {
            var normMarket = NormalizeMarket(market);
            var provider = ResolvePrimaryQuoteProvider(normMarket, currency);
            var key = BuildCacheKey(provider, normMarket, symbol, currency, "quote");
            if (_quoteCache.TryGetValue(key, out var mem))
            {
                var stale = DateTime.UtcNow - mem.FetchedAtUtc > ResolveQuoteTtl(provider, normMarket);
                return stale ? ToCachedQuote(mem.Quote) : mem.Quote;
            }

            var db = await TryReadQuoteFromDbAsync(key, ct);
            if (db == null) return null;
            var isStale = DateTime.UtcNow - db.FetchedAtUtc > ResolveQuoteTtl(provider, normMarket);
            return MapDbQuote(db, isStale);
        }

        private async Task PersistQuoteToDbAsync(
            string cacheKey,
            string provider,
            string market,
            string symbol,
            string? externalId,
            MarketQuoteDto quote,
            DateTime fetchedAtUtc,
            CancellationToken ct)
        {
            if (_scopeFactory == null || !quote.Price.HasValue) return;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketQuoteCache>>();
                if (repo == null) return;

                var existing = await repo.GetAsync(q => q.CacheKey == cacheKey, isTracking: true, cancellationToken: ct);
                if (existing == null)
                {
                    await repo.CreateAsync(new MarketQuoteCache
                    {
                        CacheKey = cacheKey,
                        Provider = provider,
                        Market = market,
                        Symbol = symbol,
                        ExternalId = externalId,
                        Currency = quote.Currency,
                        Price = quote.Price.Value,
                        PriceStatus = quote.PriceStatus,
                        PriceSource = quote.PriceSource ?? provider,
                        PriceUpdatedAtUtc = quote.PriceUpdatedAt,
                        FetchedAtUtc = fetchedAtUtc,
                        HistoricalSupported = quote.HistoricalSupported,
                        Note = quote.Note
                    }, ct);
                }
                else
                {
                    existing.Price = quote.Price.Value;
                    existing.Currency = quote.Currency;
                    existing.PriceStatus = quote.PriceStatus;
                    existing.PriceSource = quote.PriceSource ?? provider;
                    existing.PriceUpdatedAtUtc = quote.PriceUpdatedAt;
                    existing.FetchedAtUtc = fetchedAtUtc;
                    existing.HistoricalSupported = quote.HistoricalSupported;
                    existing.Note = quote.Note;
                    await repo.UpdateAsync(existing, ct);
                }
                await repo.SaveAsync(ct);
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "Quote DB persist failed for {Key}", cacheKey);
            }
        }

        private async Task<List<MarketHistoryPointCache>> TryReadHistoryFromDbAsync(string seriesKey, CancellationToken ct)
        {
            if (_scopeFactory == null) return new List<MarketHistoryPointCache>();
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketHistoryPointCache>>();
                if (repo == null) return new List<MarketHistoryPointCache>();
                return await repo.GetAllAsync(
                    h => h.SeriesKey == seriesKey,
                    isTracking: false,
                    orderBy: q => q.OrderBy(h => h.TimestampUtc),
                    cancellationToken: ct);
            }
            catch
            {
                return new List<MarketHistoryPointCache>();
            }
        }

        private async Task PersistHistoryPointsToDbAsync(
            string seriesKey,
            string provider,
            string market,
            string symbol,
            string currency,
            List<MarketPricePointDto> points,
            CancellationToken ct)
        {
            if (_scopeFactory == null || points.Count == 0) return;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketHistoryPointCache>>();
                if (repo == null) return;

                var existing = await repo.GetAllAsync(h => h.SeriesKey == seriesKey, isTracking: true, cancellationToken: ct);
                var byDate = existing.ToDictionary(e => e.PointDateUtc.Date);
                var now = DateTime.UtcNow;

                foreach (var pt in points)
                {
                    if (pt.Price <= 0) continue;
                    var d = pt.Timestamp.Date;
                    if (byDate.TryGetValue(d, out var row))
                    {
                        row.Price = pt.Price;
                        row.TimestampUtc = pt.Timestamp;
                        row.Source = pt.Source;
                        row.FetchedAtUtc = now;
                        await repo.UpdateAsync(row, ct);
                    }
                    else
                    {
                        var created = new MarketHistoryPointCache
                        {
                            SeriesKey = seriesKey,
                            Provider = provider,
                            Market = market,
                            Symbol = symbol,
                            Currency = currency,
                            PointDateUtc = d,
                            TimestampUtc = pt.Timestamp,
                            Price = pt.Price,
                            Source = pt.Source,
                            FetchedAtUtc = now
                        };
                        byDate[d] = created;
                        await repo.CreateAsync(created, ct);
                    }
                }
                await repo.SaveAsync(ct);
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "History DB persist failed for {SeriesKey}", seriesKey);
            }
        }

        private async Task<List<MarketAssetSearchItemDto>?> TryReadSearchCacheFromDbAsync(string cacheKey, TimeSpan ttl, CancellationToken ct)
        {
            if (_scopeFactory == null) return null;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketSearchCache>>();
                if (repo == null) return null;
                var row = await repo.GetAsync(s => s.CacheKey == cacheKey, isTracking: false, cancellationToken: ct);
                if (row == null || DateTime.UtcNow - row.FetchedAtUtc > ttl) return null;
                return JsonSerializer.Deserialize<List<MarketAssetSearchItemDto>>(row.PayloadJson);
            }
            catch
            {
                return null;
            }
        }

        private async Task PersistSearchCacheAsync(
            string cacheKey,
            string provider,
            List<MarketAssetSearchItemDto> items,
            CancellationToken ct)
        {
            if (_scopeFactory == null) return;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var repo = scope.ServiceProvider.GetService<IRepository<MarketSearchCache>>();
                if (repo == null) return;

                var json = JsonSerializer.Serialize(items);
                var now = DateTime.UtcNow;
                var existing = await repo.GetAsync(s => s.CacheKey == cacheKey, isTracking: true, cancellationToken: ct);
                if (existing == null)
                {
                    await repo.CreateAsync(new MarketSearchCache
                    {
                        CacheKey = cacheKey,
                        Provider = provider,
                        PayloadJson = json,
                        FetchedAtUtc = now
                    }, ct);
                }
                else
                {
                    existing.PayloadJson = json;
                    existing.FetchedAtUtc = now;
                    await repo.UpdateAsync(existing, ct);
                }
                await repo.SaveAsync(ct);
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "Search DB persist failed for {Key}", cacheKey);
            }
        }

        private static MarketQuoteCache? PickFreshestValidStaleQuote(
            MarketQuoteCache? primary,
            MarketQuoteCache? fallback,
            TimeSpan maxAge)
        {
            var now = DateTime.UtcNow;
            var candidates = new[] { primary, fallback }
                .Where(c => c != null &&
                            now - (c.PriceUpdatedAtUtc ?? c.FetchedAtUtc) <= maxAge)
                .OrderByDescending(c => c!.PriceUpdatedAtUtc ?? c.FetchedAtUtc)
                .ToList();
            return candidates.FirstOrDefault();
        }

        private static TimeSpan ResolveStaleMaxAge(string market)
            => market == "CRYPTO" ? CryptoStaleMaxAge : EquityStaleMaxAge;

        private static MarketQuoteDto MapDbQuote(MarketQuoteCache row, bool isStale) => new()
        {
            Symbol = row.Symbol,
            Market = row.Market,
            Currency = row.Currency,
            Price = row.Price,
            PriceStatus = isStale ? "cached" : row.PriceStatus,
            PriceSource = row.PriceSource,
            PriceUpdatedAt = row.PriceUpdatedAtUtc,
            HistoricalSupported = row.HistoricalSupported,
            Note = isStale
                ? (row.PriceUpdatedAtUtc.HasValue
                    ? $"Showing cached {row.PriceSource} price ({row.PriceUpdatedAtUtc.Value:yyyy-MM-dd HH:mm} UTC)."
                    : $"Showing cached {row.PriceSource} price (timestamp unavailable).")
                : row.Note
        };

        private static MarketQuoteDto ToCachedQuote(MarketQuoteDto q) => new()
        {
            Symbol = q.Symbol,
            Market = q.Market,
            Currency = q.Currency,
            Price = q.Price,
            PriceStatus = "cached",
            PriceSource = q.PriceSource,
            PriceUpdatedAt = q.PriceUpdatedAt,
            HistoricalSupported = q.HistoricalSupported,
            Note = q.Note
        };

        private static decimal NormalizeCurrencyUnit(decimal rawPrice, string rawCurrency, string targetCurrency, out string normalizedCurrency)
        {
            var rc = (rawCurrency ?? "").Trim();
            var tc = (targetCurrency ?? "USD").Trim().ToUpperInvariant();
            if ((rc == "GBX" || rc == "GBp") && tc == "GBP")
            {
                normalizedCurrency = "GBP";
                return Math.Round(rawPrice / 100m, 6, MidpointRounding.AwayFromZero);
            }
            normalizedCurrency = string.IsNullOrWhiteSpace(rc) ? tc : rc.ToUpperInvariant();
            return rawPrice;
        }

        private static string NormalizeMarket(string? market)
        {
            var m = (market ?? "OTHER").Trim().ToUpperInvariant();
            return m switch
            {
                "NASDAQ" or "NYSE" or "AMEX" or "BATS" => "US",
                "KSA" or "SAU" or "SAUDI" or "XSAU" => "TADAWUL",
                "XCAI" => "EGX",
                _ => m
            };
        }

        private static string ResolvePrimaryQuoteProvider(string market, string currency) => market switch
        {
            "CRYPTO" => currency == "USDT" ? "binance" : "coingecko",
            "US" => "twelvedata",
            "TADAWUL" => "sahmk",
            "EGX" => "tradingview",
            _ => "eodhd"
        };

        private static string ResolvePrimaryHistoryProvider(string market, string currency) => market switch
        {
            "CRYPTO" => currency == "USDT" ? "binance" : "coingecko",
            "US" => "twelvedata",
            "TADAWUL" or "OTHER" => "none",
            _ => "eodhd"
        };

        private async Task<Dictionary<string, decimal>> LoadExchangeRatesToEgpAsync(CancellationToken ct)
        {
            var map = new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase)
            {
                ["EGP"] = 1.0m
            };
            if (_scopeFactory == null) return map;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var currencyRepo = scope.ServiceProvider.GetService<IRepository<Currency>>();
                if (currencyRepo == null) return map;
                var all = await currencyRepo.GetAllAsync();
                foreach (var c in all)
                {
                    if (!string.IsNullOrWhiteSpace(c.Code) && c.ExchangeRateToEgp > 0)
                    {
                        map[c.Code.Trim().ToUpperInvariant()] = c.ExchangeRateToEgp;
                    }
                }
            }
            catch (Exception ex)
            {
                _logger.LogDebug(ex, "Failed to load exchange rates for search display conversion.");
            }
            return map;
        }

        private static (decimal? Price, string? Currency) ConvertForDisplay(
            decimal? price,
            string? fromCurrency,
            string targetCurrency,
            Dictionary<string, decimal> ratesToEgp)
        {
            if (!price.HasValue || string.IsNullOrWhiteSpace(fromCurrency))
                return (null, null);

            var from = fromCurrency.Trim().ToUpperInvariant();
            var to = targetCurrency.Trim().ToUpperInvariant();
            if (from == to)
                return (price.Value, to);

            if (ratesToEgp.TryGetValue(from, out var fromRate) &&
                ratesToEgp.TryGetValue(to, out var toRate) &&
                fromRate > 0 && toRate > 0)
            {
                var converted = Math.Round(price.Value * fromRate / toRate, 2);
                return (converted, to);
            }

            return (price.Value, from);
        }

        private static string MapMarketToEodhdExchange(string market) => market switch
        {
            "EGX" => "EGX",
            "LSE" => "LSE",
            "XETR" or "XETRA" => "XETRA",
            "PA" or "EURONEXT" => "PA",
            "TO" or "TSX" => "TO",
            "US" => "US",
            _ => string.Empty
        };

        private static TimeSpan ResolveQuoteTtl(string provider, string market)
        {
            if (provider == "binance") return BinanceQuoteTtl;
            if (market == "CRYPTO") return CryptoQuoteTtl;
            if (provider == "eodhd") return EquityHistoryTtl;
            if (provider == "tradingview") return EquityOffHoursQuoteTtl;

            var now = DateTime.UtcNow;
            if (market == "US")
            {
                var open = now.DayOfWeek is >= DayOfWeek.Monday and <= DayOfWeek.Friday &&
                           now.TimeOfDay >= TimeSpan.FromHours(14.5) &&
                           now.TimeOfDay <= TimeSpan.FromHours(21.0);
                return open ? EquityMarketHoursQuoteTtl : EquityOffHoursQuoteTtl;
            }
            if (market == "TADAWUL")
            {
                var open = now.DayOfWeek is >= DayOfWeek.Sunday and <= DayOfWeek.Thursday &&
                           now.TimeOfDay >= TimeSpan.FromHours(7.0) &&
                           now.TimeOfDay <= TimeSpan.FromHours(12.35);
                return open ? EquityMarketHoursQuoteTtl : EquityOffHoursQuoteTtl;
            }
            return EquityOffHoursQuoteTtl;
        }

        private static string? ResolveKnownLogoUrl(string symbol, string market, string? externalId)
        {
            var m = NormalizeMarket(market);
            var s = (symbol ?? "").Trim().ToUpperInvariant();
            if (m == "CRYPTO")
            {
                return (externalId ?? "").Trim().ToLowerInvariant() switch
                {
                    "bitcoin" => "https://assets.coingecko.com/coins/images/1/small/bitcoin.png",
                    "ethereum" => "https://assets.coingecko.com/coins/images/279/small/ethereum.png",
                    "tether" => "https://assets.coingecko.com/coins/images/325/small/Tether.png",
                    "solana" => "https://assets.coingecko.com/coins/images/4128/small/solana.png",
                    "binancecoin" => "https://assets.coingecko.com/coins/images/825/small/bnb-icon2_2x.png",
                    "ripple" => "https://assets.coingecko.com/coins/images/44/small/xrp-symbol-white-128.png",
                    _ => null
                };
            }
            if (m == "US" && !string.IsNullOrEmpty(s))
            {
                return $"https://financialmodelingprep.com/image-stock/{Uri.EscapeDataString(s)}.png";
            }
            if (m == "EGX")
            {
                return s switch
                {
                    "COMI" => "/images/banks/cib.png",
                    "FWRY" => "/images/banks/fawry.png",
                    "TMGH" => "https://s3-symbol-logo.tradingview.com/t-m-g--600.png",
                    "HRHO" => "https://s3-symbol-logo.tradingview.com/egyptian-financial-hermes-company--600.png",
                    "ETEL" => "https://s3-symbol-logo.tradingview.com/telecom-egypt--600.png",
                    "SWDY" => "https://s3-symbol-logo.tradingview.com/elswedy-electric--600.png",
                    "ABUK" => "https://s3-symbol-logo.tradingview.com/abou-kir-fertilizers--600.png",
                    "ORAS" => "https://s3-symbol-logo.tradingview.com/orascom-construction-plc--600.png",
                    "EAST" => "https://s3-symbol-logo.tradingview.com/eastern-company--600.png",
                    "EMFD" => "https://s3-symbol-logo.tradingview.com/emaar-misr-for-development--600.png",
                    _ => null
                };
            }
            if (m == "TADAWUL")
            {
                if (s == "1120") return "/images/banks/alrajhi.png";
                if (s == "1180") return "/images/banks/snb.png";
                if (s == "7010") return "/images/banks/stcpay.png";
                var domain = s switch
                {
                    "2222" => "aramco.com",
                    "2010" => "sabic.com",
                    _ => null
                };
                return domain != null ? $"https://www.google.com/s2/favicons?domain={domain}&sz=128" : null;
            }
            return null;
        }

        private static string? ResolveCryptoId(string symbol, string? externalId)
        {
            if (!string.IsNullOrWhiteSpace(externalId))
                return externalId.Trim().ToLowerInvariant();
            return KnownCatalog.FirstOrDefault(x =>
                x.Market == "CRYPTO" && x.Symbol.Equals(symbol, StringComparison.OrdinalIgnoreCase)).ExternalId;
        }

        private static string BuildCacheKey(string provider, string market, string idOrSym, string currency, string dataType)
            => $"{provider.ToLowerInvariant()}:{market.ToUpperInvariant()}:{idOrSym.ToUpperInvariant()}:{currency.ToUpperInvariant()}:{dataType.ToLowerInvariant()}";

        private string GetCoinGeckoBaseUrl()
        {
            var configured = _configuration["MarketData:CoinGeckoBaseUrl"];
            return string.IsNullOrWhiteSpace(configured)
                ? "https://api.coingecko.com/api/v3"
                : configured.TrimEnd('/');
        }

        private HttpRequestMessage CreateCoinGeckoRequest(string url)
        {
            var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("Accept", "application/json");
            req.Headers.TryAddWithoutValidation("User-Agent", "Mahfazti/1.0");
            var apiKey = _configuration["MarketData:CoinGeckoDemoApiKey"];
            if (!string.IsNullOrWhiteSpace(apiKey))
            {
                req.Headers.TryAddWithoutValidation("x-cg-demo-api-key", apiKey);
            }
            return req;
        }
    }
}
