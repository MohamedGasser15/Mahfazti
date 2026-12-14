import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/account_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/spending_breakdown_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedAccounts extends AccountRepository {
  final gate = Completer<void>();

  @override
  Future<List<AccountItem>> getAccounts({bool includeArchived = false}) async {
    await gate.future;
    return const <AccountItem>[];
  }
}

class _CachedSummary extends WalletRepository {
  final gate = Completer<void>();

  @override
  Stream<ResourceState<WalletSummary>> loadSummarySwr({
    required DateTime fromDate,
    required DateTime toDate,
    int? accountId,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) async* {
    const summary = WalletSummary(
      totalIncome: 0,
      totalExpenses: 400,
      netSavings: -400,
      expensesByCategory: [
        CategorySummary(
          categoryId: 1,
          categoryNameAr: 'طعام',
          categoryNameEn: 'Food',
          total: 400,
          count: 1,
        ),
      ],
      incomeByCategory: [],
      transactionCount: 1,
    );
    yield const ResourceState<WalletSummary>(
      data: summary,
      freshness: ResourceFreshness.cachedFresh,
      isRefreshing: true,
      isOffline: false,
    );
    await gate.future;
    yield const ResourceState<WalletSummary>(
      data: summary,
      freshness: ResourceFreshness.liveFresh,
      isRefreshing: false,
      isOffline: false,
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

  testWidgets('Home opens breakdown from cached summary before account refresh',
      (tester) async {
    final accounts = _DelayedAccounts();
    final summary = _CachedSummary();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: SpendingBreakdownScreen(
        walletRepository: summary,
        accountRepository: accounts,
        useAllAccountsWhenNull: true,
        initialDate: DateTime(2026, 12, 1),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.textContaining('400'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    summary.gate.complete();
    accounts.gate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cached categories wait for group mappings before drawing the breakdown',
      (tester) async {
    final accounts = _DelayedAccounts();
    final summary = _CachedSummary();
    final groupsGate = Completer<List<CategoryGroup>>();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: SpendingBreakdownScreen(
        walletRepository: summary,
        accountRepository: accounts,
        groupsLoader: () => groupsGate.future,
        groupMappingsLoader: () async => {1: 'food'},
        useAllAccountsWhenNull: true,
        initialDate: DateTime(2026, 12, 1),
      ),
    ));
    await tester.pump();
    expect(find.textContaining('400'), findsWidgets);
    expect(find.text('Food'), findsNothing);
    expect(find.text('Food & Drinks'), findsNothing);

    groupsGate.complete([
      CategoryGroup(
        id: 'food',
        name: 'Food & Drinks',
        colorValue: 0xFFFF6B00,
        createdAt: DateTime(2026, 12, 1),
      ),
    ]);
    summary.gate.complete();
    accounts.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Food & Drinks'), findsOneWidget);
    expect(find.text('Food'), findsNothing);
  });
}
