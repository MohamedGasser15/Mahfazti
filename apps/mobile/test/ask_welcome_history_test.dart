import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_chat_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AskHistoryStore.clearInMemory();
  });

  test('local cache keeps the welcome marker and reads older messages', () {
    const greeting = AskMessage(
      text: 'Welcome',
      isUser: false,
      isWelcome: true,
    );
    expect(AskMessage.fromJson(greeting.toJson()).isWelcome, isTrue);
    expect(
      AskMessage.fromJson({'text': 'old', 'isUser': false}).isWelcome,
      isFalse,
    );
  });

  testWidgets(
    'welcome stays in the conversation and history after continuing',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: AskChatScreen(firstName: 'Mohamed'),
        ),
      );
      await tester.pump();
      final input = find.byKey(const Key('ask_chat_input'));
      await tester.enterText(input, 'Coffee');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(
        find.textContaining('your money assistant', findRichText: true),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      final saved = AskHistoryStore.items.first;
      expect(saved.title, 'Coffee');
      expect(saved.messages.first.isWelcome, isTrue);
      expect(saved.messages.first.text, contains('your money assistant'));
      expect(saved.messages[1].text, 'Coffee');
      expect(saved.messages[1].isUser, isTrue);
      await tester.enterText(input, 'How much?');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      final continued = AskHistoryStore.items.first;
      expect(continued.id, saved.id);
      expect(
        continued.messages.where((message) => message.isWelcome),
        hasLength(1),
      );
      expect(
        continued.messages.where((message) => message.text == 'How much?'),
        hasLength(1),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
