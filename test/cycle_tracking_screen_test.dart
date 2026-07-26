import 'package:carepilot/features/cycle/presentation/cycle_tracking_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('selecting a symptom captures an adjustable intensity', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: CycleEntryDialog()),
        ),
      ),
    );

    expect(find.text('Overall symptom intensity'), findsNothing);

    await tester.tap(find.text('Cramps'));
    await tester.pumpAndSettle();

    expect(find.text('Overall symptom intensity'), findsOneWidget);
    expect(find.text('3 · Moderate'), findsOneWidget);

    final intensityDropdown = find.byType(DropdownButtonFormField<int>);
    await tester.ensureVisible(intensityDropdown);
    await tester.tap(intensityDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 · Very strong').last);
    await tester.pumpAndSettle();

    expect(find.text('5 · Very strong'), findsOneWidget);

    await tester.ensureVisible(find.text('Cramps'));
    await tester.tap(find.text('Cramps'));
    await tester.pumpAndSettle();

    expect(find.text('Overall symptom intensity'), findsNothing);
  });
}
