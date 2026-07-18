import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/medication/presentation/medication_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'polypharmacy dashboard messages provide localized plural boundaries',
    () {
      final german = lookupAppLocalizations(const Locale('de'));
      final english = lookupAppLocalizations(const Locale('en'));

      expect(german.polypharmacyActivePlans(1), '1 aktiver Plan');
      expect(english.polypharmacyActivePlans(2), '2 active plans');
      expect(
        german.polypharmacyActiveIngredientEntries(2),
        '2 Wirkstoff-Einträge',
      );
      expect(
        english.polypharmacyUniqueIngredientNames(2),
        '2 distinct active-ingredient names',
      );
      expect(
        english.polypharmacyDashboardBoundary,
        contains('does not assess tolerability'),
      );
      expect(
        english.polypharmacyDashboardBoundary,
        contains('no dosage or intake instructions'),
      );
    },
  );

  testWidgets('polypharmacy dashboard uses English structural labels only', (
    tester,
  ) async {
    await _setTallSurface(tester);
    await tester.pumpWidget(_localizedMedicationScreen(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Medication list at a glance'), findsOneWidget);
    expect(find.textContaining('does not assess tolerability'), findsOneWidget);
    expect(find.text('2 active plans'), findsOneWidget);
    expect(find.text('2 active ingredient entries'), findsOneWidget);
    expect(find.text('1 distinct active-ingredient name'), findsOneWidget);
    expect(find.text('By prescriber'), findsOneWidget);
    expect(find.text('Not documented'), findsOneWidget);
    expect(find.text('List to review'), findsOneWidget);
    expect(
      find.text(
        'The documented active ingredient “sertraline” appears in more than '
        'one active plan: Evening plan, Morning plan.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Neutral questions for a pharmacy or appointment'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Is my current medication list fully and currently documented?',
      ),
      findsOneWidget,
    );
  });

  testWidgets('polypharmacy dashboard uses German structural labels only', (
    tester,
  ) async {
    await _setTallSurface(tester);
    await tester.pumpWidget(_localizedMedicationScreen(const Locale('de')));
    await tester.pumpAndSettle();

    expect(find.text('Medikamentenliste auf einen Blick'), findsOneWidget);
    expect(
      find.textContaining('beurteilt keine Verträglichkeit'),
      findsOneWidget,
    );
    expect(find.text('2 aktive Pläne'), findsOneWidget);
    expect(find.text('2 Wirkstoff-Einträge'), findsOneWidget);
    expect(find.text('1 unterschiedlicher Wirkstoffname'), findsOneWidget);
    expect(find.text('Nach verordnender Stelle'), findsOneWidget);
    expect(find.text('Nicht dokumentiert'), findsOneWidget);
    expect(find.text('Liste zum Abgleichen'), findsOneWidget);
    expect(
      find.text(
        'Der dokumentierte Wirkstoff „sertraline“ erscheint in mehr als '
        'einem aktiven Plan: Evening plan, Morning plan.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Neutrale Fragen für Apotheke oder Termin'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Ist meine aktuelle Medikamentenliste vollständig und aktuell '
        'dokumentiert?',
      ),
      findsOneWidget,
    );
  });
}

Future<void> _setTallSurface(WidgetTester tester) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(900, 1800));
}

Widget _localizedMedicationScreen(Locale locale) {
  return ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(
        _MedicationDashboardController.new,
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: MedicationScreen()),
    ),
  );
}

class _MedicationDashboardController extends CarePilotController {
  @override
  Future<AppSnapshot> build() async => AppSnapshot(
    profile: null,
    foods: const [],
    favoriteFoodIds: const {},
    recentFoods: const [],
    meals: const [],
    nutrition: const NutritionSummary(),
    fortnightNutrition: const NutritionSummary(),
    waterIntakeMl: 0,
    waterReminderEnabled: false,
    waterReminderHour: 9,
    waterReminderMinute: 0,
    mealLoggingReminderEnabled: false,
    mealLoggingReminderHour: 19,
    mealLoggingReminderMinute: 0,
    weighInReminderEnabled: false,
    weighInReminderWeekday: 1,
    weighInReminderHour: 8,
    weighInReminderMinute: 0,
    fastingPlan: null,
    loggingConsistency: null,
    consistencyOverviewEnabled: false,
    nutritionDayType: NutritionDayType.regular,
    recipes: const [],
    pantryItems: const [],
    medications: [_morningPlan, _eveningPlan],
    medicationObservations: const [],
    labResults: const [],
    intakeStatus: const {},
    safetyAssessments: const [],
    healthSamples: const [],
    weightHistory: const [],
    bodyMeasurements: const [],
    shoppingScans: const [],
    manualWorkouts: const [],
    availableHealthSources: const {},
    preferredHealthSources: const {},
    recommendations: const [],
    weeklyReport: WeeklyReport(
      start: DateTime.utc(2026, 7, 11),
      end: DateTime.utc(2026, 7, 18),
      averageEnergy: 0,
      averageProtein: 0,
      averageFiber: 0,
      adherencePercent: 0,
      adherenceAssessable: false,
      mealDays: 0,
      priorities: const [],
      limitations: const [],
    ),
    openFoodFactsEnabled: false,
    appLockEnabled: false,
    externalAiEnabled: false,
    externalAiEndpoint: '',
    externalAiModel: '',
    hasExternalAiCredential: false,
    safetyPackVerifierConfigured: false,
    safetyPackCurrent: false,
    safetyRuleCount: 0,
    safetyPackVersion: null,
  );
}

final _morningPlan = Medication(
  id: 'morning',
  name: 'Morning plan',
  ingredients: const [
    MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
  ],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2020),
  prescriber: 'Example practice',
);

final _eveningPlan = Medication(
  id: 'evening',
  name: 'Evening plan',
  ingredients: const [
    MedicationIngredient(name: 'Zoloft', amount: 50, unit: 'mg'),
  ],
  scheduleHour: 20,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2020),
);
