import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/onboarding/presentation/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows configured regulated and custom scan alarms', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: OnboardingScreen(
            initialProfile: UserProfile(
              id: 'profile',
              goal: 'Wohlbefinden',
              diet: 'Mischkost',
              activityLevel: 'moderat',
              caloriesVisible: false,
              completed: true,
              allergies: ['gluten', 'nuts', 'Histamin', 'histamine'],
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilterChip>(
            find.widgetWithText(FilterChip, 'Glutenhaltiges Getreide'),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<FilterChip>(
            find.widgetWithText(FilterChip, 'Schalenfrüchte/Nüsse'),
          )
          .selected,
      isTrue,
    );
    final customField = tester.widget<TextFormField>(
      find.ancestor(
        of: find.text('Weitere Wörter/Synonyme (optional)'),
        matching: find.byType(TextFormField),
      ),
    );
    expect(customField.controller?.text, 'Histamin, histamine');
  });

  testWidgets(
    'energy calculator dialog scrolls when vertical space is limited',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: OnboardingScreen())),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weitere Personalisierung'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weitere Optionen'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(Switch));
      await tester.pumpAndSettle();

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
