import 'dart:async';
import 'dart:convert';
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
  int accountId = 1,
}) {
  return {
    'id': id,
    'title': title,
    'amount': amount,
    'type': type,
    'accountId': accountId,
    'currency': 'EGP',
    'transactionDate': DateTime.utc(2026, 12, 13, 12, 0).toIso8601String(),
    'categoryId': 1,
    'categoryNameEn': 'Food',
    'categoryNameAr': 'طعام',
  };
}

Map<String, dynamic> _txListJson({
  required List<Map<String, dynamic>> transactions,
  int page = 1,
  int totalPages = 1,
  double? totalSpent,
  double? totalReceived,
  List<String> unconvertedCurrencies = const [],
}) {
  return {
    'transactions': transactions,
    'totalCount': transactions.length,
    'page': page,
    'pageSize': 20,
    'totalPages': totalPages,
    if (totalSpent != null) 'totalSpent': totalSpent,
    if (totalReceived != null) 'totalReceived': totalReceived,
    'unconvertedCurrencies': unconvertedCurrencies,
  };
}

Widget _buildTransactionsApp({
  Future<void> Function(dynamic tx)? onEditTransaction,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: TransactionsPage(
      onEditTransaction: onEditTransaction == null
          ? null
          : (tx) => onEditTransaction(tx),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  final Map<String, String> secureStore = {};

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (MethodCall call) async {
          final args = call.arguments as Map?;
          final key = args?['key']?.toString();
          switch (call.method) {
            case 'read':
              return key != null ? secureStore[key] : null;
            case 'write':
              if (key != null && args?['value'] != null) {
                secureStore[key] = args!['value'].toString();
              }
              return null;
            case 'delete':
              if (key != null) secureStore.remove(key);
              return null;
            case 'deleteAll':
              secureStore.clear();
              return null;
            case 'readAll':
              return Map<String, String>.from(secureStore);
            default:
              return null;
          }
        });
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
  });

  setUp(() async {
    secureStore.clear();
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    await SharedPrefs.setAuthToken('token_user_a');
    await SharedPrefs.setUserData(jsonEncode({'id': 'user_a', 'currency': 'EGP'}));
    await SharedPrefs.setCurrency('EGP');
    ApiService().resetAuthStateForTesting();
    SharedDataLayer.instance = SharedDataLayer(store: InMemoryLocalCacheStore());
  });

  tearDown(() {
    ApiService().resetTestingDio();
  });

  testWidgets('category chips show used categories ordered by transaction count', (
    tester,
  ) async {
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.path.contains(ApiEndpoints.walletTransactions)) {
        return _jsonBody(
          _txListJson(
            transactions: [_txJson(id: 1, title: 'Lunch', amount: 50)],
            totalSpent: 50,
            totalReceived: 0,
          ),
        );
      }
      if (options.path.contains('Category')) {
        return _jsonBody([
          {'id': 1, 'nameEn': 'Food', 'nameAr': 'طعام', 'transactionCount': 2, 'isActive': true},
          {'id': 2, 'nameEn': 'Coffee', 'nameAr': 'قهوة', 'transactionCount': 8, 'isActive': true},
          {'id': 3, 'nameEn': 'Unused', 'nameAr': 'غير مستخدم', 'transactionCount': 0, 'isActive': true},
        ]);
      }
      if (options.path.contains('Account')) return _jsonBody([]);
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    await tester.pumpWidget(_buildTransactionsApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Unused'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Coffee')).dx,
      lessThan(tester.getTopLeft(find.text('Food')).dx),
    );
  });

  testWidgets(
    'repeated open with valid scoped cache shows rows & totals immediately and refreshes silently in background',
    (tester) async {
      final scope = WalletRepository().transactionsScope(
        page: 1,
        pageSize: 20,
        fromDate: DateTime(DateTime.now().year, DateTime.now().month, 1),
        toDate: DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59, 59, 999),
        displayCurrency: 'EGP',
      );
      await SharedDataLayer.instance.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          periodKey: scope.periodKey,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 13, 10, 0),
          data: _txListJson(
            transactions: [
              _txJson(id: 1, title: 'Cached Coffee', amount: 150),
            ],
            totalSpent: 150,
            totalReceived: 2000,
          ),
        ),
      );

      final refreshGate = Completer<void>();
      var txCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          txCalls++;
          await refreshGate.future;
          return _jsonBody(
            _txListJson(
              transactions: [
                _txJson(id: 2, title: 'Live Groceries', amount: 450),
              ],
              totalSpent: 450,
              totalReceived: 3000,
            ),
          );
        }
        if (options.path.contains('Account')) return _jsonBody([]);
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildTransactionsApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));

      // Cached row & server totals appear immediately while refresh is pending.
      expect(find.text('Cached Coffee'), findsOneWidget);
      expect(find.textContaining('2,000'), findsWidgets);

      refreshGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Live Groceries'), findsOneWidget);
      expect(find.text('Cached Coffee'), findsNothing);
      expect(find.textContaining('3,000'), findsWidgets);
      expect(txCalls, 1);
    },
  );

  testWidgets(
    'isolates two accounts and two users offline without cross-leakage',
    (tester) async {
      final scopeAcc1 = WalletRepository().transactionsScope(
        page: 1,
        pageSize: 20,
        fromDate: DateTime(DateTime.now().year, DateTime.now().month, 1),
        toDate: DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59, 59, 999),
        accountId: 1,
        displayCurrency: 'EGP',
      );
      final scopeAcc2 = WalletRepository().transactionsScope(
        page: 1,
        pageSize: 20,
        fromDate: DateTime(DateTime.now().year, DateTime.now().month, 1),
        toDate: DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59, 59, 999),
        accountId: 2,
        displayCurrency: 'EGP',
      );
      for (final entry in [
        (scopeAcc1, 'Acc1 Rent', 5000.0),
        (scopeAcc2, 'Acc2 Snack', 50.0),
      ]) {
        await SharedDataLayer.instance.store.write(
          entry.$1,
          CacheEnvelope(
            userScope: entry.$1.userScope,
            scopeKey: entry.$1.storageKey,
            resource: entry.$1.resource,
            accountId: entry.$1.accountId,
            periodKey: entry.$1.periodKey,
            displayCurrency: entry.$1.displayCurrency,
            updatedAt: DateTime.utc(2026, 12, 13, 9, 0),
            data: _txListJson(
              transactions: [_txJson(id: 10, title: entry.$2, amount: entry.$3)],
              totalSpent: entry.$3,
              totalReceived: 0,
            ),
          ),
        );
      }

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains('Account') && !options.path.contains('Order')) {
          return _jsonBody([
            {'id': 1, 'name': 'Bank A', 'type': 'bank', 'balance': 1000, 'currency': 'EGP'},
            {'id': 2, 'name': 'Cash B', 'type': 'cash', 'balance': 500, 'currency': 'EGP'},
          ]);
        }
        if (options.path.contains('Category')) return _jsonBody([]);
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      ApiService().dioForTesting = dio;

      // Seed All Accounts for user_a as well.
      final scopeAll = WalletRepository().transactionsScope(
        page: 1,
        pageSize: 20,
        fromDate: DateTime(DateTime.now().year, DateTime.now().month, 1),
        toDate: DateTime(DateTime.now().year, DateTime.now().month + 1, 0, 23, 59, 59, 999),
        displayCurrency: 'EGP',
      );
      await SharedDataLayer.instance.store.write(
        scopeAll,
        CacheEnvelope(
          userScope: scopeAll.userScope,
          scopeKey: scopeAll.storageKey,
          resource: scopeAll.resource,
          accountId: scopeAll.accountId,
          periodKey: scopeAll.periodKey,
          displayCurrency: scopeAll.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 13, 9, 0),
          data: _txListJson(
            transactions: [_txJson(id: 11, title: 'UserA AllItem', amount: 777)],
            totalSpent: 777,
            totalReceived: 0,
          ),
        ),
      );
      final scopeUserB = scopeAll.copyWith(userScope: 'user_b');
      await SharedDataLayer.instance.store.write(
        scopeUserB,
        CacheEnvelope(
          userScope: scopeUserB.userScope,
          scopeKey: scopeUserB.storageKey,
          resource: scopeUserB.resource,
          accountId: scopeUserB.accountId,
          periodKey: scopeUserB.periodKey,
          displayCurrency: scopeUserB.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 13, 9, 0),
          data: _txListJson(
            transactions: [_txJson(id: 12, title: 'UserB AllItem', amount: 42)],
            totalSpent: 42,
            totalReceived: 0,
          ),
        ),
      );

      await tester.pumpWidget(_buildTransactionsApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('UserA AllItem'), findsOneWidget);
      expect(find.byKey(const ValueKey('transactions_offline_status_notice')), findsOneWidget);

      // Verify acc1 and acc2 caches are isolated in SharedDataLayer.
      final readAcc1 = await SharedDataLayer.instance.store.read(scopeAcc1);
      final readAcc2 = await SharedDataLayer.instance.store.read(scopeAcc2);
      expect(readAcc1?.data['totalSpent'], 5000.0);
      expect(readAcc2?.data['totalSpent'], 50.0);

      // Switch to user_b offline: user_a's rows must disappear immediately.
      await SharedPrefs.setUserData(jsonEncode({'id': 'user_b', 'currency': 'EGP'}));
      await SharedPrefs.setAuthToken('token_user_b');
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('UserA AllItem'), findsNothing);
      expect(find.text('UserB AllItem'), findsOneWidget);
    },
  );

  testWidgets(
    'discards out-of-order filter/search responses and never infers totals from page 1 when server totals are missing',
    (tester) async {
      final allGate = Completer<void>();
      var callNum = 0;

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          callNum++;
          final q = options.queryParameters['searchQuery']?.toString() ?? '';
          if (q.isEmpty && callNum == 1) {
            await allGate.future;
            return _jsonBody(
              _txListJson(
                transactions: [_txJson(id: 1, title: 'Stale All Item', amount: 999)],
                totalSpent: 999,
                totalReceived: 0,
              ),
            );
          }
          // Search query response omits server totals -> must NOT infer from page 1!
          return _jsonBody(
            _txListJson(
              transactions: [_txJson(id: 2, title: 'Target Match', amount: 250)],
              totalSpent: null,
              totalReceived: null,
            ),
          );
        }
        if (options.path.contains('Account')) return _jsonBody([]);
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildTransactionsApp());
      await tester.pump();

      // Rapidly enter search query while initial request is still in-flight.
      await tester.enterText(find.byType(TextField).first, 'Target');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 50));

      // Now complete the stale initial request AFTER search result arrived.
      allGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Stale response must NOT overwrite search result.
      expect(find.text('Stale All Item'), findsNothing);
      expect(find.text('Target Match'), findsOneWidget);
      // Missing server totals must show '—' rather than inferring 250 from page 1!
      expect(find.text('—'), findsNWidgets(2));
    },
  );

  testWidgets(
    'supports >20 transactions pagination with deduplication and blocks offline mutations while recovering online',
    (tester) async {
      final page1Items = List.generate(
        20,
        (i) => _txJson(id: i + 1, title: 'Tx Item ${i + 1}', amount: 100),
      );
      final page2Items = [
        _txJson(id: 20, title: 'Tx Item 20', amount: 100), // duplicate id=20
        ...List.generate(
          5,
          (i) => _txJson(id: 21 + i, title: 'Tx Item ${21 + i}', amount: 100),
        ),
      ];

      var isOffline = false;
      var editCalled = false;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (isOffline) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          final page = options.queryParameters['page'] ?? 1;
          if (page == 1) {
            return _jsonBody(
              _txListJson(
                transactions: page1Items,
                page: 1,
                totalPages: 2,
                totalSpent: 2500,
                totalReceived: 1000,
              ),
            );
          }
          return _jsonBody(
            _txListJson(
              transactions: page2Items,
              page: 2,
              totalPages: 2,
              totalSpent: 2500,
              totalReceived: 1000,
            ),
          );
        }
        if (options.path.contains('Account')) return _jsonBody([]);
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(
        _buildTransactionsApp(
          onEditTransaction: (_) async {
            editCalled = true;
          },
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Tx Item 1'), findsOneWidget);
      expect(find.textContaining('2,500'), findsWidgets);

      // Scroll down to trigger page 2 load.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1800));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1800));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Tx Item 25'), findsOneWidget);
      // Duplicate id=20 from page 2 must not render twice.
      expect(find.text('Tx Item 20'), findsOneWidget);

      // Simulate offline on next sync refresh.
      isOffline = true;
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 3600));
      await tester.pump();

      expect(find.byKey(const ValueKey('transactions_offline_status_notice')), findsOneWidget);

      // Attempting to edit a transaction while offline must be blocked.
      await tester.tap(find.textContaining('Tx Item').first);
      await tester.pump();
      expect(editCalled, isFalse);

      // Network recovers.
      isOffline = false;
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const ValueKey('transactions_offline_status_notice')), findsNothing);
    },
  );

  testWidgets(
    'benchmarks simulated-latency time to first meaningful content and request count (cold vs warm cached)',
    (tester) async {
      const simulatedLatency = Duration(milliseconds: 50);
      var coldTxRequests = 0;

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        await Future<void>.delayed(simulatedLatency);
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          coldTxRequests++;
          return _jsonBody(
            _txListJson(
              transactions: [_txJson(id: 100, title: 'Bench Tx', amount: 333)],
              totalSpent: 333,
              totalReceived: 1000,
            ),
          );
        }
        if (options.path.contains('Account')) return _jsonBody([]);
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      // Cold open
      final coldSw = Stopwatch()..start();
      await tester.pumpWidget(_buildTransactionsApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      await tester.pump(const Duration(milliseconds: 30));
      coldSw.stop();
      final coldMs = coldSw.elapsedMilliseconds;

      // Warm open
      var warmTxRequests = 0;
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        await Future<void>.delayed(simulatedLatency);
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          warmTxRequests++;
          return _jsonBody(
            _txListJson(
              transactions: [_txJson(id: 100, title: 'Bench Tx', amount: 333)],
              totalSpent: 333,
              totalReceived: 1000,
            ),
          );
        }
        if (options.path.contains('Account')) return _jsonBody([]);
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });

      final warmSw = Stopwatch()..start();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_buildTransactionsApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      final warmVisible = find.text('Bench Tx').evaluate().isNotEmpty;
      warmSw.stop();
      final warmMs = warmSw.elapsedMilliseconds;
      await tester.pump(const Duration(milliseconds: 70));

      expect(warmVisible, isTrue);
      expect(coldTxRequests, 1);
      expect(warmTxRequests, 1);

      // ignore: avoid_print
      print(
        'PHASE3_TX_SIM_BENCHMARK: cold_first_ms=$coldMs, '
        'warm_first_ms=$warmMs, '
        'cold_tx_requests=$coldTxRequests, '
        'warm_tx_requests=$warmTxRequests',
      );
    },
  );

  testWidgets(
    'counts non-refund deposit on expense category as received instead of refund',
    (tester) async {
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains(ApiEndpoints.walletTransactions)) {
          return _jsonBody(
            _txListJson(
              transactions: [
                {
                  ..._txJson(
                    id: 1,
                    title: 'Food Deposit 1',
                    amount: 100,
                    type: 'Deposit',
                  ),
                  'categoryType': 'Expense',
                },
                {
                  ..._txJson(
                    id: 2,
                    title: 'Food Expense',
                    amount: 100,
                    type: 'Withdrawal',
                  ),
                  'categoryType': 'Expense',
                },
                {
                  ..._txJson(
                    id: 3,
                    title: 'Food Deposit 2',
                    amount: 100,
                    type: 'Deposit',
                  ),
                  'categoryType': 'Expense',
                },
              ],
              totalSpent: 0,
              totalReceived: 0,
            ),
          );
        }
        if (options.path.contains('Account')) return _jsonBody([]);
        if (options.path.contains('Category')) return _jsonBody([]);
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      await tester.pumpWidget(_buildTransactionsApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Food Deposit 1'), findsOneWidget);
      expect(find.textContaining('100'), findsWidgets);
      expect(find.textContaining('200'), findsWidgets);
    },
  );
}
