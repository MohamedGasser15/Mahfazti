import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/widgets/app_adaptive_text_field.dart';

void main() {
  testWidgets('iOS form field keeps validation and numeric input formatting', (
    tester,
  ) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: Form(
            key: formKey,
            child: AppAdaptiveTextField(
              controller: controller,
              isFormField: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Amount'),
              validator: (value) => value == null || value.isEmpty
                  ? 'Required'
                  : null,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CupertinoTextField), findsOneWidget);
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField), '12a3');
    await tester.pump();
    expect(controller.text, '123');
    expect(formKey.currentState!.validate(), isTrue);
  });

  testWidgets('Android keeps Material field and its decoration', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: AppAdaptiveTextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Name'),
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Wallet');
    expect(controller.text, 'Wallet');
  });
}
