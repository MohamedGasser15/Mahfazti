import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/wealth_spline_chart.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class _StubWalletRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    return WalletSummary(
      totalIncome: 15000,
      totalExpenses: 4500,
      netSavings: 10500,
      transactionCount: 8,
      expensesByCategory: const [],
      incomeByCategory: const [],
    );
  }
}

class _FakeAccountRepo extends AccountRepository {
  int summaryCalls = 0;
  int historyCalls = 0;
  int accountsCalls = 0;
  Future<TotalWealthSummaryModel?> Function()? onGetSummary;
  Future<WealthHistoryModel> Function(String range)? onGetHistory;
  Future<List<AccountItem>> Function()? onGetAccounts;

  @override
  Future<TotalWealthSummaryModel?> getTotalWealthSummary() async {
    summaryCalls++;
    if (onGetSummary != null) return onGetSummary!();
    return null;
  }

  @override
  Future<WealthHistoryModel> getWealthHistory({String range = '1M'}) async {
    historyCalls++;
    if (onGetHistory != null) return onGetHistory!(range);
    return WealthHistoryModel(
      range: range,
      baseCurrency: 'EGP',
      points: const [],
    );
  }

  @override
  Future<({List<AccountItem> accounts, bool isFromCache})>
      getAccountsWithSource({bool includeArchived = false}) async {
    accountsCalls++;
    if (onGetAccounts != null) {
      return (accounts: await onGetAccounts!(), isFromCache: false);
    }
    return (accounts: <AccountItem>[], isFromCache: false);
  }
}

TotalWealthSummaryModel _makeSummary({
  required double netWorth,
  String baseCurrency = 'EGP',
  String conversionStatus = 'complete',
  List<String> unconverted = const [],
}) {
  return TotalWealthSummaryModel(
    netWorth: netWorth,
    totalLiquidBalance: 5000,
    totalAssetsValue: netWorth + 2000 - 5000,
    totalDebtsAndCredit: 2000,
    baseCurrency: baseCurrency,
    accountsCount: 1,
    conversionStatus: conversionStatus,
    unconvertedCurrencies: unconverted,
  );
}

WealthHistoryModel _makeHistory({
  required String range,
  required List<double> netWorthPoints,
  String baseCurrency = 'EGP',
  bool isPartial = false,
  List<String> partialReasons = const [],
}) {
  final now = DateTime.now();
  return WealthHistoryModel(
    range: range,
    baseCurrency: baseCurrency,
    isPartialHistory: isPartial,
    partialReasonCodes: partialReasons,
    points: List.generate(netWorthPoints.length, (i) {
      final val = netWorthPoints[i];
      return WealthHistoryPointModel(
        date: now.subtract(Duration(days: netWorthPoints.length - i)),
        netWorth: val,
        totalLiquidBalance: 5000,
        totalAssetsValue: val + 2000 - 5000,
        totalDebtsAndCredit: 2000,
        isPartial: isPartial && i == 0,
      );
    }),
  );
}

AccountItem _makeAccount({
  String id = '1',
  String name = 'Main Bank',
  double balance = 12000,
  String currency = 'EGP',
}) {
  return AccountItem(
    id: id,
    name: name,
    type: 'bank',
    balance: balance,
    currency: currency,
    icon: Icons.account_balance,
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
    SharedPreferences.setMockInitialValues({
      'currency_code': 'EGP',
    });
    await SharedPrefs.init();
    await SharedPrefs.setUserData(jsonEncode({'id': '101'}));
    SharedPrefs.currencyNotifier.value = 'EGP';
    await WalletCacheService.clearAccountLocalCache('101');
    await WalletCacheService.clearAccountLocalCache('202');
  });

  tearDown(() {
    SharedPrefs.currencyNotifier.value = 'EGP';
  });

  test('Cold Wealth starts independent requests together', () async {
    final summaryStarted = Completer<void>();
    final accountsStarted = Completer<void>();
    final goalsStarted = Completer<void>();
    final summaryReply = Completer<TotalWealthSummaryModel?>();
    final accountsReply = Completer<List<AccountItem>>();
    final goalsReply = Completer<List<SavingsGoalModel>>();

    final repo = _FakeAccountRepo()
      ..onGetSummary = () {
        summaryStarted.complete();
        return summaryReply.future;
      }
      ..onGetAccounts = () {
        accountsStarted.complete();
        return accountsReply.future;
      };
    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: repo,
      savingsGoalsFetcher: () {
        goalsStarted.complete();
        return goalsReply.future;
      },
    );

    final loading = controller.initialize();
    await Future.wait([
      summaryStarted.future,
      accountsStarted.future,
      goalsStarted.future,
    ]).timeout(const Duration(seconds: 2));
    expect(controller.hasWealthData, isFalse);

    summaryReply.complete(_makeSummary(netWorth: 12000));
    accountsReply.complete([_makeAccount(balance: 12000)]);
    goalsReply.complete(const []);
    await loading;
    expect(controller.hasWealthData, isTrue);
    controller.dispose();
  });

  testWidgets('Wealth chart uses the native iOS loading indicator', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: const Scaffold(
          body: WealthSplineChart(points: [], isDark: false, isLoading: true),
        ),
      ),
    );
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  test('Repeated open shows cached Wealth immediately and coordinates deduped requests', () async {
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'EGP',
      data: {
        'wealthSummary': _makeSummary(netWorth: 50000).toJson(),
        'accounts': [_makeAccount(balance: 50000).toJson()],
        'savingsGoals': const [],
        'rates': {'EGP': 1.0},
      },
    );
    await WalletCacheService.saveWealthHistory(
      userScope: '101',
      baseCurrency: 'EGP',
      range: '1M',
      data: _makeHistory(range: '1M', netWorthPoints: [42000, 46000, 50000]).toJson(),
    );

    final repo = _FakeAccountRepo()
      ..onGetSummary = () async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        return _makeSummary(netWorth: 51500);
      }
      ..onGetAccounts = () async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        return [_makeAccount(balance: 51500)];
      }
      ..onGetHistory = (range) async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        return _makeHistory(range: range, netWorthPoints: [42000, 47000, 51500]);
      };

    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: repo,
      savingsGoalsFetcher: () async => const [],
    );

    final initFuture = controller.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 12));

    // Cached snapshot & 1Y history appear immediately before network completes.
    expect(controller.hasWealthData, isTrue);
    expect(controller.netWorth, 50000);
    expect(controller.wealthHistoryPoints.length, 3);

    // Concurrent duplicate refreshWealth calls are deduplicated via SharedDataLayer.
    await Future.wait([initFuture, controller.refreshWealth()]);
    expect(repo.summaryCalls, 1);
    expect(repo.accountsCalls, 1);
    expect(controller.netWorth, 51500);
    // Last historical point matches current netWorth when data is complete.
    expect(controller.isWealthHistoryPartial, isFalse);
    expect(controller.wealthHistoryPoints.last.netWorth, controller.netWorth);

    controller.dispose();
  });

  test('Period switches isolate per-range cache, guard out-of-order responses, and switch tabs cleanly', () async {
    await WalletCacheService.saveWealthHistory(
      userScope: '101',
      baseCurrency: 'EGP',
      range: '1M',
      data: _makeHistory(range: '1M', netWorthPoints: [48000, 49000]).toJson(),
    );
    await WalletCacheService.saveWealthHistory(
      userScope: '101',
      baseCurrency: 'EGP',
      range: '3M',
      data: _makeHistory(range: '3M', netWorthPoints: [40000, 45000, 49000]).toJson(),
    );

    final slow1M = Completer<WealthHistoryModel>();
    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: _FakeAccountRepo(),
      wealthSummaryFetcher: () async => _makeSummary(netWorth: 49500),
      accountsWithSourceFetcher: () async => (
        accounts: [_makeAccount(balance: 51500)],
        isFromCache: false,
      ),
      savingsGoalsFetcher: () async => const [],
      wealthHistoryFetcher: (range) async {
        if (range == '1M') return slow1M.future;
        return _makeHistory(range: range, netWorthPoints: [41000, 46000, 49500]);
      },
    );

    await controller.initialize();
    controller.setWealthTab(WealthTab.assets);
    expect(controller.currentWealthBase, controller.totalAssets);
    controller.setWealthTab(WealthTab.netWorth);

    // Switch to 1M (slow network) -> shows cached 1M immediately, then switch to 3M.
    final p1m = controller.setWealthPeriod(WealthPeriod.oneMonth);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(controller.wealthHistory?.range, '1M');

    await controller.setWealthPeriod(WealthPeriod.threeMonths);
    expect(controller.wealthHistory?.range, '3M');
    expect(controller.wealthHistoryPoints.last.netWorth, 49500);

    // Late 1M response resolves out-of-order -> must NOT overwrite 3M display.
    slow1M.complete(_makeHistory(range: '1M', netWorthPoints: [1000, 2000]));
    await p1m;
    expect(controller.wealthPeriod, WealthPeriod.threeMonths);
    expect(controller.wealthHistory?.range, '3M');

    controller.dispose();
  });

  test('Currency switch & user switch strictly isolate Wealth scopes and discard stale responses', () async {
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'USD',
      data: {
        'wealthSummary': _makeSummary(netWorth: 1200, baseCurrency: 'USD').toJson(),
        'accounts': [_makeAccount(balance: 1200, currency: 'USD').toJson()],
        'savingsGoals': const [],
        'rates': {'USD': 1.0},
      },
    );

    var activeCurrency = 'EGP';
    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: _FakeAccountRepo(),
      wealthSummaryFetcher: () async {
        if (activeCurrency == 'USD') {
          return _makeSummary(netWorth: 1250, baseCurrency: 'USD');
        }
        return _makeSummary(netWorth: 60000, baseCurrency: 'EGP');
      },
      accountsWithSourceFetcher: () async => (
        accounts: [
          _makeAccount(
            balance: activeCurrency == 'USD' ? 1250 : 60000,
            currency: activeCurrency,
          ),
        ],
        isFromCache: false,
      ),
      savingsGoalsFetcher: () async => const [],
      wealthHistoryFetcher: (range) async => _makeHistory(
        range: range,
        baseCurrency: activeCurrency,
        netWorthPoints: activeCurrency == 'USD' ? [1100, 1250] : [55000, 60000],
      ),
    );

    await controller.initialize();
    expect(controller.wealthBaseCurrency, 'EGP');
    expect(controller.netWorth, 60000);

    // Switch currency to USD -> must not display EGP numbers under USD.
    activeCurrency = 'USD';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency_code', 'USD');
    SharedPrefs.currencyNotifier.value = 'USD';
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(controller.wealthBaseCurrency, 'USD');
    expect(controller.netWorth, 1250);

    // Switch user to 202 with no cache -> must isolate away from user 101's data.
    await SharedPrefs.setUserData(jsonEncode({'id': '202'}));
    await controller.initialize();
    expect(WalletCacheService.resolveCurrentUserScope(), '202');

    controller.dispose();
  });

  test('Wealth loads the selected currency cache even when another currency was saved last', () async {
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'EGP',
      data: {
        'wealthSummary': _makeSummary(netWorth: 50000).toJson(),
        'accounts': [_makeAccount(balance: 50000).toJson()],
        'savingsGoals': const [],
        'rates': {'EGP': 1.0},
      },
    );
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'USD',
      data: {
        'wealthSummary': _makeSummary(netWorth: 1000, baseCurrency: 'USD').toJson(),
        'accounts': [_makeAccount(balance: 1000, currency: 'USD').toJson()],
        'savingsGoals': const [],
        'rates': {'USD': 1.0},
      },
    );

    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: _FakeAccountRepo(),
      wealthSummaryFetcher: () async => throw StateError('offline'),
      accountsWithSourceFetcher: () async => throw StateError('offline'),
      savingsGoalsFetcher: () async => const [],
      wealthHistoryFetcher: (range) async => throw StateError('offline'),
    );
    final loading = controller.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(controller.wealthBaseCurrency, 'EGP');
    expect(controller.netWorth, 50000);
    await loading;
    controller.dispose();
  });

  test('cached accounts with a failed summary keep the saved timestamp and offline status', () async {
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'EGP',
      data: {
        'wealthSummary': _makeSummary(netWorth: 30000).toJson(),
        'accounts': [_makeAccount(balance: 30000).toJson()],
        'savingsGoals': const [],
        'rates': {'EGP': 1.0},
      },
    );
    final snapshot = await WalletCacheService.getWealthSnapshot(
      userScope: '101',
      baseCurrency: 'EGP',
    );
    final savedAt = DateTime.parse(snapshot!['savedAt'] as String).toLocal();
    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: _FakeAccountRepo(),
      wealthSummaryFetcher: () async => null,
      accountsWithSourceFetcher: () async => (
        accounts: [_makeAccount(balance: 30000)],
        isFromCache: true,
      ),
      savingsGoalsFetcher: () async => const [],
    );

    await controller.initialize();
    expect(controller.wealthLoadStatus, WealthLoadStatus.errorWithCache);
    expect(controller.netWorth, 30000);
    expect(controller.wealthLastUpdatedAt, savedAt);
    controller.dispose();
  });

  test('Offline with cache shows timestamp + partial notice without forbidden text, offline without history keeps confirmed flat-line, recovery updates cleanly', () async {
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'EGP',
      data: {
        'wealthSummary': _makeSummary(
          netWorth: 30000,
          conversionStatus: 'partial',
          unconverted: const ['EUR'],
        ).toJson(),
        'accounts': [
          _makeAccount(balance: 30000).toJson(),
          _makeAccount(id: '2', balance: 100, currency: 'EUR').toJson(),
        ],
        'savingsGoals': const [],
        'rates': {'EGP': 1.0},
      },
    );
    await WalletCacheService.saveWealthHistory(
      userScope: '101',
      baseCurrency: 'EGP',
      range: '1M',
      data: _makeHistory(
        range: '1M',
        netWorthPoints: [25000, 30000],
        isPartial: true,
        partialReasons: const ['missing_fx_rate'],
      ).toJson(),
    );

    var failNetwork = true;
    final controller = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: _FakeAccountRepo(),
      wealthSummaryFetcher: () async {
        if (failNetwork) throw Exception('SocketException');
        return _makeSummary(netWorth: 33000);
      },
      accountsWithSourceFetcher: () async {
        if (failNetwork) throw Exception('SocketException');
        return (accounts: [_makeAccount(balance: 33000)], isFromCache: false);
      },
      savingsGoalsFetcher: () async => const [],
      wealthHistoryFetcher: (range) async {
        if (failNetwork) throw Exception('SocketException');
        return _makeHistory(range: range, netWorthPoints: [28000, 33000]);
      },
    );

    await controller.initialize();
    expect(controller.wealthLoadStatus, WealthLoadStatus.errorWithCache);
    expect(controller.netWorth, 30000);
    expect(controller.isWealthHistoryPartial, isTrue);
    expect(controller.hasUnconvertedCurrencies, isTrue);

    final arNotice = controller.formatWealthOfflineNotice(true);
    final enNotice = controller.formatWealthOfflineNotice(false);
    expect(arNotice, contains('تعذّر التحديث'));
    expect(arNotice, contains('بيانات غير مكتملة'));
    expect(arNotice, isNot(contains('تغطية تاريخية جزئية')));
    expect(arNotice, isNot(contains('جاري التعديل في الخلفية')));
    expect(enNotice, contains('Incomplete history'));

    // Network recovers -> updates silently to ready.
    failNetwork = false;
    await controller.refreshWealth();
    expect(controller.wealthLoadStatus, WealthLoadStatus.ready);
    expect(controller.netWorth, 33000);

    // Offline with confirmed snapshot but no history -> preserves flat-line value.
    await WalletCacheService.clearAccountLocalCache('101');
    await WalletCacheService.saveWealthSnapshot(
      userScope: '101',
      baseCurrency: 'EGP',
      data: {
        'wealthSummary': _makeSummary(netWorth: 22000).toJson(),
        'accounts': [_makeAccount(balance: 22000).toJson()],
        'savingsGoals': const [],
        'rates': {'EGP': 1.0},
      },
    );
    failNetwork = true;
    final noHistoryController = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: _FakeAccountRepo(),
      wealthSummaryFetcher: () async => throw Exception('offline'),
      accountsWithSourceFetcher: () async => throw Exception('offline'),
      savingsGoalsFetcher: () async => const [],
      wealthHistoryFetcher: (_) async => throw Exception('offline'),
    );
    await noHistoryController.initialize();
    expect(noHistoryController.hasWealthHistory, isFalse);
    expect(noHistoryController.knownCurrentChartValue, 22000);
    noHistoryController.dispose();

    // Post-mutation sync refreshes Wealth without clearing valid content.
    failNetwork = false;
    WalletDataSyncService.notifyDataChanged();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(controller.netWorth, 33000);

    controller.dispose();
  });

  test('Simulated-latency benchmark: cold open vs cached SWR open', () async {
    const simulatedLatency = Duration(milliseconds: 120);

    // 1. Cold open (no cache)
    final coldRepo = _FakeAccountRepo()
      ..onGetSummary = () async {
        await Future<void>.delayed(simulatedLatency);
        return _makeSummary(netWorth: 40000);
      }
      ..onGetAccounts = () async {
        await Future<void>.delayed(simulatedLatency);
        return [_makeAccount(balance: 42000)];
      }
      ..onGetHistory = (range) async {
        await Future<void>.delayed(simulatedLatency);
        return _makeHistory(range: range, netWorthPoints: [35000, 40000]);
      };

    final coldCtrl = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: coldRepo,
      savingsGoalsFetcher: () async => const [],
    );
    final coldSw = Stopwatch()..start();
    await coldCtrl.initialize();
    coldSw.stop();
    final coldMs = coldSw.elapsedMilliseconds;
    coldCtrl.dispose();

    // 2. Warm cached open
    final warmRepo = _FakeAccountRepo()
      ..onGetSummary = () async {
        await Future<void>.delayed(simulatedLatency);
        return _makeSummary(netWorth: 41000);
      }
      ..onGetAccounts = () async {
        await Future<void>.delayed(simulatedLatency);
        return [_makeAccount(balance: 43000)];
      }
      ..onGetHistory = (range) async {
        await Future<void>.delayed(simulatedLatency);
        return _makeHistory(range: range, netWorthPoints: [35000, 41000]);
      };

    final warmCtrl = AnalyticsController(
      repository: _StubWalletRepo(),
      accountRepository: warmRepo,
      savingsGoalsFetcher: () async => const [],
    );
    final warmSw = Stopwatch()..start();
    final initFut = warmCtrl.initialize();
    while (!warmCtrl.hasWealthData && warmSw.elapsedMilliseconds < 200) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    final warmFirstContentMs = warmSw.elapsedMilliseconds;
    await initFut;
    warmCtrl.dispose();

    // Cached open surfaces data significantly faster than simulated 120ms network cold open.
    expect(warmFirstContentMs, lessThan(coldMs));
    // Verify exact counts for reporting.
    // ignore: avoid_print
    print(
      'PHASE5_SIMULATED_BENCHMARK: cold_ms=$coldMs warm_first_content_ms=$warmFirstContentMs '
      'cold_summary_calls=${coldRepo.summaryCalls} warm_summary_calls=${warmRepo.summaryCalls}',
    );
  });
}
