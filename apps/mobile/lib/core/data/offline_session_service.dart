import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/constants/app_routes.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';

enum StartupSessionState {
  /// No prior authenticated session exists on this device; network login required.
  requiresOnlineLogin,

  /// Authenticated session exists, but display currency has not been selected yet.
  needsCurrencySelection,

  /// Previously authenticated user can enter the app and read cached data offline.
  authenticatedOfflineReady,
}

class StartupSessionEvaluation {
  final StartupSessionState state;
  final String route;
  final String? userScope;
  final String? currency;

  const StartupSessionEvaluation({
    required this.state,
    required this.route,
    this.userScope,
    this.currency,
  });

  bool get canReadOfflineCache =>
      state == StartupSessionState.authenticatedOfflineReady;
}

/// Manages safe offline session readiness, user-scope switching, and
/// cache clearing on explicit logout or auth rejection.
class OfflineSessionService {
  static const String _lastActiveUserScopeKey =
      'sdl_last_authenticated_user_scope';

  /// Evaluates whether the user has a valid prior session on this device
  /// without requiring a network round-trip.
  ///
  /// - First-time / unauthenticated users are routed to login (requires network).
  /// - Previously logged-in users with a stored token and currency can enter
  ///   Home immediately and read their user-isolated local cache offline.
  static Future<StartupSessionEvaluation> evaluateStartupSession() async {
    final token = SharedPrefs.authToken;
    if (token == null || token.isEmpty) {
      return const StartupSessionEvaluation(
        state: StartupSessionState.requiresOnlineLogin,
        route: AppRoutes.email,
      );
    }

    final userScope = WalletCacheService.resolveCurrentUserScope();
    var currency = SharedPrefs.currency;

    if (currency == null || currency.isEmpty) {
      final userDataStr = SharedPrefs.userData;
      if (userDataStr != null && userDataStr.isNotEmpty) {
        try {
          final userMap = jsonDecode(userDataStr);
          if (userMap is Map<String, dynamic>) {
            final c = userMap['currency']?.toString();
            if (c != null && c.isNotEmpty) {
              await SharedPrefs.setCurrency(c);
              currency = c;
            }
          }
        } catch (_) {}
      }
    }

    if (currency == null || currency.isEmpty) {
      return StartupSessionEvaluation(
        state: StartupSessionState.needsCurrencySelection,
        route: AppRoutes.currencySelection,
        userScope: userScope,
      );
    }

    await SharedPrefs.setString(_lastActiveUserScopeKey, userScope);
    return StartupSessionEvaluation(
      state: StartupSessionState.authenticatedOfflineReady,
      route: AppRoutes.home,
      userScope: userScope,
      currency: currency,
    );
  }

  /// Records a successful login and clears any stale data from a *different*
  /// previous user on account switch, while keeping strict user isolation.
  static Future<void> onAuthenticated({
    String? explicitUserScope,
    SharedDataLayer? dataLayer,
  }) async {
    final layer = dataLayer ?? SharedDataLayer.instance;
    final newScope = DataScope.sanitizeSegment(
      explicitUserScope ?? WalletCacheService.resolveCurrentUserScope(),
      fallback: 'guest',
    );
    final previousScope = SharedPrefs.getStringValue(_lastActiveUserScopeKey);

    if (previousScope != null &&
        previousScope.isNotEmpty &&
        previousScope != newScope) {
      await layer.invalidation.invalidateAllForUser(previousScope);
      await WalletCacheService.clearAccountLocalCache(previousScope);
      await AskHistoryStore.clearForUser(previousScope);
    }
    AskHistoryStore.clearInMemory();
    await SharedPrefs.setString(_lastActiveUserScopeKey, newScope);
  }

  /// Clears the active user's structured cache on explicit logout, account
  /// closure, or server-rejected session refresh.
  ///
  /// Transient network or token-refresh errors must NOT call this method.
  static Future<void> clearActiveUserCache({
    String? userScope,
    SharedDataLayer? dataLayer,
  }) async {
    final layer = dataLayer ?? SharedDataLayer.instance;
    final scope = userScope ?? WalletCacheService.resolveCurrentUserScope();
    await layer.invalidation.invalidateAllForUser(scope);
    await WalletCacheService.clearAccountLocalCache(scope);
    await AskHistoryStore.clearForUser(scope);
    await WalletCacheService.invalidateAll();
    await SharedPrefs.removeKey(_lastActiveUserScopeKey);
  }

  /// Formats a calm offline notice including the last update timestamp and
  /// completeness indicator for cached data shown offline or after refresh failure.
  static String formatOfflineBanner({
    required bool isAr,
    DateTime? lastUpdatedAt,
    bool isPartial = false,
  }) {
    final ts = lastUpdatedAt != null
        ? DateFormat('d MMM, h:mm a').format(lastUpdatedAt.toLocal())
        : null;
    final tsPart = ts != null ? ' ($ts)' : '';
    final partialPart = isPartial
        ? (isAr ? ' • بيانات غير مكتملة' : ' • Partial data')
        : '';
    return isAr
        ? 'أوفلاين — عرض آخر بيانات محفوظة$tsPart$partialPart'
        : 'Offline — showing saved data$tsPart$partialPart';
  }

  /// Localized message when a user attempts a financial mutation while offline.
  static String formatOfflineMutationError(bool isAr) => isAr
      ? 'لا يمكن تعديل البيانات المالية دون اتصال بالإنترنت.'
      : 'Cannot modify financial data while offline.';
}
