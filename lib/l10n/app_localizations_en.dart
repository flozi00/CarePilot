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
}
