import 'package:carepilot/core/domain/cycle_tracking.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('derives recorded cycle context without making a prediction', () {
    final entries = [
      _entry('a', DateTime(2026, 7, 1), MenstrualFlow.medium),
      _entry('b', DateTime(2026, 7, 2), MenstrualFlow.light),
      _entry('c', DateTime(2026, 7, 29), MenstrualFlow.medium),
      _entry('d', DateTime(2026, 7, 30), MenstrualFlow.light),
    ];

    final overview = CycleOverview.fromEntries(
      entries,
      today: DateTime(2026, 8, 2),
    );

    expect(overview.trackedDays, 4);
    expect(overview.recordedPeriodStarts, 2);
    expect(overview.latestPeriodStart, DateTime(2026, 7, 29));
    expect(overview.currentCycleDay, 5);
    expect(overview.averageCycleLengthDays, 28);
  });

  test('validates bounded notes and strict calendar date keys', () {
    expect(cycleDateFromKey('2026-02-28'), DateTime(2026, 2, 28));
    expect(cycleDateFromKey('2026-02-31'), isNull);
    expect(cycleDateFromKey('1999-12-31'), isNull);
    expect(
      () => CycleEntry(
        id: 'entry',
        date: DateTime(2026, 7, 1),
        flow: MenstrualFlow.none,
        notes: List.filled(CycleEntry.maximumNotesLength + 1, 'x').join(),
      ),
      throwsArgumentError,
    );
  });

  test('records bounded overall intensity only for selected symptoms', () {
    final entry = CycleEntry(
      id: 'entry',
      date: DateTime(2026, 7, 1),
      flow: MenstrualFlow.none,
      symptoms: const {CycleSymptom.cramps},
      symptomIntensity: 4,
    );

    expect(entry.symptomIntensity, 4);
    expect(
      () => CycleEntry(
        id: 'without-symptoms',
        date: DateTime(2026, 7, 1),
        flow: MenstrualFlow.none,
        symptomIntensity: 3,
      ),
      throwsArgumentError,
    );
    expect(
      () => CycleEntry(
        id: 'too-high',
        date: DateTime(2026, 7, 1),
        flow: MenstrualFlow.none,
        symptoms: const {CycleSymptom.cramps},
        symptomIntensity: 6,
      ),
      throwsArgumentError,
    );

    // Existing entries created before intensity tracking remain valid.
    expect(
      CycleEntry(
        id: 'legacy',
        date: DateTime(2026, 7, 1),
        flow: MenstrualFlow.none,
        symptoms: const {CycleSymptom.fatigue},
      ).symptomIntensity,
      isNull,
    );
  });

  test('compares only sufficiently covered cycle groups', () {
    final days = [
      DateTime(2026, 7, 1),
      DateTime(2026, 7, 2),
      DateTime(2026, 7, 8),
      DateTime(2026, 7, 9),
    ];
    final entries = [
      _entry('a', days[0], MenstrualFlow.medium),
      _entry('b', days[1], MenstrualFlow.light),
      _entry('c', days[2], MenstrualFlow.none),
      _entry('d', days[3], MenstrualFlow.none),
    ];
    final meals = [
      _meal('m1', days[0], 100),
      _meal('m2', days[1], 200),
      _meal('m3', days[2], 300),
      _meal('m4', days[3], 500),
    ];
    final workouts = [
      _workout('w1', days[0], 20),
      _workout('w2', days[1], 40),
      _workout('w3', days[2], 60),
      _workout('w4', days[3], 80),
    ];
    final health = [
      for (final (index, day) in days.indexed)
        _health('h$index', day, 6 + index.toDouble()),
    ];

    final summary = const CycleCorrelationService().build(
      entries: entries,
      meals: meals,
      workouts: workouts,
      healthSamples: health,
    );

    expect(summary.trackedDays, 4);
    expect(summary.mealMatchedDays, 4);
    expect(summary.workoutMatchedDays, 4);
    expect(summary.healthMatchedDays, 4);
    expect(summary.comparisons, hasLength(3));
    final meal = summary.comparisons.singleWhere(
      (value) => value.metric == CycleCorrelationMetric.mealEnergy,
    );
    expect(meal.bleedingAverage, 150);
    expect(meal.otherAverage, 400);
    expect(meal.bleedingDays, 2);
    expect(meal.otherDays, 2);
  });
}

CycleEntry _entry(String id, DateTime date, MenstrualFlow flow) =>
    CycleEntry(id: id, date: date, flow: flow);

Meal _meal(String id, DateTime date, double energy) => Meal(
  id: id,
  eatenAt: date.add(const Duration(hours: 12)),
  items: const [],
  quickNutrition: QuickNutritionEntry(energyKcal: energy),
);

ManualWorkout _workout(String id, DateTime date, int minutes) => ManualWorkout(
  id: id,
  type: WorkoutType.cardio,
  startedAt: date.add(const Duration(hours: 17)),
  durationMinutes: minutes,
  perceivedExertion: 5,
  sets: const [],
);

HealthSample _health(String id, DateTime date, double hours) => HealthSample(
  id: id,
  type: HealthMetricType.sleep,
  value: hours,
  unit: 'h',
  start: date,
  end: date.add(Duration(hours: hours.round())),
  source: 'test',
  importedAt: date,
  confidence: DataConfidence.verified,
);
