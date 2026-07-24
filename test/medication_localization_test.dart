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

  test('RxNorm consent discloses the full lookup field in DE and EN', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    for (final text in [
      english.rxNormConsentDetail,
      english.settingsRxNormLookupSubtitle,
    ]) {
      expect(text, contains('complete text'));
      expect(text, contains('health or personal notes'));
      expect(text, contains('network metadata'));
    }
    expect(
      english.settingsPrivacyOptionalTransfers,
      contains('complete text entered in its separate lookup field'),
    );
    expect(german.rxNormConsentDetail, contains('vollständigen Text'));
    expect(german.settingsRxNormLookupSubtitle, contains('vollständige Text'));
    for (final text in [
      german.rxNormConsentDetail,
      german.settingsRxNormLookupSubtitle,
    ]) {
      expect(text, contains('Gesundheits- oder persönlichen Notizen'));
      expect(text, contains('Netzwerkmetadaten'));
    }
    expect(
      german.settingsPrivacyOptionalTransfers,
      contains('vollständigen Text aus seinem separaten Suchfeld'),
    );
    expect(
      english.settingsPrivacyOptionalTransfers,
      contains('when local meal search has no result'),
    );
    expect(
      english.settingsOpenFoodFactsTextSearchSubtitle,
      contains('When local meal search has no result'),
    );
    expect(
      german.settingsPrivacyOptionalTransfers,
      contains('wenn die lokale Mahlzeitensuche keinen Treffer findet'),
    );
    expect(
      german.settingsOpenFoodFactsTextSearchSubtitle,
      contains('Wenn die lokale Mahlzeitensuche keinen Treffer findet'),
    );
  });

  test('medication quick add remains concise and non-prescribing', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    expect(english.medicationQuickAdd, 'Quick add');
    expect(english.medicationQuickAddHelp, contains('not dosing'));
    expect(english.medicationQuickAddHelp, contains('schedule advice'));
    expect(german.medicationQuickAdd, 'Schnell hinzufügen');
    expect(german.medicationQuickAddHelp, contains('keine Dosis-'));
    expect(english.medicationDetailsOptional, 'Plan details (optional)');
    expect(german.medicationDetailsOptional, 'Plandetails (optional)');
  });

  test(
    'low-supply reminder copy remains local, generic, and non-prescribing',
    () {
      final german = lookupAppLocalizations(const Locale('de'));
      final english = lookupAppLocalizations(const Locale('en'));

      expect(
        english.medicationSupplyReminderDetail,
        contains('Optional and local'),
      );
      expect(
        english.medicationSupplyReminderDetail,
        contains('local threshold'),
      );
      expect(
        english.medicationSupplyReminderDetail,
        contains('does not show a medicine name or amount'),
      );
      expect(
        english.medicationSupplyReminderDetail,
        contains('predict a refill'),
      );
      expect(
        english.medicationSupplyReminderUnavailableDetail,
        contains('local reorder threshold'),
      );
      expect(
        english.medicationSupplyReminderNotificationBody,
        isNot(contains('medicine')),
      );
      expect(
        german.medicationSupplyReminderDetail,
        contains('Optional und nur lokal'),
      );
      expect(
        german.medicationSupplyReminderDetail,
        contains('lokalen Schwelle'),
      );
      expect(
        german.medicationSupplyReminderDetail,
        contains('keinen Medikamentennamen'),
      );
      expect(
        german.medicationSupplyReminderUnavailableDetail,
        contains('Nachbestell-Schwelle'),
      );
      expect(
        german.medicationSupplyReminderNotificationBody,
        isNot(contains('Medikament')),
      );
    },
  );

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
    expect(german.startNewPlanFromThisPlanDetail, contains('keine Empfehlung'));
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
    expect(find.text('Quick add'), findsOneWidget);
    expect(find.text('Food-related intake note'), findsOneWidget);
    expect(find.text('Plan details (optional)'), findsOneWidget);
    expect(find.text('Local package count (optional)'), findsOneWidget);
    expect(find.byType(SegmentedButton<bool>), findsNothing);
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
