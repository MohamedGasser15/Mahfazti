import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/screens/home_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  testWidgets('balance adjustment can select a source account for an increase',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const target = AccountItem(
      id: '2', name: 'New wallet', type: 'cash', balance: 100,
      currency: 'EGP', icon: Icons.account_balance_wallet,
    );
    const source = AccountItem(
      id: '1', name: 'Old wallet', type: 'cash', balance: 500,
      currency: 'EGP', icon: Icons.account_balance_wallet,
    );
    double? savedBalance;
    String? savedSource;

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      theme: ThemeData(platform: TargetPlatform.android),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: Builder(builder: (context) => TextButton(
          onPressed: () => HomeTab.showAdjustBalanceSheet(
            context,
            account: target,
            availableSourceAccounts: const [source],
            onSave: (balance) async { savedBalance = balance; },
            onSaveWithSource: (balance, accountId) async {
              savedBalance = balance;
              savedSource = accountId;
            },
          ),
          child: const Text('Open'),
        )),
      ),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '150');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Source: outside your accounts'));
    await tester.tap(find.text('Source: outside your accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Old wallet'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Update Balance'));
    await tester.tap(find.text('Update Balance'));
    await tester.pumpAndSettle();

    expect(savedBalance, 150);
    expect(savedSource, '1');
    expect(tester.takeException(), isNull);
  });
}
