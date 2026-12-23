import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/mock_backend_engine.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CategoryRepository {
  final ApiService _apiService = ApiService();
  final SharedDataLayer _dataLayer;

  CategoryRepository({SharedDataLayer? dataLayer})
      : _dataLayer = dataLayer ?? SharedDataLayer.instance;

  static List<Category>? _cachedCategories;
  static String? _cachedScope;
  static List<Category>? get cachedCategories =>
      _cachedScope == WalletCacheService.resolveCurrentUserScope()
          ? _cachedCategories
          : null;
  static set cachedCategories(List<Category>? value) {
    _cachedScope = WalletCacheService.resolveCurrentUserScope();
    _cachedCategories = value;
  }

  String get _cacheKey =>
      'wallet_categories_${WalletCacheService.resolveCurrentUserScope()}';

  Future<List<Category>?> getCachedCategories() async {
    if (cachedCategories != null) return cachedCategories;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final categories = decoded
          .map((item) => Category.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
      cachedCategories = List<Category>.unmodifiable(categories);
      return categories;
    } catch (_) {
      return null;
    }
  }

  bool get _useMock =>
      (AppConstants.useMockBackend || AppConstants.isTestingEnvironment) &&
      !_apiService.hasTestingDio;

  DataScope categoriesScope() => DataScope(
        userScope: WalletCacheService.resolveCurrentUserScope(),
        resource: 'categories',
      );

  Stream<ResourceState<List<Category>>> loadCategoriesSwr({
    RequestPriority priority = RequestPriority.high,
    bool forceRefresh = false,
  }) {
    final scope = categoriesScope();
    return _dataLayer.loadAndRefresh<List<Category>>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: _fetchCategoriesFromApi,
      decoder: (json) {
        final raw = json['items'] as List<dynamic>? ?? const [];
        return raw
            .whereType<Map<String, dynamic>>()
            .map(Category.fromJson)
            .toList(growable: false);
      },
      encoder: (items) => {
        'items': items.map((c) => c.toJson()).toList(growable: false),
      },
      legacyFallback: () async {
        final legacy = await getCachedCategories();
        if (legacy == null) return null;
        return {
          'items': legacy.map((c) => c.toJson()).toList(growable: false),
        };
      },
    );
  }

  Future<List<Category>> _fetchCategoriesFromApi() async {
    if (_useMock) {
      return MockBackendEngine.instance.getCategories();
    }

    final scope = WalletCacheService.resolveCurrentUserScope();
    final response = await _apiService.get(
      ApiEndpoints.categories,
      requiresAuth: true,
    );
    final List data = response.data;
    final cats = data.map((json) => Category.fromJson(json)).toList();
    if (scope == WalletCacheService.resolveCurrentUserScope()) {
      cachedCategories = List<Category>.unmodifiable(cats);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode(cats.map((c) => c.toJson()).toList()),
      );
    }
    return cats;
  }

  Future<List<Category>> getAllCategories() async {
    try {
      return await _fetchCategoriesFromApi();
    } on DioException catch (e) {
      final cached = await getCachedCategories();
      if (cached != null) return cached;
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    } catch (e) {
      final cached = await getCachedCategories();
      if (cached != null) return cached;
      throw Exception('Failed to load categories: $e');
    }
  }

  bool get _isAr {
    try {
      return SharedPrefs.getStringValue(AppConstants.appLanguageKey) == 'ar';
    } catch (_) {
      return false;
    }
  }

  Future<void> _ensureOnlineForMutation() async {
    if (_useMock || _apiService.hasTestingDio) return;
    try {
      final results = await Connectivity().checkConnectivity();
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      if (!hasNetwork) {
        throw Exception(OfflineSessionService.formatOfflineMutationError(_isAr));
      }
    } catch (e) {
      if (e is Exception &&
          e.toString().contains(
            OfflineSessionService.formatOfflineMutationError(_isAr),
          )) {
        rethrow;
      }
    }
  }

  Future<List<Category>?> _readCurrentCachedList(DataScope scope) async {
    final local = await _dataLayer.readLocal<List<Category>>(
      scope,
      (json) {
        final raw = json['items'] as List<dynamic>? ?? const [];
        return raw
            .whereType<Map<String, dynamic>>()
            .map(Category.fromJson)
            .toList(growable: false);
      },
      legacyFallback: () async {
        final legacy = await getCachedCategories();
        if (legacy == null) return null;
        return {
          'items': legacy.map((c) => c.toJson()).toList(growable: false),
        };
      },
    );
    return local.hasData ? local.data : await getCachedCategories();
  }

  Future<void> _syncCacheAfterMutation({
    required DataScope scope,
    required List<Category> updatedList,
  }) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    final unmodifiable = List<Category>.unmodifiable(updatedList);
    cachedCategories = unmodifiable;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(unmodifiable.map((c) => c.toJson()).toList()),
    );
    await _dataLayer.store.write(
      scope,
      CacheEnvelope(
        userScope: scope.userScope,
        scopeKey: scope.storageKey,
        resource: scope.resource,
        accountId: scope.accountId,
        periodKey: scope.periodKey,
        displayCurrency: scope.displayCurrency,
        updatedAt: DateTime.now().toUtc(),
        dirty: false,
        completeness: CacheCompleteness.complete,
        data: {
          'items': unmodifiable.map((c) => c.toJson()).toList(growable: false),
        },
      ),
    );
    await _invalidateAffectedScopes(userScope);
    WalletDataSyncService.notifyDataChanged();
  }

  Future<void> _invalidateAffectedScopes(String userScope) async {
    final normalizedUser = DataScope.sanitizeSegment(
      userScope,
      fallback: 'guest',
    );
    await _dataLayer.store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'home',
    );
    await _dataLayer.store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'summary',
    );
    await _dataLayer.store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'budget',
    );
    await _dataLayer.store.markDirtyMatching(
      userScope: normalizedUser,
      resource: 'transactions',
    );
  }

  Future<Category> createCategory(String nameAr, String nameEn, {String? keywords}) async {
    if (_useMock) {
      return MockBackendEngine.instance.createCategory(nameAr, nameEn, keywords: keywords);
    }

    await _ensureOnlineForMutation();
    final scope = categoriesScope();
    try {
      final response = await _apiService.post(ApiEndpoints.categories, {
        'nameAr': nameAr,
        'nameEn': nameEn,
        if (keywords != null) 'keywords': keywords,
      }, requiresAuth: true);
      final created = Category.fromJson(response.data);
      final existing = await _readCurrentCachedList(scope) ?? const <Category>[];
      final next = [
        ...existing.where((c) => c.id != created.id),
        created,
      ];
      await _syncCacheAfterMutation(scope: scope, updatedList: next);
      return created;
    } on DioException catch (e) {
      if (NetworkErrorClassifier.isOfflineError(e)) {
        throw Exception(OfflineSessionService.formatOfflineMutationError(_isAr));
      }
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<Category> updateCategory(int id, String nameAr, String nameEn, {String? keywords}) async {
    if (_useMock) {
      return MockBackendEngine.instance.updateCategory(id, nameAr, nameEn, keywords: keywords);
    }

    await _ensureOnlineForMutation();
    final scope = categoriesScope();
    try {
      final response = await _apiService.put(
        '${ApiEndpoints.categoryById}$id',
        {
          'id': id,
          'nameAr': nameAr,
          'nameEn': nameEn,
          if (keywords != null) 'keywords': keywords,
        },
        requiresAuth: true,
      );
      final updated = Category.fromJson(response.data);
      final existing = await _readCurrentCachedList(scope);
      if (existing != null) {
        final next = existing
            .map((c) => c.id == updated.id ? updated : c)
            .toList(growable: false);
        await _syncCacheAfterMutation(scope: scope, updatedList: next);
      } else {
        cachedCategories = null;
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_cacheKey);
        await _dataLayer.store.markDirtyMatching(
          userScope: scope.userScope,
          resource: 'categories',
        );
        await _invalidateAffectedScopes(
          WalletCacheService.resolveCurrentUserScope(),
        );
        WalletDataSyncService.notifyDataChanged();
      }
      return updated;
    } on DioException catch (e) {
      if (NetworkErrorClassifier.isOfflineError(e)) {
        throw Exception(OfflineSessionService.formatOfflineMutationError(_isAr));
      }
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<void> deleteCategory(int id) async {
    if (_useMock) {
      return MockBackendEngine.instance.deleteCategory(id);
    }

    await _ensureOnlineForMutation();
    final scope = categoriesScope();
    try {
      await _apiService.delete(
        '${ApiEndpoints.categoryById}$id',
        requiresAuth: true,
      );
      final existing = await _readCurrentCachedList(scope);
      if (existing != null) {
        final next = existing.where((c) => c.id != id).toList(growable: false);
        await _syncCacheAfterMutation(scope: scope, updatedList: next);
      } else {
        cachedCategories = null;
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_cacheKey);
        await _dataLayer.store.markDirtyMatching(
          userScope: scope.userScope,
          resource: 'categories',
        );
        await _invalidateAffectedScopes(
          WalletCacheService.resolveCurrentUserScope(),
        );
        WalletDataSyncService.notifyDataChanged();
      }
    } on DioException catch (e) {
      if (NetworkErrorClassifier.isOfflineError(e)) {
        throw Exception(OfflineSessionService.formatOfflineMutationError(_isAr));
      }
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }
}
