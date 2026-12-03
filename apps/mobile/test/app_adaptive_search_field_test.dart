import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/widgets/app_adaptive_search_field.dart';

void main() {
  testWidgets('iOS uses the requested Cupertino surface in both themes', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          darkTheme: ThemeData(
            platform: TargetPlatform.iOS,
            brightness: Brightness.dark,
          ),
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          home: Scaffold(
            body: AppAdaptiveSearchField(
              controller: controller,
              placeholder: 'Search',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final field = tester.widget<CupertinoTextField>(
        find.byType(CupertinoTextField),
      );
      final decoration = field.decoration!;
      expect(
        decoration.color,
        brightness == Brightness.dark ? const Color(0xFF1C1C1E) : Colors.white,
      );
      expect(decoration.borderRadius, BorderRadius.circular(14));
      expect(field.clearButtonMode, OverlayVisibilityMode.editing);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.placeholderStyle!.fontSize, 14);
    }
  });

  testWidgets('Android clear button updates filtering and keeps focus', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    final changes = <String>[];
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: AppAdaptiveSearchField(
            controller: controller,
            focusNode: focusNode,
            placeholder: 'Search',
            onChanged: changes.add,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'BTC');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();

    expect(controller.text, isEmpty);
    expect(changes, ['BTC', '']);
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('iOS field follows RTL direction', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: AppAdaptiveSearchField(
              controller: controller,
              placeholder: 'بحث',
            ),
          ),
        ),
      ),
    );

    final icon = find.byIcon(CupertinoIcons.search);
    final field = find.byType(CupertinoTextField);
    expect(icon, findsOneWidget);
    expect(tester.getCenter(icon).dx, greaterThan(tester.getCenter(field).dx));
  });
}
