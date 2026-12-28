import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_chat_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_history_drawer.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AskHistoryStore.clearInMemory();
  });

  testWidgets('search is hidden when there are no conversations', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AskHistoryDrawer(isAr: false),
      ),
    );
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.text('No saved conversations yet.'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoSearchTextField), findsNothing);
    expect(find.byTooltip('New chat'), findsNothing);
    expect(find.text('New chat'), findsOneWidget);
  });

  testWidgets('composer moves down when history opens and returns on close', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AskChatScreen(embedded: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final input = find.byKey(const Key('ask_chat_input'), skipOffstage: false);
    final initialY = tester.getTopLeft(input).dy;
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(input).dy, greaterThan(initialY + 40));
    await tester.tapAt(const Offset(790, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(input).dy, closeTo(initialY, 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('drawer opens saved conversation and offers a new chat', (
    tester,
  ) async {
    AskHistoryStore.save('Coffee', const [
      AskMessage(text: 'Coffee 50', isUser: true),
    ]);
    Object? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  result = await Navigator.of(context).push<Object>(
                    MaterialPageRoute(
                      builder: (_) => const AskHistoryDrawer(isAr: false),
                    ),
                  ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('New chat'), findsOneWidget);
    expect(find.text('Coffee 50'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'tea');
    await tester.pump();
    expect(find.text('Coffee'), findsNothing);
    expect(find.byType(CupertinoSearchTextField), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'coffee');
    await tester.pump();
    expect(find.text('Coffee'), findsOneWidget);
    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();
    expect((result as AskConversation).title, 'Coffee');
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    expect(result, AskHistoryAction.newChat);
  });
}
