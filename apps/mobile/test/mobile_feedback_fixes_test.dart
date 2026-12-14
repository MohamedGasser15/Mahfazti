import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/social_auth_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_android_view.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_controller.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/analytics_ios_view.dart';
import 'package:my_wallet/features/wallet/presentation/screens/analytics/wealth_spline_chart.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTransactionsWalletRepo extends WalletRepository {
  final List<WalletTransaction> items;
  final List<String> unconvertedCurrencies;
  int? lastRequestedAccountId;
  int? lastRequestedCategoryId;
  String? lastRequestedSearchQuery;
  final Map<String, Completer<TransactionListResponse>>? pendingByAccountKey;

  _FakeTransactionsWalletRepo(this.items, {
    this.pendingByAccountKey,
    this.unconvertedCurrencies = const [],
  });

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
    lastRequestedAccountId = accountId;
    lastRequestedCategoryId = categoryId;
    lastRequestedSearchQuery = searchQuery;

    final pendingKey =
        '${accountId ?? 'all'}_${categoryId ?? 'all'}_${searchQuery ?? ''}';
    final pending = pendingByAccountKey?[pendingKey];
    if (pending != null) {
      return pending.future;
    }

    final filtered = items.where((t) {
      if (accountId != null &&
          t.accountId != accountId &&
          t.toAccountId != accountId) {
        return false;
      }
      if (type != null && t.type.toLowerCase() != type.toLowerCase()) {
        return false;
      }
      if (categoryId != null && t.categoryId != categoryId) {
        return false;
      }
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        final matchTitle = t.title.toLowerCase().contains(q);
        final matchDesc = (t.description ?? '').toLowerCase().contains(q);
        final matchCatEn = (t.categoryNameEn ?? '').toLowerCase().contains(q);
        final matchCatAr = (t.categoryNameAr ?? '').toLowerCase().contains(q);
        if (!matchTitle && !matchDesc && !matchCatEn && !matchCatAr) {
          return false;
        }
      }
      return true;
    }).toList();

    final totalCount = filtered.length;
    final totalPages = totalCount == 0 ? 1 : (totalCount / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final paged = start >= filtered.length
        ? <WalletTransaction>[]
        : filtered.skip(start).take(pageSize).toList();

    return TransactionListResponse(
      transactions: paged,
      totalCount: totalCount,
      page: page,
      pageSize: pageSize,
      totalPages: totalPages,
      unconvertedCurrencies: accountId == 20 ? const [] : unconvertedCurrencies,
    );
  }
}

class _CapturingTransactionsAdapter implements HttpClientAdapter {
  RequestOptions? lastOptions;
  final List<WalletTransaction> serverItems;

  _CapturingTransactionsAdapter(this.serverItems);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    final qp = options.queryParameters;
    final page = (qp['page'] as int?) ?? 1;
    final pageSize = (qp['pageSize'] as int?) ?? 20;
    final accountId = qp['accountId'] as int?;
    final categoryId = qp['categoryId'] as int?;
    final search = (qp['searchQuery'] as String?)?.trim().toLowerCase();

    final filtered = serverItems.where((t) {
      if (accountId != null &&
          t.accountId != accountId &&
          t.toAccountId != accountId) {
        return false;
      }
      if (categoryId != null && t.categoryId != categoryId) {
        return false;
      }
      if (search != null && search.isNotEmpty) {
        final matchTitle = t.title.toLowerCase().contains(search);
        final matchDesc = (t.description ?? '').toLowerCase().contains(search);
        if (!matchTitle && !matchDesc) return false;
      }
      return true;
    }).toList();

    final totalCount = filtered.length;
    final totalPages = totalCount == 0 ? 1 : (totalCount / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final paged = start >= filtered.length
        ? <WalletTransaction>[]
        : filtered.skip(start).take(pageSize).toList();

    final body = jsonEncode({
      'transactions': paged.map((t) => t.toJson()).toList(),
      'totalCount': totalCount,
      'page': page,
      'pageSize': pageSize,
      'totalPages': totalPages,
    });
    return ResponseBody.fromBytes(
      utf8.encode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeCategoryRepo extends CategoryRepository {
  final List<Category> categories;
  _FakeCategoryRepo(this.categories);

  @override
  Future<List<Category>> getAllCategories() async => categories;
}

class _FakeAccountRepo extends AccountRepository {
  final List<AccountItem> accounts;
  _FakeAccountRepo(this.accounts);

  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async {
    return accounts;
  }
}

Widget _wrapApp(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ar')],
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer();
  });

  test(
    'ThousandsSeparatorInputFormatter formats 5000 immediately and preserves cursor & Arabic numerals',
    () {
      final formatter = ThousandsSeparatorInputFormatter(maxDigits: 12);

      // 1. Typing 5000 from 500 -> 5,000 immediately
      final res1 = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '500',
          selection: TextSelection.collapsed(offset: 3),
        ),
        const TextEditingValue(
          text: '5000',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(res1.text, '5,000');
      expect(res1.selection.baseOffset, 5);
      expect(cleanAmountNumberString(res1.text), '5000');

      // 2. Deleting first digit ('1' from '15,000') keeps cursor at 0
      final res2 = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '15,000',
          selection: TextSelection.collapsed(offset: 1),
        ),
        const TextEditingValue(
          text: '5,000',
          selection: TextSelection.collapsed(offset: 0),
        ),
      );
      expect(res2.text, '5,000');
      expect(res2.selection.baseOffset, 0);

      // 3. Inserting digit in middle ('5,000' -> '5,2000' -> '52,000' cursor after '2')
      final res3 = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '5,000',
          selection: TextSelection.collapsed(offset: 2),
        ),
        const TextEditingValue(
          text: '5,2000',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(res3.text, '52,000');
      expect(res3.selection.baseOffset, 2);

      // 4. Arabic numerals & Arabic decimal separator (٥٠٠٠٫٢٥ -> 5,000.25)
      final res4 = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '٥٠٠٠٫٢٥',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(res4.text, '5,000.25');
      expect(res4.selection.baseOffset, 8);
      expect(double.parse(cleanAmountNumberString(res4.text)), 5000.25);
    },
  );

  test(
    'SocialAuthService.isCancelledResult handles Google & Facebook cancellations without flagging real errors',
    () {
      expect(
        SocialAuthService.isCancelledResult({
          'error': 'User cancelled Google sign in',
        }),
        isTrue,
      );
      expect(
        SocialAuthService.isCancelledResult({
          'error': 'User cancelled Facebook sign in',
        }),
        isTrue,
      );
      expect(
        SocialAuthService.isCancelledResult({'cancelled': 'true'}),
        isTrue,
      );
      expect(
        SocialAuthService.isCancelledResult({
          'error': 'PlatformException(CANCELED, ...)',
        }),
        isTrue,
      );
      expect(
        SocialAuthService.isCancelledResult({'error': 'Network timeout'}),
        isFalse,
      );
    },
  );

  testWidgets(
    'TransactionsPage filters by real accountId and shows description without type badges',
    (tester) async {
      final now = DateTime.now();
      final accounts = [
        const AccountItem(
          id: '10',
          name: 'Cash Wallet',
          type: 'cash',
          balance: 1000,
          income: 0,
          expense: 100,
          icon: Icons.wallet,
          currency: 'EGP',
        ),
        const AccountItem(
          id: '20',
          name: 'CIB Bank',
          type: 'bank',
          balance: 5000,
          income: 5000,
          expense: 200,
          icon: Icons.account_balance,
          currency: 'EGP',
        ),
      ];
      final txs = [
        WalletTransaction(
          id: 1,
          title: 'Food',
          description: 'Lunch with team',
          amount: 100,
          transactionDate: now,
          type: 'Withdrawal',
          categoryId: 1,
          categoryNameEn: 'Food',
          categoryNameAr: 'طعام',
          accountId: 10,
          accountName: 'Cash Wallet',
        ),
        WalletTransaction(
          id: 2,
          title: 'Food',
          description: '',
          amount: 200,
          transactionDate: now,
          type: 'Withdrawal',
          categoryId: 1,
          categoryNameEn: 'Food',
          categoryNameAr: 'طعام',
          accountId: 20,
          accountName: 'CIB Bank',
        ),
        WalletTransaction(
          id: 3,
          title: 'Salary',
          description: null,
          amount: 5000,
          transactionDate: now,
          type: 'Deposit',
          categoryId: 2,
          categoryNameEn: 'Salary',
          categoryNameAr: 'راتب',
          accountId: 20,
          accountName: 'CIB Bank',
        ),
      ];

      final walletRepo = _FakeTransactionsWalletRepo(txs);
      final accRepo = _FakeAccountRepo(accounts);

      await tester.pumpWidget(
        _wrapApp(
          TransactionsPage(
            walletRepository: walletRepo,
            accountRepository: accRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Description shown when written; title kept when description is empty
      expect(find.text('Lunch with team'), findsOneWidget);
      expect(find.text('Food'), findsWidgets);

      // Select CIB Bank from account selector
      await tester.tap(find.text('All Accounts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spendable'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('CIB Bank').last);
      await tester.tap(find.text('CIB Bank').last);
      await tester.pumpAndSettle();

      expect(walletRepo.lastRequestedAccountId, 20);
      expect(find.text('Lunch with team'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('trans_page_2')),
          matching: find.text('Expense'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('TransactionsPage keeps transaction currency and transfer fee in the source account', (tester) async {
    final accounts = [
      const AccountItem(id: '10', name: 'USD Bank', type: 'bank', balance: 100,
          icon: Icons.account_balance, currency: 'USD'),
      const AccountItem(id: '20', name: 'Savings Wallet', type: 'cash', balance: 40,
          icon: Icons.wallet, currency: 'EUR'),
      const AccountItem(id: '30', name: 'Thndr', type: 'portfolio', balance: 0,
          icon: Icons.show_chart, currency: 'EGP'),
    ];
    final transaction = WalletTransaction(
      id: 80,
      title: 'Top up',
      amount: 45,
      transferFee: 2,
      destinationAmount: 40,
      transactionDate: DateTime.now(),
      type: 'Transfer',
      accountId: 10,
      accountName: 'USD Bank',
      toAccountId: 20,
      toAccountName: 'Savings Wallet',
      currency: 'USD',
    );
    final walletRepo = _FakeTransactionsWalletRepo(
      [transaction],
      unconvertedCurrencies: const ['USD'],
    );
    await tester.pumpWidget(_wrapApp(TransactionsPage(
      walletRepository: walletRepo,
      accountRepository: _FakeAccountRepo(accounts),
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('↔ USD 45'), findsWidgets);
    expect(find.textContaining('Fee −USD 2'), findsWidgets);
    expect(find.textContaining('missing exchange rate: USD'), findsOneWidget);
    expect(find.text('USD Bank'), findsWidgets);
    expect(find.text('Savings Wallet'), findsWidgets);

    await tester.tap(find.text('All Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spendable'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Savings Wallet').last);
    await tester.tap(find.text('Savings Wallet').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('+EUR 40'), findsWidgets);
    expect(find.textContaining('Fee −USD 2'), findsNothing);
    expect(find.textContaining('missing exchange rate: USD'), findsNothing);

    await tester.tap(find.text('Savings Wallet'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('USD Bank').last);
    await tester.tap(find.text('USD Bank').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('−USD 45'), findsWidgets);
    expect(find.textContaining('Fee −USD 2'), findsWidgets);

    await tester.tap(find.text('USD Bank').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Invested'));
    await tester.tap(find.text('Invested'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thndr'));
    await tester.tap(find.text('Thndr'));
    await tester.pumpAndSettle();
    expect(walletRepo.lastRequestedAccountId, 30);
  });

  testWidgets(
    'WealthSplineChart shows current-value horizontal line when only 1 point exists without fake dates',
    (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const WealthSplineChart(
            points: [12500],
            isDark: false,
            lineColor: Colors.black,
            glowColor: Colors.black,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LineChart), findsOneWidget);
      expect(
        find.text('Current value only — no historical trend yet'),
        findsOneWidget,
      );
      expect(find.textContaining('تغطية تاريخية جزئية'), findsNothing);
      expect(find.textContaining('جاري التعديل في الخلفية'), findsNothing);
    },
  );

  testWidgets(
    'WealthSplineChart handles 0 points with currentValue, loading, and error states distinctly',
    (tester) async {
      // 1. 0 historical points + known currentValue -> shows horizontal current-value line
      await tester.pumpWidget(
        _wrapApp(
          const WealthSplineChart(
            points: [],
            currentValue: 18500,
            isDark: false,
            lineColor: Colors.black,
            glowColor: Colors.black,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LineChart), findsOneWidget);
      expect(
        find.text('Current value only — no historical trend yet'),
        findsOneWidget,
      );

      // 2. Loading state -> distinct from missing history
      await tester.pumpWidget(
        _wrapApp(
          const WealthSplineChart(
            points: [],
            currentValue: 18500,
            isLoading: true,
            isDark: false,
            lineColor: Colors.black,
            glowColor: Colors.black,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LineChart), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // 3. Error state -> distinct from missing history
      await tester.pumpWidget(
        _wrapApp(
          const WealthSplineChart(
            points: [],
            currentValue: 18500,
            errorMessage: 'Network failure',
            isDark: false,
            lineColor: Colors.black,
            glowColor: Colors.black,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LineChart), findsNothing);
      expect(find.text('Failed to load wealth history'), findsOneWidget);
    },
  );

  testWidgets(
    'TransactionsPage searches and filters by categoryId across multiple pages and discards stale filter responses',
    (tester) async {
      final now = DateTime.now();
      final accounts = [
        const AccountItem(
          id: '10',
          name: 'Cash Wallet',
          type: 'cash',
          balance: 1000,
          income: 0,
          expense: 100,
          icon: Icons.wallet,
          currency: 'EGP',
        ),
        const AccountItem(
          id: '20',
          name: 'CIB Bank',
          type: 'bank',
          balance: 5000,
          income: 5000,
          expense: 200,
          icon: Icons.account_balance,
          currency: 'EGP',
        ),
      ];
      final categories = [
        Category(id: 1, nameEn: 'Food', nameAr: 'طعام'),
        Category(id: 2, nameEn: 'Travel', nameAr: 'سفر'),
      ];
      // 20 Food items on page 1, and 1 Travel item on page 2
      final txs = [
        for (int i = 0; i < 20; i++)
          WalletTransaction(
            id: i + 1,
            title: 'Lunch #$i',
            amount: 50 + i.toDouble(),
            transactionDate: now.subtract(Duration(minutes: i)),
            type: 'Withdrawal',
            categoryId: 1,
            categoryNameEn: 'Food',
            categoryNameAr: 'طعام',
            accountId: 10,
            accountName: 'Cash Wallet',
          ),
        WalletTransaction(
          id: 21,
          title: 'Alexandria Train Ticket',
          description: 'Page 2 booking',
          amount: 350,
          transactionDate: now.subtract(const Duration(days: 2)),
          type: 'Withdrawal',
          categoryId: 2,
          categoryNameEn: 'Travel',
          categoryNameAr: 'سفر',
          accountId: 20,
          accountName: 'CIB Bank',
        ),
      ];

      final walletRepo = _FakeTransactionsWalletRepo(txs);
      final accRepo = _FakeAccountRepo(accounts);
      final catRepo = _FakeCategoryRepo(categories);

      await tester.pumpWidget(
        _wrapApp(
          TransactionsPage(
            walletRepository: walletRepo,
            accountRepository: accRepo,
            categoryRepository: catRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially page 1 has 20 Food items; page 2 Travel item is not loaded yet
      expect(find.text('Alexandria Train Ticket'), findsNothing);
      expect(find.text('Travel'), findsOneWidget);

      // Filter by Travel category -> passes categoryId=2 to server and returns page-2 item
      await tester.tap(find.text('Travel'));
      await tester.pumpAndSettle();
      expect(walletRepo.lastRequestedCategoryId, 2);
      expect(find.text('Page 2 booking'), findsOneWidget);

      // Clear category filter and search for "Alexandria" -> passes searchQuery after debounce
      await tester.tap(find.text('All').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Alexandria');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(walletRepo.lastRequestedSearchQuery, 'Alexandria');
      expect(find.text('Page 2 booking'), findsOneWidget);
    },
  );

  testWidgets(
    'TransactionsPage discards stale response when switching accounts rapidly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.now();
      final accounts = [
        const AccountItem(
          id: '10',
          name: 'Slow Account',
          type: 'cash',
          balance: 1000,
          income: 0,
          expense: 100,
          icon: Icons.wallet,
          currency: 'EGP',
        ),
        const AccountItem(
          id: '20',
          name: 'Fast Account',
          type: 'bank',
          balance: 2000,
          income: 0,
          expense: 200,
          icon: Icons.account_balance,
          currency: 'EGP',
        ),
      ];

      final slowCompleter = Completer<TransactionListResponse>();
      final fastCompleter = Completer<TransactionListResponse>();
      final walletRepo = _FakeTransactionsWalletRepo(
        const [],
        pendingByAccountKey: {
          '10_all_': slowCompleter,
          '20_all_': fastCompleter,
        },
      );

      await tester.pumpWidget(
        _wrapApp(
          TransactionsPage(
            walletRepository: walletRepo,
            accountRepository: _FakeAccountRepo(accounts),
            categoryRepository: _FakeCategoryRepo(const []),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Slow Account (in flight)
      await tester.tap(find.text('All Accounts'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Spendable'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Slow Account').last);
      await tester.tap(find.text('Slow Account').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Rapidly switch to Fast Account before Slow Account resolves
      await tester.tap(find.text('Slow Account').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.ensureVisible(find.text('Fast Account').last);
      await tester.tap(find.text('Fast Account').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Fast Account resolves first
      fastCompleter.complete(
        TransactionListResponse(
          transactions: [
            WalletTransaction(
              id: 200,
              title: 'Fast Tx',
              amount: 99,
              transactionDate: now,
              type: 'Withdrawal',
              accountId: 20,
              accountName: 'Fast Account',
            ),
          ],
          totalCount: 1,
          page: 1,
          pageSize: 20,
          totalPages: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fast Tx'), findsOneWidget);

      // Stale Slow Account resolves later -> must NOT overwrite Fast Tx
      slowCompleter.complete(
        TransactionListResponse(
          transactions: [
            WalletTransaction(
              id: 100,
              title: 'Stale Slow Tx',
              amount: 55,
              transactionDate: now,
              type: 'Withdrawal',
              accountId: 10,
              accountName: 'Slow Account',
            ),
          ],
          totalCount: 1,
          page: 1,
          pageSize: 20,
          totalPages: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fast Tx'), findsOneWidget);
      expect(find.text('Stale Slow Tx'), findsNothing);
    },
  );

  test(
    'WalletRepository.getTransactions sends searchQuery, categoryId, and accountId in queryParams',
    () async {
      final now = DateTime.now();
      final serverItems = [
        for (int i = 0; i < 20; i++)
          WalletTransaction(
            id: i + 1,
            title: 'Lunch #$i',
            amount: 50,
            transactionDate: now.subtract(Duration(minutes: i)),
            type: 'Withdrawal',
            categoryId: 1,
            categoryNameEn: 'Food',
            categoryNameAr: 'طعام',
            accountId: 10,
            accountName: 'Cash Wallet',
          ),
        WalletTransaction(
          id: 21,
          title: 'Alexandria Train Ticket',
          description: 'Page 2 booking',
          amount: 350,
          transactionDate: now.subtract(const Duration(days: 2)),
          type: 'Withdrawal',
          categoryId: 2,
          categoryNameEn: 'Travel',
          categoryNameAr: 'سفر',
          accountId: 20,
          accountName: 'CIB Bank',
        ),
      ];

      final adapter = _CapturingTransactionsAdapter(serverItems);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.httpClientAdapter = adapter;
      ApiService().dioForTesting = dio;
      addTearDown(() => ApiService().resetTestingDio());

      final realRepo = WalletRepository();
      final directResult = await realRepo.getTransactions(
        page: 1,
        pageSize: 20,
        categoryId: 2,
        accountId: 20,
        searchQuery: '  Alexandria  ',
      );
      expect(adapter.lastOptions?.queryParameters['searchQuery'], 'Alexandria');
      expect(adapter.lastOptions?.queryParameters['categoryId'], 2);
      expect(adapter.lastOptions?.queryParameters['accountId'], 20);
      expect(directResult.transactions.length, 1);
      expect(directResult.transactions.first.id, 21);
    },
  );

  testWidgets(
    'TransactionsPage finds page-2 transaction through real WalletRepository and Dio adapter',
    (tester) async {
      final now = DateTime.now();
      final serverItems = [
        for (int i = 0; i < 20; i++)
          WalletTransaction(
            id: i + 1,
            title: 'Lunch #$i',
            amount: 50,
            transactionDate: now.subtract(Duration(minutes: i)),
            type: 'Withdrawal',
            categoryId: 1,
            categoryNameEn: 'Food',
            categoryNameAr: 'طعام',
            accountId: 10,
            accountName: 'Cash Wallet',
          ),
        WalletTransaction(
          id: 21,
          title: 'Alexandria Train Ticket',
          description: 'Page 2 booking',
          amount: 350,
          transactionDate: now.subtract(const Duration(days: 2)),
          type: 'Withdrawal',
          categoryId: 2,
          categoryNameEn: 'Travel',
          categoryNameAr: 'سفر',
          accountId: 20,
          accountName: 'CIB Bank',
        ),
      ];

      final adapter = _CapturingTransactionsAdapter(serverItems);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.httpClientAdapter = adapter;
      ApiService().dioForTesting = dio;
      addTearDown(() => ApiService().resetTestingDio());

      final realRepo = WalletRepository();

      await tester.pumpWidget(
        _wrapApp(
          TransactionsPage(
            walletRepository: realRepo,
            accountRepository: _FakeAccountRepo(const [
              AccountItem(
                id: '10',
                name: 'Cash Wallet',
                type: 'cash',
                balance: 1000,
                income: 0,
                expense: 100,
                icon: Icons.wallet,
                currency: 'EGP',
              ),
              AccountItem(
                id: '20',
                name: 'CIB Bank',
                type: 'bank',
                balance: 5000,
                income: 5000,
                expense: 200,
                icon: Icons.account_balance,
                currency: 'EGP',
              ),
            ]),
            categoryRepository: _FakeCategoryRepo([
              Category(id: 1, nameEn: 'Food', nameAr: 'طعام'),
              Category(id: 2, nameEn: 'Travel', nameAr: 'سفر'),
            ]),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Page 2 booking'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Alexandria');
      await tester.pump(const Duration(milliseconds: 550));
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(adapter.lastOptions?.queryParameters['searchQuery'], 'Alexandria');
      expect(find.text('Page 2 booking'), findsOneWidget);
    },
  );

  testWidgets(
    'Wealth iOS and Android views show horizontal line only when current wealth is actually known, never a zero line when unloaded or empty',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const emptyHistory = WealthHistoryModel(
        range: '1M',
        baseCurrency: 'EGP',
        hasHistory: false,
        points: [],
      );

      // 1. Unloaded / no wealth (0 accounts, null summary) -> NO zero horizontal line
      final noWealthController = AnalyticsController(
        accountsFetcher: () async => const [],
        wealthSummaryFetcher: () async => null,
        wealthHistoryFetcher: (_) async => emptyHistory,
        savingsGoalsFetcher: () async => const [],
        exchangeRateFetcher: (_, _) async => 1.0,
      );
      addTearDown(noWealthController.dispose);
      await noWealthController.initialize();
      expect(noWealthController.knownCurrentChartValue, isNull);

      for (final buildView in [
        () => AnalyticsIosView(controller: noWealthController),
        () => AnalyticsAndroidView(controller: noWealthController),
      ]) {
        await tester.pumpWidget(_wrapApp(buildView()));
        await tester.pump();
        expect(find.byType(LineChart), findsNothing);
        expect(
          find.text('Current value only — no historical trend yet'),
          findsNothing,
        );
      }

      // 2. Known non-zero wealth with 0 historical points -> shows calm horizontal line on both iOS & Android
      final knownWealthController = AnalyticsController(
        accountsFetcher: () async => const [
          AccountItem(
            id: '10',
            name: 'Main Bank',
            type: 'bank',
            balance: 25000,
            income: 25000,
            expense: 0,
            icon: Icons.account_balance,
            currency: 'EGP',
          ),
        ],
        wealthSummaryFetcher: () async => const TotalWealthSummaryModel(
          netWorth: 25000,
          totalLiquidBalance: 25000,
          totalAssetsValue: 0,
          totalDebtsAndCredit: 0,
          baseCurrency: 'EGP',
          accountsCount: 1,
        ),
        wealthHistoryFetcher: (_) async => emptyHistory,
        savingsGoalsFetcher: () async => const [],
        exchangeRateFetcher: (_, _) async => 1.0,
      );
      addTearDown(knownWealthController.dispose);
      await knownWealthController.initialize();
      expect(knownWealthController.knownCurrentChartValue, 25000);

      for (final buildView in [
        () => AnalyticsIosView(controller: knownWealthController),
        () => AnalyticsAndroidView(controller: knownWealthController),
      ]) {
        await tester.pumpWidget(_wrapApp(buildView()));
        await tester.pump();
        expect(find.byType(LineChart), findsOneWidget);
        expect(
          find.text('Current value only — no historical trend yet'),
          findsOneWidget,
        );
      }
    },
  );
}
