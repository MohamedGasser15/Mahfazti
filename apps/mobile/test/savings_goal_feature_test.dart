import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/goals_overview_sheet.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class _LegacyGoalRepository extends SavingsGoalRepository {
  _LegacyGoalRepository(this.goal);

  final SavingsGoalModel goal;
  bool failNextLoad = true;

  @override
  Future<List<SavingsGoalModel>> getGoals() async {
    if (failNextLoad) {
      failNextLoad = false;
      throw Exception('Temporary goal loading error');
    }
    return [goal];
  }

  @override
  Future<List<SavingsGoalTransactionModel>> getTransactions(int goalId) async =>
      [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Goal card copyWith keeps its identity, target, and linked balances', () {
    const goal = SavingsGoalModel(
      id: 81,
      name: 'Travel goal',
      currency: 'EGP',
      targetAmount: 90000,
      linkedCertificatesBalance: 12000,
      legacySavingsAccountId: 27,
    );
    final copied = goal.toGoalAccountItem().copyWith(
      icon: Icons.flight_outlined,
    );
    expect(copied.savingsGoalId, 81);
    expect(copied.legacySavingsAccountId, 27);
    expect(copied.targetSavingsGoal, 90000);
    expect(copied.linkedCertificatesBalance, 12000);
  });

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SavingsGoalModel statuses & pace', () {
    test('evaluates completed, asset-only completed, overdue, behind, onTrack', () {
      final now = DateTime(2026, 6, 15);

      final cashCompleted = SavingsGoalModel(
        id: 1,
        name: 'Emergency',
        currency: 'EGP',
        targetAmount: 10000,
        contributedAmount: 10000,
        totalContributedAmount: 10000,
        totalProgressAmount: 10000,
        targetDate: DateTime(2026, 12, 1),
      );
      expect(cashCompleted.evaluateStatus(now: now), SavingsGoalStatus.completed);
      expect(cashCompleted.isCompletedViaLinkedAssetsOnly, isFalse);

      final assetCompleted = SavingsGoalModel(
        id: 2,
        name: 'Car',
        currency: 'EGP',
        targetAmount: 50000,
        contributedAmount: 0,
        totalContributedAmount: 0,
        linkedCertificatesBalance: 50000,
        totalProgressAmount: 50000,
      );
      expect(assetCompleted.evaluateStatus(now: now), SavingsGoalStatus.completed);
      expect(assetCompleted.isCompletedViaLinkedAssetsOnly, isTrue);

      final overdue = SavingsGoalModel(
        id: 3,
        name: 'Trip',
        currency: 'EGP',
        targetAmount: 10000,
        contributedAmount: 4000,
        totalContributedAmount: 4000,
        totalProgressAmount: 4000,
        targetDate: DateTime(2026, 6, 1),
      );
      expect(overdue.evaluateStatus(now: now), SavingsGoalStatus.overdue);

      final behind = SavingsGoalModel(
        id: 4,
        name: 'Phone',
        currency: 'EGP',
        targetAmount: 10000,
        contributedAmount: 2000,
        totalContributedAmount: 2000,
        totalProgressAmount: 2000,
        targetDate: DateTime(2026, 7, 1),
      );
      expect(behind.evaluateStatus(now: now), SavingsGoalStatus.behind);

      final onTrack = SavingsGoalModel(
        id: 5,
        name: 'House',
        currency: 'EGP',
        targetAmount: 12000,
        contributedAmount: 6000,
        totalContributedAmount: 6000,
        totalProgressAmount: 6000,
        targetDate: DateTime(2026, 12, 15),
      );
      expect(onTrack.evaluateStatus(now: now), SavingsGoalStatus.onTrack);
      expect(onTrack.requiredMonthlyPace(now: now), isNotNull);
    });
  });

  testWidgets('Goal details keeps the app sheet colors in light and dark states', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cases = [
      (
        AccountItem(
          id: '1',
          name: 'Active goal',
          type: 'savings',
          balance: 18500,
          targetSavingsGoal: 100000,
          linkedCertificatesBalance: 50000,
          currency: 'EGP',
          icon: Icons.savings_outlined,
        ),
        'On track',
      ),
      (
        AccountItem(
          id: '2',
          name: 'Empty goal',
          type: 'savings',
          balance: 0,
          targetSavingsGoal: 80000,
          currency: 'EGP',
          icon: Icons.savings_outlined,
        ),
        'Not started',
      ),
      (
        AccountItem(
          id: '3',
          name: 'Asset backed goal',
          type: 'savings',
          balance: 0,
          targetSavingsGoal: 50000,
          linkedCertificatesBalance: 50000,
          currency: 'EGP',
          icon: Icons.savings_outlined,
        ),
        'Backed by assets',
      ),
      (
        AccountItem(
          id: '4',
          name: 'Late goal',
          type: 'savings',
          balance: 42000,
          targetSavingsGoal: 100000,
          targetDate: DateTime(2020, 1, 1),
          currency: 'EGP',
          icon: Icons.savings_outlined,
        ),
        'Overdue',
      ),
    ];

    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final (goal, expectedStatus) in cases) {
        await tester.pumpWidget(
          MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => SavingsGoalDetailsModal.show(
                    context,
                    goalAccount: goal,
                    availableAccounts: [goal],
                  ),
                  child: const Text('Open goal'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open goal'));
        await tester.pumpAndSettle();

        final surface = tester.widget<Container>(
          find.byKey(const ValueKey('goal_details_surface')),
        );
        expect(
          (surface.decoration! as BoxDecoration).color,
          brightness == Brightness.dark
              ? const Color(0xFF16161A)
              : const Color(0xFFF7F8F8),
        );
        expect(find.text(expectedStatus), findsOneWidget);
        expect(find.text('Direct cash'), findsOneWidget);
        expect(find.text('Linked assets'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('Legacy empty goal resolves before funding and can set a target', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _LegacyGoalRepository(
      const SavingsGoalModel(
        id: 81,
        name: 'Travel goal',
        currency: 'EGP',
        targetAmount: 0,
        legacySavingsAccountId: 27,
      ),
    );
    const legacyAccount = AccountItem(
      id: '27',
      name: 'Travel goal',
      type: 'savings',
      balance: 0,
      currency: 'EGP',
      icon: Icons.savings_outlined,
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => SavingsGoalDetailsModal.show(
                context,
                goalAccount: legacyAccount,
                availableAccounts: const [legacyAccount],
                savingsGoalRepository: repo,
              ),
              child: const Text('Open goal'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open goal'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('goal_resolution_retry_btn')), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('goal_details_add_money_btn')),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const ValueKey('goal_resolution_retry_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('goal_resolution_retry_btn')), findsNothing);
    expect(find.byKey(const ValueKey('goal_set_target_action')), findsOneWidget);
    expect(find.text('Progress'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('goal_details_add_money_btn')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('goal_set_target_action')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('goal_edit_target_input')), findsOneWidget);
  });

  group('AnalyticsController wealth & spendable consistency', () {
    test('includes independent SavingsGoal direct cash once in Net Worth, never in Spendable', () async {
      final controller = AnalyticsController(
        accountsWithSourceFetcher: () async => (
          accounts: [
            AccountItem(
              id: '1',
              name: 'CIB',
              type: 'bank',
              balance: 10000,
              icon: Icons.account_balance,
              currency: 'EGP',
            ),
            // Merged independent goal item must NOT be double-counted
            AccountItem(
              id: 'goal_7',
              name: 'Vacation',
              type: 'savings',
              balance: 5000,
              icon: Icons.savings_outlined,
              currency: 'EGP',
              savingsGoalId: 7,
              targetSavingsGoal: 20000,
            ),
          ],
          isFromCache: false,
        ),
        savingsGoalsFetcher: () async => [
          const SavingsGoalModel(
            id: 7,
            name: 'Vacation',
            currency: 'EGP',
            targetAmount: 20000,
            contributedAmount: 5000,
            totalContributedAmount: 5000,
            totalProgressAmount: 5000,
          ),
        ],
        wealthSummaryFetcher: () async => TotalWealthSummaryModel(
          netWorth: 15000,
          totalLiquidBalance: 10000,
          totalAssetsValue: 5000,
          totalDebtsAndCredit: 0,
          accountsCount: 1,
          baseCurrency: 'EGP',
          conversionStatus: 'complete',
          unconvertedCurrencies: const [],
        ),
      );

      await controller.refresh();
      expect(controller.spendable, 10000);
      expect(controller.totalAssets, 15000);
      expect(controller.netWorth, 15000);
      expect(controller.savingsGoals.length, 1);
    });
  });

  group('GoalsOverviewSheet & Post-Create Funding Prompt UI', () {
    testWidgets('GoalsOverviewSheet renders empty state and populated Arabic RTL', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => GoalsOverviewSheet.show(
                      context,
                      availableAccounts: const [],
                      initialGoals: const [
                        SavingsGoalModel(
                          id: 1,
                          name: 'صندوق الطوارئ',
                          currency: 'EGP',
                          targetAmount: 20000,
                          contributedAmount: 5000,
                          totalContributedAmount: 5000,
                          linkedCertificatesBalance: 10000,
                          totalProgressAmount: 15000,
                        ),
                      ],
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('goals_overview_summary_card')), findsOneWidget);
      expect(find.text('صندوق الطوارئ'), findsOneWidget);
      expect(find.textContaining('5,000'), findsWidgets);
      expect(find.textContaining('10,000'), findsWidgets);
    });

    testWidgets('GoalsOverviewSheet renders separate summaries for EGP and USD goals in LTR', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: ThemeData.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => GoalsOverviewSheet.show(
                    context,
                    availableAccounts: const [],
                    initialGoals: const [
                      SavingsGoalModel(
                        id: 1,
                        name: 'EGP Goal',
                        currency: 'EGP',
                        targetAmount: 20000,
                        contributedAmount: 4000,
                        totalContributedAmount: 4000,
                        totalProgressAmount: 4000,
                      ),
                      SavingsGoalModel(
                        id: 2,
                        name: 'USD Goal',
                        currency: 'USD',
                        targetAmount: 1000,
                        contributedAmount: 250,
                        totalContributedAmount: 250,
                        linkedGoldBalance: 300,
                        totalProgressAmount: 550,
                      ),
                    ],
                  ),
                  child: const Text('Open Multi'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Multi'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('goals_summary_currency_EGP')), findsOneWidget);
      expect(find.byKey(const ValueKey('goals_summary_currency_USD')), findsOneWidget);
      expect(find.text('EGP Goal'), findsOneWidget);
      expect(find.text('USD Goal'), findsOneWidget);
      expect(find.textContaining('250'), findsWidgets);
      expect(find.textContaining('4,000'), findsWidgets);
    });

    testWidgets('Post-create funding prompt displays all three SAY-aligned choices', (tester) async {
      final goalAcc = AccountItem(
        id: 'goal_10',
        name: 'Emergency Fund',
        type: 'savings',
        balance: 0,
        icon: Icons.savings_outlined,
        currency: 'EGP',
        savingsGoalId: 10,
        targetSavingsGoal: 20000,
      );

      await tester.pumpWidget(
        MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => SavingsGoalDetailsModal.showGoalCreatedFundingPrompt(
                    context,
                    goalAccount: goalAcc,
                    availableAccounts: const [],
                  ),
                  child: const Text('Prompt'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Prompt'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('goal_prompt_add_money_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal_prompt_back_asset_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal_prompt_later_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('goal_prompt_later_btn')));
      await tester.pumpAndSettle();
    });
  });
}
