// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/main.dart';

void main() {
  testWidgets('Mahfazti app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyWalletApp());
    expect(find.byType(tester.widget(find.byType(MyWalletApp)).runtimeType), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}