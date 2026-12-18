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
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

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
  required double withdrawals,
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

List<Map<String, dynamic>> _sampleAccountsJson() {
  return const [
    AccountItem(
      id: '101',
      name: 'Main Wallet',
      type: 'cash',
      balance: 5000,
      icon: Icons.account_balance_wallet,
      isMain: true,
    ),
    AccountItem(
      id: '102',
      name: 'Savings Bank',
      type: 'bank',
      balance: 2500,
      icon: Icons.account_balance,
    ),
    AccountItem(
      id: '103',
      name: 'Travel Card',
      type: 'bank',
      balance: 1800,
      icon: Icons.credit_card,
    ),
    AccountItem(
      id: '104',
      name: 'Emergency Stash',
      type: 'cash',
      balance: 900,
      icon: Icons.savings,
    ),
  ].map((a) => a.toJson()).toList();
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

Future<void> _tapAccount(WidgetTester tester, String name) async {
  final account = find.text(name).first;
  await tester.ensureVisible(account);
  await tester.pump();
  await tester.tap(account);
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
          final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
          final key = args['key']?.toString();
          switch (call.method) {
            case 'read':
              return key == null ? null : secureStore[key];
            case 'write':
              if (key != null) {
                secureStore[key] = args['value']?.toString() ?? '';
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

  setUp(() async {
    secureStore.clear();
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    await SharedPrefs.setAuthToken('token_user_1');
    await SharedPrefs.setUserData(
      jsonEncode({'id': 'user_1', 'currency': 'EGP'}),
    );
    await SharedPrefs.setCurrency('EGP');
    ApiService().resetAuthStateForTesting();
    SharedDataLayer.instance = SharedDataLayer(
      store: InMemoryLocalCacheStore(),
    );

    final prefs = await SharedPreferences.getInstance();
    final scope = WalletCacheService.resolveCurrentUserScope();
    await prefs.setString(
      'wallet_custom_accounts_$scope',
      jsonEncode(_sampleAccountsJson()),
    );
  });

  tearDown(() {
    ApiService().resetTestingDio();
  });

  testWidgets('opening balance opens the existing Edit Transaction sheet with fixed financial fields',
      (tester) async {
    final now = DateTime.now();
    final opening = {
      'id': 55,
      'title': 'Initial Balance',
      'description': 'Opening note',
      'amount': 200,
      'type': 'Deposit',
      'accountId': 101,
      'currency': 'EGP',
      'transactionDate': now.toUtc().toIso8601String(),
      'tags': 'opening_balance,balance_adjustment',
    };
    final previous = {
      'id': 56,
      'title': 'Other transaction',
      'description': 'Opening gift',
      'amount': 50,
      'type': 'Withdrawal',
      'accountId': 101,
      'currency': 'EGP',
      'transactionDate': now.toUtc().toIso8601String(),
    };
    final home = _homeJson(balance: 5200, withdrawals: 0);
    home['recentTransactions'] = [opening, previous];
    home['totalTransactionCount'] = 2;
    Map<String, dynamic>? submitted;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.path.contains('adjustment-metadata') &&
          options.method == 'PUT') {
        submitted = Map<String, dynamic>.from(options.data as Map);
        return _jsonBody({...opening, ...submitted!});
      }
      if (options.path.contains(ApiEndpoints.walletHome)) return _jsonBody(home);
      if (options.path.contains(ApiEndpoints.accounts)) {
        return _jsonBody(_sampleAccountsJson());
      }
      if (options.path.contains(ApiEndpoints.budget)) {
        return _jsonBody({'monthlyBudget': 0, 'currentSpending': 0});
      }
      if (options.path.contains(ApiEndpoints.walletTransactions)) {
        return _jsonBody({'transactions': [opening, previous], 'totalPages': 1, 'page': 1});
      }
      if (options.path.contains('Category')) return _jsonBody([]);
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    await tester.pumpWidget(_buildHomeTabApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final row = find.text('Initial Balance').first;
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Edit Transaction'), findsWidgets);
    expect(find.byKey(const ValueKey('adjustment_fixed_notice')), findsOneWidget);
    expect(find.byKey(const ValueKey('adjustment_locked_category')), findsOneWidget);
    expect(find.byKey(const ValueKey('adjustment_locked_account')), findsOneWidget);
    final amountField = tester.widget<TextField>(
      find.byWidgetPredicate((widget) =>
          widget is TextField && widget.controller?.text == '200').first,
    );
    expect(amountField.readOnly, isTrue);
    expect(find.widgetWithText(ActionChip, 'Opening gift'), findsNothing);
    await tester.enterText(find.byType(TextField).last, 'Open');
    await tester.pump();
    expect(find.widgetWithText(ActionChip, 'Opening gift'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(ActionChip, 'Opening gift'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ActionChip, 'Opening gift'));
    await tester.pump();
    expect(find.widgetWithText(ActionChip, 'Opening gift'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller?.text,
      'Opening gift',
    );
    await tester.enterText(
      find.byType(TextField).last,
      'Opening wallet',
    );
    await tester.tap(find.byIcon(Icons.check_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(submitted?['title'], 'Opening wallet');
    expect(submitted?.containsKey('amount'), isFalse);
    expect(submitted?.containsKey('accountId'), isFalse);
  });

  testWidgets(
    'server account balance replaces a stale Home override after linked funding',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final scope = WalletCacheService.resolveCurrentUserScope();
      await prefs.setString(
        WalletCacheService.scopedAccountKey(
          'wallet_override_balances',
          userScope: scope,
        ),
        jsonEncode({'101': 5000}),
      );
      final accounts = _sampleAccountsJson();
      accounts[0]['balance'] = 4000;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.accounts)) {
          return _jsonBody(accounts);
        }
        if (options.path.contains(ApiEndpoints.walletHome)) {
          return _jsonBody(_homeJson(balance: 4000, withdrawals: 0));
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 0, 'currentSpending': 0});
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody({'transactions': [], 'totalPages': 1, 'page': 1});
        }
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildHomeTabApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final savedOverrides = jsonDecode(
        prefs.getString(
          WalletCacheService.scopedAccountKey(
            'wallet_override_balances',
            userScope: scope,
          ),
        )!,
      ) as Map<String, dynamic>;
      expect(savedOverrides.containsKey('101'), isFalse);
      final savedAccounts = jsonDecode(
        prefs.getString(
          WalletCacheService.scopedAccountKey(
            'wallet_custom_accounts',
            userScope: scope,
          ),
        )!,
      ) as List<dynamic>;
      expect(
        savedAccounts.cast<Map<String, dynamic>>()
            .firstWhere((account) => account['id'] == '101')['balance'],
        4000,
      );
    },
  );

  testWidgets(
    'uncached account switch keeps real Home structure & account cards without big skeleton or previous numbers',
    (tester) async {
      final account102Completer = Completer<ResponseBody>();
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          final accId = options.queryParameters['accountId']?.toString();
          if (accId == '102') {
            return account102Completer.future;
          }
          return _jsonBody(_homeJson(balance: 5000, withdrawals: 1111));
        }
        if (options.path.contains(ApiEndpoints.accounts)) {
          return _jsonBody(_sampleAccountsJson());
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 10000, 'currentSpending': 1111});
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

      expect(find.textContaining('1,111'), findsWidgets);
      expect(find.text('Savings Bank'), findsWidgets);

      // Switch to uncached account 102 while its network response is pending.
      await _tapAccount(tester, 'Savings Bank');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Big Shimmer skeleton must NOT appear; account cards & placeholders '—' must be visible.
      expect(find.byType(Shimmer), findsNothing);
      expect(find.text('Savings Bank'), findsWidgets);
      expect(find.text('Main Wallet'), findsWidgets);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
      // Previous account's period spending must not leak under the new account.
      expect(find.textContaining('1,111'), findsNothing);

      // Complete account 102 response and verify transition to real numbers.
      account102Completer.complete(
        _jsonBody(_homeJson(balance: 2500, withdrawals: 456)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('456'), findsWidgets);
    },
  );

  testWidgets(
    'cached account opens immediately with scoped cache and refreshes in background',
    (tester) async {
      final userScope = WalletCacheService.resolveCurrentUserScope();
      final scope102 = _currentMonthHomeScope(
        userScope: userScope,
        accountId: 102,
      );
      await SharedDataLayer.instance.store.write(
        scope102,
        CacheEnvelope(
          userScope: scope102.userScope,
          scopeKey: scope102.storageKey,
          resource: scope102.resource,
          accountId: scope102.accountId,
          periodKey: scope102.periodKey,
          displayCurrency: scope102.displayCurrency,
          updatedAt: DateTime.now().toUtc(),
          completeness: CacheCompleteness.complete,
          data: _homeJson(balance: 2500, withdrawals: 789),
        ),
      );

      final account102Completer = Completer<ResponseBody>();
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          final accId = options.queryParameters['accountId']?.toString();
          if (accId == '102') {
            return account102Completer.future;
          }
          return _jsonBody(_homeJson(balance: 5000, withdrawals: 1111));
        }
        if (options.path.contains(ApiEndpoints.accounts)) {
          return _jsonBody(_sampleAccountsJson());
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 10000, 'currentSpending': 500});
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

      // Switch to cached account 102 while network refresh is still pending.
      await _tapAccount(tester, 'Savings Bank');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      // Cached value shows immediately.
      expect(find.textContaining('789'), findsWidgets);
      expect(find.byType(Shimmer), findsNothing);

      // Background refresh updates silently.
      account102Completer.complete(
        _jsonBody(_homeJson(balance: 2500, withdrawals: 888)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('888'), findsWidgets);
    },
  );

  testWidgets(
    'network failure on uncached account shows retryable error while keeping account metadata visible',
    (tester) async {
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          final accId = options.queryParameters['accountId']?.toString();
          if (accId == '102') {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              error: 'No internet connection',
            );
          }
          return _jsonBody(_homeJson(balance: 5000, withdrawals: 1111));
        }
        if (options.path.contains(ApiEndpoints.accounts)) {
          return _jsonBody(_sampleAccountsJson());
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 10000, 'currentSpending': 500});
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

      await _tapAccount(tester, 'Savings Bank');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      // Account metadata & cards remain visible.
      expect(find.text('Savings Bank'), findsWidgets);
      expect(find.text('Main Wallet'), findsWidgets);
      expect(find.textContaining('1,111'), findsNothing);
    },
  );

  testWidgets(
    'rapid account switching discards late responses for old scope',
    (tester) async {
      final acc102Completer = Completer<ResponseBody>();
      final acc103Completer = Completer<ResponseBody>();
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          final accId = options.queryParameters['accountId']?.toString();
          if (accId == '102') return acc102Completer.future;
          if (accId == '103') return acc103Completer.future;
          return _jsonBody(_homeJson(balance: 5000, withdrawals: 1111));
        }
        if (options.path.contains(ApiEndpoints.accounts)) {
          return _jsonBody(_sampleAccountsJson());
        }
        if (options.path.contains(ApiEndpoints.budget)) {
          return _jsonBody({'monthlyBudget': 10000, 'currentSpending': 500});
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

      // Switch to 102, then immediately switch to 103 before 102 returns.
      await _tapAccount(tester, 'Savings Bank');
      await tester.pump();
      await _tapAccount(tester, 'Travel Card');
      await tester.pump();

      // Complete 103 first with 333, then complete late 102 with 222.
      acc103Completer.complete(
        _jsonBody(_homeJson(balance: 1800, withdrawals: 333)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));

      acc102Completer.complete(
        _jsonBody(_homeJson(balance: 2500, withdrawals: 222)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));

      expect(find.textContaining('333'), findsWidgets);
      expect(find.textContaining('222'), findsNothing);
    },
  );

  test(
    'repository prefetchAdjacentHomeData bounds targets, runs sequentially, deduplicates via RequestCoordinator, and cancels on scope change',
    () async {
      final fetchedIds = <int?>[];
      var activeFetches = 0;
      var maxObservedConcurrent = 0;

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletHome)) {
          activeFetches++;
          if (activeFetches > maxObservedConcurrent) {
            maxObservedConcurrent = activeFetches;
          }
          final accId = int.tryParse(
            options.queryParameters['accountId']?.toString() ?? '',
          );
          fetchedIds.add(accId);
          await Future<void>.delayed(const Duration(milliseconds: 15));
          activeFetches--;
          return _jsonBody(
            _homeJson(
              balance: 1000,
              withdrawals: (accId ?? 0).toDouble(),
              conversionStatus: 'partial',
              unconvertedCurrencies: const ['USD'],
            ),
          );
        }
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      final repo = WalletRepository();
      final now = DateTime.now();
      final fromDate = DateTime(now.year, now.month, 1);
      final toDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);

      // Provide 4 targets including a duplicate: maxTargets=2 must bound to 2.
      await repo.prefetchAdjacentHomeData(
        targetAccountIds: [102, 102, 103, 104],
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: 'EGP',
        maxTargets: 2,
      );

      expect(fetchedIds, [102, 103]);
      expect(maxObservedConcurrent, 1);

      // Verify partial completeness & unconverted currencies were preserved in cache.
      final cached102 = await repo.readCachedHomeData(
        accountId: 102,
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: 'EGP',
      );
      expect(cached102.hasData, isTrue);
      expect(cached102.isPartial, isTrue);
      expect(cached102.missingFields, ['USD']);

      // Calling again for 102/103 skips network because fresh cache exists.
      await repo.prefetchAdjacentHomeData(
        targetAccountIds: [102, 103],
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: 'EGP',
      );
      expect(fetchedIds, [102, 103]);

      // Cancellation stops remaining targets when scope changes.
      var keepGoing = true;
      await repo.prefetchAdjacentHomeData(
        targetAccountIds: [104, 105],
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: 'EGP',
        shouldContinue: () {
          final current = keepGoing;
          if (fetchedIds.contains(104)) {
            keepGoing = false;
          }
          return current;
        },
      );
      expect(fetchedIds, [102, 103, 104]);
    },
  );
}
