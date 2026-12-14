import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/services/push_notification_service.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/asset_account_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/asset_valuation_reminder_handler.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> seedAccount(
    AccountItem account, {
    List<AccountItem>? others,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final all = [account, ...?others];
    await prefs.setString(
      'wallet_custom_accounts_guest',
      jsonEncode(all.map((a) => a.toJson()).toList()),
    );
  }

  Widget buildModalTestWidget({
    required AccountItem account,
    required List<AccountItem> availableFinancialAccounts,
    bool isAr = true,
  }) {
    return MaterialApp(
      locale: Locale(isAr ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: AssetAccountDetailsModal(
          account: account,
          availableFinancialAccounts: availableFinancialAccounts,
          onAccountUpdated: () {},
          onAccountDeleted: () {},
        ),
      ),
    );
  }

  group('AssetAccountDetailsModal UI & Actions', () {
    testWidgets(
      'Car details: renders valuation, operating summary, and 4 dedicated buttons',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const car = AccountItem(
          id: 'car_1',
          name: 'ميكروباص خط المرج',
          type: 'investment',
          propertyCategory: 'car',
          balance: 450000.0,
          purchasePrice: 420000.0,
          hasExplicitPurchasePrice: true,
          icon: Icons.directions_car_rounded,
          currency: 'EGP',
        );

        final finWallets = [
          const AccountItem(
            id: 'fin_1',
            name: 'المحفظة الرئيسية',
            type: 'cash',
            balance: 25000.0,
            icon: Icons.wallet,
          ),
        ];

        await seedAccount(car, others: finWallets);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: car,
            availableFinancialAccounts: finWallets,
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify header
        expect(find.text('ميكروباص خط المرج'), findsOneWidget);
        expect(find.text('سيارة'), findsOneWidget);
        expect(find.text('EGP'), findsWidgets);

        // 2. Verify Hero Valuation Card
        expect(find.text('القيمة السوقية الحالية'), findsOneWidget);
        expect(find.text('450,000'), findsOneWidget);
        expect(find.text('سعر الشراء الأساسي'), findsOneWidget);
        expect(find.text('420,000 EGP'), findsWidgets);
        expect(
          find.textContaining('+30,000 EGP'),
          findsOneWidget,
        ); // Value difference

        // 3. Verify Operating Summary Card
        expect(find.text('إيرادات ومصروفات التشغيل'), findsOneWidget);
        expect(find.text('الإيرادات'), findsOneWidget);
        expect(find.text('المصروفات'), findsOneWidget);
        expect(find.text('صافي التشغيل'), findsOneWidget);

        // 4. Verify Capital Movements Card
        expect(find.text('حركة رأس المال والتمويل'), findsOneWidget);

        // 4. Verify the 5 scrollable action buttons for Car:
        // أضف عملية · إيداع · سحب · تسجيل القيمة · المزيد
        expect(find.text('أضف عملية'), findsOneWidget);
        expect(find.text('إيداع'), findsOneWidget);
        expect(find.text('سحب'), findsOneWidget);
        expect(find.text('تسجيل القيمة'), findsOneWidget);
        expect(find.text('المزيد'), findsOneWidget);
      },
    );

    testWidgets(
      'Money Market Fund details: renders fund metrics and 4 dedicated buttons (Top up · Withdraw · حدّث القيمة · المزيد)',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const fund = AccountItem(
          id: 'fund_1',
          name: 'صندوق يوميتي كاش',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 120000.0,
          purchasePrice: 100000.0,
          annualYieldRate: 22.0,
          icon: Icons.pie_chart_rounded,
          currency: 'EGP',
        );

        await seedAccount(fund);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: fund,
            availableFinancialAccounts: const [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify header & category badge
        expect(find.text('صندوق يوميتي كاش'), findsOneWidget);
        expect(find.text('صندوق نقدي (MMF)'), findsOneWidget);

        // 2. Verify fund metrics and estimate yield badge
        expect(find.text('تفاصيل صندوق الاستثمار النقدي'), findsOneWidget);
        expect(find.text('22.0% عائد تقديري'), findsOneWidget);

        // 3. Verify the 4 dedicated buttons for MMF:
        // إيداع · سحب · حدّث القيمة · المزيد
        expect(find.text('إيداع'), findsOneWidget);
        expect(find.text('سحب'), findsOneWidget);
        expect(find.text('حدّث القيمة'), findsOneWidget);
        expect(find.text('المزيد'), findsOneWidget);

        // Ensure "سجّل إيراد" and "سجّل مصروف" are NOT rendered for MMF
        expect(find.text('سجّل إيراد'), findsNothing);
        expect(find.text('سجّل مصروف'), findsNothing);
      },
    );

    testWidgets(
      'Business details: renders operating summary and action buttons with Add Capital in More',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const biz = AccountItem(
          id: 'biz_1',
          name: 'صالون الحلاقة الرجالي',
          type: 'investment',
          propertyCategory: 'business',
          balance: 200000.0,
          purchasePrice: 180000.0,
          icon: Icons.storefront_rounded,
          currency: 'EGP',
        );

        await seedAccount(biz);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: biz,
            availableFinancialAccounts: const [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify 5 scrollable buttons: أضف عملية · إيداع · سحب · تسجيل القيمة · المزيد
        expect(find.text('أضف عملية'), findsOneWidget);
        expect(find.text('إيداع'), findsOneWidget);
        expect(find.text('سحب'), findsOneWidget);
        expect(find.text('تسجيل القيمة'), findsOneWidget);
        expect(find.text('المزيد'), findsOneWidget);

        // 2. Tap "المزيد" to open more sheet
        await tester.tap(find.text('المزيد'));
        await tester.pumpAndSettle();

        // Verify Business-specific actions inside More:
        // أضف رأس مال · اسحب للمحفظة · بِع الأصل / المشروع · تعديل الأصل · حذف الأصل
        expect(find.text('أضف رأس مال'), findsOneWidget);
        expect(find.text('اسحب للمحفظة'), findsOneWidget);
        expect(find.text('بِع الأصل / المشروع'), findsOneWidget);
        expect(find.text('تعديل الأصل'), findsOneWidget);
        expect(find.text('حذف الأصل'), findsOneWidget);
      },
    );

    testWidgets('Delete Asset shows 3-choice alert', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const apt = AccountItem(
        id: 'apt_del',
        name: 'شقة العاصمة الإدارية',
        type: 'investment',
        propertyCategory: 'apartment',
        balance: 2500000.0,
        icon: Icons.apartment_rounded,
        currency: 'EGP',
      );

      await seedAccount(apt);

      await tester.pumpWidget(
        buildModalTestWidget(
          account: apt,
          availableFinancialAccounts: const [],
          isAr: true,
        ),
      );
      await tester.pumpAndSettle();

      // Tap "المزيد"
      await tester.tap(find.text('المزيد'));
      await tester.pumpAndSettle();

      // Tap "حذف الأصل"
      await tester.tap(find.text('حذف الأصل'));
      await tester.pumpAndSettle();

      // Verify the 3 choices:
      // 1. انقل قيمته إلى المحفظة الافتراضية ثم احذف
      // 2. اختفى، احذفه فقط
      // 3. إلغاء
      expect(
        find.text('انقل قيمته إلى المحفظة الافتراضية ثم احذف'),
        findsOneWidget,
      );
      expect(find.text('اختفى، احذفه فقط'), findsOneWidget);
      expect(find.text('إلغاء'), findsOneWidget);
    });

    testWidgets(
      'Deep-linking initialAction: "valuation" opens update valuation sheet immediately',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const car = AccountItem(
          id: 'car_deep',
          name: 'مرسيدس E200',
          type: 'investment',
          propertyCategory: 'car',
          balance: 3500000.0,
          purchasePrice: 3200000.0,
          icon: Icons.directions_car_rounded,
          currency: 'EGP',
        );

        await seedAccount(car);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: AssetAccountDetailsModal(
                account: car,
                availableFinancialAccounts: const [],
                initialAction: 'valuation',
                onAccountUpdated: () {},
                onAccountDeleted: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify the valuation sheet opened directly
        expect(find.text('تسجيل القيمة'), findsAtLeastNWidgets(2));
        expect(find.text('كم تساوي قيمته الآن؟'), findsOneWidget);
        expect(find.text('3,500,000 EGP'), findsWidgets);
      },
    );

    testWidgets('Valuation opens directly without asset details', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const car = AccountItem(
        id: 'direct_valuation_car',
        name: 'سيارتي',
        type: 'investment',
        propertyCategory: 'car',
        balance: 200000,
        icon: Icons.directions_car_rounded,
        currency: 'EGP',
      );
      await seedAccount(car);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => AssetAccountDetailsModal.showValuationSheet(
                  context,
                  account: car,
                  onAccountUpdated: () async {},
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('كم تساوي قيمته الآن؟'), findsOneWidget);
      expect(find.text('200,000 EGP'), findsOneWidget);
      expect(find.byType(AssetAccountDetailsModal), findsNothing);
    });

    testWidgets(
      'Deep-linking initialAction: "edit" opens the asset edit sheet',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const car = AccountItem(
          id: 'car_edit',
          name: 'سيارتي',
          type: 'investment',
          propertyCategory: 'car',
          balance: 200000,
          purchasePrice: 180000,
          icon: Icons.directions_car_rounded,
          currency: 'EGP',
        );
        await seedAccount(car);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: AssetAccountDetailsModal(
                account: car,
                availableFinancialAccounts: const [],
                initialAction: 'edit',
                onAccountUpdated: () {},
                onAccountDeleted: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('إعدادات الأصل'), findsOneWidget);
        expect(find.text('اسم الأصل'), findsOneWidget);
      },
    );

    testWidgets(
      'Visual Separation: 3 financial cards clearly separated with distinct explanatory headers',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const biz = AccountItem(
          id: 'biz_sep',
          name: 'مطعم ومشويات الهدى',
          type: 'investment',
          propertyCategory: 'business',
          balance: 1000000.0,
          purchasePrice: 900000.0,
          icon: Icons.storefront_rounded,
          currency: 'EGP',
        );

        await seedAccount(biz);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: biz,
            availableFinancialAccounts: const [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        // Card 1: Asset Valuation
        expect(find.text('القيمة السوقية الحالية'), findsOneWidget);
        expect(find.text('رأس المال المستثمر'), findsOneWidget);
        expect(find.text('فرق القيمة'), findsOneWidget);

        // Card 2: Operating Performance
        expect(find.text('إيرادات ومصروفات التشغيل'), findsOneWidget);
        expect(
          find.text(
            'إيرادات ومصروفات ناتجة عن تشغيل الأصل، ترتبط بالحسابات المالية ولا تُغيّر قيمته السوقية.',
          ),
          findsOneWidget,
        );

        // Card 3: Capital Movements
        expect(find.text('حركة رأس المال والتمويل'), findsOneWidget);
        expect(
          find.text(
            'الأموال المحولة بين الحسابات المالية والأصل (رأس مال مستثمر أو مسترد)، ومستقلة تمامًا عن إيرادات ومصروفات التشغيل.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Asset Operating Income/Expense sheet: auto-selects default wallet, shows Transfer-style direction, and switches Income <-> Expense',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const apt = AccountItem(
          id: 'apt_1',
          name: 'شقة التجمع',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 2500000.0,
          purchasePrice: 2000000.0,
          icon: Icons.apartment_rounded,
          currency: 'EGP',
        );
        const secondaryWallet = AccountItem(
          id: '10',
          name: 'فودافون كاش',
          type: 'ewallet',
          balance: 5000.0,
          icon: Icons.phone_android_rounded,
          currency: 'EGP',
          isMain: false,
        );
        const mainWallet = AccountItem(
          id: '20',
          name: 'محفظة رئيسية',
          type: 'bank',
          balance: 40000.0,
          icon: Icons.account_balance_rounded,
          currency: 'EGP',
          isMain: true,
        );

        await seedAccount(apt, others: const [secondaryWallet, mainWallet]);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: AssetAccountDetailsModal(
                account: apt,
                availableFinancialAccounts: const [secondaryWallet, mainWallet],
                initialAction: 'income',
                onAccountUpdated: () {},
                onAccountDeleted: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Should auto-select mainWallet and show Income direction in RTL: Asset (right) -> Wallet (left)
        final incomeArrow = find.byIcon(Icons.arrow_forward_rounded);
        expect(incomeArrow, findsOneWidget);
        final flowRowFinder = find.ancestor(
          of: incomeArrow,
          matching: find.byType(Row),
        );
        final assetInFlow = find.descendant(
          of: flowRowFinder,
          matching: find.text('شقة التجمع'),
        );
        final walletInFlow = find.descendant(
          of: flowRowFinder,
          matching: find.text('محفظة رئيسية'),
        );
        expect(
          tester.getCenter(assetInFlow).dx,
          greaterThan(tester.getCenter(walletInFlow).dx),
        );
        expect(find.text('عنوان المعاملة'), findsOneWidget);
        expect(find.text('إيجار شهري'), findsWidgets);
        expect(find.text('الوصف أو الملاحظة'), findsNothing);
        expect(find.text('تحويل'), findsNothing);

        // Switch to Expense tab and verify RTL direction flips: Wallet (right) -> Asset (left)
        await tester.tap(find.text('صرف'));
        await tester.pumpAndSettle();

        expect(
          tester.getCenter(walletInFlow).dx,
          greaterThan(tester.getCenter(assetInFlow).dx),
        );
      },
    );

    testWidgets('Operating income opens directly without asset details', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const car = AccountItem(
        id: 'direct_car',
        name: 'سيارتي',
        type: 'investment',
        propertyCategory: 'car',
        balance: 200000,
        icon: Icons.directions_car_rounded,
        currency: 'EGP',
      );
      await seedAccount(car);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () =>
                    AssetAccountDetailsModal.showOperatingTransactionSheet(
                      context,
                      account: car,
                      availableFinancialAccounts: const [],
                      initialIsIncome: true,
                      onAccountUpdated: () async {},
                    ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('عنوان المعاملة'), findsOneWidget);
      expect(find.text('القيمة السوقية الحالية'), findsNothing);
    });

    testWidgets(
      'Cross-currency Asset Operating sheet: editable converted amount, reversed expense direction, and manual fallback',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const usdApt = AccountItem(
          id: 'usd_apt_1',
          name: 'US Apartment',
          type: 'investment',
          propertyCategory: 'apartment',
          balance: 100000.0,
          purchasePrice: 90000.0,
          icon: Icons.apartment_rounded,
          currency: 'USD',
        );
        const egpWallet = AccountItem(
          id: '21',
          name: 'EGP Bank',
          type: 'bank',
          balance: 50000.0,
          icon: Icons.account_balance_rounded,
          currency: 'EGP',
          isMain: true,
        );

        double? submittedRate;
        double? submittedAmount;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    HomeTab.showAssetOperatingTransactionSheet(
                      ctx,
                      assetAccount: usdApt,
                      availableFinancialAccounts: const [egpWallet],
                      currency: 'USD',
                      initialType: TransactionType.income,
                      fetchExchangeRate: (from, to) async =>
                          (from == 'USD' && to == 'EGP')
                          ? 55.0
                          : ((from == 'EGP' && to == 'USD') ? 1 / 55 : null),
                      onSubmit:
                          ({
                            required isIncome,
                            required amount,
                            required title,
                            required note,
                            required date,
                            required financialAccountId,
                            required exchangeRate,
                          }) async {
                            submittedAmount = amount;
                            submittedRate = exchangeRate;
                          },
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        // Hidden before entering an amount > 0
        expect(find.text("You'll receive (EGP)"), findsNothing);

        // Enter 100 USD: the wallet amount appears only after the source amount.
        final textFields = find.byType(TextField);
        await tester.enterText(textFields.first, '100');
        await tester.pumpAndSettle();

        expect(find.text("You'll receive (EGP)"), findsOneWidget);
        final convertedField = find.byKey(
          const ValueKey('asset_converted_amount'),
        );
        expect(
          tester.widget<AppAdaptiveTextField>(convertedField).controller.text,
          '5,500',
        );
        expect(find.text('1 USD = 55 EGP'), findsOneWidget);
        expect(find.text(' · market'), findsOneWidget);
        expect(find.text('Use market rate'), findsNothing);

        // An actual receipt can differ from the market quote; edit its amount.
        await tester.enterText(convertedField, '6000');
        await tester.pumpAndSettle();
        expect(find.text('1 USD = 60 EGP'), findsOneWidget);
        expect(find.text(' · custom'), findsOneWidget);
        expect(find.text('Use market rate'), findsOneWidget);
        expect(find.text('100'), findsOneWidget);

        await tester.tap(find.text('Use market rate'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AppAdaptiveTextField>(convertedField).controller.text,
          '5,500',
        );
        expect(find.text('1 USD = 55 EGP'), findsOneWidget);
        expect(find.text(' · market'), findsOneWidget);
        expect(find.text('Use market rate'), findsNothing);

        await tester.enterText(convertedField, '6000');
        await tester.pumpAndSettle();

        // The asset ledger keeps USD 100; the wallet receives EGP 6,000.
        await tester.tap(find.byIcon(Icons.check_rounded));
        await tester.pumpAndSettle();

        expect(submittedAmount, 100.0);
        expect(submittedRate, 60.0);

        // Expense reverses the quote: the top amount is EGP, the field is USD.
        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Expense'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '900');
        await tester.pumpAndSettle();
        expect(find.text('Equivalent (USD)'), findsOneWidget);
        expect(
          tester
              .widget<AppAdaptiveTextField>(
                find.byKey(const ValueKey('asset_converted_amount')),
              )
              .controller
              .text,
          '16.36',
        );
        expect(find.textContaining('1 EGP ='), findsOneWidget);
        await tester.tap(find.byIcon(Icons.check_rounded));
        await tester.pumpAndSettle();
        expect(submittedAmount, 16.36);
        expect(submittedRate, closeTo(900 / 16.36, 0.000001));

        // Test unavailable exchange rate: hidden until amount entered, then shows warning
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    HomeTab.showAssetOperatingTransactionSheet(
                      ctx,
                      assetAccount: usdApt,
                      availableFinancialAccounts: const [egpWallet],
                      currency: 'USD',
                      initialType: TransactionType.expense,
                      fetchExchangeRate: (_, _) async => null,
                      onSubmit:
                          ({
                            required isIncome,
                            required amount,
                            required title,
                            required note,
                            required date,
                            required financialAccountId,
                            required exchangeRate,
                          }) async {
                            submittedAmount = amount;
                            submittedRate = exchangeRate;
                          },
                    );
                  },
                  child: const Text('Open Unavailable'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Unavailable'));
        await tester.pumpAndSettle();

        expect(find.text('Equivalent (USD)'), findsNothing);

        await tester.enterText(find.byType(TextField).first, '900');
        await tester.pumpAndSettle();

        expect(find.text('Equivalent (USD)'), findsOneWidget);
        expect(
          find.text('Rate unavailable — enter the amount yourself'),
          findsOneWidget,
        );
        final expenseConvertedField = find.byKey(
          const ValueKey('asset_converted_amount'),
        );
        await tester.enterText(expenseConvertedField, '16');
        await tester.pumpAndSettle();
        expect(find.text('1 EGP = 0.01777778 USD'), findsOneWidget);
        expect(find.text(' · custom'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.check_rounded));
        await tester.pumpAndSettle();
        expect(submittedAmount, 16.0);
        expect(submittedRate, 56.25);
      },
    );

    testWidgets(
      'Sell Asset sheet: shows FX proceeds preview, missing cost basis notice, and requires confirmation before selling',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const usdCar = AccountItem(
          id: 'sell_usd_car',
          name: 'SUV USD',
          type: 'investment',
          propertyCategory: 'car',
          balance: 20000.0,
          icon: Icons.directions_car_rounded,
          currency: 'USD',
        );
        const egpWallet = AccountItem(
          id: '101',
          name: 'Main EGP Wallet',
          type: 'cash',
          balance: 5000.0,
          icon: Icons.wallet,
          currency: 'EGP',
          isMain: true,
        );
        await seedAccount(usdCar, others: [egpWallet]);

        var updatedCalled = false;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    AssetAccountDetailsModal.showSellAssetSheet(
                      ctx,
                      account: usdCar,
                      availableFinancialAccounts: const [egpWallet],
                      purchaseBasis: null,
                      hasReliableCostBasis: false,
                      currentValue: 20000.0,
                      fetchExchangeRate: (from, to) async => 50.0,
                      onAccountUpdated: () async {
                        updatedCalled = true;
                      },
                    );
                  },
                  child: const Text('Open Sell Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sell Sheet'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Purchase price / cost basis not recorded — realized profit/loss unavailable.',
          ),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextField).first, '25000');
        await tester.pumpAndSettle();

        expect(find.text('Amount entering wallet'), findsOneWidget);
        expect(find.text('1 USD = 50 EGP'), findsOneWidget);
        expect(find.text('E£ 1,250,000'), findsOneWidget);

        // Tap Sell CTA -> confirmation dialog opens; sale must NOT run yet
        await tester.tap(find.text('Sell'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Asset Sale'), findsOneWidget);
        expect(updatedCalled, isFalse);

        // Tap Sell in confirmation dialog -> now executes
        await tester.tap(find.text('Sell').last);
        await tester.pumpAndSettle();
        expect(updatedCalled, isTrue);
      },
    );

    testWidgets(
      'Delete Asset alert displays explicit value & main wallet name and blocks zero-value transfer',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const carZero = AccountItem(
          id: 'car_zero',
          name: 'Empty Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 0.0,
          icon: Icons.directions_car_rounded,
          currency: 'EGP',
        );
        const mainWallet = AccountItem(
          id: 'main_1',
          name: 'Main Wallet',
          type: 'cash',
          balance: 1000.0,
          icon: Icons.wallet,
          currency: 'EGP',
          isMain: true,
        );
        await seedAccount(carZero, others: [mainWallet]);

        var deletedCalled = false;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: AssetAccountDetailsModal(
                account: carZero,
                availableFinancialAccounts: const [mainWallet],
                onAccountUpdated: () {},
                onAccountDeleted: () {
                  deletedCalled = true;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Asset'));
        await tester.pumpAndSettle();

        expect(
          find.text('Transfer E£ 0 to Main Wallet then delete'),
          findsOneWidget,
        );
        expect(find.text('Gone, delete only'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);

        // Zero value transfer must be blocked without deleting
        await tester.tap(find.text('Transfer E£ 0 to Main Wallet then delete'));
        await tester.pumpAndSettle();
        expect(deletedCalled, isFalse);
      },
    );

    testWidgets(
      'Archived Sold Asset opens in read-only mode with status badge, sale summary, and hidden mutating actions',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final soldCar = AccountItem(
          id: 'sold_car_ro',
          name: 'Sold BMW',
          type: 'investment',
          propertyCategory: 'car',
          balance: 0.0,
          purchasePrice: 500000.0,
          hasExplicitPurchasePrice: true,
          status: 'sold',
          soldDate: DateTime(2026, 4, 10),
          soldPrice: 650000.0,
          archivedAt: DateTime(2026, 4, 10),
          icon: Icons.directions_car_rounded,
          currency: 'EGP',
        );
        await seedAccount(soldCar);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: soldCar,
            availableFinancialAccounts: const [],
            isAr: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sold'), findsOneWidget);
        expect(find.text('Archived asset — read-only history'), findsOneWidget);
        expect(find.text('Sale price'), findsOneWidget);
        expect(find.text('E£ 650,000'), findsWidgets);
        expect(find.text('Realized profit / loss'), findsOneWidget);
        expect(find.text('+E£ 150,000'), findsOneWidget);

        // Mutating actions must be completely hidden
        expect(find.text('Update'), findsNothing);
        expect(find.text('Income'), findsNothing);
        expect(find.text('Expense'), findsNothing);
        expect(find.text('Delete Asset'), findsNothing);
      },
    );

    testWidgets(
      'Delete Asset alert disables transfer option and explains reason when cross-currency FX rate is unavailable',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const usdCar = AccountItem(
          id: 'usd_car_fx_unavail',
          name: 'USD Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 10000.0,
          icon: Icons.directions_car_rounded,
          currency: 'USD',
        );
        const egpMain = AccountItem(
          id: 'egp_main_1',
          name: 'Main EGP',
          type: 'cash',
          balance: 5000.0,
          icon: Icons.wallet,
          currency: 'EGP',
          isMain: true,
        );
        await seedAccount(usdCar, others: [egpMain]);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: usdCar,
            availableFinancialAccounts: const [egpMain],
            isAr: false,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Asset'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Exchange rate unavailable between USD and EGP'),
          findsOneWidget,
        );
        final transferBtn = tester.widget<TextButton>(
          find.ancestor(
            of: find.text('Transfer \$ 10,000 to Main EGP then delete'),
            matching: find.byType(TextButton),
          ),
        );
        expect(transferBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'Car details: tapping "Moves only when you record it" opens How value updates sheet',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const carAccount = AccountItem(
          id: '101',
          name: 'Toyota Corolla',
          type: 'investment',
          propertyCategory: 'car',
          balance: 800000,
          currency: 'EGP',
          icon: Icons.directions_car_rounded,
        );

        await seedAccount(carAccount);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: carAccount,
            availableFinancialAccounts: const [],
            isAr: false,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();

        final movesFinder = find.text('Moves only when you record it');
        await tester.scrollUntilVisible(
          movesFinder,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(movesFinder, findsOneWidget);
        await tester.tap(movesFinder);
        await tester.pumpAndSettle();

        expect(find.text('How value updates'), findsOneWidget);
        expect(find.text('Record manually'), findsOneWidget);
        expect(find.text('Yearly estimate'), findsOneWidget);

        // Switching to Yearly estimate reveals the yearly change % input
        await tester.tap(find.text('Yearly estimate'));
        await tester.pumpAndSettle();
        expect(find.text('Yearly change'), findsOneWidget);
        expect(
          find.textContaining('Your recorded value counts toward net worth'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Car details: displays Indicative estimate separately when autoEstimateValue is enabled',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final carAccount = AccountItem(
          id: '102',
          name: 'Estimated Kia',
          type: 'investment',
          propertyCategory: 'car',
          balance: 800000,
          currency: 'EGP',
          icon: Icons.directions_car_rounded,
          autoEstimateValue: true,
          estimateRateYearly: 10,
          estimateDirection: 'down',
          lastValuationDate: DateTime.now().subtract(const Duration(days: 365)),
        );

        await seedAccount(carAccount);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: carAccount,
            availableFinancialAccounts: const [],
            isAr: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Indicative estimate'), findsOneWidget);
        expect(find.textContaining('720,000'), findsOneWidget);
        expect(find.textContaining('800,000'), findsWidgets);
      },
    );

    testWidgets(
      'Notification tap (background & cold start): opens valuation sheet for exact asset and safely rejects invalid, deleted, or archived IDs',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const activeCar = AccountItem(
          id: '102',
          name: 'Estimated Kia',
          type: 'investment',
          propertyCategory: 'car',
          balance: 800000,
          currency: 'EGP',
          icon: Icons.directions_car_rounded,
        );
        const archivedCar = AccountItem(
          id: '103',
          name: 'Sold BMW',
          type: 'investment',
          propertyCategory: 'car',
          balance: 0,
          currency: 'EGP',
          status: 'sold',
          icon: Icons.directions_car_rounded,
        );
        await seedAccount(activeCar, others: [archivedCar]);

        final errors = <String>[];
        late BuildContext hostContext;

        Future<void> dispatch(Map<String, dynamic> data) {
          return handleAssetValuationReminderTap(
            data: data,
            isAr: false,
            cachedAccounts: const [activeCar],
            fetchAllAccounts: () async => const [activeCar, archivedCar],
            onOpenValuation: (target) {
              AssetAccountDetailsModal.showValuationSheet(
                hostContext,
                account: target,
                onAccountUpdated: () async {},
              );
            },
            onOpenMetal: (_) {},
            onOpenFinancial: (_) {},
            onError: errors.add,
          );
        }

        // 1. Simulate cold-start notification stored before Home mounted
        PushNotificationService.handleNotificationTap({
          'type': 'asset_valuation_reminder',
          'accountId': '102',
        });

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
            home: Scaffold(
              body: Builder(
                builder: (ctx) {
                  hostContext = ctx;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Consume pending cold-start notification -> opens Estimated Kia valuation sheet
        final pending =
            PushNotificationService.consumePendingNotificationData();
        expect(pending, isNotNull);
        await dispatch(pending!);
        await tester.pumpAndSettle();

        expect(find.textContaining('ESTIMATED KIA'), findsWidgets);
        expect(find.text('Record value'), findsWidgets);

        // Close the valuation sheet
        Navigator.of(hostContext).pop();
        await tester.pumpAndSettle();

        // 2. Simulate background notification tap via stream
        final sub = PushNotificationService.onNotificationTap.listen((data) {
          PushNotificationService.consumePendingNotificationData();
          dispatch(data);
        });
        addTearDown(sub.cancel);

        PushNotificationService.handleNotificationTap({
          'type': 'asset_valuation_reminder',
          'accountId': '102',
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('ESTIMATED KIA'), findsWidgets);
        expect(find.text('Record value'), findsWidgets);

        Navigator.of(hostContext).pop();
        await tester.pumpAndSettle();

        // 3. Invalid, deleted, and archived accountId must NOT open sheet and must report error
        await dispatch({
          'type': 'asset_valuation_reminder',
          'accountId': 'abc',
        });
        await dispatch({
          'type': 'asset_valuation_reminder',
          'accountId': '999',
        });
        await dispatch({
          'type': 'asset_valuation_reminder',
          'accountId': '103',
        });
        await tester.pumpAndSettle();

        expect(find.text('Confirm'), findsNothing);
        expect(errors.length, 3);
        expect(errors[0], contains('invalid account ID'));
        expect(errors[1], contains('Asset not found'));
        expect(errors[2], contains('archived'));
      },
    );

    testWidgets(
      'How value updates sheet: switches tabs smoothly in EN (LTR) and AR (RTL), preserves typed rate, and supports iOS glass tabs',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final carAccount = AccountItem(
          id: '104',
          name: 'Mazda 3',
          type: 'investment',
          propertyCategory: 'car',
          balance: 600000,
          currency: 'EGP',
          icon: Icons.directions_car_rounded,
          lastValuationDate: DateTime.now().subtract(const Duration(days: 180)),
        );
        await seedAccount(carAccount);

        Future<void> verifyFlow({required bool isAr}) async {
          await tester.pumpWidget(
            buildModalTestWidget(
              account: carAccount,
              availableFinancialAccounts: const [],
              isAr: isAr,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text(isAr ? 'المزيد' : 'More'));
          await tester.pumpAndSettle();

          final triggerFinder = find.text(
            isAr ? 'تتغير فقط عند تسجيلها' : 'Moves only when you record it',
          );
          await tester.scrollUntilVisible(
            triggerFinder,
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.tap(triggerFinder);
          await tester.pumpAndSettle();

          final sheetTitle = isAr ? 'طريقة تحديث القيمة' : 'How value updates';
          final manualTab = isAr ? 'تسجيل يدوي' : 'Record manually';
          final estimateTab = isAr ? 'تقدير سنوي' : 'Yearly estimate';
          final yearlyChangeLabel = isAr
              ? 'معدل التغير السنوي'
              : 'Yearly change';

          expect(find.text(sheetTitle), findsOneWidget);
          expect(
            Directionality.of(tester.element(find.text(sheetTitle))),
            isAr ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(find.text(manualTab), findsWidgets);
          expect(find.text(estimateTab), findsOneWidget);
          expect(find.text(yearlyChangeLabel), findsNothing);

          // Switch to Yearly estimate
          await tester.tap(find.text(estimateTab));
          await tester.pumpAndSettle();
          expect(find.text(yearlyChangeLabel), findsOneWidget);
          expect(find.text(isAr ? 'زيادة' : 'Up'), findsOneWidget);
          expect(find.text(isAr ? 'نقصان' : 'Down'), findsOneWidget);

          // Enter a rate and verify it persists when switching tabs back and forth
          final rateField = find.byType(TextField).last;
          await tester.enterText(rateField, '12');
          await tester.pumpAndSettle();
          expect(find.text('12'), findsOneWidget);

          await tester.tap(find.text(manualTab).first);
          await tester.pumpAndSettle();
          expect(find.text(yearlyChangeLabel), findsNothing);

          await tester.tap(find.text(estimateTab));
          await tester.pumpAndSettle();
          expect(find.text(yearlyChangeLabel), findsOneWidget);
          expect(find.text('12'), findsOneWidget);

          // Verify reminder options are present
          expect(find.text(isAr ? 'شهريًا' : 'Monthly'), findsOneWidget);
          expect(find.text(isAr ? 'أبدًا' : 'Never'), findsOneWidget);

          if (PlatformInfo.isIOS26OrHigher()) {
            expect(find.byType(GlassSegmentedControl), findsNWidgets(2));
          }

          // Close the preferences sheet before next iteration
          Navigator.of(tester.element(find.text(sheetTitle))).pop();
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 400));
        }

        // 1. English (LTR, Android tabs)
        PlatformInfo.setForceIOS26(false);
        addTearDown(() => PlatformInfo.setForceIOS26(null));
        await verifyFlow(isAr: false);

        // 2. Arabic (RTL, Android tabs)
        await verifyFlow(isAr: true);

        // 3. iOS GlassSegmentedControl mode (RTL)
        PlatformInfo.setForceIOS26(true);
        await verifyFlow(isAr: true);
      },
    );

    testWidgets(
      'Stocks & Crypto isolation: keeps original operating buttons and excludes Top up / Withdraw',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const stocksAccount = AccountItem(
          id: '201',
          name: 'EGX Portfolio',
          type: 'investment',
          propertyCategory: 'stocks_crypto',
          investmentPlatform: 'egx',
          balance: 150000,
          currency: 'EGP',
          icon: Icons.candlestick_chart_rounded,
        );
        await seedAccount(stocksAccount);

        await tester.pumpWidget(
          buildModalTestWidget(
            account: stocksAccount,
            availableFinancialAccounts: const [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('حدّث القيمة'), findsOneWidget);
        expect(find.text('سجّل إيراد'), findsOneWidget);
        expect(find.text('سجّل مصروف'), findsOneWidget);
        expect(find.text('أضف عملية'), findsNothing);
        expect(find.text('إيداع'), findsNothing);
        expect(find.text('سحب'), findsNothing);
      },
    );

    testWidgets('Capital sheet switches between deposit and withdrawal', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const car = AccountItem(
        id: '301',
        name: 'سيارة',
        type: 'investment',
        propertyCategory: 'car',
        balance: 100000,
        totalInvestedAmount: 80000,
        currency: 'EGP',
        icon: Icons.directions_car_rounded,
      );
      const wallet = AccountItem(
        id: '1',
        name: 'محفظة',
        type: 'cash',
        balance: 50000,
        currency: 'EGP',
        icon: Icons.wallet,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () => AssetAccountDetailsModal.showCapitalSheet(
                    context,
                    account: car,
                    availableFinancialAccounts: const [wallet],
                    isTopUp: true,
                    showModePicker: true,
                    onAccountUpdated: () async {},
                  ),
                  child: const Text('Open capital'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open capital'));
      await tester.pumpAndSettle();
      expect(find.text('إيداع'), findsOneWidget);
      expect(find.text('سحب'), findsOneWidget);
      expect(find.text('رأس المال القابل للاسترداد'), findsNothing);
      expect(find.text('قيمة الأصل بعد العملية (اختياري)'), findsNothing);

      await tester.tap(find.text('سحب').first);
      await tester.pumpAndSettle();
      expect(find.text('رأس المال القابل للاسترداد'), findsOneWidget);

      await tester.tap(find.text('إيداع').first);
      await tester.pumpAndSettle();
      expect(find.text('رأس المال القابل للاسترداد'), findsNothing);
    });

    testWidgets(
      'Capital sheet cross-currency FX, editable converted amount, small screen, and keyboard inset',
      (tester) async {
        // Small iPhone / narrow screen + simulated keyboard open
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);

        const usdCar = AccountItem(
          id: '302',
          name: 'USD Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 20000,
          totalInvestedAmount: 20000,
          currency: 'USD',
          icon: Icons.directions_car_rounded,
        );
        const egpWallet = AccountItem(
          id: '1',
          name: 'EGP Bank',
          type: 'bank',
          balance: 500000,
          currency: 'EGP',
          icon: Icons.account_balance_rounded,
        );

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
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () => AssetAccountDetailsModal.showCapitalSheet(
                      context,
                      account: usdCar,
                      availableFinancialAccounts: const [egpWallet],
                      isTopUp: false,
                      showModePicker: true,
                      fetchExchangeRate: (from, to) async =>
                          from == 'USD' ? 50.0 : 0.02,
                      onAccountUpdated: () async {},
                    ),
                    child: const Text('Open FX capital'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open FX capital'));
        await tester.pumpAndSettle();

        // Enter 100 USD -> converted EGP field (asset_converted_amount) appears
        await tester.enterText(find.byType(TextField).first, '100');
        await tester.pumpAndSettle();

        final convertedField = find.byKey(const ValueKey('asset_converted_amount'));
        expect(convertedField, findsOneWidget);

        // Manually edit converted amount -> Use market rate button appears & resets it
        await tester.enterText(convertedField, '5100');
        await tester.pumpAndSettle();
        expect(find.text('Use market rate'), findsOneWidget);

        await tester.tap(find.text('Use market rate'));
        await tester.pumpAndSettle();
        expect(find.text('Use market rate'), findsNothing);
      },
    );

    testWidgets(
      'Capital sheet manual converted amount submits consistent amount and exchangeRate for Top up and Withdraw',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const usdCar = AccountItem(
          id: '303',
          name: 'USD Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 20000,
          totalInvestedAmount: 20000,
          currency: 'USD',
          icon: Icons.directions_car_rounded,
        );
        const egpWallet = AccountItem(
          id: '1',
          name: 'EGP Bank',
          type: 'bank',
          balance: 50000,
          currency: 'EGP',
          icon: Icons.account_balance_rounded,
        );

        bool? capturedIsTopUp;
        double? capturedAmount;
        double? capturedExchangeRate;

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
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return Column(
                    children: [
                      ElevatedButton(
                        onPressed: () => HomeTab.showAssetCapitalSheet(
                          context,
                          assetAccount: usdCar,
                          availableFinancialAccounts: const [egpWallet],
                          currency: 'USD',
                          initialIsTopUp: true,
                          fetchExchangeRate: (from, to) async =>
                              from == 'USD' ? 50.0 : 0.02,
                          onSubmit: ({
                            required bool isTopUp,
                            required double amount,
                            required String title,
                            required String note,
                            required DateTime date,
                            required String? financialAccountId,
                            required double? exchangeRate,
                            double? newAssetValue,
                          }) async {
                            capturedIsTopUp = isTopUp;
                            capturedAmount = amount;
                            capturedExchangeRate = exchangeRate;
                          },
                        ),
                        child: const Text('Open Top up'),
                      ),
                      ElevatedButton(
                        onPressed: () => HomeTab.showAssetCapitalSheet(
                          context,
                          assetAccount: usdCar,
                          availableFinancialAccounts: const [egpWallet],
                          currency: 'USD',
                          initialIsTopUp: false,
                          fetchExchangeRate: (from, to) async =>
                              from == 'USD' ? 50.0 : 0.02,
                          onSubmit: ({
                            required bool isTopUp,
                            required double amount,
                            required String title,
                            required String note,
                            required DateTime date,
                            required String? financialAccountId,
                            required double? exchangeRate,
                            double? newAssetValue,
                          }) async {
                            capturedIsTopUp = isTopUp;
                            capturedAmount = amount;
                            capturedExchangeRate = exchangeRate;
                          },
                        ),
                        child: const Text('Open Withdraw'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        // 1. Top up: 1000 EGP -> manually edited to 25 USD => amount=25, rate=40 (25*40=1000 EGP)
        await tester.tap(find.text('Open Top up'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, '1000');
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('asset_converted_amount')),
          '25',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.check_rounded).first);
        await tester.pumpAndSettle();

        expect(capturedIsTopUp, isTrue);
        expect(capturedAmount, closeTo(25.0, 0.0001));
        expect(capturedExchangeRate, closeTo(40.0, 0.0001));

        // 2. Withdraw: 100 USD -> manually edited to 5150 EGP => amount=100, rate=51.5 (100*51.5=5150 EGP)
        await tester.tap(find.text('Open Withdraw'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, '100');
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('asset_converted_amount')),
          '5150',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.check_rounded).first);
        await tester.pumpAndSettle();

        expect(capturedIsTopUp, isFalse);
        expect(capturedAmount, closeTo(100.0, 0.0001));
        expect(capturedExchangeRate, closeTo(51.5, 0.0001));
      },
    );

    testWidgets(
      'Capital sheet Top up rejects when wallet balance is insufficient without calling onSubmit',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const usdCar = AccountItem(
          id: '304',
          name: 'USD Car',
          type: 'investment',
          propertyCategory: 'car',
          balance: 20000,
          totalInvestedAmount: 20000,
          currency: 'USD',
          icon: Icons.directions_car_rounded,
        );
        const lowEgpWallet = AccountItem(
          id: '1',
          name: 'Low EGP Bank',
          type: 'bank',
          balance: 500,
          currency: 'EGP',
          icon: Icons.account_balance_rounded,
        );

        var submitted = false;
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
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () => HomeTab.showAssetCapitalSheet(
                      context,
                      assetAccount: usdCar,
                      availableFinancialAccounts: const [lowEgpWallet],
                      currency: 'USD',
                      initialIsTopUp: true,
                      fetchExchangeRate: (from, to) async =>
                          from == 'USD' ? 50.0 : 0.02,
                      onSubmit: ({
                        required bool isTopUp,
                        required double amount,
                        required String title,
                        required String note,
                        required DateTime date,
                        required String? financialAccountId,
                        required double? exchangeRate,
                        double? newAssetValue,
                      }) async {
                        submitted = true;
                      },
                    ),
                    child: const Text('Open Low Balance Top up'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Low Balance Top up'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, '1000');
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.check_rounded).first);
        await tester.pumpAndSettle();

        expect(submitted, isFalse);
      },
    );

    testWidgets(
      'iOS Fund details: shows "not set" when annualYieldRate is null and "0.0%" when 0',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        const legacyFund = AccountItem(
          id: 'fund_null',
          name: 'صندوق قديم',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 15000.0,
          purchasePrice: 15000.0,
          hasExplicitPurchasePrice: true,
          annualYieldRate: null,
          icon: Icons.pie_chart,
          currency: 'EGP',
        );

        await seedAccount(legacyFund);
        await tester.pumpWidget(
          buildModalTestWidget(
            account: legacyFund,
            availableFinancialAccounts: const [],
            isAr: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('العائد التقديري غير محدد'), findsOneWidget);
        expect(find.text('0.0%'), findsNothing);

        const zeroFund = AccountItem(
          id: 'fund_zero',
          name: 'صندوق بعائد صفر',
          type: 'investment',
          propertyCategory: 'fund',
          balance: 15000.0,
          purchasePrice: 15000.0,
          hasExplicitPurchasePrice: true,
          annualYieldRate: 0.0,
          icon: Icons.pie_chart,
          currency: 'EGP',
        );

        await seedAccount(zeroFund);
        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('zero_fund'),
            child: buildModalTestWidget(
              account: zeroFund,
              availableFinancialAccounts: const [],
              isAr: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('0.0%'), findsOneWidget);
        expect(find.text('Estimated yield not set'), findsNothing);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  });
}
