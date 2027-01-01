import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/features/wallet/presentation/screens/ask_chat_screen.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/mahfouz_3d_painter.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/mahfouz_mascot.dart';
import 'package:my_wallet/l10n/app_localizations.dart';

void main() {
  setUp(() => AskHistoryStore.items.clear());

  group('resolveMahfouzMood priorities', () {
    test('defaults to idle when nothing is active', () {
      expect(
        resolveMahfouzMood(
          isFocusedOrKeyboardOpen: false,
          isActivelyTyping: false,
          isThinking: false,
          isReplying: false,
        ),
        MahfouzMood.idle,
      );
    });

    test('distinguishes attentive (focused) from actively typing', () {
      expect(
        resolveMahfouzMood(
          isFocusedOrKeyboardOpen: true,
          isActivelyTyping: false,
          isThinking: false,
          isReplying: false,
        ),
        MahfouzMood.attentive,
      );
      expect(
        resolveMahfouzMood(
          isFocusedOrKeyboardOpen: true,
          isActivelyTyping: true,
          isThinking: false,
          isReplying: false,
        ),
        MahfouzMood.typing,
      );
    });

    test('thinking and replying override typing and greeting', () {
      expect(
        resolveMahfouzMood(
          isFocusedOrKeyboardOpen: true,
          isActivelyTyping: true,
          isThinking: false,
          isReplying: true,
          transientMood: MahfouzMood.greeting,
        ),
        MahfouzMood.replying,
      );
      expect(
        resolveMahfouzMood(
          isFocusedOrKeyboardOpen: true,
          isActivelyTyping: true,
          isThinking: true,
          isReplying: true,
          transientMood: MahfouzMood.success,
        ),
        MahfouzMood.thinking,
      );
    });

    test('error has the highest priority', () {
      expect(
        resolveMahfouzMood(
          isFocusedOrKeyboardOpen: true,
          isActivelyTyping: true,
          isThinking: true,
          isReplying: true,
          transientMood: MahfouzMood.error,
        ),
        MahfouzMood.error,
      );
    });
  });

  group('MahfouzMascot 3D renderer widget', () {
    testWidgets('renders all moods in light/dark and RTL/LTR with CustomPaint',
        (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final locale in [const Locale('ar'), const Locale('en')]) {
          for (final mood in MahfouzMood.values) {
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData(brightness: brightness),
                locale: locale,
                home: Scaffold(
                  body: Center(
                    child: MahfouzMascot(
                      mood: mood,
                      size: 84,
                      isRtl: locale.languageCode == 'ar',
                    ),
                  ),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 120));
            expect(find.byType(MahfouzMascot), findsOneWidget);
            expect(
              find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is Mahfouz3DPainter,
              ),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          }
        }
      }
    });

    testWidgets('tap triggers playful spring jump and fires onTap callback',
        (tester) async {
      var tapped = 0;
      final key = GlobalKey<MahfouzMascotState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MahfouzMascot(
                key: key,
                mood: MahfouzMood.idle,
                size: 84,
                onTap: () => tapped++,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(MahfouzMascot));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tapped, 1);

      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is Mahfouz3DPainter,
        ),
      );
      final frame = (paint.painter! as Mahfouz3DPainter).frame;
      expect(frame.jumpHeight, greaterThan(0));
    });

    testWidgets('pointer drag updates eye gaze smoothly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MahfouzMascot(mood: MahfouzMood.idle, size: 100),
            ),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(MahfouzMascot));
      final gesture = await tester.startGesture(center);
      await gesture.moveTo(center + const Offset(45, 20));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is Mahfouz3DPainter,
        ),
      );
      final frame = (paint.painter! as Mahfouz3DPainter).frame;
      expect(frame.gazeX, greaterThan(0));
      expect(frame.gazeY, greaterThan(0));
      await gesture.up();
    });

    testWidgets('respects reduce motion with static pose', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: MahfouzMascot(mood: MahfouzMood.success, size: 84),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is Mahfouz3DPainter,
        ),
      );
      final frame = (paint.painter! as Mahfouz3DPainter).frame;
      expect(frame.expression, MahfouzFaceExpression.happy);
      expect(frame.jumpHeight, 0);
      expect(frame.leftArmAngle, lessThan(1.0));
    });
  });

  group('AskChatScreen mascot integration', () {
    testWidgets('tracks greeting -> idle -> attentive -> typing -> idle',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('ar'),
          home: AskChatScreen(firstName: 'أحمد'),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<MahfouzMascot>(find.byType(MahfouzMascot)).mood,
        MahfouzMood.greeting,
      );

      await tester.pump(const Duration(milliseconds: 1900));
      expect(
        tester.widget<MahfouzMascot>(find.byType(MahfouzMascot)).mood,
        MahfouzMood.idle,
      );

      final textField = find.byType(TextField);
      await tester.tap(textField);
      await tester.pump();
      expect(
        tester.widget<MahfouzMascot>(find.byType(MahfouzMascot)).mood,
        MahfouzMood.attentive,
      );

      await tester.enterText(textField, 'صرفت كام');
      await tester.pump();
      expect(
        tester.widget<MahfouzMascot>(find.byType(MahfouzMascot)).mood,
        MahfouzMood.typing,
      );

      await tester.pump(const Duration(milliseconds: 1300));
      expect(
        tester.widget<MahfouzMascot>(find.byType(MahfouzMascot)).mood,
        MahfouzMood.attentive,
      );

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(
        tester.widget<MahfouzMascot>(find.byType(MahfouzMascot)).mood,
        MahfouzMood.idle,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
