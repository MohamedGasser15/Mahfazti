import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall methodCall) async => null,
        );
    await SharedPrefs.init();
  });

  Future<AccountItem?> pumpAndSubmitCreditCard(
    WidgetTester tester, {
    required String limitText,
    required String availableText,
  }) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    AccountItem? createdAccount;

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
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  createdAccount = await Navigator.of(context).push<AccountItem>(
                    MaterialPageRoute(
                      builder: (_) => const AddAccountScreen(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final creditCardTile = find.text('Credit Card');
    expect(creditCardTile, findsOneWidget);
    await tester.ensureVisible(creditCardTile);
    await tester.tap(creditCardTile);
    await tester.pumpAndSettle();

    final notifyOptions = find.byType(InkWell);
    expect(notifyOptions, findsAtLeastNWidgets(2));
    await tester.ensureVisible(notifyOptions.at(1));
    await tester.tap(notifyOptions.at(1));
    await tester.pumpAndSettle();

    final editableFields = find.byType(EditableText);
    expect(editableFields, findsAtLeastNWidgets(3));
    await tester.enterText(editableFields.at(0), 'CIB Credit');

    final creditLimitField = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText != null &&
          w.decoration!.hintText!.contains('50,000'),
    );
    await tester.ensureVisible(creditLimitField);
    await tester.enterText(creditLimitField, limitText);

    final availableField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == '0.00',
    );
    await tester.ensureVisible(availableField.first);
    await tester.enterText(availableField.first, availableText);
    await tester.pumpAndSettle();

    final saveFinder = find.text('Save Account');
    await tester.ensureVisible(saveFinder);
    await tester.tap(saveFinder);
    await tester.pumpAndSettle();

    return createdAccount;
  }

  group('Phase 0 Credit Card Accounting', () {
    test('AccountItem separates All Accounts spendable total from You owe and Net Worth', () {
      const cash = AccountItem(
        id: '1',
        name: 'Cash',
        type: 'cash',
        balance: 20000.0,
        icon: Icons.payments_outlined,
      );
      const card = AccountItem(
        id: '2',
        name: 'CIB Card',
        type: 'credit_card',
        balance: 5000.0,
        creditLimit: 50000.0,
        icon: Icons.credit_card_outlined,
      );

      expect(card.isCreditCard, isTrue);
      expect(card.spendableContribution, 0.0);
      expect(card.signedNetContribution, -5000.0);
      expect(card.computedAvailableCredit, 45000.0);

      final allAccountsSpendable = [cash, card].fold<double>(
        0.0,
        (sum, acc) => sum + acc.spendableContribution,
      );
      final netWorth = [cash, card].fold<double>(
        0.0,
        (sum, acc) => sum + acc.signedNetContribution,
      );
      expect(allAccountsSpendable, 20000.0);
      expect(netWorth, 15000.0);
    });

    testWidgets(
      'AddAccountScreen stores debt 5,000 when limit is 50,000 and available is 45,000',
      (tester) async {
        final createdAccount = await pumpAndSubmitCreditCard(
          tester,
          limitText: '50000',
          availableText: '45000',
        );

        expect(createdAccount, isNotNull);
        expect(createdAccount!.type, 'credit_card');
        expect(createdAccount.creditLimit, 50000.0);
        expect(createdAccount.availableBalance, 45000.0);
        expect(createdAccount.balance, 5000.0);
        expect(createdAccount.spendableContribution, 0.0);
        expect(createdAccount.signedNetContribution, -5000.0);
        expect(createdAccount.computedAvailableCredit, 45000.0);
      },
    );

    testWidgets(
      'AddAccountScreen boundary: available == limit saves 0 debt; available == 0 saves full limit debt',
      (tester) async {
        final zeroDebt = await pumpAndSubmitCreditCard(
          tester,
          limitText: '50000',
          availableText: '50000',
        );
        expect(zeroDebt, isNotNull);
        expect(zeroDebt!.balance, 0.0);
        expect(zeroDebt.computedAvailableCredit, 50000.0);

        final fullDebt = await pumpAndSubmitCreditCard(
          tester,
          limitText: '50000',
          availableText: '0',
        );
        expect(fullDebt, isNotNull);
        expect(fullDebt!.balance, 50000.0);
        expect(fullDebt.computedAvailableCredit, 0.0);

        final zeroLimit = await pumpAndSubmitCreditCard(
          tester,
          limitText: '0',
          availableText: '0',
        );
        expect(zeroLimit, isNotNull);
        expect(zeroLimit!.balance, 0.0);
        expect(zeroLimit.creditLimit, 0.0);
      },
    );

    testWidgets(
      'AddAccountScreen rejects available > limit without saving',
      (tester) async {
        final overAvailable = await pumpAndSubmitCreditCard(
          tester,
          limitText: '50000',
          availableText: '55000',
        );
        expect(overAvailable, isNull);
        expect(find.text('Available credit cannot exceed the credit limit.'), findsOneWidget);
      },
    );

    testWidgets(
      'AddAccountScreen rejects negative available credit without saving',
      (tester) async {
        final negativeAvailable = await pumpAndSubmitCreditCard(
          tester,
          limitText: '50000',
          availableText: '-100',
        );
        expect(negativeAvailable, isNull);
        expect(find.text('Available credit cannot be negative.'), findsOneWidget);
      },
    );

    test('computeCreditDebtSummary converts multi-currency debts when rates exist and separates them when missing', () {
      const egpCard = AccountItem(
        id: 'c1',
        name: 'EGP Card',
        type: 'credit_card',
        balance: 5000.0,
        currency: 'EGP',
        creditLimit: 50000.0,
        icon: Icons.credit_card_outlined,
      );
      const usdCard = AccountItem(
        id: 'c2',
        name: 'USD Card',
        type: 'credit_card',
        balance: 100.0,
        currency: 'USD',
        creditLimit: 1000.0,
        icon: Icons.credit_card_outlined,
      );

      // With trusted USD->EGP rate (50.0): 5,000 + (100 * 50) = 10,000 EGP
      final converted = computeCreditDebtSummary(
        accounts: const [egpCard, usdCard],
        baseCurrency: 'EGP',
        exchangeRatesToBase: const {'USD': 50.0},
      );
      expect(converted.hasDebt, isTrue);
      expect(converted.isConvertedComplete, isTrue);
      expect(converted.convertedTotal, 10000.0);
      expect(converted.baseCurrency, 'EGP');

      // Without USD->EGP rate: never sums 5,000 + 100 into 5,100 EGP; keeps currencies separated
      final separated = computeCreditDebtSummary(
        accounts: const [egpCard, usdCard],
        baseCurrency: 'EGP',
      );
      expect(separated.hasDebt, isTrue);
      expect(separated.isConvertedComplete, isFalse);
      expect(separated.convertedTotal, isNull);
      expect(separated.debtsByCurrency, {'EGP': 5000.0, 'USD': 100.0});
    });

    test('computeSpendableBalanceSummary converts multi-currency spendable accounts and separates when missing', () {
      const egpCash = AccountItem(
        id: 'a1',
        name: 'EGP Cash',
        type: 'cash',
        balance: 20000.0,
        currency: 'EGP',
        icon: Icons.payments_outlined,
      );
      const usdBank = AccountItem(
        id: 'a2',
        name: 'USD Bank',
        type: 'bank',
        balance: 100.0,
        currency: 'USD',
        icon: Icons.account_balance_outlined,
      );
      const egpCard = AccountItem(
        id: 'c1',
        name: 'EGP Card',
        type: 'credit_card',
        balance: 5000.0,
        currency: 'EGP',
        creditLimit: 50000.0,
        icon: Icons.credit_card_outlined,
      );

      // With trusted USD->EGP rate (50.0): 20,000 + (100 * 50) = 25,000 EGP (excludes credit_card debt)
      final converted = computeSpendableBalanceSummary(
        accounts: const [egpCash, usdBank, egpCard],
        baseCurrency: 'EGP',
        exchangeRatesToBase: const {'USD': 50.0},
      );
      expect(converted.isConvertedComplete, isTrue);
      expect(converted.convertedTotal, 25000.0);

      // Without USD->EGP rate: never sums 20,000 + 100 into 20,100 EGP
      final separated = computeSpendableBalanceSummary(
        accounts: const [egpCash, usdBank, egpCard],
        baseCurrency: 'EGP',
      );
      expect(separated.isConvertedComplete, isFalse);
      expect(separated.convertedTotal, isNull);
      expect(separated.amountsByCurrency, {'EGP': 20000.0, 'USD': 100.0});
    });

    test('resolveAllAccountsDisplay matches conversion status to displayed figure on Backend/Flutter mismatch', () {
      const egpCash = AccountItem(
        id: 'a1',
        name: 'EGP Cash',
        type: 'cash',
        balance: 20000.0,
        currency: 'EGP',
        icon: Icons.payments_outlined,
      );
      const usdBank = AccountItem(
        id: 'a2',
        name: 'USD Bank',
        type: 'bank',
        balance: 100.0,
        currency: 'USD',
        icon: Icons.account_balance_outlined,
      );

      // Case 1: Flutter conversion succeeds, Backend fails (partial)
      const backendPartial = WalletBalance(
        totalBalance: 20000.0,
        totalDeposits: 0,
        totalWithdrawals: 0,
        baseCurrency: 'EGP',
        conversionStatus: 'partial',
        unconvertedCurrencies: ['USD'],
        balancesByCurrency: {'EGP': 20000.0, 'USD': 100.0},
      );
      final flutterComplete = computeSpendableBalanceSummary(
        accounts: const [egpCash, usdBank],
        baseCurrency: 'EGP',
        exchangeRatesToBase: const {'USD': 50.0},
      );

      // With local accounts available, Flutter's complete 25,000 EGP is used (not Backend's partial 20,000)
      final resolvedWithLocal = resolveAllAccountsDisplay(
        backendBalance: backendPartial,
        localSpendableSummary: flutterComplete,
        hasCustomAccounts: true,
      );
      expect(resolvedWithLocal.isConvertedComplete, isTrue);
      expect(resolvedWithLocal.convertedTotal, 25000.0);

      // Without local accounts, Backend's partial status is respected (never shows 20,000 EGP as total)
      final resolvedBackendOnly = resolveAllAccountsDisplay(
        backendBalance: backendPartial,
        localSpendableSummary: flutterComplete,
        hasCustomAccounts: false,
      );
      expect(resolvedBackendOnly.isConvertedComplete, isFalse);
      expect(resolvedBackendOnly.convertedTotal, isNull);
      expect(resolvedBackendOnly.amountsByCurrency, {'EGP': 20000.0, 'USD': 100.0});

      // Case 2: Backend conversion succeeds, Flutter fails (missing local rate)
      const backendComplete = WalletBalance(
        totalBalance: 25000.0,
        totalDeposits: 0,
        totalWithdrawals: 0,
        baseCurrency: 'EGP',
        conversionStatus: 'complete',
        unconvertedCurrencies: [],
        balancesByCurrency: {'EGP': 20000.0, 'USD': 100.0},
      );
      final flutterPartial = computeSpendableBalanceSummary(
        accounts: const [egpCash, usdBank],
        baseCurrency: 'EGP',
      );
      final resolvedBackendComplete = resolveAllAccountsDisplay(
        backendBalance: backendComplete,
        localSpendableSummary: flutterPartial,
        hasCustomAccounts: true,
      );
      expect(resolvedBackendComplete.isConvertedComplete, isTrue);
      expect(resolvedBackendComplete.convertedTotal, 25000.0);
    });
  });
}
