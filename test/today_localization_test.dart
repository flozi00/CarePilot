import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/fasting_plan.dart';
import 'package:carepilot/core/domain/logging_consistency.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/today/presentation/today_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'today messages provide localized plural forms and safety boundaries',
    () {
      final german = lookupAppLocalizations(const Locale('de'));
      final english = lookupAppLocalizations(const Locale('en'));

      expect(german.todayActivePlans(1), '1 aktiver Plan');
      expect(english.todayActivePlans(2), '2 active plans');
      expect(
        german.todayIntakesDocumented(0),
        'Heute keine Einnahme dokumentiert',
      );
      expect(english.todayIntakesDocumented(1), '1 intake recorded today');
      expect(german.todayConsecutiveDays(2), '2 zusammenhängende Tage');
      expect(english.todayConsecutiveDays(1), '1 consecutive day');
      expect(
        german.todayFastingNeutralNote,
        contains('keine Ernährungs- oder Gesundheitsanweisung'),
      );
      expect(
        english.todayFastingNeutralNote,
        contains('not nutrition or health advice'),
      );
    },
  );

  testWidgets('today screen uses English labels and number formatting', (
    tester,
  ) async {
    await _setTallSurface(tester);
    await tester.pumpWidget(_localizedToday(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Your self-care overview'), findsOneWidget);
    expect(
      find.text('Recorded details and optional prompts from your local data.'),
      findsOneWidget,
    );
    expect(find.text('Capi-care prompt'), findsOneWidget);
    expect(find.text('Complete today’s information'), findsOneWidget);
    expect(
      find.text(
        'Confirmed information is still missing for a fuller self-care summary today.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Record your most recent meal or current energy level.'),
      findsOneWidget,
    );
    expect(find.text('Nutrition'), findsOneWidget);
    expect(find.text('1,080–1,320 kcal saved range'), findsOneWidget);
    expect(find.text('55 g protein · 22 g fiber'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
    expect(find.text('1,250 ml recorded today'), findsOneWidget);
    expect(
      find.text(
        'Only confirmed amounts; no individual drinking target is set.',
      ),
      findsOneWidget,
    );
    expect(find.text('Optional fasting window'), findsOneWidget);
    expect(
      find.text('An optional time view, not nutrition or health advice.'),
      findsOneWidget,
    );
    expect(find.text('Private documentation overview'), findsOneWidget);
    expect(find.text('Documented locally today'), findsOneWidget);
    expect(
      find.text('3 of 14 days with a local entry · 2 consecutive days'),
      findsOneWidget,
    );
    expect(find.text('Medication & supplements'), findsOneWidget);
    expect(find.text('0 active plans'), findsOneWidget);
    expect(find.text('No intake recorded today'), findsOneWidget);
    expect(find.text('Activity & recovery'), findsOneWidget);
    expect(find.text('7.5 hours of sleep'), findsOneWidget);
    expect(find.text('1,250 steps imported'), findsOneWidget);
    expect(find.text('Other self-care prompts'), findsOneWidget);
    expect(find.text('Review training load thoughtfully'), findsOneWidget);
    expect(
      find.text(
        'Confirmed sessions over the last three days total 195 minutes; 2 were marked as highly strenuous.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('How was this prompt created?').first);
    await tester.pumpAndSettle();

    expect(find.text('Sources: Local data-quality check'), findsOneWidget);
    expect(
      find.text('Limitations: No conclusion from missing data'),
      findsOneWidget,
    );
  });

  testWidgets('today screen uses German labels and number formatting', (
    tester,
  ) async {
    await _setTallSurface(tester);
    await tester.pumpWidget(_localizedToday(const Locale('de')));
    await tester.pumpAndSettle();

    expect(find.text('Deine Self-Care-Übersicht'), findsOneWidget);
    expect(find.text('Self-Care-Hinweis'), findsOneWidget);
    expect(find.text('Datenbasis vervollständigen'), findsOneWidget);
    expect(find.text('Ernährung'), findsOneWidget);
    expect(find.text('1.080–1.320 kcal gespeicherter Bereich'), findsOneWidget);
    expect(find.text('55 g Protein · 22 g Ballaststoffe'), findsOneWidget);
    expect(find.text('Trinken'), findsOneWidget);
    expect(find.text('1.250 ml heute dokumentiert'), findsOneWidget);
    expect(find.text('Optionales Fastenfenster'), findsOneWidget);
    expect(
      find.text(
        'Eine optionale Zeitansicht, keine Ernährungs- oder Gesundheitsanweisung.',
      ),
      findsOneWidget,
    );
    expect(find.text('Private Dokumentationsübersicht'), findsOneWidget);
    expect(find.text('Heute lokal dokumentiert'), findsOneWidget);
    expect(
      find.text(
        '3 von 14 Tagen mit einem lokalen Eintrag · 2 zusammenhängende Tage',
      ),
      findsOneWidget,
    );
    expect(find.text('Medikamente & Supplements'), findsOneWidget);
    expect(find.text('0 aktive Pläne'), findsOneWidget);
    expect(find.text('Heute keine Einnahme dokumentiert'), findsOneWidget);
    expect(find.text('Aktivität & Erholung'), findsOneWidget);
    expect(find.text('7,5 Stunden Schlaf'), findsOneWidget);
    expect(find.text('1.250 Schritte importiert'), findsOneWidget);
    expect(find.text('Weitere Self-Care-Hinweise'), findsOneWidget);
    expect(find.text('Trainingsbelastung bewusst prüfen'), findsOneWidget);
    expect(
      find.text(
        'Die bestätigten Einheiten der letzten drei Tage summieren sich auf 195 Minuten; 2 davon wurden als hoch anstrengend markiert.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'today shows a quick total instead of zero meals when calorie progress is hidden',
    (tester) async {
      final english = lookupAppLocalizations(const Locale('en'));
      await _setTallSurface(tester);
      await tester.pumpWidget(
        _localizedToday(
          const Locale('en'),
          snapshot: _todaySnapshot(
            profile: const UserProfile(
              id: 'hidden-calories-profile',
              goal: 'Maintain health',
              diet: 'Omnivore',
              activityLevel: 'Moderate',
              caloriesVisible: false,
              completed: true,
              calorieTarget: 2200,
              proteinTarget: 80,
              fiberTarget: 30,
            ),
            nutrition: const NutritionSummary(
              quickNutritionEntryCount: 1,
              incompleteQuickNutritionEntryCount: 1,
              hasCompleteEnergyKcalData: false,
              hasCompleteProteinData: false,
              hasCompleteCarbsData: false,
              hasCompleteFatData: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(english.todayQuickNutritionRecordedTotal),
        findsOneWidget,
      );
      expect(find.text(english.todayConfirmedMeals(0)), findsNothing);
      expect(
        find.text(
          '${english.manualFoodProtein}: ${english.notAssessable} · '
          '${english.manualFoodFiber}: ${english.notAssessable}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(english.quickNutritionPartialDataNotice),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'today retains complete quick energy and protein without inventing fibre',
    (tester) async {
      final english = lookupAppLocalizations(const Locale('en'));
      await _setTallSurface(tester);
      await tester.pumpWidget(
        _localizedToday(
          const Locale('en'),
          snapshot: _todaySnapshot(
            nutrition: const NutritionSummary(
              energyKcal: 1000,
              proteinG: 55,
              fiberG: 22,
              quickNutritionEntryCount: 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1,080–1,320 kcal saved range'), findsOneWidget);
      expect(
        find.text(
          '${english.manualFoodProtein}: 55 · '
          '${english.manualFoodFiber}: ${english.notAssessable}',
        ),
        findsOneWidget,
      );
      expect(find.text('55 g protein · 22 g fiber'), findsNothing);
      expect(
        find.text(english.quickNutritionPartialDataNotice),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'fasting warning includes a second daily dose inside an overnight window',
    (tester) async {
      final fixture = _overnightFastingFixture();
      final english = lookupAppLocalizations(const Locale('en'));
      await _setTallSurface(tester);
      await tester.pumpWidget(
        _localizedToday(
          const Locale('en'),
          snapshot: _todaySnapshot(
            fastingPlan: fixture.plan,
            medications: [
              _withFoodMedication(
                hour: fixture.outside.hour,
                minute: fixture.outside.minute,
                scheduleSlots: [
                  _slot('outside', fixture.outside),
                  _slot('inside', fixture.inside),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining(english.todayFastingWithFood(1)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'fasting warning ignores multi-slot plans with no dose in the window',
    (tester) async {
      final fixture = _overnightFastingFixture();
      final english = lookupAppLocalizations(const Locale('en'));
      await _setTallSurface(tester);
      await tester.pumpWidget(
        _localizedToday(
          const Locale('en'),
          snapshot: _todaySnapshot(
            fastingPlan: fixture.plan,
            medications: [
              _withFoodMedication(
                hour: fixture.outside.hour,
                minute: fixture.outside.minute,
                scheduleSlots: [
                  _slot('after-window', fixture.outside),
                  _slot('later', fixture.laterOutside),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(english.todayFastingWithFood(1)), findsNothing);
      expect(find.text(english.todayFastingNeutralNote), findsOneWidget);
    },
  );

  testWidgets('fasting warning retains legacy scalar schedule support', (
    tester,
  ) async {
    final fixture = _overnightFastingFixture();
    final english = lookupAppLocalizations(const Locale('en'));
    await _setTallSurface(tester);
    await tester.pumpWidget(
      _localizedToday(
        const Locale('en'),
        snapshot: _todaySnapshot(
          fastingPlan: fixture.plan,
          medications: [
            _withFoodMedication(
              hour: fixture.inside.hour,
              minute: fixture.inside.minute,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(english.todayFastingWithFood(1)),
      findsOneWidget,
    );
  });
}

Future<void> _setTallSurface(WidgetTester tester) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(900, 1800));
}

Widget _localizedToday(Locale locale, {AppSnapshot? snapshot}) {
  final todaySnapshot = snapshot ?? _snapshot;
  return ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(
        () => _TodayController(todaySnapshot),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: TodayScreen()),
    ),
  );
}

class _TodayController extends CarePilotController {
  _TodayController(this.snapshot);

  final AppSnapshot snapshot;

  @override
  Future<AppSnapshot> build() async => snapshot;
}

const _profile = UserProfile(
  id: 'profile',
  goal: 'Maintain health',
  diet: 'Omnivore',
  activityLevel: 'Moderate',
  caloriesVisible: true,
  completed: true,
  calorieTarget: 2200,
  proteinTarget: 80,
  fiberTarget: 30,
);

final _snapshot = _todaySnapshot();

AppSnapshot _todaySnapshot({
  List<Medication> medications = const [],
  FastingPlan? fastingPlan,
  UserProfile? profile,
  NutritionSummary? nutrition,
}) => AppSnapshot(
  profile: profile ?? _profile,
  foods: const [],
  favoriteFoodIds: const {},
  recentFoods: const [],
  meals: const [],
  nutrition:
      nutrition ??
      const NutritionSummary(
        energyKcal: 1000,
        proteinG: 55,
        fiberG: 22,
        mealCount: 2,
      ),
  fortnightNutrition: const NutritionSummary(),
  waterIntakeMl: 1250,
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
  fastingPlan:
      fastingPlan ??
      const FastingPlan(enabled: true, startMinuteOfDay: 0, durationHours: 12),
  loggingConsistency: const LoggingConsistency(
    documentedDaysLast14: 3,
    consecutiveDocumentedDays: 2,
    documentedToday: true,
  ),
  consistencyOverviewEnabled: true,
  nutritionDayType: NutritionDayType.regular,
  recipes: const [],
  pantryItems: const [],
  medications: medications,
  medicationObservations: const [],
  labResults: const [],
  intakeStatus: const {},
  safetyAssessments: const [],
  healthSamples: [_sleep, _steps],
  weightHistory: const [],
  bodyMeasurements: const [],
  shoppingScans: const [],
  manualWorkouts: const [],
  availableHealthSources: const {},
  preferredHealthSources: const {},
  recommendations: [_qualityRecommendation, _trainingRecommendation],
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

_OvernightFastingFixture _overnightFastingFixture() {
  const plan = FastingPlan(
    enabled: true,
    startMinuteOfDay: 20 * 60,
    durationHours: 16,
  );
  final window = plan.windowAt(DateTime.now());
  return _OvernightFastingFixture(
    plan: plan,
    inside: window.start.add(const Duration(hours: 1)),
    outside: window.end.add(const Duration(hours: 1)),
    laterOutside: window.end.add(const Duration(hours: 2)),
  );
}

class _OvernightFastingFixture {
  const _OvernightFastingFixture({
    required this.plan,
    required this.inside,
    required this.outside,
    required this.laterOutside,
  });

  final FastingPlan plan;
  final DateTime inside;
  final DateTime outside;
  final DateTime laterOutside;
}

MedicationScheduleSlot _slot(String id, DateTime time) =>
    MedicationScheduleSlot(id: id, hour: time.hour, minute: time.minute);

Medication _withFoodMedication({
  required int hour,
  required int minute,
  List<MedicationScheduleSlot>? scheduleSlots,
}) => Medication(
  id: 'with-food',
  name: 'With food',
  ingredients: const [
    MedicationIngredient(name: 'Test ingredient', amount: 1, unit: 'mg'),
  ],
  scheduleHour: hour,
  scheduleMinute: minute,
  isSupplement: false,
  createdAt: DateTime.utc(2026, 7, 18),
  foodRequirement: MedicationFoodRequirement.withFood,
  scheduleSlots: scheduleSlots,
);

final _sleep = HealthSample(
  id: 'sleep',
  type: HealthMetricType.sleep,
  value: 7.5,
  unit: 'hours',
  start: DateTime.utc(2026, 7, 18),
  end: DateTime.utc(2026, 7, 18, 7, 30),
  source: 'Health Connect',
  importedAt: DateTime.utc(2026, 7, 18, 7, 31),
  confidence: DataConfidence.verified,
);

final _steps = HealthSample(
  id: 'steps',
  type: HealthMetricType.steps,
  value: 1250,
  unit: 'count',
  start: DateTime.utc(2026, 7, 18),
  end: DateTime.utc(2026, 7, 18, 7, 30),
  source: 'Health Connect',
  importedAt: DateTime.utc(2026, 7, 18, 7, 31),
  confidence: DataConfidence.verified,
);

final _qualityRecommendation = Recommendation(
  id: 'quality-test',
  kind: RecommendationKind.dataQuality,
  title: 'Datenbasis vervollständigen',
  explanation:
      'Für eine belastbare Tagesempfehlung fehlen noch bestätigte Angaben.',
  action: 'Erfasse deine letzte Mahlzeit oder dein aktuelles Energielevel.',
  priority: 70,
  generatedAt: DateTime.utc(2026, 7, 18),
  sources: const ['Lokale Datenqualitätsprüfung'],
  limitations: const ['Keine Schlussfolgerung aus fehlenden Daten'],
);

final _trainingRecommendation = Recommendation(
  id: 'training-load-test',
  kind: RecommendationKind.recovery,
  title: 'Trainingsbelastung bewusst prüfen',
  explanation:
      'Die bestätigten Einheiten der letzten drei Tage summieren sich auf 195 Minuten; 2 davon wurden als hoch anstrengend markiert.',
  action:
      'Prüfe Energie, Muskelkater und Beschwerden. Wenn du dich nicht erholt fühlst, wähle heute eine lockere Einheit oder Pause.',
  priority: 52,
  generatedAt: DateTime.utc(2026, 7, 18),
  sources: const ['Bestätigte manuelle Workouts'],
  limitations: const [
    'Subjektive Anstrengung und Dauer ersetzen keine medizinische Belastungsdiagnostik',
  ],
);
