import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/features/wallet/data/models/portfolio_models.dart';

class PortfolioRepository {
  final ApiService _apiService = ApiService();
  static const _portfolioUsageKey = 'stocks_crypto_portfolio_usage_v1';

  static Future<Map<int, int>> loadPortfolioUsageCounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_portfolioUsageKey);
      if (raw == null) return {};
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in data.entries)
          if (int.tryParse(entry.key) != null && entry.value is num)
            int.parse(entry.key): (entry.value as num).toInt(),
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> recordPortfolioUsage(int accountId) async {
    try {
      final counts = await loadPortfolioUsageCounts();
      counts[accountId] = (counts[accountId] ?? 0) + 1;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _portfolioUsageKey,
        jsonEncode({for (final entry in counts.entries) '${entry.key}': entry.value}),
      );
    } catch (_) {
      // A local preference failure must not affect the saved holding.
    }
  }

  static List<PortfolioSummaryModel> rankPortfoliosByUsage(
    List<PortfolioSummaryModel> portfolios,
    Map<int, int> usageCounts,
  ) {
    final ranked = portfolios.asMap().entries.toList();
    ranked.sort((a, b) {
      if (a.value.isReadOnly != b.value.isReadOnly) {
        return a.value.isReadOnly ? 1 : -1;
      }
      final byUsage = (usageCounts[b.value.accountId] ?? 0)
          .compareTo(usageCounts[a.value.accountId] ?? 0);
      if (byUsage != 0) return byUsage;
      final byHoldings = b.value.positionCount.compareTo(a.value.positionCount);
      return byHoldings != 0 ? byHoldings : a.key.compareTo(b.key);
    });
    return ranked.map((entry) => entry.value).toList();
  }

  static final Map<String, ({List<MarketAssetSearchItem> items, DateTime fetchedAt})>
      _searchCache = {};

  static String _searchCacheKey(String query, String? assetClass, String currency) =>
      '${query.trim().toLowerCase()}|${(assetClass ?? '').trim().toLowerCase()}|${currency.trim().toUpperCase()}';

  static Duration _searchCacheTtl(String query) => query.trim().isEmpty
      ? const Duration(minutes: 5)
      : const Duration(minutes: 2);

  static String _popularStorageKey(String currency) =>
      'portfolio_popular_v1_${currency.trim().toUpperCase()}';

  static Future<({List<MarketAssetSearchItem> items, bool isFresh})?>
      loadSavedPopularAssets(String currency) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_popularStorageKey(currency));
      if (saved == null) return null;
      final data = jsonDecode(saved) as Map<String, dynamic>;
      final fetchedAt = DateTime.tryParse(data['fetchedAt'] as String? ?? '');
      final rawItems = data['items'] as List<dynamic>?;
      if (fetchedAt == null || rawItems == null || rawItems.isEmpty) return null;
      final isFresh = DateTime.now().difference(fetchedAt) < _searchCacheTtl('');
      final items = rawItems.map((raw) {
        final item = Map<String, dynamic>.from(raw as Map);
        if (!isFresh) {
          item['price'] = null;
          item['displayPrice'] = null;
          item['priceStatus'] = 'unavailable';
        }
        return MarketAssetSearchItem.fromJson(item);
      }).toList();
      return (items: items, isFresh: isFresh);
    } catch (_) {
      return null;
    }
  }

  static List<MarketAssetSearchItem>? getCachedSearchAssets({
    required String query,
    String? assetClass,
    String currency = 'USD',
  }) {
    final key = _searchCacheKey(query, assetClass, currency);
    final entry = _searchCache[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.fetchedAt) > _searchCacheTtl(query)) {
      _searchCache.remove(key);
      return null;
    }
    return entry.items;
  }

  Future<List<MarketAssetSearchItem>> searchAssets({
    required String query,
    String? assetClass,
    String currency = 'USD',
    bool forceRefresh = false,
  }) async {
    final key = _searchCacheKey(query, assetClass, currency);
    if (!forceRefresh) {
      final cached = getCachedSearchAssets(
        query: query,
        assetClass: assetClass,
        currency: currency,
      );
      if (cached != null) return cached;
    }
    try {
      final encodedQ = Uri.encodeQueryComponent(query);
      final encodedCurr = Uri.encodeQueryComponent(currency);
      final classPart = (assetClass != null && assetClass.isNotEmpty)
          ? '&assetClass=${Uri.encodeQueryComponent(assetClass)}'
          : '';
      final response = await _apiService.get(
        '${ApiEndpoints.portfolioMarketSearch}?query=$encodedQ&currency=$encodedCurr$classPart',
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final raw = (response.data['data'] as List<dynamic>?) ?? const [];
        final items = raw
            .map((e) =>
                MarketAssetSearchItem.fromJson(e as Map<String, dynamic>))
            .toList();
        if (items.isNotEmpty || query.trim().isNotEmpty) {
          if (_searchCache.length >= 40) {
            _searchCache.remove(_searchCache.keys.first);
          }
          _searchCache[key] = (items: items, fetchedAt: DateTime.now());
        }
        if (query.trim().isEmpty && assetClass == null && items.isNotEmpty) {
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(
              _popularStorageKey(currency),
              jsonEncode({
                'fetchedAt': DateTime.now().toIso8601String(),
                'items': raw,
              }),
            );
          } catch (_) {
            // A storage error must not hide successfully fetched search results.
          }
        }
        return items;
      }
      throw Exception(
        response.data['message'] ?? 'Failed to search market assets',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<List<PortfolioSummaryModel>> getPortfolios() async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.portfolios,
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final raw = (response.data['data'] as List<dynamic>?) ?? const [];
        return raw
            .map((e) =>
                PortfolioSummaryModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      throw Exception(response.data['message'] ?? 'Failed to load portfolios');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioSummaryModel> createPortfolio({
    required String name,
    required String brokerPlatform,
    required String currency,
    double initialCash = 0,
    int? fundingAccountId,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    bool excludeFromTotal = false,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.portfolios,
        {
          'name': name.trim(),
          'brokerPlatform': brokerPlatform,
          'currency': currency,
          'initialCash': initialCash,
          if (fundingAccountId != null) 'fundingAccountId': fundingAccountId,
          if (fundingAccountAmount != null)
            'fundingAccountAmount': fundingAccountAmount,
          if (executionExchangeRate != null)
            'executionExchangeRate': executionExchangeRate,
          'excludeFromTotal': excludeFromTotal,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioSummaryModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
          response.data['message'] ?? 'Failed to create portfolio');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioDetailsModel> getPortfolioDetails(
    int portfolioAccountId, {
    bool refreshQuotes = false,
  }) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.portfolioDetails(
          portfolioAccountId,
          refreshQuotes: refreshQuotes,
        ),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return PortfolioDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
          response.data['message'] ?? 'Failed to load portfolio details');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioTransactionModel> topUpCash({
    required int portfolioAccountId,
    required double amount,
    required int fundingAccountId,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    DateTime? transactionDate,
    String? note,
  }) async {
    return _postTransfer(
      ApiEndpoints.portfolioTopUp(portfolioAccountId),
      amount: amount,
      fundingAccountId: fundingAccountId,
      fundingAccountAmount: fundingAccountAmount,
      executionExchangeRate: executionExchangeRate,
      transactionDate: transactionDate,
      note: note,
    );
  }

  Future<PortfolioTransactionModel> withdrawCash({
    required int portfolioAccountId,
    required double amount,
    required int fundingAccountId,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    DateTime? transactionDate,
    String? note,
  }) async {
    return _postTransfer(
      ApiEndpoints.portfolioWithdraw(portfolioAccountId),
      amount: amount,
      fundingAccountId: fundingAccountId,
      fundingAccountAmount: fundingAccountAmount,
      executionExchangeRate: executionExchangeRate,
      transactionDate: transactionDate,
      note: note,
    );
  }

  Future<PortfolioTransactionModel> _postTransfer(
    String endpoint, {
    required double amount,
    required int fundingAccountId,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    DateTime? transactionDate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        endpoint,
        {
          'amount': amount,
          'fundingAccountId': fundingAccountId,
          if (fundingAccountAmount != null)
            'fundingAccountAmount': fundingAccountAmount,
          if (executionExchangeRate != null)
            'executionExchangeRate': executionExchangeRate,
          if (transactionDate != null)
            'transactionDate': transactionDate.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioTransactionModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(response.data['message'] ?? 'Cash transfer failed');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioTransactionModel> buyPosition({
    required int portfolioAccountId,
    int? positionId,
    required String symbol,
    required String name,
    String? externalId,
    required String assetClass,
    required String market,
    required String currency,
    required String entryMode, // quantity_price | current_value
    double? quantity,
    double? unitPrice,
    double? totalValue,
    double feeAmount = 0,
    bool confirmEstimatedQuantity = false,
    required String settlementMode, // portfolio_cash | liquid_account | already_owned
    int? fundingAccountId,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    DateTime? transactionDate,
    String? note,
    double? userReportedChange,
    bool? hasHistoricalFxRate,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.portfolioBuy(portfolioAccountId),
        {
          if (positionId != null) 'positionId': positionId,
          'symbol': symbol.trim(),
          'name': name.trim(),
          if (externalId != null) 'externalId': externalId,
          'assetClass': assetClass,
          'market': market,
          'currency': currency,
          'entryMode': entryMode,
          if (quantity != null) 'quantity': quantity,
          if (unitPrice != null) 'unitPrice': unitPrice,
          if (totalValue != null) 'totalValue': totalValue,
          'feeAmount': feeAmount,
          'confirmEstimatedQuantity': confirmEstimatedQuantity,
          'settlementMode': settlementMode,
          if (fundingAccountId != null) 'fundingAccountId': fundingAccountId,
          if (fundingAccountAmount != null)
            'fundingAccountAmount': fundingAccountAmount,
          if (executionExchangeRate != null)
            'executionExchangeRate': executionExchangeRate,
          if (transactionDate != null)
            'transactionDate': transactionDate.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (userReportedChange != null)
            'userReportedChange': userReportedChange,
          if (hasHistoricalFxRate != null)
            'hasHistoricalFxRate': hasHistoricalFxRate,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioTransactionModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(response.data['message'] ?? 'Buy failed');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioTransactionModel> sellPosition({
    required int portfolioAccountId,
    required int positionId,
    required String symbol,
    required double quantity,
    required double unitPrice,
    double feeAmount = 0,
    required String settlementMode, // portfolio_cash | liquid_account
    int? fundingAccountId,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    DateTime? transactionDate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.portfolioSell(portfolioAccountId),
        {
          'positionId': positionId,
          'symbol': symbol,
          'quantity': quantity,
          'unitPrice': unitPrice,
          'feeAmount': feeAmount,
          'settlementMode': settlementMode,
          if (fundingAccountId != null) 'fundingAccountId': fundingAccountId,
          if (fundingAccountAmount != null)
            'fundingAccountAmount': fundingAccountAmount,
          if (executionExchangeRate != null)
            'executionExchangeRate': executionExchangeRate,
          if (transactionDate != null)
            'transactionDate': transactionDate.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioTransactionModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(response.data['message'] ?? 'Sell failed');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioTransactionModel> updateTransaction({
    required int portfolioAccountId,
    required int transactionId,
    double? quantity,
    double? unitPrice,
    double? grossAmount,
    double? feeAmount,
    double? fundingAccountAmount,
    double? executionExchangeRate,
    DateTime? transactionDate,
    String? note,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.portfolioTransaction(portfolioAccountId, transactionId),
        {
          if (quantity != null) 'quantity': quantity,
          if (unitPrice != null) 'unitPrice': unitPrice,
          if (grossAmount != null) 'grossAmount': grossAmount,
          if (feeAmount != null) 'feeAmount': feeAmount,
          if (fundingAccountAmount != null)
            'fundingAccountAmount': fundingAccountAmount,
          if (executionExchangeRate != null)
            'executionExchangeRate': executionExchangeRate,
          if (transactionDate != null)
            'transactionDate': transactionDate.toUtc().toIso8601String(),
          if (note != null) 'note': note,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioTransactionModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(response.data['message'] ?? 'Failed to update transaction');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<void> deleteTransaction({
    required int portfolioAccountId,
    required int transactionId,
  }) async {
    try {
      final response = await _apiService.delete(
        ApiEndpoints.portfolioTransaction(portfolioAccountId, transactionId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return;
      }
      throw Exception(response.data['message'] ?? 'Failed to delete transaction');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioPositionModel> updatePositionValuation({
    required int portfolioAccountId,
    required int positionId,
    double? currentPrice,
    double? manualMarketValue,
    String? note,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.portfolioPositionValuation(portfolioAccountId, positionId),
        {
          if (currentPrice != null) 'currentPrice': currentPrice,
          if (manualMarketValue != null) 'manualMarketValue': manualMarketValue,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioPositionModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(response.data['message'] ?? 'Failed to update valuation');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioPositionModel> confirmPositionQuantity({
    required int portfolioAccountId,
    required int positionId,
    required double quantity,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.portfolioConfirmQuantity(portfolioAccountId, positionId),
        {'quantity': quantity, 'isConfirmed': true},
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioPositionModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
          response.data['message'] ?? 'Failed to confirm position quantity');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<PortfolioSummaryModel> updatePortfolioLifecycle({
    required int portfolioAccountId,
    required String mode, // archive, unarchive, close, write_off
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.portfolioLifecycle(portfolioAccountId),
        {'mode': mode},
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return PortfolioSummaryModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
          response.data['message'] ?? 'Failed to update portfolio status');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<List<MarketPricePoint>> getPositionHistory({
    required int portfolioAccountId,
    required int positionId,
    int days = 30,
  }) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.portfolioPositionHistory(
          portfolioAccountId,
          positionId,
          days: days,
        ),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final raw = (response.data['data'] as List<dynamic>?) ?? const [];
        return raw
            .map((e) => MarketPricePoint.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }
}
