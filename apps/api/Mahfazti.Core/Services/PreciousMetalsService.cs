using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.IO;
using System.Net.Http;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class PreciousMetalsService : IPreciousMetalsService
    {
        private readonly HttpClient _httpClient;
        private readonly ILogger<PreciousMetalsService> _logger;

        private const string GoldApiUrl = "https://api.gold-api.com/price/XAU";
        private const string SilverApiUrl = "https://api.gold-api.com/price/XAG";
        private const string ExchangeRatesUrl = "https://open.er-api.com/v6/latest/USD";
        private const decimal GramsPerTroyOunce = 31.1034768m;

        private static string? _customStorageFilePath;

        public static void SetCustomStorageFilePathForTesting(string? path)
        {
            _customStorageFilePath = path;
        }

        public static string StorageFilePath
        {
            get
            {
                if (!string.IsNullOrEmpty(_customStorageFilePath))
                {
                    return _customStorageFilePath;
                }

                // 1. Explicit path from environment variable (e.g. docker volume or deployment config)
                var explicitPath = Environment.GetEnvironmentVariable("PRECIOUS_METALS_CACHE_PATH");
                if (!string.IsNullOrWhiteSpace(explicitPath))
                {
                    return explicitPath.Trim();
                }

                // 2. Data directory from environment variable (e.g. /var/data/mahfazti)
                var dataDir = Environment.GetEnvironmentVariable("MAHFAZTI_DATA_DIR");
                if (!string.IsNullOrWhiteSpace(dataDir))
                {
                    return Path.Combine(dataDir.Trim(), "precious_metals_cache.json");
                }

                // 3. User / System Local Application Data directory (persistent across restarts and binary deployments)
                try
                {
                    var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
                    if (!string.IsNullOrWhiteSpace(appData))
                    {
                        var mahfaztiDir = Path.Combine(appData, "Mahfazti");
                        if (!Directory.Exists(mahfaztiDir))
                        {
                            Directory.CreateDirectory(mahfaztiDir);
                        }
                        return Path.Combine(mahfaztiDir, "precious_metals_cache.json");
                    }
                }
                catch
                {
                    // Fallback to AppContext.BaseDirectory if LocalApplicationData cannot be accessed
                }

                // 4. Default fallback: AppContext.BaseDirectory
                return Path.Combine(AppContext.BaseDirectory, "precious_metals_cache.json");
            }
        }

        // Cache state - no hardcoded prices before first fetch
        private static readonly SemaphoreSlim _lock = new(1, 1);
        private static DateTime _lastFetchTime = DateTime.MinValue;
        private static readonly TimeSpan CacheDuration = TimeSpan.FromMinutes(5);

        private static decimal? _cachedGoldOunceUsd;
        private static decimal? _cachedSilverOunceUsd;
        private static DateTime? _cachedGoldUpdatedAt;
        private static DateTime? _cachedSilverUpdatedAt;
        private static DateTime? _cachedRatesUpdatedAt;

        private static bool _isGoldLive;
        private static bool _isSilverLive;
        private static bool _isRatesLive;

        // Only identity rate USD=1.0 is initialized; all other currencies require genuine rates
        private static readonly ConcurrentDictionary<string, decimal> _cachedUsdRates = new(StringComparer.OrdinalIgnoreCase)
        {
            ["USD"] = 1.0m
        };

        // Persistent lookup of last genuine known price per gram per metal, karat, and currency
        private static readonly ConcurrentDictionary<string, decimal> _lastKnownPricesPerGram = new(StringComparer.OrdinalIgnoreCase);
        private static readonly ConcurrentDictionary<string, DateTime> _lastKnownPricesUpdatedAt = new(StringComparer.OrdinalIgnoreCase);

        public PreciousMetalsService(HttpClient httpClient, ILogger<PreciousMetalsService> logger)
        {
            _httpClient = httpClient;
            _logger = logger;
        }

        public void ResetCacheForTesting()
        {
            _cachedGoldOunceUsd = null;
            _cachedSilverOunceUsd = null;
            _cachedGoldUpdatedAt = null;
            _cachedSilverUpdatedAt = null;
            _cachedRatesUpdatedAt = null;
            _isGoldLive = false;
            _isSilverLive = false;
            _isRatesLive = false;
            _lastFetchTime = DateTime.MinValue;
            _cachedUsdRates.Clear();
            _cachedUsdRates["USD"] = 1.0m;
            _lastKnownPricesPerGram.Clear();
            _lastKnownPricesUpdatedAt.Clear();

            try
            {
                if (File.Exists(StorageFilePath))
                {
                    File.Delete(StorageFilePath);
                }
                var legacy = Path.Combine(AppContext.BaseDirectory, "precious_metals_cache.json");
                if (File.Exists(legacy))
                {
                    File.Delete(legacy);
                }
            }
            catch { }
        }

        public void ExpireFetchTimeForTesting()
        {
            _lastFetchTime = DateTime.MinValue;
        }

        public void SimulateProcessRestart()
        {
            _cachedGoldOunceUsd = null;
            _cachedSilverOunceUsd = null;
            _cachedGoldUpdatedAt = null;
            _cachedSilverUpdatedAt = null;
            _cachedRatesUpdatedAt = null;
            _isGoldLive = false;
            _isSilverLive = false;
            _isRatesLive = false;
            _lastFetchTime = DateTime.MinValue;
            _cachedUsdRates.Clear();
            _cachedUsdRates["USD"] = 1.0m;
            _lastKnownPricesPerGram.Clear();
            _lastKnownPricesUpdatedAt.Clear();
        }

        public void ExpireCacheForTesting()
        {
            _lastFetchTime = DateTime.MinValue;
        }

        public void SavePersistedCacheForTesting()
        {
            SavePersistedCache();
        }

        private static void LoadPersistedCache()
        {
            try
            {
                string? json = null;
                var currentPath = StorageFilePath;
                if (File.Exists(currentPath))
                {
                    json = File.ReadAllText(currentPath);
                }
                else
                {
                    var legacy = Path.Combine(AppContext.BaseDirectory, "precious_metals_cache.json");
                    if (File.Exists(legacy))
                    {
                        json = File.ReadAllText(legacy);
                    }
                }

                if (!string.IsNullOrWhiteSpace(json))
                {
                    var data = JsonSerializer.Deserialize<PersistedMetalsCacheModel>(json);
                    if (data != null)
                    {
                        if (data.GoldOunceUsd.HasValue && data.GoldOunceUsd.Value > 0)
                        {
                            _cachedGoldOunceUsd = data.GoldOunceUsd;
                            _cachedGoldUpdatedAt = data.GoldUpdatedAt;
                        }
                        if (data.SilverOunceUsd.HasValue && data.SilverOunceUsd.Value > 0)
                        {
                            _cachedSilverOunceUsd = data.SilverOunceUsd;
                            _cachedSilverUpdatedAt = data.SilverUpdatedAt;
                        }
                        if (data.RatesUpdatedAt.HasValue)
                        {
                            _cachedRatesUpdatedAt = data.RatesUpdatedAt;
                        }
                        if (data.UsdRates != null && data.UsdRates.Count > 0)
                        {
                            foreach (var (k, v) in data.UsdRates)
                            {
                                if (v > 0) _cachedUsdRates[k] = v;
                            }
                        }
                        if (data.LastKnownPricesPerGram != null && data.LastKnownPricesPerGram.Count > 0)
                        {
                            foreach (var (k, v) in data.LastKnownPricesPerGram)
                            {
                                if (v > 0) _lastKnownPricesPerGram[k] = v;
                            }
                        }
                        if (data.LastKnownPricesUpdatedAt != null && data.LastKnownPricesUpdatedAt.Count > 0)
                        {
                            foreach (var (k, v) in data.LastKnownPricesUpdatedAt)
                            {
                                _lastKnownPricesUpdatedAt[k] = v;
                            }
                        }
                        _isGoldLive = false;
                        _isSilverLive = false;
                        _isRatesLive = false;
                    }
                }
            }
            catch
            {
                // Ignore corrupt cache file
            }
        }

        private static void PopulateLastKnownPricesFromCachedOunces()
        {
            if (!_cachedGoldOunceUsd.HasValue && !_cachedSilverOunceUsd.HasValue) return;

            foreach (var (curr, rate) in _cachedUsdRates)
            {
                if (rate <= 0) continue;
                if (_cachedGoldOunceUsd.HasValue && _cachedGoldOunceUsd.Value > 0)
                {
                    var gold24 = (_cachedGoldOunceUsd.Value / GramsPerTroyOunce) * rate;
                    var dt = _cachedGoldUpdatedAt ?? DateTime.UtcNow;
                    _lastKnownPricesPerGram[$"gold_24_{curr}"] = Math.Round(gold24, 2);
                    _lastKnownPricesPerGram[$"gold_22_{curr}"] = Math.Round(gold24 * (22.0m / 24.0m), 2);
                    _lastKnownPricesPerGram[$"gold_21_{curr}"] = Math.Round(gold24 * (21.0m / 24.0m), 2);
                    _lastKnownPricesPerGram[$"gold_18_{curr}"] = Math.Round(gold24 * (18.0m / 24.0m), 2);
                    _lastKnownPricesUpdatedAt[$"gold_24_{curr}"] = dt;
                    _lastKnownPricesUpdatedAt[$"gold_22_{curr}"] = dt;
                    _lastKnownPricesUpdatedAt[$"gold_21_{curr}"] = dt;
                    _lastKnownPricesUpdatedAt[$"gold_18_{curr}"] = dt;
                }
                if (_cachedSilverOunceUsd.HasValue && _cachedSilverOunceUsd.Value > 0)
                {
                    var silver999 = (_cachedSilverOunceUsd.Value / GramsPerTroyOunce) * rate;
                    var dt = _cachedSilverUpdatedAt ?? DateTime.UtcNow;
                    _lastKnownPricesPerGram[$"silver_999_{curr}"] = Math.Round(silver999, 2);
                    _lastKnownPricesPerGram[$"silver_925_{curr}"] = Math.Round(silver999 * (925.0m / 999.0m), 2);
                    _lastKnownPricesPerGram[$"silver_900_{curr}"] = Math.Round(silver999 * (900.0m / 999.0m), 2);
                    _lastKnownPricesPerGram[$"silver_800_{curr}"] = Math.Round(silver999 * (800.0m / 999.0m), 2);
                    _lastKnownPricesUpdatedAt[$"silver_999_{curr}"] = dt;
                    _lastKnownPricesUpdatedAt[$"silver_925_{curr}"] = dt;
                    _lastKnownPricesUpdatedAt[$"silver_900_{curr}"] = dt;
                    _lastKnownPricesUpdatedAt[$"silver_800_{curr}"] = dt;
                }
            }
        }

        private void SavePersistedCache()
        {
            try
            {
                var dir = Path.GetDirectoryName(StorageFilePath);
                if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
                {
                    Directory.CreateDirectory(dir);
                }

                PopulateLastKnownPricesFromCachedOunces();

                var data = new PersistedMetalsCacheModel
                {
                    GoldOunceUsd = _cachedGoldOunceUsd,
                    SilverOunceUsd = _cachedSilverOunceUsd,
                    GoldUpdatedAt = _cachedGoldUpdatedAt,
                    SilverUpdatedAt = _cachedSilverUpdatedAt,
                    RatesUpdatedAt = _cachedRatesUpdatedAt,
                    UsdRates = new Dictionary<string, decimal>(_cachedUsdRates, StringComparer.OrdinalIgnoreCase),
                    LastKnownPricesPerGram = new Dictionary<string, decimal>(_lastKnownPricesPerGram, StringComparer.OrdinalIgnoreCase),
                    LastKnownPricesUpdatedAt = new Dictionary<string, DateTime>(_lastKnownPricesUpdatedAt, StringComparer.OrdinalIgnoreCase)
                };

                var json = JsonSerializer.Serialize(data, new JsonSerializerOptions { WriteIndented = true });
                var tempPath = StorageFilePath + ".tmp";
                File.WriteAllText(tempPath, json);
                File.Move(tempPath, StorageFilePath, true);
            }
            catch (Exception ex)
            {
                _logger?.LogError(ex, "CRITICAL: Failed to persist precious metals cache to disk at {StorageFilePath}", StorageFilePath);
                throw new InvalidOperationException($"Failed to persist precious metals cache to disk at {StorageFilePath}: {ex.Message}", ex);
            }
        }

        public async Task<decimal?> GetExchangeRateAsync(string fromCurrency, string toCurrency)
        {
            if (string.IsNullOrWhiteSpace(fromCurrency) || string.IsNullOrWhiteSpace(toCurrency))
                return null;

            var from = fromCurrency.Trim().ToUpperInvariant();
            var to = toCurrency.Trim().ToUpperInvariant();

            if (from == to)
                return 1.0m;

            await EnsurePricesUpdatedAsync();

            if (!_cachedUsdRates.TryGetValue(from, out var fromRateToUsd) || fromRateToUsd <= 0)
                return null;

            if (!_cachedUsdRates.TryGetValue(to, out var toRateToUsd) || toRateToUsd <= 0)
                return null;

            return toRateToUsd / fromRateToUsd;
        }

        public async Task<MetalPriceQuotesDto> GetLiveMetalQuotesAsync(string targetCurrency = "EGP")
        {
            targetCurrency = string.IsNullOrWhiteSpace(targetCurrency) ? "EGP" : targetCurrency.ToUpperInvariant();
            await EnsurePricesUpdatedAsync();

            decimal? usdToTargetRate = null;
            if (string.Equals(targetCurrency, "USD", StringComparison.OrdinalIgnoreCase))
            {
                usdToTargetRate = 1.0m;
            }
            else if (_cachedUsdRates.TryGetValue(targetCurrency, out var r) && r > 0)
            {
                usdToTargetRate = r;
            }

            var goldByKarat = new Dictionary<string, decimal>();
            var silverByKarat = new Dictionary<string, decimal>();

            if (usdToTargetRate.HasValue && usdToTargetRate.Value > 0)
            {
                if (_cachedGoldOunceUsd.HasValue && _cachedGoldOunceUsd.Value > 0)
                {
                    var goldPerGram24kTarget = (_cachedGoldOunceUsd.Value / GramsPerTroyOunce) * usdToTargetRate.Value;
                    goldByKarat["24"] = Math.Round(goldPerGram24kTarget, 2);
                    goldByKarat["22"] = Math.Round(goldPerGram24kTarget * (22.0m / 24.0m), 2);
                    goldByKarat["21"] = Math.Round(goldPerGram24kTarget * (21.0m / 24.0m), 2);
                    goldByKarat["18"] = Math.Round(goldPerGram24kTarget * (18.0m / 24.0m), 2);
                }

                if (_cachedSilverOunceUsd.HasValue && _cachedSilverOunceUsd.Value > 0)
                {
                    var silverPerGram999Target = (_cachedSilverOunceUsd.Value / GramsPerTroyOunce) * usdToTargetRate.Value;
                    silverByKarat["999"] = Math.Round(silverPerGram999Target, 2);
                    silverByKarat["925"] = Math.Round(silverPerGram999Target * (925.0m / 999.0m), 2);
                    silverByKarat["900"] = Math.Round(silverPerGram999Target * (900.0m / 999.0m), 2);
                    silverByKarat["800"] = Math.Round(silverPerGram999Target * (800.0m / 999.0m), 2);
                }
            }

            bool isUsd = string.Equals(targetCurrency, "USD", StringComparison.OrdinalIgnoreCase);
            bool isFxLive = isUsd || _isRatesLive;
            DateTime fxUpdatedAt = isUsd ? DateTime.UtcNow : (_cachedRatesUpdatedAt ?? DateTime.MinValue);

            bool hasGold = goldByKarat.Count > 0;
            bool isGoldLive = hasGold && isFxLive && _isGoldLive &&
                              _cachedGoldUpdatedAt.HasValue &&
                              (DateTime.UtcNow - _cachedGoldUpdatedAt.Value) < TimeSpan.FromHours(1);

            string goldSource;
            if (!hasGold)
            {
                goldSource = "unavailable";
            }
            else if (isGoldLive)
            {
                goldSource = "gold-api.com";
            }
            else
            {
                goldSource = "cached (gold-api.com)";
            }

            DateTime goldUpdatedAt = DateTime.MinValue;
            if (_cachedGoldUpdatedAt.HasValue)
            {
                goldUpdatedAt = isUsd ? _cachedGoldUpdatedAt.Value : 
                    (_cachedGoldUpdatedAt.Value < fxUpdatedAt && _cachedRatesUpdatedAt.HasValue ? _cachedRatesUpdatedAt.Value : _cachedGoldUpdatedAt.Value);
            }

            bool hasSilver = silverByKarat.Count > 0;
            bool isSilverLive = hasSilver && isFxLive && _isSilverLive &&
                                _cachedSilverUpdatedAt.HasValue &&
                                (DateTime.UtcNow - _cachedSilverUpdatedAt.Value) < TimeSpan.FromHours(1);

            string silverSource;
            if (!hasSilver)
            {
                silverSource = "unavailable";
            }
            else if (isSilverLive)
            {
                silverSource = "gold-api.com";
            }
            else
            {
                silverSource = "cached (gold-api.com)";
            }

            DateTime silverUpdatedAt = DateTime.MinValue;
            if (_cachedSilverUpdatedAt.HasValue)
            {
                silverUpdatedAt = isUsd ? _cachedSilverUpdatedAt.Value : 
                    (_cachedSilverUpdatedAt.Value < fxUpdatedAt && _cachedRatesUpdatedAt.HasValue ? _cachedRatesUpdatedAt.Value : _cachedSilverUpdatedAt.Value);
            }

            // Top-level fallback for generic callers
            bool hasAnyQuotes = hasGold || hasSilver;
            bool isOverallLive = (hasGold && isGoldLive) || (hasSilver && isSilverLive);
            string overallSource = (isGoldLive || isSilverLive) ? "gold-api.com" :
                (hasAnyQuotes ? "cached (gold-api.com)" : "unavailable");

            DateTime mostRecentDate = goldUpdatedAt > silverUpdatedAt ? goldUpdatedAt : silverUpdatedAt;
            if (mostRecentDate == DateTime.MinValue) mostRecentDate = DateTime.UtcNow;

            // Record into persistent lookup
            foreach (var (k, v) in goldByKarat)
            {
                _lastKnownPricesPerGram[$"gold_{k}_{targetCurrency}"] = v;
                if (goldUpdatedAt != DateTime.MinValue) _lastKnownPricesUpdatedAt[$"gold_{k}_{targetCurrency}"] = goldUpdatedAt;
            }
            foreach (var (k, v) in silverByKarat)
            {
                _lastKnownPricesPerGram[$"silver_{k}_{targetCurrency}"] = v;
                if (silverUpdatedAt != DateTime.MinValue) _lastKnownPricesUpdatedAt[$"silver_{k}_{targetCurrency}"] = silverUpdatedAt;
            }

            return new MetalPriceQuotesDto
            {
                Currency = targetCurrency,
                UpdatedAt = mostRecentDate,
                IsLive = isOverallLive,
                Source = overallSource,
                GoldPricePerOunceUsd = _cachedGoldOunceUsd ?? 0m,
                SilverPricePerOunceUsd = _cachedSilverOunceUsd ?? 0m,
                GoldPricePerGramByKarat = goldByKarat,
                SilverPricePerGramByKarat = silverByKarat,

                IsGoldLive = isGoldLive,
                IsSilverLive = isSilverLive,
                IsRatesLive = _isRatesLive,
                GoldSource = goldSource,
                SilverSource = silverSource,
                GoldUpdatedAt = goldUpdatedAt != DateTime.MinValue ? goldUpdatedAt : (DateTime?)null,
                SilverUpdatedAt = silverUpdatedAt != DateTime.MinValue ? silverUpdatedAt : (DateTime?)null,
                RatesUpdatedAt = _cachedRatesUpdatedAt
            };
        }

        public async Task<decimal> GetMetalPricePerGramAsync(string metalType, string karat, string targetCurrency = "EGP")
        {
            var quotes = await GetLiveMetalQuotesAsync(targetCurrency);
            var normMetal = metalType.ToLowerInvariant();
            var normKarat = karat.Trim();
            var normCurrency = (string.IsNullOrWhiteSpace(targetCurrency) ? "EGP" : targetCurrency).ToUpperInvariant();

            if (normMetal == "silver")
            {
                if (quotes.SilverPricePerGramByKarat.TryGetValue(normKarat, out var sPrice) && sPrice > 0)
                    return sPrice;
            }
            else
            {
                if (quotes.GoldPricePerGramByKarat.TryGetValue(normKarat, out var gPrice) && gPrice > 0)
                    return gPrice;
            }

            // Check if last known genuine price exists in persistent lookup for this exact metal, karat, and currency
            var lookupKey = $"{normMetal}_{normKarat}_{normCurrency}";
            if (_lastKnownPricesPerGram.TryGetValue(lookupKey, out var p) && p > 0)
            {
                return p;
            }

            // Return 0 if no genuine market price is known for this karat.
            // DO NOT fallback to 21k or 925 to avoid inventing fake market prices for unknown karats!
            return 0m;
        }

        private async Task EnsurePricesUpdatedAsync()
        {
            if (!_cachedGoldOunceUsd.HasValue && !_cachedSilverOunceUsd.HasValue)
            {
                LoadPersistedCache();
            }

            if (DateTime.UtcNow - _lastFetchTime < CacheDuration &&
                _cachedGoldOunceUsd.HasValue && _cachedSilverOunceUsd.HasValue && _cachedRatesUpdatedAt.HasValue)
            {
                return;
            }

            if (!await _lock.WaitAsync(500))
            {
                // Another thread is updating, return cached safely
                return;
            }

            try
            {
                if (!_cachedGoldOunceUsd.HasValue && !_cachedSilverOunceUsd.HasValue)
                {
                    LoadPersistedCache();
                }

                if (DateTime.UtcNow - _lastFetchTime < CacheDuration &&
                    _cachedGoldOunceUsd.HasValue && _cachedSilverOunceUsd.HasValue && _cachedRatesUpdatedAt.HasValue)
                {
                    return;
                }

                // Fetch live gold, silver, and FX rates independently
                var goldTask = FetchPriceFromGoldApiAsync(GoldApiUrl);
                var silverTask = FetchPriceFromGoldApiAsync(SilverApiUrl);
                var ratesTask = FetchExchangeRatesAsync();

                await Task.WhenAll(goldTask, silverTask, ratesTask);

                var goldResult = await goldTask;
                var silverResult = await silverTask;
                var ratesResult = await ratesTask;

                bool anyUpdated = false;

                if (goldResult != null && goldResult.Price > 0)
                {
                    _cachedGoldOunceUsd = goldResult.Price;
                    _cachedGoldUpdatedAt = goldResult.UpdatedAt != default ? goldResult.UpdatedAt : DateTime.UtcNow;
                    _isGoldLive = true;
                    anyUpdated = true;
                }
                else
                {
                    _isGoldLive = false;
                }

                if (silverResult != null && silverResult.Price > 0)
                {
                    _cachedSilverOunceUsd = silverResult.Price;
                    _cachedSilverUpdatedAt = silverResult.UpdatedAt != default ? silverResult.UpdatedAt : DateTime.UtcNow;
                    _isSilverLive = true;
                    anyUpdated = true;
                }
                else
                {
                    _isSilverLive = false;
                }

                if (ratesResult != null && ratesResult.Count > 0)
                {
                    foreach (var (curr, rate) in ratesResult)
                    {
                        if (rate > 0)
                        {
                            _cachedUsdRates[curr] = rate;
                        }
                    }
                    _cachedRatesUpdatedAt = DateTime.UtcNow;
                    _isRatesLive = true;
                    anyUpdated = true;
                }
                else
                {
                    _isRatesLive = false;
                }

                if (anyUpdated)
                {
                    SavePersistedCache();
                }

                _lastFetchTime = DateTime.UtcNow;
            }
            catch (InvalidOperationException)
            {
                throw;
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Failed to refresh precious metals or FX prices. Serving last cached price.");
            }
            finally
            {
                _lock.Release();
            }
        }

        private async Task<GoldApiPriceResponse?> FetchPriceFromGoldApiAsync(string url)
        {
            try
            {
                using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(6));
                var response = await _httpClient.GetAsync(url, cts.Token);
                if (!response.IsSuccessStatusCode)
                {
                    _logger.LogWarning("Gold API {Url} returned status code {StatusCode}", url, response.StatusCode);
                    return null;
                }

                var json = await response.Content.ReadAsStringAsync(cts.Token);
                var options = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
                return JsonSerializer.Deserialize<GoldApiPriceResponse>(json, options);
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Error fetching from Gold API: {Url}", url);
                return null;
            }
        }

        private async Task<Dictionary<string, decimal>?> FetchExchangeRatesAsync()
        {
            try
            {
                using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(6));
                var response = await _httpClient.GetAsync(ExchangeRatesUrl, cts.Token);
                if (!response.IsSuccessStatusCode) return null;

                var json = await response.Content.ReadAsStringAsync(cts.Token);
                var options = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
                var parsed = JsonSerializer.Deserialize<ExchangeRateApiResponse>(json, options);
                return parsed?.Rates;
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Error fetching FX rates from open.er-api.com");
                return null;
            }
        }

        private class GoldApiPriceResponse
        {
            [JsonPropertyName("price")]
            public decimal Price { get; set; }

            [JsonPropertyName("currency")]
            public string? Currency { get; set; }

            [JsonPropertyName("symbol")]
            public string? Symbol { get; set; }

            [JsonPropertyName("updatedAt")]
            public DateTime UpdatedAt { get; set; }
        }

        private class ExchangeRateApiResponse
        {
            [JsonPropertyName("rates")]
            public Dictionary<string, decimal>? Rates { get; set; }
        }

        private class PersistedMetalsCacheModel
        {
            public decimal? GoldOunceUsd { get; set; }
            public decimal? SilverOunceUsd { get; set; }
            public DateTime? GoldUpdatedAt { get; set; }
            public DateTime? SilverUpdatedAt { get; set; }
            public DateTime? RatesUpdatedAt { get; set; }
            public Dictionary<string, decimal>? UsdRates { get; set; }
            public Dictionary<string, decimal>? LastKnownPricesPerGram { get; set; }
            public Dictionary<string, DateTime>? LastKnownPricesUpdatedAt { get; set; }
        }
    }
}
