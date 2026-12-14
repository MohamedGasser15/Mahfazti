import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_android_view.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_ios_view.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_seed.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/wealth_spline_chart.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRepository extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    return WalletSummary(
      totalIncome: 8200,
      totalExpenses: 5750,
      netSavings: 2450,
      transactionCount: 42,
      expensesByCategory: const [
        CategorySummary(
          categoryId: 1,
          categoryNameAr: 'طعام',
          categoryNameEn: 'Food & Dining',
          total: 1955,
          count: 8,
        ),
        CategorySummary(
          categoryId: 2,
          categoryNameAr: 'تسوق',
          categoryNameEn: 'Shopping',
          total: 1380,
          count: 5,
        ),
        CategorySummary(
          categoryId: 4,
          categoryNameAr: 'مواصلات',
          categoryNameEn: 'Transportation',
          total: 920,
          count: 6,
        ),
        CategorySummary(
          categoryId: 3,
          categoryNameAr: 'فواتير',
          categoryNameEn: 'Bills',
          total: 690,
          count: 4,
        ),
        CategorySummary(
          categoryId: 3,
          categoryNameAr: 'صحة',
          categoryNameEn: 'Health',
          total: 460,
          count: 2,
        ),
        CategorySummary(
          categoryId: 3,
          categoryNameAr: 'ترفيه',
          categoryNameEn: 'Entertainment',
          total: 230,
          count: 1,
        ),
        CategorySummary(
          categoryId: 3,
          categoryNameAr: 'أخرى',
          categoryNameEn: 'Other',
          total: 115,
          count: 1,
        ),
      ],
      incomeByCategory: const [
        CategorySummary(
          categoryId: 10,
          categoryNameAr: 'راتب',
          categoryNameEn: 'Salary',
          total: 8200,
          count: 1,
        ),
      ],
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget view, {
  required Size size,
  required bool rtl,
  required bool dark,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp(
        locale: rtl ? const Locale('ar') : const Locale('en'),
        supportedLocales: const [Locale('en', 'US'), Locale('ar', 'SA')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        home: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: view,
        ),
      ),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(() => PlatformInfo.setForceIOS26(null));

  setUp(() async {
    PlatformInfo.setForceIOS26(true);
    SharedPreferences.setMockInitialValues({'selected_currency': 'EGP'});
    try {
      await SharedPrefs.init();
    } catch (_) {
      // Secure storage is not available in the test environment.
    }
  });

  for (final rtl in [false, true]) {
    testWidgets('android analytics layout · rtl=$rtl', (tester) async {
      final controller = AnalyticsController(repository: _FakeRepository());
      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(393, 852),
        rtl: rtl,
        dark: true,
      );
      expect(tester.takeException(), isNull);
      controller.dispose();
    });

    testWidgets('ios analytics layout · rtl=$rtl', (tester) async {
      final controller = AnalyticsController(repository: _FakeRepository());
      await _pump(
        tester,
        AnalyticsIosView(controller: controller),
        size: const Size(393, 852),
        rtl: rtl,
        dark: true,
        textScale: 0.6,
      );
      expect(tester.takeException(), isNull);
      controller.dispose();
    });
  }

  testWidgets('android analytics layout · small phone', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsAndroidView(controller: controller),
      size: const Size(320, 640),
      rtl: false,
      dark: true,
    );
    expect(tester.takeException(), isNull);
    controller.dispose();
  });

  testWidgets('wealth spline chart scrubbing and period change', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(390, 844),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);

    // Find WealthSplineChart
    final chartFinder = find.byType(WealthSplineChart);
    expect(chartFinder, findsOneWidget);

    // Perform pan/drag gesture across the chart (scrubbing)
    final gesture = await tester.startGesture(tester.getCenter(chartFinder));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);

    // Switch periods to trigger liquid morphing
    controller.setWealthPeriod(WealthPeriod.threeMonths);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 300));

    controller.setWealthTab(WealthTab.assets);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    controller.dispose();
  });

  test('sample summary stays blank when no mock transactions are seeded', () {
    final now = DateTime.now();
    final to = DateTime(now.year, now.month, now.day, 23, 59, 59);

    for (final days in [7, 30, 90]) {
      final from = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: days - 1));
      final summary = buildSampleSummary(from: from, to: to);
      expect(isBlankSummary(summary), isTrue, reason: 'days=$days');
      expect(summary.transactionCount, equals(0), reason: 'days=$days');
    }
  });

  test('WealthHistoryPointModel.fromJson preserves calendar date and rejects invalid dates', () {
    final utcMidnight = WealthHistoryPointModel.fromJson({
      'date': '2026-12-06T00:00:00Z',
      'netWorth': 1000,
      'totalLiquidBalance': 1000,
      'totalAssetsValue': 0,
      'totalDebtsAndCredit': 0,
    });
    expect(utcMidnight.date, equals(DateTime(2026, 12, 6)));

    final offsetDate = WealthHistoryPointModel.fromJson({
      'date': '2026-12-06T23:30:00-05:00',
      'netWorth': 1000,
      'totalLiquidBalance': 1000,
      'totalAssetsValue': 0,
      'totalDebtsAndCredit': 0,
    });
    expect(offsetDate.date, equals(DateTime(2026, 12, 6)));

    expect(
      () => WealthHistoryPointModel.fromJson({
        'date': 'not-a-date',
        'netWorth': 1000,
      }),
      throwsFormatException,
    );
    expect(
      () => WealthHistoryPointModel.fromJson({'netWorth': 1000}),
      throwsFormatException,
    );
  });

  testWidgets('partial start vs complete today hides misleading jump percentage and shows reliable state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AnalyticsController(
      repository: _FakeRepository(),
      accountsWithSourceFetcher: () async => (
        accounts: [
          AccountItem(
            id: '1',
            name: 'Cash',
            type: 'cash',
            balance: 9010658518,
            icon: Icons.account_balance_wallet,
          ),
        ],
        isFromCache: false,
      ),
      wealthSummaryFetcher: () async => null,
      savingsGoalsFetcher: () async => const [],
      exchangeRateFetcher: (_, _) async => 1.0,
      wealthHistoryFetcher: (_) async => WealthHistoryModel(
        range: '1M',
        baseCurrency: 'EGP',
        hasHistory: true,
        isPartialHistory: true,
        partialReasonCodes: const ['missing_historical_fx'],
        points: [
          WealthHistoryPointModel(
            date: DateTime(2026, 11, 8),
            netWorth: -2050012,
            totalLiquidBalance: -2050012,
            totalAssetsValue: 0,
            totalDebtsAndCredit: 0,
            isPartial: true,
          ),
          WealthHistoryPointModel(
            date: DateTime(2026, 12, 7),
            netWorth: 9010658518,
            totalLiquidBalance: 9010658518,
            totalAssetsValue: 0,
            totalDebtsAndCredit: 0,
            isPartial: false,
          ),
        ],
      ),
    );
    await controller.refreshWealth();
    await tester.pump();

    expect(controller.hasReliableWealthDelta, isFalse);
    expect(controller.deltaAmount, equals(0.0));

    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: true,
      dark: true,
    );
    expect(find.text('مقارنة غير موثوقة'), findsNothing);
    expect(find.textContaining('439641'), findsNothing);
    expect(find.byKey(const ValueKey('wealth_ios_add_btn')), findsOneWidget);
    expect(find.byType(GlassIconButton), findsNothing);
    expect(tester.takeException(), isNull);
    controller.dispose();
  });

  test('wealth tabs and periods reflect real wealth history and actual dates', () async {
    SharedPreferences.setMockInitialValues({});
    final d1 = DateTime(2026, 11, 1);
    final d2 = DateTime(2026, 11, 15);
    final d3 = DateTime(2026, 12, 1);

    final historyByRange = {
      '1M': WealthHistoryModel(
        range: '1M',
        baseCurrency: 'EGP',
        fromDate: d2,
        toDate: d3,
        hasHistory: true,
        points: [
          WealthHistoryPointModel(
            date: d2,
            netWorth: 9000,
            totalLiquidBalance: 4000,
            totalAssetsValue: 6000,
            totalDebtsAndCredit: 1000,
          ),
          WealthHistoryPointModel(
            date: d3,
            netWorth: 12000,
            totalLiquidBalance: 5000,
            totalAssetsValue: 8000,
            totalDebtsAndCredit: 1000,
          ),
        ],
      ),
      '3M': WealthHistoryModel(
        range: '3M',
        baseCurrency: 'EGP',
        fromDate: d1,
        toDate: d3,
        hasHistory: true,
        isPartialHistory: true,
        partialReasonCodes: const ['missing_historical_fx'],
        unconvertedCurrencies: const ['USD'],
        points: [
          WealthHistoryPointModel(
            date: d1,
            netWorth: -500,
            totalLiquidBalance: 500,
            totalAssetsValue: 0,
            totalDebtsAndCredit: 1000,
            isPartial: true,
            unconvertedCurrencies: const ['USD'],
          ),
          WealthHistoryPointModel(
            date: d2,
            netWorth: 9000,
            totalLiquidBalance: 4000,
            totalAssetsValue: 6000,
            totalDebtsAndCredit: 1000,
          ),
          WealthHistoryPointModel(
            date: d3,
            netWorth: 12000,
            totalLiquidBalance: 5000,
            totalAssetsValue: 8000,
            totalDebtsAndCredit: 1000,
          ),
        ],
      ),
    };

    final controller = AnalyticsController(
      repository: _FakeRepository(),
      accountsWithSourceFetcher: () async => (
        accounts: [
          AccountItem(
            id: '1',
            name: 'Cash',
            type: 'cash',
            balance: 12000,
            icon: Icons.account_balance_wallet,
          ),
        ],
        isFromCache: false,
      ),
      wealthSummaryFetcher: () async => null,
      savingsGoalsFetcher: () async => const [],
      exchangeRateFetcher: (_, _) async => 1.0,
      wealthHistoryFetcher: (range) async =>
          historyByRange[range] ?? historyByRange['1M'],
    );

    await controller.refreshWealth();
    await Future<void>.delayed(Duration.zero);

    // 1M Net worth: [9000, 12000]
    expect(controller.trendPoints, equals([9000.0, 12000.0]));
    expect(controller.dateForPointIndex(0), equals(d2));
    expect(controller.dateForPointIndex(1), equals(d3));
    expect(controller.deltaAmount, equals(3000.0));

    // Switch tab to Assets -> [10000, 13000]
    controller.setWealthTab(WealthTab.assets);
    expect(controller.trendPoints, equals([10000.0, 13000.0]));

    // Switch tab to Debt -> [1000, 1000] (flat series)
    controller.setWealthTab(WealthTab.debt);
    expect(controller.trendPoints, equals([1000.0, 1000.0]));
    expect(controller.chartMinY, lessThan(1000.0));
    expect(controller.chartMaxY, greaterThan(1000.0));

    // Switch period to 3M (has negative NetWorth and partial history)
    await controller.setWealthPeriod(WealthPeriod.threeMonths);
    await Future<void>.delayed(Duration.zero);
    controller.setWealthTab(WealthTab.netWorth);
    expect(controller.trendPoints, equals([-500.0, 9000.0, 12000.0]));
    expect(controller.chartMinY, lessThan(-500.0));
    expect(controller.chartMaxY, greaterThan(12000.0));
    expect(controller.isWealthHistoryPartial, isTrue);

    controller.dispose();
  });

  testWidgets('WealthSplineChart handles loading, error, empty, flat zero, and negative series', (tester) async {
    // 1. Loading
    await _pump(
      tester,
      const WealthSplineChart(
        points: [],
        isDark: false,
        isLoading: true,
      ),
      size: const Size(360, 240),
      rtl: false,
      dark: false,
    );
    expect(find.text('Loading wealth history...'), findsOneWidget);

    // 2. Error with retry
    var retried = false;
    await _pump(
      tester,
      WealthSplineChart(
        points: const [],
        isDark: false,
        errorMessage: 'Network error',
        onRetry: () => retried = true,
      ),
      size: const Size(360, 240),
      rtl: false,
      dark: false,
    );
    expect(find.text('Failed to load wealth history'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);

    // 3a. Empty (0 points)
    await _pump(
      tester,
      const WealthSplineChart(
        points: [],
        isDark: true,
      ),
      size: const Size(360, 240),
      rtl: false,
      dark: true,
    );
    expect(find.text('No historical trend data yet'), findsOneWidget);

    // 3b. Single point renders flat horizontal LineChart with caption
    await _pump(
      tester,
      const WealthSplineChart(
        points: [1000.0],
        isDark: true,
      ),
      size: const Size(360, 240),
      rtl: false,
      dark: true,
    );
    expect(find.byType(LineChart), findsOneWidget);
    expect(
      find.text('Current value only — no historical trend yet'),
      findsOneWidget,
    );

    // 4. Flat zero series renders actual LineChart
    await _pump(
      tester,
      const WealthSplineChart(
        points: [0.0, 0.0, 0.0],
        isDark: false,
      ),
      size: const Size(360, 240),
      rtl: false,
      dark: false,
    );
    expect(find.byType(LineChart), findsOneWidget);

    // 5. Negative series renders actual LineChart
    await _pump(
      tester,
      const WealthSplineChart(
        points: [-1500.0, -800.0, 200.0],
        isDark: true,
        minY: -1670.0,
        maxY: 336.0,
      ),
      size: const Size(360, 240),
      rtl: true,
      dark: true,
    );
    expect(find.byType(LineChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('annual wealth chart renders recorded weekly points and keeps the latest value', (tester) async {
    final values = List<double>.generate(365, (index) => 500000 + index * 100);
    values[364] = 3771573;
    await _pump(
      tester,
      WealthSplineChart(
        points: values,
        isDark: true,
        maxDisplayPoints: 53,
      ),
      size: const Size(360, 240),
      rtl: true,
      dark: true,
    );

    final chart = tester.widget<LineChart>(find.byType(LineChart));
    final line = chart.data.lineBarsData.single;
    expect(line.spots, hasLength(53));
    expect(line.spots.first, const FlSpot(0, 500000));
    expect(line.spots.last, const FlSpot(364, 3771573));
    expect(line.isCurved, isFalse);
    expect(line.belowBarData.show, isFalse);
    expect(chart.data.maxX, 364);
    expect(tester.takeException(), isNull);
  });

  testWidgets('analytics views display partial history banner when history has gaps', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AnalyticsController(
      repository: _FakeRepository(),
      accountsWithSourceFetcher: () async => (
        accounts: [
          AccountItem(
            id: '1',
            name: 'Cash',
            type: 'cash',
            balance: 2000,
            icon: Icons.account_balance_wallet,
          ),
        ],
        isFromCache: false,
      ),
      wealthSummaryFetcher: () async => null,
      savingsGoalsFetcher: () async => const [],
      exchangeRateFetcher: (_, _) async => 1.0,
      wealthHistoryFetcher: (_) async => WealthHistoryModel(
        range: '1M',
        baseCurrency: 'EGP',
        hasHistory: true,
        isPartialHistory: true,
        partialReasonCodes: const ['missing_historical_fx'],
        points: [
          WealthHistoryPointModel(
            date: DateTime(2026, 11, 10),
            netWorth: 1000,
            totalLiquidBalance: 1000,
            totalAssetsValue: 0,
            totalDebtsAndCredit: 0,
            isPartial: true,
          ),
          WealthHistoryPointModel(
            date: DateTime(2026, 12, 1),
            netWorth: 2000,
            totalLiquidBalance: 2000,
            totalAssetsValue: 0,
            totalDebtsAndCredit: 0,
          ),
        ],
      ),
    );
    await controller.refreshWealth();
    await tester.pump();

    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: true,
      dark: true,
    );
    expect(
      find.textContaining('تغطية تاريخية جزئية'),
      findsNothing,
    );
    expect(find.byType(LineChart), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.dispose();
  });

  testWidgets('spendable row expands and renders user accounts', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsAndroidView(controller: controller),
      size: const Size(393, 852),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);

    // Find Spendable Row and tap it to expand
    final spendableFinder = find.text('SPENDABLE');
    expect(spendableFinder, findsOneWidget);

    await tester.ensureVisible(spendableFinder);
    await tester.pumpAndSettle();

    await tester.tap(spendableFinder);
    await tester.pumpAndSettle();

    // Verify spendable accounts are now rendered inside the expanded card
    expect(controller.spendableAccounts, isNotEmpty);
    for (final account in controller.spendableAccounts) {
      expect(find.text(account.displayName(isAr: false)), findsOneWidget);
    }

    controller.dispose();
  });

  testWidgets('ios top add button is glass and spendable section is collapsed by default', (tester) async {
    final controller = AnalyticsController(
      repository: _FakeRepository(),
      accountsWithSourceFetcher: () async => (
        accounts: [
          AccountItem(
            id: '1',
            name: 'Wallet Cash',
            type: 'cash',
            balance: 1500,
            icon: Icons.account_balance_wallet,
          ),
          AccountItem(
            id: '2',
            name: 'Bank Account',
            type: 'bank',
            balance: 2500,
            icon: Icons.account_balance,
          ),
          AccountItem(
            id: '3',
            name: 'Certificate',
            type: 'certificate',
            balance: 10000,
            icon: Icons.verified,
          ),
        ],
        isFromCache: false,
      ),
      wealthSummaryFetcher: () async => null,
      savingsGoalsFetcher: () async => const [],
      exchangeRateFetcher: (_, _) async => 1.0,
      wealthHistoryFetcher: (_) async => WealthHistoryModel(
        range: '1M',
        baseCurrency: 'EGP',
        hasHistory: false,
      ),
    );
    await controller.refreshWealth();
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);

    // Verify top add button exists and uses GlassButton/Cupertino fallback (not GlassIconButton)
    expect(find.byKey(const ValueKey('wealth_ios_add_btn')), findsOneWidget);
    expect(find.byType(GlassIconButton), findsNothing);
    expect(find.byIcon(CupertinoIcons.add), findsOneWidget);

    // Goals button must not appear anywhere in Wealth
    expect(find.byKey(const ValueKey('wealth_goals_overview_btn')), findsNothing);
    expect(find.text('Goals'), findsNothing);
    expect(find.text('الأهداف'), findsNothing);

    // Spendable section is present and collapsed by default
    expect(find.byKey(const ValueKey('wealth_ios_spendable_section')), findsOneWidget);
    expect(find.text('SPENDABLE'), findsOneWidget);
    final toggleFinder = find.byKey(const ValueKey('wealth_ios_spendable_toggle'));
    expect(toggleFinder, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wealth_ios_spendable_section')),
        matching: find.text('Wallet Cash'),
      ),
      findsNothing,
    );

    // Expand Spendable -> shows only spendable accounts (excludes certificate)
    await tester.ensureVisible(toggleFinder);
    await tester.tap(toggleFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wealth_ios_spendable_section')),
        matching: find.text('Wallet Cash'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wealth_ios_spendable_section')),
        matching: find.text('Bank Account'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wealth_ios_spendable_section')),
        matching: find.text('Certificate'),
      ),
      findsNothing,
    );

    // Collapse again
    await tester.tap(toggleFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wealth_ios_spendable_section')),
        matching: find.text('Wallet Cash'),
      ),
      findsNothing,
    );

    controller.dispose();
  });

  testWidgets('spendable section handles 0 spendable accounts, AR RTL / EN LTR, light/dark, and goal cash in Assets', (tester) async {
    for (final isAr in [true, false]) {
      for (final isDark in [true, false]) {
        SharedPreferences.setMockInitialValues({});
        final controller = AnalyticsController(
          repository: _FakeRepository(),
          accountsWithSourceFetcher: () async => (
            accounts: [
              AccountItem(
                id: '10',
                name: 'شهادة 27%',
                type: 'certificate',
                balance: 50000,
                icon: Icons.verified,
              ),
            ],
            isFromCache: false,
          ),
          wealthSummaryFetcher: () async => null,
          savingsGoalsFetcher: () async => [
            const SavingsGoalModel(
              id: 7,
              name: 'صندوق طوارئ',
              currency: 'EGP',
              targetAmount: 20000,
              contributedAmount: 4000,
              totalContributedAmount: 4000,
              totalProgressAmount: 54000,
              linkedCertificatesBalance: 50000,
              linkedGoldBalance: 0,
            ),
          ],
          exchangeRateFetcher: (_, _) async => 1.0,
          wealthHistoryFetcher: (_) async => WealthHistoryModel(
            range: '1M',
            baseCurrency: 'EGP',
            hasHistory: false,
          ),
        );
        await controller.refreshWealth();
        expect(controller.spendable, equals(0.0));
        expect(controller.spendableAccounts, isEmpty);
        // 50,000 certificate + 4,000 goal direct cash = 54,000 (no double count!)
        expect(controller.totalAssets, equals(54000.0));

        await _pump(
          tester,
          AnalyticsIosView(key: ValueKey('view_${isAr}_$isDark'), controller: controller),
          size: const Size(393, 852),
          rtl: isAr,
          dark: isDark,
        );

        expect(find.byKey(const ValueKey('wealth_goals_overview_btn')), findsNothing);
        final toggleFinder = find.byKey(const ValueKey('wealth_ios_spendable_toggle'));
        await tester.ensureVisible(toggleFinder);
        await tester.pump();
        await tester.tap(toggleFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<AnimatedRotation>(
            find.descendant(
              of: find.byKey(const ValueKey('wealth_ios_spendable_section')),
              matching: find.byType(AnimatedRotation),
            ),
          ).turns,
          equals(0.5),
        );
        expect(
          find.text(isAr ? 'لا توجد حسابات قابلة للصرف' : 'No spendable accounts yet'),
          findsOneWidget,
        );

        // Goal-allocated cash appears in Other Assets as an aggregate read-only row
        // without exposing goal names or any Goals management button.
        expect(find.text('صندوق طوارئ'), findsNothing);
        expect(
          find.text(isAr ? 'الأصول المندرجة' : 'Included Assets'),
          findsNothing,
        );
        final otherToggle = find.byKey(
          const ValueKey('wealth_group_toggle_otherAssets'),
        );
        await tester.ensureVisible(otherToggle);
        await tester.pump();
        await tester.tap(otherToggle);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.text(
            isAr ? 'مال مخصّص غير قابل للصرف' : 'Allocated non-spendable cash',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        controller.dispose();
      }
    }
  });

  testWidgets('ios top tab segmented control switches net worth, assets, and debt', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);
    expect(controller.wealthTab, WealthTab.netWorth);

    // Verify segments exist (Net worth, Assets, Debt)
    expect(find.text('Net worth'), findsWidgets);
    expect(find.text('Assets'), findsWidgets);
    expect(find.text('Debt'), findsWidgets);

    // Tap on Assets segment
    await tester.tap(find.text('Assets').first);
    await tester.pumpAndSettle();
    expect(controller.wealthTab, WealthTab.assets);

    // Verify Assets content uses grouped sections (legacy Included Assets card removed)
    expect(find.text('Included Assets'), findsNothing);
    expect(find.text('SPENDABLE'), findsOneWidget);

    // Tap on Debt segment
    await tester.tap(find.text('Debt').first);
    await tester.pumpAndSettle();
    expect(controller.wealthTab, WealthTab.debt);

    // Verify Debt content & debt-free badge
    expect(find.text('Debt-free'), findsOneWidget);
    expect(find.text('No debt or liabilities recorded'), findsOneWidget);
    expect(find.text('Add credit card or liability'), findsOneWidget);

    // Tap back to Net worth
    await tester.tap(find.text('Net worth').first);
    await tester.pumpAndSettle();
    expect(controller.wealthTab, WealthTab.netWorth);

    controller.dispose();
  });

  testWidgets('ios top tab segmented control works in Arabic (RTL)', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: true,
      dark: true,
    );

    expect(tester.takeException(), isNull);
    expect(controller.wealthTab, WealthTab.netWorth);

    // Verify Arabic labels
    expect(find.text('صافي الثروة'), findsWidgets);
    expect(find.text('الأصول'), findsWidgets);
    expect(find.text('الديون'), findsWidgets);

    // Switch to Assets in Arabic (legacy الأصول المندرجة card removed)
    await tester.tap(find.text('الأصول').first);
    await tester.pumpAndSettle();
    expect(controller.wealthTab, WealthTab.assets);
    expect(find.text('الأصول المندرجة'), findsNothing);
    expect(find.text('المتاح للصرف'), findsOneWidget);

    // Switch to Debt in Arabic
    await tester.tap(find.text('الديون').first);
    await tester.pumpAndSettle();
    expect(controller.wealthTab, WealthTab.debt);
    expect(find.text('خالي من الديون'), findsOneWidget);
    expect(find.text('لا توجد ديون أو التزامات مسجلة'), findsOneWidget);
    expect(find.text('تسجيل كارت مشتريات أو التزام'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('ios period segmented control switches 1M, 3M, 1Y, and All', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);
    expect(controller.wealthPeriod, WealthPeriod.oneMonth);

    // Verify period labels exist
    expect(find.text('1M'), findsWidgets);
    expect(find.text('3M'), findsWidgets);
    expect(find.text('1Y'), findsWidgets);
    expect(find.text('All'), findsWidgets);

    // Tap 3M
    await tester.tap(find.text('3M').first);
    await tester.pumpAndSettle();
    expect(controller.wealthPeriod, WealthPeriod.threeMonths);

    // Tap 1Y
    await tester.tap(find.text('1Y').first);
    await tester.pumpAndSettle();
    expect(controller.wealthPeriod, WealthPeriod.oneYear);

    // Tap All
    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    expect(controller.wealthPeriod, WealthPeriod.all);

    // Tap back to 1M
    await tester.tap(find.text('1M').first);
    await tester.pumpAndSettle();
    expect(controller.wealthPeriod, WealthPeriod.oneMonth);

    controller.dispose();
  });

  testWidgets('ios period segmented control works in Arabic (RTL)', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: true,
      dark: true,
    );

    expect(tester.takeException(), isNull);
    expect(controller.wealthPeriod, WealthPeriod.oneMonth);

    // Verify Arabic period labels exist: شهر, 3 أشهر, سنة, الكل
    expect(find.text('شهر'), findsWidgets);
    expect(find.text('3 أشهر'), findsWidgets);
    expect(find.text('سنة'), findsWidgets);
    expect(find.text('الكل'), findsWidgets);

    // Tap 3 أشهر
    await tester.tap(find.text('3 أشهر').first);
    await tester.pumpAndSettle();
    expect(controller.wealthPeriod, WealthPeriod.threeMonths);

    // Tap الكل
    await tester.tap(find.text('الكل').first);
    await tester.pumpAndSettle();
    expect(controller.wealthPeriod, WealthPeriod.all);

    controller.dispose();
  });

  testWidgets('ios wealth intelligence displays financial runway and asset allocation', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);

    // Verify Financial Runway & Asset Allocation are rendered
    expect(find.text('Financial Runway'), findsOneWidget);
    expect(find.text('Asset Allocation'), findsOneWidget);

    // Switch to Assets Tab
    await tester.tap(find.text('Assets').first);
    await tester.pumpAndSettle();
    expect(find.text('Grow Your Asset Yield'), findsOneWidget);

    // Switch to Debt Tab
    await tester.tap(find.text('Debt').first);
    await tester.pumpAndSettle();
    expect(find.text('Debt-to-Asset Health'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('ios wealth intelligence works in Arabic (RTL)', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: true,
      dark: true,
    );

    expect(tester.takeException(), isNull);

    // Verify Arabic titles
    expect(find.text('مؤشر الأمان المالي'), findsOneWidget);
    expect(find.text('توزيع الأصول'), findsOneWidget);

    // Switch to Debt in Arabic
    await tester.tap(find.text('الديون').first);
    await tester.pumpAndSettle();
    expect(find.text('مؤشر عبء المديونية (DTI)'), findsOneWidget);

    controller.dispose();
  });

  testWidgets(
    'Wealth multi-currency EGP wallet + USD asset unifies totals, breakdown, and allocations in EGP',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Bank',
            'type': 'bank',
            'balance': 100000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 1000.0,
            'pendingCapitalAdjustment': 500.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 175000.0,
          totalLiquidBalance: 100000.0,
          totalAssetsValue: 75000.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'complete',
          unconvertedCurrencies: [],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      expect(controller.netWorth, 175000.0);
      expect(controller.totalAssets, 175000.0);
      expect(controller.spendable, 100000.0);
      expect(controller.liquidCashTotal, 100000.0);
      expect(controller.propertiesTotal, 75000.0);
      expect(controller.hasUnconvertedCurrencies, isFalse);
      expect(find.textContaining('175,000'), findsWidgets);
      expect(find.textContaining('Partial total'), findsNothing);

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen flags partial status when exchange rate is unavailable without assuming 1:1',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Bank',
            'type': 'bank',
            'balance': 10000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 500.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        exchangeRateFetcher: (from, to) async => null,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 10000.0,
          totalLiquidBalance: 10000.0,
          totalAssetsValue: 0.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'partial',
          unconvertedCurrencies: ['USD'],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      expect(controller.netWorth, 10000.0);
      expect(controller.totalAssets, 10000.0);
      expect(controller.hasUnconvertedCurrencies, isTrue);
      expect(controller.unconvertedCurrencies, ['USD']);
      expect(
        find.text('Partial total — rate unavailable for: USD'),
        findsOneWidget,
      );

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen uses wealthBaseCurrency (EGP) across rows, yield, and debts even when user currency preference is USD',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'selected_currency': 'USD',
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Cert',
            'type': 'certificate',
            'balance': 120000.0,
            'currency': 'EGP',
            'annualYieldRate': 24.0,
            'certificateSubscriptionActive': true,
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 1500.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '3',
            'name': 'Credit Card',
            'type': 'credit_card',
            'balance': -5000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });
      SharedPrefs.currencyNotifier.value = 'USD';
      addTearDown(() {
        SharedPrefs.currencyNotifier.value = 'EGP';
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 190000.0,
          totalLiquidBalance: 0.0,
          totalAssetsValue: 195000.0,
          totalDebtsAndCredit: 5000.0,
          baseCurrency: 'EGP',
          accountsCount: 3,
          conversionStatus: 'complete',
          unconvertedCurrencies: [],
        ),
      );

      await _pump(
        tester,
        AnalyticsIosView(controller: controller),
        size: const Size(393, 852),
        rtl: false,
        dark: false,
      );

      // User preference is USD, but Wealth screen displays EGP (E£) everywhere — never $
      expect(find.text('E£ 190,000'), findsOneWidget);
      expect(find.text('E£ 75,000'), findsOneWidget);
      final vehiclesToggle = find.byKey(
        const ValueKey('wealth_group_toggle_vehicles'),
      );
      await tester.ensureVisible(vehiclesToggle);
      await tester.pump();
      await tester.tap(vehiclesToggle);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('1500 USD'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);

      // Switch to Assets tab -> estimated monthly yield is in E£ (120,000 * 0.24 / 12 = 2,400)
      final assetsTab = find.text('Assets').first;
      await tester.ensureVisible(assetsTab);
      await tester.pump();
      await tester.tap(assetsTab);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('E£ 2,400'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);

      // Switch to Debt tab -> debt row is in E£
      final debtTab = find.text('Debt').first;
      await tester.ensureVisible(debtTab);
      await tester.pump();
      await tester.tap(debtTab);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('E£ 5,000'), findsWidgets);
      expect(find.textContaining(r'$'), findsNothing);

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen stays consistent when backend converts USD but local exchange rate fails',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Bank',
            'type': 'bank',
            'balance': 100000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 1500.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        exchangeRateFetcher: (from, to) async => null,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 175000.0,
          totalLiquidBalance: 100000.0,
          totalAssetsValue: 75000.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'complete',
          unconvertedCurrencies: [],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      // Total must match the locally converted list (100,000), NOT 175,000 with USD missing from list
      expect(controller.netWorth, 100000.0);
      expect(controller.assetsList.length, 1);
      expect(controller.hasUnconvertedCurrencies, isTrue);
      expect(controller.unconvertedCurrencies, ['USD']);
      expect(
        find.text('Partial total — rate unavailable for: USD'),
        findsOneWidget,
      );

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen stays consistent when backend reports partial USD but local exchange rate succeeds',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Bank',
            'type': 'bank',
            'balance': 10000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 500.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 10000.0,
          totalLiquidBalance: 10000.0,
          totalAssetsValue: 0.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'partial',
          unconvertedCurrencies: ['USD'],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      // List must also exclude USD to match the partial backend total (10,000)
      expect(controller.netWorth, 10000.0);
      expect(controller.assetsList.length, 1);
      expect(controller.hasUnconvertedCurrencies, isTrue);
      expect(controller.unconvertedCurrencies, ['USD']);
      expect(
        find.text('Partial total — rate unavailable for: USD'),
        findsOneWidget,
      );

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen uses fresh backend accounts when local cache is stale (updated balance & deleted account)',
    (tester) async {
      // Stale local cache still has old USD Car (1000) and a deleted wallet (20,000)
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Bank',
            'type': 'bank',
            'balance': 100000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 1000.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '99',
            'name': 'Deleted Wallet',
            'type': 'cash',
            'balance': 20000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        accountsFetcher: () async => const [
          AccountItem(
            id: '1',
            name: 'EGP Bank',
            type: 'bank',
            balance: 100000.0,
            currency: 'EGP',
            icon: Icons.account_balance_rounded,
          ),
          AccountItem(
            id: '2',
            name: 'USD Car',
            type: 'investment',
            propertyCategory: 'car',
            balance: 2000.0,
            currency: 'USD',
            icon: Icons.directions_car_rounded,
          ),
        ],
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 200000.0,
          totalLiquidBalance: 100000.0,
          totalAssetsValue: 100000.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'complete',
          unconvertedCurrencies: [],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      final listSum = controller.assetsList.fold<double>(
        0.0,
        (sum, item) => sum + item.balance,
      );
      expect(controller.netWorth, 200000.0);
      expect(controller.totalAssets, 200000.0);
      expect(listSum, controller.totalAssets);
      expect(controller.assetsList.length, 2);
      expect(controller.assetsList.any((a) => a.id == '99'), isFalse);
      expect(controller.propertiesTotal, 100000.0);
      expect(find.text('E£ 200,000'), findsOneWidget);

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen keeps total equal to list sum when offline fallback uses stale local cache',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'wallet_custom_accounts_guest': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Bank',
            'type': 'bank',
            'balance': 100000.0,
            'currency': 'EGP',
            'excludeFromTotal': false,
            'status': 'active',
          },
          {
            'id': '2',
            'name': 'USD Car',
            'type': 'investment',
            'propertyCategory': 'car',
            'balance': 1000.0,
            'currency': 'USD',
            'excludeFromTotal': false,
            'status': 'active',
          },
        ]),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        accountsFetcher: () async => throw Exception('offline'),
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 200000.0,
          totalLiquidBalance: 100000.0,
          totalAssetsValue: 100000.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'complete',
          unconvertedCurrencies: [],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      final listSum = controller.assetsList.fold<double>(
        0.0,
        (sum, item) => sum + item.balance,
      );
      expect(controller.totalAssets, 150000.0);
      expect(listSum, controller.totalAssets);
      expect(controller.netWorth, 150000.0);
      expect(controller.isWealthFromCache, isTrue);

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen ignores stale wallet_override_balances when fresh backend accounts succeed',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'wallet_override_balances': jsonEncode({'1': 40000.0, '2': 500.0}),
        'wallet_override_names_guest': jsonEncode({'1': 'Stale Override Name'}),
      });

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        accountsWithSourceFetcher: () async => (
          accounts: const [
            AccountItem(
              id: '1',
              name: 'EGP Bank',
              type: 'bank',
              balance: 100000.0,
              currency: 'EGP',
              icon: Icons.account_balance_rounded,
            ),
            AccountItem(
              id: '2',
              name: 'USD Car',
              type: 'investment',
              propertyCategory: 'car',
              balance: 2000.0,
              currency: 'USD',
              icon: Icons.directions_car_rounded,
            ),
          ],
          isFromCache: false,
        ),
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 200000.0,
          totalLiquidBalance: 100000.0,
          totalAssetsValue: 100000.0,
          totalDebtsAndCredit: 0.0,
          baseCurrency: 'EGP',
          accountsCount: 2,
          conversionStatus: 'complete',
          unconvertedCurrencies: [],
        ),
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      final listSum = controller.assetsList.fold<double>(
        0.0,
        (sum, item) => sum + item.balance,
      );
      expect(controller.netWorth, 200000.0);
      expect(controller.totalAssets, 200000.0);
      expect(listSum, controller.totalAssets);
      expect(controller.isWealthFromCache, isFalse);
      expect(controller.hasUnconvertedCurrencies, isFalse);
      expect(find.text('E£ 200,000'), findsOneWidget);
      expect(find.text('Stale Override Name'), findsNothing);
      expect(
        find.text('Showing cached data — offline fallback'),
        findsNothing,
      );

      controller.dispose();
    },
  );

  testWidgets(
    'Wealth screen distinguishes silent cache fallback on network failure from partial FX status',
    (tester) async {
      SharedPreferences.setMockInitialValues({});

      final controller = AnalyticsController(
        repository: _FakeRepository(),
        accountsWithSourceFetcher: () async => (
          accounts: const [
            AccountItem(
              id: '1',
              name: 'EGP Bank',
              type: 'bank',
              balance: 100000.0,
              currency: 'EGP',
              icon: Icons.account_balance_rounded,
            ),
            AccountItem(
              id: '2',
              name: 'USD Car',
              type: 'investment',
              propertyCategory: 'car',
              balance: 1000.0,
              currency: 'USD',
              icon: Icons.directions_car_rounded,
            ),
          ],
          isFromCache: true,
        ),
        exchangeRateFetcher: (from, to) async => from == 'USD' ? 50.0 : 1.0,
        wealthSummaryFetcher: () async => null,
      );

      await _pump(
        tester,
        AnalyticsAndroidView(controller: controller),
        size: const Size(412, 915),
        rtl: false,
        dark: false,
      );

      final listSum = controller.assetsList.fold<double>(
        0.0,
        (sum, item) => sum + item.balance,
      );
      expect(controller.totalAssets, 150000.0);
      expect(listSum, controller.totalAssets);
      expect(controller.isWealthFromCache, isTrue);
      expect(controller.hasUnconvertedCurrencies, isFalse);
      expect(
        find.text('Showing cached data — offline fallback'),
        findsNothing,
      );
      expect(find.textContaining('Partial total'), findsNothing);

      controller.dispose();
    },
  );

  test('Wealth groups classify accounts accurately without duplication or goal names', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = AnalyticsController(
      repository: _FakeRepository(),
      accountsWithSourceFetcher: () async => (
        accounts: [
          AccountItem(
            id: '1',
            name: 'CIB Checking',
            type: 'bank',
            balance: 10000,
            icon: Icons.account_balance,
          ),
          AccountItem(
            id: '2',
            name: 'Bitcoin Wallet',
            type: 'investment',
            propertyCategory: 'stocks_crypto',
            balance: 25000,
            icon: Icons.currency_bitcoin,
          ),
          AccountItem(
            id: '3',
            name: 'EGX Portfolio',
            type: 'portfolio',
            balance: 40000,
            icon: Icons.show_chart,
          ),
          AccountItem(
            id: '4',
            name: 'Real Estate Fund',
            type: 'investment',
            propertyCategory: 'real_estate',
            balance: 30000,
            icon: Icons.trending_up,
          ),
          AccountItem(
            id: '5',
            name: 'Family Car',
            type: 'investment',
            propertyCategory: 'car',
            balance: 200000,
            icon: Icons.directions_car,
          ),
          AccountItem(
            id: '6',
            name: '24K Gold Bar',
            type: 'gold',
            balance: 50000,
            icon: Icons.diamond,
          ),
          AccountItem(
            id: '7',
            name: 'NBE Certificate',
            type: 'certificate',
            balance: 100000,
            icon: Icons.verified,
          ),
          AccountItem(
            id: '8',
            name: 'CIB Credit Card',
            type: 'credit_card',
            balance: -8000,
            icon: Icons.credit_card,
          ),
        ],
        isFromCache: false,
      ),
      savingsGoalsFetcher: () async => const [
        SavingsGoalModel(
          id: 99,
          name: 'Secret Emergency Goal',
          currency: 'EGP',
          targetAmount: 20000,
          contributedAmount: 5000,
          totalContributedAmount: 5000,
          totalProgressAmount: 105000,
          linkedCertificatesBalance: 100000,
          linkedGoldBalance: 0,
        ),
      ],
      exchangeRateFetcher: (_, _) async => 1.0,
      wealthSummaryFetcher: () async => null,
      wealthHistoryFetcher: (_) async => WealthHistoryModel(
        range: '1M',
        baseCurrency: 'EGP',
        hasHistory: false,
      ),
    );

    await controller.refreshWealth();

    final netWorthGroups = controller.wealthGroupsForTab(WealthTab.netWorth);
    final assetsGroups = controller.wealthGroupsForTab(WealthTab.assets);
    final debtGroups = controller.wealthGroupsForTab(WealthTab.debt);

    expect(
      netWorthGroups.map((g) => g.kind).toList(),
      equals([
        WealthGroupKind.spendable,
        WealthGroupKind.stocksAndCrypto,
        WealthGroupKind.investments,
        WealthGroupKind.vehicles,
        WealthGroupKind.goldAndSilver,
        WealthGroupKind.bankCertificates,
        WealthGroupKind.otherAssets,
        WealthGroupKind.debt,
      ]),
    );
    expect(
      assetsGroups.map((g) => g.kind).toList(),
      equals([
        WealthGroupKind.spendable,
        WealthGroupKind.stocksAndCrypto,
        WealthGroupKind.investments,
        WealthGroupKind.vehicles,
        WealthGroupKind.goldAndSilver,
        WealthGroupKind.bankCertificates,
        WealthGroupKind.otherAssets,
      ]),
    );
    expect(debtGroups.map((g) => g.kind).toList(), equals([WealthGroupKind.debt]));

    // Crypto and stocks are grouped under stocksAndCrypto, not investments.
    final stocksCrypto = assetsGroups.firstWhere((g) => g.kind == WealthGroupKind.stocksAndCrypto);
    expect(stocksCrypto.items.map((i) => i.id), containsAll(['2', '3']));
    final investments = assetsGroups.firstWhere((g) => g.kind == WealthGroupKind.investments);
    expect(investments.items.map((i) => i.id), equals(['4']));

    // Spendable accounts are not duplicated in any other group.
    final allAssetIds = assetsGroups.expand((g) => g.items.map((i) => i.id)).toList();
    expect(allAssetIds.toSet().length, equals(allAssetIds.length));

    // Goal name is never exposed; aggregate cash appears once in otherAssets.
    final otherAssets = assetsGroups.firstWhere((g) => g.kind == WealthGroupKind.otherAssets);
    expect(otherAssets.total, equals(5000.0));
    expect(otherAssets.items.single.id, equals('goal_allocated_cash'));
    expect(otherAssets.items.single.name.contains('Secret'), isFalse);

    // Sum of all asset groups equals totalAssets (no double counting).
    final groupsSum = assetsGroups.fold<double>(0.0, (s, g) => s + g.total);
    expect(groupsSum, equals(controller.totalAssets));
    expect(controller.totalAssets, equals(460000.0));
    expect(controller.totalDebt, equals(8000.0));

    controller.dispose();
  });

  testWidgets('iOS and Android Wealth groups expand independently across RTL/LTR and Dark/Light', (tester) async {
    for (final isIos in [true, false]) {
      for (final isAr in [true, false]) {
        for (final isDark in [true, false]) {
          SharedPreferences.setMockInitialValues({});
          final controller = AnalyticsController(
            repository: _FakeRepository(),
            accountsWithSourceFetcher: () async => (
              accounts: [
                AccountItem(
                  id: '1',
                  name: 'حساب بنكي طويل جداً لاختبار عدم تجاوز النص في الواجهة',
                  type: 'bank',
                  balance: 15000000,
                  icon: Icons.account_balance,
                ),
                AccountItem(
                  id: '2',
                  name: 'EGX Stocks',
                  type: 'portfolio',
                  balance: 75000,
                  icon: Icons.show_chart,
                ),
                AccountItem(
                  id: '3',
                  name: 'Visa Card',
                  type: 'credit_card',
                  balance: -12000,
                  icon: Icons.credit_card,
                ),
              ],
              isFromCache: false,
            ),
            exchangeRateFetcher: (_, _) async => 1.0,
            wealthSummaryFetcher: () async => null,
            savingsGoalsFetcher: () async => const [],
            wealthHistoryFetcher: (_) async => WealthHistoryModel(
              range: '1M',
              baseCurrency: 'EGP',
              hasHistory: false,
            ),
          );
          await controller.refreshWealth();

          await _pump(
            tester,
            isIos
                ? AnalyticsIosView(
                    key: ValueKey('ios_${isAr}_$isDark'),
                    controller: controller,
                  )
                : AnalyticsAndroidView(
                    key: ValueKey('android_${isAr}_$isDark'),
                    controller: controller,
                  ),
            size: const Size(393, 852),
            rtl: isAr,
            dark: isDark,
          );

          final spendableToggle = find.byKey(
            ValueKey(
              isIos ? 'wealth_ios_spendable_toggle' : 'wealth_android_spendable_toggle',
            ),
          );
          final stocksToggle = find.byKey(
            const ValueKey('wealth_group_toggle_stocksAndCrypto'),
          );

          await tester.ensureVisible(spendableToggle);
          await tester.tap(spendableToggle);
          await tester.pump(const Duration(milliseconds: 300));

          await tester.ensureVisible(stocksToggle);
          await tester.tap(stocksToggle);
          await tester.pump(const Duration(milliseconds: 300));

          // Both groups remain expanded simultaneously
          expect(find.byKey(const ValueKey('wealth_item_1')), findsOneWidget);
          expect(find.byKey(const ValueKey('wealth_item_2')), findsOneWidget);
          expect(tester.takeException(), isNull);

          controller.dispose();
        }
      }
    }
  });
}
