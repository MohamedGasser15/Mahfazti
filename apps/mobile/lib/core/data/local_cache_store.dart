import 'dart:async';
import 'dart:convert';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent local cache storage abstraction with strict user and scope isolation.
abstract class LocalCacheStore {
  Future<CacheEnvelope?> read(DataScope scope);
  Future<void> write(DataScope scope, CacheEnvelope envelope);
  Future<void> markDirtyMatching({
    required String userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
    DateTime? affectedDate,
  });
  Future<void> removeMatching({
    required String userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
  });
  Future<void> clearUser(String userScope);
  Future<void> clearAll();
}

bool _periodContainsDate(String? period, DateTime date) {
  if (period == null || period == 'current' || period == 'all') return true;
  final month = RegExp(r'^(\d{4})_(\d{2})$').firstMatch(period);
  if (month != null) {
    final local = date.toLocal();
    return local.year == int.parse(month.group(1)!) &&
        local.month == int.parse(month.group(2)!);
  }
  final range = RegExp(r'^range_(\d+)_(\d+)$').firstMatch(period);
  if (range != null) {
    final timestamp = date.toUtc().microsecondsSinceEpoch;
    return timestamp >= int.parse(range.group(1)!) &&
        timestamp <= int.parse(range.group(2)!);
  }
  final dateRange = RegExp(
    r'^(\d{4}-\d{2}-\d{2})_(\d{4}-\d{2}-\d{2})$',
  ).firstMatch(period);
  if (dateRange != null) {
    final localDay = date.toLocal();
    final day = DateTime(localDay.year, localDay.month, localDay.day);
    final start = DateTime.tryParse(dateRange.group(1)!);
    final end = DateTime.tryParse(dateRange.group(2)!);
    return start == null || end == null ||
        (!day.isBefore(start) && !day.isAfter(end));
  }
  // Unknown or legacy ranges are dirtied conservatively.
  return true;
}

/// SharedPreferences-backed implementation of [LocalCacheStore].
///
/// Uses a serialized write queue so concurrent mutations and background
/// refreshes never overwrite or corrupt each other's envelopes.
class SharedPrefsLocalCacheStore implements LocalCacheStore {
  static const String _keyPrefix = 'sdl_v1|';
  Future<void> _writeTail = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _writeTail.then((_) => action());
    _writeTail = next.then((_) {}, onError: (_) {});
    return next;
  }

  @override
  Future<CacheEnvelope?> read(DataScope scope) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(scope.storageKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final envelope = CacheEnvelope.tryFromJson(decoded);
      if (envelope == null) return null;

      // Strict defense-in-depth: never return data belonging to another user or scope.
      if (envelope.userScope != scope.userScope ||
          envelope.scopeKey != scope.storageKey) {
        return null;
      }
      return envelope;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(DataScope scope, CacheEnvelope envelope) {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final normalized = CacheEnvelope(
        schemaVersion: CacheEnvelope.currentSchemaVersion,
        userScope: scope.userScope,
        scopeKey: scope.storageKey,
        resource: scope.resource,
        accountId: scope.accountId,
        periodKey: scope.periodKey,
        displayCurrency: scope.displayCurrency,
        updatedAt: envelope.updatedAt.toUtc(),
        dirty: envelope.dirty,
        completeness: envelope.completeness,
        missingFields: envelope.missingFields,
        data: envelope.data,
      );
      await prefs.setString(scope.storageKey, jsonEncode(normalized.toJson()));
    });
  }

  @override
  Future<void> markDirtyMatching({
    required String userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
    DateTime? affectedDate,
  }) {
    final targetUser = DataScope.sanitizeSegment(userScope, fallback: 'guest');
    final targetResource = resource != null
        ? DataScope.sanitizeSegment(resource, fallback: 'resource')
        : null;
    final targetAccount = accountId != null
        ? DataScope.sanitizeSegment(accountId)
        : null;
    final targetPeriod = periodKey != null
        ? DataScope.sanitizeSegment(periodKey)
        : null;
    final targetCurrency = displayCurrency?.trim().toUpperCase();

    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final userPrefix =
          '$_keyPrefix'
          'u:$targetUser|';
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(userPrefix)) continue;
        final raw = prefs.getString(key);
        if (raw == null) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map<String, dynamic>) continue;
          final envelope = CacheEnvelope.tryFromJson(decoded);
          if (envelope == null || envelope.userScope != targetUser) continue;
          if (!_matchesEnvelope(
            envelope,
            resource: targetResource,
            accountId: targetAccount,
            periodKey: targetPeriod,
            displayCurrency: targetCurrency,
            affectedDate: affectedDate,
          )) {
            continue;
          }
          if (!envelope.dirty) {
            await prefs.setString(
              key,
              jsonEncode(envelope.copyWith(dirty: true).toJson()),
            );
          }
        } catch (_) {}
      }
    });
  }

  @override
  Future<void> removeMatching({
    required String userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
  }) {
    final targetUser = DataScope.sanitizeSegment(userScope, fallback: 'guest');
    final targetResource = resource != null
        ? DataScope.sanitizeSegment(resource, fallback: 'resource')
        : null;
    final targetAccount = accountId != null
        ? DataScope.sanitizeSegment(accountId)
        : null;
    final targetPeriod = periodKey != null
        ? DataScope.sanitizeSegment(periodKey)
        : null;
    final targetCurrency = displayCurrency?.trim().toUpperCase();

    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final userPrefix =
          '$_keyPrefix'
          'u:$targetUser|';
      final toRemove = <String>[];
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(userPrefix)) continue;
        if (targetResource == null &&
            targetAccount == null &&
            targetPeriod == null &&
            targetCurrency == null) {
          toRemove.add(key);
          continue;
        }
        final raw = prefs.getString(key);
        if (raw == null) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map<String, dynamic>) continue;
          final envelope = CacheEnvelope.tryFromJson(decoded);
          if (envelope == null || envelope.userScope != targetUser) continue;
          if (_matchesEnvelope(
            envelope,
            resource: targetResource,
            accountId: targetAccount,
            periodKey: targetPeriod,
            displayCurrency: targetCurrency,
          )) {
            toRemove.add(key);
          }
        } catch (_) {}
      }
      for (final key in toRemove) {
        await prefs.remove(key);
      }
    });
  }

  @override
  Future<void> clearUser(String userScope) =>
      removeMatching(userScope: userScope);

  @override
  Future<void> clearAll() {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(_keyPrefix))
          .toList(growable: false);
      for (final key in keys) {
        await prefs.remove(key);
      }
    });
  }

  bool _matchesEnvelope(
    CacheEnvelope envelope, {
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
    DateTime? affectedDate,
  }) {
    if (resource != null && envelope.resource != resource) return false;
    if (accountId != null &&
        envelope.accountId != null &&
        envelope.accountId != accountId) {
      return false;
    }
    if (periodKey != null &&
        envelope.periodKey != null &&
        envelope.periodKey != periodKey) {
      return false;
    }
    if (affectedDate != null &&
        !_periodContainsDate(envelope.periodKey, affectedDate)) {
      return false;
    }
    if (displayCurrency != null &&
        displayCurrency.isNotEmpty &&
        envelope.displayCurrency != null &&
        envelope.displayCurrency != displayCurrency) {
      return false;
    }
    return true;
  }

}

/// Fast in-memory [LocalCacheStore] implementation for unit and widget tests.
class InMemoryLocalCacheStore implements LocalCacheStore {
  final Map<String, CacheEnvelope> _entries = {};

  @override
  Future<CacheEnvelope?> read(DataScope scope) async {
    final envelope = _entries[scope.storageKey];
    if (envelope == null) return null;
    if (envelope.userScope != scope.userScope ||
        envelope.scopeKey != scope.storageKey) {
      return null;
    }
    return envelope;
  }

  @override
  Future<void> write(DataScope scope, CacheEnvelope envelope) async {
    _entries[scope.storageKey] = CacheEnvelope(
      schemaVersion: CacheEnvelope.currentSchemaVersion,
      userScope: scope.userScope,
      scopeKey: scope.storageKey,
      resource: scope.resource,
      accountId: scope.accountId,
      periodKey: scope.periodKey,
      displayCurrency: scope.displayCurrency,
      updatedAt: envelope.updatedAt.toUtc(),
      dirty: envelope.dirty,
      completeness: envelope.completeness,
      missingFields: envelope.missingFields,
      data: Map<String, dynamic>.from(envelope.data),
    );
  }

  @override
  Future<void> markDirtyMatching({
    required String userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
    DateTime? affectedDate,
  }) async {
    final targetUser = DataScope.sanitizeSegment(userScope, fallback: 'guest');
    final targetResource = resource != null
        ? DataScope.sanitizeSegment(resource, fallback: 'resource')
        : null;
    final targetAccount =
        accountId != null ? DataScope.sanitizeSegment(accountId) : null;
    final targetPeriod =
        periodKey != null ? DataScope.sanitizeSegment(periodKey) : null;
    final targetCurrency = displayCurrency?.trim().toUpperCase();

    for (final entry in _entries.entries.toList()) {
      final env = entry.value;
      if (env.userScope != targetUser) continue;
      if (targetResource != null && env.resource != targetResource) continue;
      if (targetAccount != null &&
          env.accountId != null &&
          env.accountId != targetAccount) {
        continue;
      }
      if (targetPeriod != null &&
          env.periodKey != null &&
          env.periodKey != targetPeriod) {
        continue;
      }
      if (targetCurrency != null &&
          targetCurrency.isNotEmpty &&
          env.displayCurrency != null &&
          env.displayCurrency != targetCurrency) {
        continue;
      }
      if (affectedDate != null &&
          !_periodContainsDate(env.periodKey, affectedDate)) {
        continue;
      }
      _entries[entry.key] = env.copyWith(dirty: true);
    }
  }

  @override
  Future<void> removeMatching({
    required String userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
  }) async {
    final targetUser = DataScope.sanitizeSegment(userScope, fallback: 'guest');
    final targetResource = resource != null
        ? DataScope.sanitizeSegment(resource, fallback: 'resource')
        : null;
    final targetAccount =
        accountId != null ? DataScope.sanitizeSegment(accountId) : null;
    final targetPeriod =
        periodKey != null ? DataScope.sanitizeSegment(periodKey) : null;
    final targetCurrency = displayCurrency?.trim().toUpperCase();

    _entries.removeWhere((_, env) {
      if (env.userScope != targetUser) return false;
      if (targetResource != null && env.resource != targetResource) {
        return false;
      }
      if (targetAccount != null &&
          env.accountId != null &&
          env.accountId != targetAccount) {
        return false;
      }
      if (targetPeriod != null &&
          env.periodKey != null &&
          env.periodKey != targetPeriod) {
        return false;
      }
      if (targetCurrency != null &&
          targetCurrency.isNotEmpty &&
          env.displayCurrency != null &&
          env.displayCurrency != targetCurrency) {
        return false;
      }
      return true;
    });
  }

  @override
  Future<void> clearUser(String userScope) =>
      removeMatching(userScope: userScope);

  @override
  Future<void> clearAll() async {
    _entries.clear();
  }
}
