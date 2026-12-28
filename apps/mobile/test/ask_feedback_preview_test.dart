import 'package:flutter/material.dart';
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

  testWidgets('feedback preview supports reasons, skip, and switching vote', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: AskChatScreen(
          initialMessages: [
            AskMessage(text: 'What did I spend?', isUser: true),
            AskMessage(text: 'You spent 50.', isUser: false),
          ],
        ),
      ),
    );
    await tester.pump();
    final dislike = find.byKey(const Key('chat_feedback_dislike'));
    await tester.ensureVisible(dislike);
    await tester.pump();
    await tester.tap(dislike);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Thanks'), findsOneWidget);
    expect(find.text('What went wrong?'), findsOneWidget);
    expect(find.text('Wrong numbers'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.text('Wrong numbers'));
    await tester.pump();
    await tester.tap(find.text('Wrong numbers'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('What went wrong?'), findsNothing);
    await tester.ensureVisible(dislike);
    await tester.pump();
    await tester.tap(dislike);
    await tester.pump();
    await tester.tap(dislike);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.byKey(const Key('chat_feedback_skip')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat_feedback_skip')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('What went wrong?'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('chat_feedback_like')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat_feedback_like')));
    await tester.pump();
    expect(find.text('Thanks'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
