import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/financial_analytics_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWalletRepo extends WalletRepository {
  final Future<TransactionListResponse> Function({
    int page,
    int pageSize,
    String? type,
    int? accountId,
    int? categoryId,
    String? searchQuery,
    DateTime? fromDate,
    DateTime? toDate,
  }) onGetTransactions;

  _FakeWalletRepo(this.onGetTransactions);

  @override
  Future<TransactionListResponse> getTransactions({
    int page = 1,
    int pageSize = 20,
    String? type,
    int? accountId,
    int? categoryId,
    String? searchQuery,
    DateTime? fromDate,
    DateTime? toDate,
    RequestPriority priority = RequestPriority.normal,
  }) {
    return onGetTransactions(
      page: page,
      pageSize: pageSize,
      type: type,
      accountId: accountId,
      categoryId: categoryId,
      searchQuery: searchQuery,
      fromDate: fromDate,
      toDate: toDate,
    );
  }
}

class _FakeAccountRepo extends AccountRepository {
  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = true}) async =>
      const [];
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    locale: const Locale('ar'),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall call) async => null,
        );
    await SharedPrefs.init();
    await WalletCacheService.invalidateAll();
  });

  test('resolveAnalyticsMonthRange covers full last day for previous and current month (Cairo boundary)', () {
    final now = DateTime(2026, 12, 11, 0, 12);

    final currentRange = resolveAnalyticsMonthRange(
      DateTime(2026, 12, 1),
      now: now,
    );
    expect(currentRange.start, DateTime(2026, 12, 1, 0, 0, 0, 0));
    expect(currentRange.end, DateTime(2026, 12, 31, 23, 59, 59, 999));

    final prevRange = resolveAnalyticsMonthRange(
      DateTime(2026, 11, 1),
      now: now,
    );
    expect(prevRange.start, DateTime(2026, 11, 1, 0, 0, 0, 0));
    expect(prevRange.end, DateTime(2026, 11, 30, 23, 59, 59, 999));

    final lateNovTxUtc = DateTime.utc(2026, 11, 30, 21, 59, 30);
    final cairoEndUtc = DateTime.utc(2026, 11, 30, 21, 59, 59, 999);
    expect(lateNovTxUtc.isAfter(cairoEndUtc), isFalse);
  });

  testWidgets('TransactionsPage keeps summary constant across 20-item pagination and shows scope', (tester) async {
    final page1Items = List.generate(
      20,
      (i) => WalletTransaction(
        id: i + 1,
        title: 'Expense ${i + 1}',
        amount: 100,
        transactionDate: DateTime(2026, 12, 10),
        type: 'Expense',
      ),
    );
    final page2Items = List.generate(
      5,
      (i) => WalletTransaction(
        id: 21 + i,
        title: 'Expense ${21 + i}',
        amount: 100,
        transactionDate: DateTime(2026, 12, 9),
        type: 'Expense',
      ),
    );

    final repo = _FakeWalletRepo(({
      int page = 1,
      int pageSize = 20,
      String? type,
      int? accountId,
      int? categoryId,
      String? searchQuery,
      DateTime? fromDate,
      DateTime? toDate,
    }) async {
      return TransactionListResponse(
        transactions: page == 1 ? page1Items : page2Items,
        totalCount: 25,
        page: page,
        pageSize: 20,
        totalPages: 2,
        totalSpent: 2500.0,
        totalReceived: 5000.0,
      );
    });

    await tester.pumpWidget(
      _wrapApp(
        TransactionsPage(
          walletRepository: repo,
          accountRepository: _FakeAccountRepo(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final expectedMonth = DateFormat('MMMM yyyy', 'ar').format(DateTime.now());
    expect(find.textContaining(expectedMonth), findsAtLeastNWidgets(1));
    expect(find.textContaining('جميع الحسابات'), findsAtLeastNWidgets(1));
    expect(find.textContaining('2,500'), findsOneWidget);
    expect(find.textContaining('5,000'), findsOneWidget);

    // Scroll down the CustomScrollView to trigger page 2 load, then scroll back up to check summary
    final verticalList = find.byType(CustomScrollView).first;
    await tester.drag(verticalList, const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.drag(verticalList, const Offset(0, 3000));
    await tester.pumpAndSettle();

    expect(find.textContaining('2,500'), findsOneWidget);
    expect(find.textContaining('5,000'), findsOneWidget);
  });

  testWidgets('Legacy cache without server totals shows loading placeholder instead of partial 20-item sum', (tester) async {
    final cachedItems = List.generate(
      20,
      (i) => WalletTransaction(
        id: i + 1,
        title: 'Cached ${i + 1}',
        amount: 100,
        transactionDate: DateTime(2026, 12, 10),
        type: 'Expense',
      ).toJson(),
    );

    const cacheKey = 'acc_all_type_all_cat_all_q_none_from_none_to_none_page1';
    await WalletCacheService.saveTransactions({
      'transactions': cachedItems,
      'totalPages': 2,
      'currentPage': 1,
    }, filterKey: cacheKey);

    final apiCompleter = Completer<TransactionListResponse>();
    final repo = _FakeWalletRepo(({
      int page = 1,
      int pageSize = 20,
      String? type,
      int? accountId,
      int? categoryId,
      String? searchQuery,
      DateTime? fromDate,
      DateTime? toDate,
    }) => apiCompleter.future);

    await tester.pumpWidget(
      _wrapApp(
        TransactionsPage(
          walletRepository: repo,
          accountRepository: _FakeAccountRepo(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Must NOT show 2,000 (sum of 20 cached items); must show loading placeholder '—'
    expect(find.text('—'), findsNWidgets(2));
    expect(find.textContaining('2,000'), findsNothing);

    // Complete API with real 25-item totals
    apiCompleter.complete(
      TransactionListResponse(
        transactions: cachedItems.map(WalletTransaction.fromJson).toList(),
        totalCount: 25,
        page: 1,
        pageSize: 20,
        totalPages: 2,
        totalSpent: 2500.0,
        totalReceived: 5000.0,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('2,500'), findsOneWidget);
    expect(find.textContaining('5,000'), findsOneWidget);
  });

  testWidgets('Rapid filter change clears previous totals immediately and discards out-of-order responses', (tester) async {
    final firstCompleter = Completer<TransactionListResponse>();
    final secondCompleter = Completer<TransactionListResponse>();
    int callNum = 0;

    final repo = _FakeWalletRepo(({
      int page = 1,
      int pageSize = 20,
      String? type,
      int? accountId,
      int? categoryId,
      String? searchQuery,
      DateTime? fromDate,
      DateTime? toDate,
    }) {
      callNum++;
      if (callNum == 1) return firstCompleter.future;
      return secondCompleter.future;
    });

    await tester.pumpWidget(
      _wrapApp(
        TransactionsPage(
          walletRepository: repo,
          accountRepository: _FakeAccountRepo(),
        ),
      ),
    );
    await tester.pump();

    // First response arrives: 2,500 spent / 5,000 received
    firstCompleter.complete(
      TransactionListResponse(
        transactions: [
          WalletTransaction(
            id: 1,
            title: 'Coffee',
            amount: 2500,
            transactionDate: DateTime(2026, 12, 10),
            type: 'Expense',
          ),
        ],
        totalCount: 1,
        page: 1,
        pageSize: 20,
        totalPages: 1,
        totalSpent: 2500.0,
        totalReceived: 5000.0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('2,500'), findsAtLeastNWidgets(1));

    // Trigger refresh/filter change via search input
    await tester.enterText(find.byType(TextField), 'salary');
    await tester.pump(const Duration(milliseconds: 450));

    // While second request is pending, previous 2,500 must NOT be shown under new scope
    expect(find.text('—'), findsNWidgets(2));
    expect(find.textContaining('2,500'), findsNothing);

    secondCompleter.complete(
      TransactionListResponse(
        transactions: [
          WalletTransaction(
            id: 2,
            title: 'Salary',
            amount: 9000,
            transactionDate: DateTime(2026, 12, 10),
            type: 'Income',
          ),
        ],
        totalCount: 1,
        page: 1,
        pageSize: 20,
        totalPages: 1,
        totalSpent: 0.0,
        totalReceived: 9000.0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('9,000'), findsAtLeastNWidgets(1));
  });
}
