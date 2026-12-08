import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/certificate_models.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/certificate_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class _FakeCertificateRepository extends CertificateRepository {
  CertificateDetailsModel details;
  bool recordCalled = false;
  bool deleteSubCalled = false;
  bool acknowledgeCalled = false;
  bool transferGoalCalled = false;
  String? transferGoalError;
  int? lastTransferToId;
  double? lastTransferAmount;
  double? lastExpectedPrincipal;
  String? lastIdempotencyKey;

  _FakeCertificateRepository(this.details);

  @override
  Future<CertificateDetailsModel> getDetails(String accountId) async => details;

  @override
  Future<CertificatePayoutModel> recordIncome({
    required String accountId,
    required double amount,
    int? depositAccountId,
    DateTime? scheduledDate,
    DateTime? paidDate,
    double? exchangeRate,
    String? note,
  }) async {
    recordCalled = true;
    final payout = CertificatePayoutModel(
      id: 101,
      certificateAccountId: details.accountId,
      depositAccountId: depositAccountId ?? 2,
      depositAccountName: 'NBE Bank',
      depositAccountCurrency: 'EGP',
      scheduledDate: scheduledDate ?? DateTime(2026, 12, 30),
      paidDate: paidDate ?? DateTime(2026, 12, 30),
      amount: amount,
      depositedAmount: amount,
      source: 'manual',
    );
    details = CertificateDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      principalAmount: details.principalAmount,
      annualYieldRate: details.annualYieldRate,
      payoutFrequency: details.payoutFrequency,
      expectedPayoutPerPeriod: details.expectedPayoutPerPeriod,
      expectedMonthlyEquivalent: details.expectedMonthlyEquivalent,
      startedDate: details.startedDate,
      nextExpectedDate: DateTime(2027, 1, 30),
      depositAccountId: details.depositAccountId,
      depositAccountName: details.depositAccountName,
      depositAccountCurrency: details.depositAccountCurrency,
      depositAccountValid: details.depositAccountValid,
      autoAddIncome: details.autoAddIncome,
      subscriptionActive: details.subscriptionActive,
      totalEarned: details.totalEarned + amount,
      paymentHistory: [payout, ...details.paymentHistory],
    );
    return payout;
  }

  @override
  Future<CertificateDetailsModel> deleteSubscription(String accountId) async {
    deleteSubCalled = true;
    details = CertificateDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      principalAmount: details.principalAmount,
      annualYieldRate: details.annualYieldRate,
      payoutFrequency: details.payoutFrequency,
      expectedPayoutPerPeriod: details.expectedPayoutPerPeriod,
      expectedMonthlyEquivalent: details.expectedMonthlyEquivalent,
      startedDate: details.startedDate,
      nextExpectedDate: null,
      depositAccountId: details.depositAccountId,
      depositAccountName: details.depositAccountName,
      depositAccountCurrency: details.depositAccountCurrency,
      depositAccountValid: details.depositAccountValid,
      autoAddIncome: false,
      subscriptionActive: false,
      totalEarned: details.totalEarned,
      paymentHistory: details.paymentHistory,
    );
    return details;
  }

  @override
  Future<CertificateDetailsModel> acknowledgeMaturity(String accountId) async {
    acknowledgeCalled = true;
    details = CertificateDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      institutionNameEn: details.institutionNameEn,
      institutionNameAr: details.institutionNameAr,
      principalAmount: details.principalAmount,
      annualYieldRate: details.annualYieldRate,
      payoutFrequency: details.payoutFrequency,
      expectedPayoutPerPeriod: details.expectedPayoutPerPeriod,
      expectedMonthlyEquivalent: details.expectedMonthlyEquivalent,
      startedDate: details.startedDate,
      nextExpectedDate: null,
      maturityDate: details.maturityDate,
      depositAccountId: details.depositAccountId,
      depositAccountName: details.depositAccountName,
      depositAccountCurrency: details.depositAccountCurrency,
      depositAccountValid: details.depositAccountValid,
      autoAddIncome: false,
      subscriptionActive: false,
      isMatured: true,
      maturityAcknowledged: true,
      isDueToday: false,
      lifecycleStatus: 'matured',
      totalEarned: details.totalEarned,
      paymentHistory: details.paymentHistory,
    );
    return details;
  }

  @override
  Future<CertificateDetailsModel> transferMaturedPrincipalToGoal({
    required String accountId,
    required int toAccountId,
    required double amount,
    double? expectedAvailablePrincipal,
    String? idempotencyKey,
    String? note,
  }) async {
    if (transferGoalError != null) {
      lastIdempotencyKey = idempotencyKey;
      throw Exception(transferGoalError);
    }
    transferGoalCalled = true;
    lastTransferToId = toAccountId;
    lastTransferAmount = amount;
    lastExpectedPrincipal = expectedAvailablePrincipal;
    if (lastIdempotencyKey != null) {
      expect(idempotencyKey, lastIdempotencyKey);
    }
    lastIdempotencyKey = idempotencyKey;
    details = CertificateDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      institutionNameEn: details.institutionNameEn,
      institutionNameAr: details.institutionNameAr,
      principalAmount: (details.principalAmount - amount).clamp(
        0,
        double.infinity,
      ),
      annualYieldRate: details.annualYieldRate,
      payoutFrequency: details.payoutFrequency,
      expectedPayoutPerPeriod: details.expectedPayoutPerPeriod,
      expectedMonthlyEquivalent: details.expectedMonthlyEquivalent,
      startedDate: details.startedDate,
      nextExpectedDate: null,
      maturityDate: details.maturityDate,
      depositAccountId: details.depositAccountId,
      depositAccountName: details.depositAccountName,
      depositAccountCurrency: details.depositAccountCurrency,
      depositAccountValid: details.depositAccountValid,
      autoAddIncome: false,
      subscriptionActive: false,
      isMatured: true,
      maturityAcknowledged: true,
      isDueToday: false,
      lifecycleStatus: 'matured',
      totalEarned: details.totalEarned,
      paymentHistory: details.paymentHistory,
    );
    return details;
  }

  int? lastLinkedGoalId;
  String? lastLinkedTargetKind;
  int? lastUnlinkedGoalId;
  String? lastUnlinkedTargetKind;

  @override
  Future<CertificateDetailsModel> linkToGoal({
    required String accountId,
    required int goalAccountId,
    String targetKind = 'savings_goal',
  }) async {
    lastLinkedGoalId = goalAccountId;
    lastLinkedTargetKind = targetKind;
    details = CertificateDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      principalAmount: details.principalAmount,
      annualYieldRate: details.annualYieldRate,
      payoutFrequency: details.payoutFrequency,
      expectedPayoutPerPeriod: details.expectedPayoutPerPeriod,
      expectedMonthlyEquivalent: details.expectedMonthlyEquivalent,
      startedDate: details.startedDate,
      nextExpectedDate: details.nextExpectedDate,
      maturityDate: details.maturityDate,
      depositAccountId: details.depositAccountId,
      depositAccountName: details.depositAccountName,
      depositAccountCurrency: details.depositAccountCurrency,
      depositAccountValid: details.depositAccountValid,
      autoAddIncome: details.autoAddIncome,
      subscriptionActive: details.subscriptionActive,
      isMatured: details.isMatured,
      maturityAcknowledged: details.maturityAcknowledged,
      isDueToday: details.isDueToday,
      lifecycleStatus: details.lifecycleStatus,
      totalEarned: details.totalEarned,
      paymentHistory: details.paymentHistory,
      linkedGoals: [
        CertificateLinkedGoalModel(
          goalAccountId: goalAccountId,
          goalName: 'House Goal',
          currency: details.currency,
          goalBalance: 10000,
          targetSavingsGoal: 50000,
          linkedPrincipalContribution: details.principalAmount,
        ),
      ],
    );
    return details;
  }

  @override
  Future<CertificateDetailsModel> unlinkFromGoal({
    required String accountId,
    required int goalAccountId,
    String targetKind = 'savings_goal',
  }) async {
    lastUnlinkedGoalId = goalAccountId;
    lastUnlinkedTargetKind = targetKind;
    details = CertificateDetailsModel(
      accountId: details.accountId,
      name: details.name,
      currency: details.currency,
      principalAmount: details.principalAmount,
      annualYieldRate: details.annualYieldRate,
      payoutFrequency: details.payoutFrequency,
      expectedPayoutPerPeriod: details.expectedPayoutPerPeriod,
      expectedMonthlyEquivalent: details.expectedMonthlyEquivalent,
      startedDate: details.startedDate,
      nextExpectedDate: details.nextExpectedDate,
      maturityDate: details.maturityDate,
      depositAccountId: details.depositAccountId,
      depositAccountName: details.depositAccountName,
      depositAccountCurrency: details.depositAccountCurrency,
      depositAccountValid: details.depositAccountValid,
      autoAddIncome: details.autoAddIncome,
      subscriptionActive: details.subscriptionActive,
      isMatured: details.isMatured,
      maturityAcknowledged: details.maturityAcknowledged,
      isDueToday: details.isDueToday,
      lifecycleStatus: details.lifecycleStatus,
      totalEarned: details.totalEarned,
      paymentHistory: details.paymentHistory,
      linkedGoals: const [],
    );
    return details;
  }
}

void main() {
  test(
    'AnalyticsController computes monthly yield from actual rate (no 24% fallback)',
    () {
      final yield20 =
          AnalyticsController.computeMonthlyCertificateYieldForAccount(
            principalInBase: 100000,
            annualYieldRate: 20,
            subscriptionActive: true,
          );
      expect(yield20, 1666.67);

      final yieldStopped =
          AnalyticsController.computeMonthlyCertificateYieldForAccount(
            principalInBase: 100000,
            annualYieldRate: 20,
            subscriptionActive: false,
          );
      expect(yieldStopped, 0.0);
    },
  );

  testWidgets(
    'CertificateDetailsModal renders details, records income, and stops subscription without deleting principal',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 10,
          name: 'NBE 20% Certificate',
          currency: 'EGP',
          institutionNameEn: 'National Bank of Egypt',
          principalAmount: 100000,
          annualYieldRate: 20,
          payoutFrequency: 'monthly',
          expectedPayoutPerPeriod: 1666.67,
          expectedMonthlyEquivalent: 1666.67,
          startedDate: DateTime(2026, 11, 30),
          nextExpectedDate: DateTime(2026, 12, 30),
          depositAccountId: 2,
          depositAccountName: 'NBE Bank',
          depositAccountCurrency: 'EGP',
          depositAccountValid: true,
          autoAddIncome: true,
          subscriptionActive: true,
          totalEarned: 0,
        ),
      );

      const certAcc = AccountItem(
        id: '10',
        name: 'NBE 20% Certificate',
        type: 'certificate',
        balance: 100000,
        currency: 'EGP',
        icon: Icons.verified_rounded,
      );
      const bankAcc = AccountItem(
        id: '2',
        name: 'NBE Bank',
        type: 'bank',
        balance: 50000,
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
                  onPressed: () => CertificateDetailsModal.show(
                    context,
                    certificateAccount: certAcc,
                    availableAccounts: const [bankAcc],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open Cert'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Cert'));
      await tester.pumpAndSettle();

      expect(find.text('100,000 EGP'), findsOneWidget);
      expect(find.text('Rate: 20.00%'), findsOneWidget);
      expect(find.text('NBE Bank (EGP)'), findsOneWidget);
      expect(find.text('Auto-add ON'), findsOneWidget);

      // Record income manually
      await tester.tap(find.byKey(const ValueKey('cert_record_income_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cert_record_submit_btn')));
      await tester.pumpAndSettle();
      expect(fakeRepo.recordCalled, isTrue);
      expect(find.text('+1,666.67 EGP'), findsOneWidget);

      // Delete Subscription keeps 100,000 EGP principal and stops schedule
      await tester.tap(find.byKey(const ValueKey('cert_delete_sub_btn')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('cert_confirm_delete_sub_btn')),
      );
      await tester.pumpAndSettle();
      expect(fakeRepo.deleteSubCalled, isTrue);
      expect(find.text('Stopped'), findsOneWidget);
      expect(find.text('100,000 EGP'), findsOneWidget);
    },
  );

  test(
    'Calendar date helpers preserve exact YYYY-MM-DD without timezone shift',
    () {
      final localMidnight = DateTime(2026, 12, 10);
      final iso = formatCertificateCalendarDateIso(localMidnight);
      expect(iso, startsWith('2026-12-10T00:00:00.000Z'));
      final parsed = parseCertificateCalendarDate(iso);
      expect(parsed, DateTime(2026, 12, 10));
    },
  );

  testWidgets(
    'CertificateDetailsModal shows matured card even when subscriptionActive is false, and completes Leave it once',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 11,
          name: 'Weekly Matured Cert',
          currency: 'EGP',
          institutionNameEn: 'CIB Bank',
          principalAmount: 52000,
          annualYieldRate: 10,
          payoutFrequency: 'weekly',
          expectedPayoutPerPeriod: 100,
          expectedMonthlyEquivalent: 433.33,
          startedDate: DateTime(2026, 11, 1),
          nextExpectedDate: null,
          maturityDate: DateTime(2026, 12, 1),
          depositAccountId: 2,
          depositAccountName: 'NBE Bank',
          depositAccountCurrency: 'EGP',
          depositAccountValid: true,
          autoAddIncome: false,
          subscriptionActive: false,
          isMatured: true,
          maturityAcknowledged: false,
          isDueToday: false,
          lifecycleStatus: 'matured',
          totalEarned: 200,
        ),
      );

      const certAcc = AccountItem(
        id: '11',
        name: 'Weekly Matured Cert',
        type: 'certificate',
        balance: 52000,
        currency: 'EGP',
        icon: Icons.verified_rounded,
      );
      const bankAcc = AccountItem(
        id: '2',
        name: 'NBE Bank',
        type: 'bank',
        balance: 50000,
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
                  onPressed: () => CertificateDetailsModal.show(
                    context,
                    certificateAccount: certAcc,
                    availableAccounts: const [bankAcc],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open Matured Cert'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Matured Cert'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('cert_matured_card')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cert_matured_leave_btn')),
        findsOneWidget,
      );
      expect(find.text('52,000 EGP'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('cert_matured_leave_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('cert_matured_leave_btn')));
      await tester.pumpAndSettle();

      expect(fakeRepo.acknowledgeCalled, isTrue);
      expect(find.byKey(const ValueKey('cert_matured_card')), findsNothing);
      expect(
        find.byKey(const ValueKey('cert_matured_acknowledged_banner')),
        findsOneWidget,
      );
      expect(find.text('Matured'), findsWidgets);
    },
  );

  testWidgets(
    'CertificateDetailsModal Move to a goal transfers principal and Start new certificate invokes flow',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 11,
          name: 'Matured Cert',
          currency: 'EGP',
          principalAmount: 52000,
          annualYieldRate: 10,
          payoutFrequency: 'monthly',
          expectedPayoutPerPeriod: 433.33,
          expectedMonthlyEquivalent: 433.33,
          startedDate: DateTime(2025, 12, 1),
          nextExpectedDate: null,
          maturityDate: DateTime(2026, 12, 1),
          depositAccountId: 2,
          depositAccountName: 'NBE Bank',
          depositAccountCurrency: 'EGP',
          depositAccountValid: true,
          autoAddIncome: false,
          subscriptionActive: false,
          isMatured: true,
          maturityAcknowledged: false,
          lifecycleStatus: 'matured',
        ),
      );

      const certAcc = AccountItem(
        id: '11',
        name: 'Matured Cert',
        type: 'certificate',
        balance: 52000,
        currency: 'EGP',
        icon: Icons.verified_rounded,
      );
      const goalAcc = AccountItem(
        id: '3',
        name: 'Car Goal',
        type: 'savings',
        balance: 10000,
        currency: 'EGP',
        icon: Icons.savings_outlined,
      );

      bool newCertResult = false;
      bool newCertTriggered = false;
      fakeRepo.transferGoalError =
          'Certificate principal balance has changed. Please refresh and try again.';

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
                  onPressed: () => CertificateDetailsModal.show(
                    context,
                    certificateAccount: certAcc,
                    availableAccounts: const [goalAcc],
                    repository: fakeRepo,
                    onStartNewCertificate: (_) async {
                      newCertTriggered = true;
                      return newCertResult;
                    },
                  ),
                  child: const Text('Open Cert Actions'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Cert Actions'));
      await tester.pumpAndSettle();

      // 1. Cancel Start a new certificate -> must NOT acknowledge maturity
      await tester.ensureVisible(
        find.byKey(const ValueKey('cert_matured_new_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('cert_matured_new_btn')));
      await tester.pumpAndSettle();
      expect(newCertTriggered, isTrue);
      expect(fakeRepo.acknowledgeCalled, isFalse);
      expect(find.byKey(const ValueKey('cert_matured_card')), findsOneWidget);

      // 2. Atomic Transfer to goal: failure (e.g. balance changed) must show error and NOT acknowledge maturity
      await tester.ensureVisible(
        find.byKey(const ValueKey('cert_matured_goal_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('cert_matured_goal_btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('cert_move_goal_confirm_btn')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('cert_move_goal_confirm_btn')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Certificate principal balance has changed. Please refresh and try again.',
        ),
        findsOneWidget,
      );
      expect(fakeRepo.transferGoalCalled, isFalse);
      expect(fakeRepo.acknowledgeCalled, isFalse);

      // 3. Atomic Transfer to goal: success updates principal & acknowledges maturity in one call
      fakeRepo.transferGoalError = null;
      await tester.tap(
        find.byKey(const ValueKey('cert_move_goal_confirm_btn')),
      );
      await tester.pumpAndSettle();

      expect(fakeRepo.transferGoalCalled, isTrue);
      expect(fakeRepo.acknowledgeCalled, isFalse);
      expect(fakeRepo.lastTransferToId, 3);
      expect(fakeRepo.lastTransferAmount, 52000);
      expect(fakeRepo.lastExpectedPrincipal, 52000);
      expect(
        find.byKey(const ValueKey('cert_matured_acknowledged_banner')),
        findsOneWidget,
      );
      expect(
        find.text('Matured — principal fully transferred.'),
        findsOneWidget,
      );
      expect(find.text('0 EGP'), findsOneWidget);

      // 4. Reset maturityAcknowledged and test Start a new certificate success
      fakeRepo.acknowledgeCalled = false;
      newCertResult = true;
      fakeRepo.details = CertificateDetailsModel(
        accountId: 11,
        name: 'Matured Cert',
        currency: 'EGP',
        principalAmount: 52000,
        annualYieldRate: 10,
        payoutFrequency: 'monthly',
        expectedPayoutPerPeriod: 433.33,
        expectedMonthlyEquivalent: 433.33,
        isMatured: true,
        maturityAcknowledged: false,
        lifecycleStatus: 'matured',
      );
      Navigator.of(tester.element(find.byType(Scaffold))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Cert Actions'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('cert_matured_new_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('cert_matured_new_btn')));
      await tester.pumpAndSettle();

      expect(fakeRepo.acknowledgeCalled, isTrue);
      expect(
        find.byKey(const ValueKey('cert_matured_acknowledged_banner')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AddAccountScreen shows matured certificate as selected funding source with balance',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const maturedCert = AccountItem(
        id: '11',
        name: 'Matured Cert',
        type: 'certificate',
        balance: 52000,
        currency: 'EGP',
        icon: Icons.verified_rounded,
      );
      const bankAcc = AccountItem(
        id: '2',
        name: 'NBE Bank',
        type: 'bank',
        balance: 10000,
        currency: 'EGP',
        icon: Icons.account_balance_outlined,
      );

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ar')],
          home: AddAccountScreen(
            currencyCode: 'EGP',
            initialTypeId: 'certificate',
            initialPrincipalAmount: 52000,
            initialFundingSourceAccountId: '11',
            initialAccounts: [maturedCert, bankAcc],
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Matured Cert · 52,000 EGP'), findsOneWidget);
    },
  );

  testWidgets(
    'CertificateDetailsModal links and unlinks certificate to savings goal without moving money',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 12,
          name: 'Active Goal Cert',
          currency: 'EGP',
          principalAmount: 30000,
          annualYieldRate: 18,
          payoutFrequency: 'monthly',
          expectedPayoutPerPeriod: 450,
          expectedMonthlyEquivalent: 450,
          depositAccountId: 2,
          depositAccountName: 'NBE Bank',
          depositAccountCurrency: 'EGP',
          depositAccountValid: true,
          subscriptionActive: true,
        ),
      );

      const certAcc = AccountItem(
        id: '12',
        name: 'Active Goal Cert',
        type: 'certificate',
        balance: 30000,
        currency: 'EGP',
        icon: Icons.verified_rounded,
      );
      const goalAcc = AccountItem(
        id: '3',
        name: 'House Goal',
        type: 'savings',
        balance: 10000,
        currency: 'EGP',
        icon: Icons.savings_outlined,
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
                  onPressed: () => CertificateDetailsModal.show(
                    context,
                    certificateAccount: certAcc,
                    availableAccounts: const [goalAcc],
                    repository: fakeRepo,
                  ),
                  child: const Text('Open Link Goal Test'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Link Goal Test'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('cert_linked_goals_section')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('cert_link_goal_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('cert_link_goal_btn')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('cert_link_goal_confirm_btn')),
      );
      await tester.pumpAndSettle();

      expect(find.text('House Goal'), findsOneWidget);
      expect(
        find.text('Goal: 10,000 + Cert: 30,000 of 50,000 EGP'),
        findsOneWidget,
      );
      expect(find.text('30,000 EGP'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('cert_unlink_goal_btn_3')));
      await tester.pumpAndSettle();
      expect(find.text('House Goal'), findsNothing);
    },
  );

  testWidgets(
    'SavingsGoalDetailsModal displays target progress, linked certificates, and supports linking',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 12,
          name: 'Backed Cert',
          currency: 'EGP',
          principalAmount: 30000,
          annualYieldRate: 18,
          payoutFrequency: 'monthly',
          expectedPayoutPerPeriod: 450,
          expectedMonthlyEquivalent: 450,
        ),
      );

      const goalAcc = AccountItem(
        id: '3',
        name: 'House Goal',
        type: 'savings',
        balance: 10000,
        currency: 'EGP',
        targetSavingsGoal: 50000,
        linkedCertificatesBalance: 15000,
        linkedCertificates: [
          GoalLinkedCertificateItem(
            certificateAccountId: 12,
            certificateName: 'Backed Cert',
            currency: 'EGP',
            certificatePrincipal: 30000,
            effectiveContribution: 15000,
            sharedAcrossGoalsCount: 2,
          ),
        ],
        icon: Icons.savings_outlined,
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
                  onPressed: () => SavingsGoalDetailsModal.show(
                    context,
                    goalAccount: goalAcc,
                    availableAccounts: const [goalAcc],
                    certificateRepository: fakeRepo,
                  ),
                  child: const Text('Open Goal'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Goal'));
      await tester.pumpAndSettle();

      expect(find.text('25,000 EGP'), findsOneWidget);
      expect(find.text('of 50,000 EGP'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Direct cash'), findsOneWidget);
      expect(find.text('Linked assets'), findsOneWidget);
      expect(find.text('Backed Cert'), findsOneWidget);
      expect(
        find.text('Goal share: 15,000 EGP (shared across 2 goals)'),
        findsOneWidget,
      );
    },
  );

  test(
    'AccountItem.isSpendableAccount excludes savings goals & certificates, and SavingsGoalModel parses JSON',
    () {
      const bank = AccountItem(
        id: '1',
        name: 'CIB',
        type: 'bank',
        balance: 10000,
        icon: Icons.account_balance,
      );
      const savings = AccountItem(
        id: '2',
        name: 'Legacy Goal',
        type: 'savings',
        balance: 20000,
        icon: Icons.savings_outlined,
      );
      const cert = AccountItem(
        id: '3',
        name: 'NBE Cert',
        type: 'certificate',
        balance: 30000,
        icon: Icons.verified_rounded,
      );
      expect(bank.isSpendableAccount, isTrue);
      expect(savings.isSpendableAccount, isFalse);
      expect(cert.isSpendableAccount, isFalse);

      final parsedGoal = SavingsGoalModel.fromJson({
        'id': 7,
        'name': 'Emergency Fund',
        'currency': 'EGP',
        'targetAmount': 100000,
        'contributedAmount': 5000,
        'legacyAccountBalance': 20000,
        'totalContributedAmount': 25000,
        'linkedCertificatesBalance': 33.34,
        'totalProgressAmount': 25033.34,
      });
      expect(parsedGoal.id, 7);
      expect(parsedGoal.targetAmount, 100000);
      expect(parsedGoal.totalProgressAmount, 25033.34);
    },
  );

  test(
    'mergeAccountsAndSavingsGoals shows independent goals, deduplicates legacy savings, and avoids ID collision',
    () {
      const bank = AccountItem(
        id: '1',
        name: 'CIB Bank',
        type: 'bank',
        balance: 10000,
        icon: Icons.account_balance,
      );
      const legacySavings = AccountItem(
        id: '5',
        name: 'Legacy Goal #5',
        type: 'savings',
        balance: 20000,
        targetSavingsGoal: 50000,
        icon: Icons.savings_outlined,
      );
      const goals = [
        // Independent goal with ID 5 (collides numerically with legacy Account #5!)
        SavingsGoalModel(
          id: 5,
          name: 'Independent Goal #5',
          currency: 'EGP',
          targetAmount: 40000,
          contributedAmount: 3000,
          totalContributedAmount: 3000,
          linkedCertificatesBalance: 15000,
          totalProgressAmount: 18000,
        ),
        // Synced goal for legacy Account #5
        SavingsGoalModel(
          id: 9,
          name: 'Legacy Goal #5',
          currency: 'EGP',
          targetAmount: 50000,
          legacyAccountBalance: 20000,
          totalContributedAmount: 20000,
          legacySavingsAccountId: 5,
          linkedCertificatesBalance: 10000,
          totalProgressAmount: 30000,
        ),
      ];

      final merged = mergeAccountsAndSavingsGoals(const [
        bank,
        legacySavings,
      ], goals);

      // 1 bank + 2 goals (no duplicate legacy card!)
      expect(merged.length, 3);
      expect(merged.where((a) => a.isSavingsGoal).length, 2);

      final indep = merged.firstWhere((a) => a.savingsGoalId == 5);
      expect(indep.id, 'goal_5');
      expect(indep.isIndependentSavingsGoal, isTrue);
      expect(indep.isSpendableAccount, isFalse);

      final legacy = merged.firstWhere((a) => a.legacySavingsAccountId == 5);
      expect(legacy.id, 'goal_9');
      expect(legacy.isIndependentSavingsGoal, isFalse);
      expect(legacy.balance, 20000);
      expect(legacy.linkedCertificatesBalance, 10000);

      // JSON cache round-trip preserves goal IDs and linked backing
      final roundTripped = AccountItem.fromJson(indep.toJson());
      expect(roundTripped.savingsGoalId, 5);
      expect(roundTripped.isIndependentSavingsGoal, isTrue);
      expect(roundTripped.linkedCertificatesBalance, 15000);
    },
  );

  test(
    'failed goal refresh keeps cached goal cards alongside fresh accounts',
    () {
      const oldBank = AccountItem(
        id: '1',
        name: 'Old bank',
        type: 'bank',
        balance: 100,
        icon: Icons.account_balance,
      );
      const freshBank = AccountItem(
        id: '1',
        name: 'Fresh bank',
        type: 'bank',
        balance: 200,
        icon: Icons.account_balance,
      );
      const legacyAccount = AccountItem(
        id: '5',
        name: 'Legacy account',
        type: 'savings',
        balance: 300,
        icon: Icons.savings_outlined,
      );
      const legacyGoal = AccountItem(
        id: 'goal_9',
        name: 'Legacy goal',
        type: 'savings',
        balance: 300,
        savingsGoalId: 9,
        legacySavingsAccountId: 5,
        icon: Icons.savings_outlined,
      );
      const independentGoal = AccountItem(
        id: 'goal_5',
        name: 'Independent goal',
        type: 'savings',
        balance: 50,
        savingsGoalId: 5,
        icon: Icons.savings_outlined,
      );

      final merged = mergeAccountsAndCachedSavingsGoals(
        const [freshBank, legacyAccount],
        const [oldBank, legacyGoal, independentGoal],
      );

      expect(merged.map((a) => a.id), ['1', 'goal_9', 'goal_5']);
      expect(merged.first.balance, 200);
    },
  );

  testWidgets(
    'certificate picker keeps a legacy account with the same numeric ID as a linked goal',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 12,
          name: 'Collision certificate',
          currency: 'EGP',
          principalAmount: 1000,
          annualYieldRate: 10,
          payoutFrequency: 'monthly',
          expectedPayoutPerPeriod: 8,
          expectedMonthlyEquivalent: 8,
          linkedGoals: const [
            CertificateLinkedGoalModel(
              goalAccountId: 5,
              targetKind: 'savings_goal',
              goalName: 'Linked independent goal',
              currency: 'EGP',
              goalBalance: 100,
              linkedPrincipalContribution: 1000,
            ),
          ],
        ),
      );
      const certificate = AccountItem(
        id: '12',
        name: 'Collision certificate',
        type: 'certificate',
        balance: 1000,
        currency: 'EGP',
        icon: Icons.verified_rounded,
      );
      const legacy = AccountItem(
        id: '5',
        name: 'Legacy account #5',
        type: 'savings',
        balance: 200,
        currency: 'EGP',
        icon: Icons.savings_outlined,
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
              builder: (context) => ElevatedButton(
                onPressed: () => CertificateDetailsModal.show(
                  context,
                  certificateAccount: certificate,
                  availableAccounts: const [legacy],
                  repository: repo,
                ),
                child: const Text('Open collision certificate'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open collision certificate'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('cert_link_goal_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('cert_link_goal_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Legacy account #5'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey('cert_link_goal_confirm_btn')),
      );
      await tester.pumpAndSettle();
      expect(repo.lastLinkedGoalId, 5);
      expect(repo.lastLinkedTargetKind, 'legacy_account');
    },
  );

  testWidgets(
    'SavingsGoalDetailsModal routes unlink via explicit savings_goal targetKind on ID collision',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = _FakeCertificateRepository(
        CertificateDetailsModel(
          accountId: 12,
          name: 'Backed Cert',
          currency: 'EGP',
          principalAmount: 30000,
          annualYieldRate: 18,
          payoutFrequency: 'monthly',
          expectedPayoutPerPeriod: 450,
          expectedMonthlyEquivalent: 450,
        ),
      );

      const indepGoal = AccountItem(
        id: 'goal_5',
        name: 'Independent Goal #5',
        type: 'savings',
        balance: 3000,
        currency: 'EGP',
        savingsGoalId: 5,
        targetSavingsGoal: 40000,
        linkedCertificatesBalance: 30000,
        linkedCertificates: [
          GoalLinkedCertificateItem(
            certificateAccountId: 12,
            certificateName: 'Backed Cert',
            currency: 'EGP',
            certificatePrincipal: 30000,
            effectiveContribution: 30000,
          ),
        ],
        icon: Icons.savings_outlined,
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
                  onPressed: () => SavingsGoalDetailsModal.show(
                    context,
                    goalAccount: indepGoal,
                    availableAccounts: const [indepGoal],
                    certificateRepository: fakeRepo,
                  ),
                  child: const Text('Open Indep Goal'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Indep Goal'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('goal_unlink_cert_btn_12')));
      await tester.pumpAndSettle();

      expect(fakeRepo.lastUnlinkedGoalId, 5);
      expect(fakeRepo.lastUnlinkedTargetKind, 'savings_goal');
    },
  );
}
