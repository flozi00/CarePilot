import 'package:carepilot/features/onboarding/presentation/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'energy calculator dialog scrolls when vertical space is limited',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: OnboardingScreen())),
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), '170');
      await tester.enterText(find.byType(TextFormField).at(1), '70');

      final calculator = find.widgetWithText(
        TextButton,
        'Energiebedarf grob berechnen',
      );
      await tester.ensureVisible(calculator);
      await tester.tap(calculator);
      await tester.pumpAndSettle();

      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable,
        isTrue,
      );
    },
  );
}
