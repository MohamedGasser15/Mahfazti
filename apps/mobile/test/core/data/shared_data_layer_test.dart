import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/constants/app_routes.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/features/auth/data/repositories/auth_repository.dart';
import 'package:my_wallet/features/splash/presentation/screens/splash_screen.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _ScriptedAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _homePayload({
  required double balance,
  required double withdrawals,
  String currency = 'EGP',
}) {
  return {
    'balance': {
      'totalBalance': balance,
      'totalDeposits': 10000.0,
      'totalWithdrawals': withdrawals,
      'currency': currency,
    },
    'recentTransactions': <Map<String, dynamic>>[],
    'monthlySummary': {
      'month': '2026-12',
      'totalIncome': 10000.0,
      'totalExpenses': withdrawals,
      'savings': 10000.0 - withdrawals,
      'transactionCount': 0,
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  final Map<String, String> secureStore = {};

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (MethodCall call) async {
          final args = call.arguments as Map?;
          final key = args?['key']?.toString();
          switch (call.method) {
            case 'read':
              return key != null ? secureStore[key] : null;
            case 'write':
              if (key != null && args?['value'] != null) {
                secureStore[key] = args!['value'].toString();
              }
              return null;
            case 'delete':
              if (key != null) secureStore.remove(key);
              return null;
            case 'deleteAll':
              secureStore.clear();
              return null;
            case 'readAll':
              return Map<String, String>.from(secureStore);
            default:
              return null;
          }
        });
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
  });

  setUp(() async {
    secureStore.clear();
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    ApiService().resetAuthStateForTesting();
    SharedDataLayer.instance = SharedDataLayer();
  });

  tearDown(() {
    ApiService().resetTestingDio();
  });

  test('isolates cached data strictly between different users', () async {
    final layer = SharedDataLayer();
    final scopeA = DataScope(
      userScope: 'user_a',
      resource: 'home',
      accountId: 'all',
      periodKey: '2026_12',
      displayCurrency: 'EGP',
    );
    final scopeB = DataScope(
      userScope: 'user_b',
      resource: 'home',
      accountId: 'all',
      periodKey: '2026_12',
      displayCurrency: 'EGP',
    );

    await layer.store.write(
      scopeA,
      CacheEnvelope(
        userScope: scopeA.userScope,
        scopeKey: scopeA.storageKey,
        resource: scopeA.resource,
        accountId: scopeA.accountId,
        periodKey: scopeA.periodKey,
        displayCurrency: scopeA.displayCurrency,
        updatedAt: DateTime.now().toUtc(),
        data: {'balance': 5000},
      ),
    );

    final readA = await layer.readLocal(scopeA, (m) => m['balance'] as int);
    final readB = await layer.readLocal(scopeB, (m) => m['balance'] as int);

    expect(readA.hasData, isTrue);
    expect(readA.data, 5000);
    expect(readB.hasData, isFalse);
    expect(readB.data, isNull);
  });

  test(
    'differentiates cache by account, period, currency, and filters',
    () async {
      final layer = SharedDataLayer();
      final base = DataScope(
        userScope: 'user_1',
        resource: 'transactions',
        accountId: '1',
        periodKey: '2026_12',
        displayCurrency: 'EGP',
        filters: const {'type': 'Expense', 'page': 1},
      );
      final diffAccount = base.copyWith(accountId: '2');
      final diffPeriod = base.copyWith(periodKey: '2026_11');
      final diffCurrency = base.copyWith(displayCurrency: 'USD');
      final diffFilter = base.copyWith(
        filters: const {'type': 'Income', 'page': 1},
      );

      await layer.store.write(
        base,
        CacheEnvelope(
          userScope: base.userScope,
          scopeKey: base.storageKey,
          resource: base.resource,
          accountId: base.accountId,
          periodKey: base.periodKey,
          displayCurrency: base.displayCurrency,
          updatedAt: DateTime.now().toUtc(),
          data: {'tag': 'base'},
        ),
      );

      expect((await layer.readLocal(base, (m) => m['tag'])).data, 'base');
      expect(
        (await layer.readLocal(diffAccount, (m) => m['tag'])).hasData,
        isFalse,
      );
      expect(
        (await layer.readLocal(diffPeriod, (m) => m['tag'])).hasData,
        isFalse,
      );
      expect(
        (await layer.readLocal(diffCurrency, (m) => m['tag'])).hasData,
        isFalse,
      );
      expect(
        (await layer.readLocal(diffFilter, (m) => m['tag'])).hasData,
        isFalse,
      );
    },
  );

  test(
    'deduplicates concurrent identical requests into one network call',
    () async {
      final coordinator = RequestCoordinator(maxConcurrent: 3);
      final layer = SharedDataLayer(coordinator: coordinator);
      var networkCalls = 0;

      final scope = DataScope(
        userScope: 'user_1',
        resource: 'home',
        accountId: 'all',
        periodKey: '2026_12',
        displayCurrency: 'EGP',
      );

      Future<Map<String, dynamic>> fetch() async {
        networkCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 25));
        return {'total': 1234};
      }

      final results = await Future.wait(
        List.generate(
          5,
          (_) =>
              layer.fetchCoordinated(dedupKey: scope.dedupKey, fetcher: fetch),
        ),
      );

      expect(networkCalls, 1);
      expect(coordinator.executedCount, 1);
      expect(coordinator.deduplicatedCount, 4);
      for (final r in results) {
        expect(r['total'], 1234);
      }
    },
  );

  test(
    'respects concurrency limit and executes higher priority requests first',
    () async {
      final coordinator = RequestCoordinator(maxConcurrent: 1);
      final executionOrder = <String>[];
      var peakInFlight = 0;
      final gate = Completer<void>();

      // Saturate the single slot with an initial task.
      final initialFuture = coordinator.schedule<void>(
        key: 'blocker',
        priority: RequestPriority.normal,
        fetcher: () async {
          if (coordinator.inFlightCount > peakInFlight) {
            peakInFlight = coordinator.inFlightCount;
          }
          executionOrder.add('blocker');
          await gate.future;
        },
      );

      // Queue low, normal, high, critical while slot is occupied.
      final lowFuture = coordinator.schedule<void>(
        key: 'low_job',
        priority: RequestPriority.low,
        fetcher: () async => executionOrder.add('low'),
      );
      final normalFuture = coordinator.schedule<void>(
        key: 'normal_job',
        priority: RequestPriority.normal,
        fetcher: () async => executionOrder.add('normal'),
      );
      final criticalFuture = coordinator.schedule<void>(
        key: 'critical_job',
        priority: RequestPriority.critical,
        fetcher: () async => executionOrder.add('critical'),
      );
      final highFuture = coordinator.schedule<void>(
        key: 'high_job',
        priority: RequestPriority.high,
        fetcher: () async => executionOrder.add('high'),
      );

      expect(coordinator.inFlightCount, 1);
      expect(coordinator.queuedCount, 4);

      gate.complete();
      await Future.wait([
        initialFuture,
        lowFuture,
        normalFuture,
        criticalFuture,
        highFuture,
      ]);

      expect(peakInFlight, 1);
      expect(executionOrder, ['blocker', 'critical', 'high', 'normal', 'low']);
    },
  );

  test(
    'handles network failure offline with cached fallback and recovers when online',
    () async {
      final layer = SharedDataLayer();
      final scope = DataScope(
        userScope: 'user_1',
        resource: 'home',
        accountId: 'all',
        periodKey: '2026_12',
        displayCurrency: 'EGP',
      );

      // Seed initial cached data.
      await layer.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          periodKey: scope.periodKey,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 12, 10, 0),
          data: {'balance': 2500.0},
        ),
      );

      // 1. Offline failure: keeps cached data, marks isOffline=true, isFresh=true? No: isCached=true, isRefreshing=false.
      final offlineStates = await layer
          .loadAndRefresh<double>(
            scope: scope,
            fetcher: () async {
              throw DioException(
                requestOptions: RequestOptions(path: '/api/Wallet/home'),
                type: DioExceptionType.connectionError,
              );
            },
            decoder: (m) => (m['balance'] as num).toDouble(),
            encoder: (v) => {'balance': v},
          )
          .toList();

      expect(offlineStates.length, 2);
      expect(offlineStates.first.hasData, isTrue);
      expect(offlineStates.first.isCached, isTrue);
      expect(offlineStates.first.isRefreshing, isTrue);

      expect(offlineStates.last.hasData, isTrue);
      expect(offlineStates.last.data, 2500.0);
      expect(offlineStates.last.isCached, isTrue);
      expect(offlineStates.last.isOffline, isTrue);
      expect(offlineStates.last.isRefreshing, isFalse);
      expect(offlineStates.last.freshness, isNot(ResourceFreshness.liveFresh));

      // 2. Network recovers: emits liveFresh with updated server value.
      final recoveredStates = await layer
          .loadAndRefresh<double>(
            scope: scope,
            fetcher: () async => 3100.0,
            decoder: (m) => (m['balance'] as num).toDouble(),
            encoder: (v) => {'balance': v},
          )
          .toList();

      expect(recoveredStates.last.hasData, isTrue);
      expect(recoveredStates.last.data, 3100.0);
      expect(recoveredStates.last.isCached, isFalse);
      expect(recoveredStates.last.isFresh, isTrue);
      expect(recoveredStates.last.isOffline, isFalse);
      expect(recoveredStates.last.freshness, ResourceFreshness.liveFresh);

      // 3. Offline with no cache: never invents default numbers.
      final emptyScope = scope.copyWith(accountId: '99');
      final emptyOffline = await layer
          .loadAndRefresh<double>(
            scope: emptyScope,
            fetcher: () async {
              throw DioException(
                requestOptions: RequestOptions(path: '/api/Wallet/home'),
                type: DioExceptionType.connectionTimeout,
              );
            },
            decoder: (m) => (m['balance'] as num).toDouble(),
            encoder: (v) => {'balance': v},
          )
          .toList();

      expect(emptyOffline.last.hasData, isFalse);
      expect(emptyOffline.last.data, isNull);
      expect(emptyOffline.last.isOffline, isTrue);
    },
  );

  test(
    'preserves partial completeness and missing FX currencies without default rates',
    () async {
      final layer = SharedDataLayer();
      final scope = DataScope(
        userScope: 'user_1',
        resource: 'transactions',
        accountId: 'all',
        periodKey: '2026_12',
        displayCurrency: 'EGP',
      );

      final states = await layer
          .loadAndRefresh<Map<String, dynamic>>(
            scope: scope,
            fetcher: () async => {
              'items': const [],
              'unconvertedCurrencies': const ['USD', 'EUR'],
            },
            decoder: (m) => m,
            encoder: (m) => m,
            completenessResolver: (m) =>
                (m['unconvertedCurrencies'] as List).isNotEmpty
                ? CacheCompleteness.partial
                : CacheCompleteness.complete,
            missingFieldsResolver: (m) =>
                List<String>.from(m['unconvertedCurrencies'] as List),
          )
          .toList();

      expect(states.last.isPartial, isTrue);
      expect(states.last.completeness, CacheCompleteness.partial);
      expect(states.last.missingFields, ['USD', 'EUR']);

      final persisted = await layer.readLocal(scope, (m) => m);
      expect(persisted.isPartial, isTrue);
      expect(persisted.missingFields, ['USD', 'EUR']);
    },
  );

  test(
    'invalidates only affected scopes after successful mutation and never on failure',
    () async {
      await SharedPrefs.setUserData(jsonEncode({'id': 'user_1'}));
      await SharedPrefs.setAuthToken('token_1');
      await SharedPrefs.setCurrency('EGP');

      final layer = SharedDataLayer();
      SharedDataLayer.instance = layer;

      final acc1Dec = DataScope(
        userScope: 'user_1',
        resource: 'home',
        accountId: '1',
        periodKey: '2026_12',
        displayCurrency: 'EGP',
      );
      final acc2Dec = acc1Dec.copyWith(accountId: '2');
      final acc1Nov = acc1Dec.copyWith(periodKey: '2026_11');
      final otherUser = acc1Dec.copyWith(userScope: 'user_2');

      for (final s in [acc1Dec, acc2Dec, acc1Nov, otherUser]) {
        await layer.store.write(
          s,
          CacheEnvelope(
            userScope: s.userScope,
            scopeKey: s.storageKey,
            resource: s.resource,
            accountId: s.accountId,
            periodKey: s.periodKey,
            displayCurrency: s.displayCurrency,
            updatedAt: DateTime.now().toUtc(),
            data: {'ok': true},
          ),
        );
      }

      var shouldFailMutation = true;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletAddTransaction)) {
          if (shouldFailMutation) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'id': 501,
              'amount': 120.0,
              'type': 'Expense',
              'categoryId': 3,
              'accountId': 1,
              'transactionDate': '2026-12-10T12:00:00Z',
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString('{}', 200);
      });
      ApiService().dioForTesting = dio;

      final repo = WalletRepository(dataLayer: layer);

      // Failed mutation must NOT dirty any cache.
      await expectLater(
        repo.addTransaction(
          amount: 120.0,
          type: 'Expense',
          categoryId: 3,
          accountId: 1,
          transactionDate: DateTime.utc(2026, 12, 10),
        ),
        throwsException,
      );
      expect((await layer.readLocal(acc1Dec, (m) => m)).isStale, isFalse);

      // Successful mutation dirties acc1Dec ONLY, leaving acc2Dec, acc1Nov, and otherUser fresh.
      shouldFailMutation = false;
      await repo.addTransaction(
        amount: 120.0,
        type: 'Expense',
        categoryId: 3,
        accountId: 1,
        transactionDate: DateTime.utc(2026, 12, 10),
      );

      expect((await layer.readLocal(acc1Dec, (m) => m)).isStale, isTrue);
      expect((await layer.readLocal(acc2Dec, (m) => m)).isStale, isFalse);
      expect((await layer.readLocal(acc1Nov, (m) => m)).isStale, isFalse);
      expect((await layer.readLocal(otherUser, (m) => m)).isStale, isFalse);
    },
  );

  test('transaction dirties the matching real Home date range only', () async {
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_1'}));
    await SharedPrefs.setCurrency('EGP');
    final layer = SharedDataLayer();
    final repo = WalletRepository(dataLayer: layer);
    final december = repo.homeScope(
      accountId: 1,
      fromDate: DateTime.utc(2026, 12, 1),
      toDate: DateTime.utc(2027, 1, 1),
    );
    final november = repo.homeScope(
      accountId: 1,
      fromDate: DateTime.utc(2026, 11, 1),
      toDate: DateTime.utc(2026, 11, 30, 23, 59, 59),
    );
    final anotherAccount = repo.homeScope(
      accountId: 2,
      fromDate: DateTime.utc(2026, 12, 1),
      toDate: DateTime.utc(2027, 1, 1),
    );
    final allAccounts = repo.homeScope(
      fromDate: DateTime.utc(2026, 12, 1),
      toDate: DateTime.utc(2027, 1, 1),
    );
    for (final scope in [december, november, anotherAccount, allAccounts]) {
      await layer.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          periodKey: scope.periodKey,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.now().toUtc(),
          data: const {'balance': 100},
        ),
      );
    }

    await layer.invalidation.invalidateAfterTransactionMutation(
      userScope: 'user_1',
      accountId: 1,
      transactionDate: DateTime.utc(2026, 12, 10),
    );

    expect((await layer.readLocal(december, (m) => m)).isStale, isTrue);
    expect((await layer.readLocal(allAccounts, (m) => m)).isStale, isTrue);
    expect((await layer.readLocal(november, (m) => m)).isStale, isFalse);
    expect((await layer.readLocal(anotherAccount, (m) => m)).isStale, isFalse);
  });

  test(
    'editing or deleting an unknown old scope dirties every affected period',
    () async {
      final layer = SharedDataLayer();
      final oldScope = DataScope(
        userScope: 'user_1',
        resource: 'home',
        accountId: '1',
        periodKey: '2026_11',
      );
      final newScope = oldScope.copyWith(accountId: '2', periodKey: '2026_12');
      for (final scope in [oldScope, newScope]) {
        await layer.store.write(
          scope,
          CacheEnvelope(
            userScope: scope.userScope,
            scopeKey: scope.storageKey,
            resource: scope.resource,
            accountId: scope.accountId,
            periodKey: scope.periodKey,
            updatedAt: DateTime.now().toUtc(),
            data: const {'balance': 100},
          ),
        );
      }
      await layer.invalidation.invalidateAfterTransactionMutation(
        userScope: 'user_1',
        accountId: 2,
        transactionDate: DateTime.utc(2026, 12, 10),
        allAccountsAndPeriods: true,
      );
      expect((await layer.readLocal(oldScope, (m) => m)).isStale, isTrue);
      expect((await layer.readLocal(newScope, (m) => m)).isStale, isTrue);
    },
  );

  test('unscoped legacy Home is not reused for a different period', () async {
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_1'}));
    await SharedPrefs.setCurrency('EGP');
    await WalletCacheService.saveHome(
      _homePayload(balance: 9999, withdrawals: 100),
    );
    final repo = WalletRepository(dataLayer: SharedDataLayer());
    final scope = repo.homeScope(
      fromDate: DateTime.utc(2026, 11, 1),
      toDate: DateTime.utc(2026, 11, 30),
    );
    final local = await SharedDataLayer.instance.readLocal(
      scope,
      (data) => data,
    );
    expect(local.hasData, isFalse);
    // The repository's first SWR emission must also have no legacy data.
    final first = await repo
        .loadHomeDataSwr(
          fromDate: DateTime.utc(2026, 11, 1),
          toDate: DateTime.utc(2026, 11, 30),
        )
        .first;
    expect(first.hasData, isFalse);
  });

  test('clears captured user cache after credentials disappear', () async {
    final layer = SharedDataLayer();
    final userA = DataScope(userScope: 'user_a', resource: 'home');
    final userB = DataScope(userScope: 'user_b', resource: 'home');
    for (final scope in [userA, userB]) {
      await layer.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          updatedAt: DateTime.now().toUtc(),
          data: const {'balance': 100},
        ),
      );
    }
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_a'}));
    final capturedScope = WalletCacheService.resolveCurrentUserScope();
    await SharedPrefs.removeUserData();
    await OfflineSessionService.clearActiveUserCache(
      userScope: capturedScope,
      dataLayer: layer,
    );
    expect((await layer.readLocal(userA, (m) => m)).hasData, isFalse);
    expect((await layer.readLocal(userB, (m) => m)).hasData, isTrue);
  });

  test(
    'logout clears the active structured cache before credentials',
    () async {
      await SharedPrefs.setUserData(jsonEncode({'id': 'user_a'}));
      final layer = SharedDataLayer();
      SharedDataLayer.instance = layer;
      final scope = DataScope(userScope: 'user_a', resource: 'home');
      await layer.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          updatedAt: DateTime.now().toUtc(),
          data: const {'balance': 100},
        ),
      );
      await AuthRepository().logout();
      expect((await layer.readLocal(scope, (m) => m)).hasData, isFalse);
      expect(SharedPrefs.userData, isNull);
    },
  );

  testWidgets(
    'Splash shows its logo for one second without waiting for network',
    (tester) async {
      await SharedPrefs.setAuthToken('offline_token');
      await SharedPrefs.setUserData(
        jsonEncode({'id': 'offline_user', 'currency': 'EGP'}),
      );
      await SharedPrefs.setCurrency('EGP');
      await tester.pumpWidget(
        MaterialApp(
          routes: {
            AppRoutes.home: (_) => const Scaffold(body: Text('Home ready')),
          },
          home: SplashScreen(onLocaleChanged: (_) {}),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Home ready'), findsNothing);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump();
      expect(find.text('Home ready'), findsOneWidget);
    },
  );

  test(
    'OfflineSessionService enforces online first login, allows offline cached entry, and isolates/clears on switch/logout',
    () async {
      // 1. First login on device (no token): requires online login.
      final firstBoot = await OfflineSessionService.evaluateStartupSession();
      expect(firstBoot.state, StartupSessionState.requiresOnlineLogin);
      expect(firstBoot.route, AppRoutes.email);
      expect(firstBoot.canReadOfflineCache, isFalse);

      // 2. Previously authenticated user: enters home offline-ready.
      await SharedPrefs.setAuthToken('user_a_token');
      await SharedPrefs.setUserData(
        jsonEncode({'id': 'user_a', 'currency': 'EGP'}),
      );
      await SharedPrefs.setCurrency('EGP');

      final returningBoot =
          await OfflineSessionService.evaluateStartupSession();
      expect(
        returningBoot.state,
        StartupSessionState.authenticatedOfflineReady,
      );
      expect(returningBoot.route, AppRoutes.home);
      expect(returningBoot.canReadOfflineCache, isTrue);
      expect(returningBoot.userScope, 'user_a');

      // Seed user_a cache.
      final layer = SharedDataLayer.instance;
      final scopeA = DataScope(userScope: 'user_a', resource: 'home');
      await layer.store.write(
        scopeA,
        CacheEnvelope(
          userScope: 'user_a',
          scopeKey: scopeA.storageKey,
          resource: 'home',
          updatedAt: DateTime.now().toUtc(),
          data: {'balance': 900},
        ),
      );
      expect((await layer.readLocal(scopeA, (m) => m)).hasData, isTrue);

      // 3. Explicit logout clears active user cache.
      await OfflineSessionService.clearActiveUserCache(userScope: 'user_a');
      expect((await layer.readLocal(scopeA, (m) => m)).hasData, isFalse);
    },
  );

  test(
    'measures request count and time-to-first-displayable-data before vs after',
    () async {
      await SharedPrefs.setUserData(jsonEncode({'id': 'bench_user'}));
      await SharedPrefs.setAuthToken('bench_token');
      await SharedPrefs.setCurrency('EGP');

      const simulatedNetworkLatency = Duration(milliseconds: 40);
      var rawNetworkCalls = 0;

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        rawNetworkCalls++;
        await Future<void>.delayed(simulatedNetworkLatency);
        return ResponseBody.fromString(
          jsonEncode(_homePayload(balance: 15000, withdrawals: 1200)),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      ApiService().dioForTesting = dio;

      final layer = SharedDataLayer();
      final repo = WalletRepository(dataLayer: layer);

      // BEFORE (cold, 3 sequential/un-cached calls as in un-coordinated flow):
      final coldSw = Stopwatch()..start();
      await repo.getHomeData();
      final beforeFirstMs = coldSw.elapsedMilliseconds;
      await repo.getHomeData();
      await repo.getHomeData();
      coldSw.stop();
      final beforeRequests = rawNetworkCalls;

      // Seeded cache + concurrent deduplicated SWR (AFTER):
      rawNetworkCalls = 0;
      // Ensure cache is populated from the prior load via SWR once:
      await repo.loadHomeDataSwr().last;
      rawNetworkCalls = 0;

      final warmSw = Stopwatch()..start();
      int? afterFirstMs;
      final streamFutures = List.generate(3, (_) async {
        await for (final state in repo.loadHomeDataSwr()) {
          if (state.hasData && afterFirstMs == null) {
            afterFirstMs = warmSw.elapsedMilliseconds;
          }
        }
      });
      await Future.wait(streamFutures);
      warmSw.stop();
      final afterRequests = rawNetworkCalls;

      // Verify measurable improvement:
      expect(beforeRequests, 3);
      expect(afterRequests, 1);
      expect(afterFirstMs, isNotNull);
      expect(afterFirstMs!, lessThan(beforeFirstMs));

      // ignore: avoid_print
      print(
        'BENCHMARK: before_requests=$beforeRequests, after_requests=$afterRequests, '
        'before_first_display_ms=$beforeFirstMs, after_first_display_ms=$afterFirstMs',
      );
    },
  );
}
