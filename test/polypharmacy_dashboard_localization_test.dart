import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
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

    expect(find.text('Safety notices'), findsOneWidget);
    expect(find.text('Medication list review'), findsOneWidget);
    expect(find.text('Medication plans'), findsOneWidget);
    expect(find.text('Medication list at a glance'), findsOneWidget);
    await tester.tap(find.text('Medication list at a glance'));
    await tester.pumpAndSettle();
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

    expect(find.text('Sicherheitshinweise'), findsOneWidget);
    expect(find.text('Medikamentenliste abgleichen'), findsOneWidget);
    expect(find.text('Einnahmepläne'), findsOneWidget);
    expect(find.text('Medikamentenliste auf einen Blick'), findsOneWidget);
    await tester.tap(find.text('Medikamentenliste auf einen Blick'));
    await tester.pumpAndSettle();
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

  testWidgets(
    'future and ended plans explain their distinct lifecycle states',
    (tester) async {
      await _setTallSurface(tester);
      final today = DateTime.now();
      final futurePlan = Medication(
        id: 'future',
        name: 'Future plan',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 100, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2025),
        startDate: DateTime(today.year, today.month, today.day + 2),
      );
      final endedPlan = Medication(
        id: 'ended',
        name: 'Ended plan',
        ingredients: const [
          MedicationIngredient(name: 'sertraline', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2025),
        endDate: DateTime(today.year, today.month, today.day - 2),
      );
      await tester.pumpWidget(
        _localizedMedicationScreen(
          const Locale('en'),
          medications: [futurePlan, endedPlan],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Future plan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ended plan'));
      await tester.tap(find.text('Ended plan'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Plan starts on'), findsOneWidget);
      expect(
        find.text(
          'Intake can be recorded from this date. If local notifications are '
          'available, reminders start then.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Plan ended on'), findsOneWidget);
      expect(
        find.text(
          'Intake actions are unavailable; no new reminders are scheduled.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widgetList<FilledButton>(
          find.widgetWithText(FilledButton, 'Taken'),
        ),
        everyElement(
          predicate<FilledButton>((button) => button.onPressed == null),
        ),
      );

      final editFuturePlan = find.byKey(const Key('medication-edit-future'));
      await tester.ensureVisible(editFuturePlan);
      await tester.tap(editFuturePlan);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Edit medication plan'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Future plan',
      );
    },
  );

  testWidgets(
    'a multi-time plan shows each intake separately and stays open until all are taken',
    (tester) async {
      await _setTallSurface(tester);
      final plan = Medication(
        id: 'twice-daily',
        name: 'Twice daily plan',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 100, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
        ],
        isSupplement: true,
        createdAt: DateTime.utc(2025),
      );
      await tester.pumpWidget(
        _localizedMedicationScreen(
          const Locale('en'),
          medications: [plan],
          intakeStatusBySlot: const {
            'twice-daily': {'morning': IntakeStatus.taken},
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Twice daily plan'), findsAtLeastNWidgets(1));
      expect(find.byIcon(Icons.check_circle), findsNothing);

      final planTile = find.widgetWithText(ExpansionTile, 'Twice daily plan');
      expect(planTile, findsOneWidget);
      await tester.tap(planTile);
      await tester.pumpAndSettle();

      expect(find.text('08:00 · recorded'), findsOneWidget);
      expect(find.text('20:30 · open'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-slot-taken-twice-daily-morning')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('medication-slot-taken-twice-daily-evening')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'intake Undo uses the write-captured record instead of a stale dashboard',
    (tester) async {
      await _setTallSurface(tester);
      final plan = Medication(
        id: 'stale-intake',
        name: 'Current plan',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 100, unit: 'mg'),
        ],
        scheduleHour: 0,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 0, minute: 0),
        ],
        isSupplement: true,
        createdAt: DateTime.utc(2025),
      );
      final repository = _MedicationDashboardRepository(
        medications: [plan],
        previousEventForRecordedIntake: null,
      );
      await tester.pumpWidget(
        _localizedMedicationScreen(
          const Locale('en'),
          medications: [plan],
          // Simulate a screen that has not yet received a concurrent change.
          intakeStatusBySlot: const {
            'stale-intake': {'morning': IntakeStatus.taken},
          },
          repository: repository,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ExpansionTile, 'Current plan'));
      await tester.pumpAndSettle();
      final missed = find.byKey(
        const Key('medication-slot-missed-stale-intake-morning'),
      );
      await tester.ensureVisible(missed);
      await tester.tap(missed);
      await tester.pump();
      await tester.pump();

      expect(
        find.text('Missed was documented. You can undo this change.'),
        findsOneWidget,
      );
      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await tester.pump();
      await tester.pump();

      expect(repository.intakeRestores, hasLength(1));
      expect(repository.intakeRestores.single.previousEvent, isNull);
    },
  );

  testWidgets(
    'intake Undo remains safe and effective after leaving MedicationScreen',
    (tester) async {
      await _setTallSurface(tester);
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      final plan = Medication(
        id: 'leaving-intake',
        name: 'Leaving plan',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 100, unit: 'mg'),
        ],
        scheduleHour: 0,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 0, minute: 0),
        ],
        isSupplement: true,
        createdAt: DateTime.utc(2025),
      );
      final repository = _MedicationDashboardRepository(medications: [plan]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repository),
            carePilotControllerProvider.overrideWith(
              () => _MedicationDashboardController([plan], const {}, const {}),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ValueListenableBuilder<bool>(
                valueListenable: visible,
                builder: (_, showMedication, _) => showMedication
                    ? const MedicationScreen()
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ExpansionTile, 'Leaving plan'));
      await tester.pumpAndSettle();
      final taken = find.byKey(
        const Key('medication-slot-taken-leaving-intake-morning'),
      );
      await tester.ensureVisible(taken);
      await tester.tap(taken);
      await tester.pump();
      await tester.pump();
      expect(find.text('Undo'), findsOneWidget);

      visible.value = false;
      await tester.pump();
      expect(find.byType(MedicationScreen), findsNothing);

      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await tester.pump();
      await tester.pump();

      expect(repository.intakeRestores, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a retimed explicit plan does not inherit a legacy intake at another time',
    (tester) async {
      await _setTallSurface(tester);
      final plan = Medication(
        id: 'retimed',
        name: 'Retimed plan',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 100, unit: 'mg'),
        ],
        scheduleHour: 9,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'new-nine-am', hour: 9, minute: 0),
        ],
        isSupplement: true,
        createdAt: DateTime.utc(2025),
      );
      await tester.pumpWidget(
        _localizedMedicationScreen(
          const Locale('en'),
          medications: [plan],
          intakeStatus: const {'retimed': IntakeStatus.taken},
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_circle), findsNothing);
      final planTile = find.widgetWithText(ExpansionTile, 'Retimed plan');
      expect(planTile, findsOneWidget);
      await tester.tap(planTile);
      await tester.pumpAndSettle();

      expect(find.text('09:00 · open'), findsNWidgets(2));
    },
  );

  testWidgets(
    'supplement entry is direct and archived plans alone offer a reusable draft',
    (tester) async {
      await _setTallSurface(tester);
      final active = Medication(
        id: 'active-source',
        name: 'Active source',
        ingredients: const [
          MedicationIngredient(name: 'sertraline', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2025, 1, 1),
      );
      final archived = Medication(
        id: 'archived-source',
        name: 'Archived source',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 300, unit: 'mg'),
        ],
        scheduleHour: 10,
        scheduleMinute: 15,
        isSupplement: true,
        createdAt: DateTime.utc(2024, 1, 1),
        archivedAt: DateTime.utc(2024, 2, 1),
      );
      final controller = _MedicationDashboardController(
        [active, archived],
        const {'archived-source': IntakeStatus.taken},
        const {},
      );
      await tester.pumpWidget(
        _localizedMedicationScreen(const Locale('en'), controller: controller),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('medication-add-supplement')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Add supplement'),
        ),
        findsOneWidget,
      );
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(controller.savedPlans, isEmpty);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();

      final activeTile = find.widgetWithText(ExpansionTile, 'Active source');
      await tester.tap(activeTile);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('medication-start-new-from-active-source')),
        findsNothing,
      );

      final archivedTile = find.widgetWithText(
        ExpansionTile,
        'Archived source',
      );
      await tester.ensureVisible(archivedTile);
      await tester.tap(archivedTile);
      await tester.pumpAndSettle();
      final reuse = find.byKey(
        const Key('medication-start-new-from-archived-source'),
      );
      expect(reuse, findsOneWidget);
      await tester.ensureVisible(reuse);
      await tester.tap(reuse);
      await tester.pumpAndSettle();

      expect(find.text('New plan from documented plan'), findsOneWidget);
      expect(
        find.textContaining('does not change the archived source'),
        findsOneWidget,
      );
      expect(controller.savedPlans, isEmpty);
      expect(controller._intakeStatus, const {
        'archived-source': IntakeStatus.taken,
      });
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(controller.savedPlans, isEmpty);
    },
  );
}

Future<void> _setTallSurface(WidgetTester tester) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(900, 1800));
}

Widget _localizedMedicationScreen(
  Locale locale, {
  List<Medication>? medications,
  Map<String, IntakeStatus> intakeStatus = const {},
  Map<String, Map<String, IntakeStatus>> intakeStatusBySlot = const {},
  CarePilotRepository? repository,
  _MedicationDashboardController? controller,
}) {
  return ProviderScope(
    overrides: [
      if (repository != null) repositoryProvider.overrideWithValue(repository),
      carePilotControllerProvider.overrideWith(
        () =>
            controller ??
            _MedicationDashboardController(
              medications,
              intakeStatus,
              intakeStatusBySlot,
            ),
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
  _MedicationDashboardController(
    this._medications,
    this._intakeStatus,
    this._intakeStatusBySlot,
  );

  final List<Medication>? _medications;
  final Map<String, IntakeStatus> _intakeStatus;
  final Map<String, Map<String, IntakeStatus>> _intakeStatusBySlot;
  final savedPlans = <Medication>[];

  @override
  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    savedPlans.add(medication);
  }

  @override
  Future<void> refresh() async {}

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
    medications: _medications ?? [_morningPlan, _eveningPlan],
    medicationObservations: const [],
    labResults: const [],
    intakeStatus: _intakeStatus,
    intakeStatusBySlot: _intakeStatusBySlot,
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

class _MedicationDashboardRepository extends CarePilotRepository {
  _MedicationDashboardRepository({
    required List<Medication> medications,
    this.previousEventForRecordedIntake,
  }) : _medications = List.of(medications),
       super(CarePilotDatabase());

  final List<Medication> _medications;
  final MedicationIntakePreviousEvent? previousEventForRecordedIntake;
  final intakeRestores =
      <
        ({
          Medication medication,
          MedicationScheduleSlot slot,
          DateTime day,
          String expectedEventId,
          MedicationIntakePreviousEvent? previousEvent,
        })
      >[];
  var _writeCount = 0;

  @override
  Future<List<Medication>> listMedications() async => List.of(_medications);

  @override
  Future<MedicationIntakeWriteResult> recordIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    final eventId = 'dashboard-write-${_writeCount++}';
    return MedicationIntakeWriteResult(
      eventId: eventId,
      previousEvent: previousEventForRecordedIntake,
    );
  }

  @override
  Future<bool> restoreIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required String expectedEventId,
    required MedicationIntakePreviousEvent? previousEvent,
  }) async {
    intakeRestores.add((
      medication: medication,
      slot: slot,
      day: day,
      expectedEventId: expectedEventId,
      previousEvent: previousEvent,
    ));
    return true;
  }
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
