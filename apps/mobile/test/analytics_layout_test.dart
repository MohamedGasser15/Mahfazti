import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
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

  test('sample data seeds every preset period', () {
    final now = DateTime.now();
    final to = DateTime(now.year, now.month, now.day, 23, 59, 59);

    for (final days in [7, 30, 90]) {
      final from = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: days - 1));
      final summary = buildSampleSummary(from: from, to: to);
      expect(summary.transactionCount, greaterThan(0), reason: 'days=$days');
      expect(summary.totalIncome, greaterThan(0), reason: 'days=$days');
      expect(summary.totalExpenses, greaterThan(0), reason: 'days=$days');
      expect(summary.expensesByCategory, isNotEmpty, reason: 'days=$days');
    }
  });

  test('all 12 tab and period combinations have unique curve signatures', () {
    final controller = AnalyticsController(repository: _FakeRepository());
    final signatures = <String>{};

    for (final tab in WealthTab.values) {
      for (final period in WealthPeriod.values) {
        controller.setWealthTab(tab);
        controller.setWealthPeriod(period);

        final points = controller.trendPoints;
        expect(points.length, greaterThanOrEqualTo(7));
        for (final p in points) {
          expect(p, greaterThanOrEqualTo(0.0));
        }

        // Create a normalized relative signature to ensure uniqueness
        final normalized = points.map((p) => (p / points.last).toStringAsFixed(2)).join(',');
        signatures.add('${tab.name}_${period.name}:$normalized');
      }
    }

    // Must have exactly 12 unique curve shapes
    expect(signatures.length, equals(12));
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

  testWidgets('ios top add button is glass and spendable section is removed', (tester) async {
    final controller = AnalyticsController(repository: _FakeRepository());
    await _pump(
      tester,
      AnalyticsIosView(controller: controller),
      size: const Size(393, 852),
      rtl: false,
      dark: true,
    );

    expect(tester.takeException(), isNull);

    // Verify GlassIconButton exists for top add action
    expect(find.byType(GlassIconButton), findsWidgets);
    expect(find.byIcon(CupertinoIcons.add), findsOneWidget);

    // Verify spendable section is completely removed from iOS wealth view
    expect(find.text('SPENDABLE'), findsNothing);
    expect(find.text('المتاح للصرف'), findsNothing);

    controller.dispose();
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

    // Verify Assets content is visible
    expect(find.text('Included Assets'), findsOneWidget);
    expect(find.text('+ Add'), findsOneWidget);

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

    // Switch to Assets in Arabic
    await tester.tap(find.text('الأصول').first);
    await tester.pumpAndSettle();
    expect(controller.wealthTab, WealthTab.assets);
    expect(find.text('الأصول المندرجة'), findsOneWidget);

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
        'wallet_custom_accounts': jsonEncode([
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
        'wallet_custom_accounts': jsonEncode([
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
        'wallet_custom_accounts': jsonEncode([
          {
            'id': '1',
            'name': 'EGP Cert',
            'type': 'certificate',
            'balance': 120000.0,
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
      expect(find.textContaining('1,500 USD'), findsOneWidget);
      expect(find.text('E£ 75,000'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);

      // Switch to Assets tab -> estimated monthly yield is in E£ (120,000 * 0.24 / 12 = 2,400)
      await tester.tap(find.text('Assets').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('E£ 2,400'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);

      // Switch to Debt tab -> debt row is in E£
      await tester.tap(find.text('Debt').first);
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
        'wallet_custom_accounts': jsonEncode([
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
        'wallet_custom_accounts': jsonEncode([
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
        'wallet_custom_accounts': jsonEncode([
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
        'wallet_custom_accounts': jsonEncode([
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
        'wallet_override_names': jsonEncode({'1': 'Stale Override Name'}),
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
        findsOneWidget,
      );
      expect(find.textContaining('Partial total'), findsNothing);

      controller.dispose();
    },
  );
}
