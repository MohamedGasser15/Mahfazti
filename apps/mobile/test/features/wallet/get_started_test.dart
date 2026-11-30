import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/l10n/app_localizations_ar.dart';
import 'package:my_wallet/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Get Started card visibility', () {
    test('new user sees record_transaction and set_budget only, in order', () {
      final cards = resolveVisibleGetStartedCardIds(
        hasAnyTransaction: false,
        hasMonthlyBudget: false,
        hasExploredInsights: false,
        dismissedCardIds: const {},
      );

      expect(cards, [
        GetStartedCardId.recordTransaction,
        GetStartedCardId.setBudget,
      ]);
    });

    test(
      'user with transactions and no budget sees set_budget and explore_insights',
      () {
        final cards = resolveVisibleGetStartedCardIds(
          hasAnyTransaction: true,
          hasMonthlyBudget: false,
          hasExploredInsights: false,
          dismissedCardIds: const {},
        );

        expect(cards, [
          GetStartedCardId.setBudget,
          GetStartedCardId.exploreInsights,
        ]);
      },
    );

    test('user who completed all steps sees no cards', () {
      final cards = resolveVisibleGetStartedCardIds(
        hasAnyTransaction: true,
        hasMonthlyBudget: true,
        hasExploredInsights: true,
        dismissedCardIds: const {},
      );

      expect(cards, isEmpty);
    });

    test('dismissed cards stay hidden', () {
      final cards = resolveVisibleGetStartedCardIds(
        hasAnyTransaction: false,
        hasMonthlyBudget: false,
        hasExploredInsights: false,
        dismissedCardIds: {GetStartedCardId.recordTransaction},
      );

      expect(cards, [GetStartedCardId.setBudget]);
    });

    test('dismissing all visible cards results in empty list', () {
      final cards = resolveVisibleGetStartedCardIds(
        hasAnyTransaction: false,
        hasMonthlyBudget: false,
        hasExploredInsights: false,
        dismissedCardIds: {
          GetStartedCardId.recordTransaction,
          GetStartedCardId.setBudget,
        },
      );

      expect(cards, isEmpty);
    });
  });

  group('Get Started local persistence', () {
    test(
      'persists dismissed cards and insights explored across reloads',
      () async {
        const secureChannel = MethodChannel(
          'plugins.it_nomads.com/flutter_secure_storage',
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(secureChannel, (call) async => null);
        SharedPreferences.setMockInitialValues({});
        await SharedPrefs.init();

        expect(SharedPrefs.getDismissedGetStartedCards(), isEmpty);
        expect(SharedPrefs.getStartedInsightsExplored, isFalse);

        await SharedPrefs.setDismissedGetStartedCards({
          GetStartedCardId.recordTransaction,
          GetStartedCardId.setBudget,
        });
        await SharedPrefs.setGetStartedInsightsExplored(true);

        // Re-initialize SharedPrefs to simulate app restart with persisted values
        await SharedPrefs.init();

        expect(SharedPrefs.getDismissedGetStartedCards(), {
          GetStartedCardId.recordTransaction,
          GetStartedCardId.setBudget,
        });
        expect(SharedPrefs.getStartedInsightsExplored, isTrue);
      },
    );
  });

  group('Get Started copy', () {
    test('English and Arabic strings are concise and non-empty', () {
      final en = AppLocalizationsEn();
      final ar = AppLocalizationsAr();

      for (final text in [
        en.getStartedRecordTxTitle,
        en.getStartedRecordTxSubtitle,
        en.getStartedRecordTxAction,
        en.setMonthlyBudgetPromptTitle,
        en.setMonthlyBudgetPromptSubtitle,
        en.setBudget,
        en.getStartedExploreInsightsTitle,
        en.getStartedExploreInsightsSubtitle,
        en.getStartedExploreInsightsAction,
        ar.getStartedRecordTxTitle,
        ar.getStartedRecordTxSubtitle,
        ar.getStartedRecordTxAction,
        ar.setMonthlyBudgetPromptTitle,
        ar.setMonthlyBudgetPromptSubtitle,
        ar.setBudget,
        ar.getStartedExploreInsightsTitle,
        ar.getStartedExploreInsightsSubtitle,
        ar.getStartedExploreInsightsAction,
      ]) {
        expect(text.trim(), isNotEmpty);
      }
    });
  });
}
