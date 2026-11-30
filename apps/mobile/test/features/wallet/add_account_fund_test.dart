import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/screens/add_account_screen.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildApp({Locale locale = const Locale('en')}) {
    return MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AddAccountScreen(),
    );
  }

  testWidgets(
    'Money Market Fund requires yield rate (0..100), allows 0, rejects empty/invalid, and never shows invented 20%',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildApp(locale: const Locale('en')));
      await tester.pumpAndSettle();

      // Step 1: Select Property or investment
      await tester.tap(find.text('Property or investment'));
      await tester.pumpAndSettle();

      // Step 2: Select Money Market Fund
      await tester.tap(find.text('Money market fund'));
      await tester.pumpAndSettle();

      // Estimated-yield disclaimer is visible
      expect(
        find.textContaining('does not create income or increase your balance automatically'),
        findsOneWidget,
      );

      // 1. Empty field -> tapping Continue shows error and stays on yield step
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a valid annual yield rate between 0 and 100'),
        findsOneWidget,
      );

      // 2. Negative / >100 / non-numeric -> rejected
      for (final bad in ['-5', '105', 'abc']) {
        await tester.enterText(find.byType(TextField).first, bad);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(
          find.text('Enter a valid annual yield rate between 0 and 100'),
          findsOneWidget,
        );
      }

      // 3. Explicit 0 -> accepted, advances to details, summary shows 0% (never 20%)
      await tester.enterText(find.byType(TextField).first, '0');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(
        find.text('Money Market Fund · Est. 0% a year yield (display only)'),
        findsOneWidget,
      );
      expect(find.textContaining('20%'), findsNothing);
    },
  );

  testWidgets(
    'Car annual estimate step explains estimate does not auto-change recorded value or net worth',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildApp(locale: const Locale('ar')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('أصول واستثمار'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('سيارة'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('نعم، بنسبة تقريبية'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('لا يغيّر قيمة الحساب المسجلة أو صافي الثروة تلقائيًا'),
        findsOneWidget,
      );
    },
  );
}
