import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/credit_card_models.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/credit_card_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class _FakeCreditCardRepository extends CreditCardRepository {
  CreditCardDetailsModel details;
  bool splitCalled = false;
  int? lastSetDefaultPaymentAccountId;
  int? lastPaidFromAccountId;

  _FakeCreditCardRepository(this.details);

  @override
  Future<CreditCardDetailsModel> getDetails(String accountId) async => details;

  @override
  Future<CreditCardDetailsModel> setDefaultPaymentAccount({
    required String accountId,
    int? defaultPaymentAccountId,
  }) async {
    lastSetDefaultPaymentAccountId = defaultPaymentAccountId;
    details = CreditCardDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      creditLimit: details.creditLimit,
      totalYouOwe: details.totalYouOwe,
      availableCredit: details.availableCredit,
      creditUsed: details.creditUsed,
      creditBalanceConfirmed: details.creditBalanceConfirmed,
      defaultPaymentAccountId: defaultPaymentAccountId,
      defaultPaymentAccountName: defaultPaymentAccountId == null
          ? null
          : 'Updated Wallet',
      defaultPaymentAccountCurrency: defaultPaymentAccountId == null
          ? null
          : 'EGP',
      defaultPaymentAccountValid: defaultPaymentAccountId != null,
      currentStatement: details.currentStatement,
      statements: details.statements,
      currentCyclePurchases: details.currentCyclePurchases,
      dueFromInstallments: details.dueFromInstallments,
      futureInstallmentsTotal: details.futureInstallmentsTotal,
      nextPaymentDueDate: details.nextPaymentDueDate,
      nextPaymentDueAmount: details.nextPaymentDueAmount,
      installmentPlans: details.installmentPlans,
      upcomingItems: details.upcomingItems,
    );
    return details;
  }

  @override
  Future<Map<String, dynamic>> payCard({
    required String accountId,
    required int fromAccountId,
    required double amountInCardCurrency,
    double? exchangeRate,
    DateTime? transactionDate,
    String? note,
    int? statementId,
    int? installmentItemId,
  }) async {
    lastPaidFromAccountId = fromAccountId;
    return {'fromAccountId': fromAccountId};
  }

  @override
  Future<CreditCardDetailsModel> splitExistingBalance({
    required String accountId,
    double? previousStatementAmount,
    bool previousStatementPaid = false,
    DateTime? closingDate,
    DateTime? dueDate,
    List<Map<String, dynamic>>? installmentPlans,
  }) async {
    splitCalled = true;
    return details;
  }
}

void main() {
  testWidgets(
    'CreditCardDetailsModal renders legacy banner, statement status, installments, and actions',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCreditCardRepository(
        CreditCardDetailsModel(
          accountId: 1,
          name: 'CIB Platinum',
          currency: 'EGP',
          creditLimit: 50000,
          totalYouOwe: 6500,
          availableCredit: 43500,
          creditUsed: 6500,
          creditBalanceConfirmed: false,
          currentStatement: CreditCardStatementModel(
            id: 10,
            accountId: 1,
            cycleStartDate: DateTime(2026, 10, 20),
            closingDate: DateTime(2026, 11, 20),
            dueDate: DateTime(2026, 12, 15),
            statementAmount: 2000,
            paidAmount: 2000,
            remainingAmount: 0,
            status: 'paid_in_full',
          ),
          currentCyclePurchases: 1500,
          dueFromInstallments: 500,
          futureInstallmentsTotal: 1500,
          nextPaymentDueDate: DateTime(2026, 12, 15),
          nextPaymentDueAmount: 500,
          installmentPlans: [
            CreditCardInstallmentPlanModel(
              id: 7,
              accountId: 1,
              title: 'Phone Split',
              totalAmount: 2000,
              installmentCount: 4,
              monthlyAmount: 500,
              interestAmount: 0,
              purchaseDate: DateTime(2026, 11, 1),
              startDate: DateTime(2026, 11, 25),
              mode: 'already_included',
              remainingAmount: 2000,
              remainingCount: 4,
            ),
          ],
        ),
      );

      const card = AccountItem(
        id: '1',
        name: 'CIB Platinum',
        type: 'credit_card',
        balance: 6500,
        creditLimit: 50000,
        creditBalanceConfirmed: false,
        icon: Icons.credit_card_rounded,
      );
      const cash = AccountItem(
        id: '2',
        name: 'Cash',
        type: 'cash',
        balance: 20000,
        icon: Icons.payments_outlined,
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
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => CreditCardDetailsModal.show(
                    context,
                    cardAccount: card,
                    availableSpendableAccounts: const [cash],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open CC'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open CC'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm legacy card balance'), findsOneWidget);
      expect(find.text('6,500 EGP'), findsOneWidget);
      expect(find.text('Available: 43,500 EGP'), findsOneWidget);
      expect(find.text('Pay card'), findsOneWidget);
      expect(find.text('Add bill amount'), findsOneWidget);
      expect(find.text('Track an installment'), findsAtLeastNWidgets(1));
      expect(find.text('Update available credit'), findsAtLeastNWidgets(1));
      expect(find.text('2,000 EGP (Paid in full)'), findsOneWidget);
      expect(find.text('Phone Split'), findsOneWidget);
    },
  );

  testWidgets(
    'Split existing balance sheet allows Skip without calling split API',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCreditCardRepository(
        const CreditCardDetailsModel(
          accountId: 1,
          name: 'CIB Platinum',
          currency: 'EGP',
          creditLimit: 50000,
          totalYouOwe: 5000,
          availableCredit: 45000,
          creditUsed: 5000,
          creditBalanceConfirmed: true,
          currentCyclePurchases: 0,
          dueFromInstallments: 0,
          futureInstallmentsTotal: 0,
          nextPaymentDueAmount: 0,
        ),
      );

      const card = AccountItem(
        id: '1',
        name: 'CIB Platinum',
        type: 'credit_card',
        balance: 5000,
        creditLimit: 50000,
        icon: Icons.credit_card_rounded,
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
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () =>
                      CreditCardDetailsModal.showSplitExistingBalanceSheet(
                        context,
                        cardAccount: card,
                        repository: fakeRepo,
                      ),
                  child: const Text('Open Split'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Split'));
      await tester.pumpAndSettle();

      expect(find.text('Split your existing card balance'), findsOneWidget);
      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();

      expect(fakeRepo.splitCalled, isFalse);
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets(
    'Pay card dialog has no RenderFlex overflow at iPhone width and disposes controllers cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCreditCardRepository(
        CreditCardDetailsModel(
          accountId: 1,
          name: 'CIB Platinum',
          currency: 'EGP',
          creditLimit: 50000,
          totalYouOwe: 6500,
          availableCredit: 43500,
          creditUsed: 6500,
          creditBalanceConfirmed: true,
          currentStatement: CreditCardStatementModel(
            id: 10,
            accountId: 1,
            cycleStartDate: DateTime(2026, 10, 30),
            closingDate: DateTime(2026, 11, 30),
            dueDate: DateTime(2026, 12, 20),
            statementAmount: 2000,
            paidAmount: 0,
            remainingAmount: 2000,
            status: 'unpaid',
          ),
          currentCyclePurchases: 6500,
          dueFromInstallments: 0,
          futureInstallmentsTotal: 0,
          nextPaymentDueDate: DateTime(2026, 12, 20),
          nextPaymentDueAmount: 2000,
        ),
      );

      const card = AccountItem(
        id: '1',
        name: 'CIB Platinum',
        type: 'credit_card',
        balance: 6500,
        creditLimit: 50000,
        icon: Icons.credit_card_rounded,
      );
      const cashWallet = AccountItem(
        id: '2',
        name: 'Primary Cash Wallet Account',
        type: 'cash',
        balance: 20000,
        currency: 'EGP',
        icon: Icons.account_balance_wallet_rounded,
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
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => CreditCardDetailsModal.show(
                    context,
                    cardAccount: card,
                    availableSpendableAccounts: const [cashWallet],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open Card'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Card'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pay card'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Payment'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cc_sheet_close_btn')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets(
    'failedToLoadCategories formats error message without Closure string',
    (tester) async {
      late String capturedEn;
      late String capturedAr;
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
            builder: (context) {
              capturedEn = AppLocalizations.of(context)
                  .failedToLoadCategories('Server 500');
              return Scaffold(body: Text(capturedEn));
            },
          ),
        ),
      );
      expect(capturedEn, 'Failed to load categories: Server 500');
      expect(capturedEn, isNot(contains('Closure:')));
      expect(
        find.text('Failed to load categories: Server 500'),
        findsOneWidget,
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
          home: Builder(
            builder: (context) {
              capturedAr = AppLocalizations.of(context)
                  .failedToLoadCategories('خطأ');
              return Scaffold(body: Text(capturedAr));
            },
          ),
        ),
      );
      expect(capturedAr, 'فشل تحميل الفئات: خطأ');
      expect(capturedAr, isNot(contains('Closure:')));
      expect(find.text('فشل تحميل الفئات: خطأ'), findsOneWidget);
    },
  );

  test('WalletTransaction parses exchangeRate/destinationAmount and rounds edited cross-currency repayment', () {
    final tx = WalletTransaction.fromJson(const {
      'id': 55,
      'title': 'Pay CIB Platinum',
      'amount': 20.0,
      'destinationAmount': 1000.0,
      'exchangeRate': 0.02,
      'currency': 'USD',
      'type': 'Transfer',
      'accountId': 2,
      'toAccountId': 3,
      'tags': 'cc_repayment',
      'transactionDate': '2026-11-30T10:00:00Z',
    });

    expect(tx.isCreditCardRepayment, isTrue);
    expect(tx.exchangeRate, 0.02);
    expect(tx.destinationAmount, 1000.0);
    expect(tx.effectiveCardPerSourceRate, 50.0);
    expect(tx.computeRepaymentCardAmount(10.0), 500.0);

    // 2-decimal rounding check: 10.33 USD at 0.01995 => 517.794486... => 517.79 EGP
    final roundedTx = WalletTransaction.fromJson(const {
      'id': 56,
      'title': 'Pay CIB Platinum',
      'amount': 20.0,
      'destinationAmount': 1002.51,
      'exchangeRate': 0.01995,
      'currency': 'USD',
      'type': 'Transfer',
      'accountId': 2,
      'toAccountId': 3,
      'tags': 'cc_repayment',
      'transactionDate': '2026-11-30T10:00:00Z',
    });
    expect(roundedTx.computeRepaymentCardAmount(10.33), 517.79);
  });

  test('AccountItem.isLiquidPaymentAccount accepts only active cash, bank, and ewallet', () {
    const cash = AccountItem(
      id: '1',
      name: 'Cash',
      type: 'cash',
      balance: 100,
      icon: Icons.payments_outlined,
    );
    const bank = AccountItem(
      id: '2',
      name: 'Bank',
      type: 'bank',
      balance: 200,
      icon: Icons.account_balance_outlined,
    );
    const ewallet = AccountItem(
      id: '3',
      name: 'Vodafone',
      type: 'ewallet',
      balance: 50,
      icon: Icons.account_balance_wallet_outlined,
    );
    const cc = AccountItem(
      id: '4',
      name: 'Visa',
      type: 'credit_card',
      balance: 500,
      icon: Icons.credit_card_rounded,
    );
    const gold = AccountItem(
      id: '5',
      name: 'Gold',
      type: 'gold',
      balance: 5000,
      icon: Icons.workspace_premium_outlined,
    );
    const savings = AccountItem(
      id: '6',
      name: 'Savings',
      type: 'savings',
      balance: 300,
      icon: Icons.savings_outlined,
    );
    const archivedBank = AccountItem(
      id: '7',
      name: 'Old Bank',
      type: 'bank',
      balance: 10,
      status: 'archived',
      icon: Icons.account_balance_outlined,
    );

    expect(cash.isLiquidPaymentAccount, isTrue);
    expect(bank.isLiquidPaymentAccount, isTrue);
    expect(ewallet.isLiquidPaymentAccount, isTrue);
    expect(cc.isLiquidPaymentAccount, isFalse);
    expect(gold.isLiquidPaymentAccount, isFalse);
    expect(savings.isLiquidPaymentAccount, isFalse);
    expect(archivedBank.isLiquidPaymentAccount, isFalse);
  });

  testWidgets(
    'CreditCardDetailsModal shows valid default payment account, allows changing, and auto-selects in Pay card',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCreditCardRepository(
        const CreditCardDetailsModel(
          accountId: 1,
          name: 'CIB Platinum',
          currency: 'EGP',
          creditLimit: 50000,
          totalYouOwe: 1000,
          availableCredit: 49000,
          creditUsed: 1000,
          creditBalanceConfirmed: true,
          defaultPaymentAccountId: 3,
          defaultPaymentAccountName: 'Vodafone Cash',
          defaultPaymentAccountCurrency: 'EGP',
          defaultPaymentAccountValid: true,
          currentCyclePurchases: 1000,
          dueFromInstallments: 0,
          futureInstallmentsTotal: 0,
          nextPaymentDueAmount: 1000,
        ),
      );

      const card = AccountItem(
        id: '1',
        name: 'CIB Platinum',
        type: 'credit_card',
        balance: 1000,
        creditLimit: 50000,
        currency: 'EGP',
        icon: Icons.credit_card_rounded,
      );
      const bankAcc = AccountItem(
        id: '2',
        name: 'NBE Bank',
        type: 'bank',
        balance: 5000,
        currency: 'EGP',
        icon: Icons.account_balance_outlined,
      );
      const ewalletAcc = AccountItem(
        id: '3',
        name: 'Vodafone Cash',
        type: 'ewallet',
        balance: 2000,
        currency: 'EGP',
        icon: Icons.account_balance_wallet_outlined,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => CreditCardDetailsModal.show(
                    context,
                    cardAccount: card,
                    availableSpendableAccounts: const [bankAcc, ewalletAcc],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open Card'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Card'));
      await tester.pumpAndSettle();

      expect(find.text('Vodafone Cash (EGP)'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);

      // Open Pay card -> auto-selects Vodafone Cash (id 3)
      await tester.tap(find.text('Pay card'));
      await tester.pumpAndSettle();
      expect(find.text('Vodafone Cash (2,000 EGP)'), findsOneWidget);

      // Submit using auto-selected default
      await tester.tap(find.text('Confirm Payment'));
      await tester.pumpAndSettle();
      expect(fakeRepo.lastPaidFromAccountId, 3);

      // Change default payment account to NBE Bank (id 2) via Accounts modal sheet
      await tester.tap(
        find.byKey(const ValueKey('cc_change_default_payment_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('NBE Bank').last);
      await tester.pumpAndSettle();
      expect(fakeRepo.lastSetDefaultPaymentAccountId, 2);
    },
  );

  testWidgets(
    'CreditCardDetailsModal warns when saved default payment account was deleted or invalid',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCreditCardRepository(
        const CreditCardDetailsModel(
          accountId: 1,
          name: 'CIB Platinum',
          currency: 'EGP',
          creditLimit: 50000,
          totalYouOwe: 1000,
          availableCredit: 49000,
          creditUsed: 1000,
          creditBalanceConfirmed: true,
          defaultPaymentAccountId: 99,
          defaultPaymentAccountName: null,
          defaultPaymentAccountCurrency: null,
          defaultPaymentAccountValid: false,
          currentCyclePurchases: 1000,
          dueFromInstallments: 0,
          futureInstallmentsTotal: 0,
          nextPaymentDueAmount: 1000,
        ),
      );

      const card = AccountItem(
        id: '1',
        name: 'CIB Platinum',
        type: 'credit_card',
        balance: 1000,
        creditLimit: 50000,
        currency: 'EGP',
        icon: Icons.credit_card_rounded,
      );
      const bankAcc = AccountItem(
        id: '2',
        name: 'NBE Bank',
        type: 'bank',
        balance: 5000,
        currency: 'EGP',
        icon: Icons.account_balance_outlined,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => CreditCardDetailsModal.show(
                    context,
                    cardAccount: card,
                    availableSpendableAccounts: const [bankAcc],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open Card'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Card'));
      await tester.pumpAndSettle();

      expect(
        find.text('Saved account deleted or invalid — choose another'),
        findsOneWidget,
      );

      await tester.tap(find.text('Pay card'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Your saved default payment account was deleted or is no longer valid. Please choose another account.',
        ),
        findsOneWidget,
      );
    },
  );
}
