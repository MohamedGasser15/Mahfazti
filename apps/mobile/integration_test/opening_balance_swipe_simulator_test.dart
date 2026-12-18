import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/hide_balance_service.dart';
import 'package:my_wallet/core/services/theme_service.dart';
import 'package:my_wallet/core/utils/language_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/screens/transactions_page.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final steps = (duration.inMilliseconds / 100).ceil().clamp(1, 100);
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 120));
    if (finder.evaluate().isNotEmpty) {
      await _pumpFor(tester, const Duration(milliseconds: 300));
      return;
    }
  }
  throw TestFailure('Timed out waiting for $finder');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    await SharedPrefs.setAuthToken('sim_token');
    await SharedPrefs.setUserData(
      jsonEncode({'id': 'sim_user', 'currency': 'EGP'}),
    );
    await SharedPrefs.setCurrency('EGP');
    await ThemeService.init();
    await LanguageService.init();
    await LiquidGlassWidgets.initialize();
    ApiService().resetAuthStateForTesting();
    SharedDataLayer.instance = SharedDataLayer(
      store: InMemoryLocalCacheStore(),
    );
  });

  tearDown(() {
    ApiService().resetTestingDio();
  });

  testWidgets(
    'iOS Simulator: edge-swipe back in every AddAccountScreen step preserves input (LTR & RTL)',
    (tester) async {
      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(requestOptions: options, data: const [], statusCode: 200),
            );
          },
        ),
      );
      ApiService().dioForTesting = dio;

      for (final locale in const [Locale('en'), Locale('ar')]) {
        await tester.pumpWidget(
          LiquidGlassWidgets.wrap(
            brightnessResolver: Theme.maybeBrightnessOf,
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.iOS),
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: AddAccountScreen(
                key: ValueKey('add_account_${locale.languageCode}'),
              ),
            ),
          ),
        );
        await _pumpFor(tester, const Duration(milliseconds: 500));

        final size = tester.view.physicalSize / tester.view.devicePixelRatio;
        final isRtl = locale.languageCode == 'ar';

        // Step 1: Select E-wallet -> Step 2 (selectEWallet)
        final ewalletLabel = isRtl ? 'محفظة إلكترونية' : 'E-wallet';
        await _pumpUntilFound(tester, find.text(ewalletLabel));
        await tester.tap(find.text(ewalletLabel).first);
        await _pumpFor(tester, const Duration(milliseconds: 500));

        // Step 2: Select Vodafone Cash -> Step 3 (details)
        final vfLabel = isRtl ? 'فودافون كاش' : 'Vodafone Cash';
        await _pumpUntilFound(tester, find.text(vfLabel));
        await tester.tap(find.text(vfLabel).first);
        await _pumpFor(tester, const Duration(milliseconds: 500));

        // Step 3 (details): Enter wallet name & opening balance
        await _pumpUntilFound(tester, find.byType(EditableText));
        final fields = find.byType(EditableText);
        await tester.enterText(fields.at(0), 'Simulator VF');
        await _pumpFor(tester, const Duration(milliseconds: 200));
        await tester.enterText(fields.at(1), '2500');
        await _pumpFor(tester, const Duration(milliseconds: 200));

        // Edge-swipe back from Step 3 (details) -> Step 2 (selectEWallet)
        await tester.dragFrom(
          Offset(isRtl ? size.width - 8 : 8, size.height * 0.5),
          Offset(isRtl ? -180 : 180, 0),
        );
        await _pumpFor(tester, const Duration(milliseconds: 500));

        // Must be back on selectEWallet step
        expect(find.text(vfLabel), findsOneWidget);

        // Edge-swipe back from Step 2 (selectEWallet) -> Step 1 (selectType)
        await tester.dragFrom(
          Offset(isRtl ? size.width - 8 : 8, size.height * 0.5),
          Offset(isRtl ? -180 : 180, 0),
        );
        await _pumpFor(tester, const Duration(milliseconds: 500));

        // Must be back on selectType step
        expect(find.text(ewalletLabel), findsOneWidget);

        // Go forward again and confirm both name and balance are preserved
        await tester.tap(find.text(ewalletLabel).first);
        await _pumpFor(tester, const Duration(milliseconds: 500));
        await tester.tap(find.text(vfLabel).first);
        await _pumpFor(tester, const Duration(milliseconds: 500));
        expect(find.text('Simulator VF'), findsOneWidget);
        expect(find.text('2,500'), findsOneWidget);
      }
    },
  );

  testWidgets(
    'iOS Simulator: opening balance & balance adjustment open Edit Transaction from Home & All Transactions, save metadata only, and support delete',
    (tester) async {
      final accounts = [
        const AccountItem(
          id: '1',
          name: 'Main Cash',
          type: 'cash',
          balance: 4000,
          icon: Icons.account_balance_wallet,
          isMain: true,
        ).toJson(),
        const AccountItem(
          id: '2',
          name: 'New Wallet',
          type: 'cash',
          balance: 1000,
          icon: Icons.account_balance_wallet,
        ).toJson(),
      ];
      final txs = <Map<String, dynamic>>[
        {
          'id': 10,
          'accountId': 1,
          'toAccountId': 2,
          'amount': 1000.0,
          'destinationAmount': 1000.0,
          'currency': 'EGP',
          'type': 'Transfer',
          'title': 'Initial Balance',
          'description': '',
          'tags': 'opening_balance,balance_adjustment',
          'transactionDate': DateTime.now().toUtc().toIso8601String(),
        },
        {
          'id': 11,
          'accountId': 1,
          'amount': 300.0,
          'currency': 'EGP',
          'type': 'Withdrawal',
          'title': 'Balance Adjustment',
          'description': '',
          'tags': 'balance_adjustment',
          'transactionDate': DateTime.now().toUtc().toIso8601String(),
        },
      ];
      final metadataCalls = <Map<String, dynamic>>[];
      final deletedIds = <int>[];

      final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final path = options.path.toLowerCase();
            final method = options.method.toUpperCase();
            if (method == 'PUT' && path.contains('adjustment-metadata')) {
              final body = Map<String, dynamic>.from(options.data as Map);
              metadataCalls.add(body);
              final id = path.contains('/10/') ? 10 : 11;
              final idx = txs.indexWhere((t) => t['id'] == id);
              txs[idx] = {
                ...txs[idx],
                'title': body['title'],
                'description': body['description'],
                'transactionDate': body['transactionDate'],
              };
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: txs[idx],
                  statusCode: 200,
                ),
              );
              return;
            }
            if (method == 'DELETE' && path.contains('wallet/transactions/')) {
              final id =
                  int.tryParse(options.queryParameters['id']?.toString() ?? '') ??
                  int.tryParse(path.split('/').last) ??
                  11;
              deletedIds.add(id);
              txs.removeWhere((t) => t['id'] == id);
              handler.resolve(
                Response(requestOptions: options, data: null, statusCode: 204),
              );
              return;
            }
            final Object data;
            if (path.contains(ApiEndpoints.accounts)) {
              data = accounts;
            } else if (path.contains(ApiEndpoints.walletHome)) {
              data = {
                'balance': {
                  'totalBalance': 5000.0,
                  'totalDeposits': 0.0,
                  'totalWithdrawals': 0.0,
                  'baseCurrency': 'EGP',
                  'conversionStatus': 'complete',
                  'unconvertedCurrencies': <String>[],
                },
                'recentTransactions': txs,
                'totalTransactionCount': txs.length,
              };
            } else if (path.contains(ApiEndpoints.walletTransactions)) {
              data = {
                'transactions': txs,
                'totalCount': txs.length,
                'page': 1,
                'pageSize': 20,
                'totalPages': 1,
              };
            } else if (path.contains(ApiEndpoints.budget)) {
              data = {'monthlyBudget': 10000.0, 'currentSpending': 0.0};
            } else if (path.contains('category')) {
              data = <Object>[];
            } else {
              data = <String, Object>{};
            }
            handler.resolve(
              Response(requestOptions: options, data: data, statusCode: 200),
            );
          },
        ),
      );
      ApiService().dioForTesting = dio;

      // 1. Open from Home (Recent Transactions)
      await tester.pumpWidget(
        LiquidGlassWidgets.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          child: ChangeNotifierProvider<HideBalanceService>(
            create: (_) => HideBalanceService(),
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.iOS),
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const Scaffold(body: HomeTab()),
            ),
          ),
        ),
      );
      await _pumpUntilFound(tester, find.text('Initial Balance'));

      expect(find.byIcon(CupertinoIcons.ellipsis), findsWidgets);

      // Tap Initial Balance in Recent Transactions -> opens Edit Transaction
      await tester.ensureVisible(find.text('Initial Balance').first);
      await _pumpFor(tester, const Duration(milliseconds: 200));
      await tester.tap(find.text('Initial Balance').first);
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('adjustment_fixed_notice')),
      );

      expect(
        find.byKey(const ValueKey('adjustment_locked_category')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('adjustment_locked_account')),
        findsOneWidget,
      );
      expect(find.text('New Wallet'), findsWidgets);
      expect(find.text('Source: Main Cash'), findsOneWidget);
      expect(find.byKey(const Key('edit_tx_delete_btn')), findsOneWidget);

      // Edit note/description and save
      await tester.ensureVisible(find.byType(TextField).last);
      await tester.enterText(
        find.byType(TextField).last,
        'Funded Opening',
      );
      await _pumpFor(tester, const Duration(milliseconds: 200));
      await tester.tap(
        find.ancestor(
          of: find.byIcon(CupertinoIcons.check_mark).last,
          matching: find.byType(GlassButton),
        ),
      );
      await _pumpFor(tester, const Duration(milliseconds: 800));
      expect(
        find.byKey(const ValueKey('adjustment_fixed_notice')),
        findsNothing,
      );
      await _pumpUntilFound(tester, find.text('Funded Opening'));

      expect(metadataCalls.length, 1);
      expect(metadataCalls.first['title'], 'Funded Opening');
      expect(metadataCalls.first.containsKey('amount'), isFalse);

      // 2. Open All Transactions from Home ("View all") and edit Balance Adjustment
      await tester.ensureVisible(find.text('Recent Transactions').first);
      await _pumpFor(tester, const Duration(milliseconds: 200));
      await tester.tap(find.text('View all').last);
      await _pumpUntilFound(tester, find.byType(TransactionsPage));
      await _pumpUntilFound(tester, find.text('Balance Adjustment'));

      await tester.ensureVisible(find.text('Balance Adjustment').first);
      await tester.tap(find.text('Balance Adjustment').first);
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('adjustment_fixed_notice')),
      );

      await tester.ensureVisible(find.byType(TextField).last);
      await tester.enterText(
        find.byType(TextField).last,
        'Cash Count Fix',
      );
      await _pumpFor(tester, const Duration(milliseconds: 200));
      await tester.tap(
        find.ancestor(
          of: find.byIcon(CupertinoIcons.check_mark).last,
          matching: find.byType(GlassButton),
        ),
      );
      await _pumpFor(tester, const Duration(milliseconds: 800));
      expect(
        find.byKey(const ValueKey('adjustment_fixed_notice')),
        findsNothing,
      );
      await _pumpUntilFound(tester, find.text('Cash Count Fix'));

      expect(metadataCalls.length, 2);
      expect(metadataCalls.last['title'], 'Cash Count Fix');
    },
  );
}
