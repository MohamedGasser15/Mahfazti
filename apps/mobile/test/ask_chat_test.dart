import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_chat_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_history_screen.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_tab.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';

void main() {
  setUp(() => AskHistoryStore.items.clear());

  testWidgets('empty state shows identity block', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskChatScreen(firstName: 'Mohamed'),
    ));
    await tester.pump();

    expect(find.text('Mahfazti AI'), findsWidgets);
    expect(find.textContaining('Hey Mohamed'), findsOneWidget);
    expect(
      find.textContaining('I know your transactions'),
      findsOneWidget,
    );
  });

  testWidgets('ask chat screen displays user and assistant messages properly',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskChatScreen(
        initialMessages: const [
          AskMessage(text: 'How much did I spend?', isUser: true),
          AskMessage(text: 'You spent 1,200 EGP this week.', isUser: false),
        ],
      ),
    ));
    await tester.pump();

    expect(find.text('How much did I spend?'), findsOneWidget);
    expect(find.text('You spent 1,200 EGP this week.'), findsOneWidget);
  });

  testWidgets('AskTab renders greeting and suggestion pills', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskTab(),
    ));
    await tester.pump();

    expect(find.textContaining('Mahfazti'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('assistant can be renamed from Ask and the name is saved',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
    await SharedPrefs.init();

    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskTab(),
    ));
    await tester.tap(find.byKey(const Key('ask_rename_assistant_button')));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Name your assistant'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).last).focusNode!.hasFocus,
        isTrue);

    await tester.enterText(find.byType(TextField).last, 'Milo');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.getBottomLeft(find.text('Save')).dy, lessThan(564));
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 350));

    expect(SharedPrefs.assistantName, 'Milo');
    expect(find.textContaining("I'm Milo"), findsOneWidget);

    tester.view.resetViewInsets();
    await tester.tap(find.byKey(const Key('ask_rename_assistant_button')));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField).last, 'Another name');
    await tester.tap(find.byKey(const Key('ask_name_sheet_close')));
    await tester.pump(const Duration(milliseconds: 350));
    expect(SharedPrefs.assistantName, 'Milo');
  });

  testWidgets('history page shows beautiful empty state when no conversations',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskHistoryScreen(isAr: false),
    ));
    await tester.pump();

    expect(find.text('History'), findsOneWidget);
    expect(find.text('No saved conversations yet.'), findsOneWidget);
    expect(find.textContaining('Any conversation you start'), findsOneWidget);
  });

  testWidgets('history page groups today and earlier', (tester) async {
    AskHistoryStore.save('Hi', [
      const AskMessage(text: 'Hi', isUser: true),
      const AskMessage(text: 'Not sure what you mean…', isUser: false),
    ]);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskHistoryScreen(isAr: false),
    ));
    await tester.pump();

    expect(find.text('History'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('2 messages'), findsOneWidget);
    expect(find.text('Hold a conversation to delete it.'), findsOneWidget);
    expect(find.text('Hi'), findsWidgets);
  });

  testWidgets('long press deletes a conversation', (tester) async {
    AskHistoryStore.save('Bob', [
      const AskMessage(text: 'Bob', isUser: true),
    ]);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskHistoryScreen(isAr: false),
    ));
    await tester.pump();

    await tester.longPress(find.text('Bob').first);
    await tester.pump();

    expect(AskHistoryStore.items, isEmpty);
  });

  testWidgets('ask chat screen renders markdown bold without literal stars',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AskChatScreen(
        initialMessages: const [
          AskMessage(text: 'الرصيد: **1000 جنيه**', isUser: false),
        ],
      ),
    ));
    await tester.pump();

    // Literal double stars should not be displayed as raw text
    expect(find.text('الرصيد: **1000 جنيه**'), findsNothing);
    // Rich text containing the cleaned text is present
    expect(find.byType(RichText), findsWidgets);
  });

  testWidgets('re-entering chat screen restores the active conversation',
      (tester) async {
    // Simulate user having an existing active conversation saved in AskHistoryStore
    AskHistoryStore.save('لخص الشهر ده', [
      const AskMessage(text: 'لخص الشهر ده', isUser: true),
      const AskMessage(text: 'أنت صرفت 5000 جنيه الشهر ده.', isUser: false),
    ]);

    // Re-enter chat screen without arguments
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale('ar'),
      home: AskChatScreen(),
    ));
    await tester.pump();

    // Verify messages from previous chat are preserved and displayed
    expect(find.text('لخص الشهر ده'), findsOneWidget);
    expect(find.text('أنت صرفت 5000 جنيه الشهر ده.'), findsOneWidget);
    // Verify Arabic follow-up section header
    expect(find.text('جرّب تسأل كمان:'), findsOneWidget);
    // Dynamic follow-ups tailored to month summary
    expect(find.text('إيه أكتر تصنيف صرفت فيه؟'), findsOneWidget);
    // Verify that "لخص الشهر ده" is NOT suggested again since user already asked it
    expect(find.widgetWithText(GestureDetector, 'لخّص الشهر ده'), findsNothing);
  });
}
