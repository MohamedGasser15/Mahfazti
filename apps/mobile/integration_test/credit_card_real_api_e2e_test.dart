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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Credit Card UI flow on iPhone Simulator against real local API + SQL Server', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:5009/'));
    final loginResp = await dio.post(
      'api/auth/login',
      data: {
        'email': 'devtest@mahfazti.local',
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

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const MyWalletApp(),
      ),
    );
    await _pumpUntilFound(tester, find.text('CIB EGP'));
    debugPrint('REAL_API_STEP_1: Home loaded from real local API with CIB EGP');

    // Open Add Account screen
    final mainScroll = find.byType(Scrollable).first;
    await tester.drag(mainScroll, const Offset(0, -350));
    await _pumpFor(tester, const Duration(milliseconds: 400));

    final addText = find.text('Add');
    for (var i = 0; i < 15 && addText.evaluate().isEmpty; i++) {
      final horiz = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      );
      if (horiz.evaluate().isNotEmpty) {
        await tester.drag(horiz.first, const Offset(-300, 0));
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

    final fields = find.byType(CupertinoTextField);
    await tester.enterText(fields.at(0), 'UI Real Card V6');
    await _pumpFor(tester, const Duration(milliseconds: 200));

    final limitField = find.widgetWithText(CupertinoTextField, 'e.g. 50,000').evaluate().isNotEmpty
        ? find.widgetWithText(CupertinoTextField, 'e.g. 50,000')
        : fields.at(1);
    await tester.ensureVisible(limitField);
    await tester.enterText(limitField, '30000');
    await _pumpFor(tester, const Duration(milliseconds: 200));

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -650));
    await _pumpFor(tester, const Duration(milliseconds: 400));

    final availField = find.byWidgetPredicate(
      (w) => w is CupertinoTextField && w.placeholder == '0.00',
    ).first;
    await tester.tap(availField);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.enterText(availField, '27000');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 300));

    // Verify default payment account section appears and select CIB EGP (EGP)
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cc_default_payment_skip')));
    final cibChip = find.textContaining('CIB EGP (EGP)');
    await tester.ensureVisible(cibChip.first);
    await tester.tap(cibChip.first);
    await _pumpFor(tester, const Duration(milliseconds: 300));
    debugPrint('REAL_API_STEP_2: Selected CIB EGP as default payment account');

    final saveBtn = find.text('Save Account').last;
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await _pumpUntilFound(tester, find.text('Skip'));
    await tester.tap(find.text('Skip'));
    await _pumpFor(tester, const Duration(seconds: 1));
    debugPrint('REAL_API_STEP_3: Created UI Real Card V6 & skipped SplitExistingBalanceSheet');

    // Open UI Real Card V6 details (scroll back down to wallets section if needed)
    await _pumpUntilFound(tester, find.text('UI Real Card V6'));
    final homeScroll = find.byType(Scrollable).first;
    await tester.drag(homeScroll, const Offset(0, -350));
    await _pumpFor(tester, const Duration(milliseconds: 400));
    for (var i = 0; i < 6; i++) {
      final center = tester.getCenter(find.text('UI Real Card V6').first);
      if (center.dx > 20 && center.dx < 380 && center.dy > 60 && center.dy < 800) {
        break;
      }
      final horiz = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      );
      if (horiz.evaluate().isNotEmpty) {
        await tester.drag(horiz.first, const Offset(-250, 0));
      }
      await _pumpFor(tester, const Duration(milliseconds: 250));
    }
    await tester.ensureVisible(find.text('UI Real Card V6').first);
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('UI Real Card V6').first);
    await _pumpFor(tester, const Duration(milliseconds: 700));
    final availRow = find.textContaining('Available:');
    if (availRow.evaluate().isNotEmpty) {
      await tester.ensureVisible(availRow.first);
      await _pumpFor(tester, const Duration(milliseconds: 200));
      await tester.tap(availRow.first, warnIfMissed: false);
    } else {
      await tester.tap(find.text('UI Real Card V6').last, warnIfMissed: false);
    }
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cc_default_payment_card')));

    expect(find.text('3,000 EGP'), findsWidgets);
    expect(find.text('CIB EGP (EGP)'), findsOneWidget);
    debugPrint('REAL_API_STEP_4: Details shows 3,000 EGP debt & CIB EGP (EGP) default');

    // Change default payment account to USD Bank (USD) via UI
    await tester.tap(find.byKey(const ValueKey('cc_change_default_payment_btn')));
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cc_default_payment_dropdown')));
    await tester.tap(find.byKey(const ValueKey('cc_default_payment_dropdown')));
    await _pumpFor(tester, const Duration(milliseconds: 400));
    await tester.tap(find.text('USD Bank (USD)').last);
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('cc_save_default_payment_btn')));
    await _pumpUntilFound(tester, find.text('USD Bank (USD)'));
    debugPrint('REAL_API_STEP_5: Changed default payment account to USD Bank (USD)');

    // Change back to CIB EGP (EGP)
    await tester.tap(find.byKey(const ValueKey('cc_change_default_payment_btn')));
    await _pumpUntilFound(tester, find.byKey(const ValueKey('cc_default_payment_dropdown')));
    await tester.tap(find.byKey(const ValueKey('cc_default_payment_dropdown')));
    await _pumpFor(tester, const Duration(milliseconds: 400));
    await tester.tap(find.text('CIB EGP (EGP)').last);
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('cc_save_default_payment_btn')));
    await _pumpUntilFound(tester, find.text('CIB EGP (EGP)'));

    // Open Pay card -> verify CIB EGP auto-selected -> pay 500 EGP
    await tester.tap(find.text('Pay card'));
    await _pumpUntilFound(tester, find.text('Confirm Payment'));
    expect(find.textContaining('CIB EGP'), findsWidgets);

    final payAmtField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    ).first;
    await tester.enterText(payAmtField, '500');
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.tap(find.text('Confirm Payment'));
    await _pumpUntilFound(tester, find.text('2,500 EGP'));
    debugPrint('REAL_API_STEP_6: Paid 500 EGP using auto-selected CIB EGP -> remaining 2,500 EGP');
  });
}
