import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
  });

  test('Home insight cache requires every page in the exact account and period', () async {
    final store = InMemoryLocalCacheStore();
    final repository = WalletRepository(
      dataLayer: SharedDataLayer(store: store),
    );
    final start = DateTime(2026, 12, 1);
    final end = DateTime(2026, 12, 14, 23, 59, 59, 999);

    Future<void> savePage(int page, int transactionId) async {
      final scope = repository.transactionsScope(
        page: page,
        pageSize: 50,
        fromDate: start,
        toDate: end,
        accountId: 10,
        displayCurrency: 'EGP',
      );
      await store.write(
        scope,
        CacheEnvelope(
          userScope: scope.userScope,
          scopeKey: scope.storageKey,
          resource: scope.resource,
          updatedAt: DateTime.utc(2026, 12, 14),
          data: {
            'transactions': [
              WalletTransaction(
                id: transactionId,
                title: 'Expense',
                amount: 100,
                transactionDate: DateTime(2026, 12, 12),
                type: 'Withdrawal',
                accountId: 10,
              ).toJson(),
            ],
            'totalCount': 2,
            'page': page,
            'pageSize': 50,
            'totalPages': 2,
          },
        ),
      );
    }

    await savePage(1, 1);
    expect(
      await repository.readCachedTransactionWindow(
        fromDate: start,
        toDate: end,
        accountId: 10,
        displayCurrency: 'EGP',
      ),
      isNull,
    );
    await savePage(2, 2);
    final cached = await repository.readCachedTransactionWindow(
      fromDate: start,
      toDate: end,
      accountId: 10,
      displayCurrency: 'EGP',
    );
    expect(cached?.map((transaction) => transaction.id), [1, 2]);
    expect(
      await repository.readCachedTransactionWindow(
        fromDate: start,
        toDate: end,
        accountId: 11,
        displayCurrency: 'EGP',
      ),
      isNull,
    );
    expect(
      await repository.readCachedTransactionWindow(
        fromDate: start,
        toDate: end,
        accountId: 10,
        displayCurrency: 'USD',
      ),
      isNull,
    );
  });

}
