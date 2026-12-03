import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_wallet/core/services/theme_service.dart';
import 'package:my_wallet/core/utils/language_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/main.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final steps = (duration.inMilliseconds / 100).ceil().clamp(1, 100);
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 150));
    if (finder.evaluate().isNotEmpty) {
      await _pumpFor(tester, const Duration(milliseconds: 450));
      return;
    }
  }
  throw TestFailure('Timed out waiting for $finder');
}

Future<void> _waitUntilClosed(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline) && finder.evaluate().isNotEmpty) {
    await _pumpFor(tester, const Duration(milliseconds: 200));
  }
  await _pumpFor(tester, const Duration(milliseconds: 400));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('UI-only cross-currency & same-currency repayment edit/delete on iPhone 18 Pro', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5009/'));
    // Do NOT reset mock server — reads state populated by credit_card_simulator_e2e_test.dart

    await SharedPrefs.init();
    await ThemeService.init();
    await LanguageService.init();
    await LanguageService.saveLocale(LanguageService.english);
    await LiquidGlassWidgets.initialize();

    await SharedPrefs.setAuthToken('mock-jwt-token-123');
    await SharedPrefs.setRefreshToken('mock-refresh-token-123');
    await SharedPrefs.setCurrency('EGP');
    await SharedPrefs.setUserData(jsonEncode({
      'id': 'test-user-1',
      'email': 'test@mahfazti.local',
      'fullName': 'Test User',
      'currency': 'EGP',
      'language': 'en',
    }));

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const MyWalletApp(),
      ),
    );

    // 1. Verify HomeTab reads state from mock server (All Accounts = 68,000)
    await _pumpUntilFound(tester, find.textContaining('68,000'));
    debugPrint('UI RELOAD STEP 1 PASS: All Accounts = 68,000 from local mock server');

    // 2. Scroll to Recent Transactions
    final mainScroll = find.byType(Scrollable).first;
    for (var i = 0; i < 6 && find.textContaining('Pay CIB Platinum').evaluate().isEmpty; i++) {
      await tester.drag(mainScroll, const Offset(0, -300));
      await _pumpFor(tester, const Duration(milliseconds: 250));
    }
    await _pumpUntilFound(tester, find.textContaining('Pay CIB Platinum'));

    // --- PART A: CROSS-CURRENCY REPAYMENT (USD Bank 20 USD -> 1,000 EGP at 50 EGP/USD) ---
    // Newest repayment is the USD cross-currency one (.first)
    final crossRow = find.textContaining('Pay CIB Platinum').first;
    await tester.ensureVisible(crossRow);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(crossRow);

    await _pumpUntilFound(tester, find.byKey(const Key('cc_repayment_edit_summary')));
    expect(find.textContaining('USD'), findsWidgets);
    expect(find.textContaining('1,000 EGP'), findsWidgets);
    expect(find.textContaining('1 USD = 50 EGP'), findsWidgets);
    debugPrint('UI CROSS STEP 2 PASS: Edit sheet shows USD deducted amount, 1,000 EGP debt reduction, and stored rate 1 USD = 50 EGP');

    // Edit 20 USD -> 10 USD via UI
    final amtField1 = find.byType(TextField).first;
    await tester.tap(amtField1);
    await _pumpFor(tester, const Duration(milliseconds: 150));
    await tester.enterText(amtField1, '10');
    await _pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.textContaining('500 EGP'), findsWidgets);
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(CupertinoIcons.check_mark).last);
    await _waitUntilClosed(tester, find.text('Edit Transaction'));

    var stateResp = await dio.get('__mock/state');
    var card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    var usdBank = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'USD Bank');
    expect((card['balance'] as num).toDouble(), 6500.0);
    expect((usdBank['balance'] as num).toDouble(), 990.0);
    debugPrint('UI CROSS STEP 3 PASS: Edited 20->10 USD via UI -> debt 6,000->6,500 EGP, USD Bank 980->990 USD');

    // Delete the cross-currency repayment via UI
    await _pumpUntilFound(tester, find.textContaining('Pay CIB Platinum'));
    final crossRow2 = find.textContaining('Pay CIB Platinum').first;
    await tester.ensureVisible(crossRow2);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(crossRow2);

    await _pumpUntilFound(tester, find.byKey(const Key('edit_tx_delete_btn')));
    await _pumpFor(tester, const Duration(seconds: 3));
    await tester.tap(find.byKey(const Key('edit_tx_delete_btn')));
    await _pumpUntilFound(tester, find.text('Delete'));
    await tester.tap(find.text('Delete').last);
    await _waitUntilClosed(tester, find.text('Edit Transaction'));

    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    usdBank = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'USD Bank');
    expect((card['balance'] as num).toDouble(), 7000.0);
    expect((usdBank['balance'] as num).toDouble(), 1000.0);
    debugPrint('UI CROSS STEP 4 PASS: Deleted cross-currency repayment via UI -> debt 6,500->7,000 EGP, USD Bank 990->1,000 USD');

    // --- PART B: SAME-CURRENCY REPAYMENT REGRESSION (Cash Wallet 500 EGP) ---
    await _pumpUntilFound(tester, find.textContaining('Pay CIB Platinum'));
    final sameRow = find.textContaining('Pay CIB Platinum').last;
    await tester.ensureVisible(sameRow);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(sameRow);

    await _pumpUntilFound(tester, find.byKey(const Key('cc_repayment_edit_summary')));
    final amtField2 = find.byType(TextField).first;
    await tester.tap(amtField2);
    await _pumpFor(tester, const Duration(milliseconds: 150));
    await tester.enterText(amtField2, '250');
    await _pumpFor(tester, const Duration(milliseconds: 150));
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(CupertinoIcons.check_mark).last);
    await _waitUntilClosed(tester, find.text('Edit Transaction'));

    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    var cash = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'Cash Wallet');
    expect((card['balance'] as num).toDouble(), 7250.0);
    expect((cash['balance'] as num).toDouble(), 19250.0);
    debugPrint('UI SAME STEP 5 PASS: Edited same-currency 500->250 EGP via UI -> debt 7,000->7,250, Cash 19,000->19,250');

    // Delete same-currency repayment via UI
    await _pumpUntilFound(tester, find.textContaining('Pay CIB Platinum'));
    final sameRow2 = find.textContaining('Pay CIB Platinum').last;
    await tester.ensureVisible(sameRow2);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(sameRow2);

    await _pumpUntilFound(tester, find.byKey(const Key('edit_tx_delete_btn')));
    await _pumpFor(tester, const Duration(seconds: 3));
    await tester.tap(find.byKey(const Key('edit_tx_delete_btn')));
    await _pumpUntilFound(tester, find.text('Delete'));
    await tester.tap(find.text('Delete').last);
    await _waitUntilClosed(tester, find.text('Edit Transaction'));

    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    cash = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'Cash Wallet');
    expect((card['balance'] as num).toDouble(), 7500.0);
    expect((cash['balance'] as num).toDouble(), 19500.0);
    debugPrint('UI SAME STEP 6 PASS: Deleted same-currency repayment via UI -> debt 7,250->7,500, Cash 19,250->19,500');

    // Re-open CreditCardDetailsModal and verify updated UI numbers (7,500 owed & 42,500 available)
    await tester.drag(mainScroll, const Offset(0, 500));
    await _pumpFor(tester, const Duration(milliseconds: 400));
    final walletsStrip = find.byType(ListView).first;
    for (var i = 0; i < 4 && find.text('CIB Platinum').evaluate().isEmpty; i++) {
      await tester.drag(walletsStrip, const Offset(-200, 0), warnIfMissed: false);
      await _pumpFor(tester, const Duration(milliseconds: 250));
    }
    await _pumpUntilFound(tester, find.text('CIB Platinum'));
    final cardTile = find.text('CIB Platinum').last;
    await tester.ensureVisible(cardTile);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(cardTile, warnIfMissed: false);
    await _pumpFor(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('CIB Platinum').last, warnIfMissed: false);
    await _pumpUntilFound(tester, find.text('Pay card'));
    expect(find.textContaining('7,500'), findsWidgets);
    expect(find.textContaining('42,500'), findsWidgets);
    debugPrint('UI RELOAD STEP 7 PASS: Re-opened CreditCardDetailsModal showing 7,500 owed & 42,500 available');
  });
}
