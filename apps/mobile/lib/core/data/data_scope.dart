import 'dart:convert';

/// Completeness of a cached payload.
enum CacheCompleteness {
  /// All expected fields and currency conversions are present.
  complete,

  /// Data is usable for display, but some fields or FX rates are missing.
  partial,

  /// Completeness could not be determined (e.g. legacy cache entry).
  unknown;

  static CacheCompleteness fromString(String? value) {
    switch (value) {
      case 'complete':
        return CacheCompleteness.complete;
      case 'partial':
        return CacheCompleteness.partial;
      default:
        return CacheCompleteness.unknown;
    }
  }
}

/// Strictly isolated cache scope key for user, resource, account, period,
/// display currency, and normalized filters.
class DataScope {
  final String userScope;
  final String resource;
  final String? accountId;
  final String? periodKey;
  final String? displayCurrency;
  final Map<String, dynamic> filters;

  DataScope({
    required String userScope,
    required String resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
    Map<String, dynamic>? filters,
  })  : userScope = sanitizeSegment(userScope, fallback: 'guest'),
        resource = sanitizeSegment(resource, fallback: 'resource'),
        accountId = _normalizeOptional(accountId),
        periodKey = _normalizeOptional(periodKey),
        displayCurrency = _normalizeCurrency(displayCurrency),
        filters = _canonicalizeMap(filters ?? const {});

  /// Builds a deterministic, collision-resistant storage key.
  String get storageKey {
    final segments = <String>[
      'sdl_v1',
      'u:$userScope',
      'r:$resource',
      'a:${accountId ?? 'all'}',
      'p:${periodKey ?? 'default'}',
      'c:${displayCurrency ?? 'none'}',
      'f:${_fnv1a64(jsonEncode(filters))}',
    ];
    return segments.join('|');
  }

  /// Key used by [RequestCoordinator] to deduplicate identical concurrent requests.
  String get dedupKey => storageKey;

  DataScope copyWith({
    String? userScope,
    String? resource,
    String? accountId,
    String? periodKey,
    String? displayCurrency,
    Map<String, dynamic>? filters,
  }) {
    return DataScope(
      userScope: userScope ?? this.userScope,
      resource: resource ?? this.resource,
      accountId: accountId ?? this.accountId,
      periodKey: periodKey ?? this.periodKey,
      displayCurrency: displayCurrency ?? this.displayCurrency,
      filters: filters ?? this.filters,
    );
  }

  static String sanitizeSegment(String raw, {String fallback = 'none'}) {
    final cleaned = raw.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9._-]'),
      '_',
    );
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String? _normalizeOptional(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return sanitizeSegment(trimmed);
  }

  static String? _normalizeCurrency(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim().toUpperCase();
    return trimmed.isEmpty ? null : trimmed;
  }

  static Map<String, dynamic> _canonicalizeMap(Map<String, dynamic> input) {
    if (input.isEmpty) return const {};
    final keys = input.keys.toList()..sort();
    final result = <String, dynamic>{};
    for (final key in keys) {
      final value = input[key];
      if (value == null) continue;
      if (value is String && value.trim().isEmpty) continue;
      if (value is Map<String, dynamic>) {
        result[key] = _canonicalizeMap(value);
      } else if (value is DateTime) {
        result[key] = value.toUtc().toIso8601String();
      } else {
        result[key] = value;
      }
    }
    return Map<String, dynamic>.unmodifiable(result);
  }

  static String _fnv1a64(String input) {
    var hash = 0xcbf29ce484222325;
    for (final unit in utf8.encode(input)) {
      hash = ((hash ^ unit) * 0x100000001b3) & 0xffffffffffffffff;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DataScope && storageKey == other.storageKey;

  @override
  int get hashCode => storageKey.hashCode;

  @override
  String toString() => 'DataScope($storageKey)';
}

/// Structured persistent cache envelope stored per [DataScope].
class CacheEnvelope {
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final String userScope;
  final String scopeKey;
  final String resource;
  final String? accountId;
  final String? periodKey;
  final String? displayCurrency;
  final DateTime updatedAt;
  final bool dirty;
  final CacheCompleteness completeness;
  final List<String> missingFields;
  final Map<String, dynamic> data;

  const CacheEnvelope({
    this.schemaVersion = currentSchemaVersion,
    required this.userScope,
    required this.scopeKey,
    required this.resource,
    this.accountId,
    this.periodKey,
    this.displayCurrency,
    required this.updatedAt,
    this.dirty = false,
    this.completeness = CacheCompleteness.complete,
    this.missingFields = const [],
    required this.data,
  });

  bool isExpired(Duration? ttl, {DateTime? now}) {
    if (ttl == null) return false;
    final reference = (now ?? DateTime.now().toUtc());
    return reference.difference(updatedAt.toUtc()) > ttl;
  }

  CacheEnvelope copyWith({
    bool? dirty,
    DateTime? updatedAt,
    CacheCompleteness? completeness,
    List<String>? missingFields,
    Map<String, dynamic>? data,
  }) {
    return CacheEnvelope(
      schemaVersion: schemaVersion,
      userScope: userScope,
      scopeKey: scopeKey,
      resource: resource,
      accountId: accountId,
      periodKey: periodKey,
      displayCurrency: displayCurrency,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
      completeness: completeness ?? this.completeness,
      missingFields: missingFields ?? this.missingFields,
      data: data ?? this.data,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'userScope': userScope,
      'scopeKey': scopeKey,
      'resource': resource,
      if (accountId != null) 'accountId': accountId,
      if (periodKey != null) 'periodKey': periodKey,
      if (displayCurrency != null) 'displayCurrency': displayCurrency,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'dirty': dirty,
      'completeness': completeness.name,
      if (missingFields.isNotEmpty) 'missingFields': missingFields,
      'data': data,
    };
  }

  static CacheEnvelope? tryFromJson(Map<String, dynamic> json) {
    final version = json['schemaVersion'];
    if (version is! int || version != currentSchemaVersion) return null;
    final userScope = json['userScope']?.toString();
    final scopeKey = json['scopeKey']?.toString();
    final resource = json['resource']?.toString();
    final updatedAtRaw = json['updatedAt']?.toString();
    final data = json['data'];
    if (userScope == null ||
        scopeKey == null ||
        resource == null ||
        updatedAtRaw == null ||
        data is! Map<String, dynamic>) {
      return null;
    }
    final updatedAt = DateTime.tryParse(updatedAtRaw)?.toUtc();
    if (updatedAt == null) return null;

    final missingRaw = json['missingFields'];
    final missingFields = missingRaw is List
        ? missingRaw.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return CacheEnvelope(
      schemaVersion: version,
      userScope: userScope,
      scopeKey: scopeKey,
      resource: resource,
      accountId: json['accountId']?.toString(),
      periodKey: json['periodKey']?.toString(),
      displayCurrency: json['displayCurrency']?.toString(),
      updatedAt: updatedAt,
      dirty: json['dirty'] == true,
      completeness: CacheCompleteness.fromString(
        json['completeness']?.toString(),
      ),
      missingFields: missingFields,
      data: data,
    );
  }
}
