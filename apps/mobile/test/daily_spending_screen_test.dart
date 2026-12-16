import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_math.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDailyAccountRepo extends AccountRepository {
  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async {
    return const [
      AccountItem(
        id: '10',
        name: 'Microbus',
        type: 'cash',
        balance: 5000,
        income: 5000,
        expense: 1400,
        icon: Icons.wallet,
        isMain: true,
        currency: 'EGP',
      ),
      AccountItem(
        id: '11',
        name: 'Cash',
        type: 'cash',
        balance: 500,
        income: 500,
        expense: 500,
        icon: Icons.wallet,
        currency: 'EGP',
      ),
    ];
  }
}

class _FakeDailyWalletRepo extends WalletRepository {
  @override
  Stream<ResourceState<TransactionListResponse>> loadTransactionsSwr({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.high,
    bool forceRefresh = false,
  }) async* {
    yield ResourceState<TransactionListResponse>(
      data: await getTransactions(
        page: page,
        pageSize: pageSize,
        fromDate: fromDate,
        toDate: toDate,
        type: type,
        categoryId: categoryId,
        accountId: accountId,
        searchQuery: searchQuery,
        priority: priority,
      ),
      freshness: ResourceFreshness.liveFresh,
      isRefreshing: false,
      isOffline: false,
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
    final month = fromDate?.month;
    final txs = <WalletTransaction>[];
    if (month == 12) {
      txs.addAll([
        WalletTransaction(
          id: 1,
          title: 'Day 1 Groceries',
          amount: 600,
          transactionDate: DateTime(2026, 12, 1, 10),
          type: 'Withdrawal',
          accountId: 10,
        ),
        WalletTransaction(
          id: 2,
          title: 'Day 2 Electronics',
          amount: 1400,
          transactionDate: DateTime(2026, 12, 2, 14),
          type: 'Withdrawal',
          categoryId: 1,
          accountId: 10,
        ),
        WalletTransaction(
          id: 3,
          title: 'Day 3 Refund',
          amount: 200,
          transactionDate: DateTime(2026, 12, 2, 18),
          type: 'Deposit',
          tags: 'refund',
          categoryId: 1,
          accountId: 10,
        ),
        WalletTransaction(
          id: 4,
          title: 'Other account',
          amount: 500,
          transactionDate: DateTime(2026, 12, 3, 12),
          type: 'Withdrawal',
          accountId: 11,
        ),
      ]);
    } else if (month == 11 || month == 10) {
      txs.add(
        WalletTransaction(
          id: month == 11 ? 10 : 20,
          title: 'Prior Cycle',
          amount: 1000,
          transactionDate: DateTime(2026, month!, 2, 12),
          type: 'Withdrawal',
          accountId: 10,
        ),
      );
    }

    final filtered = accountId == null
        ? txs
        : txs.where((transaction) => transaction.accountId == accountId).toList();
    return TransactionListResponse(
      transactions: filtered,
      totalCount: filtered.length,
      page: 1,
      pageSize: pageSize,
      totalPages: 1,
    );
  }
}

class _CachedDelayedDailyWalletRepo extends _FakeDailyWalletRepo {
  final Completer<void> refreshGate = Completer<void>();

  @override
  Future<List<WalletTransaction>?> readCachedTransactionWindow({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
    String? displayCurrency,
    int pageSize = 50,
  }) async => fromDate.month == 12
      ? [
          WalletTransaction(
            id: 301,
            title: 'Cached groceries',
            amount: 750,
            transactionDate: DateTime(2026, 12, 2),
            type: 'Withdrawal',
          ),
        ]
      : <WalletTransaction>[];

  @override
  Stream<ResourceState<TransactionListResponse>> loadTransactionsSwr({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.high,
    bool forceRefresh = false,
  }) async* {
    await refreshGate.future;
    yield* super.loadTransactionsSwr(
      page: page,
      pageSize: pageSize,
      fromDate: fromDate,
      toDate: toDate,
      type: type,
      categoryId: categoryId,
      accountId: accountId,
      searchQuery: searchQuery,
      displayCurrency: displayCurrency,
      priority: priority,
      forceRefresh: forceRefresh,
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
  });

  testWidgets('Home opens daily spending from cached rows before refresh finishes',
      (tester) async {
    final repo = _CachedDelayedDailyWalletRepo();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: DailySpendingScreen(
        walletRepository: repo,
        accountRepository: _FakeDailyAccountRepo(),
        initialAllAccounts: true,
        initialDate: DateTime(2026, 12, 1),
        nowOverride: DateTime(2026, 12, 5),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('EGP 750'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    repo.refreshGate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('DailySpendingScreen renders Pace stats, comparison against prior cycles, and interactive day bar tooltip', (tester) async {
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
        home: DailySpendingScreen(
          currency: 'EGP',
          walletRepository: _FakeDailyWalletRepo(),
          accountRepository: _FakeDailyAccountRepo(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 5),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daily spending'), findsOneWidget);
    expect(find.text('December 2026 · Microbus'), findsOneWidget);
    // Current net: 600 + (1400 - 200) = 1800; Usual: 1000; +80%
    expect(find.text('EGP 1,800'), findsAtLeastNWidgets(1));
    expect(find.text('EGP 1,000'), findsAtLeastNWidgets(1));
    expect(find.text('Dashed line: usual per day EGP 200'), findsOneWidget);
    expect(find.text('+80%'), findsOneWidget);
    expect(find.text('So far'), findsOneWidget);
    expect(find.text('Usual by now'), findsOneWidget);
    expect(find.text('On track for'), findsOneWidget);

    // Simple tap does NOT show tooltip (hold-only)
    await tester.tap(find.byKey(const ValueKey('daily_bar_2')));
    await tester.pumpAndSettle();
    expect(find.text('Day 2'), findsNothing);

    // Hold on Day 2 bar -> tooltip shows Day 2 and EGP 1,200 (1400 - 200 refund)
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('daily_bar_2'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Day 2'), findsOneWidget);
    expect(find.text('EGP 1,200'), findsAtLeastNWidgets(1));

    // Releasing hold hides the tooltip
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Day 2'), findsNothing);

    // Hold in empty space above short Day 3 bar -> still selects Day 3
    final day3TopLeft = tester.getTopLeft(find.byKey(const ValueKey('daily_bar_3')));
    final day3Width = tester.getSize(find.byKey(const ValueKey('daily_bar_3'))).width;
    final emptySpaceGesture = await tester.startGesture(
      Offset(day3TopLeft.dx + day3Width / 2, day3TopLeft.dy + 8),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Day 3'), findsOneWidget);
    await emptySpaceGesture.up();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('What is Pace?'), 220);
    expect(find.text('What is Pace?'), findsOneWidget);
  });

  testWidgets('DailySpendingScreen respects RTL layout and tooltip/bar direction in Arabic', (tester) async {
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
        home: DailySpendingScreen(
          currency: 'EGP',
          walletRepository: _FakeDailyWalletRepo(),
          accountRepository: _FakeDailyAccountRepo(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 5),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الإنفاق اليومي'), findsOneWidget);

    // In RTL, Day 1 bar is on the right side and Day 5 is on the left side
    final day1X = tester.getCenter(find.byKey(const ValueKey('daily_bar_1'))).dx;
    final day5X = tester.getCenter(find.byKey(const ValueKey('daily_bar_5'))).dx;
    expect(day1X > day5X, isTrue);

    // Hold Day 1 bar -> tooltip aligns to the right side near Day 1 while held
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('daily_bar_1'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('اليوم 1'), findsWidgets);
    expect(find.text('EGP 600'), findsOneWidget);
    final tooltipX = tester.getCenter(find.text('EGP 600')).dx;
    expect(tooltipX > day5X, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('ما هي وتيرة الصرف؟'), 220);
    expect(find.text('ما هي وتيرة الصرف؟'), findsOneWidget);
  });

  testWidgets('Opening from the all-accounts Home insight keeps all accounts selected', (tester) async {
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
        home: DailySpendingScreen(
          currency: 'EGP',
          walletRepository: _FakeDailyWalletRepo(),
          accountRepository: _FakeDailyAccountRepo(),
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 5),
          initialAllAccounts: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('December 2026 · All accounts'), findsOneWidget);
    expect(find.text('EGP 2,300'), findsAtLeastNWidgets(1));
  });

  test('Daily spending excludes income categories and includes expense-category refunds', () {
    final totals = DailySpendingMath.dailyNetTotals(
      [
        WalletTransaction(
          id: 101,
          title: 'Groceries',
          amount: 300,
          transactionDate: DateTime(2026, 12, 2),
          type: 'Withdrawal',
          categoryId: 1,
        ),
        WalletTransaction(
          id: 102,
          title: 'Store return',
          amount: 50,
          transactionDate: DateTime(2026, 12, 2),
          type: 'Deposit',
          categoryId: 1,
          tags: 'refund',
        ),
        WalletTransaction(
          id: 103,
          title: 'Salary',
          amount: 1000,
          transactionDate: DateTime(2026, 12, 2),
          type: 'Deposit',
          categoryId: 2,
        ),
        WalletTransaction(
          id: 104,
          title: 'Coffee gift',
          amount: 100,
          transactionDate: DateTime(2026, 12, 2),
          type: 'Deposit',
          categoryId: 1,
          tags: 'refunded',
        ),
      ],
      month: DateTime(2026, 12, 1),
      throughDay: 3,
    );

    expect(totals, [0, 250, 0]);
    expect(DailySpendingMath.sum(totals), 250);
  });

  test('Transfer fee is charged only to its source account', () {
    final transfer = WalletTransaction(
      id: 104,
      title: 'Transfer',
      amount: 1000,
      transferFee: 15,
      transactionDate: DateTime(2026, 12, 2),
      type: 'Transfer',
      accountId: 10,
      toAccountId: 11,
    );

    expect(
      DailySpendingMath.sum(DailySpendingMath.dailyNetTotals(
        [transfer],
        month: DateTime(2026, 12, 1),
        throughDay: 2,
        accountId: 10,
      )),
      15,
    );
    expect(
      DailySpendingMath.sum(DailySpendingMath.dailyNetTotals(
        [transfer],
        month: DateTime(2026, 12, 1),
        throughDay: 2,
        accountId: 11,
      )),
      0,
    );
  });

  test('Refunds across days net within category and excluded asset sales stay out', () {
    final totals = DailySpendingMath.dailyNetTotals(
      [
        WalletTransaction(
          id: 201,
          title: 'Groceries',
          amount: 300,
          transactionDate: DateTime(2026, 12, 2),
          type: 'Withdrawal',
          categoryId: 1,
        ),
        WalletTransaction(
          id: 202,
          title: 'Groceries refund',
          amount: 50,
          transactionDate: DateTime(2026, 12, 3),
          type: 'Deposit',
          categoryId: 1,
          tags: 'refund',
        ),
        WalletTransaction(
          id: 203,
          title: 'Asset sale',
          amount: 1000,
          transactionDate: DateTime(2026, 12, 3),
          type: 'Withdrawal',
          tags: 'asset_sale',
          categoryId: 2,
        ),
      ],
      month: DateTime(2026, 12, 1),
      throughDay: 3,
    );

    expect(totals, [0, 250, 0]);
    expect(DailySpendingMath.sum(totals), 250);
  });
}
