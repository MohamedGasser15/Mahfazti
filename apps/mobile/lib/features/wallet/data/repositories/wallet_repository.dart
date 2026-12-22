import 'dart:async';

import 'package:dio/dio.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/mock_backend_engine.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/models/voice_expense_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';

class WalletRepository {
  final ApiService _apiService = ApiService();
  final SharedDataLayer _dataLayer;

  WalletRepository({SharedDataLayer? dataLayer})
    : _dataLayer = dataLayer ?? SharedDataLayer.instance;

  String get _currentUserScope => WalletCacheService.resolveCurrentUserScope();

  String get _currentDisplayCurrency =>
      (SharedPrefs.currency ?? SharedPrefs.currencyNotifier.value)
          .trim()
          .toUpperCase();

  DataScope homeScope({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
  }) {
    final periodKey = (fromDate != null || toDate != null)
        ? 'range_${fromDate?.toUtc().microsecondsSinceEpoch ?? 0}_${toDate?.toUtc().microsecondsSinceEpoch ?? 999999999999999999}'
        : 'current';
    return DataScope(
      userScope: _currentUserScope,
      resource: 'home',
      accountId: accountId?.toString() ?? 'all',
      periodKey: periodKey,
      displayCurrency: displayCurrency ?? _currentDisplayCurrency,
    );
  }

  DataScope transactionsScope({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    String? displayCurrency,
  }) {
    final periodKey = (fromDate != null || toDate != null)
        ? 'range_${fromDate?.toUtc().microsecondsSinceEpoch ?? 0}_${toDate?.toUtc().microsecondsSinceEpoch ?? 999999999999999999}'
        : 'all';
    return DataScope(
      userScope: _currentUserScope,
      resource: 'transactions',
      accountId: accountId?.toString() ?? 'all',
      periodKey: periodKey,
      displayCurrency: displayCurrency ?? _currentDisplayCurrency,
      filters: {
        'page': page,
        'pageSize': pageSize,
        if (type != null && type.isNotEmpty) 'type': type,
        if (categoryId != null) 'categoryId': categoryId,
        if (searchQuery != null && searchQuery.trim().isNotEmpty)
          'searchQuery': searchQuery.trim(),
      },
    );
  }

  DataScope budgetScope({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    String? displayCurrency,
  }) {
    final now = DateTime.now();
    final targetYear = year ?? now.year;
    final targetMonth = month ?? now.month;
    return DataScope(
      userScope: _currentUserScope,
      resource: 'budget',
      periodKey: '${targetYear}_${targetMonth.toString().padLeft(2, '0')}',
      displayCurrency: displayCurrency ?? _currentDisplayCurrency,
      filters: {
        if (tzOffsetMinutes != null) 'tzOffsetMinutes': tzOffsetMinutes,
      },
    );
  }

  DataScope summaryScope({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
    String? displayCurrency,
  }) {
    return DataScope(
      userScope: _currentUserScope,
      resource: 'summary',
      accountId: accountId?.toString() ?? 'all',
      periodKey:
          '${fromDate.year}-${fromDate.month.toString().padLeft(2, '0')}-${fromDate.day.toString().padLeft(2, '0')}'
          '_${toDate.year}-${toDate.month.toString().padLeft(2, '0')}-${toDate.day.toString().padLeft(2, '0')}',
      displayCurrency: displayCurrency ?? _currentDisplayCurrency,
    );
  }

  Stream<ResourceState<WalletHomeData>> loadHomeDataSwr({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.critical,
    bool forceRefresh = false,
  }) {
    if (runtimeType != WalletRepository) {
      return _wrapFakeSwr(
        () => getHomeData(
          accountId: accountId,
          fromDate: fromDate,
          toDate: toDate,
          displayCurrency: displayCurrency,
          priority: priority,
        ),
      );
    }
    final scope = homeScope(
      accountId: accountId,
      fromDate: fromDate,
      toDate: toDate,
      displayCurrency: displayCurrency,
    );
    return _dataLayer.loadAndRefresh<WalletHomeData>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => _fetchHomeDataFromApi(
        accountId: accountId,
        fromDate: fromDate,
        toDate: toDate,
      ),
      decoder: WalletHomeData.fromJson,
      encoder: (data) => data.toJson(),
      completenessResolver: (data) => data.balance.isConversionComplete
          ? CacheCompleteness.complete
          : CacheCompleteness.partial,
      missingFieldsResolver: (data) => data.balance.unconvertedCurrencies,
    );
  }

  /// Reads the locally cached Home payload for the given scope without hitting
  /// the network.
  Future<ResourceState<WalletHomeData>> readCachedHomeData({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
  }) {
    final scope = homeScope(
      accountId: accountId,
      fromDate: fromDate,
      toDate: toDate,
      displayCurrency: displayCurrency,
    );
    return _dataLayer.readLocal<WalletHomeData>(
      scope,
      WalletHomeData.fromJson,
    );
  }

  /// Opportunistically warms up Home cache for a single [accountId] scope at
  /// [RequestPriority.low] without disturbing active requests or UI state.
  Future<void> prefetchHomeData({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
    bool Function()? shouldContinue,
  }) async {
    if (runtimeType != WalletRepository) return;
    if (shouldContinue != null && !shouldContinue()) return;

    final scope = homeScope(
      accountId: accountId,
      fromDate: fromDate,
      toDate: toDate,
      displayCurrency: displayCurrency,
    );

    final cached = await _dataLayer.readLocal<WalletHomeData>(
      scope,
      WalletHomeData.fromJson,
    );
    if (cached.hasData && cached.freshness == ResourceFreshness.cachedFresh) {
      return;
    }
    if (shouldContinue != null && !shouldContinue()) return;

    try {
      await _dataLayer.coordinator.schedule<WalletHomeData>(
        key: scope.dedupKey,
        priority: RequestPriority.low,
        fetcher: () async {
          if (shouldContinue != null && !shouldContinue()) {
            throw StateError('Prefetch cancelled');
          }
          final fresh = await _fetchHomeDataFromApi(
            accountId: accountId,
            fromDate: fromDate,
            toDate: toDate,
          );
          final now = DateTime.now().toUtc();
          final completeness = fresh.balance.isConversionComplete
              ? CacheCompleteness.complete
              : CacheCompleteness.partial;
          await _dataLayer.store.write(
            scope,
            CacheEnvelope(
              userScope: scope.userScope,
              scopeKey: scope.storageKey,
              resource: scope.resource,
              accountId: scope.accountId,
              periodKey: scope.periodKey,
              displayCurrency: scope.displayCurrency,
              updatedAt: now,
              dirty: false,
              completeness: completeness,
              missingFields: fresh.balance.unconvertedCurrencies,
              data: fresh.toJson(),
            ),
          );
          return fresh;
        },
      );
    } catch (_) {
      // Background prefetch is opportunistic and must never surface errors.
    }
  }

  /// Sequentially prefetches at most [maxTargets] adjacent account Home scopes
  /// (concurrency = 1 for prefetch) using [RequestCoordinator] + [DataScope].
  Future<void> prefetchAdjacentHomeData({
    required List<int?> targetAccountIds,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
    bool Function()? shouldContinue,
    int maxTargets = 2,
  }) async {
    if (maxTargets <= 0 || targetAccountIds.isEmpty) return;

    final seen = <int?>{};
    final bounded = <int?>[];
    for (final id in targetAccountIds) {
      if (seen.add(id)) {
        bounded.add(id);
        if (bounded.length >= maxTargets) break;
      }
    }

    for (final accountId in bounded) {
      if (shouldContinue != null && !shouldContinue()) return;
      await prefetchHomeData(
        accountId: accountId,
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: displayCurrency,
        shouldContinue: shouldContinue,
      );
    }
  }

  Stream<ResourceState<TransactionListResponse>> loadTransactionsSwr({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.high,
    bool forceRefresh = false,
  }) {
    if (runtimeType != WalletRepository) {
      return _wrapFakeSwr(
        () => getTransactions(
          page: page,
          pageSize: pageSize,
          fromDate: fromDate,
          toDate: toDate,
          type: type,
          categoryId: categoryId,
          accountId: accountId,
          searchQuery: searchQuery,
          priority: priority,
        ),
      );
    }
    final scope = transactionsScope(
      page: page,
      pageSize: pageSize,
      fromDate: fromDate,
      toDate: toDate,
      type: type,
      categoryId: categoryId,
      accountId: accountId,
      searchQuery: searchQuery,
      displayCurrency: displayCurrency,
    );
    return _dataLayer.loadAndRefresh<TransactionListResponse>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => _fetchTransactionsFromApi(
        page: page,
        pageSize: pageSize,
        fromDate: fromDate,
        toDate: toDate,
        type: type,
        categoryId: categoryId,
        accountId: accountId,
        searchQuery: searchQuery,
      ),
      decoder: TransactionListResponse.fromJson,
      encoder: (data) => {
        'transactions': data.transactions.map((t) => t.toJson()).toList(),
        'totalCount': data.totalCount,
        'page': data.page,
        'pageSize': data.pageSize,
        'totalPages': data.totalPages,
        if (data.totalSpent != null) 'totalSpent': data.totalSpent,
        if (data.totalReceived != null) 'totalReceived': data.totalReceived,
        'unconvertedCurrencies': data.unconvertedCurrencies,
      },
      completenessResolver: (data) =>
          (data.unconvertedCurrencies.isNotEmpty ||
              data.totalSpent == null ||
              data.totalReceived == null)
          ? CacheCompleteness.partial
          : CacheCompleteness.complete,
      missingFieldsResolver: (data) => data.unconvertedCurrencies,
    );
  }

  /// Returns a complete cached transaction window, or null when a page is
  /// missing. Callers must not present a partial page as a full-period total.
  Future<List<WalletTransaction>?> readCachedTransactionWindow({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
    String? displayCurrency,
    int pageSize = 50,
  }) async {
    final transactions = <WalletTransaction>[];
    var page = 1;
    var totalPages = 1;
    int? expectedCount;
    do {
      final state = await _dataLayer.readLocal<TransactionListResponse>(
        transactionsScope(
          page: page,
          pageSize: pageSize,
          fromDate: fromDate,
          toDate: toDate,
          accountId: accountId,
          displayCurrency: displayCurrency,
        ),
        TransactionListResponse.fromJson,
      );
      final data = state.data;
      if (data == null) return null;
      if (data.page != page ||
          data.pageSize != pageSize ||
          (expectedCount != null && data.totalCount != expectedCount) ||
          (page > 1 && data.totalPages != totalPages)) {
        return null;
      }
      expectedCount ??= data.totalCount;
      transactions.addAll(data.transactions);
      totalPages = data.totalPages;
      page++;
    } while (page <= totalPages);
    return transactions;
  }

  Stream<ResourceState<BudgetDto>> loadBudgetSwr({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) {
    if (runtimeType != WalletRepository) {
      return _wrapFakeSwr(
        () => getBudget(
          month: month,
          year: year,
          tzOffsetMinutes: tzOffsetMinutes,
          priority: priority,
        ),
      );
    }
    final scope = budgetScope(
      month: month,
      year: year,
      tzOffsetMinutes: tzOffsetMinutes,
      displayCurrency: displayCurrency,
    );
    return _dataLayer.loadAndRefresh<BudgetDto>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => _fetchBudgetFromApi(
        month: month,
        year: year,
        tzOffsetMinutes: tzOffsetMinutes,
      ),
      decoder: BudgetDto.fromJson,
      encoder: (data) => data.toJson(),
    );
  }

  Stream<ResourceState<WalletSummary>> loadSummarySwr({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) {
    if (runtimeType != WalletRepository) {
      return _wrapFakeSwr(
        () => getSummary(
          fromDate: fromDate,
          toDate: toDate,
          accountId: accountId,
        ),
      );
    }
    final scope = summaryScope(
      fromDate: fromDate,
      toDate: toDate,
      accountId: accountId,
      displayCurrency: displayCurrency,
    );
    return _dataLayer.loadAndRefresh<WalletSummary>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => getSummary(
        fromDate: fromDate,
        toDate: toDate,
        accountId: accountId,
      ),
      decoder: WalletSummary.fromJson,
      encoder: (data) => data.toJson(),
    );
  }

  Stream<ResourceState<T>> _wrapFakeSwr<T>(Future<T> Function() fn) {
    late final StreamController<ResourceState<T>> controller;
    var cancelled = false;
    controller = StreamController<ResourceState<T>>(
      onListen: () async {
        if (!cancelled) {
          controller.add(ResourceState<T>.empty(isRefreshing: true));
        }
        try {
          final data = await fn();
          if (!cancelled && !controller.isClosed) {
            controller.add(
              ResourceState<T>(
                data: data,
                freshness: ResourceFreshness.liveFresh,
                isRefreshing: false,
                isOffline: false,
              ),
            );
          }
        } catch (e) {
          if (!cancelled && !controller.isClosed) {
            controller.add(
              ResourceState<T>(
                data: null,
                freshness: ResourceFreshness.none,
                isRefreshing: false,
                isOffline: NetworkErrorClassifier.isOfflineError(e),
                error: e,
              ),
            );
          }
        } finally {
          if (!controller.isClosed) {
            await controller.close();
          }
        }
      },
      onCancel: () {
        cancelled = true;
      },
    );
    return controller.stream;
  }

  bool get _useMock =>
      (AppConstants.useMockBackend || AppConstants.isTestingEnvironment) &&
      !_apiService.hasTestingDio;

  Future<WalletHomeData> getHomeData({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.critical,
  }) async {
    if (_useMock) {
      return MockBackendEngine.instance.getHomeData();
    }

    final scope = homeScope(
      accountId: accountId,
      fromDate: fromDate,
      toDate: toDate,
      displayCurrency: displayCurrency,
    );

    try {
      return await _dataLayer.fetchCoordinated<WalletHomeData>(
        dedupKey: scope.dedupKey,
        priority: priority,
        fetcher: () => _fetchHomeDataFromApi(
          accountId: accountId,
          fromDate: fromDate,
          toDate: toDate,
        ),
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load home data: $e');
    }
  }

  Future<WalletHomeData> _fetchHomeDataFromApi({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final queryParams = <String, dynamic>{};
    if (accountId != null) {
      queryParams['accountId'] = accountId;
    }
    if (fromDate != null) {
      queryParams['fromDate'] = fromDate.toUtc().toIso8601String();
    }
    if (toDate != null) {
      queryParams['toDate'] = toDate.toUtc().toIso8601String();
    }

    final response = await _apiService.get(
      ApiEndpoints.walletHome,
      queryParams: queryParams.isNotEmpty ? queryParams : null,
      requiresAuth: true,
    );
    return WalletHomeData.fromJson(response.data);
  }

  Future<WalletBalance> getBalance() async {
    if (_useMock) {
      return MockBackendEngine.instance.getBalance();
    }

    try {
      final response = await _apiService.get(
        ApiEndpoints.walletBalance,
        requiresAuth: true,
      );
      return WalletBalance.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load balance: $e');
    }
  }

  Future<TransactionListResponse> getTransactions({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    RequestPriority priority = RequestPriority.high,
  }) async {
    if (_useMock) {
      return MockBackendEngine.instance.getTransactions(
        page: page,
        pageSize: pageSize,
        fromDate: fromDate,
        toDate: toDate,
        type: type,
        categoryId: categoryId,
        searchQuery: searchQuery,
      );
    }

    final scope = transactionsScope(
      page: page,
      pageSize: pageSize,
      fromDate: fromDate,
      toDate: toDate,
      type: type,
      categoryId: categoryId,
      accountId: accountId,
      searchQuery: searchQuery,
    );

    try {
      return await _dataLayer.fetchCoordinated<TransactionListResponse>(
        dedupKey: scope.dedupKey,
        priority: priority,
        fetcher: () => _fetchTransactionsFromApi(
          page: page,
          pageSize: pageSize,
          fromDate: fromDate,
          toDate: toDate,
          type: type,
          categoryId: categoryId,
          accountId: accountId,
          searchQuery: searchQuery,
        ),
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load transactions: $e');
    }
  }

  Future<TransactionListResponse> _fetchTransactionsFromApi({
    required int page,
    required int pageSize,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
  }) async {
    final queryParams = <String, dynamic>{'page': page, 'pageSize': pageSize};

    if (fromDate != null) {
      queryParams['fromDate'] = fromDate.toIso8601String();
    }
    if (toDate != null) {
      queryParams['toDate'] = toDate.toIso8601String();
    }
    if (type != null && type.isNotEmpty) {
      queryParams['type'] = type;
    }
    if (categoryId != null) {
      queryParams['categoryId'] = categoryId;
    }
    if (accountId != null) {
      queryParams['accountId'] = accountId;
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      queryParams['searchQuery'] = searchQuery.trim();
    }

    final response = await _apiService.get(
      ApiEndpoints.walletTransactions,
      queryParams: queryParams,
      requiresAuth: true,
    );

    return TransactionListResponse.fromJson(response.data);
  }

  Future<WalletTransaction> addTransaction({
    int? voiceAnalysisId,
    String? title,
    String? description,
    required double amount,
    required String type,
    required int categoryId,
    int? accountId,
    int? toAccountId,
    double? transferFee,
    String? currency,
    double? exchangeRate,
    double? destinationAmount,
    DateTime? transactionDate,
    String? receiptImageUrl,
    int? recurringBillId,
    String? tags,
    bool isRecurring = false,
    String? recurringInterval,
  }) async {
    if (_useMock) {
      final created = await MockBackendEngine.instance.addTransaction(
        title: title,
        description: description,
        amount: amount,
        type: type,
        categoryId: categoryId,
        accountId: accountId,
        currency: currency,
        transactionDate: transactionDate,
        isRecurring: isRecurring,
      );
      await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        accountId: accountId ?? created.accountId,
        toAccountId: toAccountId ?? created.toAccountId,
        transactionDate: transactionDate ?? created.transactionDate,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.created,
          transaction: created,
        ),
      );
      return created;
    }

    try {
      final body = <String, dynamic>{
        'amount': amount,
        'type': type,
        'categoryId': categoryId,
      };
      if (voiceAnalysisId != null) body['voiceAnalysisId'] = voiceAnalysisId;
      if (title != null && title.isNotEmpty) {
        body['title'] = title;
      }
      if (description != null && description.isNotEmpty) {
        body['description'] = description;
      }
      if (accountId != null) {
        body['accountId'] = accountId;
      }
      if (toAccountId != null) {
        body['toAccountId'] = toAccountId;
      }
      if (transferFee != null) {
        body['transferFee'] = transferFee;
      }
      if (currency != null) {
        body['currency'] = currency;
      }
      if (exchangeRate != null) {
        body['exchangeRate'] = exchangeRate;
      }
      if (destinationAmount != null) {
        body['destinationAmount'] = destinationAmount;
      }
      if (receiptImageUrl != null) {
        body['receiptImageUrl'] = receiptImageUrl;
      }
      if (recurringBillId != null) {
        body['recurringBillId'] = recurringBillId;
      }
      if (tags != null) {
        body['tags'] = tags;
      }
      body['isRecurring'] = isRecurring;
      if (recurringInterval != null) {
        body['recurringInterval'] = recurringInterval;
      }
      if (transactionDate != null) {
        body['transactionDate'] = transactionDate.toUtc().toIso8601String();
      }

      final response = await _apiService.post(
        ApiEndpoints.walletAddTransaction,
        body,
        requiresAuth: true,
      );

      final created = WalletTransaction.fromJson(response.data);
      await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        accountId: accountId ?? created.accountId,
        toAccountId: toAccountId ?? created.toAccountId,
        transactionDate: transactionDate ?? created.transactionDate,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.created,
          transaction: created,
        ),
      );
      return created;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to add transaction: $e');
    }
  }

  Future<WalletTransaction> updateTransaction(
    int transactionId, {
    String? title,
    String? description,
    required double amount,
    required String type,
    int? categoryId,
    int? accountId,
    int? toAccountId,
    double? transferFee,
    String? currency,
    double? exchangeRate,
    double? destinationAmount,
    DateTime? transactionDate,
    String? receiptImageUrl,
    int? recurringBillId,
    String? tags,
    bool isRecurring = false,
    String? recurringInterval,
    DateTime? recurringEndDate,
    int? previousAccountId,
    int? previousToAccountId,
    DateTime? previousTransactionDate,
  }) async {
    if (_useMock) {
      final updated = await MockBackendEngine.instance.updateTransaction(
        id: transactionId,
        title: title,
        description: description,
        amount: amount,
        type: type,
        categoryId: categoryId ?? 0,
        accountId: accountId,
        currency: currency,
        transactionDate: transactionDate,
      );
      await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        accountId: accountId ?? updated.accountId,
        toAccountId: toAccountId ?? updated.toAccountId,
        transactionDate: transactionDate ?? updated.transactionDate,
        previousAccountId: previousAccountId,
        previousToAccountId: previousToAccountId,
        previousTransactionDate: previousTransactionDate,
        allAccountsAndPeriods:
            previousAccountId == null && previousTransactionDate == null,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.updated,
          transaction: updated,
          previousAccountId: previousAccountId,
          previousToAccountId: previousToAccountId,
          previousDate: previousTransactionDate,
        ),
      );
      return updated;
    }

    try {
      final body = <String, dynamic>{
        'title': title,
        'amount': amount,
        'type': type,
        if (categoryId != null) 'categoryId': categoryId,
        'isRecurring': isRecurring,
      };

      if (description != null && description.isNotEmpty) {
        body['description'] = description;
      }
      if (accountId != null) {
        body['accountId'] = accountId;
      }
      if (toAccountId != null) {
        body['toAccountId'] = toAccountId;
      }
      if (transferFee != null) {
        body['transferFee'] = transferFee;
      }
      if (currency != null) {
        body['currency'] = currency;
      }
      if (exchangeRate != null) {
        body['exchangeRate'] = exchangeRate;
      }
      if (destinationAmount != null) {
        body['destinationAmount'] = destinationAmount;
      }
      if (receiptImageUrl != null) {
        body['receiptImageUrl'] = receiptImageUrl;
      }
      if (recurringBillId != null) {
        body['recurringBillId'] = recurringBillId;
      }
      if (tags != null) {
        body['tags'] = tags;
      }
      if (transactionDate != null) {
        body['transactionDate'] = transactionDate.toUtc().toIso8601String();
      }
      if (recurringInterval != null) {
        body['recurringInterval'] = recurringInterval;
      }
      if (recurringEndDate != null) {
        body['recurringEndDate'] = recurringEndDate.toUtc().toIso8601String();
      }

      final response = await _apiService.put(
        '${ApiEndpoints.walletUpdateTransaction}/$transactionId',
        body,
        requiresAuth: true,
      );

      final updated = WalletTransaction.fromJson(response.data);
      await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        accountId: accountId ?? updated.accountId,
        toAccountId: toAccountId ?? updated.toAccountId,
        transactionDate: transactionDate ?? updated.transactionDate,
        previousAccountId: previousAccountId,
        previousToAccountId: previousToAccountId,
        previousTransactionDate: previousTransactionDate,
        allAccountsAndPeriods:
            previousAccountId == null && previousTransactionDate == null,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.updated,
          transaction: updated,
          previousAccountId: previousAccountId,
          previousToAccountId: previousToAccountId,
          previousDate: previousTransactionDate,
        ),
      );
      return updated;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update transaction: $e');
    }
  }

  Future<WalletTransaction> updateBalanceAdjustmentMetadata(
    WalletTransaction original, {
    required String title,
    required String description,
    required DateTime transactionDate,
  }) async {
    if (!original.isBalanceAdjustment) {
      throw ArgumentError('Transaction is not a balance adjustment');
    }
    final WalletTransaction updated;
    try {
      updated = _useMock
          ? await MockBackendEngine.instance.updateBalanceAdjustmentMetadata(
              id: original.id,
              title: title,
              description: description,
              transactionDate: transactionDate,
            )
          : WalletTransaction.fromJson(
              (await _apiService.put(
                ApiEndpoints.walletAdjustmentMetadata(original.id),
                {
                  'title': title.trim(),
                  'description': description.trim(),
                  'transactionDate': transactionDate.toUtc().toIso8601String(),
                },
                requiresAuth: true,
              ))
                  .data,
            );
    } on DioException catch (error) {
      throw Exception(ApiErrorHandler.getErrorMessage(error));
    }
    await _dataLayer.invalidation.invalidateAfterTransactionMutation(
      userScope: _currentUserScope,
      accountId: updated.accountId,
      toAccountId: updated.toAccountId,
      transactionDate: updated.transactionDate,
      previousAccountId: original.accountId,
      previousToAccountId: original.toAccountId,
      previousTransactionDate: original.transactionDate,
    );
    WalletDataSyncService.notifyTransactionMutation(
      WalletDataMutationEvent(
        kind: WalletMutationKind.updated,
        transaction: updated,
        previousAccountId: original.accountId,
        previousToAccountId: original.toAccountId,
        previousDate: original.transactionDate,
      ),
    );
    return updated;
  }

  Future<bool> transferFunds({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    double transferFee = 0.0,
    String? notes,
  }) async {
    if (_useMock) return true;

    try {
      final body = <String, dynamic>{
        'fromAccountId': fromAccountId,
        'toAccountId': toAccountId,
        'amount': amount,
        'transferFee': transferFee,
      };
      if (notes != null && notes.isNotEmpty) {
        body['notes'] = notes;
      }

      await _apiService.post(
        ApiEndpoints.walletTransfer,
        body,
        requiresAuth: true,
      );

      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        accountId: fromAccountId,
        toAccountId: toAccountId,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.transfer,
          previousAccountId: fromAccountId,
          previousToAccountId: toAccountId,
        ),
      );
      return true;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to transfer funds: $e');
    }
  }

  Future<VoiceExpenseResult> parseVoiceText(
    String text, {
    String language = 'ar',
    String? clientRequestId,
  }) async {
    try {
      final body = <String, dynamic>{
        'text': text,
        'language': language,
      };
      if (clientRequestId != null && clientRequestId.isNotEmpty) {
        body['clientRequestId'] = clientRequestId;
      }
      final response = await _apiService.post(
        ApiEndpoints.walletVoiceParse,
        body,
        requiresAuth: true,
      );
      return VoiceExpenseResult.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to parse voice text: $e');
    }
  }

  Future<bool> deleteTransaction(int transactionId) async {
    if (_useMock) {
      await MockBackendEngine.instance.deleteTransaction(transactionId);
      await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        allAccountsAndPeriods: true,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.deleted,
          deletedTransactionId: transactionId,
        ),
      );
      return true;
    }

    try {
      final response = await _apiService.delete(
        '${ApiEndpoints.walletDeleteTransaction}/$transactionId',
        requiresAuth: true,
      );
      if (response.statusCode == 204 || response.statusCode == 200) {
        await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
        await _dataLayer.invalidation.invalidateAfterTransactionMutation(
          userScope: _currentUserScope,
          allAccountsAndPeriods: true,
        );
        WalletDataSyncService.notifyTransactionMutation(
          WalletDataMutationEvent(
            kind: WalletMutationKind.deleted,
            deletedTransactionId: transactionId,
          ),
        );
        return true;
      }
      await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
      await _dataLayer.invalidation.invalidateAfterTransactionMutation(
        userScope: _currentUserScope,
        allAccountsAndPeriods: true,
      );
      WalletDataSyncService.notifyTransactionMutation(
        WalletDataMutationEvent(
          kind: WalletMutationKind.deleted,
          deletedTransactionId: transactionId,
        ),
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 204 || e.response?.statusCode == 200) {
        await WalletCacheService.invalidateScopedBudget(userScope: _currentUserScope);
        await _dataLayer.invalidation.invalidateAfterTransactionMutation(
          userScope: _currentUserScope,
          allAccountsAndPeriods: true,
        );
        WalletDataSyncService.notifyTransactionMutation(
          WalletDataMutationEvent(
            kind: WalletMutationKind.deleted,
            deletedTransactionId: transactionId,
          ),
        );
        return true;
      }
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to delete transaction: $e');
    }
  }

  Future<BudgetDto> getBudget({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    if (_useMock) {
      return MockBackendEngine.instance.getBudget();
    }

    final scope = budgetScope(
      month: month,
      year: year,
      tzOffsetMinutes: tzOffsetMinutes,
    );

    try {
      return await _dataLayer.fetchCoordinated<BudgetDto>(
        dedupKey: scope.dedupKey,
        priority: priority,
        fetcher: () => _fetchBudgetFromApi(
          month: month,
          year: year,
          tzOffsetMinutes: tzOffsetMinutes,
        ),
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load budget: $e');
    }
  }

  Future<BudgetDto> _fetchBudgetFromApi({
    int? month,
    int? year,
    int? tzOffsetMinutes,
  }) async {
    final queryParams = <String, dynamic>{
      'tzOffsetMinutes':
          tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
    };
    if (month != null) queryParams['month'] = month;
    if (year != null) queryParams['year'] = year;

    final response = await _apiService.get(
      ApiEndpoints.budget,
      queryParams: queryParams,
      requiresAuth: true,
    );
    return BudgetDto.fromJson(response.data);
  }

  Future<void> updateMonthlyBudget(
    double monthlyBudget, {
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
    int? tzOffsetMinutes,
  }) async {
    if (_useMock) {
      return MockBackendEngine.instance.updateMonthlyBudget(monthlyBudget);
    }

    try {
      await _apiService.put(ApiEndpoints.budget, {
        'monthlyBudget': monthlyBudget,
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        'scope': scope.apiValue,
        'tzOffsetMinutes':
            tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
      }, requiresAuth: true);
      await _dataLayer.invalidation.invalidateAfterBudgetMutation(
        userScope: _currentUserScope,
        year: year,
        month: month,
        allMonths: scope != BudgetApplyScope.thisMonth,
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update monthly budget: $e');
    }
  }

  Future<void> updateCategoryBudget(
    int categoryId,
    double budget, {
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
    int? tzOffsetMinutes,
  }) async {
    if (_useMock) {
      return MockBackendEngine.instance.updateCategoryBudget(
        categoryId,
        budget,
      );
    }

    try {
      await _apiService.put(ApiEndpoints.budgetCategory, {
        'categoryId': categoryId,
        'budget': budget,
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        'scope': scope.apiValue,
        'tzOffsetMinutes':
            tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
      }, requiresAuth: true);
      await _dataLayer.invalidation.invalidateAfterBudgetMutation(
        userScope: _currentUserScope,
        year: year,
        month: month,
        allMonths: scope != BudgetApplyScope.thisMonth,
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update category budget: $e');
    }
  }

  Future<void> updateGroupBudget(
    String groupId,
    double budget, {
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
    int? tzOffsetMinutes,
  }) async {
    if (_useMock) return;

    try {
      await _apiService.put(ApiEndpoints.budgetGroup, {
        'groupId': groupId,
        'budget': budget,
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        'scope': scope.apiValue,
        'tzOffsetMinutes':
            tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
      }, requiresAuth: true);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update group budget: $e');
    }
  }

  Future<int> applyBudgetCategoryMutation({
    int? categoryId,
    String? nameAr,
    String? nameEn,
    bool changeGroup = false,
    String? groupId,
    double? categoryBudget,
    String? groupBudgetGroupId,
    double? groupBudget,
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
  }) async {
    if (_useMock) {
      final id =
          categoryId ??
          (await MockBackendEngine.instance.createCategory(
            nameAr!,
            nameEn!,
          )).id;
      if (categoryId != null && nameAr != null && nameEn != null) {
        await MockBackendEngine.instance.updateCategory(id, nameAr, nameEn);
      }
      if (changeGroup) {
        await CategoryGroupService.assignCategoryToGroup(id, groupId);
      }
      if (categoryBudget != null) {
        await updateCategoryBudget(
          id,
          categoryBudget,
          month: month,
          year: year,
          scope: scope,
        );
      }
      if (groupBudget != null && groupBudgetGroupId != null) {
        await updateGroupBudget(
          groupBudgetGroupId,
          groupBudget,
          month: month,
          year: year,
          scope: scope,
        );
      }
      return id;
    }

    try {
      final response = await _apiService
          .post(ApiEndpoints.budgetCategoryMutation, {
            if (categoryId != null) 'categoryId': categoryId,
            if (nameAr != null) 'nameAr': nameAr,
            if (nameEn != null) 'nameEn': nameEn,
            'changeGroup': changeGroup,
            'groupId': groupId,
            if (categoryBudget != null) 'categoryBudget': categoryBudget,
            if (groupBudgetGroupId != null)
              'groupBudgetGroupId': groupBudgetGroupId,
            if (groupBudget != null) 'groupBudget': groupBudget,
            if (month != null) 'month': month,
            if (year != null) 'year': year,
            'scope': scope.apiValue,
            'tzOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
          }, requiresAuth: true);
      return (response.data['categoryId'] as num).toInt();
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<BillingCyclePreviewDto> getBillingCyclePreview({
    int startDay = 1,
    int? tzOffsetMinutes,
  }) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.budgetBillingCyclePreview,
        queryParams: {
          'startDay': startDay,
          'tzOffsetMinutes':
              tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
        },
        requiresAuth: true,
      );
      return BillingCyclePreviewDto.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to preview billing cycle: $e');
    }
  }

  Future<BillingCyclePreviewDto> updateBillingCycle({
    required int startDay,
    required bool startNow,
    int? tzOffsetMinutes,
  }) async {
    try {
      final response = await _apiService.put(ApiEndpoints.budgetBillingCycle, {
        'startDay': startDay,
        'startNow': startNow,
        'tzOffsetMinutes':
            tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
      }, requiresAuth: true);
      return BillingCyclePreviewDto.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to update billing cycle: $e');
    }
  }

  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    if (_useMock) {
      return MockBackendEngine.instance.getSummary(
        fromDate: fromDate,
        toDate: toDate,
        accountId: accountId,
      );
    }

    try {
      final response = await _apiService.get(
        ApiEndpoints.walletSummary,
        queryParams: {
          'fromDate': fromDate.toUtc().toIso8601String(),
          'toDate': toDate.toUtc().toIso8601String(),
          if (accountId != null) 'accountId': accountId,
        },
        requiresAuth: true,
      );

      return WalletSummary.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Failed to load summary: $e');
    }
  }
}
