import 'package:my_wallet/core/data/data_scope.dart';

/// Freshness state of a resource returned by [SharedDataLayer].
enum ResourceFreshness {
  /// No data available yet.
  none,

  /// Loaded from local cache and neither marked dirty nor expired.
  cachedFresh,

  /// Loaded from local cache, but marked dirty or expired (stale).
  cachedStale,

  /// Freshly fetched from the server in the current cycle.
  liveFresh,
}

/// Unified state snapshot exposed to UI/controllers for any cached resource.
class ResourceState<T> {
  final T? data;
  final ResourceFreshness freshness;
  final bool isRefreshing;
  final bool isOffline;
  final CacheCompleteness completeness;
  final DateTime? updatedAt;
  final Object? error;
  final List<String> missingFields;

  const ResourceState({
    this.data,
    required this.freshness,
    required this.isRefreshing,
    required this.isOffline,
    this.completeness = CacheCompleteness.unknown,
    this.updatedAt,
    this.error,
    this.missingFields = const [],
  });

  factory ResourceState.empty({
    bool isRefreshing = false,
    bool isOffline = false,
    Object? error,
  }) {
    return ResourceState<T>(
      data: null,
      freshness: ResourceFreshness.none,
      isRefreshing: isRefreshing,
      isOffline: isOffline,
      completeness: CacheCompleteness.unknown,
      updatedAt: null,
      error: error,
    );
  }

  /// Whether displayable data exists (either cached or live).
  bool get hasData => data != null;

  /// Whether the current data came from local cache rather than a live fetch.
  bool get isCached =>
      freshness == ResourceFreshness.cachedFresh ||
      freshness == ResourceFreshness.cachedStale;

  /// Whether the current data is considered fresh (live or non-dirty cache).
  bool get isFresh =>
      freshness == ResourceFreshness.liveFresh ||
      freshness == ResourceFreshness.cachedFresh;

  /// Whether the current data is stale and awaiting/needing refresh.
  bool get isStale => freshness == ResourceFreshness.cachedStale;

  /// Whether the payload is partial (missing fields or unconverted FX rates).
  bool get isPartial => completeness == CacheCompleteness.partial;

  ResourceState<T> copyWith({
    T? data,
    ResourceFreshness? freshness,
    bool? isRefreshing,
    bool? isOffline,
    CacheCompleteness? completeness,
    DateTime? updatedAt,
    Object? error,
    bool clearError = false,
    List<String>? missingFields,
  }) {
    return ResourceState<T>(
      data: data ?? this.data,
      freshness: freshness ?? this.freshness,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isOffline: isOffline ?? this.isOffline,
      completeness: completeness ?? this.completeness,
      updatedAt: updatedAt ?? this.updatedAt,
      error: clearError ? null : (error ?? this.error),
      missingFields: missingFields ?? this.missingFields,
    );
  }
}
