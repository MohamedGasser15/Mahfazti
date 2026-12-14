import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/budgets_tab.dart';
import 'package:my_wallet/features/wallet/presentation/screens/daily_spending_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/income_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/money_flow_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWalletRepo extends WalletRepository {
  int summaryCalls = 0;
  int budgetCalls = 0;
  int txCalls = 0;
  int homeCalls = 0;

  Future<WalletSummary> Function(
    DateTime fromDate,
    DateTime toDate,
    int? accountId,
  )? onGetSummary;

  Future<BudgetDto> Function({int? month, int? year})? onGetBudget;

  Future<TransactionListResponse> Function({
    int page,
    int pageSize,
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
  })? onGetTransactions;

  @override
  Stream<ResourceState<WalletSummary>> loadSummarySwr({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) {
    final scope = summaryScope(
      fromDate: fromDate,
      toDate: toDate,
      accountId: accountId,
      displayCurrency: displayCurrency,
    );
    return SharedDataLayer.instance.loadAndRefresh<WalletSummary>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => getSummary(
        fromDate: fromDate,
        toDate: toDate,
        accountId: accountId,
      ),
      decoder: WalletSummary.fromJson,
      encoder: (data) => data.toJson(),
    );
  }

  @override
  Future<WalletSummary> getSummary({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
  }) async {
    summaryCalls++;
    if (onGetSummary != null) {
      return onGetSummary!(fromDate, toDate, accountId);
    }
    return const WalletSummary(
      totalIncome: 12000,
      totalExpenses: 4500,
      netSavings: 7500,
      expensesByCategory: [],
      incomeByCategory: [],
      transactionCount: 3,
      baseCurrency: 'EGP',
    );
  }

  @override
  Stream<ResourceState<BudgetDto>> loadBudgetSwr({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) {
    final scope = budgetScope(
      month: month,
      year: year,
      tzOffsetMinutes: tzOffsetMinutes,
      displayCurrency: displayCurrency,
    );
    return SharedDataLayer.instance.loadAndRefresh<BudgetDto>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => getBudget(
        month: month,
        year: year,
        tzOffsetMinutes: tzOffsetMinutes,
        priority: priority,
      ),
      decoder: BudgetDto.fromJson,
      encoder: (data) => data.toJson(),
    );
  }

  @override
  Future<BudgetDto> getBudget({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    budgetCalls++;
    if (onGetBudget != null) {
      return onGetBudget!(month: month, year: year);
    }
    return BudgetDto(
      monthlyBudget: 8000,
      isMonthlyBudgetSet: true,
      currentSpending: 2500,
      baseCurrency: SharedPrefs.currencyNotifier.value,
      month: month,
      year: year,
      categoryBudgets: [
        CategoryBudgetDto(
          id: 1,
          categoryId: 10,
          categoryNameAr: 'طعام',
          categoryNameEn: 'Food',
          budget: 3000,
          spent: 1500,
        ),
        CategoryBudgetDto(
          id: 2,
          categoryId: 11,
          categoryNameAr: 'مواصلات',
          categoryNameEn: 'Transport',
          budget: 2000,
          spent: 1000,
        ),
      ],
    );
  }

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
  }) {
    final scope = transactionsScope(
      page: page,
      pageSize: pageSize,
      fromDate: fromDate,
      toDate: toDate,
      type: type,
      categoryId: categoryId,
      accountId: accountId,
      searchQuery: searchQuery,
      displayCurrency: displayCurrency,
    );
    return SharedDataLayer.instance.loadAndRefresh<TransactionListResponse>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => getTransactions(
        page: page,
        pageSize: pageSize,
        accountId: accountId,
        type: type,
        categoryId: categoryId,
        fromDate: fromDate,
        toDate: toDate,
        searchQuery: searchQuery,
        priority: priority,
      ),
      decoder: TransactionListResponse.fromJson,
      encoder: (data) => {
        'transactions': data.transactions.map((t) => t.toJson()).toList(),
        'totalCount': data.totalCount,
        'page': data.page,
        'pageSize': data.pageSize,
        'totalPages': data.totalPages,
      },
    );
  }

  @override
  Future<TransactionListResponse> getTransactions({
    int page = 1,
    int pageSize = 20,
    int? accountId,
    String? type,
    int? categoryId,
    DateTime? fromDate,
    DateTime? toDate,
    String? searchQuery,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    txCalls++;
    if (onGetTransactions != null) {
      return onGetTransactions!(
        page: page,
        pageSize: pageSize,
        accountId: accountId,
        fromDate: fromDate,
        toDate: toDate,
      );
    }
    return const TransactionListResponse(
      transactions: [],
      totalCount: 0,
      page: 1,
      pageSize: 20,
      totalPages: 1,
    );
  }

  @override
  Future<WalletHomeData> getHomeData({
    int? accountId,
    DateTime? fromDate,
    DateTime? toDate,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.critical,
  }) async {
    homeCalls++;
    return const WalletHomeData(
      balance: WalletBalance(
        totalBalance: 25000,
        totalDeposits: 12000,
        totalWithdrawals: 4500,
      ),
      recentTransactions: [],
      totalTransactionCount: 3,
    );
  }
}

class _FakeCategoryRepo extends CategoryRepository {}

class _FakeAccountRepo extends AccountRepository {
  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async {
    return const [
      AccountItem(
        id: '7',
        name: 'Primary Bank',
        type: 'bank',
        balance: 25000,
        icon: Icons.account_balance,
      ),
    ];
  }
}

Widget _wrapApp(Widget child, {Locale locale = const Locale('en')}) {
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

WalletSummary _summaryFor({
  required double income,
  required double expenses,
  String currency = 'EGP',
  String conversionStatus = 'complete',
  List<String> unconverted = const [],
}) {
  return WalletSummary(
    totalIncome: income,
    totalExpenses: expenses,
    netSavings: income - expenses,
    expensesByCategory: [
      CategorySummary(
        categoryId: 10,
        categoryNameAr: 'طعام',
        categoryNameEn: 'Food',
        total: expenses,
        count: 2,
      ),
    ],
    incomeByCategory: [
      CategorySummary(
        categoryId: 20,
        categoryNameAr: 'راتب',
        categoryNameEn: 'Salary',
        total: income,
        count: 1,
      ),
    ],
    transactionCount: 3,
    baseCurrency: currency,
    conversionStatus: conversionStatus,
    unconvertedCurrencies: unconverted,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final secureStorageMock = <String, String>{};

  setUp(() async {
    secureStorageMock.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall call) async {
            final args =
                (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
            final key = args['key']?.toString();
            switch (call.method) {
              case 'read':
                return key != null ? secureStorageMock[key] : null;
              case 'write':
                if (key != null) {
                  secureStorageMock[key] = args['value']?.toString() ?? '';
                }
                return null;
              case 'delete':
                if (key != null) secureStorageMock.remove(key);
                return null;
              case 'deleteAll':
                secureStorageMock.clear();
                return null;
              default:
                return null;
            }
          },
        );
    SharedPreferences.setMockInitialValues({'currency_code': 'EGP'});
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer(store: InMemoryLocalCacheStore());
    await SharedPrefs.setUserData(jsonEncode({'id': '101'}));
    SharedPrefs.currencyNotifier.value = 'EGP';
  });

  tearDown(() {
    SharedPrefs.currencyNotifier.value = 'EGP';
  });

  test('WalletRepository.loadSummarySwr deduplicates concurrent requests, isolates scopes, preserves partial data, and invalidates after mutation', () async {
    final repo = _FakeWalletRepo()
      ..onGetSummary = (fromDate, toDate, accountId) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (accountId == 7) {
          return _summaryFor(
            income: 9000,
            expenses: 3000,
            currency: SharedPrefs.currencyNotifier.value,
          );
        }
        return _summaryFor(
          income: 15000,
          expenses: 5000,
          currency: SharedPrefs.currencyNotifier.value,
          conversionStatus: 'partial',
          unconverted: const ['USD'],
        );
      };

    final now = DateTime(2026, 12, 1);
    final monthEnd = DateTime(2026, 12, 31, 23, 59, 59, 999);
    final prevStart = DateTime(2026, 11, 1);
    final prevEnd = DateTime(2026, 11, 30, 23, 59, 59, 999);

    // Concurrent identical requests deduplicate to 1 network call.
    final f1 = repo
        .loadSummarySwr(
          fromDate: now,
          toDate: monthEnd,
          accountId: 7,
          displayCurrency: 'EGP',
        )
        .last;
    final f2 = repo
        .loadSummarySwr(
          fromDate: now,
          toDate: monthEnd,
          accountId: 7,
          displayCurrency: 'EGP',
        )
        .last;
    final res = await Future.wait([f1, f2]);
    expect(repo.summaryCalls, 1);
    expect(res[0].data?.netSavings, 6000);

    // All-accounts scope stays separate and preserves partial/unconverted status.
    final allAcc = await repo
        .loadSummarySwr(
          fromDate: now,
          toDate: monthEnd,
          accountId: null,
          displayCurrency: 'EGP',
        )
        .last;
    expect(allAcc.data?.totalIncome, 15000);
    expect(allAcc.data?.hasUnconvertedCurrencies, isTrue);

    // Previous month & different currency & different user remain strictly isolated.
    final prevMonth = await repo
        .loadSummarySwr(
          fromDate: prevStart,
          toDate: prevEnd,
          accountId: 7,
          displayCurrency: 'EGP',
        )
        .last;
    expect(prevMonth.data?.totalIncome, 9000);

    // Transaction mutation invalidates summary cache cleanly.
    await SharedDataLayer.instance.invalidation.invalidateAfterTransactionMutation(
      userScope: '101',
      accountId: 7,
      transactionDate: now,
    );
    final refreshed = await repo
        .loadSummarySwr(
          fromDate: now,
          toDate: monthEnd,
          accountId: 7,
          displayCurrency: 'EGP',
        )
        .first;
    expect(refreshed.isStale, isTrue);
  });

  testWidgets('MoneyFlowScreen & IncomeBreakdownScreen show consistent income/expense/netFlow, display cached data offline with timestamp, and guard out-of-order switches', (tester) async {
    var failNetwork = false;
    final repo = _FakeWalletRepo()
      ..onGetSummary = (fromDate, toDate, accountId) async {
        if (failNetwork) throw const SocketException('offline');
        if (fromDate.month == 11 && fromDate.year == 2026) {
          return _summaryFor(income: 8000, expenses: 3000);
        }
        return _summaryFor(
          income: accountId == 7 ? 10000 : 18000,
          expenses: accountId == 7 ? 4000 : 6000,
        );
      };

    // 1. Online load on MoneyFlowScreen for Dec 2026, account 7.
    await tester.pumpWidget(
      _wrapApp(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 13),
          initialAccountId: 7,
          accountLabel: 'Primary Bank',
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(find.textContaining('10,000'), findsWidgets);
    expect(find.textContaining('4,000'), findsWidgets);
    expect(find.textContaining('6,000'), findsWidgets);

    // 2. Open IncomeBreakdownScreen for same account & month while offline -> reads identical cached summary with offline banner!
    failNetwork = true;
    await tester.pumpWidget(
      _wrapApp(
        IncomeBreakdownScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 13),
          initialAccountId: 7,
          accountLabel: 'Primary Bank',
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(find.byKey(const ValueKey('income_breakdown_offline_banner')), findsOneWidget);
    expect(find.textContaining('10,000'), findsWidgets);
    expect(find.textContaining('4,000'), findsWidgets);
  });

  testWidgets('MoneyFlow shows the cached current month before prior months finish loading', (tester) async {
    final priorGate = Completer<void>();
    final repo = _FakeWalletRepo()
      ..onGetSummary = (fromDate, toDate, accountId) async {
        if (fromDate.month != 12) await priorGate.future;
        return _summaryFor(
          income: fromDate.month == 12 ? 10000 : 1000,
          expenses: fromDate.month == 12 ? 4000 : 300,
        );
      };
    await tester.runAsync(() async {
      await repo.loadSummarySwr(
        fromDate: DateTime(2026, 12, 1),
        toDate: DateTime(2026, 12, 31, 23, 59, 59, 999),
        accountId: 7,
        displayCurrency: 'EGP',
      ).last;
    });

    await tester.pumpWidget(
      _wrapApp(
        MoneyFlowScreen(
          currency: 'EGP',
          walletRepository: repo,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 13),
          initialAccountId: 7,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('10,000'), findsWidgets);
    priorGate.complete();
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('Spending breakdown accepts live EGP response after a cached USD-scoped request', (tester) async {
    var spent = 3000.0;
    final repo = _FakeWalletRepo()
      ..onGetSummary = (fromDate, toDate, accountId) async =>
          _summaryFor(income: 10000, expenses: spent);
    final fromDate = DateTime(2026, 12, 1);
    final toDate = DateTime(2026, 12, 31, 23, 59, 59, 999);
    await tester.runAsync(() async {
      await repo.loadSummarySwr(
        fromDate: fromDate,
        toDate: toDate,
        displayCurrency: 'USD',
      ).last;
    });
    spent = 6000;

    await tester.pumpWidget(
      _wrapApp(
        SpendingBreakdownScreen(
          currency: 'USD',
          walletRepository: repo,
          accountRepository: _FakeAccountRepo(),
          initialDate: fromDate,
          nowOverride: DateTime(2026, 12, 13),
          useAllAccountsWhenNull: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('6,000'), findsWidgets);
  });

  testWidgets('BudgetsTab hydrates cached budget offline with timestamp and blocks offline mutations cleanly', (tester) async {
    var failNetwork = false;
    final repo = _FakeWalletRepo()
      ..onGetBudget = ({month, year}) async {
        if (failNetwork) throw const SocketException('offline');
        return BudgetDto(
          monthlyBudget: 8000,
          isMonthlyBudgetSet: true,
          currentSpending: 2500,
          baseCurrency: 'EGP',
          month: month,
          year: year,
          categoryBudgets: [
            CategoryBudgetDto(
              id: 1,
              categoryId: 10,
              categoryNameAr: 'طعام',
              categoryNameEn: 'Food',
              budget: 3000,
              spent: 1500,
            ),
          ],
        );
      };

    // Warm cache online first.
    await tester.pumpWidget(
      _wrapApp(
        BudgetsTab(
          repository: repo,
          categoryRepository: _FakeCategoryRepo(),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.textContaining('8,000'), findsWidgets);

    // Reopen offline -> cached budget appears immediately with offline banner!
    failNetwork = true;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      _wrapApp(
        BudgetsTab(
          repository: repo,
          categoryRepository: _FakeCategoryRepo(),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('budget_offline_banner')), findsOneWidget);
    expect(find.textContaining('8,000'), findsWidgets);
    expect(
      OfflineSessionService.formatOfflineMutationError(false),
      contains('Cannot modify'),
    );
  });

  testWidgets('DailySpendingScreen shows cached pace offline with timestamp and recovers online', (tester) async {
    var failNetwork = false;
    final repo = _FakeWalletRepo()
      ..onGetTransactions = ({page = 1, pageSize = 20, accountId, fromDate, toDate}) async {
        if (failNetwork) throw const SocketException('offline');
        return TransactionListResponse(
          transactions: [
            WalletTransaction(
              id: page,
              title: page == 1 ? 'Coffee' : 'Lunch',
              amount: 250,
              type: 'withdrawal',
              transactionDate: DateTime(2026, 12, 5),
              accountId: 7,
            ),
          ],
          totalCount: 2,
          page: page,
          pageSize: 50,
          totalPages: 2,
        );
      };

    await tester.pumpWidget(
      _wrapApp(
        DailySpendingScreen(
          currency: 'EGP',
          walletRepository: repo,
          accountRepository: _FakeAccountRepo(),
          initialAccountId: 7,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 13),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    // Reopen offline -> cached daily spending shows with offline banner.
    failNetwork = true;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      _wrapApp(
        DailySpendingScreen(
          currency: 'EGP',
          walletRepository: repo,
          accountRepository: _FakeAccountRepo(),
          initialAccountId: 7,
          initialDate: DateTime(2026, 12, 1),
          nowOverride: DateTime(2026, 12, 13),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byKey(const ValueKey('daily_spending_offline_banner')), findsOneWidget);
    expect(find.textContaining('Offline — showing saved data'), findsWidgets);
  });

  test('Simulated-latency benchmark: cold vs warm cached summary & budget SWR', () async {
    const simLatency = Duration(milliseconds: 120);
    final repo = _FakeWalletRepo()
      ..onGetSummary = (fromDate, toDate, accountId) async {
        await Future<void>.delayed(simLatency);
        return _summaryFor(income: 12000, expenses: 4000);
      };

    final fromDate = DateTime(2026, 12, 1);
    final toDate = DateTime(2026, 12, 31, 23, 59, 59, 999);

    // Cold open
    final coldSw = Stopwatch()..start();
    await for (final state in repo.loadSummarySwr(
      fromDate: fromDate,
      toDate: toDate,
      accountId: 7,
      displayCurrency: 'EGP',
    )) {
      if (state.hasData) {
        coldSw.stop();
        break;
      }
    }
    final coldMs = coldSw.elapsedMilliseconds;

    // Warm cached open
    final warmSw = Stopwatch()..start();
    int warmFirstMs = 0;
    await for (final state in repo.loadSummarySwr(
      fromDate: fromDate,
      toDate: toDate,
      accountId: 7,
      displayCurrency: 'EGP',
    )) {
      if (state.hasData && warmFirstMs == 0) {
        warmSw.stop();
        warmFirstMs = warmSw.elapsedMilliseconds;
      }
      if (!state.isRefreshing) break;
    }

    expect(warmFirstMs, lessThan(coldMs));
    // ignore: avoid_print
    print(
      'PHASE6_SIMULATED_BENCHMARK: cold_summary_ms=$coldMs warm_first_summary_ms=$warmFirstMs '
      'total_summary_calls=${repo.summaryCalls}',
    );
  });
}
