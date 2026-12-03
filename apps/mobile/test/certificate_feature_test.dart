import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/certificate_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/certificate_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class _FakeCertificateRepository extends CertificateRepository {
  CertificateDetailsModel details;
  bool recordCalled = false;
  bool deleteSubCalled = false;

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
}

void main() {
  test('AnalyticsController computes monthly yield from actual rate (no 24% fallback)', () {
    final yield20 = AnalyticsController.computeMonthlyCertificateYieldForAccount(
      principalInBase: 100000,
      annualYieldRate: 20,
      subscriptionActive: true,
    );
    expect(yield20, 1666.67);

    final yieldStopped = AnalyticsController.computeMonthlyCertificateYieldForAccount(
      principalInBase: 100000,
      annualYieldRate: 20,
      subscriptionActive: false,
    );
    expect(yieldStopped, 0.0);
  });

  testWidgets('CertificateDetailsModal renders details, records income, and stops subscription without deleting principal', (tester) async {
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
    await tester.tap(find.byKey(const ValueKey('cert_confirm_delete_sub_btn')));
    await tester.pumpAndSettle();
    expect(fakeRepo.deleteSubCalled, isTrue);
    expect(find.text('Stopped'), findsOneWidget);
    expect(find.text('100,000 EGP'), findsOneWidget);
  });
}
