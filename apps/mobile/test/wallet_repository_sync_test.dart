import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CapturingHttpClientAdapter implements HttpClientAdapter {
  RequestOptions? lastOptions;
  int statusCode = 200;
  Map<String, dynamic> responseData = const {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    final bytes = utf8.encode(jsonEncode(responseData));
    return ResponseBody.fromBytes(
      bytes,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _CapturingHttpClientAdapter adapter;
  late WalletRepository repo;

  setUp(() async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    adapter = _CapturingHttpClientAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    dio.httpClientAdapter = adapter;
    ApiService().dioForTesting = dio;
    repo = WalletRepository();
  });

  test(
    'addTransaction and updateTransaction send UTC transactionDate and invalidate budget cache only on success',
    () async {
      final now = DateTime.now();
      const userScope = 'guest';
      const currency = 'EGP';
      const startDay = 1;

      await WalletCacheService.saveScopedBudget(
        data: {'monthlyBudget': 5000, 'currentSpending': 100},
        userScope: userScope,
        currency: currency,
        month: now.month,
        year: now.year,
        startDay: startDay,
      );
      expect(
        await WalletCacheService.getScopedBudget(
          userScope: userScope,
          currency: currency,
          month: now.month,
          year: now.year,
          startDay: startDay,
        ),
        isNotNull,
      );

      var syncEvents = 0;
      final sub = WalletDataSyncService.onDataChanged.listen((_) {
        syncEvents++;
      });
      addTearDown(sub.cancel);

      final localBoundaryDate = DateTime(2026, 6, 1, 0, 30);
      final expectedUtcIso = localBoundaryDate.toUtc().toIso8601String();

      adapter.statusCode = 200;
      adapter.responseData = {
        'id': 42,
        'title': 'Coffee',
        'amount': 120.0,
        'transactionDate': expectedUtcIso,
        'type': 'Withdrawal',
        'categoryId': 1,
        'currency': 'EGP',
      };

      await repo.addTransaction(
        amount: 120.0,
        type: 'Withdrawal',
        categoryId: 1,
        accountId: 1,
        currency: 'EGP',
        transactionDate: localBoundaryDate,
      );

      expect(
        (adapter.lastOptions!.data as Map)['transactionDate'],
        expectedUtcIso,
      );
      expect(
        (adapter.lastOptions!.data as Map)['transactionDate']
            .toString()
            .endsWith('Z'),
        isTrue,
      );
      expect(
        await WalletCacheService.getScopedBudget(
          userScope: userScope,
          currency: currency,
          month: now.month,
          year: now.year,
          startDay: startDay,
        ),
        isNull,
      );
      await Future<void>.delayed(Duration.zero);
      expect(syncEvents, 1);

      // Re-seed cache and verify failed updateTransaction does NOT invalidate cache or notify
      await WalletCacheService.saveScopedBudget(
        data: {'monthlyBudget': 5000, 'currentSpending': 220},
        userScope: userScope,
        currency: currency,
        month: now.month,
        year: now.year,
        startDay: startDay,
      );

      adapter.statusCode = 500;
      adapter.responseData = {'message': 'Server error'};

      await expectLater(
        () => repo.updateTransaction(
          42,
          amount: 200.0,
          type: 'Withdrawal',
          categoryId: 1,
          accountId: 1,
          currency: 'EGP',
          transactionDate: localBoundaryDate,
        ),
        throwsException,
      );

      expect(
        await WalletCacheService.getScopedBudget(
          userScope: userScope,
          currency: currency,
          month: now.month,
          year: now.year,
          startDay: startDay,
        ),
        isNotNull,
      );
      await Future<void>.delayed(Duration.zero);
      expect(syncEvents, 1);

      // Successful updateTransaction sends UTC ISO-8601 ('Z') and invalidates cache
      adapter.statusCode = 200;
      adapter.responseData = {
        'id': 42,
        'title': 'Coffee',
        'amount': 200.0,
        'transactionDate': expectedUtcIso,
        'type': 'Withdrawal',
        'categoryId': 1,
        'currency': 'EGP',
      };

      await repo.updateTransaction(
        42,
        amount: 200.0,
        type: 'Withdrawal',
        categoryId: 1,
        accountId: 1,
        currency: 'EGP',
        transactionDate: localBoundaryDate,
      );

      expect(
        (adapter.lastOptions!.data as Map)['transactionDate'],
        expectedUtcIso,
      );
      expect(
        (adapter.lastOptions!.data as Map)['transactionDate']
            .toString()
            .endsWith('Z'),
        isTrue,
      );
      expect(
        await WalletCacheService.getScopedBudget(
          userScope: userScope,
          currency: currency,
          month: now.month,
          year: now.year,
          startDay: startDay,
        ),
        isNull,
      );
      await Future<void>.delayed(Duration.zero);
      expect(syncEvents, 2);
    },
  );
}
