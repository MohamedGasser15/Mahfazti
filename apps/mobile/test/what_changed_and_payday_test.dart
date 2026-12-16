import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/recurring_income_models.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/recurring_income_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_recurring_income_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/recurring_income_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/what_changed_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: child,
    );
  }

  testWidgets('WhatChangedScreen shows empty state when no prior cycle data exists', (tester) async {
    final repo = _EmptyPrevWhatChangedRepo();

    await tester.pumpWidget(
      wrap(
        WhatChangedScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('What changed'), findsOneWidget);
    expect(find.textContaining('Nothing to compare yet'), findsOneWidget);
    expect(find.text('What is this?'), findsOneWidget);
  });

  testWidgets('WhatChangedScreen renders net diff and sorted category changes when prior cycle exists', (tester) async {
    final repo = _PopulatedWhatChangedRepo();

    await tester.pumpWidget(
      wrap(
        WhatChangedScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 9),
          accountLabel: 'Microbus',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('December 2026 · Microbus'), findsOneWidget);
    expect(find.text('-18,975'), findsOneWidget);
    expect(find.textContaining('less than last cycle'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('-5,230'), findsOneWidget);
    expect(find.text('Installments'), findsOneWidget);
    expect(find.text('+600'), findsOneWidget);
  });

  testWidgets('RecurringIncomeScreen displays empty state and triggers both actions', (tester) async {
    var addedRecurring = false;
    var addedCert = false;

    await tester.pumpWidget(
      wrap(
        RecurringIncomeScreen(
          currency: 'EGP',
          cycleDate: DateTime(2026, 12, 1),
          initialOverview: const RecurringIncomeOverview(
            expectedEachMonth: 7450,
            receivedThisCycle: 0,
            spentThisCycle: 8410,
          ),
          onAddRecurringIncomeOverride: () => addedRecurring = true,
          onAddBankCertificate: () => addedCert = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recurring income'), findsOneWidget);
    expect(find.text('EGP 7,450'), findsOneWidget);
    expect(find.text('EGP 8,410'), findsOneWidget);
    expect(find.text('EGP 960'), findsOneWidget);
    expect(find.text('No income set up yet'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add bank certificate'));
    await tester.pumpAndSettle();
    expect(addedCert, isTrue);

    await tester.tap(find.text('Add recurring income'));
    await tester.pumpAndSettle();
    expect(addedRecurring, isTrue);
  });

  testWidgets('RecurringIncomeScreen renders populated sources without blank screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
            ),
          ),
        ),
        home: RecurringIncomeScreen(
          currency: 'EGP',
          cycleDate: DateTime(2026, 12, 1),
          initialOverview: RecurringIncomeOverview(
            expectedEachMonth: 9200,
            receivedThisCycle: 0,
            spentThisCycle: 950,
            sources: [
              RecurringIncomeSource(
                id: 1,
                name: 'Salary',
                expectedAmount: 9000,
                currency: 'EGP',
                depositAccountId: 1,
                depositAccountName: 'Cash',
                frequency: 'monthly',
                nextExpectedDate: DateTime(2027, 1, 9),
              ),
              RecurringIncomeSource(
                id: 2,
                name: 'Side income',
                expectedAmount: 200,
                currency: 'EGP',
                depositAccountId: 1,
                depositAccountName: 'Cash',
                frequency: 'monthly',
                nextExpectedDate: DateTime(2027, 1, 9),
              ),
            ],
          ),
          onAddBankCertificate: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('EGP 9,200'), findsOneWidget);
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Side income'), findsOneWidget);

    // Tapping a source opens its details modal sheet
    await tester.tap(find.text('Salary'));
    await tester.pumpAndSettle();
    expect(find.text('Next expected'), findsOneWidget);
    expect(find.text('Deposit account'), findsOneWidget);
  });

  testWidgets('AddRecurringIncomeScreen supports Save source vs Save & record today and Auto-add warning', (tester) async {
    final fakeRepo = _FakeRecurringIncomeRepo();
    final fakeCatRepo = _FakeCategoryRepo();
    final accounts = [
      const AccountItem(
        id: '1',
        name: 'Cash',
        type: 'cash',
        icon: Icons.payments_outlined,
        balance: 1000,
        currency: 'EGP',
      ),
    ];

    await tester.pumpWidget(
      wrap(
        AddRecurringIncomeScreen(
          currency: 'EGP',
          accounts: accounts,
          repository: fakeRepo,
          categoryRepository: fakeCatRepo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Salary');
    await tester.enterText(find.byType(TextField).at(1), '15000');

    // Scroll down to Who adds it section and select Auto-add
    await tester.scrollUntilVisible(
      find.text('Auto-add'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto-add'));
    await tester.pumpAndSettle();
    expect(find.textContaining('automatically creates a real income transaction'), findsOneWidget);

    // Scroll to bottom actions and Save source without recording payment
    await tester.scrollUntilVisible(
      find.text('Save source'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save source'));
    await tester.pumpAndSettle();

    expect(fakeRepo.lastCreateRecordToday, isFalse);
    expect(fakeRepo.lastCreateMode, 'auto');
    expect(fakeRepo.lastCreatedName, 'Salary');
    expect(fakeRepo.lastCreatedAmount, 15000.0);
  });

  testWidgets('AddRecurringIncomeScreen fetches live FX rate when currency differs from deposit account', (tester) async {
    final fakeRepo = _FakeRecurringIncomeRepo();
    final fakeCatRepo = _FakeCategoryRepo();
    final accounts = [
      const AccountItem(
        id: '10',
        name: 'Cash',
        type: 'cash',
        icon: Icons.account_balance_wallet,
        balance: 5000,
        currency: 'EGP',
      ),
    ];
    String? requestedFrom;
    String? requestedTo;

    await tester.pumpWidget(
      wrap(
        AddRecurringIncomeScreen(
          currency: 'USD',
          accounts: accounts,
          repository: fakeRepo,
          categoryRepository: fakeCatRepo,
          existingSource: RecurringIncomeSource(
            id: 7,
            name: 'Remote Salary',
            expectedAmount: 100,
            currency: 'USD',
            depositAccountId: 10,
            frequency: 'monthly',
            nextExpectedDate: DateTime(2026, 12, 15),
          ),
          fetchExchangeRate: (from, to) async {
            requestedFrom = from;
            requestedTo = to;
            return 50.25;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedFrom, 'USD');
    expect(requestedTo, 'EGP');

    await tester.scrollUntilVisible(
      find.textContaining('1 USD = 50.25 EGP'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('1 USD = 50.25 EGP'), findsOneWidget);
    expect(find.textContaining('5,025 EGP'), findsOneWidget);
  });
}

class _FakeRecurringIncomeRepo extends RecurringIncomeRepository {
  bool? lastCreateRecordToday;
  String? lastCreateMode;
  String? lastCreatedName;
  double? lastCreatedAmount;

  @override
  Future<RecurringIncomeSource> createSource({
    required String name,
    int iconCode = 0,
    required double expectedAmount,
    required String currency,
    int? categoryId,
    required int depositAccountId,
    required String frequency,
    int? customInterval,
    String? customUnit,
    required DateTime nextExpectedDate,
    String recordingMode = 'manual',
    String? notes,
    bool recordTodayPayment = false,
    double? todayPaymentAmount,
    DateTime? todayPaymentDate,
    double? exchangeRate,
  }) async {
    lastCreateRecordToday = recordTodayPayment;
    lastCreateMode = recordingMode;
    lastCreatedName = name;
    lastCreatedAmount = expectedAmount;
    return RecurringIncomeSource(
      id: 1,
      name: name,
      expectedAmount: expectedAmount,
      currency: currency,
      depositAccountId: depositAccountId,
      frequency: frequency,
      nextExpectedDate: nextExpectedDate,
      recordingMode: recordingMode,
    );
  }
}

class _FakeCategoryRepo extends CategoryRepository {
  @override
  Future<List<Category>> getAllCategories() async {
    return [
      Category(
        id: 1,
        nameAr: 'راتب',
        nameEn: 'Salary',
      ),
    ];
  }
}

class _EmptyPrevWhatChangedRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    return const WalletSummary(
      totalIncome: 0,
      totalExpenses: 0,
      netSavings: 0,
      expensesByCategory: [],
      incomeByCategory: [],
      transactionCount: 0,
    );
  }
}

class _PopulatedWhatChangedRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    if (fromDate.year == 2026 && fromDate.month == 12) {
      return const WalletSummary(
        totalIncome: 7450,
        totalExpenses: 2280,
        netSavings: 5170,
        expensesByCategory: [
          CategorySummary(
            categoryId: 1,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            total: 1680,
            count: 5,
          ),
          CategorySummary(
            categoryId: 2,
            categoryNameAr: 'أقساط',
            categoryNameEn: 'Installments',
            total: 600,
            count: 1,
          ),
        ],
        incomeByCategory: [],
        transactionCount: 6,
      );
    }
    return const WalletSummary(
      totalIncome: 20000,
      totalExpenses: 21255,
      netSavings: -1255,
      expensesByCategory: [
        CategorySummary(
          categoryId: 1,
          categoryNameAr: 'طعام',
          categoryNameEn: 'Food',
          total: 6910,
          count: 12,
        ),
      ],
      incomeByCategory: [],
      transactionCount: 12,
    );
  }
}
