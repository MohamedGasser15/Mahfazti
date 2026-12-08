import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_ios_view.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubWalletRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    return WalletSummary(
      totalIncome: 10000,
      totalExpenses: 3000,
      netSavings: 7000,
      transactionCount: 5,
      expensesByCategory: const [],
      incomeByCategory: const [],
    );
  }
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
    SharedPreferences.setMockInitialValues({'selected_currency': 'EGP'});
    await SharedPrefs.init();
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_alpha'}));
    await WalletCacheService.invalidateAll();
  });

  test(
    'initialize() sends each Wealth request only once and avoids duplicate tab-return loads',
    () async {
      var accountsCalls = 0;
      var summaryCalls = 0;
      var goalsCalls = 0;
      var historyCalls = 0;

      final controller = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async {
          accountsCalls++;
          return (
            accounts: const [
              AccountItem(
                id: '1',
                name: 'CIB Bank',
                type: 'bank',
                balance: 25000,
                icon: Icons.account_balance,
              ),
            ],
            isFromCache: false,
          );
        },
        wealthSummaryFetcher: () async {
          summaryCalls++;
          return const TotalWealthSummaryModel(
            netWorth: 25000,
            totalLiquidBalance: 25000,
            totalAssetsValue: 0,
            totalDebtsAndCredit: 0,
            baseCurrency: 'EGP',
            accountsCount: 1,
          );
        },
        savingsGoalsFetcher: () async {
          goalsCalls++;
          return const [];
        },
        exchangeRateFetcher: (_, _) async => 1.0,
        wealthHistoryFetcher: (range) async {
          historyCalls++;
          return WealthHistoryModel(
            range: range,
            baseCurrency: 'EGP',
            hasHistory: true,
            points: [
              WealthHistoryPointModel(
                date: DateTime(2026, 11, 10),
                netWorth: 20000,
                totalLiquidBalance: 20000,
                totalAssetsValue: 0,
                totalDebtsAndCredit: 0,
              ),
              WealthHistoryPointModel(
                date: DateTime(2026, 12, 7),
                netWorth: 25000,
                totalLiquidBalance: 25000,
                totalAssetsValue: 0,
                totalDebtsAndCredit: 0,
              ),
            ],
          );
        },
      );

      await controller.initialize();
      expect(accountsCalls, 1);
      expect(summaryCalls, 1);
      expect(goalsCalls, 1);
      expect(historyCalls, 1);

      // Calling initialize() again (e.g. returning to tab) must not re-fetch clean data.
      await controller.initialize();
      expect(accountsCalls, 1);
      expect(summaryCalls, 1);
      expect(goalsCalls, 1);
      expect(historyCalls, 1);

      controller.dispose();
    },
  );

  test(
    'hydrates cached Wealth snapshot + per-period history instantly while refreshing in background',
    () async {
      // 1. Seed user_alpha cache via an initial controller load.
      final seedController = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async => (
          accounts: const [
            AccountItem(
              id: '1',
              name: 'Cached Bank',
              type: 'bank',
              balance: 40000,
              icon: Icons.account_balance,
            ),
          ],
          isFromCache: false,
        ),
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 40000,
          totalLiquidBalance: 40000,
          totalAssetsValue: 0,
          totalDebtsAndCredit: 0,
          baseCurrency: 'EGP',
          accountsCount: 1,
        ),
        savingsGoalsFetcher: () async => const [],
        exchangeRateFetcher: (_, _) async => 1.0,
        wealthHistoryFetcher: (range) async => WealthHistoryModel(
          range: range,
          baseCurrency: 'EGP',
          hasHistory: true,
          points: [
            WealthHistoryPointModel(
              date: DateTime(2026, 11, 7),
              netWorth: 35000,
              totalLiquidBalance: 35000,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
            WealthHistoryPointModel(
              date: DateTime(2026, 12, 7),
              netWorth: 40000,
              totalLiquidBalance: 40000,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
          ],
        ),
      );
      await seedController.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      seedController.dispose();

      // 2. Open a fresh controller with a pending network request.
      final accountsCompleter =
          Completer<({List<AccountItem> accounts, bool isFromCache})>();
      final historyCompleter = Completer<WealthHistoryModel?>();
      final controller2 = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () => accountsCompleter.future,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 55000,
          totalLiquidBalance: 55000,
          totalAssetsValue: 0,
          totalDebtsAndCredit: 0,
          baseCurrency: 'EGP',
          accountsCount: 1,
        ),
        savingsGoalsFetcher: () async => const [],
        exchangeRateFetcher: (_, _) async => 1.0,
        wealthHistoryFetcher: (_) => historyCompleter.future,
      );

      final initFuture = controller2.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      // Cached values are already visible while network is still in flight!
      expect(controller2.hasWealthData, isTrue);
      expect(controller2.totalAssets, 40000.0);
      expect(controller2.trendPoints, [35000.0, 40000.0]);
      expect(
        controller2.wealthLoadStatus,
        WealthLoadStatus.backgroundRefreshing,
      );

      // Complete background refresh with fresh data.
      accountsCompleter.complete((
        accounts: const [
          AccountItem(
            id: '1',
            name: 'Cached Bank',
            type: 'bank',
            balance: 55000,
            icon: Icons.account_balance,
          ),
        ],
        isFromCache: false,
      ));
      historyCompleter.complete(
        WealthHistoryModel(
          range: '1M',
          baseCurrency: 'EGP',
          hasHistory: true,
          points: [
            WealthHistoryPointModel(
              date: DateTime(2026, 11, 7),
              netWorth: 35000,
              totalLiquidBalance: 35000,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
            WealthHistoryPointModel(
              date: DateTime(2026, 12, 7),
              netWorth: 55000,
              totalLiquidBalance: 55000,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
          ],
        ),
      );
      await initFuture;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(controller2.wealthLoadStatus, WealthLoadStatus.ready);
      expect(controller2.totalAssets, 55000.0);
      expect(controller2.trendPoints, [35000.0, 55000.0]);

      controller2.dispose();
    },
  );

  test(
    'switching chart period caches each range separately, never shows wrong range, and does not re-fetch accounts',
    () async {
      var accountsCalls = 0;
      final threeMonthCompleter = Completer<WealthHistoryModel?>();

      final controller = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async {
          accountsCalls++;
          return (
            accounts: const [
              AccountItem(
                id: '1',
                name: 'Bank',
                type: 'bank',
                balance: 10000,
                icon: Icons.account_balance,
              ),
            ],
            isFromCache: false,
          );
        },
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 10000,
          totalLiquidBalance: 10000,
          totalAssetsValue: 0,
          totalDebtsAndCredit: 0,
          baseCurrency: 'EGP',
          accountsCount: 1,
        ),
        savingsGoalsFetcher: () async => const [],
        exchangeRateFetcher: (_, _) async => 1.0,
        wealthHistoryFetcher: (range) async {
          if (range == '3M') return threeMonthCompleter.future;
          return WealthHistoryModel(
            range: range,
            baseCurrency: 'EGP',
            hasHistory: true,
            points: [
              WealthHistoryPointModel(
                date: DateTime(2026, 11, 7),
                netWorth: 9000,
                totalLiquidBalance: 9000,
                totalAssetsValue: 0,
                totalDebtsAndCredit: 0,
              ),
              WealthHistoryPointModel(
                date: DateTime(2026, 12, 7),
                netWorth: 10000,
                totalLiquidBalance: 10000,
                totalAssetsValue: 0,
                totalDebtsAndCredit: 0,
              ),
            ],
          );
        },
      );

      await controller.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(accountsCalls, 1);
      expect(controller.trendPoints, [9000.0, 10000.0]);

      // Switch to 3M while 3M is pending: must NOT show 1M's points!
      final switchFuture = controller.setWealthPeriod(WealthPeriod.threeMonths);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(controller.trendPoints, isEmpty);
      expect(controller.isWealthHistoryLoading, isTrue);
      expect(accountsCalls, 1); // Did NOT re-fetch accounts!

      threeMonthCompleter.complete(
        WealthHistoryModel(
          range: '3M',
          baseCurrency: 'EGP',
          hasHistory: true,
          points: [
            WealthHistoryPointModel(
              date: DateTime(2026, 9, 7),
              netWorth: 5000,
              totalLiquidBalance: 5000,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
            WealthHistoryPointModel(
              date: DateTime(2026, 12, 7),
              netWorth: 10000,
              totalLiquidBalance: 10000,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
          ],
        ),
      );
      await switchFuture;
      expect(controller.trendPoints, [5000.0, 10000.0]);

      // Switch back to 1M: 1M cached points appear immediately!
      unawaited(controller.setWealthPeriod(WealthPeriod.oneMonth));
      expect(controller.trendPoints, [9000.0, 10000.0]);
      expect(accountsCalls, 1);

      controller.dispose();
    },
  );

  test(
    'isolates cache per user and clears all Wealth cache on logout',
    () async {
      // Save snapshot for user_alpha
      await WalletCacheService.saveWealthSnapshot(
        userScope: 'user_alpha',
        baseCurrency: 'EGP',
        data: {
          'accounts': [
            const AccountItem(
              id: '1',
              name: 'Alpha Secret Bank',
              type: 'bank',
              balance: 999999,
              icon: Icons.account_balance,
            ).toJson(),
          ],
          'savingsGoals': const [],
          'rates': const <String, double>{},
        },
      );

      // Switch to user_beta
      await SharedPrefs.setUserData(jsonEncode({'id': 'user_beta'}));
      final completer =
          Completer<({List<AccountItem> accounts, bool isFromCache})>();
      final betaController = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () => completer.future,
        wealthSummaryFetcher: () async => null,
        savingsGoalsFetcher: () async => const [],
        wealthHistoryFetcher: (_) async => null,
      );

      final initFuture = betaController.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Must NOT see Alpha's 999,999 balance!
      expect(betaController.hasWealthData, isFalse);
      expect(betaController.totalAssets, 0.0);

      completer.complete((accounts: <AccountItem>[], isFromCache: false));
      await initFuture;
      betaController.dispose();

      // Logout invalidation clears all Wealth caches.
      await WalletCacheService.invalidateAll();
      expect(
        await WalletCacheService.getWealthSnapshot(userScope: 'user_alpha'),
        isNull,
      );
    },
  );

  test(
    'offline failure preserves cached data with errorWithCache and sets errorWithoutCache when empty',
    () async {
      // Without cache: network failure -> errorWithoutCache
      final noCacheController = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async => throw Exception('No internet'),
        wealthSummaryFetcher: () async => throw Exception('No internet'),
        savingsGoalsFetcher: () async => const [],
        wealthHistoryFetcher: (_) async => throw Exception('No internet'),
      );
      await noCacheController.initialize();
      expect(
        noCacheController.wealthLoadStatus,
        WealthLoadStatus.errorWithoutCache,
      );
      expect(noCacheController.hasWealthData, isFalse);
      noCacheController.dispose();

      // With cache: network failure -> preserves data + errorWithCache
      await WalletCacheService.saveWealthSnapshot(
        userScope: 'user_alpha',
        baseCurrency: 'EGP',
        data: {
          'accounts': [
            const AccountItem(
              id: '1',
              name: 'Saved Bank',
              type: 'bank',
              balance: 12000,
              icon: Icons.account_balance,
            ).toJson(),
          ],
          'savingsGoals': const [],
          'rates': const <String, double>{},
        },
      );
      final withCacheController = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async => throw Exception('Offline'),
        wealthSummaryFetcher: () async => throw Exception('Offline'),
        savingsGoalsFetcher: () async => const [],
        wealthHistoryFetcher: (_) async => throw Exception('Offline'),
      );
      await withCacheController.initialize();
      expect(withCacheController.hasWealthData, isTrue);
      expect(withCacheController.totalAssets, 12000.0);
      expect(
        withCacheController.wealthLoadStatus,
        WealthLoadStatus.errorWithCache,
      );
      withCacheController.dispose();
    },
  );

  test(
    'user switch starts a new history request even while the old one is pending',
    () async {
      final oldHistory = Completer<WealthHistoryModel?>();
      var alphaHistoryCalls = 0;
      var betaHistoryCalls = 0;
      final controller = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async => (
          accounts: [
            AccountItem(
              id: '1',
              name: 'Bank',
              type: 'bank',
              balance:
                  WalletCacheService.resolveCurrentUserScope() == 'user_beta'
                  ? 200.0
                  : 100.0,
              icon: Icons.account_balance,
            ),
          ],
          isFromCache: false,
        ),
        wealthSummaryFetcher: () async => null,
        savingsGoalsFetcher: () async => const [],
        wealthHistoryFetcher: (range) async {
          if (WalletCacheService.resolveCurrentUserScope() == 'user_beta') {
            betaHistoryCalls++;
            return WealthHistoryModel(
              range: range,
              baseCurrency: 'EGP',
              hasHistory: true,
              points: [
                WealthHistoryPointModel(
                  date: DateTime(2026, 12, 1),
                  netWorth: 180,
                  totalLiquidBalance: 180,
                  totalAssetsValue: 0,
                  totalDebtsAndCredit: 0,
                ),
                WealthHistoryPointModel(
                  date: DateTime(2026, 12, 7),
                  netWorth: 200,
                  totalLiquidBalance: 200,
                  totalAssetsValue: 0,
                  totalDebtsAndCredit: 0,
                ),
              ],
            );
          }
          alphaHistoryCalls++;
          if (alphaHistoryCalls == 1) {
            return WealthHistoryModel(range: range, baseCurrency: 'EGP');
          }
          return oldHistory.future;
        },
      );

      await controller.initialize();
      await controller.refreshWealth();
      expect(alphaHistoryCalls, 2);
      await SharedPrefs.setUserData(jsonEncode({'id': 'user_beta'}));
      await controller.initialize();
      expect(betaHistoryCalls, 1);
      expect(controller.totalAssets, 200);
      expect(controller.trendPoints, [180, 200]);

      oldHistory.complete(
        WealthHistoryModel(
          range: '1M',
          baseCurrency: 'EGP',
          hasHistory: true,
          points: [
            WealthHistoryPointModel(
              date: DateTime(2026, 12, 1),
              netWorth: 90,
              totalLiquidBalance: 90,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
            WealthHistoryPointModel(
              date: DateTime(2026, 12, 7),
              netWorth: 100,
              totalLiquidBalance: 100,
              totalAssetsValue: 0,
              totalDebtsAndCredit: 0,
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.trendPoints, [180, 200]);
      controller.dispose();
    },
  );

  test(
    'mutation dirties old cache before refreshed snapshot is saved',
    () async {
      await WalletCacheService.saveWealthSnapshot(
        userScope: 'user_alpha',
        baseCurrency: 'EGP',
        data: const {'version': 'old'},
      );
      WalletDataSyncService.notifyDataChanged();
      await WalletCacheService.saveWealthSnapshot(
        userScope: 'user_alpha',
        baseCurrency: 'EGP',
        data: const {'version': 'fresh'},
      );
      final snapshot = await WalletCacheService.getWealthSnapshot(
        userScope: 'user_alpha',
      );
      expect(snapshot?['dirty'], isFalse);
      expect((snapshot?['data'] as Map<String, dynamic>)['version'], 'fresh');
    },
  );

  test('Home and Budget cache stay separate across users', () async {
    await WalletCacheService.saveHome(const {'owner': 'alpha'});
    await WalletCacheService.saveBudget(const {'owner': 'alpha'});
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_beta'}));
    expect(await WalletCacheService.getHome(), isNull);
    expect(await WalletCacheService.getBudget(), isNull);
    await WalletCacheService.saveHome(const {'owner': 'beta'});
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_alpha'}));
    expect((await WalletCacheService.getHome())?['owner'], 'alpha');
    expect((await WalletCacheService.getBudget())?['owner'], 'alpha');
  });

  testWidgets(
    'WalletDataSyncService marks cache dirty and refreshes in background without blanking UI',
    (tester) async {
      var balance = 30000.0;
      final controller = AnalyticsController(
        repository: _StubWalletRepo(),
        accountsWithSourceFetcher: () async => (
          accounts: [
            AccountItem(
              id: '1',
              name: 'Live Bank',
              type: 'bank',
              balance: balance,
              icon: Icons.account_balance,
            ),
          ],
          isFromCache: false,
        ),
        wealthSummaryFetcher: () async => TotalWealthSummaryModel(
          netWorth: balance,
          totalLiquidBalance: balance,
          totalAssetsValue: 0,
          totalDebtsAndCredit: 0,
          baseCurrency: 'EGP',
          accountsCount: 1,
        ),
        savingsGoalsFetcher: () async => const [],
        exchangeRateFetcher: (_, _) async => 1.0,
        wealthHistoryFetcher: (range) async => WealthHistoryModel(
          range: range,
          baseCurrency: 'EGP',
          hasHistory: false,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AnalyticsIosView(controller: controller),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('E£ 30,000'), findsWidgets);

      // Mutate transaction / balance and notify sync bus
      balance = 42000.0;
      WalletDataSyncService.notifyDataChanged();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('E£ 42,000'), findsWidgets);
      expect(
        find.byKey(const ValueKey('wealth_initial_loading_indicator')),
        findsNothing,
      );

      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      controller.dispose();
    },
  );
}
