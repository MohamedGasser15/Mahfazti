import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';

/// Kind of financial mutation confirmed by the server.
enum WalletMutationKind { created, updated, deleted, transfer, generic }

/// Structured event broadcast after a server-confirmed financial mutation so
/// listening screens can reflect transaction row changes immediately while
/// background SWR refreshes authoritative server totals.
class WalletDataMutationEvent {
  final WalletMutationKind kind;
  final WalletTransaction? transaction;
  final int? deletedTransactionId;
  final int? previousAccountId;
  final int? previousToAccountId;
  final DateTime? previousDate;

  const WalletDataMutationEvent({
    this.kind = WalletMutationKind.generic,
    this.transaction,
    this.deletedTransactionId,
    this.previousAccountId,
    this.previousToAccountId,
    this.previousDate,
  });
}

/// Global event bus to synchronize wallet, transaction, and category state
/// across all screens in real-time.
class WalletDataSyncService {
  WalletDataSyncService._();

  static final StreamController<void> _controller =
      StreamController<void>.broadcast();
  static final StreamController<WalletDataMutationEvent> _mutationController =
      StreamController<WalletDataMutationEvent>.broadcast();
  static StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  static Timer? _reconnectDebounce;
  static bool _hasSeenConnectivity = false;
  static bool _wasDisconnected = false;

  /// Stream that emits whenever transactions, balances, or categories are mutated.
  static Stream<void> get onDataChanged => _controller.stream;

  /// Typed stream emitting details of server-confirmed mutations.
  static Stream<WalletDataMutationEvent> get onMutation =>
      _mutationController.stream;

  /// Starts a single global connectivity observer so ANY open screen
  /// automatically attempts a silent background SWR refresh when network returns.
  ///
  /// Note: A connectivity event alone NEVER marks cached data as online/fresh;
  /// only a successful server response clears offline status.
  static void ensureConnectivityObserverStarted() {
    if (_connectivitySub != null) return;
    try {
      _connectivitySub = Connectivity().onConnectivityChanged.listen(
        handleConnectivityResults,
        onError: (_) {},
      );
    } catch (_) {}
  }

  /// Processes connectivity transitions (exposed for deterministic testing).
  static void handleConnectivityResults(List<ConnectivityResult> results) {
    final hasNetwork = results.any((r) => r != ConnectivityResult.none);
    if (!_hasSeenConnectivity) {
      _hasSeenConnectivity = true;
      _wasDisconnected = !hasNetwork;
      return;
    }
    if (!hasNetwork) {
      _wasDisconnected = true;
      _reconnectDebounce?.cancel();
      return;
    }
    if (_wasDisconnected) {
      _wasDisconnected = false;
      _reconnectDebounce?.cancel();
      _reconnectDebounce = Timer(const Duration(milliseconds: 350), () {
        notifyDataChanged();
      });
    }
  }

  /// Resets connectivity state for deterministic tests.
  static void resetConnectivityStateForTesting() {
    _reconnectDebounce?.cancel();
    _reconnectDebounce = null;
    _hasSeenConnectivity = false;
    _wasDisconnected = false;
  }

  /// Notify all listening UI screens to re-fetch their data.
  static void notifyDataChanged() {
    unawaited(
      WalletCacheService.markWealthDirty(
        userScope: WalletCacheService.resolveCurrentUserScope(),
      ).catchError((_) {}),
    );
    if (!_mutationController.isClosed) {
      _mutationController.add(const WalletDataMutationEvent());
    }
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  /// Notify all listening UI screens with structured details of a
  /// server-confirmed transaction create/update/delete.
  static void notifyTransactionMutation(WalletDataMutationEvent event) {
    unawaited(
      WalletCacheService.markWealthDirty(
        userScope: WalletCacheService.resolveCurrentUserScope(),
      ).catchError((_) {}),
    );
    if (!_mutationController.isClosed) {
      _mutationController.add(event);
    }
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }
}
