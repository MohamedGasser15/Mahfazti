import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/theme_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/utils/language_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/financial_analytics_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/income_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/money_flow_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/main.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final steps = (duration.inMilliseconds / 100).ceil().clamp(1, 100);
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<int> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
  Stopwatch? stopwatch,
}) async {
  final sw = stopwatch ?? (Stopwatch()..start());
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      final elapsed = sw.elapsedMilliseconds;
      if (stopwatch == null) sw.stop();
      return elapsed;
    }
  }
  throw TestFailure('Timed out waiting for $finder');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const clearCacheOnStart = bool.fromEnvironment(
    'QA_CLEAR_CACHE',
    defaultValue: true,
  );

  testWidgets('Phase 8 QA end-to-end real device & simulator verification', (tester) async {
    final baseUrl = AppConstants.baseUrl;
    final qaUri = Uri.parse(baseUrl);
    expect(qaUri.scheme, 'http', reason: 'QA must use the local HTTP host');
    expect(qaUri.port, 5011, reason: 'Refusing to run QA reset outside port 5011');
    final qaDio = Dio(BaseOptions(baseUrl: baseUrl));

    if (clearCacheOnStart) {
      await qaDio.post('/qa/reset');
    } else {
      await qaDio.post('/qa/offline', data: {'offline': false});
    }

    final loginResp = await qaDio.post(
      'api/auth/login',
      data: {
        'email': 'qa_phase8@mahfazti.test',
        'password': 'TestPass@123!',
      },
    );
    expect(loginResp.statusCode, 200);
    final loginData = loginResp.data['data'] as Map<String, dynamic>;
    final token = loginData['token'] as String;
    final refreshToken = loginData['refreshToken'] as String;
    final userJson = loginData['user'] as Map<String, dynamic>;

    await SharedPrefs.init();
    await ThemeService.init();
    await LanguageService.init();
    await LanguageService.saveLocale(LanguageService.english);
    await LiquidGlassWidgets.initialize();

    await SharedPrefs.setAuthToken(token);
    await SharedPrefs.setRefreshToken(refreshToken);
    await SharedPrefs.setCurrency('EGP');
    await SharedPrefs.setUserData(jsonEncode(userJson));

    if (clearCacheOnStart) {
      await SharedDataLayer.instance.invalidation.invalidateAllForUser(
        WalletCacheService.resolveCurrentUserScope(),
      );
    }

    // 1. Launch app & measure time to first meaningful data
    final coldSw = Stopwatch()..start();
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const MyWalletApp(),
      ),
    );
    final firstHomeMs = await _pumpUntilFound(
      tester,
      find.textContaining('QA Salary Dec'),
      stopwatch: coldSw,
    );
    await _pumpFor(tester, const Duration(milliseconds: 500));
    coldSw.stop();

    final metricsAfterHome = (await qaDio.get('/qa/metrics')).data;
    await qaDio.post('/qa/telemetry', data: {
      'event': 'open',
      'clearCache': clearCacheOnStart,
      'first_data_ms': firstHomeMs,
      'after_500ms_ms': coldSw.elapsedMilliseconds,
    });
    debugPrint(
      'QA_METRIC_OPEN: clearCache=$clearCacheOnStart first_data_ms=$firstHomeMs '
      'after_500ms_ms=${coldSw.elapsedMilliseconds} server_metrics=$metricsAfterHome',
    );

    // 2. Navigate across main tabs (Home -> Budget -> Analytics/Wealth)
    if (find.byIcon(CupertinoIcons.chart_pie).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(CupertinoIcons.chart_pie).first);
    } else if (find.text('Budgets').evaluate().isNotEmpty) {
      await tester.tap(find.text('Budgets').first);
    }
    await _pumpFor(tester, const Duration(milliseconds: 800));

    if (find.byIcon(CupertinoIcons.graph_circle).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(CupertinoIcons.graph_circle).first);
    } else if (find.text('Wealth').evaluate().isNotEmpty) {
      await tester.tap(find.text('Wealth').first);
    }
    await _pumpFor(tester, const Duration(milliseconds: 800));

    // Return to Home tab
    if (find.byIcon(CupertinoIcons.house_fill).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(CupertinoIcons.house_fill).first);
    } else if (find.byIcon(CupertinoIcons.house).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(CupertinoIcons.house).first);
    }
    await _pumpFor(tester, const Duration(milliseconds: 500));

    // 3. Test sub-screens: MoneyFlow, IncomeBreakdown, SpendingBreakdown, DailySpending, FinancialAnalytics
    Future<void> pushAndCheck(Widget screen, Finder expected, String label) async {
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      final screenSw = Stopwatch()..start();
      nav.push(MaterialPageRoute(builder: (_) => screen));
      final ms = await _pumpUntilFound(tester, expected, stopwatch: screenSw);
      try {
        await qaDio.post('/qa/telemetry', data: {'event': 'screen', 'label': label, 'ms': ms});
      } catch (_) {}
      debugPrint('QA_METRIC_SCREEN: $label ms=$ms');
      await _pumpFor(tester, const Duration(milliseconds: 300));
      nav.pop();
      await _pumpFor(tester, const Duration(milliseconds: 300));
    }

    await pushAndCheck(
      MoneyFlowScreen(
        currency: 'EGP',
        initialDate: DateTime(2026, 12, 1),
        nowOverride: DateTime(2026, 12, 13),
        initialAccountId: 7,
        accountLabel: 'QA Primary Bank',
      ),
      find.textContaining('12,000'),
      'MoneyFlow_Account7',
    );

    await pushAndCheck(
      IncomeBreakdownScreen(
        currency: 'EGP',
        initialDate: DateTime(2026, 12, 1),
        nowOverride: DateTime(2026, 12, 13),
        initialAccountId: 7,
        accountLabel: 'QA Primary Bank',
      ),
      find.textContaining('12,000'),
      'IncomeBreakdown_Account7',
    );

    await pushAndCheck(
      SpendingBreakdownScreen(
        currency: 'EGP',
        initialDate: DateTime(2026, 12, 1),
        nowOverride: DateTime(2026, 12, 13),
        initialAccountId: 7,
      ),
      find.textContaining('Food'),
      'SpendingBreakdown_Account7',
    );

    await pushAndCheck(
      DailySpendingScreen(
        currency: 'EGP',
        initialAccountId: 7,
        initialDate: DateTime(2026, 12, 1),
        nowOverride: DateTime(2026, 12, 13),
      ),
      find.textContaining('Daily'),
      'DailySpending_Account7',
    );

    await pushAndCheck(
      const FinancialAnalyticsScreen(),
      find.textContaining('Analytics'),
      'FinancialAnalytics',
    );

    // 4. Test real online transaction lifecycle: Add -> Edit amount & move account/month/category -> Delete
    final repo = WalletRepository();
    final created = await repo.addTransaction(
      title: 'QA Live Add',
      amount: 333,
      type: 'Withdrawal',
      categoryId: 10,
      accountId: 7,
      transactionDate: DateTime.utc(2026, 12, 12, 10),
    );
    await _pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.textContaining('QA Live Add'), findsWidgets);

    final updated = await repo.updateTransaction(
      created.id,
      title: 'QA Live Moved',
      amount: 444,
      type: 'Withdrawal',
      categoryId: 11,
      accountId: 9,
      previousAccountId: 7,
      transactionDate: DateTime.utc(2026, 11, 20, 10),
      previousTransactionDate: DateTime.utc(2026, 12, 12, 10),
    );
    expect(updated.amount, 444);
    await _pumpFor(tester, const Duration(milliseconds: 400));

    final deleted = await repo.deleteTransaction(created.id);
    expect(deleted, isTrue);
    await _pumpFor(tester, const Duration(milliseconds: 400));

    // 5. Offline simulation: toggle server offline (503) and verify cached MoneyFlow still opens with saved data
    await qaDio.post('/qa/offline', data: {'offline': true});
    await pushAndCheck(
      MoneyFlowScreen(
        currency: 'EGP',
        initialDate: DateTime(2026, 12, 1),
        nowOverride: DateTime(2026, 12, 13),
        initialAccountId: 7,
        accountLabel: 'QA Primary Bank',
      ),
      find.textContaining('12,000'),
      'MoneyFlow_OfflineCached',
    );

    // Restore online and verify clean recovery
    await qaDio.post('/qa/offline', data: {'offline': false});
    final finalMetrics = (await qaDio.get('/qa/metrics')).data;
    debugPrint('QA_METRIC_FINAL: baseUrl=$baseUrl server_metrics=$finalMetrics binding=${binding.runtimeType}');
  });
}
