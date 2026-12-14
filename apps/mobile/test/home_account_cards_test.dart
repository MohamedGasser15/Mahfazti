import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/hide_balance_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const longName = 'حساب التوفير الاستثماري طويل الاسم جداً بالبنك الأهلي';
  const accounts = <AccountItem>[
    AccountItem(
      id: '101',
      name: longName,
      type: 'cash',
      balance: 5000,
      icon: Icons.account_balance_wallet,
      isMain: true,
    ),
    AccountItem(
      id: '102',
      name: 'Second account',
      type: 'bank',
      balance: 2500,
      icon: Icons.account_balance,
    ),
  ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (_) async => null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugin.csdcorp.com/speech_to_text'),
          (_) async => false,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => <String>['wifi'],
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer();

    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final path = options.path.toLowerCase();
          final Object data;
          if (path == 'api/accounts') {
            data = accounts.map((account) => account.toJson()).toList();
          } else if (path.contains('category')) {
            data = <Object>[];
          } else {
            data = <String, Object>{
              'balance': {
                'totalBalance': 7500.0,
                'totalDeposits': 0.0,
                'totalWithdrawals': 0.0,
              },
              'recentTransactions': <Object>[],
              'totalTransactionCount': 0,
            };
          }
          handler.resolve(
            Response(requestOptions: options, data: data, statusCode: 200),
          );
        },
      ),
    );
    ApiService().dioForTesting = dio;
  });

  tearDown(() => ApiService().resetTestingDio());

  for (final locale in const [Locale('ar'), Locale('en')]) {
    testWidgets(
      'Home keeps compact account cards at a fixed size in ${locale.languageCode}',
      (tester) async {
      tester.view.physicalSize = const Size(520, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => HideBalanceService()),
            ],
            child: MaterialApp(
              locale: locale,
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const Scaffold(body: HomeTab()),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();

        final name = find.text(longName);
        expect(name, findsOneWidget);
        final card = find
            .ancestor(of: name, matching: find.byType(AnimatedContainer))
            .first;
        expect(tester.getSize(card), const Size(156, 84));
        final secondCard = find
            .ancestor(
              of: find.text('Second account'),
              matching: find.byType(AnimatedContainer),
            )
            .first;
        expect(tester.getSize(secondCard), const Size(156, 84));
        final carousel = find
            .ancestor(of: name, matching: find.byType(ListView))
            .first;
        expect(tester.getSize(carousel).height, 104);
        expect(tester.widget<Text>(name).maxLines, 2);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 3));
      },
    );
  }
}
