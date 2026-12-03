import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_wallet/core/utils/language_service.dart';
import 'package:my_wallet/core/services/theme_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full Credit Card UI flow on iOS Simulator against local mock', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5009/'));
    await dio.post('__mock/mode', data: {'reset': true});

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

    // Wait for Splash -> HomeTab and Cash Wallet to appear
    await _pumpUntilFound(tester, find.textContaining('Cash Wallet'));
    await _pumpFor(tester, const Duration(milliseconds: 800));
    debugPrint('STEP 1 PASS: HomeTab loaded in English with Cash Wallet');

    // Scroll HomeTab down to Wallets Distribution / '+ Add' card, then scroll wallets horizontally
    final mainScroll = find.byType(Scrollable).first;
    await tester.drag(mainScroll, const Offset(0, -350));
    await _pumpFor(tester, const Duration(milliseconds: 400));

    final addText = find.text('Add');
    for (var i = 0; i < 4 && addText.evaluate().isEmpty; i++) {
      final horiz = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right);
      if (horiz.evaluate().isNotEmpty) {
        await tester.drag(horiz.first, const Offset(-220, 0));
      }
      await _pumpFor(tester, const Duration(milliseconds: 250));
    }
    await tester.ensureVisible(addText.last);
    await tester.tap(addText.last);
    await _pumpUntilFound(tester, find.text('Credit Card'));
    await tester.tap(find.text('Credit Card').first);
    await _pumpUntilFound(tester, find.textContaining('Push'));
    await tester.tap(find.textContaining('Push').first);
    await _pumpUntilFound(tester, find.byType(CupertinoTextField));

    // Enter Name = CIB Platinum, Limit = 50000, Available = 45000
    final fields = find.byType(CupertinoTextField);
    expect(fields.evaluate().length, greaterThanOrEqualTo(2));
    await tester.enterText(fields.at(0), 'CIB Platinum');
    await _pumpFor(tester, const Duration(milliseconds: 200));

    final limitField = find.widgetWithText(CupertinoTextField, 'e.g. 50,000').evaluate().isNotEmpty
        ? find.widgetWithText(CupertinoTextField, 'e.g. 50,000')
        : fields.at(1);
    await tester.ensureVisible(limitField);
    await tester.enterText(limitField, '50000');
    await _pumpFor(tester, const Duration(milliseconds: 200));

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -650));
    await _pumpFor(tester, const Duration(milliseconds: 400));

    final availField = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == '0.00',
    ).first;
    await tester.tap(availField);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.enterText(availField, '45000');
    await _pumpFor(tester, const Duration(milliseconds: 200));
    debugPrint('AVAIL CONTROLLER TEXT: ${tester.widget<CupertinoTextField>(availField).controller?.text}');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 300));

    final saveBtn = find.text('Save Account').last;
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await _pumpUntilFound(tester, find.text('Skip'));
    debugPrint('STEP 2 PASS: Card created & SplitExistingBalanceSheet opened');

    // Tap Skip
    await tester.tap(find.text('Skip'));
    await _pumpFor(tester, const Duration(seconds: 1));
    debugPrint('STEP 3 PASS: Skipped SplitExistingBalanceSheet');

    // Verify server state
    var stateResp = await dio.get('__mock/state');
    var card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 5000.0);
    expect(card['creditLimit'], 50000.0);
    expect(card['availableBalance'], 45000.0);
    debugPrint('STEP 4 PASS: Server state debt=5000, avail=45000');

    // Tap CIB Platinum to select it, then set fail_next before opening CreditCardDetailsModal
    final cardTile = find.text('CIB Platinum').last;
    await tester.ensureVisible(cardTile);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(cardTile, warnIfMissed: false);
    await _pumpFor(tester, const Duration(milliseconds: 600));

    await dio.post('__mock/mode', data: {'fail_next': true});
    final availRow = find.textContaining('Available:');
    if (availRow.evaluate().isNotEmpty) {
      await tester.ensureVisible(availRow.first);
      await _pumpFor(tester, const Duration(milliseconds: 200));
      await tester.tap(availRow.first, warnIfMissed: false);
    } else {
      await tester.tap(find.text('CIB Platinum').last, warnIfMissed: false);
    }

    await _pumpUntilFound(tester, find.text('Retry'));
    expect(find.textContaining('Simulated'), findsWidgets);
    debugPrint('STEP 5 PASS: Error state & Retry button displayed cleanly');

    await tester.tap(find.text('Retry'));
    await _pumpUntilFound(tester, find.text('Pay card'));
    await _pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.textContaining('5,000'), findsWidgets);
    expect(find.textContaining('45,000'), findsWidgets);
    debugPrint('STEP 6 PASS: Retry loaded CreditCardDetailsModal (5,000 owed & 45,000 available)');

    // Add bill amount (1,000 -> debt must stay 5,000!)
    await tester.ensureVisible(find.text('Add bill amount'));
    await tester.tap(find.text('Add bill amount'));
    await _pumpUntilFound(tester, find.text('Save'));
    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.tap(find.text('Save'));
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.textContaining('1,000'), findsWidgets);
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 5000.0);
    debugPrint('STEP 7 PASS: Add bill amount saved 1,000 without increasing debt (still 5,000)');

    // Track an installment - Mode 1: already_included (debt stays 5,000)
    await tester.ensureVisible(find.text('Track an installment'));
    await tester.tap(find.text('Track an installment'));
    await _pumpUntilFound(tester, find.text('Save'));
    final instFields1 = find.byType(TextField);
    await tester.enterText(instFields1.at(0), 'Phone');
    await tester.enterText(instFields1.at(1), '1000');
    await tester.enterText(instFields1.at(2), '1');
    await tester.tap(find.text('Save'));
    await _pumpFor(tester, const Duration(seconds: 1));
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 5000.0);
    debugPrint('STEP 8 PASS: Installment already_included kept debt=5,000');

    // Track an installment - Mode 2: add_purchase with interest (2000 + 200 = 2200 -> debt=7,200)
    await tester.ensureVisible(find.text('Track an installment'));
    await tester.tap(find.text('Track an installment'));
    await _pumpUntilFound(tester, find.text('Save'));
    final addPurchaseOpt = find.textContaining('No, add the purchase');
    await tester.ensureVisible(addPurchaseOpt);
    await tester.tap(addPurchaseOpt);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    final instFields2 = find.byType(TextField);
    await tester.enterText(instFields2.at(0), 'Laptop');
    await tester.enterText(instFields2.at(1), '2000');
    await tester.enterText(instFields2.at(2), '2');
    await tester.enterText(instFields2.at(3), '200');
    await tester.tap(find.text('Save'));
    await _pumpFor(tester, const Duration(seconds: 1));
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 7200.0);
    expect(card['availableBalance'], 42800.0);
    debugPrint('STEP 9 PASS: Installment add_purchase increased debt to 7,200 (avail 42,800)');

    // Pay card - Partial 500 from Cash Wallet
    await tester.ensureVisible(find.text('Pay card'));
    await tester.tap(find.text('Pay card'));
    await _pumpUntilFound(tester, find.text('Confirm Payment'));
    final payAmtField = find.byType(TextField).first;
    await tester.tap(payAmtField);
    await _pumpFor(tester, const Duration(milliseconds: 150));
    await tester.enterText(payAmtField, '500');
    await _pumpFor(tester, const Duration(milliseconds: 150));
    await tester.tap(find.text('Confirm Payment'));
    await _pumpFor(tester, const Duration(seconds: 1));
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 6700.0);
    debugPrint('STEP 10 PASS: Partial payment 500 reduced debt to 6,700');

    // Pay card - Full remaining 500 on statement
    await tester.ensureVisible(find.text('Pay card'));
    await tester.tap(find.text('Pay card'));
    await _pumpUntilFound(tester, find.text('Confirm Payment'));
    await tester.tap(find.text('Confirm Payment'));
    await _pumpFor(tester, const Duration(seconds: 1));
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 6200.0);
    debugPrint('STEP 11 PASS: Full remaining statement payment 500 reduced debt to 6,200');

    // Pay card - Cross-currency from USD Bank (1,000 EGP -> 20 USD)
    await tester.ensureVisible(find.text('Pay card'));
    await tester.tap(find.text('Pay card'));
    await _pumpUntilFound(tester, find.text('Confirm Payment'));
    await tester.tap(find.byType(DropdownButtonFormField<AccountItem>));
    await _pumpUntilFound(tester, find.textContaining('USD Bank ('));
    await tester.tap(find.textContaining('USD Bank (').last);
    await _pumpFor(tester, const Duration(milliseconds: 500));
    final ccPayField = find.byType(TextField).first;
    await tester.tap(ccPayField);
    await _pumpFor(tester, const Duration(milliseconds: 150));
    await tester.enterText(ccPayField, '1000');
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(find.text('Confirm Payment'));
    await _pumpFor(tester, const Duration(seconds: 1));
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    final usdBank = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'USD Bank');
    expect(card['balance'], 5200.0);
    expect(usdBank['balance'], 980.0);
    debugPrint('STEP 12 PASS: Cross-currency pay 1,000 EGP reduced USD Bank to 980 and debt to 5,200');

    // Update available credit to 44,000 -> debt 6,000
    await tester.ensureVisible(find.text('Update available credit').first);
    await tester.tap(find.text('Update available credit').first);
    await _pumpUntilFound(tester, find.text('Update & Record'));
    await tester.enterText(find.byType(TextField).first, '44000');
    await tester.tap(find.text('Update & Record'));
    await _pumpFor(tester, const Duration(seconds: 1));
    stateResp = await dio.get('__mock/state');
    card = (stateResp.data['accounts'] as List).firstWhere((a) => a['name'] == 'CIB Platinum');
    expect(card['balance'], 6000.0);
    expect(card['availableBalance'], 44000.0);
    debugPrint('STEP 13 PASS: Update available credit set avail=44,000, debt=6,000');
  });
}
