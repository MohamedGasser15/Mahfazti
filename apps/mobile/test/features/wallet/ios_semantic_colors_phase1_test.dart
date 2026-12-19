import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/themes/ios_system_colors.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWalletRepo extends WalletRepository {
  @override
  Future<TransactionListResponse> getTransactions({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    int? accountId,
    int? categoryId,
    String? type,
    String? searchQuery,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    return TransactionListResponse(
      transactions: [
        WalletTransaction(
          id: 1,
          title: 'Coffee',
          amount: 85,
          transactionDate: DateTime(2026, 12, 17, 10, 0),
          type: 'Withdrawal',
          categoryId: 1,
          categoryNameEn: 'Coffee',
          categoryNameAr: 'قهوة',
        ),
      ],
      totalCount: 1,
      page: 1,
      pageSize: 20,
      totalPages: 1,
      totalSpent: 85,
      totalReceived: 0,
    );
  }
}

class _FakeAccountRepo extends AccountRepository {
  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async =>
      const [];
}

class _FakeCategoryRepo extends CategoryRepository {
  @override
  Future<List<Category>> getAllCategories() async => const [];
}

void main() {
  testWidgets(
    'TransactionsPage uses iOS semantic colors in Light, Dark, and High Contrast',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      for (final scenario in [
        (brightness: Brightness.light, highContrast: false),
        (brightness: Brightness.dark, highContrast: false),
        (brightness: Brightness.dark, highContrast: true),
      ]) {
        late Color expectedBg;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(highContrast: scenario.highContrast),
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                brightness: scenario.brightness,
                platform: TargetPlatform.iOS,
              ),
              home: Builder(
                builder: (ctx) {
                  expectedBg = resolveIosSystemColor(
                    ctx,
                    CupertinoColors.systemGroupedBackground,
                  );
                  return TransactionsPage(
                    walletRepository: _FakeWalletRepo(),
                    accountRepository: _FakeAccountRepo(),
                    categoryRepository: _FakeCategoryRepo(),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.backgroundColor, expectedBg);
        expect(
          find.text(DateFormat('MMMM yyyy', 'en_US').format(DateTime.now())),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
