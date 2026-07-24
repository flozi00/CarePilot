import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/activity/presentation/add_workout_dialog.dart';
import 'package:carepilot/features/activity/presentation/activity_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  test(
    'activity messages provide equivalent German and English boundaries',
    () {
      final german = lookupAppLocalizations(const Locale('de'));
      final english = lookupAppLocalizations(const Locale('en'));

      expect(german.manualWorkouts, 'Eigene Workouts');
      expect(english.manualWorkouts, 'Your workouts');
      expect(german.workoutTypeCardio, 'Ausdauertraining');
      expect(english.workoutTypeCardio, 'Cardio');
      expect(
        german.healthMetricDetails(2, 'Health Connect'),
        '2 kanonische Werte · Health Connect',
      );
      expect(
        english.healthMetricDetails(2, 'Health Connect'),
        '2 canonical values · Health Connect',
      );
      expect(german.healthSyncImported(1), '1 Datensatz lokal importiert.');
      expect(english.healthSyncImported(2), '2 records imported locally.');
      expect(german.healthMetricRespiratoryRate, 'Atemfrequenz');
      expect(english.healthMetricRespiratoryRate, 'Respiratory rate');
      expect(german.healthMetricOxygenSaturation, 'Blutsauerstoff');
      expect(english.healthMetricOxygenSaturation, 'Blood oxygen');
      expect(
        german.workoutSafetyNote,
        contains('diagnostiziert keine Verletzung'),
      );
      expect(english.workoutSafetyNote, contains('does not diagnose injuries'));
    },
  );

  testWidgets('workout entry uses English labels and validation feedback', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedWorkoutDialog(const Locale('en')));

    expect(find.text('Record workout'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Duration (minutes)'), findsOneWidget);
    expect(find.text('Subjective effort: 5 out of 10'), findsOneWidget);
    expect(find.text('Strength training'), findsOneWidget);
    expect(find.text('Sets (optional)'), findsOneWidget);
    expect(find.text('Add set'), findsOneWidget);
    expect(
      find.textContaining('Pain or symptoms take priority'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).first, '0');
    await tester.tap(find.text('Save locally'));
    await tester.pump();

    expect(find.text('Enter a plausible duration.'), findsOneWidget);
  });

  testWidgets('workout entry uses German labels and safety note', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedWorkoutDialog(const Locale('de')));

    expect(find.text('Workout dokumentieren'), findsOneWidget);
    expect(find.text('Aktivität'), findsOneWidget);
    expect(find.text('Dauer (Minuten)'), findsOneWidget);
    expect(find.text('Subjektive Anstrengung: 5 von 10'), findsOneWidget);
    expect(find.text('Krafttraining'), findsOneWidget);
    expect(find.text('Sätze (optional)'), findsOneWidget);
    expect(find.text('Satz hinzufügen'), findsOneWidget);
    expect(
      find.textContaining('haben Vorrang vor einer App-Empfehlung'),
      findsOneWidget,
    );
    expect(find.text('Lokal speichern'), findsOneWidget);
  });

  testWidgets(
    'workout save is single-flight and cannot be dismissed while pending',
    (tester) async {
      final pendingSave = Completer<void>();
      final controller = _PendingWorkoutController(pendingSave);
      await tester.pumpWidget(_workoutDialogRoute(controller));

      await tester.tap(find.byKey(const Key('open-workout-dialog')));
      await tester.pumpAndSettle();
      final duration = find.byType(TextField).first;
      await tester.tap(duration);
      await tester.pump();
      final durationEditor = tester.widget<EditableText>(
        find.descendant(of: duration, matching: find.byType(EditableText)),
      );
      expect(durationEditor.focusNode.hasFocus, isTrue);

      final save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save locally'),
      );
      save.onPressed!();
      save.onPressed!();
      await tester.pump();

      expect(controller.saveCalls, 1);
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const Key('workout-dialog-content')),
            )
            .ignoring,
        isTrue,
      );
      expect(durationEditor.focusNode.hasFocus, isFalse);
      final popScope = tester.widget<PopScope<dynamic>>(
        find.byKey(const Key('workout-dialog-pop-scope')),
      );
      expect(popScope.canPop, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AddWorkoutDialog), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(find.byType(AddWorkoutDialog), findsOneWidget);
      expect(controller.saveCalls, 1);

      pendingSave.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AddWorkoutDialog), findsNothing);
    },
  );

  testWidgets('workout entry records structured strength sets', (tester) async {
    final controller = _SavedWorkoutController();
    await tester.pumpWidget(_workoutDialogRoute(controller));
    await tester.tap(find.byKey(const Key('open-workout-dialog')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('workout-add-set')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('workout-set-exercise-0')),
      'Squat',
    );
    await tester.enterText(
      find.byKey(const Key('workout-set-repetitions-0')),
      '8',
    );
    await tester.enterText(find.byKey(const Key('workout-set-weight-0')), '60');
    await tester.tap(find.text('Save locally'));
    await tester.pumpAndSettle();

    expect(controller.savedWorkout, isNotNull);
    final set = controller.savedWorkout!.sets.single;
    expect(set.exercise, 'Squat');
    expect(set.repetitions, 8);
    expect(set.weightKg, 60);
  });

  testWidgets('workout entry suggests exercises from local workout history', (
    tester,
  ) async {
    final controller = _ActivityController(manualWorkouts: [_workoutWithSquat]);
    await tester.pumpWidget(_workoutDialogRoute(controller));
    await tester.tap(find.byKey(const Key('open-workout-dialog')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('workout-add-set')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('workout-set-exercise-0')),
      'squ',
    );
    await tester.pumpAndSettle();

    expect(find.text('Squat'), findsOneWidget);
  });

  testWidgets('activity overview formats dates and labels for each locale', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedActivity(const Locale('en')));
    await tester.pumpAndSettle();

    final englishDateTime = DateFormat.yMMMd(
      'en',
    ).add_jm().format(_workout.startedAt.toLocal());
    expect(find.text('Strength training'), findsOneWidget);
    expect(
      find.text('$englishDateTime · 45 min · effort 6/10'),
      findsOneWidget,
    );
    expect(find.text('Steps'), findsOneWidget);
    expect(find.text('Latest: 5,400 count'), findsOneWidget);
    await tester.tap(find.text('Steps'));
    await tester.pumpAndSettle();
    expect(find.text('Data details'), findsOneWidget);
    expect(find.text('14-day daily trend'), findsOneWidget);
    expect(find.text('Preferred source'), findsOneWidget);

    await tester.pumpWidget(_localizedActivity(const Locale('de')));
    await tester.pumpAndSettle();

    final germanDateTime = DateFormat.yMMMd(
      'de',
    ).add_jm().format(_workout.startedAt.toLocal());
    expect(find.text('Krafttraining'), findsOneWidget);
    expect(
      find.text('$germanDateTime · 45 Min. · Anstrengung 6/10'),
      findsOneWidget,
    );
    expect(find.text('Schritte'), findsOneWidget);
    expect(find.text('Zuletzt: 5.400 count'), findsOneWidget);
    expect(find.text('Daten-Details'), findsOneWidget);
    expect(find.text('Tagestrend über 14 Tage'), findsOneWidget);
    expect(find.text('Bevorzugte Quelle'), findsOneWidget);
  });

  testWidgets('activity overview keeps every recorded workout available', (
    tester,
  ) async {
    final workouts = List.generate(
      7,
      (index) => ManualWorkout(
        id: 'workout-$index',
        type: WorkoutType.strength,
        startedAt: DateTime.utc(2026, 7, 18, 14, index),
        durationMinutes: 30 + index,
        perceivedExertion: 5,
        sets: const [],
      ),
    );

    await tester.pumpWidget(
      _localizedActivity(
        const Locale('en'),
        manualWorkouts: workouts,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Strength training'), findsNWidgets(7));
  });
}

Widget _localizedWorkoutDialog(Locale locale) {
  return ProviderScope(
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: AddWorkoutDialog()),
    ),
  );
}

Widget _localizedActivity(
  Locale locale, {
  List<ManualWorkout>? manualWorkouts,
}) {
  return ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(
        () => _ActivityController(manualWorkouts: manualWorkouts),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: ActivityScreen()),
    ),
  );
}

Widget _workoutDialogRoute(CarePilotController controller) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            key: const Key('open-workout-dialog'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AddWorkoutDialog(),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ),
);

class _ActivityController extends CarePilotController {
  _ActivityController({List<ManualWorkout>? manualWorkouts})
    : _manualWorkouts = manualWorkouts ?? [_workout];

  final List<ManualWorkout> _manualWorkouts;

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
    medications: const [],
    medicationObservations: const [],
    labResults: const [],
    intakeStatus: const {},
    safetyAssessments: const [],
    healthSamples: [_steps],
    healthTrendSamples: [_steps, _respiratoryRate, _oxygenSaturation],
    weightHistory: const [],
    bodyMeasurements: const [],
    shoppingScans: const [],
    manualWorkouts: _manualWorkouts,
    availableHealthSources: const {
      HealthMetricType.steps: {'Health Connect', 'Phone'},
    },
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

class _PendingWorkoutController extends _ActivityController {
  _PendingWorkoutController(this._pendingSave);

  final Completer<void> _pendingSave;
  var saveCalls = 0;

  @override
  Future<void> saveManualWorkout(ManualWorkout workout) {
    saveCalls++;
    return _pendingSave.future;
  }
}

class _SavedWorkoutController extends _ActivityController {
  ManualWorkout? savedWorkout;

  @override
  Future<void> saveManualWorkout(ManualWorkout workout) async {
    savedWorkout = workout;
  }
}

final _workout = ManualWorkout(
  id: 'workout',
  type: WorkoutType.strength,
  startedAt: DateTime.utc(2026, 7, 18, 14, 5),
  durationMinutes: 45,
  perceivedExertion: 6,
  sets: const [],
);

final _workoutWithSquat = ManualWorkout(
  id: 'workout-with-squat',
  type: WorkoutType.strength,
  startedAt: DateTime.utc(2026, 7, 17, 14, 5),
  durationMinutes: 45,
  perceivedExertion: 6,
  sets: const [ExerciseSet(exercise: 'Squat', repetitions: 8, weightKg: 60)],
);

final _steps = HealthSample(
  id: 'steps',
  type: HealthMetricType.steps,
  value: 5400,
  unit: 'count',
  start: DateTime.utc(2026, 7, 18, 14, 5),
  end: DateTime.utc(2026, 7, 18, 14, 5),
  source: 'Health Connect',
  importedAt: DateTime.utc(2026, 7, 18, 14, 6),
  confidence: DataConfidence.verified,
);

final _respiratoryRate = HealthSample(
  id: 'respiratory-rate',
  type: HealthMetricType.respiratoryRate,
  value: 14.5,
  unit: 'breaths/min',
  start: DateTime.utc(2026, 7, 18, 7),
  end: DateTime.utc(2026, 7, 18, 7),
  source: 'com.whoop.android',
  importedAt: DateTime.utc(2026, 7, 18, 14, 6),
  confidence: DataConfidence.verified,
);

final _oxygenSaturation = HealthSample(
  id: 'oxygen-saturation',
  type: HealthMetricType.oxygenSaturation,
  value: 97,
  unit: '%',
  start: DateTime.utc(2026, 7, 18, 7),
  end: DateTime.utc(2026, 7, 18, 7),
  source: 'com.whoop.android',
  importedAt: DateTime.utc(2026, 7, 18, 14, 6),
  confidence: DataConfidence.verified,
);
