import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';

/// Classifies errors to determine whether the network/connectivity is unavailable.
class NetworkErrorClassifier {
  static bool isOfflineError(Object error) {
    if (ApiErrorHandler.isNetworkError(error)) return true;
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException) {
      return true;
    }
    if (error is DioException) {
      if (error.error is SocketException || error.error is TimeoutException) {
        return true;
      }
      if (error.type == DioExceptionType.unknown && error.response == null) {
        return true;
      }
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('no internet connection') ||
        msg.contains('connection timed out') ||
        msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused');
  }
}

/// Precise invalidation policy after successful server mutations.
///
/// Never queues offline financial writes; always leaves the server as the
/// source of truth and marks/clears only affected user & scope entries.
class CacheInvalidationPolicy {
  final LocalCacheStore _store;

  CacheInvalidationPolicy(this._store);

  Future<void> invalidateAfterTransactionMutation({
    required String userScope,
    int? accountId,
    int? toAccountId,
    DateTime? transactionDate,
    int? previousAccountId,
    int? previousToAccountId,
    DateTime? previousTransactionDate,
    bool allAccountsAndPeriods = false,
  }) async {
    final normalizedUser = DataScope.sanitizeSegment(
      userScope,
      fallback: 'guest',
    );
    final affectedAccounts = <String>{
      'all',
      if (accountId != null) accountId.toString(),
      if (toAccountId != null) toAccountId.toString(),
      if (previousAccountId != null) previousAccountId.toString(),
      if (previousToAccountId != null) previousToAccountId.toString(),
    };
    final localDate = transactionDate?.toLocal();
    final prevLocalDate = previousTransactionDate?.toLocal();
    final affectedDates = <DateTime>[
      if (transactionDate != null) transactionDate,
      if (previousTransactionDate != null) previousTransactionDate,
    ];
    final monthPeriods = <String>{
      if (!allAccountsAndPeriods && localDate != null)
        '${localDate.year}_${localDate.month.toString().padLeft(2, '0')}',
      if (!allAccountsAndPeriods && prevLocalDate != null)
        '${prevLocalDate.year}_${prevLocalDate.month.toString().padLeft(2, '0')}',
    };

    if (allAccountsAndPeriods) {
      // An edit without prior scope or a delete has no old scope; dirty all.
      await _store.markDirtyMatching(
        userScope: normalizedUser,
        resource: 'home',
      );
      await _store.markDirtyMatching(
        userScope: normalizedUser,
        resource: 'transactions',
      );
      await _store.markDirtyMatching(
        userScope: normalizedUser,
        resource: 'summary',
      );
    } else {
      for (final acc in affectedAccounts) {
        if (affectedDates.isEmpty) {
          await _store.markDirtyMatching(
            userScope: normalizedUser,
            resource: 'home',
            accountId: acc,
          );
          await _store.markDirtyMatching(
            userScope: normalizedUser,
            resource: 'summary',
            accountId: acc,
          );
        } else {
          for (final dt in affectedDates) {
            await _store.markDirtyMatching(
              userScope: normalizedUser,
              resource: 'home',
              accountId: acc,
              affectedDate: dt,
            );
            await _store.markDirtyMatching(
              userScope: normalizedUser,
              resource: 'summary',
              accountId: acc,
              affectedDate: dt,
            );
          }
        }
        await _store.markDirtyMatching(
          userScope: normalizedUser,
          resource: 'transactions',
          accountId: acc,
        );
      }
    }

    if (monthPeriods.isEmpty) {
      await _store.markDirtyMatching(
        userScope: normalizedUser,
        resource: 'budget',
      );
    } else {
      for (final monthPeriod in monthPeriods) {
        await _store.markDirtyMatching(
          userScope: normalizedUser,
          resource: 'budget',
          periodKey: monthPeriod,
        );
      }
    }
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'wealth_snapshot',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'wealth_history',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'insights',
    );

    // Bridge to legacy cache until all screens migrate to SharedDataLayer.
    await WalletCacheService.markWealthDirty(userScope: normalizedUser);
  }

  Future<void> invalidateAfterAccountMutation({
    required String userScope,
    int? accountId,
  }) async {
    final normalizedUser = DataScope.sanitizeSegment(
      userScope,
      fallback: 'guest',
    );
    await _store.markDirtyMatching(userScope: normalizedUser, resource: 'home');
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'summary',
    );
    if (accountId != null) {
      await _store.markDirtyMatching(
        userScope: normalizedUser,
        resource: 'account_details',
        accountId: accountId.toString(),
      );
    }
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'wealth_snapshot',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'wealth_history',
    );
    await WalletCacheService.markWealthDirty(userScope: normalizedUser);
  }

  Future<void> invalidateAfterBudgetMutation({
    required String userScope,
    int? year,
    int? month,
    bool allMonths = false,
  }) async {
    final normalizedUser = DataScope.sanitizeSegment(
      userScope,
      fallback: 'guest',
    );
    final periodKey = (!allMonths && year != null && month != null)
        ? '${year}_${month.toString().padLeft(2, '0')}'
        : null;
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'budget',
      periodKey: periodKey,
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'home',
      periodKey: periodKey,
    );
  }

  Future<void> invalidateAfterDetailMutation({
    required String userScope,
    required String resource,
    required String accountId,
  }) async {
    final normalizedUser = DataScope.sanitizeSegment(
      userScope,
      fallback: 'guest',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: resource,
      accountId: accountId,
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'account_details',
      accountId: accountId,
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'home',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'transactions',
      accountId: accountId,
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'transactions',
      accountId: 'all',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'summary',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'wealth_snapshot',
    );
    await _store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'wealth_history',
    );
    await WalletCacheService.markWealthDirty(userScope: normalizedUser);
  }

  Future<void> invalidateAllForUser(String userScope) async {
    await _store.clearUser(userScope);
  }
}

/// Shared data & cache layer providing:
/// - Scoped persistent local storage ([LocalCacheStore])
/// - Immediate local read + background refresh (SWR)
/// - Deduplication, priority queue & concurrency limit ([RequestCoordinator])
/// - Precise post-mutation invalidation ([CacheInvalidationPolicy])
class SharedDataLayer {
  static SharedDataLayer instance = SharedDataLayer();

  final LocalCacheStore store;
  final RequestCoordinator coordinator;
  late final CacheInvalidationPolicy invalidation;

  SharedDataLayer({LocalCacheStore? store, RequestCoordinator? coordinator})
    : store = store ?? SharedPrefsLocalCacheStore(),
      coordinator = coordinator ?? RequestCoordinator(maxConcurrent: 3) {
    invalidation = CacheInvalidationPolicy(this.store);
  }

  /// Reads the current local cache snapshot for [scope] without hitting the network.
  Future<ResourceState<T>> readLocal<T>(
    DataScope scope,
    T Function(Map<String, dynamic>) decoder, {
    Duration? ttl,
    Future<Map<String, dynamic>?> Function()? legacyFallback,
  }) async {
    final envelope = await store.read(scope);
    if (envelope != null) {
      try {
        final decoded = decoder(envelope.data);
        final isStale = envelope.dirty || envelope.isExpired(ttl);
        return ResourceState<T>(
          data: decoded,
          freshness: isStale
              ? ResourceFreshness.cachedStale
              : ResourceFreshness.cachedFresh,
          isRefreshing: false,
          isOffline: false,
          completeness: envelope.completeness,
          updatedAt: envelope.updatedAt,
          missingFields: envelope.missingFields,
        );
      } catch (_) {
        // Corrupt local payload; treat as empty so network can recover.
      }
    }

    if (legacyFallback != null) {
      try {
        final legacyJson = await legacyFallback();
        if (legacyJson != null) {
          final decoded = decoder(legacyJson);
          return ResourceState<T>(
            data: decoded,
            freshness: ResourceFreshness.cachedStale,
            isRefreshing: false,
            isOffline: false,
            completeness: CacheCompleteness.unknown,
            updatedAt: null,
          );
        }
      } catch (_) {}
    }

    return ResourceState<T>.empty();
  }

  /// Immediately emits cached data if available, then refreshes from [fetcher]
  /// via [RequestCoordinator] and persists the new [CacheEnvelope].
  Stream<ResourceState<T>> loadAndRefresh<T>({
    required DataScope scope,
    required Future<T> Function() fetcher,
    required T Function(Map<String, dynamic>) decoder,
    required Map<String, dynamic> Function(T) encoder,
    CacheCompleteness Function(T)? completenessResolver,
    List<String> Function(T)? missingFieldsResolver,
    RequestPriority priority = RequestPriority.normal,
    Duration? ttl,
    bool forceRefresh = false,
    Future<Map<String, dynamic>?> Function()? legacyFallback,
  }) async* {
    var current = forceRefresh
        ? ResourceState<T>.empty(isRefreshing: true)
        : await readLocal<T>(
            scope,
            decoder,
            ttl: ttl,
            legacyFallback: legacyFallback,
          );

    if (current.hasData) {
      current = current.copyWith(isRefreshing: true, clearError: true);
    } else {
      current = ResourceState<T>.empty(isRefreshing: true);
    }
    yield current;

    try {
      final fresh = await coordinator.schedule<T>(
        key: scope.dedupKey,
        fetcher: fetcher,
        priority: priority,
      );
      final now = DateTime.now().toUtc();
      final completeness =
          completenessResolver?.call(fresh) ?? CacheCompleteness.complete;
      final missingFields =
          missingFieldsResolver?.call(fresh) ?? const <String>[];

      await store.write(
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
          missingFields: missingFields,
          data: encoder(fresh),
        ),
      );

      yield ResourceState<T>(
        data: fresh,
        freshness: ResourceFreshness.liveFresh,
        isRefreshing: false,
        isOffline: false,
        completeness: completeness,
        updatedAt: now,
        missingFields: missingFields,
      );
    } catch (error) {
      final offline = NetworkErrorClassifier.isOfflineError(error);
      if (current.hasData) {
        yield current.copyWith(
          isRefreshing: false,
          isOffline: offline,
          error: error,
        );
      } else {
        yield ResourceState<T>.empty(
          isRefreshing: false,
          isOffline: offline,
          error: error,
        );
      }
    }
  }

  /// Coordinates a single deduplicated, prioritized fetch without changing
  /// caller's existing model/cache flow.
  Future<T> fetchCoordinated<T>({
    required String dedupKey,
    required Future<T> Function() fetcher,
    RequestPriority priority = RequestPriority.normal,
  }) {
    return coordinator.schedule<T>(
      key: dedupKey,
      fetcher: fetcher,
      priority: priority,
    );
  }
}
