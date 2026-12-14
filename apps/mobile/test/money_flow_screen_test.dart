import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/income_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/money_flow_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeFlowWalletRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    if (fromDate.year == 2026 && fromDate.month == 12) {
      return const WalletSummary(
        totalIncome: 13000,
        totalExpenses: 950,
        netSavings: 12050,
        expensesByCategory: [
          CategorySummary(
            categoryId: 1,
            categoryNameAr: 'صيانة السيارة',
            categoryNameEn: 'Car Care',
            total: 900,
            count: 1,
          ),
          CategorySummary(
            categoryId: 2,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            total: 50,
            count: 1,
          ),
        ],
        incomeByCategory: [
          CategorySummary(
            categoryId: 10,
            categoryNameAr: 'راتب',
            categoryNameEn: 'Salary',
            total: 13000,
            count: 1,
          ),
        ],
        transactionCount: 3,
      );
    }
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer();
  });

  Widget wrap(Widget child) {
    return MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    );
  }

  testWidgets('MoneyFlowScreen navigates to IncomeBreakdownScreen on In and SpendingBreakdownScreen on Out', (tester) async {
    final repo = _FakeFlowWalletRepo();

    await tester.pumpWidget(
      wrap(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Money Flow'), findsOneWidget);
    expect(find.text('Kept'), findsOneWidget);
    expect(find.text('EGP 12,050'), findsOneWidget);
    expect(find.text('More came in than you spent.'), findsOneWidget);
    expect(find.text('EGP 13,000'), findsOneWidget);
    expect(find.text('EGP 950'), findsOneWidget);
    expect(find.text('BY CYCLE'), findsOneWidget);
    expect(
      find.text('Your cycle history builds up from next cycle.'),
      findsOneWidget,
    );

    // Tap In -> opens IncomeBreakdownScreen
    await tester.tap(find.text('In').first);
    await tester.pumpAndSettle();

    expect(find.byType(IncomeBreakdownScreen), findsOneWidget);
    expect(find.text('Income breakdown'), findsOneWidget);
    expect(find.text('Where it goes'), findsOneWidget);
    expect(find.text('Car Care'), findsOneWidget);
    expect(find.text('Savings'), findsOneWidget);
    expect(find.text('Where it comes from'), findsOneWidget);
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Tap a row to see its transactions.'), findsOneWidget);

    // Back to Money Flow and tap Out -> opens SpendingBreakdownScreen
    Navigator.of(tester.element(find.byType(IncomeBreakdownScreen))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Out'));
    await tester.pumpAndSettle();

    expect(find.byType(SpendingBreakdownScreen), findsOneWidget);
    expect(
      find.text('Tap a group to open it. Tap a category to see its transactions.'),
      findsOneWidget,
    );
  });

  testWidgets('MoneyFlowScreen renders BY CYCLE paired bars when prior cycle data exists', (tester) async {
    final repo = _PriorCycleFlowWalletRepo();

    await tester.pumpWidget(
      wrap(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 9),
          accountLabel: 'Microbus',
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();

    expect(find.text('December 2026 · Microbus'), findsOneWidget);
    expect(find.text('Overspent'), findsOneWidget);
    expect(find.text('EGP 960'), findsOneWidget);
    expect(find.text('Sep'), findsOneWidget);
    expect(find.text('Oct'), findsOneWidget);
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);
    expect(find.text('+1.2k'), findsOneWidget);
    expect(find.text('-960'), findsOneWidget);
    expect(find.textContaining('Average kept'), findsOneWidget);

    await tester.tap(find.text('In').first);
    await tester.pumpAndSettle();
    expect(find.text('December 2026 · Microbus'), findsOneWidget);
    expect(
      find.textContaining('more than the EGP 7,450', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('MoneyFlowScreen scopes In/Out/Kept to selected account, shows All accounts default, and shows partial currency notice', (tester) async {
    final repo = _AccountScopedFlowWalletRepo();

    // 1. Cash account (accountId = 1)
    await tester.pumpWidget(
      wrap(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 9),
          initialAccountId: 1,
          accountLabel: 'Cash',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('December 2026 · Cash'), findsOneWidget);
    expect(find.text('EGP 14,800'), findsOneWidget);
    expect(find.text('EGP 15,000'), findsOneWidget);
    expect(find.text('EGP 200'), findsOneWidget);

    // 2. All accounts (initialAccountId = null, no explicit accountLabel) + partial currency
    await tester.pumpWidget(
      wrap(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 9),
          initialAccountId: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('December 2026 · All accounts'), findsOneWidget);
    expect(find.text('EGP 21,765'), findsOneWidget);
    expect(find.textContaining('USD'), findsOneWidget);
  });
}

class _AccountScopedFlowWalletRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    if (fromDate.year == 2026 && fromDate.month == 12) {
      if (accountId == 1) {
        return const WalletSummary(
          totalIncome: 15000,
          totalExpenses: 200,
          netSavings: 14800,
          expensesByCategory: [
            CategorySummary(
              categoryId: 2,
              categoryNameAr: 'طعام',
              categoryNameEn: 'Food',
              total: 200,
              count: 2,
            ),
          ],
          incomeByCategory: [
            CategorySummary(
              categoryId: 1,
              categoryNameAr: 'راتب',
              categoryNameEn: 'Salary',
              total: 15000,
              count: 1,
            ),
          ],
          transactionCount: 3,
        );
      }
      return const WalletSummary(
        totalIncome: 23000,
        totalExpenses: 1235,
        netSavings: 21765,
        expensesByCategory: [],
        incomeByCategory: [],
        transactionCount: 7,
        conversionStatus: 'partial',
        unconvertedCurrencies: ['USD'],
      );
    }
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

class _PriorCycleFlowWalletRepo extends WalletRepository {
  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    if (fromDate.year == 2026 && fromDate.month == 12) {
      return const WalletSummary(
        totalIncome: 7450,
        totalExpenses: 8410,
        netSavings: -960,
        expensesByCategory: [
          CategorySummary(
            categoryId: 1,
            categoryNameAr: 'تعليم',
            categoryNameEn: 'Education',
            total: 2450,
            count: 6,
          ),
        ],
        incomeByCategory: [],
        transactionCount: 6,
      );
    }
    if (fromDate.year == 2026 && fromDate.month == 11) {
      return const WalletSummary(
        totalIncome: 5200,
        totalExpenses: 4000,
        netSavings: 1200,
        expensesByCategory: [],
        incomeByCategory: [],
        transactionCount: 2,
      );
    }
    return const WalletSummary(
      totalIncome: 360,
      totalExpenses: 0,
      netSavings: 360,
      expensesByCategory: [],
      incomeByCategory: [],
      transactionCount: 1,
    );
  }
}
