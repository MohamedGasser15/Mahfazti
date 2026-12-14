import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/budgets_tab.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:neo_cupertino/neo_cupertino.dart';

class _BudgetRepository extends WalletRepository {
  @override
  Future<BudgetDto> getBudget({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    return BudgetDto.defaultSeed(month: month, year: year);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('iOS budget amount opens in the native Neo Cupertino alert', (
    tester,
  ) async {
    await SharedPrefs.init();
    await LiquidGlassWidgets.initialize();
    final trigger = ValueNotifier<int>(0);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: BudgetsTab(
            repository: _BudgetRepository(),
            openMonthlyBudgetTrigger: trigger,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    trigger.value++;
    for (var attempt = 0; attempt < 20; attempt++) {
      await tester.pump(const Duration(milliseconds: 150));
      if (find.byType(NeoNativeAlert).evaluate().isNotEmpty) break;
    }

    final alert = find.byType(NeoNativeAlert);
    expect(alert, findsOneWidget);
    final widget = tester.widget<NeoNativeAlert>(alert);
    expect(widget.input, isNotNull);
    expect(widget.input!.keyboardType, TextInputType.number);
    expect(
      widget.actions.map((action) => action.title),
      containsAll(['Cancel', 'Save']),
    );
    expect(
      widget.actions.firstWhere((action) => action.title == 'Save').role,
      DialogActionRole.standard,
    );
    expect(find.byType(GlassModalSheet), findsNothing);
  });
}
