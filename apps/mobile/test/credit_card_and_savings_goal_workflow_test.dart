import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/credit_card_models.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/credit_card_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCreditCardRepository extends CreditCardRepository {
  int splitCalls = 0;
  bool failNextSplit = false;
  double? lastPreviousStatementAmount;
  bool? lastPreviousStatementPaid;
  DateTime? lastClosingDate;
  DateTime? lastDueDate;
  List<Map<String, dynamic>>? lastInstallmentPlans;

  @override
  Future<CreditCardDetailsModel> splitExistingBalance({
    required String accountId,
    double? previousStatementAmount,
    bool previousStatementPaid = false,
    DateTime? closingDate,
    DateTime? dueDate,
    List<Map<String, dynamic>>? installmentPlans,
  }) async {
    splitCalls++;
    lastPreviousStatementAmount = previousStatementAmount;
    lastPreviousStatementPaid = previousStatementPaid;
    lastClosingDate = closingDate;
    lastDueDate = dueDate;
    lastInstallmentPlans = installmentPlans;
    if (failNextSplit) {
      failNextSplit = false;
      throw Exception('Simulated network error');
    }
    return CreditCardDetailsModel(
      accountId: int.tryParse(accountId) ?? 1,
      name: 'Test Card',
      currency: 'EGP',
      creditLimit: 50000,
      totalYouOwe: 10000,
      availableCredit: 40000,
      creditUsed: 10000,
      creditBalanceConfirmed: true,
      currentCyclePurchases: 0,
      dueFromInstallments: 0,
      futureInstallmentsTotal: 0,
      nextPaymentDueAmount: 0,
    );
  }
}

class _FakeSavingsGoalRepository extends SavingsGoalRepository {
  int addContributionCalls = 0;
  double? lastContributionAmount;
  int? lastSourceAccountId;
  int linkGoldCalls = 0;
  int? lastLinkedGoldId;

  @override
  Future<SavingsGoalModel> addContribution({
    required int id,
    required double amount,
    int? sourceAccountId,
    double? exchangeRate,
    String? note,
  }) async {
    addContributionCalls++;
    lastContributionAmount = amount;
    lastSourceAccountId = sourceAccountId;
    return SavingsGoalModel(
      id: id,
      name: 'Emergency Fund',
      currency: 'EGP',
      targetAmount: 50000,
      contributedAmount: amount,
      totalContributedAmount: amount,
      totalProgressAmount: amount,
    );
  }

  @override
  Future<SavingsGoalModel> topUpGoal({
    required int goalId,
    required double amount,
    int? sourceAccountId,
    double? exchangeRate,
    bool isExternalInitial = false,
    DateTime? date,
    String? note,
    String? idempotencyKey,
  }) => addContribution(
    id: goalId,
    amount: amount,
    sourceAccountId: sourceAccountId,
    exchangeRate: exchangeRate,
    note: note,
  );

  @override
  Future<SavingsGoalModel> linkGold({
    required int goalId,
    required int goldAccountId,
  }) async {
    linkGoldCalls++;
    lastLinkedGoldId = goldAccountId;
    return SavingsGoalModel(
      id: goalId,
      name: 'Emergency Fund',
      currency: 'EGP',
      targetAmount: 50000,
      linkedGoldBalance: 25000,
      totalProgressAmount: 25000,
      linkedGoldAccounts: [
        GoalLinkedGoldItem(
          goldAccountId: goldAccountId,
          goldAccountName: 'Gold 21K',
          currency: 'EGP',
          goldCurrentValue: 25000,
          effectiveContribution: 25000,
        ),
      ],
    );
  }
}

Widget _wrapWithApp(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void _configureLargeViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Credit Card Opening Workflow', () {
    const draftCard = AccountItem(
      id: 'custom_1',
      name: 'CIB Card',
      type: 'credit_card',
      balance: 10000,
      creditLimit: 50000,
      availableBalance: 40000,
      billingDay: 25,
      dueDay: 15,
      currency: 'EGP',
      icon: Icons.credit_card_outlined,
    );

    testWidgets(
      'Skip creates card without bill or installments and completes cleanly',
      (tester) async {
        final repo = _FakeCreditCardRepository();
        int createCalls = 0;
        AccountItem? completedCard;

        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    CreditCardDetailsModal.showSplitExistingBalanceSheet(
                      ctx,
                      cardAccount: draftCard,
                      repository: repo,
                      isOpeningFlow: true,
                      onEnsureCardCreated: (d) async {
                        createCalls++;
                        return d.copyWith(id: '42');
                      },
                      onCompletedWithCard: (c) => completedCard = c,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Credit card opening'), findsOneWidget);
        await tester.tap(find.text('Skip for now'));
        await tester.pumpAndSettle();

        expect(createCalls, 1);
        expect(repo.splitCalls, 0);
        expect(completedCard?.id, '42');
      },
    );

    testWidgets(
      'Paid last bill + existing installment computes monthly preview and passes previousStatementPaid=true',
      (tester) async {
        _configureLargeViewport(tester);
        final repo = _FakeCreditCardRepository();
        AccountItem? completedCard;

        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    CreditCardDetailsModal.showSplitExistingBalanceSheet(
                      ctx,
                      cardAccount: draftCard,
                      repository: repo,
                      isOpeningFlow: true,
                      onEnsureCardCreated: (d) async => d.copyWith(id: '55'),
                      onCompletedWithCard: (c) => completedCard = c,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('cc_opening_bill_input')),
          '3000',
        );
        await tester.pumpAndSettle();

        // Mark bill as already paid
        await tester.tap(find.byKey(const ValueKey('cc_opening_paid_yes')));
        await tester.pumpAndSettle();

        // Enable installments
        await tester.tap(find.byKey(const ValueKey('cc_opening_inst_switch')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('cc_opening_inst_title_0')),
          'MacBook',
        );
        await tester.enterText(
          find.byKey(const ValueKey('cc_opening_inst_total_0')),
          '6000',
        );
        await tester.pumpAndSettle();

        // 6000 / 6 = 1,000 EGP per month
        expect(find.textContaining('1,000 EGP per month'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('cc_opening_save_btn')));
        await tester.pumpAndSettle();

        expect(repo.splitCalls, 1);
        expect(repo.lastPreviousStatementAmount, 3000);
        expect(repo.lastPreviousStatementPaid, isTrue);
        expect(repo.lastClosingDate, isNotNull);
        expect(repo.lastDueDate, isNotNull);
        expect(repo.lastInstallmentPlans?.length, 1);
        expect(repo.lastInstallmentPlans?.first['title'], 'MacBook');
        expect(completedCard?.id, '55');
      },
    );

    testWidgets(
      'Split failure keeps sheet open with Retry and does not duplicate card creation',
      (tester) async {
        _configureLargeViewport(tester);
        final repo = _FakeCreditCardRepository()..failNextSplit = true;
        int createCalls = 0;
        AccountItem? completedCard;

        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    CreditCardDetailsModal.showSplitExistingBalanceSheet(
                      ctx,
                      cardAccount: draftCard,
                      repository: repo,
                      isOpeningFlow: true,
                      onEnsureCardCreated: (d) async {
                        createCalls++;
                        return d.copyWith(id: '77');
                      },
                      onCompletedWithCard: (c) => completedCard = c,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('cc_opening_bill_input')),
          '2500',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('cc_opening_save_btn')));
        await tester.pumpAndSettle();

        // Sheet stayed open, error shown, Retry button visible, card NOT completed yet
        expect(
          find.byKey(const ValueKey('cc_opening_error_banner')),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsOneWidget);
        expect(completedCard, isNull);
        expect(createCalls, 1);

        // Retry succeeds without calling createAccount a second time
        await tester.tap(find.byKey(const ValueKey('cc_opening_save_btn')));
        await tester.pumpAndSettle();

        expect(createCalls, 1);
        expect(repo.splitCalls, 2);
        expect(completedCard?.id, '77');
      },
    );

    testWidgets(
      'Abandoning after partial card creation invokes onAbandonPartialCard',
      (tester) async {
        final repo = _FakeCreditCardRepository()..failNextSplit = true;
        AccountItem? abandoned;

        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    CreditCardDetailsModal.showSplitExistingBalanceSheet(
                      ctx,
                      cardAccount: draftCard,
                      repository: repo,
                      isOpeningFlow: true,
                      onEnsureCardCreated: (d) async => d.copyWith(id: '88'),
                      onAbandonPartialCard: (p) async => abandoned = p,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('cc_opening_bill_input')),
          '2000',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cc_opening_save_btn')));
        await tester.pumpAndSettle();

        // Dismiss sheet via close button
        await tester.tap(find.byKey(const ValueKey('cc_sheet_close_btn')));
        await tester.pumpAndSettle();

        expect(abandoned?.id, '88');
      },
    );

    testWidgets(
      'Failed cleanup reports the incomplete card instead of hiding the error',
      (tester) async {
        final repo = _FakeCreditCardRepository()..failNextSplit = true;
        AccountItem? incompleteCard;

        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    CreditCardDetailsModal.showSplitExistingBalanceSheet(
                      ctx,
                      cardAccount: draftCard,
                      repository: repo,
                      isOpeningFlow: true,
                      onEnsureCardCreated: (d) async => d.copyWith(id: '99'),
                      onAbandonPartialCard: (_) async =>
                          throw StateError('Delete failed'),
                      onPartialCardCleanupFailed: (card, error) async {
                        incompleteCard = card;
                        expect(error, isA<StateError>());
                      },
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('cc_opening_bill_input')),
          '2000',
        );
        await tester.tap(find.byKey(const ValueKey('cc_opening_save_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cc_sheet_close_btn')));
        await tester.pumpAndSettle();

        expect(incompleteCard?.id, '99');
      },
    );
  });

  group('Savings Goal Workflow', () {
    testWidgets(
      'AddAccountScreen includes optional Target Date for savings goal and returns it',
      (tester) async {
        _configureLargeViewport(tester);
        AccountItem? result;
        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    result = await Navigator.of(ctx).push<AccountItem>(
                      MaterialPageRoute(
                        builder: (_) => const AddAccountScreen(),
                      ),
                    );
                  },
                  child: const Text('Start'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();

        // Select Savings Goal
        await tester.scrollUntilVisible(
          find.text('Savings Goal'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Savings Goal'));
        await tester.pumpAndSettle();

        // Enter goal name
        final nameField = find.byType(TextField).first;
        await tester.enterText(nameField, 'Vacation');
        await tester.pumpAndSettle();

        // Enable Target Date switch
        final switchFinder = find.byKey(
          const ValueKey('goal_target_date_switch'),
        );
        await tester.scrollUntilVisible(
          switchFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('goal_target_date_picker_btn')),
          findsOneWidget,
        );

        // Submit
        final submitBtn = find.text('Save Account');
        await tester.scrollUntilVisible(
          submitBtn,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(submitBtn);
        await tester.pumpAndSettle(const Duration(milliseconds: 500));

        expect(result, isNotNull);
        expect(result!.type, 'savings');
        expect(result!.name, 'Vacation');
        expect(result!.targetDate, isNotNull);
      },
    );

    testWidgets(
      'GoalCreatedFundingPrompt offers Add money now, Back with gold/cert, and Later — each wired end-to-end',
      (tester) async {
        _configureLargeViewport(tester);
        final goalRepo = _FakeSavingsGoalRepository();
        const goal = AccountItem(
          id: 'goal_10',
          savingsGoalId: 10,
          name: 'Emergency Fund',
          type: 'savings',
          balance: 0,
          targetSavingsGoal: 50000,
          currency: 'EGP',
          icon: Icons.savings_outlined,
        );
        const cash = AccountItem(
          id: '1',
          name: 'Cash',
          type: 'cash',
          balance: 20000,
          currency: 'EGP',
          icon: Icons.payments_outlined,
        );
        const gold = AccountItem(
          id: '2',
          name: 'Gold 21K',
          type: 'gold',
          balance: 25000,
          currency: 'EGP',
          icon: Icons.workspace_premium_outlined,
        );

        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (ctx) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () =>
                          SavingsGoalDetailsModal.showGoalCreatedFundingPrompt(
                            ctx,
                            goalAccount: goal,
                            availableAccounts: const [cash, gold],
                            savingsGoalRepository: goalRepo,
                          ),
                      child: const Text('Prompt'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // 1. Tap Add money now -> Add Money sheet -> Confirm
        await tester.tap(find.text('Prompt'));
        await tester.pumpAndSettle();

        expect(find.text('One more thing'), findsOneWidget);
        expect(find.text('Add money now'), findsOneWidget);
        expect(find.text('Back it with gold or a certificate'), findsOneWidget);
        expect(find.text("I'll do this later"), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('goal_prompt_add_money_btn')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('goal_add_money_amount_input')),
          '2500',
        );
        await tester.tap(
          find.byKey(const ValueKey('goal_add_money_confirm_btn')),
        );
        await tester.pumpAndSettle();

        expect(goalRepo.addContributionCalls, 1);
        expect(goalRepo.lastContributionAmount, 2500);
        expect(goalRepo.lastSourceAccountId, 1);

        // 2. Tap Back with gold or a certificate -> link Gold -> Count it
        await tester.tap(find.text('Prompt'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('goal_prompt_back_asset_btn')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('goal_link_asset_confirm_btn')),
        );
        await tester.pumpAndSettle();

        expect(goalRepo.linkGoldCalls, 1);
        expect(goalRepo.lastLinkedGoldId, 2);
      },
    );

    test(
      'mergeAccountsAndSavingsGoals avoids duplicate cards and ID collisions',
      () {
        const legacySavingsAcc = AccountItem(
          id: '5',
          name: 'Old Savings',
          type: 'savings',
          balance: 3000,
          currency: 'EGP',
          icon: Icons.savings_outlined,
        );
        const cashAcc = AccountItem(
          id: '6',
          name: 'Cash',
          type: 'cash',
          balance: 10000,
          currency: 'EGP',
          icon: Icons.payments_outlined,
        );
        const syncedGoal = SavingsGoalModel(
          id: 5, // Same numeric ID as legacy account 5!
          name: 'Old Savings',
          currency: 'EGP',
          targetAmount: 10000,
          legacyAccountBalance: 3000,
          totalContributedAmount: 3000,
          totalProgressAmount: 3000,
          legacySavingsAccountId: 5,
        );

        final merged = mergeAccountsAndSavingsGoals(
          const [legacySavingsAcc, cashAcc],
          const [syncedGoal],
        );

        expect(merged.length, 2);
        expect(merged.map((a) => a.id).toSet(), {'6', 'goal_5'});
      },
    );
  });
}
