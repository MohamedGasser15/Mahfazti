import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/financial_analytics_screen.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWalletRepository extends WalletRepository {
  @override
  Future<WalletHomeData> getHomeData({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    return WalletHomeData(
      balance: WalletBalance(
        totalBalance: 25000,
        totalDeposits: 10000,
        totalWithdrawals: 4000,
      ),
      recentTransactions: const [],
      totalTransactionCount: 5,
    );
  }

  @override
  Future<WalletSummary> getSummary({
    DateTime? fromDate,
    DateTime? toDate,
    int? accountId,
  }) async {
    return WalletSummary(
      totalIncome: 10000,
      totalExpenses: 4000,
      netSavings: 6000,
      transactionCount: 8,
      expensesByCategory: const [
        CategorySummary(
          categoryId: 1,
          categoryNameAr: 'تسوق',
          categoryNameEn: 'Shopping',
          total: 1500,
          count: 2,
        ),
        CategorySummary(
          categoryId: 2,
          categoryNameAr: 'طعام',
          categoryNameEn: 'Food',
          total: 1000,
          count: 3,
        ),
        CategorySummary(
          categoryId: 3,
          categoryNameAr: 'تعليم',
          categoryNameEn: 'Education',
          total: 800,
          count: 1,
        ),
        CategorySummary(
          categoryId: 4,
          categoryNameAr: 'سيارة',
          categoryNameEn: 'Car Things',
          total: 500,
          count: 1,
        ),
        CategorySummary(
          categoryId: 5,
          categoryNameAr: 'كهرباء',
          categoryNameEn: 'Electricity',
          total: 200,
          count: 1,
        ),
      ],
      incomeByCategory: const [
        CategorySummary(
          categoryId: 8,
          categoryNameAr: 'راتب',
          categoryNameEn: 'Salary',
          total: 10000,
          count: 1,
        ),
      ],
    );
  }

  @override
  Future<BudgetDto> getBudget({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    return BudgetDto.fromJson({'monthlyBudget': 0});
  }
}

Widget _wrapScreen(WalletRepository repo) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ar')],
    home: FinancialAnalyticsScreen(walletRepository: repo),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (methodCall) async => null,
    );

    SharedPreferences.setMockInitialValues({
      'selected_currency': 'EGP',
    });
    await SharedPrefs.init();
  });

  testWidgets('Tapping Savings rate card opens Where It Goes breakdown modal sheet', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_wrapScreen(_FakeWalletRepository()));
    await tester.pumpAndSettle();

    // Verify computed 60% savings rate ((10000 - 4000) / 10000)
    expect(find.text('Savings rate'), findsOneWidget);
    expect(find.textContaining('60%'), findsWidgets);
    expect(find.textContaining('of what you earned'), findsOneWidget);

    // Tap on the Savings rate card
    await tester.tap(find.text('Savings rate'));
    await tester.pumpAndSettle();

    // Verify the modal sheet appeared with injected categories
    expect(find.text('Where it goes'), findsOneWidget);
    expect(find.textContaining('that came in'), findsOneWidget);
    expect(find.text('Shopping'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Education'), findsOneWidget);
    expect(find.text('Car Things'), findsOneWidget);
    expect(find.text('Electricity'), findsOneWidget);
  });

  testWidgets('Where It Goes modal displays Groups filter and aggregates spending when groups exist', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await CategoryGroupService.saveGroup(
      CategoryGroup(
        id: 'living_essentials',
        name: 'Living Essentials',
        colorValue: 0xFF10B981,
        iconIndex: 1,
        createdAt: DateTime.now(),
      ),
    );
    await CategoryGroupService.assignCategoryToGroup(1, 'living_essentials');
    await CategoryGroupService.assignCategoryToGroup(2, 'living_essentials');

    await tester.pumpWidget(_wrapScreen(_FakeWalletRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Savings rate'));
    await tester.pumpAndSettle();

    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Groups'), findsOneWidget);

    await tester.tap(find.text('Groups'));
    await tester.pumpAndSettle();

    expect(find.text('Living Essentials'), findsOneWidget);
    expect(find.text('Ungrouped'), findsOneWidget);

    await CategoryGroupService.deleteGroup('living_essentials');
  });
}
