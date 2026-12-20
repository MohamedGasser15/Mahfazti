import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/subscription_service_picker_sheet.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  testWidgets(
    'SubscriptionServicePickerSheet shows popular, expands Browse all, filters, and returns selection',
    (tester) async {
      SubscriptionServiceSelection? picked;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  picked = await SubscriptionServicePickerSheet.show(
                    context,
                    isDarkMode: false,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Add a subscription'), findsOneWidget);
      expect(find.text('POPULAR'), findsOneWidget);
      expect(find.text('Netflix'), findsOneWidget);

      final listScrollable = find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('sub_browse_all_btn')),
        300,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('sub_browse_all_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sub_browse_all_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('sub_browse_all_btn')), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('sub_custom_service_btn')),
        -300,
        scrollable: listScrollable,
      );
      expect(find.byKey(const ValueKey('sub_custom_service_btn')), findsOneWidget);
      expect(find.text('STREAMING'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('AI & DEV'),
        300,
        scrollable: listScrollable,
      );
      expect(find.text('AI & DEV'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Vodafone');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('sub_service_vodafone')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sub_service_vodafone')));
      await tester.pumpAndSettle();

      // Step 2 inside the SAME modal sheet
      expect(find.byKey(const ValueKey('sub_form_amount_field')), findsOneWidget);
      expect(find.text('BILLING CYCLE'), findsOneWidget);
      expect(find.text('Next renewal'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('sub_form_amount_field')),
        '250',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('sub_form_submit_btn')));
      await tester.pumpAndSettle();

      expect(picked?.preset?.id, 'vodafone');
      expect(picked?.title, 'Vodafone');
      expect(picked?.amount, 250);
      expect(picked?.billingCycle, 'monthly');
    },
  );
}
