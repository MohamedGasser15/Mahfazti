import 'dart:convert';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WalletCacheService {
  static const String _summaryKey = 'cache_summary';
  static const String _homeKey = 'cache_home';
  static const String _budgetKey = 'cache_budget';
  static const String _budgetScopedPrefix = 'cache_budget_v2_';
  static const String _transactionsKey = 'cache_transactions';
  static const String _insightsCurrentKey = 'cache_insights_current';
  static const String _insightsLastKey = 'cache_insights_last';
  static const String _wealthSnapshotPrefix = 'cache_wealth_snapshot_';
  static const String _wealthHistoryPrefix = 'cache_wealth_history_';
  static const String _wealthBaseCurrencyPrefix = 'cache_wealth_base_currency_';
  static Future<void> _wealthWriteTail = Future<void>.value();

  static String _scopedKey(String key) => '${key}_${resolveCurrentUserScope()}';

  /// Account UI cache is private to the authenticated user, including names,
  /// icons, balances, and display order. Never read the old unscoped keys.
  static String scopedAccountKey(String key, {String? userScope}) =>
      '${key}_${_sanitizeScope(userScope ?? resolveCurrentUserScope())}';

  static Future<void> clearAccountLocalCache(String userScope) async {
    final prefs = await SharedPreferences.getInstance();
    const prefixes = <String>[
      'wallet_custom_accounts',
      'wallet_override_balances',
      'wallet_override_names',
      'wallet_override_icons',
      'wallet_accounts_display_order',
      'user_subscriptions_list',
    ];
    final keys = prefixes.expand(
      (key) => [
        key, // Remove unsafe legacy data as well.
        scopedAccountKey(key, userScope: userScope),
      ],
    );
    for (final key in keys) {
      await prefs.remove(key);
    }
  }

  // Keep mutation invalidation ahead of the refresh that follows it.
  static Future<void> _queueWealthWrite(Future<void> Function() write) {
    final result = _wealthWriteTail.then((_) => write());
    _wealthWriteTail = result.catchError((Object _) {});
    return result;
  }

  /// Resolves a stable, sanitized user scope identifier for user-isolated caching.
  static String resolveCurrentUserScope() {
    final rawUser = SharedPrefs.userData;
    if (rawUser != null && rawUser.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map<String, dynamic>) {
          final id =
              decoded['id'] ??
              decoded['userId'] ??
              decoded['sub'] ??
              decoded['email'];
          if (id != null && id.toString().trim().isNotEmpty) {
            return _sanitizeScope(id.toString());
          }
        }
      } catch (_) {}
    }

    final token = SharedPrefs.authToken;
    if (token != null && token.contains('.')) {
      try {
        final parts = token.split('.');
        if (parts.length >= 2) {
          final normalized = base64Url.normalize(parts[1]);
          final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
          if (payload is Map<String, dynamic>) {
            final sub = payload['sub'] ?? payload['nameid'] ?? payload['email'];
            if (sub != null && sub.toString().trim().isNotEmpty) {
              return _sanitizeScope(sub.toString());
            }
          }
        }
      } catch (_) {}
    }

    // Opaque access tokens also need a stable scope; never share their cache
    // through the anonymous fallback.
    if (token != null && token.isNotEmpty) {
      var hash = 0xcbf29ce484222325;
      for (final unit in token.codeUnits) {
        hash = ((hash ^ unit) * 0x100000001b3) & 0xffffffffffffffff;
      }
      return 'token_${hash.toRadixString(16)}';
    }

    return 'guest';
  }

  static String _sanitizeScope(String raw) {
    final cleaned = raw.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9._-]'),
      '_',
    );
    return cleaned.isEmpty ? 'guest' : cleaned;
  }

  static String _wealthSnapshotKey(String userScope, String baseCurrency) =>
      '$_wealthSnapshotPrefix${_sanitizeScope(userScope)}_${baseCurrency.trim().toUpperCase()}';

  static String _wealthHistoryKey(
    String userScope,
    String baseCurrency,
    String range,
  ) =>
      '$_wealthHistoryPrefix${_sanitizeScope(userScope)}_${baseCurrency.trim().toUpperCase()}_${range.trim().toUpperCase()}';

  static String _wealthBaseCurrencyKey(String userScope) =>
      '$_wealthBaseCurrencyPrefix${_sanitizeScope(userScope)}';
  // ===================== SAVE =====================
  static Future<void> saveSummary(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scopedKey(_summaryKey), jsonEncode(data));
  }

  static Future<void> saveHome(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scopedKey(_homeKey), jsonEncode(data));
  }

  static String _budgetScopedKey({
    required String userScope,
    required int year,
    required int month,
    required int startDay,
    required String currency,
  }) =>
      '$_budgetScopedPrefix${_sanitizeScope(userScope)}_${year}_${month.toString().padLeft(2, '0')}_d${startDay}_${currency.trim().toUpperCase()}';

  static Future<void> saveScopedBudget({
    required String userScope,
    required int year,
    required int month,
    required int startDay,
    required String currency,
    required Map<String, dynamic> data,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _budgetScopedKey(
      userScope: userScope,
      year: year,
      month: month,
      startDay: startDay,
      currency: currency,
    );
    await prefs.setString(
      key,
      jsonEncode({
        'userScope': _sanitizeScope(userScope),
        'year': year,
        'month': month,
        'startDay': startDay,
        'currency': currency.trim().toUpperCase(),
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'data': data,
      }),
    );
  }

  static Future<Map<String, dynamic>?> getScopedBudget({
    required String userScope,
    required int year,
    required int month,
    required int startDay,
    required String currency,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scope = _sanitizeScope(userScope);
    final key = _budgetScopedKey(
      userScope: scope,
      year: year,
      month: month,
      startDay: startDay,
      currency: currency,
    );
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['userScope'] != scope) return null;
      final data = decoded['data'];
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> invalidateScopedBudget({String? userScope}) async {
    final prefs = await SharedPreferences.getInstance();
    final targetScope = userScope != null ? _sanitizeScope(userScope) : null;
    final keys = prefs.getKeys().where((k) {
      if (!k.startsWith(_budgetScopedPrefix)) return false;
      if (targetScope == null) return true;
      return k.startsWith('$_budgetScopedPrefix${targetScope}_');
    }).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  static Future<void> saveBudget(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scopedKey(_budgetKey), jsonEncode(data));
  }

  static Future<void> saveTransactions(
    Map<String, dynamic> data, {
    String? filterKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = filterKey ?? _transactionsKey;
    await prefs.setString(_scopedKey(key), jsonEncode(data));
  }

  static Future<void> saveInsightsCurrent(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scopedKey(_insightsCurrentKey), jsonEncode(data));
  }

  static Future<void> saveInsightsLast(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scopedKey(_insightsLastKey), jsonEncode(data));
  }

  // ===================== GET =====================
  static Future<Map<String, dynamic>?> getSummary() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scopedKey(_summaryKey));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> getHome() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scopedKey(_homeKey));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> getBudget() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scopedKey(_budgetKey));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> getTransactions({
    String? filterKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = filterKey ?? _transactionsKey;
    final raw = prefs.getString(_scopedKey(key));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> getInsightsCurrent() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scopedKey(_insightsCurrentKey));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> getInsightsLast() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scopedKey(_insightsLastKey));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> saveWealthSnapshot({
    required String userScope,
    required String baseCurrency,
    required Map<String, dynamic> data,
  }) => _queueWealthWrite(() async {
    final prefs = await SharedPreferences.getInstance();
    final scope = _sanitizeScope(userScope);
    final currency = baseCurrency.trim().toUpperCase();
    final envelope = <String, dynamic>{
      'userScope': scope,
      'baseCurrency': currency,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'dirty': false,
      'data': data,
    };
    await prefs.setString(
      _wealthSnapshotKey(scope, currency),
      jsonEncode(envelope),
    );
    await prefs.setString(_wealthBaseCurrencyKey(scope), currency);
  });

  static Future<Map<String, dynamic>?> getWealthSnapshot({
    required String userScope,
    String? baseCurrency,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scope = _sanitizeScope(userScope);
    final resolvedCurrency =
        (baseCurrency != null && baseCurrency.trim().isNotEmpty)
        ? baseCurrency.trim().toUpperCase()
        : (prefs.getString(_wealthBaseCurrencyKey(scope)) ?? 'EGP');
    final raw = prefs.getString(_wealthSnapshotKey(scope, resolvedCurrency));
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['userScope'] != scope) return null;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveWealthHistory({
    required String userScope,
    required String baseCurrency,
    required String range,
    required Map<String, dynamic> data,
  }) => _queueWealthWrite(() async {
    final prefs = await SharedPreferences.getInstance();
    final scope = _sanitizeScope(userScope);
    final currency = baseCurrency.trim().toUpperCase();
    final normalizedRange = range.trim().toUpperCase();
    final envelope = <String, dynamic>{
      'userScope': scope,
      'baseCurrency': currency,
      'range': normalizedRange,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'dirty': false,
      'data': data,
    };
    await prefs.setString(
      _wealthHistoryKey(scope, currency, normalizedRange),
      jsonEncode(envelope),
    );
  });

  static Future<Map<String, dynamic>?> getWealthHistory({
    required String userScope,
    required String baseCurrency,
    required String range,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scope = _sanitizeScope(userScope);
    final currency = baseCurrency.trim().toUpperCase();
    final normalizedRange = range.trim().toUpperCase();
    final raw = prefs.getString(
      _wealthHistoryKey(scope, currency, normalizedRange),
    );
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['userScope'] != scope) return null;
      if ((decoded['baseCurrency']?.toString().toUpperCase() ?? '') !=
          currency) {
        return null;
      }
      return decoded;
    } catch (_) {
      return null;
    }
  }

  /// Marks Wealth cache entries as dirty (stale) while preserving last good data
  /// for instant display until background refresh completes.
  static Future<void> markWealthDirty({required String userScope}) =>
      _queueWealthWrite(() async {
        final prefs = await SharedPreferences.getInstance();
        final targetScope = _sanitizeScope(userScope);
        for (final key in prefs.getKeys()) {
          final isWealthKey =
              key.startsWith(_wealthSnapshotPrefix) ||
              key.startsWith(_wealthHistoryPrefix);
          if (!isWealthKey) continue;
          if (!key.startsWith('$_wealthSnapshotPrefix${targetScope}_') &&
              !key.startsWith('$_wealthHistoryPrefix${targetScope}_')) {
            continue;
          }
          final raw = prefs.getString(key);
          if (raw == null) continue;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              decoded['dirty'] = true;
              await prefs.setString(key, jsonEncode(decoded));
            }
          } catch (_) {}
        }
      });

  static Future<void> invalidateWealth({String? userScope}) =>
      _queueWealthWrite(() async {
        final prefs = await SharedPreferences.getInstance();
        final targetScope = userScope != null
            ? _sanitizeScope(userScope)
            : null;
        final keysToRemove = prefs.getKeys().where((key) {
          final isWealthKey =
              key.startsWith(_wealthSnapshotPrefix) ||
              key.startsWith(_wealthHistoryPrefix) ||
              key.startsWith(_wealthBaseCurrencyPrefix);
          if (!isWealthKey) return false;
          if (targetScope == null) return true;
          return key.startsWith('$_wealthSnapshotPrefix${targetScope}_') ||
              key.startsWith('$_wealthHistoryPrefix${targetScope}_') ||
              key == _wealthBaseCurrencyKey(targetScope);
        }).toList();
        for (final key in keysToRemove) {
          await prefs.remove(key);
        }
      });

  // ===================== INVALIDATE =====================
  static Future<void> invalidateAll() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs
        .getKeys()
        .where(
          (key) =>
              key == _summaryKey ||
              key.startsWith('${_summaryKey}_') ||
              key == _homeKey ||
              key.startsWith('${_homeKey}_') ||
              key == _budgetKey ||
              key.startsWith('${_budgetKey}_') ||
              key == _transactionsKey ||
              key.startsWith('${_transactionsKey}_') ||
              key == _insightsCurrentKey ||
              key.startsWith('${_insightsCurrentKey}_') ||
              key == _insightsLastKey ||
              key.startsWith('${_insightsLastKey}_'),
        )
        .toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
    await invalidateScopedBudget();
    await invalidateWealth();
  }

  static Future<void> invalidateInsights() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedKey(_insightsCurrentKey));
    await prefs.remove(_scopedKey(_insightsLastKey));
  }

  static Future<void> invalidateSummary() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedKey(_summaryKey));
  }

  static Future<void> invalidateHome() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedKey(_homeKey));
  }
}
