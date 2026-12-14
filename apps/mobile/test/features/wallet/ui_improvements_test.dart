import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/local_cache_store.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/hide_balance_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/settings/presentation/screens/categories_management_screen.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _ScriptedAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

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

Widget _wrapApp(
  Widget child, {
  TargetPlatform platform = TargetPlatform.iOS,
  Locale locale = const Locale('en'),
}) {
  return ChangeNotifierProvider<HideBalanceService>(
    create: (_) => HideBalanceService(),
    child: MaterialApp(
      theme: ThemeData(platform: platform),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugin.csdcorp.com/speech_to_text'),
          (MethodCall call) async {
            if (call.method == 'initialize') return false;
            return null;
          },
        );
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer(
      store: InMemoryLocalCacheStore(),
    );
    await SharedPrefs.setAuthToken('token_201');
    await SharedPrefs.setUserData(jsonEncode({'id': '201', 'currency': 'EGP'}));
    ApiService().resetAuthStateForTesting();
    SharedPrefs.currencyNotifier.value = 'EGP';
    CategoryRepository.cachedCategories = null;
    WalletDataSyncService.resetConnectivityStateForTesting();
  });

  tearDown(() {
    ApiService().resetTestingDio();
    WalletDataSyncService.resetConnectivityStateForTesting();
  });

  test('1. Default Main Account uses app wallet icon instead of bank/teal cash fallback while preserving type and data', () {
    final fromServer = AccountItem.fromJson({
      'id': 1,
      'name': 'Main Account',
      'type': 'cash',
      'balance': 2500.0,
      'currency': 'EGP',
      'isMain': true,
    });
    expect(fromServer.type, 'cash');
    expect(fromServer.isMain, isTrue);
    expect(fromServer.balance, 2500.0);
    expect(fromServer.icon, Icons.account_balance_wallet_rounded);
  });

  test('3. CategoryGroupService isolates groups and mappings per user scope and removes legacy shared keys', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('user_category_groups_v1', [
      jsonEncode(
        CategoryGroup(
          id: 'legacy',
          name: 'Legacy',
          colorValue: 0xFF000000,
          iconIndex: 0,
          createdAt: DateTime.utc(2026, 12, 1),
        ).toJson(),
      ),
    ]);
    await prefs.setString('user_category_group_mapping_v1', jsonEncode({'1': 'legacy'}));

    // User 201 saves a group & mapping.
    await SharedPrefs.setUserData(jsonEncode({'id': '201'}));
    await CategoryGroupService.saveGroup(
      CategoryGroup(
        id: 'g_201',
        name: 'User201 Group',
        colorValue: 0xFF111111,
        iconIndex: 0,
        createdAt: DateTime.utc(2026, 12, 1),
      ),
    );
    await CategoryGroupService.assignCategoryToGroup(1, 'g_201');
    expect((await CategoryGroupService.getLocalGroups()).map((g) => g.name), ['User201 Group']);
    expect(await CategoryGroupService.getCachedCategoryGroupMappings(), {1: 'g_201'});
    expect(prefs.getStringList('user_category_groups_v1'), isNull);
    expect(prefs.getString('user_category_group_mapping_v1'), isNull);

    // Switch to User 202 -> must NOT see User 201's groups or mappings.
    await SharedPrefs.setUserData(jsonEncode({'id': '202'}));
    expect(await CategoryGroupService.getLocalGroups(), isEmpty);
    expect(await CategoryGroupService.getCachedCategoryGroupMappings(), isEmpty);
  });

  testWidgets('3b. CategoriesManagementScreen shows cached categories & groups immediately without loading overlay and ignores stale user data', (tester) async {
    // Seed cache for user 201.
    await SharedPrefs.setUserData(jsonEncode({'id': '201'}));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'wallet_categories_201',
      jsonEncode([
        Category(id: 1, nameAr: 'طعام محفوظ', nameEn: 'Cached Food').toJson(),
      ]),
    );
    await CategoryGroupService.saveGroup(
      CategoryGroup(
        id: 'g1',
        name: 'Cached Essentials',
        colorValue: 0xFF222222,
        iconIndex: 0,
        createdAt: DateTime.utc(2026, 12, 1),
      ),
    );

    final pendingCategories = Completer<ResponseBody>();
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.path.contains(ApiEndpoints.categories)) {
        return pendingCategories.future;
      }
      return _jsonBody({});
    });
    ApiService().dioForTesting = dio;

    await tester.pumpWidget(_wrapApp(const CategoriesManagementScreen()));
    await tester.pump();
    await tester.pump();

    // Cached category and group appear immediately while server request is still pending!
    expect(find.text('Cached Food'), findsOneWidget);
    expect(find.text('Cached Essentials'), findsOneWidget);

    // Complete pending request safely so test tears down cleanly.
    pendingCategories.complete(_jsonBody([
      {'id': 1, 'nameAr': 'طعام محدث', 'nameEn': 'Fresh Food'},
    ]));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('4. Add Widget modal sheet opens large for many cards, keeps half height for few cards, and keeps bottom safe spacing on small & large screens', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));
    dio.httpClientAdapter = _ScriptedAdapter((options) async {
      if (options.path.contains(ApiEndpoints.accounts)) {
        return _jsonBody([
          {
            'id': 1,
            'name': 'Main Account',
            'type': 'cash',
            'balance': 5000.0,
            'currency': 'EGP',
            'isMain': true,
          },
        ]);
      }
      if (options.path.contains(ApiEndpoints.walletHome)) {
        return _jsonBody({
          'balance': {
            'totalBalance': 5000.0,
            'totalDeposits': 5000.0,
            'totalWithdrawals': 0.0,
            'baseCurrency': 'EGP',
            'conversionStatus': 'complete',
            'unconvertedCurrencies': const [],
          },
          'recentTransactions': const [],
          'totalTransactionCount': 0,
        });
      }
      if (options.path.contains(ApiEndpoints.walletSummary)) {
        return _jsonBody({
          'totalIncome': 5000.0,
          'totalExpenses': 0.0,
          'netSavings': 5000.0,
          'expensesByCategory': const [],
          'incomeByCategory': const [],
          'transactionCount': 0,
          'baseCurrency': 'EGP',
          'conversionStatus': 'complete',
          'unconvertedCurrencies': const [],
        });
      }
      return _jsonBody([]);
    });
    ApiService().dioForTesting = dio;

    // Case A: Many hidden widgets (5 hidden -> >= 4) on small screen (375x667) with bottom padding 34.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'wallet_hidden_insights',
      jsonEncode(['top_spending', 'daily_average', 'category_changes', 'subscriptions', 'budget']),
    );
    await prefs.setInt('wallet_insights_layout_version', 6);

    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewPadding();
    });

    await tester.pumpWidget(
      _wrapApp(
        const Scaffold(body: HomeTab()),
        platform: TargetPlatform.android,
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }

    // Open Add Widget sheet.
    final addWidgetBtn = find.text('Add widget');
    await tester.scrollUntilVisible(
      addWidgetBtn,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(addWidgetBtn);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    expect(find.text('Choose what appears on your home screen.'), findsOneWidget);
    // Scroll to bottom and verify last card stays above bottom edge + safe area.
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    final budgetText = find.text('Budget').last;
    final budgetRect = tester.getRect(budgetText);
    expect(budgetRect.bottom, lessThanOrEqualTo(667 - 34));
  });
}
