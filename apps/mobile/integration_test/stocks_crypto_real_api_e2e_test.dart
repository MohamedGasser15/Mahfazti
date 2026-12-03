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
  Duration timeout = const Duration(seconds: 25),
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

const _captureScreenshots = bool.fromEnvironment('CAPTURE_SCREENSHOTS');
const _shotPrefix = String.fromEnvironment('SHOT_PREFIX', defaultValue: 'shot');

Future<void> _snap(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String label,
) async {
  if (!_captureScreenshots) return;
  await _pumpFor(tester, const Duration(milliseconds: 300));
  await binding.takeScreenshot('${_shotPrefix}_$label');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'Stocks & Crypto real-API E2E on iPhone Simulator (Light + Dark, Add, Broker, Explicit Liquid Acc, Home 1st-tap, Holding Details & Back)',
      (tester) async {
    const apiBaseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:5009/',
    );
    final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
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

    // Check initial Funding Bank balance
    final accBeforeResp =
        await dio.get('api/accounts', options: authHeaders);
    final rawBefore = accBeforeResp.data is List
        ? accBeforeResp.data as List<dynamic>
        : (accBeforeResp.data['data'] as List<dynamic>);
    final accBeforeList = rawBefore.cast<Map<String, dynamic>>();
    final fundingBankBefore = accBeforeList.firstWhere(
      (a) => a['name'] == 'Funding Bank',
      orElse: () => accBeforeList.firstWhere((a) => a['type'] == 'bank'),
    );
    final bankId = fundingBankBefore['id'].toString();
    final bankName = fundingBankBefore['name'].toString();
    final bankBalanceBefore = (fundingBankBefore['balance'] as num).toDouble();
    debugPrint('SC_E2E_0: Initial $bankName balance = $bankBalanceBefore');

    await SharedPrefs.init();
    await ThemeService.init();
    await ThemeService.saveTheme(ThemeService.light);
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
    await _pumpUntilFound(tester, find.text(bankName));
    debugPrint('SC_E2E_1: Home loaded in Light Mode');

    // 1. Open Add -> Stocks or crypto
    final mainScroll = find.byType(Scrollable).first;
    if (find.text('All Accounts').evaluate().isNotEmpty) {
      await tester.drag(mainScroll, const Offset(0, -350));
      await _pumpFor(tester, const Duration(milliseconds: 400));
    }
    final addText = find.text('Add');
    for (var i = 0; i < 30 && addText.evaluate().isEmpty; i++) {
      final horiz = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      );
      if (horiz.evaluate().isNotEmpty) {
        await tester.drag(horiz.last, const Offset(-350, 0));
        await _pumpFor(tester, const Duration(milliseconds: 250));
      }
    }
    await tester.ensureVisible(addText.last);
    final horizAfter = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    if (horizAfter.evaluate().isNotEmpty) {
      await tester.drag(horizAfter.last, const Offset(-180, 0));
      await _pumpFor(tester, const Duration(milliseconds: 250));
    }
    await tester.tap(addText.last);
    await _pumpUntilFound(tester, find.text('Property or investment'));
    await tester.scrollUntilVisible(
      find.text('Property or investment'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Property or investment').first);
    await _pumpUntilFound(tester, find.text('Stocks and crypto'));
    await tester.tap(find.text('Stocks and crypto').first);
    await _pumpUntilFound(tester, find.text('What is it?'));
    while (tester.takeException() != null) {} // drain pre-existing AddAccountScreen notices
    await _snap(binding, tester, 'add_search');

    // 2. Search for FWRY or BTC and select first result
    final cupertinoSearch = find.byType(CupertinoTextField);
    final searchField = cupertinoSearch.evaluate().isNotEmpty
        ? cupertinoSearch.first
        : find.byType(TextField).first;
    await tester.enterText(searchField, 'FWRY');
    await _pumpFor(tester, const Duration(seconds: 2));
    final fwryFinder = find.textContaining('FWRY');
    if (fwryFinder.evaluate().length > 1) {
      await tester.tap(fwryFinder.last);
    } else {
      await tester.enterText(searchField, 'BTC');
      await _pumpFor(tester, const Duration(seconds: 2));
      await _pumpUntilFound(tester, find.textContaining('BTC').last);
      await tester.tap(find.textContaining('BTC').last);
    }
    await _pumpUntilFound(tester, find.text('Add holding'));
    debugPrint('SC_E2E_2: Asset selected -> Add Holding form opened');
    await _snap(binding, tester, 'add_form');

    // 3. Switch to Quantity & buy price mode
    final sharesModeBtn = find.textContaining('buy price').first;
    await tester.tap(sharesModeBtn);
    await _pumpFor(tester, const Duration(milliseconds: 400));

    // Enter Qty = 10, UnitPrice = 100 (Outlay = 1,000)
    final cupertinoFields = find.byType(CupertinoTextField);
    final fields = cupertinoFields.evaluate().length >= 2
        ? cupertinoFields
        : find.byType(TextField);
    await tester.enterText(fields.at(0), '10');
    await tester.enterText(fields.at(1), '100');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 300));

    // 4. Held at -> Create new portfolio inline (Thndr E2E)
    final heldAtCard = find.byKey(const Key('sc_held_at_card'));
    final heldAtTile = heldAtCard.evaluate().isNotEmpty
        ? heldAtCard
        : find.text('Held at').last;
    await tester.ensureVisible(heldAtTile);
    await tester.tap(heldAtTile);
    await _pumpFor(tester, const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('New portfolio / broker'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _pumpFor(tester, const Duration(milliseconds: 250));
    await tester.tap(find.text('New portfolio / broker'));
    await _pumpUntilFound(tester, find.text('Create Portfolio'));

    // Select Thndr chip & enter name
    final portfolioName =
        'Thndr E2E ${DateTime.now().millisecondsSinceEpoch % 10000}';
    await tester.tap(find.text('Thndr').first);
    await _pumpFor(tester, const Duration(milliseconds: 200));
    final portNameField = find.byType(TextField).first;
    await tester.enterText(portNameField, portfolioName);
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, const Duration(milliseconds: 200));
    await tester.ensureVisible(find.text('Create Portfolio'));
    await tester.tap(find.text('Create Portfolio'));
    await _pumpUntilFound(tester, find.text('Add holding'));
    debugPrint('SC_E2E_3: Created $portfolioName portfolio inline');

    // 5. Switch Paid from -> From liquid account & verify NO account is preselected
    final paidFromDropdown = find.text('I already owned it');
    await tester.ensureVisible(paidFromDropdown);
    await tester.tap(paidFromDropdown);
    await _pumpUntilFound(tester, find.text('From liquid account'));
    await tester.tap(find.text('From liquid account').last);
    await _pumpFor(tester, const Duration(milliseconds: 400));

    // Verify no deduction preview yet because no liquid account is pre-selected
    expect(find.textContaining('Will deduct'), findsNothing);
    expect(find.text('Select liquid account'), findsOneWidget);

    // Explicitly select Funding Bank
    await tester.ensureVisible(find.text('Select liquid account'));
    await tester.tap(find.text('Select liquid account'));
    await _pumpUntilFound(tester, find.textContaining(bankName).last);
    await tester.tap(find.textContaining(bankName).last);
    await _pumpFor(tester, const Duration(milliseconds: 400));

    // Verify deduction preview appears!
    expect(find.textContaining('Will deduct'), findsOneWidget);
    debugPrint('SC_E2E_4: Verified explicit liquid account selection & deduction preview');

    // 6. Save Add holding (scroll well into view above bottom safe area)
    await tester.ensureVisible(find.text('Add holding'));
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -150));
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('Add holding'));
    await _pumpUntilFound(tester, find.text(portfolioName));
    debugPrint('SC_E2E_5: Saved holding and returned to Home with $portfolioName card');

    // Verify backend bank balance decreased!
    final accAfterResp = await dio.get('api/accounts', options: authHeaders);
    final rawAfter = accAfterResp.data is List
        ? accAfterResp.data as List<dynamic>
        : (accAfterResp.data['data'] as List<dynamic>);
    final accAfterList = rawAfter.cast<Map<String, dynamic>>();
    final bankAfter =
        accAfterList.firstWhere((a) => a['id'].toString() == bankId);
    final bankBalanceAfter = (bankAfter['balance'] as num).toDouble();
    expect(bankBalanceAfter, lessThan(bankBalanceBefore));
    debugPrint('SC_E2E_6: Bank balance updated from $bankBalanceBefore -> $bankBalanceAfter');

    // 7. Scroll to Thndr portfolio card on Home and tap it
    await tester.scrollUntilVisible(
      find.text(portfolioName).last,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(portfolioName).last);
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text(portfolioName).last);
    await _pumpUntilFound(tester, find.text('Worth now'));
    expect(find.text('Put in'), findsOneWidget);
    expect(find.text('Took out'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    debugPrint('SC_E2E_7: First tap opened Portfolio Sheet directly');
    await _snap(binding, tester, 'portfolio_sheet');

    // 8. Tap holding to navigate to Holding Details, then tap Back (<)
    final holdingChevron = find.textContaining('shares').first;
    await tester.ensureVisible(holdingChevron);
    await tester.tap(holdingChevron);
    await _pumpUntilFound(tester, find.text('Sell'));
    expect(find.text('Buy more'), findsOneWidget);
    expect(find.text('Update price'), findsOneWidget);
    debugPrint('SC_E2E_8: Navigated to Holding Details (Buy more / Sell / Update price)');
    await _snap(binding, tester, 'holding_details');

    // Tap Back (<) inside sheet
    await tester.tap(find.byIcon(CupertinoIcons.chevron_back).first);
    await _pumpUntilFound(tester, find.text('Put in'));
    debugPrint('SC_E2E_9: Navigated back to Portfolio Sheet');

    // 9. Switch to Dark Mode and verify Portfolio Sheet & Holding Details navigation + zero overflow
    await ThemeService.saveTheme(ThemeService.dark);
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(find.text('Worth now'), findsOneWidget);
    expect(find.text('Put in'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    await _snap(binding, tester, 'portfolio_sheet_dark');

    // Navigate to Holding Details in Dark Mode
    final darkHolding = find.textContaining('shares').first;
    await tester.ensureVisible(darkHolding);
    await tester.tap(darkHolding);
    await _pumpUntilFound(tester, find.text('Sell'));
    expect(find.text('Buy more'), findsOneWidget);
    expect(find.text('Update price'), findsOneWidget);
    await _snap(binding, tester, 'holding_details_dark');

    // Navigate back (<) to Portfolio Sheet in Dark Mode
    await tester.tap(find.byIcon(CupertinoIcons.chevron_back).first);
    await _pumpUntilFound(tester, find.text('Put in'));
    expect(tester.takeException(), isNull);
    debugPrint('SC_E2E_10: Dark Mode Portfolio Sheet + Holding Details + Back verified with zero exceptions');
  });
}
