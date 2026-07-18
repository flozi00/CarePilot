// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'CarePilot';

  @override
  String get today => 'Today';

  @override
  String get capture => 'Capture';

  @override
  String get nutrition => 'Nutrition';

  @override
  String get medication => 'Medication';

  @override
  String get activity => 'Activity';

  @override
  String get trends => 'Trends';

  @override
  String get settings => 'Settings';

  @override
  String medicationSafetyPackActive(Object version) {
    return 'Signed rules package $version is active. Warnings remain clinical information and do not change any prescription.';
  }

  @override
  String get medicationSafetyPackUnavailable =>
      'This development version does not yet contain a current, licensed clinical drug-interaction database. Combinations are therefore not cleared as safe.';

  @override
  String medicationEvidenceSource(Object evidence, Object source) {
    return 'Evidence: $evidence · Source: $source';
  }

  @override
  String medicationReviewedAt(Object date) {
    return 'Professionally reviewed: $date';
  }

  @override
  String get medicationPlans => 'Medication plans';

  @override
  String get newMedicationPlan => 'New';

  @override
  String get noMedicationPlans => 'No medication plan has been added yet.';

  @override
  String medicationScheduleStatus(Object schedule, Object status) {
    return '$schedule · $status';
  }

  @override
  String get intakeStatusTaken => 'recorded';

  @override
  String get intakeStatusMissed => 'missed';

  @override
  String get intakeStatusUnknown => 'unknown';

  @override
  String get intakeStatusOpen => 'open';

  @override
  String get documentedMedicationContext => 'Recorded context';

  @override
  String get medicationPlanInactive => 'Plan is outside its recorded period';

  @override
  String get medicationPlanInactiveDetail =>
      'No new reminders are scheduled for this plan.';

  @override
  String medicationObservationDetails(Object recordedAt, int severity) {
    return '$recordedAt · burden $severity/5 · no causal claim';
  }

  @override
  String get intakeTaken => 'Taken';

  @override
  String get intakeMissed => 'Missed';

  @override
  String get medicationWellbeing => 'Wellbeing';

  @override
  String get deleteMedicationPlan => 'Delete plan';

  @override
  String get missedMedicationSafetyNote =>
      'Never make up missed doses without the package information or professional advice.';

  @override
  String get deleteMedicationPlanQuestion => 'Delete medication plan?';

  @override
  String get deleteMedicationPlanDetail =>
      'Related intake events will also be removed.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get addSupplement => 'Add supplement';

  @override
  String get addMedication => 'Add medication';

  @override
  String get medicationType => 'Medication';

  @override
  String get supplementType => 'Supplement';

  @override
  String get productTradeName => 'Product/trade name';

  @override
  String get activeIngredientsAndDoses => 'Active ingredients and doses';

  @override
  String get activeIngredientInputHint =>
      'One active ingredient per line: sertraline | 50 | mg';

  @override
  String recognizedIngredients(Object ingredients) {
    return 'Recognized: $ingredients';
  }

  @override
  String get noAtcCode => 'no ATC';

  @override
  String get dosageFormOptional => 'Dosage form (optional)';

  @override
  String get dosageFormHint => 'e.g. tablet';

  @override
  String get prescriberOptional => 'Prescribing practice/person (optional)';

  @override
  String get medicationReasonOptional =>
      'Documented reason for taking it (optional)';

  @override
  String get foodRelatedIntakeNote => 'Food-related intake note';

  @override
  String get foodRelatedIntakeNoteHelp =>
      'Enter this only from the leaflet or your existing intake plan.';

  @override
  String get foodRequirementUnknown => 'Not specified';

  @override
  String get foodRequirementWithFood => 'With food according to plan';

  @override
  String get foodRequirementIndependent => 'No food note in plan';

  @override
  String dailyAtTime(Object time) {
    return 'Daily at $time';
  }

  @override
  String get medicationStartOptional => 'Start optional';

  @override
  String medicationStartAt(Object date) {
    return 'Start $date';
  }

  @override
  String get medicationEndOptional => 'End optional';

  @override
  String medicationEndAt(Object date) {
    return 'End $date';
  }

  @override
  String get medicationPlanDisclaimer =>
      'CarePilot documents your saved plan. The app does not prescribe anything and does not recommend changing a dose or making up a missed dose.';

  @override
  String get saveLocally => 'Save locally';

  @override
  String get tooManyIngredients =>
      'Record no more than 20 active ingredients per product.';

  @override
  String get ingredientInputFormat =>
      'Enter each line as name | amount | unit.';

  @override
  String get invalidIngredient =>
      'Active ingredient, positive amount, and unit must be unambiguous.';

  @override
  String get medicationNameAndIngredientRequired =>
      'A product name and at least one active ingredient are required.';

  @override
  String get medicationEndBeforeStart =>
      'The end date cannot be before the start date.';

  @override
  String get medicationSaveFailed => 'Could not save locally.';

  @override
  String get medicationSafetyCheckBeforeSaving => 'Safety check before saving';

  @override
  String get medicationSafetyCheckDetail =>
      'These notices are shown before saving. They do not replace a physician\'s or pharmacist\'s review and contain no dosing instruction.';

  @override
  String sourceLabel(Object source) {
    return 'Source: $source';
  }

  @override
  String get backToMedicationEntry => 'Back to entry';

  @override
  String get saveLocallyAnyway => 'Save locally anyway';

  @override
  String get recordWellbeing => 'Record wellbeing';

  @override
  String get observationOrPossibleSymptom => 'Observation or possible symptom';

  @override
  String subjectiveBurden(int severity) {
    return 'Subjective burden: $severity out of 5';
  }

  @override
  String get observationSafetyNote =>
      'The association with this product records only the temporal context and does not prove a cause. Seek medical help for severe, new, or acute symptoms.';

  @override
  String get save => 'Save';

  @override
  String get manualWorkouts => 'Your workouts';

  @override
  String get recordWorkout => 'Record workout';

  @override
  String get noManualWorkouts =>
      'No manual workout has been recorded in the last 14 days.';

  @override
  String workoutSummary(Object dateTime, int duration, int effort) {
    return '$dateTime · $duration min · effort $effort/10';
  }

  @override
  String workoutSetDetails(int repetitions, Object weight) {
    return '$repetitions × $weight kg';
  }

  @override
  String get documentedTrainingVolume => 'Recorded training volume';

  @override
  String workoutTrainingVolumeValue(Object weight) {
    return '$weight kg';
  }

  @override
  String get deleteWorkout => 'Delete workout';

  @override
  String get deviceData => 'Device data';

  @override
  String get healthDataReadOnly =>
      'HealthKit and Health Connect are shared read-only and separately for each data type. CarePilot does not promise real-time or emergency monitoring.';

  @override
  String get whoopIndirectData =>
      'WHOOP data may appear indirectly when WHOOP shares it with HealthKit or Health Connect. Direct WHOOP sign-in is not included in this fully serverless app.';

  @override
  String get syncHealthData => 'Sync health data';

  @override
  String get noHealthData => 'No approved health data has been imported yet.';

  @override
  String healthMetricDetails(int count, Object sources) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canonical values',
      one: '1 canonical value',
    );
    return '$_temp0 · $sources';
  }

  @override
  String get preferredHealthSource => 'Preferred source';

  @override
  String get healthSourceAutomatic => 'Automatic';

  @override
  String get wearableEnergyNutritionNote =>
      'Wearable energy is shown for reference but is not added to the nutrition limit.';

  @override
  String healthSyncImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records imported locally.',
      one: '1 record imported locally.',
    );
    return '$_temp0';
  }

  @override
  String get healthSyncUnavailable =>
      'Could not sync. Check availability and permissions.';

  @override
  String get healthMetricSteps => 'Steps';

  @override
  String get healthMetricWorkouts => 'Workouts';

  @override
  String get healthMetricActiveEnergy => 'Active energy';

  @override
  String get healthMetricSleep => 'Sleep';

  @override
  String get healthMetricHeartRate => 'Heart rate';

  @override
  String get healthMetricRestingHeartRate => 'Resting heart rate';

  @override
  String get healthMetricHrv => 'HRV';

  @override
  String get healthMetricHeight => 'Height';

  @override
  String get healthMetricWeight => 'Weight';

  @override
  String get healthMetricBodyFat => 'Body fat';

  @override
  String get workoutDialogTitle => 'Record workout';

  @override
  String get workoutActivity => 'Activity';

  @override
  String get workoutDurationMinutes => 'Duration (minutes)';

  @override
  String workoutSubjectiveEffort(int effort) {
    return 'Subjective effort: $effort out of 10';
  }

  @override
  String get workoutSetsOptional => 'Sets (optional)';

  @override
  String get workoutSetsHint => 'Squat | 8 | 60\nSquat | 8 | 60';

  @override
  String get workoutSetsHelp => 'One line per set: exercise | repetitions | kg';

  @override
  String get workoutNotesOptional =>
      'How you felt, symptoms, or note (optional)';

  @override
  String get workoutSafetyNote =>
      'Pain or symptoms take priority over an app suggestion. CarePilot does not diagnose injuries.';

  @override
  String get workoutDurationInvalid => 'Enter a plausible duration.';

  @override
  String get workoutTooManySets => 'Record no more than 200 sets.';

  @override
  String get workoutSetsInvalid => 'Enter sets as exercise | repetitions | kg.';

  @override
  String get workoutSaveFailed => 'Could not save workout.';

  @override
  String get workoutTypeStrength => 'Strength training';

  @override
  String get workoutTypeCardio => 'Cardio';

  @override
  String get workoutTypeMobility => 'Mobility';

  @override
  String get workoutTypeWalk => 'Walk';

  @override
  String get workoutTypeSport => 'Sport';

  @override
  String trendsDateRange(Object start, Object end) {
    return '$start – $end';
  }

  @override
  String labResultsAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count laboratory values',
      one: 'Show 1 laboratory value',
      zero: 'Record laboratory values',
    );
    return '$_temp0';
  }

  @override
  String get trendProtein => 'Protein';

  @override
  String get trendFiber => 'Fiber';

  @override
  String trendGramsPerDay(Object grams) {
    return '$grams g/day';
  }

  @override
  String get trendCapturedDays => 'Recorded days';

  @override
  String trendDaysOfSeven(int count) {
    return '$count of 7';
  }

  @override
  String get trendAdherence => 'Adherence';

  @override
  String trendPercent(Object percent) {
    return '$percent%';
  }

  @override
  String get notAssessable => 'not assessable';

  @override
  String get trendPriorities => 'Priorities';

  @override
  String get trendInsufficientData => 'Not enough information to assess';

  @override
  String get trendsDisclaimer =>
      'Trends show associations, not medical causes.';

  @override
  String get recordWeight => 'Record weight';

  @override
  String get weightInKilograms => 'Weight in kg';

  @override
  String get weightInvalid => 'Enter a value between 20 and 500 kg.';

  @override
  String get weightAndBodyData => 'Weight & body data';

  @override
  String get noReliableManualWeight =>
      'No sufficiently reliable, manually confirmed value has been recorded yet.';

  @override
  String weightLatestSummary(Object weight, Object date) {
    return '$weight kg on $date';
  }

  @override
  String weightMovingAverage(int count, Object weight) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Average from $count entries: $weight kg',
      one: 'Average from 1 entry: $weight kg',
    );
    return '$_temp0';
  }

  @override
  String get weightTrendInsufficient =>
      'More manual values are needed for a calm trend description.';

  @override
  String get weightTrendLower =>
      'The more recent manual values are lower in this small sample.';

  @override
  String get weightTrendStable =>
      'The more recent manual values are similar in this small sample.';

  @override
  String get weightTrendHigher =>
      'The more recent manual values are higher in this small sample.';

  @override
  String get addWeight => 'Add';

  @override
  String get bodyMeasurementsOptional => 'Body measurements (optional)';

  @override
  String get noBodyMeasurements =>
      'No measurements recorded yet. Values remain neutral and local.';

  @override
  String get recordMeasurement => 'Measure';

  @override
  String get documentedBodyMeasurements => 'Recorded body measurements';

  @override
  String get noBodyMeasurementsRecorded => 'No measurements are available.';

  @override
  String get deleteMeasurement => 'Delete measurement';

  @override
  String get close => 'Close';

  @override
  String get deleteMeasurementQuestion => 'Delete measurement?';

  @override
  String get deleteMeasurementDetail =>
      'This local measurement will be permanently removed.';

  @override
  String get measurementDeleteFailed => 'Could not delete the measurement.';

  @override
  String get recordBodyMeasurement => 'Record body measurement';

  @override
  String get bodyMeasurementNeutralNote =>
      'An optional local history, not an evaluation of your body or health status.';

  @override
  String get measurementSite => 'Measurement site';

  @override
  String get circumferenceInCentimeters => 'Circumference in cm';

  @override
  String get bodyMeasurementInvalid => 'Enter a value between 20 and 300 cm.';

  @override
  String bodyMeasurementSummary(Object type, Object value) {
    return '$type: $value cm';
  }

  @override
  String get bodyMeasurementWaist => 'Waist';

  @override
  String get bodyMeasurementHip => 'Hip';

  @override
  String get bodyMeasurementChest => 'Chest';

  @override
  String get bodyMeasurementUpperArm => 'Upper arm';

  @override
  String get bodyMeasurementThigh => 'Thigh';

  @override
  String get labResultsTitle => 'Record laboratory values';

  @override
  String get labResultsDisclosure =>
      'CarePilot stores the value you read and the reference range from that specific laboratory. The app does not interpret a diagnosis, transfer ranges between laboratories, or recommend changing treatment.';

  @override
  String get transferLabValue => 'Enter a laboratory value manually';

  @override
  String get noLabResults =>
      'No laboratory values have been recorded locally yet.';

  @override
  String labResultDetails(Object date, Object source, Object range) {
    return '$date · Source: $source$range';
  }

  @override
  String labResultValue(Object value, Object unit) {
    return '$value $unit';
  }

  @override
  String get deleteLabResult => 'Delete value';

  @override
  String get labResultOutsideNote =>
      '“Outside” only means outside the laboratory range you entered. Causes and needed action require professional assessment.';

  @override
  String get transferLabValueTitle => 'Enter laboratory value';

  @override
  String get labResultName => 'Name';

  @override
  String get labResultValueLabel => 'Value';

  @override
  String get labResultUnit => 'Unit';

  @override
  String get labResultMinimumOptional => 'Laboratory minimum (optional)';

  @override
  String get labResultMaximumOptional => 'Laboratory maximum (optional)';

  @override
  String get labResultSource => 'Source/laboratory';

  @override
  String get labResultDefaultSource =>
      'Manually transcribed from laboratory report';

  @override
  String get labResultInvalid => 'Check the value, unit, and laboratory range.';

  @override
  String labResultRange(Object minimum, Object maximum, Object unit) {
    return ' · Laboratory range $minimum–$maximum $unit';
  }

  @override
  String get trendPriorityMoreMealDays => 'Record complete meals on more days';

  @override
  String get trendPriorityProtein => 'Regularly include a protein source';

  @override
  String get trendPriorityFiber => 'Increase fiber and vegetable variety';

  @override
  String get trendPriorityMedication => 'Record intakes more consistently';

  @override
  String get trendPriorityKeepRoutines => 'Maintain existing routines';

  @override
  String get trendLimitationIncompleteMeals =>
      'Not every day contains complete meals';

  @override
  String trendEstimatedFoods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count foods were estimated',
      one: '1 food was estimated',
    );
    return '$_temp0';
  }

  @override
  String get trendLimitationNoMedicationPlans =>
      'No medication plans are available to assess adherence';

  @override
  String get polypharmacyDashboardTitle => 'Medication list at a glance';

  @override
  String get polypharmacyDashboardBoundary =>
      'This overview counts and arranges your recorded information. It does not assess tolerability and provides no dosage or intake instructions.';

  @override
  String get polypharmacyDashboardEmpty =>
      'No complete active medication plans are available for today.';

  @override
  String polypharmacyActivePlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active plans',
      one: '1 active plan',
    );
    return '$_temp0';
  }

  @override
  String polypharmacyActiveIngredientEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active ingredient entries',
      one: '1 active ingredient entry',
    );
    return '$_temp0';
  }

  @override
  String polypharmacyUniqueIngredientNames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count distinct active-ingredient names',
      one: '1 distinct active-ingredient name',
    );
    return '$_temp0';
  }

  @override
  String get polypharmacyByPrescriber => 'By prescriber';

  @override
  String get polypharmacyPrescriberUndocumented => 'Not documented';

  @override
  String get polypharmacyReconciliationList => 'List to review';

  @override
  String get polypharmacyReviewQuestions =>
      'Neutral questions for a pharmacy or appointment';

  @override
  String polypharmacyDuplicateIngredient(Object ingredient, Object plans) {
    return 'The documented active ingredient “$ingredient” appears in more than one active plan: $plans.';
  }

  @override
  String polypharmacySharedClass(Object category, Object ingredients) {
    return 'Multiple documented active ingredients have the same recorded category “$category”: $ingredients.';
  }

  @override
  String polypharmacyListAndMore(Object items, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more',
      one: '1 more',
    );
    return '$items and $_temp0';
  }

  @override
  String get polypharmacyQuestionCurrentList =>
      'Is my current medication list fully and currently documented?';

  @override
  String get polypharmacyQuestionMultiplePrescribers =>
      'Can we review the entries from different prescribers together?';

  @override
  String get polypharmacyQuestionMissingPrescriber =>
      'For which entries should I still add the prescriber?';

  @override
  String get polypharmacyQuestionDuplicateIngredients =>
      'Can we review the active-ingredient names documented more than once on my list together?';

  @override
  String get polypharmacyQuestionSharedClasses =>
      'Can we go through the documented categories on my list together?';

  @override
  String get todayQuestionTitle => 'What makes sense today?';

  @override
  String get todayQuestionSubtitle =>
      'One prioritized action, traceable to your local data.';

  @override
  String get todayMoreOptions => 'More useful options';

  @override
  String get todayBestNextAction => 'Best next action';

  @override
  String get todayAlternative => 'Alternative';

  @override
  String get recommendationWhy => 'Why am I seeing this?';

  @override
  String recommendationSources(Object sources) {
    return 'Sources: $sources';
  }

  @override
  String recommendationLimitations(Object limitations) {
    return 'Limitations: $limitations';
  }

  @override
  String get todayNutrition => 'Nutrition';

  @override
  String todayCalorieRange(Object minimum, Object maximum) {
    return '$minimum–$maximum kcal sensible range';
  }

  @override
  String todayConfirmedMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count confirmed meals',
      one: '1 confirmed meal',
    );
    return '$_temp0';
  }

  @override
  String todayProteinFiber(Object protein, Object fiber) {
    return '$protein g protein · $fiber g fiber';
  }

  @override
  String get todayMedicationSupplements => 'Medication & supplements';

  @override
  String todayActivePlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active plans',
      one: '1 active plan',
    );
    return '$_temp0';
  }

  @override
  String todayIntakesDocumented(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intakes recorded today',
      one: '1 intake recorded today',
      zero: 'No intake recorded today',
    );
    return '$_temp0';
  }

  @override
  String get todaySafetyCheckPending => 'Review pending';

  @override
  String get todayOptionalFastingWindow => 'Optional fasting window';

  @override
  String todayFastingCurrent(Object duration) {
    return 'Fasting window · $duration remaining';
  }

  @override
  String todayFastingNext(Object duration) {
    return 'Next fasting window in $duration';
  }

  @override
  String todayFastingSchedule(
    Object schedule,
    int fastingHours,
    int eatingHours,
  ) {
    return '$schedule · $fastingHours:$eatingHours rhythm';
  }

  @override
  String todayFastingWithFood(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recorded “with food” intake notes in the time window',
      one: '1 recorded “with food” intake note in the time window',
    );
    return '$_temp0';
  }

  @override
  String get todayFastingSafetyNote =>
      'Never change an intake plan because of fasting. Check the leaflet or ask a pharmacist.';

  @override
  String todayFastingUnknownFoodNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count intake plans are in the time window without a food note. Add them only from your existing plans or leaflets.',
      one:
          '1 intake plan is in the time window without a food note. Add it only from your existing plan or leaflet.',
    );
    return '$_temp0';
  }

  @override
  String get todayFastingNeutralNote =>
      'An optional time view, not nutrition or health advice.';

  @override
  String durationHours(int hours) {
    return '$hours h';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get todayPrivateDocumentation => 'Private documentation overview';

  @override
  String get todayDocumentedLocally => 'Documented locally today';

  @override
  String get todayDocumentationOptional => 'Documentation remains optional';

  @override
  String todayDocumentedDays(int count) {
    return '$count of 14 days with a local entry';
  }

  @override
  String todayConsecutiveDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count consecutive days',
      one: '1 consecutive day',
    );
    return '$_temp0';
  }

  @override
  String get todayConsistencyFootnote =>
      'No target, loss, or notifications. This view stays on this device.';

  @override
  String get todayWater => 'Water';

  @override
  String todayWaterDocumented(Object milliliters) {
    return '$milliliters ml recorded today';
  }

  @override
  String get todayWaterNote =>
      'Only confirmed amounts; no individual drinking target is set.';

  @override
  String todayAddWater(int milliliters) {
    return '+$milliliters ml';
  }

  @override
  String get todayWaterSaveFailed => 'Could not save water locally.';

  @override
  String get todayActivityRecovery => 'Activity & recovery';

  @override
  String todaySleepHours(Object hours) {
    return '$hours hours of sleep';
  }

  @override
  String get todayNoSleepData => 'No sleep data yet';

  @override
  String todayStepsImported(Object steps) {
    return '$steps steps imported';
  }

  @override
  String get todayHealthAccessOptional => 'Optionally connect Health access';

  @override
  String get recommendationMedicationTitle => 'Review scheduled intake';

  @override
  String recommendationMedicationDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intakes are',
      one: '1 intake is',
    );
    return 'According to your saved plan, $_temp0 due.';
  }

  @override
  String get recommendationMedicationAction =>
      'Record the intake. If unsure, do not make up or dose it on your own.';

  @override
  String get recommendationQualityTitle => 'Complete today’s information';

  @override
  String get recommendationQualityExplanation =>
      'Confirmed information is still missing for a reliable recommendation today.';

  @override
  String get recommendationQualityAction =>
      'Record your most recent meal or current energy level.';

  @override
  String get recommendationNutritionProtein => 'protein';

  @override
  String get recommendationNutritionFiber => 'fiber';

  @override
  String get recommendationNutritionProteinFiber => 'protein and fiber';

  @override
  String recommendationNutritionTitle(Object nutrients) {
    return 'Add $nutrients thoughtfully';
  }

  @override
  String recommendationNutritionExplanation(Object nutrients) {
    return 'Today’s confirmed meals are mainly below your target range for $nutrients.';
  }

  @override
  String get recommendationNutritionAction =>
      'At your next meal, add a protein or fiber source you already tolerate and confirm the portion.';

  @override
  String get recommendationRecoveryTitle => 'Keep today’s exertion moderate';

  @override
  String get recommendationRecoveryExplanation =>
      'Recorded sleep was under six hours. A single value is not a diagnosis.';

  @override
  String get recommendationRecoveryAction =>
      'Choose an easy walk or mobility instead of high intensity.';

  @override
  String get recommendationTrainingTitle => 'Review training load thoughtfully';

  @override
  String recommendationTrainingExplanation(int minutes, int highEffort) {
    return 'Confirmed sessions over the last three days total $minutes minutes; $highEffort were marked as highly strenuous.';
  }

  @override
  String get recommendationTrainingAction =>
      'Check energy, muscle soreness, and symptoms. If you do not feel recovered, choose an easy session or rest today.';

  @override
  String get recommendationActivityTitle => 'Plan a short movement break';

  @override
  String get recommendationActivityExplanation =>
      'Imported activity so far today is low.';

  @override
  String get recommendationActivityAction =>
      'If it feels good: walk easily for 15–25 minutes.';

  @override
  String get recommendationWorkoutTitle => 'Plan suitable movement';

  @override
  String get recommendationWorkoutExplanation =>
      'The confirmed data show no workout for at least three days.';

  @override
  String get recommendationWorkoutAction =>
      'Choose strength training, 20–30 minutes of easy cardio, or mobility to suit your time and how you feel.';

  @override
  String get recommendationSourceLocalMedicationPlan => 'Local intake plan';

  @override
  String get recommendationSourceDataQuality => 'Local data-quality check';

  @override
  String get recommendationSourceConfirmedMeals => 'Confirmed meals';

  @override
  String get recommendationSourceLocalTargets => 'Local target ranges';

  @override
  String get recommendationSourceImportedSleep => 'Imported sleep duration';

  @override
  String get recommendationSourceManualWorkouts => 'Confirmed manual workouts';

  @override
  String get recommendationSourceImportedSteps => 'Imported steps';

  @override
  String get recommendationLimitNoDosing =>
      'No dosing or treatment recommendation';

  @override
  String get recommendationLimitNoMissingDataConclusion =>
      'No conclusion from missing data';

  @override
  String get recommendationLimitEstimatedFood =>
      'At least one food was estimated';

  @override
  String get recommendationLimitAllergies =>
      'Saved allergies and intolerances take priority in every selection';

  @override
  String get recommendationLimitNoMedicalCause =>
      'No medical cause is inferred';

  @override
  String get recommendationLimitTrainingNotDiagnostic =>
      'Subjective exertion and duration do not replace medical load assessment';

  @override
  String get recommendationLimitInjuriesFirst =>
      'Injuries and symptoms take priority';

  @override
  String get recommendationLimitSymptomsFirst =>
      'Symptoms and injuries take priority';

  @override
  String get recommendationLimitNoCurrentRuleSource =>
      'No current professionally reviewed rule source is available';

  @override
  String get mealEntryReviewChanged =>
      'Profile or product information has changed. Please review the current check again.';

  @override
  String get mealEntryReviewSemanticLabel => 'Check before saving locally';

  @override
  String get mealEntryUnavailableFoodMessage =>
      'At least one selected food has changed or is no longer available. The entry will not be saved.';

  @override
  String get mealEntryUnavailableProfileMessage =>
      'The profile is not loaded or is unavailable. The selected foods will not be saved.';

  @override
  String mealEntrySelectedFoods(Object foods) {
    return 'Selected: $foods';
  }

  @override
  String get mealEntrySafetyBoundary =>
      'This check compares only listed product details and current profile details. It does not confirm whether a food is suitable for you.';

  @override
  String get mealEntryLocalOnlyBoundary =>
      'You can return to edit. If you continue, only a local diary entry is stored; it does not make a suitability or safety decision.';

  @override
  String get mealEntryAcknowledgementTitle => 'Notices read';

  @override
  String get mealEntryAcknowledgementSubtitle =>
      'I want to document this entry locally only.';

  @override
  String get mealEntryBackToEditing => 'Back to editing';

  @override
  String get mealEntryFoodUnavailableTitle => 'Food unavailable';

  @override
  String get mealEntryProfileUnavailableTitle => 'Profile unavailable';

  @override
  String get mealEntryConflictsTitle => 'Profile notices in this entry';

  @override
  String get mealEntryUnclearDataTitle => 'Allergen details incomplete';

  @override
  String get mealEntryProfileNotConfiguredTitle =>
      'No personal check configured';

  @override
  String get mealEntryFoodUnavailableDetail =>
      'This food is no longer available in the current local product data.';

  @override
  String get mealEntryConflictDetailNoTags =>
      'The listed information contains a notice that matches your profile.';

  @override
  String mealEntryConflictDetailTags(Object terms) {
    return 'Matching listed detail: $terms.';
  }

  @override
  String get mealEntryUnclearDetail =>
      'Allergen or trace details are not completely available for this food.';

  @override
  String get mealEntryProfileNotConfiguredDetail =>
      'No relevant allergy or safety information is saved in your profile. An individual check is not possible.';

  @override
  String get mealEntryProfileUnavailableDetail => 'The profile is unavailable.';

  @override
  String get mealEntryNoListedConflictDetail =>
      'No matching listed detail was found.';

  @override
  String mealEntryTraceLabel(Object term) {
    return 'Traces: $term';
  }

  @override
  String get mealEntryCopyYesterdayScopeDescription =>
      'This one-time confirmation applies to all new meals copied from yesterday.';

  @override
  String get reportShareSectionTitle => 'Shareable report';

  @override
  String get textReportShareTitle => 'Share health report';

  @override
  String get textReportShareSubtitle =>
      'Creates a local, unencrypted text file with weekly values, intake plans, observations, workouts, and laboratory results.';

  @override
  String get pdfReportShareTitle => 'Share health report as PDF';

  @override
  String get pdfReportShareSubtitle =>
      'Creates a local, unencrypted PDF for the same selected period. Share it deliberately.';

  @override
  String get csvExportTitle => 'Export CSV data';

  @override
  String get csvExportSubtitle =>
      'Select a period for meals, weight, body measurements, and laboratory results. The files are unencrypted.';

  @override
  String get reportDateRangeHelp => 'Select report period';

  @override
  String get textReportConfirmationTitle => 'Create unencrypted report?';

  @override
  String get pdfReportConfirmationTitle => 'Create unencrypted PDF?';

  @override
  String get textReportShareConsent =>
      'The file contains sensitive health data for the selected period in plain text. The source file is deleted after sharing. On Android, the system share feature can also create a temporary app-cache copy. Before a new CarePilot share, CarePilot removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. You choose the recipient and target app in the next step.';

  @override
  String get pdfReportShareConsent =>
      'The PDF contains sensitive health data for the selected period and is not encrypted. The source file is deleted after sharing. On Android, the system share feature can also create a temporary app-cache copy. Before a new CarePilot share, CarePilot removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. You choose the recipient and target app in the next step.';

  @override
  String get reportGenerateAction => 'Create report';

  @override
  String get pdfReportShareFileTitle => 'CarePilot health report (PDF)';

  @override
  String get textReportShareFileTitle => 'CarePilot health report';

  @override
  String get pdfReportUnsupportedCharacters =>
      'This PDF report contains characters that this local PDF cannot represent without data loss. Share the text report or remove the character from the recorded details.';

  @override
  String get reportNoExportableContents =>
      'The report has no exportable content or is too large.';

  @override
  String get reportShareFailed => 'Could not create or share the report.';

  @override
  String get csvDateRangeHelp => 'Select CSV period';

  @override
  String get csvShareConfirmationTitle => 'Create unencrypted CSV files?';

  @override
  String get csvShareConsent =>
      'The files contain sensitive health data in plain text. The source files are deleted after sharing. On Android, the system share feature can also create a temporary app-cache copy. Before a new CarePilot share, CarePilot removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. You choose the recipient and target app in the next step.';

  @override
  String get csvGenerateAction => 'Create files';

  @override
  String get csvShareFileTitle => 'CarePilot CSV export';

  @override
  String get csvShareFailed => 'Could not create the CSV export.';

  @override
  String get backupSectionTitle => 'Portable, encrypted backup';

  @override
  String get backupExportTitle => 'Export backup';

  @override
  String get backupExportSubtitle =>
      'Argon2id and AES-256-GCM; you choose the destination.';

  @override
  String get backupShareFileTitle => 'Encrypted CarePilot backup';

  @override
  String get backupFilePickerLabel => 'CarePilot backup';

  @override
  String get pdfReportDocumentTitle => 'CarePilot health report';

  @override
  String get pdfReportDocumentSubject =>
      'Locally generated, unencrypted health report';

  @override
  String get pdfReportUnencryptedFileNotice =>
      'Unencrypted file: Share only deliberately. You choose the recipient and target app.';

  @override
  String get sharePrivacyNotice =>
      'Shared health reports are unencrypted files. On Android, the system share feature can also create a temporary app-cache copy. Before a new CarePilot share, CarePilot removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. Encrypted backups remain in the location you choose. Local deletion does not remove copies that have already been exported, shared, or sent to external providers.';

  @override
  String get settingsPrivacyTitle => 'Privacy at a glance';

  @override
  String get settingsPrivacyLocalStorage =>
      'CarePilot has no account, no CarePilot backend, no advertising, and no automatic telemetry. Health data is stored encrypted on this device. System backups of app data are disabled.';

  @override
  String get settingsPrivacyOptionalTransfers =>
      'Only separately enabled features send data: Open Food Facts receives the GTIN barcode and technically required network metadata for a query you start. A self-configured AI endpoint receives the selected food image, limited OCR text, the model name, and the API key in the authorization header only after a preview and confirmation. The key is stored securely on the device and is not included in CarePilot backups. Profile, medication, laboratory, and wearable data are not included. Retention, training, transfer, and security are governed by the conditions of the respective independent provider.';

  @override
  String get settingsPrivacyBuildNotice =>
      'Official or modified builds must provide their own reachable privacy policy and responsible contact point.';

  @override
  String get healthReportRangeTitle =>
      'CarePilot - locally generated period report';

  @override
  String get healthReportWeeklyTitle =>
      'CarePilot - locally generated health report';

  @override
  String healthReportGeneratedAt(Object value) {
    return 'Created: $value';
  }

  @override
  String healthReportPeriod(Object start, Object end) {
    return 'Period: $start to $end';
  }

  @override
  String get healthReportWellnessNotice =>
      'Note: Wellness documentation, not a diagnosis or treatment recommendation. Values and associations require professional review.';

  @override
  String get healthReportProfileHeading => 'PROFILE';

  @override
  String healthReportGoal(Object value) {
    return 'Goal: $value';
  }

  @override
  String healthReportDiet(Object value) {
    return 'Diet: $value';
  }

  @override
  String healthReportActivityLevel(Object value) {
    return 'Activity level: $value';
  }

  @override
  String get healthReportRangeNutritionHeading => 'NUTRITION FOR THE PERIOD';

  @override
  String healthReportConfirmedMeals(int count) {
    return 'Confirmed meals: $count';
  }

  @override
  String healthReportMealDocumentationDays(int mealDays, int totalDays) {
    return 'Days with meal documentation: $mealDays/$totalDays';
  }

  @override
  String healthReportAverageProtein(Object amount) {
    return 'Average protein: $amount g/day';
  }

  @override
  String healthReportAverageFiber(Object amount) {
    return 'Average fibre: $amount g/day';
  }

  @override
  String healthReportAverageEnergy(Object amount) {
    return 'Average energy: $amount kcal/day';
  }

  @override
  String get healthReportMealsBySlotHeading => 'MEALS BY TIME SLOT';

  @override
  String get healthReportMealsByWeekdayHeading => 'MEALS BY WEEKDAY';

  @override
  String healthReportEstimatedFoodLimitation(int count) {
    return 'Limitation: $count food values were marked as estimated.';
  }

  @override
  String get healthReportMedicationsHeading => 'MEDICATIONS AND SUPPLEMENTS';

  @override
  String get healthReportNoEntries => 'No entries.';

  @override
  String healthReportMedicationEntry(
    Object name,
    Object ingredients,
    Object schedule,
  ) {
    return '- $name: $ingredients; Schedule $schedule';
  }

  @override
  String get healthReportRangeObservationsHeading =>
      'DOCUMENTED OBSERVATIONS FOR THE PERIOD';

  @override
  String get healthReportWeeklyObservationsHeading => 'DOCUMENTED OBSERVATIONS';

  @override
  String healthReportObservationEntry(
    Object dateTime,
    int severity,
    Object text,
  ) {
    return '- $dateTime; severity $severity/5: $text (no causal statement)';
  }

  @override
  String get healthReportRangeWorkoutsHeading =>
      'MANUAL WORKOUTS FOR THE PERIOD';

  @override
  String get healthReportWeeklyWorkoutsHeading =>
      'MANUAL WORKOUTS, LAST 14 DAYS';

  @override
  String healthReportWorkoutEntry(
    Object dateTime,
    Object type,
    int durationMinutes,
    int perceivedExertion,
  ) {
    return '- $dateTime; $type; $durationMinutes min; RPE $perceivedExertion/10';
  }

  @override
  String get healthReportRangeLabsHeading =>
      'MANUALLY RECORDED LAB RESULTS FOR THE PERIOD';

  @override
  String get healthReportWeeklyLabsHeading => 'MANUALLY RECORDED LAB RESULTS';

  @override
  String healthReportLabEntry(
    Object date,
    Object testName,
    Object value,
    Object unit,
    Object range,
    Object source,
  ) {
    return '- $date; $testName: $value $unit; $range; Source $source';
  }

  @override
  String get healthReportBodyMeasurementsHeading =>
      'BODY MEASUREMENTS FOR THE PERIOD';

  @override
  String healthReportBodyMeasurementEntry(
    Object date,
    Object type,
    Object centimeters,
  ) {
    return '- $date; $type: $centimeters cm';
  }

  @override
  String get healthReportLocalShareNotice =>
      'This report was deliberately generated as unencrypted text for a share started by the user.';

  @override
  String get healthReportRecentSevenDaysHeading => 'LAST 7 DAYS';

  @override
  String healthReportWeeklyProtein(Object amount) {
    return 'Protein: $amount g/day';
  }

  @override
  String healthReportWeeklyFiber(Object amount) {
    return 'Fibre: $amount g/day';
  }

  @override
  String healthReportWeeklyMealDays(int count) {
    return 'Recorded meal days: $count/7';
  }

  @override
  String healthReportWeeklyAdherence(Object value) {
    return 'Documented intake adherence: $value';
  }

  @override
  String get healthReportAdherenceNotAssessable => 'not assessable';

  @override
  String get healthReportLimitationsHeading => 'Limitations:';

  @override
  String get healthReportNoLaboratoryRange => 'no laboratory range recorded';

  @override
  String healthReportLaboratoryRange(
    Object minimum,
    Object maximum,
    Object unit,
  ) {
    return 'Laboratory range $minimum to $maximum $unit';
  }

  @override
  String get healthReportNotSpecified => 'not specified';

  @override
  String get healthReportSlotBreakfast => 'Breakfast';

  @override
  String get healthReportSlotLunch => 'Lunch';

  @override
  String get healthReportSlotDinner => 'Dinner';

  @override
  String get healthReportSlotSnacks => 'Snacks';

  @override
  String get healthReportSlotOther => 'Other';

  @override
  String get healthReportSlotNone => 'No time slot';

  @override
  String get healthReportWeekdayMonday => 'Monday';

  @override
  String get healthReportWeekdayTuesday => 'Tuesday';

  @override
  String get healthReportWeekdayWednesday => 'Wednesday';

  @override
  String get healthReportWeekdayThursday => 'Thursday';

  @override
  String get healthReportWeekdayFriday => 'Friday';

  @override
  String get healthReportWeekdaySaturday => 'Saturday';

  @override
  String get healthReportWeekdaySunday => 'Sunday';
}
