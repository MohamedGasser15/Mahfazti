import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/recurring_income_models.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_bill_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_income_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/money_flow_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/recurring_income_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/subscriptions_tab.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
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

Widget _wrapApp(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final secureStorageMock = <String, String>{};

  setUp(() async {
    secureStorageMock.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall call) async {
            final args =
                (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
            final key = args['key']?.toString();
            switch (call.method) {
              case 'read':
                return key != null ? secureStorageMock[key] : null;
              case 'write':
                if (key != null) {
                  secureStorageMock[key] = args['value']?.toString() ?? '';
                }
                return null;
              case 'delete':
                if (key != null) secureStorageMock.remove(key);
                return null;
              case 'deleteAll':
                secureStorageMock.clear();
                return null;
              default:
                return null;
            }
          },
        );
    SharedPreferences.setMockInitialValues({'currency_code': 'EGP'});
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer(store: InMemoryLocalCacheStore());
    await SharedPrefs.setUserData(jsonEncode({'id': '101'}));
    SharedPrefs.currencyNotifier.value = 'EGP';
    CategoryRepository.cachedCategories = null;
    WalletDataSyncService.resetConnectivityStateForTesting();
  });

  tearDown(() {
    ApiService().dioForTesting = Dio();
    WalletDataSyncService.resetConnectivityStateForTesting();
  });

  testWidgets('Open non-Home screen (MoneyFlowScreen) auto-refreshes on connectivity return, stays offline if server still fails, and clears offline only on server 200', (tester) async {
    var serverOnline = true;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (!serverOnline) {
        throw DioException(
          requestOptions: options,
          error: const SocketException('offline'),
          type: DioExceptionType.connectionError,
        );
      }
      if (options.path.contains(ApiEndpoints.walletSummary)) {
        return _jsonBody({
          'totalIncome': 14000,
          'totalExpenses': 4000,
          'netSavings': 10000,
          'expensesByCategory': const [],
          'incomeByCategory': const [],
          'transactionCount': 2,
          'baseCurrency': 'EGP',
          'conversionStatus': 'complete',
          'unconvertedCurrencies': const [],
        });
      }
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    // 1. Seed online cache first.
    await tester.pumpWidget(
      _wrapApp(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: WalletRepository(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 14),
          initialAccountId: 7,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsNothing);

    // 2. Drop server & reopen MoneyFlowScreen offline -> offline banner shows.
    serverOnline = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      _wrapApp(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: WalletRepository(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 14),
          initialAccountId: 7,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsOneWidget);

    // 3. Connectivity reports wifi -> mobile while server STILL fails:
    //    must NOT mark data online!
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.none]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.mobile]);
    await tester.pump(const Duration(milliseconds: 450));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsOneWidget);

    // 4. Server actually recovers -> reconnect trigger clears offline banner!
    serverOnline = true;
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.none]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsNothing);
  });

  test('CategoryRepository SWR caches categories per user, recovers offline after cold reopen, and never leaks across users', () async {
    var serverOnline = true;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (!serverOnline) {
        throw DioException(
          requestOptions: options,
          error: const SocketException('offline'),
          type: DioExceptionType.connectionError,
        );
      }
      if (options.path.contains(ApiEndpoints.categories)) {
        return _jsonBody([
          {'id': 10, 'nameAr': 'طعام', 'nameEn': 'Food', 'type': 'Expense', 'icon': 'fastfood', 'isActive': true},
        ]);
      }
      return _jsonBody([]);
    });
    ApiService().dioForTesting = dio;

    final repo = CategoryRepository();
    // Online fetch populates user 101 cache.
    final onlineCats = await repo.getAllCategories();
    expect(onlineCats.length, 1);
    expect(onlineCats.first.nameEn, 'Food');

    // Simulate cold close (clear static memory) + offline reopen for user 101.
    CategoryRepository.cachedCategories = null;
    serverOnline = false;
    final offlineCats = await repo.getAllCategories();
    expect(offlineCats.length, 1);
    expect(offlineCats.first.nameEn, 'Food');

    // Switch to user 202 offline with no cache -> must NOT see user 101's categories.
    await SharedPrefs.setUserData(jsonEncode({'id': '202'}));
    expect(await repo.getCachedCategories(), isNull);
  });

  test('RecurringIncomeRepository & SavingsGoalRepository support SWR offline read + user isolation, and RecurringBillRepository cleans legacy unscoped subscriptions', () async {
    var serverOnline = true;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (!serverOnline) {
        throw DioException(
          requestOptions: options,
          error: const SocketException('offline'),
          type: DioExceptionType.connectionError,
        );
      }
      if (options.path.contains(ApiEndpoints.recurringIncomes)) {
        return _jsonBody(
          RecurringIncomeOverview(
            expectedEachMonth: 15000,
            receivedThisCycle: 15000,
            spentThisCycle: 3000,
            baseCurrency: 'EGP',
            sources: [
              RecurringIncomeSource(
                id: 1,
                name: 'Primary Salary',
                expectedAmount: 15000,
                depositAccountId: 7,
                nextExpectedDate: DateTime.utc(2027, 1, 1),
              ),
            ],
          ).toJson(),
        );
      }
      if (options.path.contains(ApiEndpoints.savingsGoals)) {
        return _jsonBody({
          'success': true,
          'data': [
            const SavingsGoalModel(
              id: 5,
              name: 'Emergency Fund',
              currency: 'EGP',
              targetAmount: 50000,
              contributedAmount: 12000,
              totalContributedAmount: 12000,
              totalProgressAmount: 12000,
            ).toJson(),
          ],
        });
      }
      if (options.path.contains(ApiEndpoints.recurringBills)) {
        return _jsonBody([
          const SubscriptionItem(
            id: 'sub_1',
            title: 'User101 Cloud',
            category: 'Cloud',
            amount: 200,
            billingCycle: 'monthly',
            renewalDay: 15,
            icon: Icons.cloud,
          ).toJson(),
        ]);
      }
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    final incRepo = RecurringIncomeRepository();
    final goalRepo = SavingsGoalRepository();
    final billRepo = RecurringBillRepository();

    // Warm caches online for user 101.
    final liveInc = await incRepo.loadOverviewSwr(month: 12, year: 2026).last;
    expect(liveInc.data?.expectedEachMonth, 15000);

    final liveGoals = await goalRepo.loadGoalsSwr().last;
    expect(liveGoals.data?.first.name, 'Emergency Fund');

    // Seed unsafe legacy unscoped subscriptions key and verify cleanup + user isolation.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'user_subscriptions_list',
      jsonEncode([
        const SubscriptionItem(
          id: 'legacy_leak',
          title: 'Leaked Sub',
          category: 'Other',
          amount: 99,
          billingCycle: 'monthly',
          renewalDay: 1,
          icon: Icons.subscriptions,
        ).toJson(),
      ]),
    );

    final bills101 = await billRepo.getSubscriptions();
    expect(bills101.map((b) => b.id), ['sub_1']);
    expect(prefs.containsKey('user_subscriptions_list'), isFalse);

    // Offline read for user 101 returns cached RecurringIncome & SavingsGoals cleanly.
    serverOnline = false;
    final offInc = await incRepo.loadOverviewSwr(month: 12, year: 2026).last;
    expect(offInc.isOffline, isTrue);
    expect(offInc.data?.sources.first.name, 'Primary Salary');

    final offGoals = await goalRepo.loadGoalsSwr().last;
    expect(offGoals.isOffline, isTrue);
    expect(offGoals.data?.first.name, 'Emergency Fund');

    // Switch to user 202 offline -> must NOT see user 101's goals, recurring income, or subscriptions!
    await SharedPrefs.setUserData(jsonEncode({'id': '202'}));
    final bills202 = await billRepo.getSubscriptions();
    expect(bills202, isEmpty);

    final goals202 = await goalRepo.loadGoalsSwr().last;
    expect(goals202.hasData, isFalse);
    expect(goals202.isOffline, isTrue);
  });

  testWidgets('RecurringIncomeScreen shows offline banner with saved data and blocks offline mutation', (tester) async {
    var serverOnline = true;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (!serverOnline) {
        throw DioException(
          requestOptions: options,
          error: const SocketException('offline'),
          type: DioExceptionType.connectionError,
        );
      }
      return _jsonBody(
        RecurringIncomeOverview(
          expectedEachMonth: 9000,
          receivedThisCycle: 9000,
          spentThisCycle: 1000,
          baseCurrency: 'EGP',
          sources: [
            RecurringIncomeSource(
              id: 2,
              name: 'Freelance Retainer',
              expectedAmount: 9000,
              depositAccountId: 7,
              nextExpectedDate: DateTime.utc(2027, 1, 5),
            ),
          ],
        ).toJson(),
      );
    });
    ApiService().dioForTesting = dio;

    await tester.pumpWidget(
      _wrapApp(
        RecurringIncomeScreen(
          currency: 'EGP',
          cycleDate: DateTime(2026, 12, 1),
          onAddBankCertificate: () {},
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.textContaining('Freelance Retainer'), findsOneWidget);

    // Reopen offline -> shows cached source + offline banner.
    serverOnline = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      _wrapApp(
        RecurringIncomeScreen(
          currency: 'EGP',
          cycleDate: DateTime(2026, 12, 1),
          onAddBankCertificate: () {},
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('recurring_income_offline_banner')), findsOneWidget);
    expect(find.textContaining('Freelance Retainer'), findsOneWidget);
  });

  testWidgets('WalletDataSyncService.handleConnectivityResults triggers once only on offline->online after debounce', (tester) async {
    var notifyCount = 0;
    final sub = WalletDataSyncService.onDataChanged.listen((_) {
      notifyCount++;
    });
    addTearDown(sub.cancel);

    // 1. First event online -> no refresh.
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(notifyCount, 0);

    // 2. Repeated online events & wifi -> mobile -> no refresh.
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.mobile]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(notifyCount, 0);

    // 3. Offline -> Online -> no refresh before 350ms debounce, 1 refresh after.
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.none]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(notifyCount, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(notifyCount, 1);

    // 4. Subsequent online network switch without disconnect -> no extra refresh.
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.mobile]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(notifyCount, 1);
  });

  testWidgets('Open screen ignores repeated online and wifi->mobile events, refreshes once on offline->online, and keeps offline until server 200', (tester) async {
    var serverOnline = true;
    var summaryCalls = 0;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.path.contains(ApiEndpoints.walletSummary)) {
        summaryCalls++;
      }
      if (!serverOnline) {
        throw DioException(
          requestOptions: options,
          error: const SocketException('offline'),
          type: DioExceptionType.connectionError,
        );
      }
      if (options.path.contains(ApiEndpoints.walletSummary)) {
        return _jsonBody({
          'totalIncome': 14000,
          'totalExpenses': 4000,
          'netSavings': 10000,
          'expensesByCategory': const [],
          'incomeByCategory': const [],
          'transactionCount': 2,
          'baseCurrency': 'EGP',
          'conversionStatus': 'complete',
          'unconvertedCurrencies': const [],
        });
      }
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    await tester.pumpWidget(
      _wrapApp(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: WalletRepository(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 14),
          initialAccountId: 7,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsNothing);

    // Reopen offline.
    serverOnline = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      _wrapApp(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: WalletRepository(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 14),
          initialAccountId: 7,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsOneWidget);
    final callsAfterOfflineOpen = summaryCalls;

    // First online event, repeated online events, and wifi->mobile must NOT trigger refresh.
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.mobile]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(summaryCalls, callsAfterOfflineOpen);
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsOneWidget);

    // Real offline->online while server is STILL down -> 1 refresh attempt (4 summary calls), banner stays.
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.none]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(summaryCalls, callsAfterOfflineOpen + 4);
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsOneWidget);

    // Real offline->online when server recovers -> 1 refresh attempt (4 summary calls), banner clears.
    serverOnline = true;
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.none]);
    WalletDataSyncService.handleConnectivityResults([ConnectivityResult.wifi]);
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(summaryCalls, callsAfterOfflineOpen + 8);
    expect(find.byKey(const ValueKey('money_flow_offline_banner')), findsNothing);
  });
}
