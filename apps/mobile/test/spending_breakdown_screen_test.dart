import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBreakdownAccountRepo extends AccountRepository {
  final List<AccountItem> accounts;
  _FakeBreakdownAccountRepo(this.accounts);

  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async {
    return accounts;
  }
}

class _FakeBreakdownWalletRepo extends WalletRepository {
  Future<WalletSummary> Function(DateTime from, DateTime to, int? accountId)?
      onGetSummary;
  Future<TransactionListResponse> Function(int page, int pageSize, int? categoryId)?
      onGetTransactions;

  _FakeBreakdownWalletRepo({
    this.onGetSummary,
    this.onGetTransactions,
  });

  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    if (onGetSummary != null) {
      return onGetSummary!(fromDate, toDate, accountId);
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

  @override
  Future<TransactionListResponse> getTransactions({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    if (onGetTransactions != null) {
      return onGetTransactions!(page, pageSize, categoryId);
    }
    return const TransactionListResponse(
      transactions: [],
      totalCount: 0,
      page: 1,
      pageSize: 50,
      totalPages: 1,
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

  Widget buildTestWidget({
    required Widget child,
    bool isAr = false,
    Brightness brightness = Brightness.light,
  }) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      locale: Locale(isAr ? 'ar' : 'en'),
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

  testWidgets('Empty month shows real empty state and NEVER SpendingBreakdownSeed data', (tester) async {
    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, _) async => const WalletSummary(
        totalIncome: 0,
        totalExpenses: 0,
        netSavings: 0,
        expensesByCategory: [],
        incomeByCategory: [],
        transactionCount: 0,
      ),
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 5, 1),
          nowOverride: DateTime(2026, 5, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(find.text('May 2026'), findsOneWidget);
    expect(find.text('No expenses recorded'), findsOneWidget);
    expect(find.text('EGP 0'), findsOneWidget);
    expect(find.text('Shopping'), findsNothing);
    expect(find.text('Car Things'), findsNothing);
  });

  testWidgets('Error state shows Retry button and recovers on retry', (tester) async {
    int attempts = 0;
    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, _) async {
        attempts++;
        if (attempts == 1) {
          throw Exception('Network down');
        }
        return const WalletSummary(
          totalIncome: 0,
          totalExpenses: 450,
          netSavings: -450,
          expensesByCategory: [
            CategorySummary(
              categoryId: 1,
              categoryNameAr: 'طعام',
              categoryNameEn: 'Food',
              total: 450,
              count: 3,
            ),
          ],
          incomeByCategory: [],
          transactionCount: 3,
        );
      },
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 5, 1),
          nowOverride: DateTime(2026, 5, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(find.text('Failed to load spending breakdown'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(find.text('Food'), findsOneWidget);
    expect(find.text('EGP 450'), findsAtLeastNWidgets(1));
  });

  testWidgets('Dynamic month navigation crosses year boundaries and discards stale month responses', (tester) async {
    final janCompleter = Completer<WalletSummary>();
    final decCompleter = Completer<WalletSummary>();

    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (from, _, _) {
        if (from.year == 2026 && from.month == 1) return janCompleter.future;
        return decCompleter.future;
      },
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 1, 1),
          nowOverride: DateTime(2026, 1, 20),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('January 2026'), findsOneWidget);

    // Navigate back across year boundary to December 2025 while Jan is still in flight
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pump();
    expect(find.text('December 2025'), findsOneWidget);

    // Dec 2025 resolves first
    decCompleter.complete(
      const WalletSummary(
        totalIncome: 0,
        totalExpenses: 900,
        netSavings: -900,
        expensesByCategory: [
          CategorySummary(
            categoryId: 5,
            categoryNameAr: 'سفر',
            categoryNameEn: 'Travel',
            total: 900,
            count: 2,
          ),
        ],
        incomeByCategory: [],
        transactionCount: 2,
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Travel'), findsOneWidget);

    // Stale Jan 2026 resolves later -> MUST NOT overwrite December 2025
    janCompleter.complete(
      const WalletSummary(
        totalIncome: 0,
        totalExpenses: 111,
        netSavings: -111,
        expensesByCategory: [
          CategorySummary(
            categoryId: 6,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            total: 111,
            count: 1,
          ),
        ],
        incomeByCategory: [],
        transactionCount: 1,
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Travel'), findsOneWidget);
    expect(find.text('Coffee'), findsNothing);
  });

  testWidgets('Hybrid single-page view sorts descending, expands group dropdowns, and keeps ungrouped categories standalone', (tester) async {
    SharedPreferences.setMockInitialValues({
      WalletCacheService.scopedAccountKey('user_category_groups_v1'): <String>[
        '{"id":"g1","name":"Living","colorValue":4281389441,"iconIndex":0,"createdAt":"2026-01-01T00:00:00.000"}'
      ],
      WalletCacheService.scopedAccountKey('user_category_group_mapping_v1'):
          '{"1":"g1","99":"deleted_group"}',
    });
    await SharedPrefs.init();

    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, _) async => const WalletSummary(
        totalIncome: 0,
        totalExpenses: 785,
        netSavings: -785,
        expensesByCategory: [
          CategorySummary(
            categoryId: -1,
            categoryNameAr: 'رسوم تحويل',
            categoryNameEn: 'Transfer Fees',
            total: 15,
            count: 1,
          ),
          CategorySummary(
            categoryId: 1,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            total: 500,
            count: 2,
          ),
          CategorySummary(
            categoryId: 99,
            categoryNameAr: 'هدايا',
            categoryNameEn: 'Gifts',
            total: 270,
            count: 1,
          ),
        ],
        incomeByCategory: [],
        transactionCount: 4,
        baseCurrency: 'EGP',
        conversionStatus: 'partial',
        unconvertedCurrencies: ['EUR'],
      ),
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 4, 1),
          nowOverride: DateTime(2026, 4, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(find.text('EGP 785'), findsAtLeastNWidgets(1));
    expect(
      find.text('Expenses in EUR lack exchange rates and are excluded from totals.'),
      findsOneWidget,
    );

    // No Categories/Groups tab switcher; single hybrid view
    expect(find.text('Categories'), findsNothing);
    expect(find.text('Groups'), findsNothing);
    expect(find.text('Ungrouped'), findsNothing);

    // Living (500) collapsed -> Food is hidden until dropdown expands; Gifts (270) and Transfer Fees (15) are standalone
    expect(find.text('Living'), findsOneWidget);
    expect(find.text('1 categories · 63%'), findsOneWidget);
    expect(find.text('Food'), findsNothing);
    expect(find.text('Gifts'), findsOneWidget);
    expect(find.text('Transfer Fees'), findsOneWidget);

    // Sorted descending by amount: Living (500) above Gifts (270) above Transfer Fees (15)
    final livingY = tester.getTopLeft(find.text('Living')).dy;
    final giftsY = tester.getTopLeft(find.text('Gifts')).dy;
    final feesY = tester.getTopLeft(find.text('Transfer Fees')).dy;
    expect(livingY < giftsY, isTrue);
    expect(giftsY < feesY, isTrue);

    // Tap Living to expand dropdown and show child category Food
    await tester.tap(find.text('Living'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
  });

  testWidgets('Category detail paginates beyond 50 transactions and refreshes on WalletDataSyncService notification', (tester) async {
    double currentTotal = 550;
    final now = DateTime(2026, 4, 10);
    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, _) async => WalletSummary(
        totalIncome: 0,
        totalExpenses: currentTotal,
        netSavings: -currentTotal,
        expensesByCategory: [
          CategorySummary(
            categoryId: 1,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            total: currentTotal,
            count: 55,
          ),
        ],
        incomeByCategory: const [],
        transactionCount: 55,
      ),
      onGetTransactions: (page, pageSize, categoryId) async {
        final start = (page - 1) * pageSize;
        final count = page == 1 ? 50 : 5;
        return TransactionListResponse(
          transactions: [
            for (int i = 0; i < count; i++)
              WalletTransaction(
                id: start + i + 1,
                title: 'Meal #${start + i + 1}',
                amount: 10,
                transactionDate: now,
                type: 'Withdrawal',
                categoryId: 1,
                categoryNameEn: 'Food',
                categoryNameAr: 'طعام',
              ),
          ],
          totalCount: 55,
          page: page,
          pageSize: pageSize,
          totalPages: 2,
        );
      },
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 4, 1),
          nowOverride: DateTime(2026, 4, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Food'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    // All 55 transactions (across both pages) are fetched
    expect(find.text('55 transactions'), findsOneWidget);
    expect(find.text('Meal #1'), findsOneWidget);

    // Simulate edit/delete sync -> breakdown & open sheet refresh
    currentTotal = 600;
    WalletDataSyncService.notifyDataChanged();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();
    expect(find.text('EGP 600'), findsAtLeastNWidgets(1));
  });

  testWidgets('Category detail explains expense 300 + fee 20 - refund 50 = net 270 and updates when refund changes', (tester) async {
    double refundAmount = 50;
    final date = DateTime(2026, 4, 10);
    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, _) async {
        final net = (320 - refundAmount) > 0 ? (320 - refundAmount) : 0.0;
        return WalletSummary(
          totalIncome: 0,
          totalExpenses: net,
          netSavings: -net,
          expensesByCategory: [
            CategorySummary(
              categoryId: 1,
              categoryNameAr: 'طعام',
              categoryNameEn: 'Food',
              total: net,
              grossTotal: 320,
              refundTotal: refundAmount,
              count: 2,
            ),
          ],
          incomeByCategory: const [],
          transactionCount: 2,
        );
      },
      onGetTransactions: (_, _, _) async => TransactionListResponse(
        transactions: [
          WalletTransaction(
            id: 1,
            title: 'Grocery',
            amount: 300,
            transferFee: 20,
            transactionDate: date,
            type: 'Withdrawal',
            categoryId: 1,
            categoryNameEn: 'Food',
            categoryNameAr: 'طعام',
          ),
          if (refundAmount > 0)
            WalletTransaction(
              id: 2,
              title: 'Cashback',
              amount: refundAmount,
              transactionDate: date,
              type: 'Deposit',
              categoryId: 1,
              categoryNameEn: 'Food',
              categoryNameAr: 'طعام',
            ),
        ],
        totalCount: refundAmount > 0 ? 2 : 1,
        page: 1,
        pageSize: 50,
        totalPages: 1,
      ),
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 4, 1),
          nowOverride: DateTime(2026, 4, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(find.text('EGP 270'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Food'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(
      find.text('Expenses EGP 320 − Refunds EGP 50 = Net EGP 270'),
      findsOneWidget,
    );
    expect(find.text('EGP 320'), findsOneWidget);
    expect(find.text('-EGP 50'), findsOneWidget);

    // Move/delete refund (refundAmount -> 0) and trigger sync -> Net becomes 320
    refundAmount = 0;
    WalletDataSyncService.notifyDataChanged();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();
    expect(find.text('EGP 320'), findsAtLeastNWidgets(1));
    expect(find.text('-EGP 50'), findsNothing);
  });

  testWidgets('Defaults to Main account on entry and allows switching accounts via 3-dots menu', (tester) async {
    int? lastAccountId = -999;
    final accRepo = _FakeBreakdownAccountRepo(const [
      AccountItem(
        id: '10',
        name: 'Main Bank',
        type: 'bank',
        balance: 5000,
        income: 5000,
        expense: 200,
        icon: Icons.account_balance,
        isMain: true,
        currency: 'EGP',
      ),
      AccountItem(
        id: '20',
        name: 'Cash Wallet',
        type: 'cash',
        balance: 1000,
        income: 0,
        expense: 100,
        icon: Icons.wallet,
        isMain: false,
        currency: 'EGP',
      ),
    ]);

    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, accountId) async {
        lastAccountId = accountId;
        final total = accountId == 10 ? 200.0 : 300.0;
        return WalletSummary(
          totalIncome: 0,
          totalExpenses: total,
          netSavings: -total,
          expensesByCategory: [
            CategorySummary(
              categoryId: 1,
              categoryNameAr: 'طعام',
              categoryNameEn: 'Food',
              total: total,
              count: 1,
            ),
          ],
          incomeByCategory: const [],
          transactionCount: 1,
        );
      },
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          accountRepository: accRepo,
          initialDate: DateTime(2026, 4, 1),
          nowOverride: DateTime(2026, 4, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    // Defaults to Main Bank (id 10)
    expect(lastAccountId, 10);
    expect(find.text('Main Bank'), findsOneWidget);
    expect(find.text('EGP 200'), findsAtLeastNWidgets(1));

    // Open 3-dots menu and switch to All accounts
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();
    expect(find.text('Cash Wallet'), findsOneWidget);

    await tester.tap(find.text('All accounts'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(lastAccountId, isNull);
    expect(find.text('All accounts'), findsOneWidget);
    expect(find.text('EGP 300'), findsAtLeastNWidgets(1));
  });

  testWidgets('Uncategorized Other bucket (categoryId 0) expands into individual transactions instead of showing Other', (tester) async {
    final date = DateTime(2026, 4, 12);
    final repo = _FakeBreakdownWalletRepo(
      onGetSummary: (_, _, _) async => const WalletSummary(
        totalIncome: 0,
        totalExpenses: 700,
        netSavings: -700,
        expensesByCategory: [
          CategorySummary(
            categoryId: 1,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            total: 500,
            count: 2,
          ),
          CategorySummary(
            categoryId: 0,
            categoryNameAr: 'أخرى',
            categoryNameEn: 'Other',
            total: 200,
            count: 2,
          ),
        ],
        incomeByCategory: [],
        transactionCount: 4,
      ),
      onGetTransactions: (_, _, categoryId) async => TransactionListResponse(
        transactions: [
          WalletTransaction(
            id: 101,
            title: 'Coffee Shop',
            amount: 120,
            transactionDate: date,
            type: 'Withdrawal',
            categoryId: null,
          ),
          WalletTransaction(
            id: 102,
            title: 'Parking',
            amount: 80,
            transactionDate: date,
            type: 'Withdrawal',
            categoryId: null,
          ),
        ],
        totalCount: 2,
        page: 1,
        pageSize: 50,
        totalPages: 1,
      ),
    );

    await tester.pumpWidget(
      buildTestWidget(
        child: SpendingBreakdownScreen(
          walletRepository: repo,
          initialDate: DateTime(2026, 4, 1),
          nowOverride: DateTime(2026, 4, 15),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pumpAndSettle();

    expect(find.text('Other'), findsNothing);
    expect(find.text('أخرى'), findsNothing);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Coffee Shop'), findsOneWidget);
    expect(find.text('Parking'), findsOneWidget);
    expect(find.text('EGP 120'), findsOneWidget);
    expect(find.text('EGP 80'), findsOneWidget);

    // Descending order: Food (500) -> Coffee Shop (120) -> Parking (80)
    expect(
      tester.getTopLeft(find.text('Food')).dy <
          tester.getTopLeft(find.text('Coffee Shop')).dy,
      isTrue,
    );
    expect(
      tester.getTopLeft(find.text('Coffee Shop')).dy <
          tester.getTopLeft(find.text('Parking')).dy,
      isTrue,
    );
  });
}
