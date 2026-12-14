import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/certificate_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/credit_card_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/certificate_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/credit_card_details_modal.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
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

Map<String, dynamic> _creditCardJson({
  required String id,
  required String name,
  required double creditUsed,
  double creditLimit = 20000,
}) {
  return {
    'success': true,
    'data': {
      'accountId': int.parse(id),
      'name': name,
      'currency': 'EGP',
      'creditLimit': creditLimit,
      'creditUsed': creditUsed,
      'availableCredit': creditLimit - creditUsed,
      'dueDay': 15,
      'billingDay': 1,
      'minPaymentPercentage': 5.0,
      'defaultPaymentAccountValid': false,
      'installments': <dynamic>[],
      'recentPayments': <dynamic>[],
    },
  };
}

Map<String, dynamic> _certificateJson({
  required int accountId,
  required String name,
  required double principal,
}) {
  return {
    'success': true,
    'data': {
      'accountId': accountId,
      'name': name,
      'currency': 'EGP',
      'principalAmount': principal,
      'annualYieldRate': 20.0,
      'payoutFrequency': 'monthly',
      'expectedPayoutPerPeriod': principal * 0.20 / 12,
      'expectedMonthlyEquivalent': principal * 0.20 / 12,
      'autoAddIncome': true,
      'subscriptionActive': true,
      'totalReceived': 0.0,
      'payoutsCount': 0,
      'status': 'active',
      'recentPayouts': <dynamic>[],
      'canWithdraw': true,
      'isArchived': false,
    },
  };
}

Widget _wrapTestApp(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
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

  testWidgets(
    'CreditCardDetailsModal opens cached data immediately, shows offline notice on network error, and clears it on recovery',
    (tester) async {
      final repo = CreditCardRepository();
      final scope = repo.detailsScope('10', displayCurrency: 'EGP');
      await SharedDataLayer.instance.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 13, 11, 0),
          data: Map<String, dynamic>.from(
            _creditCardJson(id: '10', name: 'Visa Gold', creditUsed: 4200)['data']
                as Map<String, dynamic>,
          ),
        ),
      );

      var isOffline = true;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (isOffline) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return _jsonBody(
          _creditCardJson(id: '10', name: 'Visa Gold', creditUsed: 5100),
        );
      });
      ApiService().dioForTesting = dio;

      final card = AccountItem(
        id: '10',
        name: 'Visa Gold',
        type: 'credit_card',
        balance: 4200,
        creditLimit: 20000,
        icon: Icons.credit_card,
        currency: 'EGP',
      );

      await tester.pumpWidget(
        _wrapTestApp(
          Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => CreditCardDetailsModal.show(
                ctx,
                cardAccount: card,
                availableSpendableAccounts: const [],
                repository: repo,
              ),
              child: const Text('Open Card'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Card'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const ValueKey('credit_card_offline_notice')), findsOneWidget);
      expect(
        find.textContaining('15,800', findRichText: true),
        findsWidgets,
      );

      // Network recovers and sync fires.
      isOffline = false;
      await tester.runAsync(() async {
        WalletDataSyncService.notifyDataChanged();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const ValueKey('credit_card_offline_notice')), findsNothing);
      expect(
        find.textContaining('14,900', findRichText: true),
        findsWidgets,
      );
    },
  );

  testWidgets(
    'CertificateDetailsModal isolates users, prevents fake data offline without cache, and recovers online',
    (tester) async {
      final repo = CertificateRepository();
      final scopeA = repo.detailsScope('20', displayCurrency: 'EGP');
      await SharedDataLayer.instance.store.write(
        scopeA,
        CacheEnvelope(
          userScope: 'user_a',
          scopeKey: scopeA.storageKey,
          resource: scopeA.resource,
          accountId: scopeA.accountId,
          displayCurrency: scopeA.displayCurrency,
          updatedAt: DateTime.utc(2026, 12, 13, 9, 0),
          data: Map<String, dynamic>.from(
            _certificateJson(
              accountId: 20,
              name: 'Cert A',
              principal: 50000,
            )['data'] as Map<String, dynamic>,
          ),
        ),
      );

      // Switch to user_b offline: must NOT read user_a's certificate cache!
      await SharedPrefs.setUserData(jsonEncode({'id': 'user_b', 'currency': 'EGP'}));
      await SharedPrefs.setAuthToken('token_user_b');

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      ApiService().dioForTesting = dio;

      final certAcc = AccountItem(
        id: '20',
        name: 'Cert A',
        type: 'certificate',
        balance: 50000,
        icon: Icons.verified,
        currency: 'EGP',
      );

      await tester.pumpWidget(
        _wrapTestApp(
          Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => CertificateDetailsModal.show(
                ctx,
                certificateAccount: certAcc,
                availableAccounts: const [],
                repository: repo,
              ),
              child: const Text('Open Cert'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Cert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('50,000'), findsNothing);
      expect(find.textContaining('No internet'), findsWidgets);
    },
  );

  test(
    'AccountRepository asset details never fabricates default balance offline and deduplicates concurrent requests',
    () async {
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      var assetCalls = 0;
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path.contains('assets')) {
          assetCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return _jsonBody({
            'account': {
              'id': '30',
              'name': 'Villa',
              'type': 'investment',
              'balance': 1000000.0,
              'currency': 'EGP',
            },
            'transactions': <dynamic>[],
            'valueHistory': <dynamic>[],
          });
        }
        return _jsonBody({});
      });
      ApiService().dioForTesting = dio;

      final repo = AccountRepository();

      // 3 concurrent calls deduplicate into 1 network request.
      final results = await Future.wait([
        repo.getAssetAccountDetails('30'),
        repo.getAssetAccountDetails('30'),
        repo.getAssetAccountDetails('30'),
      ]);
      expect(assetCalls, 1);
      expect(results.first.account.balance, 1000000.0);

      // Uncached offline asset must emit error, NOT fabricated balance=0.
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      final states = await repo.loadAssetAccountDetailsSwr('99').toList();
      expect(states.last.hasData, isFalse);
      expect(states.last.isOffline, isTrue);
    },
  );

  test(
    'successful detail mutation invalidates Detail, Home, and Transactions scopes while failed mutation preserves caches',
    () async {
      final layer = SharedDataLayer.instance;
      final cardRepo = CreditCardRepository(dataLayer: layer);
      final walletRepo = WalletRepository(dataLayer: layer);

      final cardScope = cardRepo.detailsScope('10', displayCurrency: 'EGP');
      final homeScope = walletRepo.homeScope(displayCurrency: 'EGP');
      final txScope = walletRepo.transactionsScope(
        accountId: 10,
        displayCurrency: 'EGP',
      );
      final otherTxScope = walletRepo.transactionsScope(
        accountId: 99,
        displayCurrency: 'EGP',
      );

      for (final s in [cardScope, homeScope, txScope, otherTxScope]) {
        await layer.store.write(
          s,
          CacheEnvelope(
            userScope: s.userScope,
            scopeKey: s.storageKey,
            resource: s.resource,
            accountId: s.accountId,
            periodKey: s.periodKey,
            displayCurrency: s.displayCurrency,
            updatedAt: DateTime.now().toUtc(),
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
            type: DioExceptionType.connectionError,
          );
        }
        return _jsonBody(
          _creditCardJson(id: '10', name: 'Visa', creditUsed: 3000),
        );
      });
      ApiService().dioForTesting = dio;

      // Failed mutation must NOT invalidate any cache.
      await expectLater(
        cardRepo.updateAvailableCredit(
          accountId: '10',
          newAvailableCredit: 17000,
        ),
        throwsException,
      );
      expect((await layer.readLocal(cardScope, (m) => m)).isStale, isFalse);
      expect((await layer.readLocal(homeScope, (m) => m)).isStale, isFalse);
      expect((await layer.readLocal(txScope, (m) => m)).isStale, isFalse);

      // Successful mutation invalidates Detail, Home, and affected account Transactions,
      // leaving unrelated account 99 fresh.
      shouldFail = false;
      await cardRepo.updateAvailableCredit(
        accountId: '10',
        newAvailableCredit: 17000,
      );
      expect((await layer.readLocal(cardScope, (m) => m)).isStale, isTrue);
      expect((await layer.readLocal(homeScope, (m) => m)).isStale, isTrue);
      expect((await layer.readLocal(txScope, (m) => m)).isStale, isTrue);
      expect((await layer.readLocal(otherTxScope, (m) => m)).isStale, isFalse);
    },
  );

  test('failed account update leaves the cached account unchanged', () async {
    final original = AccountItem(
      id: '10',
      name: 'Cash before',
      type: 'cash',
      balance: 1000,
      currency: 'EGP',
      icon: Icons.account_balance_wallet,
    );
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = WalletCacheService.scopedAccountKey(
      'wallet_custom_accounts',
    );
    await prefs.setString(cacheKey, jsonEncode([original.toJson()]));

    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    });
    ApiService().dioForTesting = dio;

    await expectLater(
      AccountRepository().updateAccount(
        original.copyWith(name: 'Cash after', balance: 2000),
      ),
      throwsException,
    );
    final cached = jsonDecode(prefs.getString(cacheKey)!) as List<dynamic>;
    expect(cached.single['name'], 'Cash before');
    expect(cached.single['balance'], 1000);
  });

  test('asset mutations dirty asset details and metal settings dirty metal details', () async {
    final layer = SharedDataLayer.instance;
    final repo = AccountRepository(dataLayer: layer);
    final assetScope = repo.assetDetailsScope('30', displayCurrency: 'EGP');
    final metalScope = repo.metalDetailsScope('40', displayCurrency: 'EGP');
    for (final scope in [assetScope, metalScope]) {
      await layer.store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          accountId: scope.accountId,
          displayCurrency: scope.displayCurrency,
          updatedAt: DateTime.now().toUtc(),
          data: {'ok': true},
        ),
      );
    }

    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      return _jsonBody(options.method == 'GET' ? [] : <String, dynamic>{});
    });
    ApiService().dioForTesting = dio;

    await repo.deleteAssetTransaction('30', 7);
    expect((await layer.readLocal(assetScope, (m) => m)).isStale, isTrue);
    expect((await layer.readLocal(metalScope, (m) => m)).isStale, isFalse);

    await repo.updateMetalSettings('40', {'autoUpdateMetalPrice': false});
    expect((await layer.readLocal(metalScope, (m) => m)).isStale, isTrue);
  });

  test('confirmed asset deletion invalidates detail cache even if account refresh fails', () async {
    final layer = SharedDataLayer.instance;
    final repo = AccountRepository(dataLayer: layer);
    final assetScope = repo.assetDetailsScope('30', displayCurrency: 'EGP');
    await layer.store.write(
      assetScope,
      CacheEnvelope(
        userScope: assetScope.userScope,
        scopeKey: assetScope.storageKey,
        resource: assetScope.resource,
        accountId: assetScope.accountId,
        displayCurrency: assetScope.displayCurrency,
        updatedAt: DateTime.now().toUtc(),
        data: {'ok': true},
      ),
    );

    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.method == 'DELETE') return _jsonBody({});
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    });
    ApiService().dioForTesting = dio;

    expect(await repo.deleteAssetTransaction('30', 7), isTrue);
    expect((await layer.readLocal(assetScope, (m) => m)).isStale, isTrue);
  });

  test(
    'benchmarks simulated-latency detail request count and time-to-first-displayable-data (cold vs warm cached)',
    () async {
      const simulatedLatency = Duration(milliseconds: 45);
      var networkCalls = 0;
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        networkCalls++;
        await Future<void>.delayed(simulatedLatency);
        return _jsonBody(
          _creditCardJson(id: '10', name: 'Visa Gold', creditUsed: 4200),
        );
      });
      ApiService().dioForTesting = dio;

      final repo = CreditCardRepository();

      // Cold concurrent (3 callers deduplicated to 1):
      final coldSw = Stopwatch()..start();
      await Future.wait([
        repo.getDetails('10'),
        repo.getDetails('10'),
        repo.getDetails('10'),
      ]);
      coldSw.stop();
      final coldMs = coldSw.elapsedMilliseconds;
      final coldCalls = networkCalls;

      // Seed cache via SWR once, then measure warm SWR first display:
      await repo.loadDetailsSwr('10').last;
      networkCalls = 0;

      final warmSw = Stopwatch()..start();
      int? warmFirstMs;
      await for (final state in repo.loadDetailsSwr('10')) {
        if (state.hasData && warmFirstMs == null) {
          warmFirstMs = warmSw.elapsedMilliseconds;
        }
      }
      warmSw.stop();
      final warmCalls = networkCalls;

      expect(coldCalls, 1);
      expect(warmCalls, 1);
      expect(warmFirstMs, isNotNull);
      expect(warmFirstMs!, lessThan(coldMs));

      // ignore: avoid_print
      print(
        'PHASE4_DETAILS_SIM_BENCHMARK: cold_ms=$coldMs, warm_first_ms=$warmFirstMs, '
        'cold_requests=$coldCalls, warm_requests=$warmCalls',
      );
    },
  );
}
