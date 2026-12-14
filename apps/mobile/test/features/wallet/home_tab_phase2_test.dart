import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/hide_balance_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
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

ResponseBody _jsonBody(Object data, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _homeJson({
  required double balance,
  double withdrawals = 400,
  String currency = 'EGP',
  String conversionStatus = 'complete',
  List<String> unconvertedCurrencies = const [],
}) {
  return {
    'balance': {
      'totalBalance': balance,
      'totalDeposits': balance + withdrawals,
      'totalWithdrawals': withdrawals,
      'baseCurrency': currency,
      'conversionStatus': conversionStatus,
      'unconvertedCurrencies': unconvertedCurrencies,
    },
    'recentTransactions': <Map<String, dynamic>>[],
    'totalTransactionCount': 0,
  };
}

Widget _buildHomeTabApp({Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: ChangeNotifierProvider<HideBalanceService>(
      create: (_) => HideBalanceService(),
      child: const Scaffold(body: HomeTab()),
    ),
  );
}

DataScope _currentMonthHomeScope({
  required String userScope,
  int? accountId,
  String currency = 'EGP',
}) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
  return WalletRepository()
      .homeScope(
        accountId: accountId,
        fromDate: start,
        toDate: end,
        displayCurrency: currency,
      )
      .copyWith(userScope: userScope);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const speechChannel = MethodChannel('plugin.csdcorp.com/speech_to_text');
  final Map<String, String> secureStore = {};

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(speechChannel, (MethodCall call) async {
          if (call.method == 'initialize') return false;
          return null;
        });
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(speechChannel, null);
  });

  setUp(() async {
    secureStore.clear();
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    await SharedPrefs.setAuthToken('token_user_a');
    await SharedPrefs.setUserData(
      jsonEncode({'id': 'user_a', 'currency': 'EGP'}),
    );
    await SharedPrefs.setCurrency('EGP');
    ApiService().resetAuthStateForTesting();
    SharedDataLayer.instance = SharedDataLayer(
      store: InMemoryLocalCacheStore(),
    );
  });

  tearDown(() {
    ApiService().resetTestingDio();
  });

  testWidgets(
    'repeated open with valid scoped cache shows cached balance immediately, refreshes silently without duplicate period calls',
    timeout: const Timeout(Duration(seconds: 10)),
    (tester) async {
      final scope = _currentMonthHomeScope(
        userScope: 'user_a',
        currency: 'EGP',
      );
      await SharedDataLayer.instance.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          periodKey: scope.periodKey,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 13, 10, 0),
          data: _homeJson(balance: 4321, withdrawals: 4321),
        ),
      );

      final refreshGate = Completer<void>();
      final homeCalls = <String>[];
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          homeCalls.add(jsonEncode(options.queryParameters));
          final fromStr = options.queryParameters['fromDate']?.toString() ?? '';
          final isPeriodCall = !fromStr.startsWith(
            DateTime.now().toUtc().toIso8601String().substring(0, 10),
          );
          if (isPeriodCall && !refreshGate.isCompleted) {
            await refreshGate.future;
          }
          return _jsonBody(_homeJson(balance: 8765, withdrawals: 8765));
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 5000, 'currentSpending': 350});
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody({'transactions': [], 'totalPages': 1, 'page': 1});
        }
        if (options.path.contains('Category')) {
          return _jsonBody([]);
        }
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      // Cached balance appears immediately while background refresh is pending.
      expect(find.textContaining('4,321'), findsWidgets);
      expect(
        find.byKey(const ValueKey('home_offline_status_notice')),
        findsNothing,
      );

      // Complete background refresh.
      refreshGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      // Live balance replaces cached balance without blocking UI.
      expect(find.textContaining('8,765'), findsWidgets);
      // Period walletHome was requested only once (plus at most 1 today call, never 2 identical period calls).
      final uniqueQueries = homeCalls.toSet();
      expect(homeCalls.length, uniqueQueries.length);
    },
  );

  testWidgets('compact account cards fit small screens with credit details',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final prefs = await SharedPreferences.getInstance();
    const creditCard = AccountItem(
      id: '40',
      name: 'Long Credit Card Account',
      type: 'credit_card',
      balance: 800,
      creditLimit: 9000,
      icon: Icons.credit_card,
    );
    await prefs.setString(
      WalletCacheService.scopedAccountKey(
        'wallet_custom_accounts',
        userScope: 'user_a',
      ),
      jsonEncode([creditCard.toJson()]),
    );
    final scope = _currentMonthHomeScope(userScope: 'user_a');
    await SharedDataLayer.instance.store.write(
      scope,
      CacheEnvelope(
        userScope: scope.userScope,
        scopeKey: scope.storageKey,
        resource: scope.resource,
        updatedAt: DateTime.now().toUtc(),
        data: _homeJson(balance: 0),
      ),
    );
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    });
    ApiService().dioForTesting = dio;
    await tester.pumpWidget(_buildHomeTabApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.text('Long Credit Card Account'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ignores legacy unscoped cache_home and shows error state without fake numbers on first offline open',
    (tester) async {
      await WalletCacheService.saveHome(
        _homeJson(balance: 99999, withdrawals: 111),
      );

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 150));

      // Legacy unscoped cache_home must NOT be displayed.
      expect(find.textContaining('99,999'), findsNothing);
      // Error widget is displayed instead of fake numbers.
      expect(find.byIcon(Icons.error_outline_rounded), findsWidgets);
    },
  );

  testWidgets(
    'offline open with cached partial data shows calm offline notice with timestamp and clears it when online returns',
    timeout: const Timeout(Duration(seconds: 10)),
    (tester) async {
      final scope = _currentMonthHomeScope(
        userScope: 'user_a',
        currency: 'EGP',
      );
      await tester.runAsync(
        () => SharedDataLayer.instance.store.write(
          scope,
          CacheEnvelope(
            userScope: scope.userScope,
            scopeKey: scope.storageKey,
            resource: scope.resource,
            accountId: scope.accountId,
            periodKey: scope.periodKey,
            displayCurrency: scope.displayCurrency,
            updatedAt: DateTime.utc(2026, 12, 13, 8, 30),
            completeness: CacheCompleteness.partial,
            missingFields: const ['USD'],
            data: _homeJson(
              balance: 6500,
              withdrawals: 6500,
              conversionStatus: 'partial',
              unconvertedCurrencies: const ['USD'],
            ),
          ),
        ),
      );

      var isOffline = true;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (isOffline) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        if (options.path.contains(ApiEndpoints.walletHome)) {
          return _jsonBody(_homeJson(balance: 7100, withdrawals: 7100));
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 5000, 'currentSpending': 500});
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody({'transactions': [], 'totalPages': 1, 'page': 1});
        }
        if (options.path.contains('Category')) {
          return _jsonBody([]);
        }
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('6,500'), findsWidgets);
      expect(
        find.byKey(const ValueKey('home_offline_status_notice')),
        findsOneWidget,
      );
      expect(find.textContaining('Offline'), findsOneWidget);
      expect(find.textContaining('USD'), findsWidgets);

      // Network recovers and mutation/sync triggers refresh.
      isOffline = false;
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('7,100'), findsWidgets);
      expect(
        find.byKey(const ValueKey('home_offline_status_notice')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'out-of-order currency switch discards late old-currency response and isolates user switch',
    (tester) async {
      final egpGate = Completer<void>();
      var egpBlockedOnce = false;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          if (!egpBlockedOnce) {
            egpBlockedOnce = true;
            await egpGate.future;
            return _jsonBody(
              _homeJson(balance: 1111, withdrawals: 1111, currency: 'EGP'),
            );
          }
          return _jsonBody(
            _homeJson(balance: 2222, withdrawals: 2222, currency: 'USD'),
          );
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 1000, 'currentSpending': 100});
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody({'transactions': [], 'totalPages': 1, 'page': 1});
        }
        if (options.path.contains('Category')) {
          return _jsonBody([]);
        }
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      // Switch currency to USD before EGP response arrives.
      await SharedPrefs.setCurrency('USD');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Complete the stale EGP response AFTER switching to USD.
      egpGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Stale EGP balance must NOT overwrite USD scope.
      expect(find.textContaining('1,111'), findsNothing);
      expect(find.textContaining('2,222'), findsWidgets);

      // Switch user to user_b (who has no cache and offline error): user_a's 2,222 must not remain visible.
      await SharedPrefs.setUserData(
        jsonEncode({'id': 'user_b', 'currency': 'USD'}),
      );
      await SharedPrefs.setAuthToken('token_user_b');
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('2,222'), findsNothing);
      expect(find.byIcon(Icons.error_outline_rounded), findsWidgets);
    },
  );

  testWidgets(
    'offline user switch replaces cached account card without exposing previous name or balance',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      const alice = AccountItem(
        id: '11',
        name: 'Alice Cash',
        type: 'cash',
        balance: 1111,
        icon: Icons.account_balance_wallet,
        isMain: true,
      );
      const bob = AccountItem(
        id: '22',
        name: 'Bob Cash',
        type: 'cash',
        balance: 2222,
        icon: Icons.account_balance_wallet,
        isMain: true,
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_custom_accounts',
          userScope: 'user_a',
        ),
        jsonEncode([alice.toJson()]),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_custom_accounts',
          userScope: 'user_b',
        ),
        jsonEncode([bob.toJson()]),
      );
      await prefs.setString(
        'wallet_custom_accounts',
        jsonEncode([alice.copyWith(name: 'Legacy Leaked Cash').toJson()]),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_names', userScope: 'user_a'),
        jsonEncode({'11': 'Alice Label'}),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_names', userScope: 'user_b'),
        jsonEncode({'22': 'Bob Label'}),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_balances', userScope: 'user_a'),
        jsonEncode({'11': 3333}),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_balances', userScope: 'user_b'),
        jsonEncode({'22': 4444}),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_icons', userScope: 'user_a'),
        jsonEncode({'11': Icons.attach_money_rounded.codePoint}),
      );
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_icons', userScope: 'user_b'),
        jsonEncode({'22': Icons.monetization_on_rounded.codePoint}),
      );

      for (final (scopeUser, balance) in [
        ('user_a', 1111.0),
        ('user_b', 2222.0),
      ]) {
        final scope = _currentMonthHomeScope(userScope: scopeUser);
        await SharedDataLayer.instance.store.write(
          scope,
          CacheEnvelope(
            userScope: scope.userScope,
            scopeKey: scope.storageKey,
            resource: scope.resource,
            accountId: scope.accountId,
            periodKey: scope.periodKey,
            displayCurrency: scope.displayCurrency,
            updatedAt: DateTime.now().toUtc(),
            data: _homeJson(balance: balance),
          ),
        );
      }

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      ApiService().dioForTesting = dio;
      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Alice Label'), findsWidgets);
      expect(find.textContaining('3,333'), findsWidgets);
      expect(find.byIcon(Icons.attach_money_rounded), findsWidgets);
      expect(find.text('Legacy Leaked Cash'), findsNothing);

      await SharedPrefs.setUserData(
        jsonEncode({'id': 'user_b', 'currency': 'EGP'}),
      );
      await SharedPrefs.setAuthToken('token_user_b');
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();
      expect(find.text('Alice Label'), findsNothing);
      expect(find.textContaining('3,333'), findsNothing);
      expect(find.byIcon(Icons.attach_money_rounded), findsNothing);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Bob Label'), findsWidgets);
      expect(find.textContaining('4,444'), findsWidgets);
      expect(find.byIcon(Icons.monetization_on_rounded), findsWidgets);
      expect(find.text('Alice Label'), findsNothing);
      expect(find.text('Legacy Leaked Cash'), findsNothing);
    },
  );

  testWidgets(
    'benchmarks simulated-latency time to first meaningful Home content and request count (cold vs warm cached)',
    (tester) async {
      const simulatedLatency = Duration(milliseconds: 50);
      var coldHomeRequests = 0;

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        await Future<void>.delayed(simulatedLatency);
        if (options.path.contains(ApiEndpoints.walletHome)) {
          coldHomeRequests++;
          return _jsonBody(_homeJson(balance: 12345, withdrawals: 12345));
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 5000, 'currentSpending': 500});
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody({'transactions': [], 'totalPages': 1, 'page': 1});
        }
        if (options.path.contains('Category')) {
          return _jsonBody([]);
        }
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      // Cold open (first time, no cache):
      final coldSw = Stopwatch()..start();
      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      coldSw.stop();
      final coldMs = coldSw.elapsedMilliseconds;

      // Warm open (scoped cache populated):
      var warmHomeRequests = 0;
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        await Future<void>.delayed(simulatedLatency);
        if (options.path.contains(ApiEndpoints.walletHome)) {
          warmHomeRequests++;
          return _jsonBody(_homeJson(balance: 12345, withdrawals: 12345));
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 5000, 'currentSpending': 500});
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody({'transactions': [], 'totalPages': 1, 'page': 1});
        }
        if (options.path.contains('Category')) {
          return _jsonBody([]);
        }
        return _jsonBody({});
      });

      final warmSw = Stopwatch()..start();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      final hasFirstMeaningful = find
          .textContaining('12,345')
          .evaluate()
          .isNotEmpty;
      warmSw.stop();
      final warmFirstContentMs = warmSw.elapsedMilliseconds;
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));

      expect(hasFirstMeaningful, isTrue);
      expect(coldHomeRequests, lessThanOrEqualTo(2)); // 1 period + 1 today
      expect(warmHomeRequests, lessThanOrEqualTo(2));

      // ignore: avoid_print
      print(
        'PHASE2_HOME_SIM_BENCHMARK: cold_first_ms=$coldMs, '
        'warm_first_ms=$warmFirstContentMs, '
        'cold_home_requests=$coldHomeRequests, '
        'warm_home_requests=$warmHomeRequests',
      );
    },
  );
}
