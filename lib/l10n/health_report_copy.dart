import '../core/domain/cycle_tracking.dart';
import '../core/domain/models.dart';
import '../core/security/health_report_service.dart';
import 'app_localizations.dart';

/// Adapts generated application localizations to the Flutter-free report core.
///
/// The selected [AppLocalizations] instance is captured before a report is
/// generated, so an export cannot accidentally mix the device's fallback
/// language with the language visible in Settings.
HealthReportCopy healthReportCopy(AppLocalizations l10n) =>
    _LocalizedHealthReportCopy(l10n);

class _LocalizedHealthReportCopy implements HealthReportCopy {
  const _LocalizedHealthReportCopy(this._l10n);

  final AppLocalizations _l10n;

  @override
  HealthReportLocale get locale => switch (_l10n.localeName) {
    'de' => HealthReportLocale.german,
    'en' => HealthReportLocale.english,
    _ => throw StateError(
      'Unsupported CarePilot report locale: ${_l10n.localeName}',
    ),
  };

  @override
  String get rangeTitle => _l10n.healthReportRangeTitle;

  @override
  String get weeklyTitle => _l10n.healthReportWeeklyTitle;

  @override
  String generatedAt(String value) => _l10n.healthReportGeneratedAt(value);

  @override
  String period(String start, String end) =>
      _l10n.healthReportPeriod(start, end);

  @override
  String get wellnessNotice => _l10n.healthReportWellnessNotice;

  @override
  String get profileHeading => _l10n.healthReportProfileHeading;

  @override
  String goal(String value) => _l10n.healthReportGoal(value);

  @override
  String diet(String value) => _l10n.healthReportDiet(value);

  @override
  String activityLevel(String value) => _l10n.healthReportActivityLevel(value);

  @override
  String get rangeNutritionHeading => _l10n.healthReportRangeNutritionHeading;

  @override
  String confirmedMeals(int count) => _l10n.healthReportConfirmedMeals(count);

  @override
  String mealDocumentationDays(int mealDays, int totalDays) =>
      _l10n.healthReportMealDocumentationDays(mealDays, totalDays);

  @override
  String averageProtein(String amount) =>
      _l10n.healthReportAverageProtein(amount);

  @override
  String averageFiber(String amount) => _l10n.healthReportAverageFiber(amount);

  @override
  String averageEnergy(String amount) =>
      _l10n.healthReportAverageEnergy(amount);

  @override
  String get mealsBySlotHeading => _l10n.healthReportMealsBySlotHeading;

  @override
  String get mealsByWeekdayHeading => _l10n.healthReportMealsByWeekdayHeading;

  @override
  String estimatedFoodLimitation(int count) =>
      _l10n.healthReportEstimatedFoodLimitation(count);

  @override
  String quickNutritionLimitation(int count) =>
      _l10n.healthReportQuickNutritionLimitation(count);

  @override
  String get medicationsHeading => _l10n.healthReportMedicationsHeading;

  @override
  String get noEntries => _l10n.healthReportNoEntries;

  @override
  String medicationEntry(String name, String ingredients, String schedule) =>
      _l10n.healthReportMedicationEntry(name, ingredients, schedule);

  @override
  String get rangeObservationsHeading =>
      _l10n.healthReportRangeObservationsHeading;

  @override
  String get weeklyObservationsHeading =>
      _l10n.healthReportWeeklyObservationsHeading;

  @override
  String observationEntry(String dateTime, int severity, String text) =>
      _l10n.healthReportObservationEntry(dateTime, severity, text);

  @override
  String get rangeWorkoutsHeading => _l10n.healthReportRangeWorkoutsHeading;

  @override
  String get weeklyWorkoutsHeading => _l10n.healthReportWeeklyWorkoutsHeading;

  @override
  String workoutEntry(
    String dateTime,
    String type,
    int durationMinutes,
    int perceivedExertion,
  ) => _l10n.healthReportWorkoutEntry(
    dateTime,
    type,
    durationMinutes,
    perceivedExertion,
  );

  @override
  String get rangeLabsHeading => _l10n.healthReportRangeLabsHeading;

  @override
  String get weeklyLabsHeading => _l10n.healthReportWeeklyLabsHeading;

  @override
  String labEntry(
    String date,
    String testName,
    String value,
    String unit,
    String range,
    String source,
  ) => _l10n.healthReportLabEntry(date, testName, value, unit, range, source);

  @override
  String get bodyMeasurementsHeading =>
      _l10n.healthReportBodyMeasurementsHeading;

  @override
  String bodyMeasurementEntry(String date, String type, String centimeters) =>
      _l10n.healthReportBodyMeasurementEntry(date, type, centimeters);

  @override
  String get rangeCycleHeading => _l10n.healthReportRangeCycleHeading;

  @override
  String cycleEntry(
    String date,
    String flow,
    String symptoms,
    String symptomIntensity,
    String notes,
  ) => _l10n.healthReportCycleEntry(
    date,
    flow,
    symptoms,
    symptomIntensity,
    notes,
  );

  @override
  String menstrualFlow(MenstrualFlow flow) => switch (flow) {
    MenstrualFlow.none => _l10n.cycleFlowNone,
    MenstrualFlow.spotting => _l10n.cycleFlowSpotting,
    MenstrualFlow.light => _l10n.cycleFlowLight,
    MenstrualFlow.medium => _l10n.cycleFlowMedium,
    MenstrualFlow.heavy => _l10n.cycleFlowHeavy,
  };

  @override
  String cycleSymptom(CycleSymptom symptom) => switch (symptom) {
    CycleSymptom.cramps => _l10n.cycleSymptomCramps,
    CycleSymptom.headache => _l10n.cycleSymptomHeadache,
    CycleSymptom.bloating => _l10n.cycleSymptomBloating,
    CycleSymptom.fatigue => _l10n.cycleSymptomFatigue,
    CycleSymptom.moodChanges => _l10n.cycleSymptomMoodChanges,
    CycleSymptom.breastTenderness => _l10n.cycleSymptomBreastTenderness,
    CycleSymptom.acne => _l10n.cycleSymptomAcne,
    CycleSymptom.cravings => _l10n.cycleSymptomCravings,
  };

  @override
  String get localShareNotice => _l10n.healthReportLocalShareNotice;

  @override
  String get recentSevenDaysHeading => _l10n.healthReportRecentSevenDaysHeading;

  @override
  String weeklyProtein(String amount) =>
      _l10n.healthReportWeeklyProtein(amount);

  @override
  String weeklyFiber(String amount) => _l10n.healthReportWeeklyFiber(amount);

  @override
  String weeklyMealDays(int count) => _l10n.healthReportWeeklyMealDays(count);

  @override
  String get incompleteFoodBackedMealsLimitation =>
      _l10n.trendLimitationIncompleteMeals;

  @override
  String weeklyAdherence(String value) =>
      _l10n.healthReportWeeklyAdherence(value);

  @override
  String get adherenceNotAssessable => _l10n.healthReportAdherenceNotAssessable;

  @override
  String get limitationsHeading => _l10n.healthReportLimitationsHeading;

  @override
  String mealSlot(MealSlot? slot) => switch (slot) {
    MealSlot.breakfast => _l10n.healthReportSlotBreakfast,
    MealSlot.lunch => _l10n.healthReportSlotLunch,
    MealSlot.dinner => _l10n.healthReportSlotDinner,
    MealSlot.snacks => _l10n.healthReportSlotSnacks,
    MealSlot.other => _l10n.healthReportSlotOther,
    null => _l10n.healthReportSlotNone,
  };

  @override
  String weekday(int weekday) => switch (weekday) {
    DateTime.monday => _l10n.healthReportWeekdayMonday,
    DateTime.tuesday => _l10n.healthReportWeekdayTuesday,
    DateTime.wednesday => _l10n.healthReportWeekdayWednesday,
    DateTime.thursday => _l10n.healthReportWeekdayThursday,
    DateTime.friday => _l10n.healthReportWeekdayFriday,
    DateTime.saturday => _l10n.healthReportWeekdaySaturday,
    DateTime.sunday => _l10n.healthReportWeekdaySunday,
    _ => throw ArgumentError.value(weekday, 'weekday', 'must be 1 through 7'),
  };

  @override
  String workoutType(WorkoutType type) => switch (type) {
    WorkoutType.strength => _l10n.workoutTypeStrength,
    WorkoutType.cardio => _l10n.workoutTypeCardio,
    WorkoutType.mobility => _l10n.workoutTypeMobility,
    WorkoutType.walk => _l10n.workoutTypeWalk,
    WorkoutType.sport => _l10n.workoutTypeSport,
  };

  @override
  String bodyMeasurementType(BodyMeasurementType type) => switch (type) {
    BodyMeasurementType.waist => _l10n.bodyMeasurementWaist,
    BodyMeasurementType.hip => _l10n.bodyMeasurementHip,
    BodyMeasurementType.chest => _l10n.bodyMeasurementChest,
    BodyMeasurementType.upperArm => _l10n.bodyMeasurementUpperArm,
    BodyMeasurementType.thigh => _l10n.bodyMeasurementThigh,
  };

  @override
  String get noLaboratoryRange => _l10n.healthReportNoLaboratoryRange;

  @override
  String laboratoryRange(String minimum, String maximum, String unit) =>
      _l10n.healthReportLaboratoryRange(minimum, maximum, unit);

  @override
  String get notSpecified => _l10n.healthReportNotSpecified;
}
