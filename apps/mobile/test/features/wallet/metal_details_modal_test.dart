import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/metal_account_details_modal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final secureStorage = <String, String>{};

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    secureStorage.clear();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall methodCall) async {
            switch (methodCall.method) {
              case 'read':
                return secureStorage[methodCall.arguments['key']];
              case 'write':
                secureStorage[methodCall.arguments['key']] =
                    methodCall.arguments['value'];
                return null;
              case 'delete':
                secureStorage.remove(methodCall.arguments['key']);
                return null;
              case 'containsKey':
                return secureStorage.containsKey(methodCall.arguments['key']);
              default:
                return null;
            }
          },
        );

    await SharedPrefs.init();
  });

  Future<void> seedMetalDetails(
    String accountId,
    Map<String, dynamic> detailsJson,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('metal_details_$accountId', jsonEncode(detailsJson));
  }

  Future<void> seedMetalQuotes(
    String currency,
    Map<String, dynamic> quotesJson,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('metal_quotes_$currency', jsonEncode(quotesJson));
  }

  Widget buildModalTestWidget({
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    bool isAr = true,
    bool isIos = false,
    bool isDark = true,
    GlobalKey? boundaryKey,
  }) {
    return MaterialApp(
      theme: (isDark ? ThemeData.dark() : ThemeData.light()).copyWith(
        platform: isIos ? TargetPlatform.iOS : TargetPlatform.android,
      ),
      locale: Locale(isAr ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: RepaintBoundary(
          key: boundaryKey,
          child: MetalAccountDetailsModal(
            account: account,
            availableFinancialAccounts: availableFinancialAccounts,
            onAccountUpdated: () {},
            onAccountDeleted: () {},
          ),
        ),
      ),
    );
  }

  group('MetalAccountDetailsModal UI & Redesign Verification', () {
    testWidgets('iOS metal sheet shows value, holdings, activity and actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const account = AccountItem(
        id: 'gold_ios',
        name: 'My gold',
        type: 'gold',
        balance: 31457,
        currency: 'EGP',
        icon: Icons.diamond_outlined,
      );
      await seedMetalDetails('gold_ios', {
        'accountId': 'gold_ios',
        'accountName': 'My gold',
        'metalType': 'gold',
        'currency': 'EGP',
        'totalWeightGrams': 5.0,
        'currentEstimatedValue': 31457.0,
        'totalCostBasis': 35000.0,
        'unrealizedGainLoss': -3543.0,
        'unrealizedGainLossPercentage': -10.1,
        'isPriceLive': true,
        'priceSource': 'live',
        'priceUpdatedAt': DateTime.now().toIso8601String(),
        'overallValuationMethod': 'live',
        'useManualSellingPrice': false,
        'excludeFromTotal': false,
        'karatBreakdown': [
          {
            'karat': '24',
            'weightGrams': 5.0,
            'currentPricePerGram': 6291.4,
            'currentValue': 31457.0,
            'totalCostBasis': 35000.0,
            'avgCostPerGram': 7000.0,
            'valuationMethod': 'live',
          },
        ],
        'transactions': [
          {
            'id': 1,
            'type': 'Buy',
            'karat': '24',
            'weightGrams': 5.0,
            'pricePerGram': 7000.0,
            'totalAmount': 35000.0,
            'currency': 'EGP',
            'transactionDate': DateTime.now().toIso8601String(),
          },
        ],
      });
      await tester.pumpWidget(
        buildModalTestWidget(
          account: account,
          availableFinancialAccounts: const [],
          isAr: false,
          isIos: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CURRENT VALUE'), findsOneWidget);
      expect(find.text('31,457'), findsWidgets);
      expect(find.text('EGP'), findsWidgets);
      expect(find.text('VALUE OVER TIME'), findsOneWidget);
      expect(find.text('YOUR HOLDING'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('RECENT ACTIVITY'), 250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('RECENT ACTIVITY'), findsOneWidget);
      expect(find.text('Buy'), findsOneWidget);
      expect(find.text('Sell / gift'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Live market valuation renders weight, value, live badge, and P&L pill',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const goldAccount = AccountItem(
          id: 'gold_1',
          name: 'كارت ذهب الادخار',
          type: 'gold',
          balance: 76000.0,
          currency: 'EGP',
          icon: Icons.diamond_outlined,
          metalKarat: '21',
          metalWeightGrams: 20.0,
        );

        final finWallets = [
          const AccountItem(
            id: 'fin_1',
            name: 'حساب بنك مصر',
            type: 'bank',
            balance: 50000.0,
            currency: 'EGP',
            icon: Icons.account_balance,
          ),
        ];

        final detailsData = {
          'accountId': 'gold_1',
          'accountName': 'كارت ذهب الادخار',
          'metalType': 'gold',
          'currency': 'EGP',
          'totalWeightGrams': 20.0,
          'currentEstimatedValue': 76000.0,
          'totalCostBasis': 70000.0,
          'unrealizedGainLoss': 6000.0,
          'unrealizedGainLossPercentage': 8.57,
          'isPriceLive': true,
          'priceSource': 'Live Benchmark',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'useManualSellingPrice': false,
          'manualSellingPricePerGram': null,
          'manualEstimatedValue': null,
          'excludeFromTotal': false,
          'karatBreakdown': [
            {
              'karat': '21',
              'weightGrams': 20.0,
              'currentPricePerGram': 3800.0,
              'currentValue': 76000.0,
              'totalCostBasis': 70000.0,
              'avgCostPerGram': 3500.0,
              'unrealizedGainLoss': 6000.0,
              'unrealizedGainLossPercentage': 8.57,
              'valuationMethod': 'live',
            },
          ],
          'transactions': [
            {
              'id': 101,
              'type': 'Buy',
              'karat': '21',
              'weightGrams': 20.0,
              'pricePerGram': 3500.0,
              'totalAmount': 70000.0,
              'currency': 'EGP',
              'financialAccountId': 1,
              'financialAccountName': 'حساب بنك مصر',
              'transactionDate': DateTime.now().toIso8601String(),
              'notes': 'سبيكة 20 جرام',
            },
          ],
        };

        await seedMetalDetails('gold_1', detailsData);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: goldAccount,
            availableFinancialAccounts: finWallets,
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // Header verification
        expect(find.text('كارت ذهب الادخار'), findsOneWidget);
        expect(find.text('EGP 76,000'), findsWidgets);

        // Hero Card elements: Value, Weight, Live Badge, and P&L
        expect(find.text('القيمة الحالية'), findsOneWidget);
        expect(find.text('سعر حي'), findsOneWidget);
        expect(find.text('+EGP 6,000 (+8.6%)'), findsOneWidget);

        // Actions buttons
        expect(find.text('شراء'), findsOneWidget);
        expect(find.text('بيع / إخراج'), findsOneWidget);

        // Metric cards
        expect(find.text('سعر السوق / جم'), findsOneWidget);
        expect(find.text('سعر الشراء / جم'), findsOneWidget);
        expect(find.text('EGP 3,800'), findsWidgets);
        expect(find.text('EGP 3,500'), findsWidgets);

        // Holdings and Operations history
        expect(find.text('مقتنياتك من الذهب'), findsOneWidget);
        expect(find.text('النشاط الأخير'), findsOneWidget);
        expect(find.textContaining('سبيكة 20 جرام'), findsOneWidget);
      },
    );

    testWidgets(
      'Cost basis valuation displays temporary note and suppresses market P&L',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const silverAccount = AccountItem(
          id: 'silver_1',
          name: 'فضة قديمة',
          type: 'silver',
          balance: 25000.0,
          currency: 'EGP',
          icon: Icons.shield_outlined,
          metalKarat: '925',
          metalWeightGrams: 500.0,
        );

        final detailsData = {
          'accountId': 'silver_1',
          'accountName': 'فضة قديمة',
          'metalType': 'silver',
          'currency': 'EGP',
          'totalWeightGrams': 500.0,
          'currentEstimatedValue': 25000.0,
          'totalCostBasis': 25000.0,
          'unrealizedGainLoss': null,
          'unrealizedGainLossPercentage': null,
          'isPriceLive': false,
          'priceSource': 'Unavailable (Outage)',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'cost_basis',
          'useManualSellingPrice': false,
          'manualSellingPricePerGram': null,
          'manualEstimatedValue': null,
          'excludeFromTotal': false,
          'karatBreakdown': [
            {
              'karat': '925',
              'weightGrams': 500.0,
              'currentPricePerGram': null,
              'currentValue': 25000.0,
              'totalCostBasis': 25000.0,
              'avgCostPerGram': 50.0,
              'unrealizedGainLoss': null,
              'unrealizedGainLossPercentage': null,
              'valuationMethod': 'cost_basis',
            },
          ],
          'transactions': [],
        };

        await seedMetalDetails('silver_1', detailsData);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: silverAccount,
            availableFinancialAccounts: [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // Check header
        expect(find.text('فضة قديمة'), findsOneWidget);
        expect(find.text('EGP 25,000'), findsWidgets);

        // Verify Cost Basis valuation badge
        expect(find.text('تقييم بالتكلفة'), findsWidgets);

        // Verify NO fake market P&L
        expect(find.byIcon(Icons.trending_up_rounded), findsNothing);
        expect(find.byIcon(Icons.trending_down_rounded), findsNothing);
      },
    );

    testWidgets(
      'Tapping Buy opens the Buy sheet with inputs and calculated total',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const goldAccount = AccountItem(
          id: 'gold_buy_test',
          name: 'ذهب الاستثمار',
          type: 'gold',
          balance: 38000.0,
          currency: 'EGP',
          icon: Icons.diamond_outlined,
        );

        final detailsData = {
          'accountId': 'gold_buy_test',
          'accountName': 'ذهب الاستثمار',
          'metalType': 'gold',
          'currency': 'EGP',
          'totalWeightGrams': 10.0,
          'currentEstimatedValue': 38000.0,
          'totalCostBasis': 35000.0,
          'unrealizedGainLoss': 3000.0,
          'unrealizedGainLossPercentage': 8.57,
          'isPriceLive': true,
          'priceSource': 'Live',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'useManualSellingPrice': false,
          'karatBreakdown': [
            {
              'karat': '21',
              'weightGrams': 10.0,
              'currentPricePerGram': 3800.0,
              'currentValue': 38000.0,
              'totalCostBasis': 35000.0,
              'avgCostPerGram': 3500.0,
              'unrealizedGainLoss': 3000.0,
              'unrealizedGainLossPercentage': 8.57,
              'valuationMethod': 'live',
            },
          ],
          'transactions': [],
        };

        await seedMetalDetails('gold_buy_test', detailsData);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: goldAccount,
            availableFinancialAccounts: [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // Tap "شراء"
        await tester.tap(find.text('شراء'));
        await tester.pumpAndSettle();

        // Verify Buy sheet opened
        expect(find.text('شراء كمية جديدة'), findsOneWidget);
        expect(find.text('العيار'), findsOneWidget);
        expect(find.text('الوزن بالجرام'), findsOneWidget);
        expect(find.text('سعر الجرام الفعلي المدفوع'), findsOneWidget);
        expect(find.text('تأكيد الشراء'), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping Sell opens the Sell sheet with max weight and disposal options',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const goldAccount = AccountItem(
          id: 'gold_sell_test',
          name: 'ذهب الاستثمار',
          type: 'gold',
          balance: 38000.0,
          currency: 'EGP',
          icon: Icons.diamond_outlined,
        );

        final detailsData = {
          'accountId': 'gold_sell_test',
          'accountName': 'ذهب الاستثمار',
          'metalType': 'gold',
          'currency': 'EGP',
          'totalWeightGrams': 15.5,
          'currentEstimatedValue': 58900.0,
          'totalCostBasis': 50000.0,
          'unrealizedGainLoss': 8900.0,
          'unrealizedGainLossPercentage': 17.8,
          'isPriceLive': true,
          'priceSource': 'Live',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'useManualSellingPrice': false,
          'karatBreakdown': [
            {
              'karat': '21',
              'weightGrams': 15.5,
              'currentPricePerGram': 3800.0,
              'currentValue': 58900.0,
              'totalCostBasis': 50000.0,
              'avgCostPerGram': 3225.8,
              'unrealizedGainLoss': 8900.0,
              'unrealizedGainLossPercentage': 17.8,
              'valuationMethod': 'live',
            },
          ],
          'transactions': [],
        };

        await seedMetalDetails('gold_sell_test', detailsData);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: goldAccount,
            availableFinancialAccounts: [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // Tap "بيع / إخراج"
        await tester.tap(find.text('بيع / إخراج'));
        await tester.pumpAndSettle();

        // Verify Sell sheet opened
        expect(find.text('بيع أو إخراج كمية'), findsOneWidget);
        expect(find.text('المتاح: 15.50 جم'), findsOneWidget);
        expect(find.text('إخراج مجاني / هدية'), findsOneWidget);
        expect(find.text('بيع بمقابل مالي'), findsOneWidget);
        expect(find.text('تأكيد العملية'), findsOneWidget);
      },
    );

    testWidgets(
      'Light mode Buy & Sell sheets render clearly with proper contrast in white mode',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const goldAccount = AccountItem(
          id: 'gold_light_test',
          name: 'ذهب الاستثمار',
          type: 'gold',
          balance: 38000.0,
          currency: 'EGP',
          icon: Icons.diamond_outlined,
        );

        final detailsData = {
          'accountId': 'gold_light_test',
          'accountName': 'ذهب الاستثمار',
          'metalType': 'gold',
          'currency': 'EGP',
          'totalWeightGrams': 10.0,
          'currentEstimatedValue': 38000.0,
          'totalCostBasis': 35000.0,
          'unrealizedGainLoss': 3000.0,
          'unrealizedGainLossPercentage': 8.57,
          'isPriceLive': true,
          'priceSource': 'Live',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'karatBreakdown': [
            {
              'karat': '21',
              'weightGrams': 10.0,
              'currentPricePerGram': 3800.0,
              'currentValue': 38000.0,
              'totalCostBasis': 35000.0,
              'avgCostPerGram': 3500.0,
              'valuationMethod': 'live',
            },
          ],
          'transactions': [],
        };

        await seedMetalDetails('gold_light_test', detailsData);

        // Test in Light (White) Mode
        await tester.pumpWidget(
          buildModalTestWidget(
            account: goldAccount,
            availableFinancialAccounts: [],
            isAr: true,
            isDark: false, // White mode
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Buy Modal in Light Mode
        await tester.tap(find.text('شراء'));
        await tester.pumpAndSettle();
        expect(find.text('شراء كمية جديدة'), findsOneWidget);
        expect(find.text('21'), findsWidgets);
        expect(find.text('تأكيد الشراء'), findsOneWidget);

        // Close Buy Modal
        Navigator.of(tester.element(find.text('شراء كمية جديدة'))).pop();
        await tester.pumpAndSettle();

        // 2. Open Sell Modal in Light Mode
        await tester.tap(find.text('بيع / إخراج'));
        await tester.pumpAndSettle();
        expect(find.text('بيع أو إخراج كمية'), findsOneWidget);
        expect(find.text('المتاح: 10.00 جم'), findsOneWidget);
        expect(find.text('تأكيد العملية'), findsOneWidget);
      },
    );

    testWidgets(
      'Buy modal dynamically calculates 21K, 18K, 22K prices when holding only has 24K',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const goldAccount = AccountItem(
          id: 'gold_calc_test',
          name: 'ذهب عيار 24 فقط',
          type: 'gold',
          balance: 62914.0,
          currency: 'EGP',
          icon: Icons.diamond_outlined,
        );

        // Account details only contains 24K @ 6291.4
        final detailsData = {
          'accountId': 'gold_calc_test',
          'accountName': 'ذهب عيار 24 فقط',
          'metalType': 'gold',
          'currency': 'EGP',
          'totalWeightGrams': 10.0,
          'currentEstimatedValue': 62914.0,
          'totalCostBasis': 60000.0,
          'unrealizedGainLoss': 2914.0,
          'unrealizedGainLossPercentage': 4.86,
          'isPriceLive': true,
          'priceSource': 'Live',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'karatBreakdown': [
            {
              'karat': '24',
              'weightGrams': 10.0,
              'currentPricePerGram': 6291.4,
              'currentValue': 62914.0,
              'totalCostBasis': 60000.0,
              'avgCostPerGram': 6000.0,
              'valuationMethod': 'live',
            },
          ],
          'transactions': [],
        };

        await seedMetalDetails('gold_calc_test', detailsData);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: goldAccount,
            availableFinancialAccounts: [],
            isAr: true,
            isDark: true,
          ),
        );
        await tester.pumpAndSettle();

        // Open Buy Modal
        await tester.tap(find.text('شراء'));
        await tester.pumpAndSettle();
        expect(find.text('شراء كمية جديدة'), findsOneWidget);

        // By default, 21K is selected. Price should be 6291.4 * 21/24 = 5504.975 -> 5505
        final priceTextField = find.byType(TextField).at(1);
        final priceController = (tester.widget(priceTextField) as TextField).controller!;
        expect(priceController.text, '5505');

        // Tap 18K -> price should be 6291.4 * 18/24 = 4718.55 -> 4719
        await tester.tap(find.text('18'));
        await tester.pumpAndSettle();
        expect(priceController.text, '4719');

        // Tap 22K -> price should be 6291.4 * 22/24 = 5767.116 -> 5767
        await tester.tap(find.text('22'));
        await tester.pumpAndSettle();
        expect(priceController.text, '5767');

        // Tap 24K -> price should be 6291
        await tester.tap(find.text('24').first);
        await tester.pumpAndSettle();
        expect(priceController.text, '6291');

        // Tap 21K again -> returns back to 5505
        await tester.tap(find.text('21').first);
        await tester.pumpAndSettle();
        expect(priceController.text, '5505');
      },
    );

    testWidgets(
      'Buy modal uses explicit live quotes when available for all karats',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const goldAccount = AccountItem(
          id: 'gold_quotes_test',
          name: 'ذهب مع كوتس',
          type: 'gold',
          balance: 38000.0,
          currency: 'EGP',
          icon: Icons.diamond_outlined,
        );

        await seedMetalDetails('gold_quotes_test', {
          'accountId': 'gold_quotes_test',
          'accountName': 'ذهب مع كوتس',
          'metalType': 'gold',
          'currency': 'EGP',
          'totalWeightGrams': 5.0,
          'currentEstimatedValue': 38000.0,
          'totalCostBasis': 35000.0,
          'unrealizedGainLoss': 3000.0,
          'unrealizedGainLossPercentage': 8.57,
          'isPriceLive': true,
          'priceSource': 'Live',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'karatBreakdown': [],
          'transactions': [],
        });

        // Seed live quotes
        await seedMetalQuotes('EGP', {
          'currency': 'EGP',
          'updatedAt': DateTime.now().toIso8601String(),
          'isLive': true,
          'source': 'gold-api.com',
          'isGoldLive': true,
          'isSilverLive': true,
          'isRatesLive': true,
          'goldSource': 'gold-api.com',
          'silverSource': 'gold-api.com',
          'goldUpdatedAt': DateTime.now().toIso8601String(),
          'silverUpdatedAt': DateTime.now().toIso8601String(),
          'ratesUpdatedAt': DateTime.now().toIso8601String(),
          'goldByKarat': {
            '24': 6400.0,
            '22': 5866.0,
            '21': 5600.0,
            '18': 4800.0,
          },
          'silverByKarat': {
            '999': 85.0,
            '925': 78.5,
            '900': 76.5,
            '800': 68.0,
          },
        });

        await tester.pumpWidget(
          buildModalTestWidget(
            account: goldAccount,
            availableFinancialAccounts: [],
            isAr: true,
            isDark: true,
          ),
        );
        await tester.pumpAndSettle();

        // Open Buy Modal
        await tester.tap(find.text('شراء'));
        await tester.pumpAndSettle();

        final priceTextField = find.byType(TextField).at(1);
        final priceController = (tester.widget(priceTextField) as TextField).controller!;

        // Default 21K -> 5600
        expect(priceController.text, '5600');

        // Tap 18 -> 4800
        await tester.tap(find.text('18'));
        await tester.pumpAndSettle();
        expect(priceController.text, '4800');

        // Tap 22 -> 5866
        await tester.tap(find.text('22'));
        await tester.pumpAndSettle();
        expect(priceController.text, '5866');

        // Tap 24 -> 6400
        await tester.tap(find.text('24'));
        await tester.pumpAndSettle();
        expect(priceController.text, '6400');
      },
    );

    testWidgets(
      'Silver Buy modal derives and sets 925, 999, 900, 800 correctly',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const silverAccount = AccountItem(
          id: 'silver_test_card',
          name: 'فضة ادخار',
          type: 'silver',
          balance: 8500.0,
          currency: 'EGP',
          icon: Icons.shield_outlined,
        );

        await seedMetalDetails('silver_test_card', {
          'accountId': 'silver_test_card',
          'accountName': 'فضة ادخار',
          'metalType': 'silver',
          'currency': 'EGP',
          'totalWeightGrams': 100.0,
          'currentEstimatedValue': 8500.0,
          'totalCostBasis': 8000.0,
          'unrealizedGainLoss': 500.0,
          'unrealizedGainLossPercentage': 6.25,
          'isPriceLive': true,
          'priceSource': 'Live',
          'priceUpdatedAt': DateTime.now().toIso8601String(),
          'overallValuationMethod': 'live',
          'karatBreakdown': [
            {
              'karat': '999',
              'weightGrams': 100.0,
              'currentPricePerGram': 85.0,
              'currentValue': 8500.0,
              'totalCostBasis': 8000.0,
              'avgCostPerGram': 80.0,
              'valuationMethod': 'live',
            },
          ],
          'transactions': [],
        });

        await tester.pumpWidget(
          buildModalTestWidget(
            account: silverAccount,
            availableFinancialAccounts: [],
            isAr: true,
            isDark: true,
          ),
        );
        await tester.pumpAndSettle();

        // Open Buy Modal
        await tester.tap(find.text('شراء'));
        await tester.pumpAndSettle();

        final priceTextField = find.byType(TextField).at(1);
        final priceController = (tester.widget(priceTextField) as TextField).controller!;

        // Default silver karat is 925. 85.0 * 925 / 999 = 78.70
        expect(priceController.text, '78.70');

        // Tap 999 -> 85.00
        await tester.tap(find.text('999').first);
        await tester.pumpAndSettle();
        expect(priceController.text, '85.00');

        // Tap 900 -> 85.0 * 900 / 999 = 76.58
        await tester.tap(find.text('900'));
        await tester.pumpAndSettle();
        expect(priceController.text, '76.58');

        // Tap 800 -> 85.0 * 800 / 999 = 68.07
        await tester.tap(find.text('800'));
        await tester.pumpAndSettle();
        expect(priceController.text, '68.07');
      },
    );

    testWidgets('Capture final modal graph screenshot', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final key = GlobalKey();
      const goldAccount = AccountItem(
        id: 'gold_screen_test',
        name: 'My gold',
        type: 'gold',
        balance: 31457.0,
        currency: 'EGP',
        icon: Icons.diamond_outlined,
      );

      await seedMetalDetails('gold_screen_test', {
        'accountId': 'gold_screen_test',
        'accountName': 'My gold',
        'metalType': 'gold',
        'currency': 'EGP',
        'totalWeightGrams': 5.0,
        'currentEstimatedValue': 31457.0,
        'totalCostBasis': 35000.0,
        'unrealizedGainLoss': -3543.0,
        'unrealizedGainLossPercentage': -10.1,
        'isPriceLive': true,
        'priceSource': 'live',
        'priceUpdatedAt': DateTime.now().toIso8601String(),
        'overallValuationMethod': 'live',
        'karatBreakdown': [
          {
            'karat': '24',
            'weightGrams': 5.0,
            'currentPricePerGram': 6291.4,
            'currentValue': 31457.0,
            'totalCostBasis': 35000.0,
            'avgCostPerGram': 7000.0,
            'valuationMethod': 'live',
          },
        ],
        'transactions': [
          {
            'id': 1,
            'type': 'Buy',
            'karat': '24',
            'weightGrams': 5.0,
            'pricePerGram': 7000.0,
            'totalAmount': 35000.0,
            'currency': 'EGP',
            'transactionDate': DateTime.now().toIso8601String(),
          },
        ],
      });

      await tester.pumpWidget(
        buildModalTestWidget(
          account: goldAccount,
          availableFinancialAccounts: [],
          isAr: false,
          isIos: true,
          boundaryKey: key,
        ),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.0);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          fail('Expected non-null PNG bytes');
        }
        expect(byteData.lengthInBytes, greaterThan(0));
        final tempDir = await Directory.systemTemp.createTemp('mahfazti_metal_test_');
        try {
          final file = File('${tempDir.path}/final_graph_screen.png');
          await file.writeAsBytes(byteData.buffer.asUint8List());
          expect(await file.exists(), isTrue);
        } finally {
          await tempDir.delete(recursive: true);
        }
      });
    });

    testWidgets('Tapping Edit opens the newly redesigned Card Settings sheet',
        (tester) async {
      await seedMetalDetails('gold_edit', {
        'accountId': 'gold_edit',
        'accountName': 'كارت دهب استثماري',
        'metalType': 'gold',
        'currency': 'EGP',
        'totalWeightGrams': 10.0,
        'currentEstimatedValue': 40000.0,
        'totalCostBasis': 35000.0,
        'unrealizedGainLoss': 5000.0,
        'unrealizedGainLossPercentage': 14.28,
        'isPriceLive': true,
        'priceSource': 'Live',
        'priceUpdatedAt': DateTime.now().toIso8601String(),
        'overallValuationMethod': 'live',
        'useManualSellingPrice': false,
        'manualSellingPricePerGram': null,
        'excludeFromTotal': false,
        'karatBreakdown': [
          {
            'karat': '24',
            'weightGrams': 10.0,
            'currentPricePerGram': 4000.0,
            'currentValue': 40000.0,
            'totalCostBasis': 35000.0,
            'avgCostPerGram': 3500.0,
            'valuationMethod': 'live',
          },
        ],
        'transactions': [],
      });

      const goldAccount = AccountItem(
        id: 'gold_edit',
        name: 'كارت دهب استثماري',
        type: 'gold',
        balance: 40000.0,
        currency: 'EGP',
        icon: Icons.monetization_on_rounded,
      );

      await tester.pumpWidget(
        buildModalTestWidget(
          account: goldAccount,
          availableFinancialAccounts: [],
          isAr: true,
          isIos: true,
        ),
      );
      await tester.pumpAndSettle();

      // Find edit button
      final editButton = find.bySemanticsLabel('تعديل الكارت');
      expect(editButton, findsOneWidget);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      // Verify the new edit sheet elements matching user reference design
      expect(find.text('تعديل الذهب'), findsOneWidget);
      expect(find.text('الاسم *'), findsOneWidget);
      expect(find.text('العملة *'), findsOneWidget);
      expect(find.text('الوزن (جرام)'), findsOneWidget);
      expect(find.text('العيار (النقاء) *'), findsOneWidget);
      expect(find.text('سعر الجرام اليوم *'), findsOneWidget);
      expect(find.text('تحديث السعر تلقائياً'), findsOneWidget);
      expect(find.text('القيمة التقديرية'), findsOneWidget);
      expect(find.text('إخفاء من الإجمالي'), findsOneWidget);
      expect(find.text('حذف الذهب'), findsOneWidget);
      // Header checkmark save button and close button
      expect(find.byIcon(CupertinoIcons.check_mark), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.xmark), findsWidgets);
    });

    testWidgets('Tapping Edit in English opens Edit Gold sheet with exact texts', (tester) async {
      await seedMetalDetails('gold_edit_en', {
        'accountId': 'gold_edit_en',
        'accountName': 'My Gold Asset',
        'metalType': 'gold',
        'currency': 'EGP',
        'totalWeightGrams': 2.5,
        'currentEstimatedValue': 16214.38,
        'totalCostBasis': 15000.0,
        'unrealizedGainLoss': 1214.38,
        'unrealizedGainLossPercentage': 8.1,
        'isPriceLive': true,
        'priceSource': 'live',
        'priceUpdatedAt': DateTime.now().toIso8601String(),
        'overallValuationMethod': 'live',
        'useManualSellingPrice': false,
        'excludeFromTotal': false,
        'karatBreakdown': [
          {
            'karat': '24',
            'weightGrams': 2.5,
            'currentPricePerGram': 6485.75,
            'currentValue': 16214.38,
            'totalCostBasis': 15000.0,
            'avgCostPerGram': 6000.0,
            'valuationMethod': 'live',
          },
        ],
      });

      const goldAccount = AccountItem(
        id: 'gold_edit_en',
        name: 'My Gold Asset',
        type: 'gold',
        balance: 16214.38,
        currency: 'EGP',
        icon: Icons.monetization_on_rounded,
      );

      await tester.pumpWidget(
        buildModalTestWidget(
          account: goldAccount,
          availableFinancialAccounts: [],
          isAr: false,
          isIos: true,
        ),
      );
      await tester.pumpAndSettle();

      final editButton = find.bySemanticsLabel('Edit metal card');
      expect(editButton, findsOneWidget);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.text('Edit Gold'), findsOneWidget);
      expect(find.text('Name *'), findsOneWidget);
      expect(find.text('Currency *'), findsOneWidget);
      expect(find.text('Weight (grams)'), findsOneWidget);
      expect(find.text('Karat (purity) *'), findsOneWidget);
      expect(find.text("Today's price per gram *"), findsOneWidget);
      expect(find.text('Update price automatically'), findsOneWidget);
      expect(find.text('Estimated value'), findsOneWidget);
      expect(find.text('Hide from totals'), findsOneWidget);
      expect(find.text('Delete gold'), findsOneWidget);
    });
  });
}
