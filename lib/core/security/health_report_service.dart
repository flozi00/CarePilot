import 'package:intl/intl.dart';

import '../domain/cycle_tracking.dart';
import '../domain/models.dart';

/// Supported report languages. The presentation layer selects one from the
/// app's generated localizations before asking the application layer to build
/// a report.
enum HealthReportLocale { german, english }

/// Localized report copy supplied by the presentation layer.
///
/// Keeping this interface in the core makes report generation testable without
/// Flutter, while keeping all user-facing copy in the application's ARB files.
abstract interface class HealthReportCopy {
  HealthReportLocale get locale;

  String get rangeTitle;
  String get weeklyTitle;
  String generatedAt(String value);
  String period(String start, String end);
  String get wellnessNotice;
  String get profileHeading;
  String goal(String value);
  String diet(String value);
  String activityLevel(String value);

  String get rangeNutritionHeading;
  String confirmedMeals(int count);
  String mealDocumentationDays(int mealDays, int totalDays);
  String averageProtein(String amount);
  String averageFiber(String amount);
  String averageEnergy(String amount);
  String get mealsBySlotHeading;
  String get mealsByWeekdayHeading;
  String estimatedFoodLimitation(int count);
  String quickNutritionLimitation(int count);

  String get medicationsHeading;
  String get noEntries;
  String medicationEntry(String name, String ingredients, String schedule);
  String get rangeObservationsHeading;
  String get weeklyObservationsHeading;
  String observationEntry(String dateTime, int severity, String text);
  String get rangeWorkoutsHeading;
  String get weeklyWorkoutsHeading;
  String workoutEntry(
    String dateTime,
    String type,
    int durationMinutes,
    int perceivedExertion,
  );
  String get rangeLabsHeading;
  String get weeklyLabsHeading;
  String labEntry(
    String date,
    String testName,
    String value,
    String unit,
    String range,
    String source,
  );
  String get bodyMeasurementsHeading;
  String bodyMeasurementEntry(String date, String type, String centimeters);
  String get rangeCycleHeading;
  String cycleEntry(
    String date,
    String flow,
    String symptoms,
    String symptomIntensity,
    String notes,
  );
  String menstrualFlow(MenstrualFlow flow);
  String cycleSymptom(CycleSymptom symptom);
  String get localShareNotice;

  String get recentSevenDaysHeading;
  String weeklyProtein(String amount);
  String weeklyFiber(String amount);
  String weeklyMealDays(int count);
  String get incompleteFoodBackedMealsLimitation;
  String weeklyAdherence(String value);
  String get adherenceNotAssessable;
  String get limitationsHeading;

  String mealSlot(MealSlot? slot);
  String weekday(int weekday);
  String workoutType(WorkoutType type);
  String bodyMeasurementType(BodyMeasurementType type);
  String get noLaboratoryRange;
  String laboratoryRange(String minimum, String maximum, String unit);
  String get notSpecified;
}

class HealthReportService {
  const HealthReportService();

  // Weekly reports historically stored this internal German marker. Translate
  // it at the export boundary so a selected report locale is never mixed with
  // the repository's implementation language.
  static const _legacyIncompleteFoodMealsLimitation =
      'Nicht alle Tage enthalten vollständige Mahlzeiten';

  /// Builds a user-selected local report. It reports only recorded facts and
  /// data gaps; it does not infer causes, diagnose, or make treatment advice.
  String buildRange({
    required HealthReportCopy copy,
    required UserProfile profile,
    required DateTime start,
    required DateTime endExclusive,
    required NutritionSummary nutrition,
    required List<Meal> meals,
    required List<Medication> medications,
    required List<MedicationObservation> observations,
    required List<ManualWorkout> workouts,
    required List<LabResult> labResults,
    List<BodyMeasurement> bodyMeasurements = const [],
    List<CycleEntry> cycleEntries = const [],
    DateTime? generatedAt,
  }) {
    final localStart = _dayStart(start);
    final localEnd = _dayStart(endExclusive);
    final dayCount = localEnd.difference(localStart).inDays;
    if (dayCount < 1 || dayCount > 366) {
      throw ArgumentError('Report range must be between 1 and 366 days');
    }
    final formatter = _ReportFormatter(copy);
    final now = (generatedAt ?? DateTime.now()).toLocal();
    final documentedMeals = meals
        .where((meal) => meal.isQuickNutrition || meal.items.isNotEmpty)
        .toList(growable: false);
    final foodBackedMeals = documentedMeals
        .where((meal) => meal.items.isNotEmpty)
        .toList(growable: false);
    final mealDays = documentedMeals
        .map((meal) => _dayStart(meal.eatenAt))
        .toSet()
        .length;
    final bySlot = <MealSlot?, int>{};
    final byWeekday = <int, int>{};
    for (final meal in foodBackedMeals) {
      bySlot.update(meal.slot, (count) => count + 1, ifAbsent: () => 1);
      byWeekday.update(
        meal.eatenAt.weekday,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final buffer = StringBuffer()
      ..writeln(copy.rangeTitle)
      ..writeln(copy.generatedAt(formatter.dateTime(now)))
      ..writeln(
        copy.period(
          formatter.date(localStart),
          formatter.date(_dayOffset(localEnd, -1)),
        ),
      )
      ..writeln()
      ..writeln(copy.wellnessNotice)
      ..writeln()
      ..writeln(copy.profileHeading)
      ..writeln(copy.goal(_normalizeReportField(profile.goal)))
      ..writeln(copy.diet(_normalizeReportField(profile.diet)))
      ..writeln()
      ..writeln(copy.rangeNutritionHeading)
      ..writeln(copy.confirmedMeals(foodBackedMeals.length))
      ..writeln(copy.mealDocumentationDays(mealDays, dayCount));
    if (nutrition.hasCompleteProteinData) {
      buffer.writeln(
        copy.averageProtein(formatter.fixed(nutrition.proteinG / dayCount, 1)),
      );
    }
    if (!nutrition.hasIncompleteNutrientData) {
      buffer.writeln(
        copy.averageFiber(formatter.fixed(nutrition.fiberG / dayCount, 1)),
      );
    }
    if (profile.caloriesVisible && nutrition.hasCompleteEnergyKcalData) {
      buffer.writeln(
        copy.averageEnergy(formatter.fixed(nutrition.energyKcal / dayCount, 0)),
      );
    }
    _writeCounts(buffer, copy.mealsBySlotHeading, {
      for (final entry in bySlot.entries) copy.mealSlot(entry.key): entry.value,
    }, copy);
    _writeCounts(buffer, copy.mealsByWeekdayHeading, {
      for (final entry in byWeekday.entries)
        copy.weekday(entry.key): entry.value,
    }, copy);
    if (nutrition.estimatedItems > 0) {
      buffer.writeln(copy.estimatedFoodLimitation(nutrition.estimatedItems));
    }
    if (nutrition.quickNutritionEntryCount > 0) {
      buffer.writeln(
        copy.quickNutritionLimitation(nutrition.quickNutritionEntryCount),
      );
    }

    _writeMedications(buffer, medications, copy, formatter);
    _writeObservations(
      buffer,
      observations,
      title: copy.rangeObservationsHeading,
      copy: copy,
      formatter: formatter,
    );
    _writeWorkouts(
      buffer,
      workouts,
      title: copy.rangeWorkoutsHeading,
      copy: copy,
      formatter: formatter,
    );
    _writeLabs(
      buffer,
      labResults,
      title: copy.rangeLabsHeading,
      copy: copy,
      formatter: formatter,
    );
    _writeBodyMeasurements(buffer, bodyMeasurements, copy, formatter);
    _writeCycleEntries(buffer, cycleEntries, copy, formatter);
    buffer
      ..writeln()
      ..writeln(copy.localShareNotice);
    return buffer.toString();
  }

  String build({
    required HealthReportCopy copy,
    required UserProfile profile,
    required WeeklyReport weeklyReport,
    required List<Medication> medications,
    required List<MedicationObservation> observations,
    required List<ManualWorkout> workouts,
    required List<LabResult> labResults,
    DateTime? generatedAt,
  }) {
    final formatter = _ReportFormatter(copy);
    final now = (generatedAt ?? DateTime.now()).toLocal();
    final adherence = weeklyReport.adherenceAssessable
        ? '${formatter.fixed(weeklyReport.adherencePercent, 0)} %'
        : copy.adherenceNotAssessable;
    final hasLegacyIncompleteFoodMealsLimitation = weeklyReport.limitations
        .contains(_legacyIncompleteFoodMealsLimitation);
    final hasIncompleteFoodMealCoverage =
        weeklyReport.foodBackedMealDays < 7 ||
        hasLegacyIncompleteFoodMealsLimitation;
    final buffer = StringBuffer()
      ..writeln(copy.weeklyTitle)
      ..writeln(copy.generatedAt(formatter.dateTime(now)))
      ..writeln()
      ..writeln(copy.wellnessNotice)
      ..writeln()
      ..writeln(copy.profileHeading)
      ..writeln(copy.goal(_normalizeReportField(profile.goal)))
      ..writeln(copy.diet(_normalizeReportField(profile.diet)))
      ..writeln(
        copy.activityLevel(_normalizeReportField(profile.activityLevel)),
      )
      ..writeln()
      ..writeln(copy.recentSevenDaysHeading)
      ..writeln(
        copy.period(
          formatter.date(weeklyReport.start),
          formatter.date(weeklyReport.end),
        ),
      );
    if (weeklyReport.hasCompleteProteinData) {
      buffer.writeln(
        copy.weeklyProtein(formatter.fixed(weeklyReport.averageProtein, 1)),
      );
    }
    if (weeklyReport.hasCompleteFiberData) {
      buffer.writeln(
        copy.weeklyFiber(formatter.fixed(weeklyReport.averageFiber, 1)),
      );
    }
    buffer
      ..writeln(copy.weeklyMealDays(weeklyReport.mealDays))
      ..writeln(copy.weeklyAdherence(adherence));
    if (weeklyReport.quickNutritionEntryCount > 0 ||
        hasIncompleteFoodMealCoverage ||
        weeklyReport.limitations.isNotEmpty) {
      buffer.writeln(copy.limitationsHeading);
      if (weeklyReport.quickNutritionEntryCount > 0) {
        buffer.writeln(
          '- ${copy.quickNutritionLimitation(weeklyReport.quickNutritionEntryCount)}',
        );
      }
      if (hasIncompleteFoodMealCoverage) {
        buffer.writeln('- ${copy.incompleteFoodBackedMealsLimitation}');
      }
      for (final limitation in weeklyReport.limitations) {
        if (limitation == _legacyIncompleteFoodMealsLimitation) continue;
        buffer.writeln('- ${_normalizeReportField(limitation)}');
      }
    }

    _writeMedications(buffer, medications, copy, formatter);
    _writeObservations(
      buffer,
      observations,
      title: copy.weeklyObservationsHeading,
      copy: copy,
      formatter: formatter,
    );
    _writeWorkouts(
      buffer,
      workouts,
      title: copy.weeklyWorkoutsHeading,
      copy: copy,
      formatter: formatter,
    );
    _writeLabs(
      buffer,
      labResults,
      title: copy.weeklyLabsHeading,
      copy: copy,
      formatter: formatter,
    );
    buffer
      ..writeln()
      ..writeln(copy.localShareNotice);
    return buffer.toString();
  }

  /// Normalizes user-controlled text before embedding it in a line-oriented
  /// plain-text report.
  ///
  /// C0/C1 controls, Unicode bidirectional or directional formatting controls,
  /// and other invisible format characters are replaced with ordinary
  /// whitespace and are never emitted. Remaining whitespace is collapsed to
  /// one ASCII space. This preserves printable Unicode text while preventing a
  /// field from adding report lines or visually reordering adjacent report
  /// content.
  String _normalizeReportField(String value) {
    final normalized = StringBuffer();
    var pendingSpace = false;
    for (final codePoint in value.runes) {
      if (_isUnsafeReportControl(codePoint) || _isReportWhitespace(codePoint)) {
        pendingSpace = normalized.length > 0;
        continue;
      }
      if (pendingSpace) {
        normalized.write(' ');
        pendingSpace = false;
      }
      normalized.writeCharCode(codePoint);
    }
    return normalized.toString();
  }

  bool _isUnsafeReportControl(int codePoint) =>
      (codePoint >= 0x00 && codePoint <= 0x1f) ||
      (codePoint >= 0x7f && codePoint <= 0x9f) ||
      codePoint == 0x061c ||
      (codePoint >= 0x200b && codePoint <= 0x200d) ||
      (codePoint >= 0x200e && codePoint <= 0x200f) ||
      (codePoint >= 0x202a && codePoint <= 0x202e) ||
      (codePoint >= 0x2066 && codePoint <= 0x206f) ||
      codePoint == 0xfeff;

  bool _isReportWhitespace(int codePoint) =>
      codePoint == 0x20 ||
      codePoint == 0x00a0 ||
      codePoint == 0x1680 ||
      (codePoint >= 0x2000 && codePoint <= 0x200a) ||
      codePoint == 0x2028 ||
      codePoint == 0x2029 ||
      codePoint == 0x202f ||
      codePoint == 0x205f ||
      codePoint == 0x3000;

  DateTime _dayStart(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  DateTime _dayOffset(DateTime day, int offset) =>
      DateTime(day.year, day.month, day.day + offset);

  void _writeCounts(
    StringBuffer buffer,
    String title,
    Map<String, int> values,
    HealthReportCopy copy,
  ) {
    buffer.writeln(title);
    if (values.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final entry
        in values.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      buffer.writeln('- ${_normalizeReportField(entry.key)}: ${entry.value}');
    }
  }

  void _writeMedications(
    StringBuffer buffer,
    List<Medication> medications,
    HealthReportCopy copy,
    _ReportFormatter formatter,
  ) {
    buffer
      ..writeln()
      ..writeln(copy.medicationsHeading);
    if (medications.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final medication in medications.take(100)) {
      final ingredients = medication.ingredients
          .map(
            (value) =>
                '${_normalizeReportField(value.name)} ${formatter.number(value.amount)} ${_normalizeReportField(value.unit)}',
          )
          .join(', ');
      buffer.writeln(
        copy.medicationEntry(
          _normalizeReportField(medication.name),
          ingredients,
          medication.scheduleLabel,
        ),
      );
    }
  }

  void _writeObservations(
    StringBuffer buffer,
    List<MedicationObservation> observations, {
    required String title,
    required HealthReportCopy copy,
    required _ReportFormatter formatter,
  }) {
    buffer
      ..writeln()
      ..writeln(title);
    if (observations.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final observation in observations.take(100)) {
      buffer.writeln(
        copy.observationEntry(
          formatter.dateTime(observation.recordedAt),
          observation.severity,
          _normalizeReportField(observation.text),
        ),
      );
    }
  }

  void _writeWorkouts(
    StringBuffer buffer,
    List<ManualWorkout> workouts, {
    required String title,
    required HealthReportCopy copy,
    required _ReportFormatter formatter,
  }) {
    buffer
      ..writeln()
      ..writeln(title);
    if (workouts.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final workout in workouts.take(100)) {
      buffer.writeln(
        copy.workoutEntry(
          formatter.dateTime(workout.startedAt),
          copy.workoutType(workout.type),
          workout.durationMinutes,
          workout.perceivedExertion,
        ),
      );
    }
  }

  void _writeLabs(
    StringBuffer buffer,
    List<LabResult> labResults, {
    required String title,
    required HealthReportCopy copy,
    required _ReportFormatter formatter,
  }) {
    buffer
      ..writeln()
      ..writeln(title);
    if (labResults.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final result in labResults.take(250)) {
      buffer.writeln(
        copy.labEntry(
          formatter.date(result.collectedAt),
          _normalizeReportField(result.testName),
          formatter.number(result.value),
          _normalizeReportField(result.unit),
          _labRange(result, copy, formatter),
          _normalizeReportField(result.source),
        ),
      );
    }
  }

  void _writeBodyMeasurements(
    StringBuffer buffer,
    List<BodyMeasurement> measurements,
    HealthReportCopy copy,
    _ReportFormatter formatter,
  ) {
    buffer
      ..writeln()
      ..writeln(copy.bodyMeasurementsHeading);
    if (measurements.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final measurement in measurements.take(250)) {
      buffer.writeln(
        copy.bodyMeasurementEntry(
          formatter.date(measurement.recordedAt),
          copy.bodyMeasurementType(measurement.type),
          formatter.fixed(measurement.centimeters, 1),
        ),
      );
    }
  }

  void _writeCycleEntries(
    StringBuffer buffer,
    List<CycleEntry> entries,
    HealthReportCopy copy,
    _ReportFormatter formatter,
  ) {
    buffer
      ..writeln()
      ..writeln(copy.rangeCycleHeading);
    if (entries.isEmpty) {
      buffer.writeln(copy.noEntries);
      return;
    }
    for (final entry in entries.take(366)) {
      final symptoms = (entry.symptoms.map(copy.cycleSymptom).toList()..sort())
          .join(', ');
      buffer.writeln(
        copy.cycleEntry(
          formatter.date(entry.date),
          copy.menstrualFlow(entry.flow),
          symptoms.isEmpty ? copy.notSpecified : symptoms,
          entry.symptomIntensity == null
              ? copy.notSpecified
              : '${entry.symptomIntensity}/5',
          entry.notes == null
              ? copy.notSpecified
              : _normalizeReportField(entry.notes!),
        ),
      );
    }
  }

  String _labRange(
    LabResult result,
    HealthReportCopy copy,
    _ReportFormatter formatter,
  ) {
    if (result.referenceMinimum == null && result.referenceMaximum == null) {
      return copy.noLaboratoryRange;
    }
    return copy.laboratoryRange(
      result.referenceMinimum == null
          ? copy.notSpecified
          : formatter.number(result.referenceMinimum!),
      result.referenceMaximum == null
          ? copy.notSpecified
          : formatter.number(result.referenceMaximum!),
      _normalizeReportField(result.unit),
    );
  }
}

class _ReportFormatter {
  _ReportFormatter(this.copy);

  final HealthReportCopy copy;

  String get _locale => switch (copy.locale) {
    HealthReportLocale.german => 'de',
    HealthReportLocale.english => 'en',
  };

  /// Formats dates without relying on mutable, app-wide date-symbol
  /// initialization. This keeps the core report service deterministic in
  /// isolates, tests, and non-widget callers.
  String date(DateTime value) {
    final local = value.toLocal();
    return switch (copy.locale) {
      HealthReportLocale.german =>
        '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}.${local.year}',
      HealthReportLocale.english => '${local.month}/${local.day}/${local.year}',
    };
  }

  String dateTime(DateTime value) {
    final local = value.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '${date(local)} $time';
  }

  String fixed(double value, int digits) {
    _requireFinite(value);
    return NumberFormat.decimalPatternDigits(
      locale: _locale,
      decimalDigits: digits,
    ).format(value);
  }

  String number(double value) {
    _requireFinite(value);
    return NumberFormat.decimalPattern(_locale).format(value);
  }

  void _requireFinite(double value) {
    if (!value.isFinite) {
      throw ArgumentError.value(
        value,
        'report value',
        'Report values must be finite.',
      );
    }
  }
}
