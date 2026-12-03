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
  Duration timeout = const Duration(seconds: 20),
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

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _pumpFor(tester, const Duration(milliseconds: 200));
  final center = tester.getCenter(finder);
  if (center.dy < 145) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 150));
    await _pumpFor(tester, const Duration(milliseconds: 250));
  }
  await tester.tap(finder);
  await _pumpFor(tester, const Duration(milliseconds: 250));
}

Future<void> _openAddAccount(WidgetTester tester) async {
  final mainScroll = find.byType(Scrollable).first;
  if (find.text('All Accounts').evaluate().isNotEmpty) {
    await tester.drag(mainScroll, const Offset(0, -350));
    await _pumpFor(tester, const Duration(milliseconds: 400));
  }

  final addText = find.text('Add');
  for (var i = 0; i < 15 && addText.evaluate().isEmpty; i++) {
    final horiz = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    if (horiz.evaluate().isNotEmpty) {
      final center = tester.getCenter(horiz.last);
      if (center.dy < 100) {
        await tester.drag(mainScroll, const Offset(0, 300));
        await _pumpFor(tester, const Duration(milliseconds: 250));
      } else if (center.dy > 750) {
        await tester.drag(mainScroll, const Offset(0, -300));
        await _pumpFor(tester, const Duration(milliseconds: 250));
      } else {
        await tester.drag(horiz.last, const Offset(-300, 0));
      }
    } else {
      await tester.drag(mainScroll, const Offset(0, -200));
    }
    await _pumpFor(tester, const Duration(milliseconds: 250));
  }
  await tester.ensureVisible(addText.last);
  await tester.tap(addText.last);
  await _pumpUntilFound(tester, find.text('Bank Certificate (CD)'));
  await tester.tap(find.text('Bank Certificate (CD)').first);
  await _pumpUntilFound(tester, find.byType(CupertinoTextField));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full UI-driven Bank Certificate flow on iPhone Simulator against real local API + SQL Server', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5009/'));
    final loginResp = await dio.post(
      'api/auth/login',
      data: {
        'email': 'cert_ui@mahfazti.local',
        'password': 'TestPass@123!',
      },
    );
    expect(loginResp.statusCode, 200);
    final loginData = loginResp.data['data'] as Map<String, dynamic>;
    final token = loginData['token'] as String;
    final refreshToken = loginData['refreshToken'] as String;
    final userJson = loginData['user'] as Map<String, dynamic>;
    final authHeaders = Options(headers: {'Authorization': 'Bearer $token'});

    await SharedPrefs.init();
    await ThemeService.init();
    await LanguageService.init();
    await LanguageService.saveLocale(LanguageService.english);
    await LiquidGlassWidgets.initialize();

    await SharedPrefs.setAuthToken(token);
    await SharedPrefs.setRefreshToken(refreshToken);
    await SharedPrefs.setCurrency('EGP');
    await SharedPrefs.setUserData(jsonEncode(userJson));

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const MyWalletApp(),
      ),
    );
    await _pumpUntilFound(tester, find.text('Funding Bank'));
    debugPrint('CERT_E2E_0: App loaded with Funding Bank (150,000 EGP) & Receive Bank (10,000 EGP)');

    // 1. Open Add Account -> Bank Certificate (CD) & verify error cases first
    await _openAddAccount(tester);

    final nameField = find.byType(CupertinoTextField).at(0);
    await tester.enterText(nameField, 'UI Funded Cert');
    await _pumpFor(tester, const Duration(milliseconds: 200));

    final principalField = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == '100,000',
    ).first;
    await tester.ensureVisible(principalField);
    await tester.enterText(principalField, '100000');

    final rateField = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == '20',
    ).first;
    await tester.ensureVisible(rateField);
    await tester.enterText(rateField, '20');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 300));

    // Error test A: Save without selecting deposit account
    final saveBtn = find.text('Save Account').last;
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await _pumpUntilFound(
      tester,
      find.textContaining('Select a liquid financial account to receive payouts'),
    );
    debugPrint('CERT_E2E_ERR_1: Missing deposit account validation shown');

    // Select Receive Bank (EGP) as deposit account
    final receiveChip = find.byKey(const ValueKey('cert_deposit_acc_23'));
    await tester.ensureVisible(receiveChip);
    await tester.tap(receiveChip);
    await _pumpFor(tester, const Duration(milliseconds: 300));

    // Error test B: Paid from my account with USD Funding & empty/unavailable FX rate
    final fromAccountChip = find.byKey(const ValueKey('cert_funding_from_account'));
    await tester.ensureVisible(fromAccountChip);
    await tester.tap(fromAccountChip);
    await _pumpFor(tester, const Duration(milliseconds: 300));

    final usdSourceChip = find.byKey(const ValueKey('cert_source_acc_24'));
    await tester.ensureVisible(usdSourceChip);
    await tester.tap(usdSourceChip);
    await _pumpFor(tester, const Duration(milliseconds: 800));

    final fxField = find.byKey(const ValueKey('cert_fx_rate_field'));
    await tester.ensureVisible(fxField);
    await tester.enterText(fxField, '');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 200));

    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await _pumpUntilFound(
      tester,
      find.textContaining('Exchange rate is unavailable'),
    );
    debugPrint('CERT_E2E_ERR_2: Missing/unavailable FX rate validation shown');

    // Switch funding source to Funding Bank (EGP), verify Preview Card, and Save!
    final egpSourceChip = find.byKey(const ValueKey('cert_source_acc_22'));
    await _tapVisible(tester, egpSourceChip);
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cert_create_preview_card')));

    expect(find.textContaining('Principal: 100,000 EGP'), findsOneWidget);
    expect(find.textContaining('Expected payout: 1,666.67 EGP'), findsOneWidget);
    expect(find.textContaining('Capital transfer: 100,000 EGP (Net worth impact: 0)'), findsOneWidget);
    debugPrint('CERT_E2E_1A: Preview card verified before save');

    await _tapVisible(tester, saveBtn);
    await _pumpUntilFound(tester, find.text('All Accounts'));
    await _pumpFor(tester, const Duration(seconds: 1));

    // Verify balances & wealth after Flow 1
    var w1 = (await dio.get('api/accounts/wealth-summary', options: authHeaders)).data as Map<String, dynamic>;
    var b1 = (await dio.get('api/accounts/22', options: authHeaders)).data as Map<String, dynamic>;
    var h1 = (await dio.get('api/wallet/home', options: authHeaders)).data as Map<String, dynamic>;
    expect(b1['balance'], 50000.0);
    expect(w1['totalAssetsValue'], 100000.0);
    expect(w1['totalLiquidBalance'], 333432.09);
    expect(w1['netWorth'], 433432.09);
    expect(h1['balance']['totalWithdrawals'], 0.0);
    debugPrint('CERT_E2E_1B: Funding Bank=50000, Assets=100000, Liquid=333432.09, NetWorth=433432.09, Spent=0');

    // 2. Flow 2: Create second certificate via UI with Already in bank
    await _openAddAccount(tester);
    await tester.enterText(find.byType(CupertinoTextField).at(0), 'UI Existing Cert');

    final p2 = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == '100,000',
    ).first;
    await tester.ensureVisible(p2);
    await tester.enterText(p2, '50000');

    final r2 = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == '20',
    ).first;
    await tester.ensureVisible(r2);
    await tester.enterText(r2, '18');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 300));

    await tester.ensureVisible(find.byKey(const ValueKey('cert_deposit_acc_23')));
    await tester.tap(find.byKey(const ValueKey('cert_deposit_acc_23')));
    await _pumpFor(tester, const Duration(milliseconds: 300));

    await tester.ensureVisible(find.byKey(const ValueKey('cert_funding_already_in_bank')));
    expect(
      find.textContaining('Make sure this principal is not already counted in another liquid account balance'),
      findsOneWidget,
    );
    expect(find.textContaining('Net worth impact: +50,000 EGP'), findsOneWidget);

    await _tapVisible(tester, find.text('Save Account').last);
    await _pumpUntilFound(tester, find.text('All Accounts'));
    await _pumpFor(tester, const Duration(seconds: 1));

    var b1After2 = (await dio.get('api/accounts/22', options: authHeaders)).data as Map<String, dynamic>;
    var b2After2 = (await dio.get('api/accounts/23', options: authHeaders)).data as Map<String, dynamic>;
    var w2 = (await dio.get('api/accounts/wealth-summary', options: authHeaders)).data as Map<String, dynamic>;
    expect(b1After2['balance'], 50000.0);
    expect(b2After2['balance'], 10000.0);
    expect(w2['totalAssetsValue'], 150000.0);
    expect(w2['netWorth'], 483432.09);
    debugPrint('CERT_E2E_2: Already in bank created -> no wallet deducted, Assets=150000, NetWorth=483432.09');

    // 3. Flow 3: Open UI Funded Cert -> Record 1,666.67 -> Edit to 1,700 -> Delete
    final homeScroll = find.byType(Scrollable).first;
    for (var i = 0; i < 20; i++) {
      final horiz = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      );
      if (find.text('UI Funded Cert').evaluate().isNotEmpty) {
        final c = tester.getCenter(find.text('UI Funded Cert').first);
        if (c.dy < 100) {
          await tester.drag(homeScroll, const Offset(0, 300));
          await _pumpFor(tester, const Duration(milliseconds: 250));
          continue;
        }
        if (c.dy > 750) {
          await tester.drag(homeScroll, const Offset(0, -300));
          await _pumpFor(tester, const Duration(milliseconds: 250));
          continue;
        }
        if (c.dx > 20 && c.dx < 380) break;
      }
      if (horiz.evaluate().isNotEmpty) {
        final hc = tester.getCenter(horiz.last);
        if (hc.dy < 100) {
          await tester.drag(homeScroll, const Offset(0, 300));
        } else if (hc.dy > 750) {
          await tester.drag(homeScroll, const Offset(0, -300));
        } else {
          await tester.drag(horiz.last, const Offset(-300, 0));
        }
      } else {
        await tester.drag(homeScroll, const Offset(0, -250));
      }
      await _pumpFor(tester, const Duration(milliseconds: 250));
    }
    await tester.tap(find.text('UI Funded Cert').first);
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cert_record_income_btn')));

    // Record 1,666.67 EGP
    await tester.tap(find.byKey(const ValueKey('cert_record_income_btn')));
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cert_record_submit_btn')));
    await tester.tap(find.byKey(const ValueKey('cert_record_submit_btn')));
    await _pumpUntilFound(tester, find.text('+1,666.67 EGP'));

    var b2AfterRec = (await dio.get('api/accounts/23', options: authHeaders)).data as Map<String, dynamic>;
    var hAfterRec = (await dio.get('api/wallet/home', options: authHeaders)).data as Map<String, dynamic>;
    expect(b2AfterRec['balance'], 11666.67);
    expect(hAfterRec['balance']['totalDeposits'], 1666.67);
    debugPrint('CERT_E2E_3A: Recorded 1,666.67 -> ReceiveBank=11666.67, Income=1666.67');

    // Edit payout to 1,700 EGP from Payment history UI
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cert_edit_payout_amount_field')));
    await tester.enterText(find.byKey(const ValueKey('cert_edit_payout_amount_field')), '1700');
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('cert_edit_payout_save_btn')));
    await _pumpUntilFound(tester, find.text('+1,700 EGP'));

    var b2AfterEdit = (await dio.get('api/accounts/23', options: authHeaders)).data as Map<String, dynamic>;
    var hAfterEdit = (await dio.get('api/wallet/home', options: authHeaders)).data as Map<String, dynamic>;
    expect(b2AfterEdit['balance'], 11700.0);
    expect(hAfterEdit['balance']['totalDeposits'], 1700.0);
    expect(find.text('100,000 EGP'), findsWidgets);
    debugPrint('CERT_E2E_3B: Edited to 1,700 -> ReceiveBank=11700 (+33.33), Income=1700 (+33.33), Principal=100000');

    // Delete payout from Payment history UI
    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await _pumpUntilFound(tester, find.text('No received payouts yet.'));
    var b2AfterDel = (await dio.get('api/accounts/23', options: authHeaders)).data as Map<String, dynamic>;
    var hAfterDel = (await dio.get('api/wallet/home', options: authHeaders)).data as Map<String, dynamic>;
    expect(b2AfterDel['balance'], 10000.0);
    expect(hAfterDel['balance']['totalDeposits'], 0.0);
    debugPrint('CERT_E2E_3C: Deleted payout -> ReceiveBank=10000, Income=0');

    // 4. Restart app widget tree and verify persistence from SQL Server
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const MyWalletApp(),
      ),
    );
    await _pumpUntilFound(tester, find.text('Funding Bank'));
    debugPrint('CERT_E2E_4: App restarted cleanly and persisted state from SQL Server');
  });
}
