import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _ScriptedAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Object data, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _txJson({
  required int id,
  required String title,
  required double amount,
  String type = 'Withdrawal',
  int accountId = 7,
  int categoryId = 10,
  String? dateIso,
  double transferFee = 0,
  bool isRefund = false,
}) {
  return {
    'id': id,
    'title': title,
    'amount': amount,
    'type': type,
    'accountId': accountId,
    'categoryId': categoryId,
    'currency': 'EGP',
    'transferFee': transferFee,
    'tags': isRefund ? 'refund' : null,
    'transactionDate': dateIso ?? '2026-12-10T12:00:00.000Z',
  };
}

Map<String, dynamic> _txListJson({
  required List<Map<String, dynamic>> transactions,
  double totalSpent = 0,
  double totalReceived = 0,
}) {
  return {
    'transactions': transactions,
    'totalCount': transactions.length,
    'page': 1,
    'pageSize': 20,
    'totalPages': 1,
    'summary': {
      'totalSpent': totalSpent,
      'totalReceived': totalReceived,
      'conversionStatus': 'complete',
      'unconvertedCurrencies': const <String>[],
    },
  };
}

Widget _wrapTransactions() {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const TransactionsPage(),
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

  test('Persistent and in-memory caches dirty only the affected summary month', () async {
    for (final store in [
      InMemoryLocalCacheStore(),
      SharedPrefsLocalCacheStore(),
    ]) {
      final november = DataScope(
        userScope: '101',
        resource: 'summary',
        accountId: '7',
        periodKey: '2026-11-01_2026-11-30',
        displayCurrency: 'EGP',
      );
      final october = DataScope(
        userScope: '101',
        resource: 'summary',
        accountId: '7',
        periodKey: '2026-10-01_2026-10-31',
        displayCurrency: 'EGP',
      );
      for (final scope in [november, october]) {
        await store.write(
          scope,
          CacheEnvelope(
            userScope: scope.userScope,
            scopeKey: scope.storageKey,
            resource: scope.resource,
            accountId: scope.accountId,
            periodKey: scope.periodKey,
            displayCurrency: scope.displayCurrency,
            updatedAt: DateTime.utc(2026, 12, 10),
            data: const {'ok': true},
          ),
        );
      }
      await store.markDirtyMatching(
        userScope: '101',
        resource: 'summary',
        accountId: '7',
        affectedDate: DateTime(2026, 11, 15),
      );
      expect((await store.read(november))?.dirty, isTrue);
      expect((await store.read(october))?.dirty, isFalse);
    }
  });

  test('Mutation sync invalidates both old & new scopes on edit across accounts/months, preserves refund/fee/partial data, isolates users, and does not mutate on failure', () async {
    final repo = WalletRepository();

    // Seed caches for old account (7, Nov), new account (8, Dec), and user 202.
    final oldSummaryScope = repo.summaryScope(
      fromDate: DateTime(2026, 11, 1),
      toDate: DateTime(2026, 11, 30, 23, 59, 59, 999),
      accountId: 7,
      displayCurrency: 'EGP',
    );
    final newSummaryScope = repo.summaryScope(
      fromDate: DateTime(2026, 12, 1),
      toDate: DateTime(2026, 12, 31, 23, 59, 59, 999),
      accountId: 8,
      displayCurrency: 'EGP',
    );
    final unaffectedSummaryScope = repo.summaryScope(
      fromDate: DateTime(2026, 10, 1),
      toDate: DateTime(2026, 10, 31, 23, 59, 59, 999),
      accountId: 7,
      displayCurrency: 'EGP',
    );
    final oldBudgetScope = repo.budgetScope(
      month: 11,
      year: 2026,
      displayCurrency: 'EGP',
    );
    final newBudgetScope = repo.budgetScope(
      month: 12,
      year: 2026,
      displayCurrency: 'EGP',
    );
    final user202Scope = DataScope(
      userScope: '202',
      resource: 'summary',
      accountId: '7',
      periodKey: '2026-11-01_2026-11-30',
      displayCurrency: 'EGP',
    );

    for (final scope in [
      oldSummaryScope,
      newSummaryScope,
      unaffectedSummaryScope,
      oldBudgetScope,
      newBudgetScope,
      user202Scope,
    ]) {
      await SharedDataLayer.instance.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          periodKey: scope.periodKey,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 10),
          data: {'ok': true},
        ),
      );
    }

    var shouldFail = true;
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (shouldFail) {
        throw DioException(
          requestOptions: options,
          error: const SocketException('offline'),
          type: DioExceptionType.connectionError,
        );
      }
      if (options.method == 'PUT' &&
          options.path.contains(ApiEndpoints.walletUpdateTransaction)) {
        return _jsonBody(
          _txJson(
            id: 55,
            title: 'Moved Refund Tx',
            amount: 350,
            accountId: 8,
            categoryId: 11,
            dateIso: '2026-12-12T10:00:00.000Z',
            transferFee: 15,
            isRefund: true,
          ),
        );
      }
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    final events = <WalletDataMutationEvent>[];
    final sub = WalletDataSyncService.onMutation.listen(events.add);

    // 1. Failed mutation: throws, emits NO event, and does NOT dirty any cache!
    await expectLater(
      repo.updateTransaction(
        55,
        title: 'Moved Refund Tx',
        amount: 350,
        type: 'Withdrawal',
        categoryId: 11,
        accountId: 8,
        transactionDate: DateTime.utc(2026, 12, 12),
        previousAccountId: 7,
        previousTransactionDate: DateTime.utc(2026, 11, 15),
      ),
      throwsException,
    );
    expect(events, isEmpty);
    expect((await SharedDataLayer.instance.store.read(oldSummaryScope))?.dirty, isFalse);

    // 2. Successful mutation moving tx from account 7 / Nov -> account 8 / Dec:
    shouldFail = false;
    final updated = await repo.updateTransaction(
      55,
      title: 'Moved Refund Tx',
      amount: 350,
      type: 'Withdrawal',
      categoryId: 11,
      accountId: 8,
      transferFee: 15,
      transactionDate: DateTime.utc(2026, 12, 12),
      previousAccountId: 7,
      previousTransactionDate: DateTime.utc(2026, 11, 15),
    );
    expect(updated.tags, contains('refund'));
    expect(updated.transferFee, 15);
    await Future<void>.delayed(Duration.zero);
    expect(events.length, 1);
    expect(events.single.kind, WalletMutationKind.updated);
    expect(events.single.previousAccountId, 7);

    // Both old and new scopes for user 101 are marked dirty; user 202 is untouched.
    expect((await SharedDataLayer.instance.store.read(oldSummaryScope))?.dirty, isTrue);
    expect((await SharedDataLayer.instance.store.read(newSummaryScope))?.dirty, isTrue);
    expect((await SharedDataLayer.instance.store.read(unaffectedSummaryScope))?.dirty, isFalse);
    expect((await SharedDataLayer.instance.store.read(oldBudgetScope))?.dirty, isTrue);
    expect((await SharedDataLayer.instance.store.read(newBudgetScope))?.dirty, isTrue);
    expect((await SharedDataLayer.instance.store.read(user202Scope))?.dirty, isFalse);

    await sub.cancel();
  });

  testWidgets('TransactionsPage reflects add, move-out edit, and delete immediately without duplicate rows on background refresh', timeout: const Timeout(Duration(seconds: 10)), (tester) async {
    final refreshGate = Completer<void>();
    var gateRefresh = false;
    final serverRows = <Map<String, dynamic>>[
      _txJson(id: 1, title: 'Initial Coffee', amount: 80, accountId: 7),
    ];

    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.method == 'POST' &&
          options.path.contains(ApiEndpoints.walletAddTransaction)) {
        final created = _txJson(
          id: 99,
          title: 'Instant Lunch',
          amount: 220,
          accountId: 7,
        );
        serverRows.insert(0, created);
        return _jsonBody(created);
      }
      if (options.method == 'PUT' &&
          options.path.contains(ApiEndpoints.walletUpdateTransaction)) {
        final updatedJson = _txJson(
          id: 99,
          title: 'Updated Lunch',
          amount: 220,
          accountId: 8,
        );
        serverRows.removeWhere((e) => e['id'] == 99);
        serverRows.insert(0, updatedJson);
        return _jsonBody(updatedJson);
      }
      if (options.method == 'DELETE' &&
          options.path.contains(ApiEndpoints.walletDeleteTransaction)) {
        serverRows.removeWhere((e) => e['id'] == 1);
        return _jsonBody({}, statusCode: 204);
      }
      if (options.path.contains(ApiEndpoints.walletTransactions)) {
        if (gateRefresh) {
          await refreshGate.future;
        }
        return _jsonBody(
          _txListJson(
            transactions: List<Map<String, dynamic>>.from(serverRows),
            totalSpent: serverRows.fold<double>(
              0,
              (s, e) => s + (e['amount'] as num).toDouble(),
            ),
          ),
        );
      }
      if (options.path.contains('Account')) return _jsonBody([]);
      if (options.path.contains('Category')) return _jsonBody([]);
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    await tester.pumpWidget(_wrapTransactions());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('Initial Coffee'), findsOneWidget);

    // 1. Add transaction while background SWR refresh is still gated:
    gateRefresh = true;
    final repo = WalletRepository();
    await tester.runAsync(() async {
      await repo.addTransaction(
        title: 'Instant Lunch',
        amount: 220,
        type: 'Withdrawal',
        categoryId: 10,
        accountId: 7,
        transactionDate: DateTime.utc(2026, 12, 11),
      );
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    // Immediately visible BEFORE background refresh completes!
    expect(find.text('Instant Lunch'), findsOneWidget);

    // Release background refresh -> row must appear ONCE (no duplicate).
    gateRefresh = false;
    refreshGate.complete();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('Instant Lunch'), findsOneWidget);

    // 2. Edit transaction 99 title -> updates immediately!
    await tester.runAsync(() async {
      await repo.updateTransaction(
        99,
        title: 'Updated Lunch',
        amount: 220,
        type: 'Withdrawal',
        categoryId: 10,
        accountId: 8,
        previousAccountId: 7,
        transactionDate: DateTime.utc(2026, 12, 11),
        previousTransactionDate: DateTime.utc(2026, 12, 11),
      );
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Updated Lunch'), findsOneWidget);

    // 3. Delete transaction 1: disappears immediately!
    await tester.runAsync(() async {
      await repo.deleteTransaction(1);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Initial Coffee'), findsNothing);
  });
}
