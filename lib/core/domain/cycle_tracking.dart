import '../time/local_calendar.dart';
import 'models.dart';

const cycleTrackingEnabledSettingKey = 'cycle_tracking_enabled';

enum MenstrualFlow { none, spotting, light, medium, heavy }

enum CycleSymptom {
  cramps,
  headache,
  bloating,
  fatigue,
  moodChanges,
  breastTenderness,
  acne,
  cravings,
}

class CycleEntry {
  CycleEntry({
    required this.id,
    required DateTime date,
    required this.flow,
    Set<CycleSymptom> symptoms = const {},
    this.symptomIntensity,
    String? notes,
  }) : date = localDayStart(date),
       symptoms = Set<CycleSymptom>.unmodifiable(symptoms),
       notes = _normalizedNotes(notes) {
    if (id.trim() != id || id.isEmpty || id.length > 160) {
      throw ArgumentError.value(id, 'id', 'must be a valid identifier');
    }
    if (this.date.year < 2000 || this.date.year > 2100) {
      throw ArgumentError.value(date, 'date', 'must be between 2000 and 2100');
    }
    if (symptomIntensity != null &&
        (symptoms.isEmpty ||
            symptomIntensity! < minimumSymptomIntensity ||
            symptomIntensity! > maximumSymptomIntensity)) {
      throw ArgumentError.value(
        symptomIntensity,
        'symptomIntensity',
        'must be between $minimumSymptomIntensity and '
            '$maximumSymptomIntensity when symptoms are selected',
      );
    }
  }

  static const maximumNotesLength = 500;
  static const minimumSymptomIntensity = 1;
  static const maximumSymptomIntensity = 5;

  final String id;
  final DateTime date;
  final MenstrualFlow flow;
  final Set<CycleSymptom> symptoms;
  final int? symptomIntensity;
  final String? notes;

  bool get hasBleeding => flow != MenstrualFlow.none;

  static String? _normalizedNotes(String? value) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.length > maximumNotesLength) {
      throw ArgumentError.value(
        value,
        'notes',
        'must be at most $maximumNotesLength characters',
      );
    }
    return normalized;
  }
}

class CycleOverview {
  const CycleOverview({
    required this.trackedDays,
    required this.recordedPeriodStarts,
    this.latestPeriodStart,
    this.currentCycleDay,
    this.averageCycleLengthDays,
  });

  const CycleOverview.empty()
    : trackedDays = 0,
      recordedPeriodStarts = 0,
      latestPeriodStart = null,
      currentCycleDay = null,
      averageCycleLengthDays = null;

  factory CycleOverview.fromEntries(
    Iterable<CycleEntry> entries, {
    DateTime? today,
  }) {
    final localToday = localDayStart(today ?? DateTime.now());
    final byDate = <String, CycleEntry>{};
    for (final entry in entries) {
      if (!entry.date.isAfter(localToday)) {
        byDate[_dateKey(entry.date)] = entry;
      }
    }
    final ordered = byDate.values.toList()
      ..sort((left, right) => left.date.compareTo(right.date));
    final bleedingDates = {
      for (final entry in ordered)
        if (entry.hasBleeding) _dateKey(entry.date),
    };
    final starts = [
      for (final entry in ordered)
        if (entry.hasBleeding &&
            !bleedingDates.contains(_dateKey(localDayOffset(entry.date, -1))))
          entry.date,
    ];
    final plausibleLengths = <int>[];
    for (var index = 1; index < starts.length; index++) {
      final days = _calendarDaysBetween(starts[index - 1], starts[index]);
      if (days >= 10 && days <= 120) plausibleLengths.add(days);
    }
    final latestStart = starts.lastOrNull;
    final currentCycleDay = latestStart == null
        ? null
        : _calendarDaysBetween(latestStart, localToday) + 1;
    return CycleOverview(
      trackedDays: ordered.length,
      recordedPeriodStarts: starts.length,
      latestPeriodStart: latestStart,
      currentCycleDay:
          currentCycleDay != null &&
              currentCycleDay >= 1 &&
              currentCycleDay <= 120
          ? currentCycleDay
          : null,
      averageCycleLengthDays: plausibleLengths.isEmpty
          ? null
          : plausibleLengths.reduce((left, right) => left + right) /
                plausibleLengths.length,
    );
  }

  final int trackedDays;
  final int recordedPeriodStarts;
  final DateTime? latestPeriodStart;

  /// Counted from the latest recorded bleeding run. It is historical context,
  /// not a fertility or period prediction.
  final int? currentCycleDay;
  final double? averageCycleLengthDays;
}

enum CycleCorrelationMetric {
  mealEnergy,
  manualWorkoutMinutes,
  sleepHours,
  restingHeartRate,
}

class CycleCorrelationComparison {
  const CycleCorrelationComparison({
    required this.metric,
    required this.bleedingAverage,
    required this.otherAverage,
    required this.bleedingDays,
    required this.otherDays,
    required this.unit,
  });

  final CycleCorrelationMetric metric;
  final double bleedingAverage;
  final double otherAverage;
  final int bleedingDays;
  final int otherDays;
  final String unit;
}

class CycleCorrelationSummary {
  const CycleCorrelationSummary({
    required this.trackedDays,
    required this.bleedingDays,
    required this.otherDays,
    required this.mealMatchedDays,
    required this.workoutMatchedDays,
    required this.healthMatchedDays,
    required this.comparisons,
  });

  const CycleCorrelationSummary.empty()
    : trackedDays = 0,
      bleedingDays = 0,
      otherDays = 0,
      mealMatchedDays = 0,
      workoutMatchedDays = 0,
      healthMatchedDays = 0,
      comparisons = const [];

  final int trackedDays;
  final int bleedingDays;
  final int otherDays;
  final int mealMatchedDays;
  final int workoutMatchedDays;
  final int healthMatchedDays;
  final List<CycleCorrelationComparison> comparisons;
}

/// Aligns explicitly tracked cycle dates with other local records.
///
/// Comparisons are emitted only when both bleeding and non-bleeding groups
/// have at least two matching days. They describe recorded associations and
/// deliberately make no causal, diagnostic, or predictive claim.
class CycleCorrelationService {
  const CycleCorrelationService();

  CycleCorrelationSummary build({
    required Iterable<CycleEntry> entries,
    required Iterable<Meal> meals,
    required Iterable<ManualWorkout> workouts,
    required Iterable<HealthSample> healthSamples,
  }) {
    final cycleByDate = <String, CycleEntry>{
      for (final entry in entries) _dateKey(entry.date): entry,
    };
    if (cycleByDate.isEmpty) return const CycleCorrelationSummary.empty();

    final mealEnergy = <String, double>{};
    for (final meal in meals) {
      final energy = _mealEnergy(meal);
      if (energy == null) continue;
      mealEnergy.update(
        _dateKey(meal.eatenAt),
        (value) => value + energy,
        ifAbsent: () => energy,
      );
    }

    final workoutMinutes = <String, double>{};
    for (final workout in workouts) {
      workoutMinutes.update(
        _dateKey(workout.startedAt),
        (value) => value + workout.durationMinutes,
        ifAbsent: () => workout.durationMinutes.toDouble(),
      );
    }

    final sleepHours = <String, double>{};
    final restingHeartRateValues = <String, List<double>>{};
    for (final sample in healthSamples) {
      final key = _dateKey(sample.start);
      switch (sample.type) {
        case HealthMetricType.sleep:
          sleepHours.update(
            key,
            (value) => value + sample.value,
            ifAbsent: () => sample.value,
          );
          break;
        case HealthMetricType.restingHeartRate:
          restingHeartRateValues
              .putIfAbsent(key, () => <double>[])
              .add(sample.value);
          break;
        default:
          break;
      }
    }
    final restingHeartRate = {
      for (final entry in restingHeartRateValues.entries)
        entry.key:
            entry.value.reduce((left, right) => left + right) /
            entry.value.length,
    };

    final comparisons = <CycleCorrelationComparison>[
      ?_comparison(
        CycleCorrelationMetric.mealEnergy,
        'kcal',
        cycleByDate,
        mealEnergy,
      ),
      ?_comparison(
        CycleCorrelationMetric.manualWorkoutMinutes,
        'min',
        cycleByDate,
        workoutMinutes,
      ),
      ?_comparison(
        CycleCorrelationMetric.sleepHours,
        'h',
        cycleByDate,
        sleepHours,
      ),
      ?_comparison(
        CycleCorrelationMetric.restingHeartRate,
        'bpm',
        cycleByDate,
        restingHeartRate,
      ),
    ];

    final cycleEntries = cycleByDate.values;
    return CycleCorrelationSummary(
      trackedDays: cycleByDate.length,
      bleedingDays: cycleEntries.where((entry) => entry.hasBleeding).length,
      otherDays: cycleEntries.where((entry) => !entry.hasBleeding).length,
      mealMatchedDays: _matchedDays(cycleByDate, mealEnergy),
      workoutMatchedDays: _matchedDays(cycleByDate, workoutMinutes),
      healthMatchedDays: {
        ...sleepHours.keys.where(cycleByDate.containsKey),
        ...restingHeartRate.keys.where(cycleByDate.containsKey),
      }.length,
      comparisons: List<CycleCorrelationComparison>.unmodifiable(comparisons),
    );
  }

  CycleCorrelationComparison? _comparison(
    CycleCorrelationMetric metric,
    String unit,
    Map<String, CycleEntry> cycleByDate,
    Map<String, double> dailyValues,
  ) {
    final bleeding = <double>[];
    final other = <double>[];
    for (final entry in dailyValues.entries) {
      final cycle = cycleByDate[entry.key];
      if (cycle == null || !entry.value.isFinite) continue;
      (cycle.hasBleeding ? bleeding : other).add(entry.value);
    }
    if (bleeding.length < 2 || other.length < 2) return null;
    return CycleCorrelationComparison(
      metric: metric,
      bleedingAverage: _average(bleeding),
      otherAverage: _average(other),
      bleedingDays: bleeding.length,
      otherDays: other.length,
      unit: unit,
    );
  }

  int _matchedDays(
    Map<String, CycleEntry> cycleByDate,
    Map<String, double> values,
  ) => values.keys.where(cycleByDate.containsKey).length;

  double _average(List<double> values) =>
      values.reduce((left, right) => left + right) / values.length;

  double? _mealEnergy(Meal meal) {
    final quickEnergy = meal.quickNutrition?.energyKcal;
    if (quickEnergy != null && quickEnergy.isFinite) return quickEnergy;
    if (meal.items.isEmpty) return null;
    return meal.items.fold<double>(
      0,
      (sum, item) => sum + item.food.scaled(item.grams).energyKcal,
    );
  }
}

String cycleDateKey(DateTime value) => _dateKey(value);

DateTime? cycleDateFromKey(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final result = DateTime(year, month, day);
  return year >= 2000 && year <= 2100 && _dateKey(result) == value
      ? result
      : null;
}

String _dateKey(DateTime value) {
  final local = value.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

int _calendarDaysBetween(DateTime start, DateTime end) => DateTime.utc(
  end.year,
  end.month,
  end.day,
).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
