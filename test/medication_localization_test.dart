import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/medication/presentation/add_medication_dialog.dart';
import 'package:carepilot/features/medication/presentation/add_observation_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('medication safety boundaries have equivalent DE and EN wording', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    expect(
      german.medicationPlanDisclaimer,
      'CarePilot dokumentiert deinen hinterlegten Plan. Die App verordnet '
      'nichts und empfiehlt keine Dosisänderung oder Nachholung.',
    );
    expect(
      english.medicationPlanDisclaimer,
      contains('does not prescribe anything'),
    );
    expect(
      english.medicationPlanDisclaimer,
      contains('does not recommend changing a dose or making up a missed dose'),
    );
    expect(
      english.missedMedicationSafetyNote,
      contains('Never make up missed doses'),
    );
  });

  test(
    'offline RxNorm identities disclose constituent uncertainty in DE and EN',
    () {
      final german = lookupAppLocalizations(const Locale('de'));
      final english = lookupAppLocalizations(const Locale('en'));

      expect(
        english.rxNormLocalIdentityAlias('abacavir'),
        contains('may be a constituent'),
      );
      expect(english.rxNormLocalIdentityWarning, contains('package label'));
      expect(
        english.rxNormLocalIdentityConfirmation('abacavir'),
        contains('may be a constituent'),
      );
      expect(
        german.rxNormLocalIdentityAlias('abacavir'),
        contains('Bestandteil'),
      );
      expect(german.rxNormLocalIdentityWarning, contains('Packungsangaben'));
      expect(
        german.rxNormLocalIdentityConfirmation('abacavir'),
        contains('Bestandteil'),
      );
    },
  );

  test('label-strength templates disclose their non-prescribing boundary', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    expect(
      english.medicationLabelStrengthTemplates,
      'Label-strength templates',
    );
    expect(
      english.medicationLabelStrengthTemplatesHelp,
      contains('not dosing'),
    );
    expect(
      english.medicationLabelStrengthTemplatesHelp,
      contains('schedule, food, or safety advice'),
    );
    expect(
      german.medicationLabelStrengthTemplates,
      'Vorlagen für Packungsstärken',
    );
    expect(
      german.medicationLabelStrengthTemplatesHelp,
      contains('keine Dosis-, Zeitplan-'),
    );
  });

  test('documented-plan drafts disclose their fresh local safety boundary', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    expect(
      english.startNewPlanFromThisPlanDetail,
      contains('does not change this archived plan'),
    );
    expect(
      english.startNewPlanFromThisPlanDetail,
      contains('not a recommendation'),
    );
    expect(
      english.newPlanFromDocumentedPlanNotice,
      contains('identity trust are not copied'),
    );
    expect(
      english.documentedPlanIngredientConfirmation('magnesium'),
      contains('not a current identity'),
    );
    expect(
      german.startNewPlanFromThisPlanDetail,
      contains('keine Empfehlung'),
    );
    expect(
      german.newPlanFromDocumentedPlanNotice,
      contains('Identitätsvertrauen'),
    );
  });

  testWidgets('medication entry dialog uses English labels', (tester) async {
    await tester.pumpWidget(
      _localizedDialog(const Locale('en'), const AddMedicationDialog()),
    );

    expect(find.text('Add medication'), findsOneWidget);
    expect(find.text('Product/trade name'), findsOneWidget);
    expect(find.text('Active ingredients and doses'), findsOneWidget);
    expect(find.text('Label-strength templates'), findsOneWidget);
    expect(find.text('Food-related intake note'), findsOneWidget);
    expect(find.text('Save locally'), findsOneWidget);
    expect(
      find.textContaining('does not recommend changing a dose'),
      findsOneWidget,
    );
  });

  testWidgets('wellbeing dialog uses German labels and safety note', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localizedDialog(
        const Locale('de'),
        AddObservationDialog(medication: _medication),
      ),
    );

    expect(find.text('Befinden dokumentieren'), findsOneWidget);
    expect(find.text('Beobachtung oder mögliches Symptom'), findsOneWidget);
    expect(find.text('Subjektive Belastung: 2 von 5'), findsOneWidget);
    expect(find.textContaining('beweist keine Ursache'), findsOneWidget);
    expect(find.text('Speichern'), findsOneWidget);
  });
}

Widget _localizedDialog(Locale locale, Widget dialog) {
  return ProviderScope(
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: dialog),
    ),
  );
}

final _medication = Medication(
  id: 'medication',
  name: 'Medication',
  ingredients: [],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime(2026),
);
