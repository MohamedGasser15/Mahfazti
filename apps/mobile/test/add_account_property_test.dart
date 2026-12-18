import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/add_stocks_crypto_flow_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

void main() {
  Widget buildTestWidget({bool isAr = true, bool ios = false}) {
    return MaterialApp(
      locale: Locale(isAr ? 'ar' : 'en'),
      theme: ThemeData(platform: ios ? TargetPlatform.iOS : TargetPlatform.android),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AddAccountScreen(),
    );
  }

  testWidgets('iOS edge swipe returns one account creation step', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestWidget(isAr: false, ios: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.text('Starting Balance'), findsOneWidget);

    await tester.dragFrom(const Offset(5, 400), const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(find.text('Starting Balance'), findsNothing);
    expect(find.text('Cash'), findsOneWidget);
  });

  group('Property & Investment in AddAccountScreen', () {
    testWidgets('Tapping property or investment opens 6 categories', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestWidget(isAr: false));
      await tester.pumpAndSettle();

      // Find Property or investment card
      final investmentFinder = find.text('Property or investment');
      expect(investmentFinder, findsOneWidget);
      await tester.tap(investmentFinder);
      await tester.pumpAndSettle();

      // Verify the 6 categories are rendered
      expect(find.text('Money market fund'), findsOneWidget);
      expect(find.text('Apartment or land'), findsOneWidget);
      expect(find.text('Car'), findsOneWidget);
      expect(find.text('Business'), findsOneWidget);
      expect(find.text('Stocks and crypto'), findsOneWidget);
      expect(find.text('Something else you own'), findsOneWidget);

      final sayOrder = [
        'Stocks and crypto',
        'Money market fund',
        'Apartment or land',
        'Car',
        'Business',
        'Something else you own',
      ];
      final cardTops = sayOrder
          .map((title) => tester.getTopLeft(find.text(title)).dy)
          .toList();
      for (var i = 1; i < cardTops.length; i++) {
        expect(cardTops[i], greaterThan(cardTops[i - 1]));
      }
    });

    testWidgets('Arabic locale: Tapping investment opens 6 categories in Arabic', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestWidget(isAr: true));
      await tester.pumpAndSettle();

      final investmentFinder = find.text('أصول واستثمار');
      expect(investmentFinder, findsOneWidget);
      await tester.tap(investmentFinder);
      await tester.pumpAndSettle();

      expect(find.text('صندوق استثمار نقدي'), findsOneWidget);
      expect(find.text('شقة أو أرض'), findsOneWidget);
      expect(find.text('سيارة'), findsOneWidget);
      expect(find.text('مشروع أو شركة'), findsOneWidget);
      expect(find.text('أسهم وعملات رقمية'), findsOneWidget);
      expect(find.text('شيء آخر تملكه'), findsOneWidget);
    });

    testWidgets('Money Market Fund flow: yield rate screen then details', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestWidget(isAr: false));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Property or investment'));
      await tester.pumpAndSettle();

      // Tap Money market fund
      await tester.tap(find.text('Money market fund'));
      await tester.pumpAndSettle();

      // Verify What does it pay a year step
      expect(find.text('What does it pay a year?'), findsOneWidget);
      expect(
        find.text('The yearly rate announced by the fund (an estimate only; no automatic daily yield is added. Valuation is updated manually based on statements).'),
        findsOneWidget,
      );
      expect(find.text('% a year'), findsOneWidget);

      // Enter yield rate
      await tester.enterText(find.byType(TextField), '22');
      await tester.pumpAndSettle();

      // Tap Continue
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Verify details step
      expect(find.text('What is it worth now?'), findsOneWidget);
      expect(find.text('Note (optional)'), findsOneWidget);
    });

    testWidgets('Apartment flow: value change radio options then details', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestWidget(isAr: true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('أصول واستثمار'));
      await tester.pumpAndSettle();

      // Tap Apartment or land
      await tester.tap(find.text('شقة أو أرض'));
      await tester.pumpAndSettle();

      // Verify value change screen
      expect(find.text('هل تتغير قيمته تلقائياً؟'), findsOneWidget);
      expect(
        find.text('الوضع الأساسي والموثوق لتغير قيمة الأصل هو التحديث اليدوي عند الحاجة. التقدير السنوي التلقائي مجرد نسبة استرشادية ولا يُعتد بها كسعر سوق حقيقي.'),
        findsOneWidget,
      );

      // Verify Radio 1: "No, I'll update it myself"
      expect(find.text('لا، سأقوم بتحديثه بنفسي'), findsOneWidget);
      expect(find.text('محفظتي تذكرك بتحديث القيمة'), findsOneWidget);
      expect(find.text('شهرياً'), findsOneWidget);
      expect(find.text('كل 3 شهور'), findsOneWidget);
      expect(find.text('كل 6 شهور'), findsOneWidget);
      expect(find.text('أبداً'), findsOneWidget);

      // Tap Radio 2: "Yes, about"
      await tester.tap(find.text('نعم، بنسبة تقريبية'));
      await tester.pumpAndSettle();

      expect(find.text('زيادة / صعود'), findsOneWidget);
      expect(find.text('نقصان / هبوط'), findsOneWidget);

      // Tap Continue
      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();

      // Verify details screen
      expect(find.text('ما هي قيمته الآن؟'), findsOneWidget);
      expect(find.text('ملاحظة (اختياري)'), findsOneWidget);
    });

    testWidgets('Stocks & Crypto opens the asset search flow', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'portfolio_popular_v1_EGP': jsonEncode({
          'fetchedAt': DateTime.now().toIso8601String(),
          'items': [
            {
              'symbol': 'COMI',
              'name': 'Commercial International Bank',
              'assetClass': 'stock',
              'market': 'EGX',
              'currency': 'EGP',
              'priceStatus': 'unavailable',
            },
          ],
        }),
      });

      await tester.pumpWidget(buildTestWidget(isAr: true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('أصول واستثمار'));
      await tester.pumpAndSettle();

      // Tap Stocks and crypto
      await tester.tap(find.text('أسهم وعملات رقمية'));
      await tester.pumpAndSettle();

      expect(find.byType(AddStocksCryptoFlowSheet), findsOneWidget);
      expect(find.text('Commercial International Bank'), findsOneWidget);
      expect(find.text('البورصة المصرية (EGX)'), findsNothing);
    });

    testWidgets('Entering details step (e.g. Cash or Stocks) does not autofocus any field', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestWidget(isAr: true));
      await tester.pumpAndSettle();

      // Tap Cash (كاش ونقدي) which goes directly to details step
      await tester.tap(find.text('كاش ونقدي'));
      await tester.pumpAndSettle();

      expect(find.text('بيانات الحساب'), findsOneWidget);
      // Verify no text field has keyboard focus automatically
      final focus = FocusManager.instance.primaryFocus;
      expect(focus == null || !focus.hasFocus || focus.context?.widget is! EditableText, isTrue);
    });

    test('AccountItem model serialization with propertyCategory, stocks platform, and invested amount', () {
      final account = AccountItem(
        id: 'stocks_1',
        name: 'محفظة ثندر',
        type: 'investment',
        balance: 115000.0,
        icon: Icons.show_chart_rounded,
        propertyCategory: 'stocks_crypto',
        investmentPlatform: 'egx',
        totalInvestedAmount: 100000.0,
        reminderFrequency: 'monthly',
        note: 'أسهم البورصة المصرية',
      );

      final json = account.toJson();
      expect(json['propertyCategory'], equals('stocks_crypto'));
      expect(json['investmentPlatform'], equals('egx'));
      expect(json['totalInvestedAmount'], equals(100000.0));
      expect(json['reminderFrequency'], equals('monthly'));
      expect(json['note'], equals('أسهم البورصة المصرية'));

      final reconstructed = AccountItem.fromJson(json);
      expect(reconstructed.id, equals('stocks_1'));
      expect(reconstructed.propertyCategory, equals('stocks_crypto'));
      expect(reconstructed.investmentPlatform, equals('egx'));
      expect(reconstructed.totalInvestedAmount, equals(100000.0));
      expect(reconstructed.reminderFrequency, equals('monthly'));
      expect(reconstructed.note, equals('أسهم البورصة المصرية'));
    });

    test('AccountItem model serialization with propertyCategory and yield attributes', () {
      final account = AccountItem(
        id: 'prop_1',
        name: 'Apartment New Cairo',
        type: 'investment',
        balance: 3500000.0,
        icon: Icons.apartment_rounded,
        propertyCategory: 'apartment',
        autoEstimateValue: true,
        estimateRateYearly: 12.5,
        estimateDirection: 'up',
        reminderFrequency: '3_months',
        note: 'Purchased 2024',
      );

      final json = account.toJson();
      expect(json['propertyCategory'], equals('apartment'));
      expect(json['autoEstimateValue'], isTrue);
      expect(json['estimateRateYearly'], equals(12.5));
      expect(json['estimateDirection'], equals('up'));
      expect(json['reminderFrequency'], equals('3_months'));
      expect(json['note'], equals('Purchased 2024'));

      final reconstructed = AccountItem.fromJson(json);
      expect(reconstructed.id, equals('prop_1'));
      expect(reconstructed.propertyCategory, equals('apartment'));
      expect(reconstructed.autoEstimateValue, isTrue);
      expect(reconstructed.estimateRateYearly, equals(12.5));
      expect(reconstructed.estimateDirection, equals('up'));
      expect(reconstructed.reminderFrequency, equals('3_months'));
      expect(reconstructed.note, equals('Purchased 2024'));
    });

    testWidgets(
      'Out-of-order FX responses: stale wallet rate is ignored after switching to second wallet',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'wallet_custom_accounts_guest': jsonEncode([
            const AccountItem(
              id: '10',
              name: 'EGP Wallet',
              type: 'cash',
              balance: 100000.0,
              currency: 'EGP',
              icon: Icons.wallet,
              isMain: true,
            ).toJson(),
            const AccountItem(
              id: '20',
              name: 'SAR Wallet',
              type: 'bank',
              balance: 50000.0,
              currency: 'SAR',
              icon: Icons.account_balance,
            ).toJson(),
          ]),
        });

        final egpCompleter = Completer<double?>();
        final sarCompleter = Completer<double?>();
        final eurSarCompleter = Completer<double?>();
        final secondSarCompleter = Completer<double?>();
        var usdToSarCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: AddAccountScreen(
              currencyCode: 'USD',
              fetchExchangeRate: (from, to) {
                if (from == 'USD' && to == 'EGP') return egpCompleter.future;
                if (from == 'USD' && to == 'SAR') {
                  usdToSarCalls += 1;
                  return usdToSarCalls == 1
                      ? sarCompleter.future
                      : secondSarCompleter.future;
                }
                if (from == 'EUR' && to == 'SAR') return eurSarCompleter.future;
                return Future.value(1.0);
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate: Property or investment -> Car -> No, I'll update it myself -> Continue
        await tester.tap(find.text('Property or investment'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Car'));
        await tester.pumpAndSettle();
        await tester.tap(find.text("No, I'll update it myself"));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Enter Paid amount = 1000
        await tester.enterText(find.byType(TextField).at(2), '1000');
        await tester.pumpAndSettle();

        Future<void> pumpSheet() async {
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }

        // Scroll to Paid From and select Wallet 1 (EGP Wallet) -> starts USD->EGP request
        final paidFromFinder = find.text('Not from an account (Default)');
        await tester.ensureVisible(paidFromFinder);
        await tester.tap(paidFromFinder);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('EGP Wallet').last);
        await tester.tap(find.text('EGP Wallet').last);
        await pumpSheet();

        // Rapidly switch to Wallet 2 (SAR Wallet) BEFORE EGP response arrives
        await tester.ensureVisible(find.text('EGP Wallet').first);
        await tester.tap(find.text('EGP Wallet').first);
        await pumpSheet();
        await tester.ensureVisible(find.text('SAR Wallet').last);
        await tester.tap(find.text('SAR Wallet').last);
        await pumpSheet();

        // Wallet 2 (SAR) arrives first with 3.75 -> preview shows SAR 3,750
        sarCompleter.complete(3.75);
        await tester.pumpAndSettle();
        expect(find.textContaining('3,750'), findsOneWidget);
        expect(find.text('1 USD = 3.75 SAR'), findsOneWidget);

        // Now stale Wallet 1 (EGP) arrives late with 50.0 -> MUST be ignored!
        egpCompleter.complete(50.0);
        await tester.pumpAndSettle();
        expect(find.textContaining('3,750'), findsOneWidget);
        expect(find.text('1 USD = 3.75 SAR'), findsOneWidget);
        expect(find.textContaining('50,000'), findsNothing);

        // Now trigger a fresh USD->SAR request by re-selecting EGP then SAR,
        // then change asset currency to EUR while USD->SAR is in flight.
        await tester.ensureVisible(find.text('SAR Wallet').first);
        await tester.tap(find.text('SAR Wallet').first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('EGP Wallet').last);
        await tester.tap(find.text('EGP Wallet').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('EGP Wallet').first);
        await tester.tap(find.text('EGP Wallet').first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('SAR Wallet').last);
        await tester.tap(find.text('SAR Wallet').last);
        await pumpSheet();

        // Change asset currency from USD to EUR BEFORE second USD->SAR completes
        final currencyPill = find.text('USD').first;
        await tester.ensureVisible(currencyPill);
        await tester.tap(currencyPill);
        await pumpSheet();
        await tester.ensureVisible(find.text('EUR').first);
        await tester.tap(find.text('EUR').first);
        await pumpSheet();

        // EUR->SAR completes with 4.05, then stale USD->SAR arrives with 3.75 -> ignored!
        eurSarCompleter.complete(4.05);
        await tester.pumpAndSettle();
        secondSarCompleter.complete(3.75);
        await tester.pumpAndSettle();

        expect(find.textContaining('4,050'), findsOneWidget);
        expect(find.text('1 EUR = 4.05 SAR'), findsOneWidget);
        expect(find.text('1 USD = 3.75 SAR'), findsNothing);
      },
    );
  });
}
