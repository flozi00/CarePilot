// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'CarePilot';

  @override
  String get today => 'Heute';

  @override
  String get capture => 'Erfassen';

  @override
  String get nutrition => 'Ernährung';

  @override
  String get medication => 'Medikation';

  @override
  String get activity => 'Aktivität';

  @override
  String get trends => 'Trends';

  @override
  String get settings => 'Einstellungen';

  @override
  String medicationSafetyPackActive(Object version) {
    return 'Signiertes Regelpaket $version aktiv. Warnungen bleiben fachliche Hinweise und ändern keine Verordnung.';
  }

  @override
  String get medicationSafetyPackUnavailable =>
      'Diese Entwicklungsversion enthält noch keine aktuelle lizenzierte klinische Interaktionsdatenbank. Kombinationen werden deshalb nicht als sicher freigegeben.';

  @override
  String medicationEvidenceSource(Object evidence, Object source) {
    return 'Evidenz: $evidence · Quelle: $source';
  }

  @override
  String medicationReviewedAt(Object date) {
    return 'Fachlich geprüft: $date';
  }

  @override
  String get medicationPlans => 'Einnahmepläne';

  @override
  String get newMedicationPlan => 'Neu';

  @override
  String get noMedicationPlans => 'Noch kein Einnahmeplan angelegt.';

  @override
  String medicationScheduleStatus(Object schedule, Object status) {
    return '$schedule · $status';
  }

  @override
  String get intakeStatusTaken => 'dokumentiert';

  @override
  String get intakeStatusMissed => 'ausgelassen';

  @override
  String get intakeStatusUnknown => 'unklar';

  @override
  String get intakeStatusOpen => 'offen';

  @override
  String get documentedMedicationContext => 'Dokumentierter Kontext';

  @override
  String get medicationPlanInactive =>
      'Plan außerhalb des dokumentierten Zeitraums';

  @override
  String get medicationPlanInactiveDetail =>
      'Für diesen Plan werden keine neuen Erinnerungen geplant.';

  @override
  String medicationObservationDetails(Object recordedAt, int severity) {
    return '$recordedAt · Belastung $severity/5 · keine Kausalitätsaussage';
  }

  @override
  String get intakeTaken => 'Eingenommen';

  @override
  String get intakeMissed => 'Ausgelassen';

  @override
  String get medicationWellbeing => 'Befinden';

  @override
  String get deleteMedicationPlan => 'Plan löschen';

  @override
  String get missedMedicationSafetyNote =>
      'Ausgelassene Einnahmen niemals ohne Packungsangabe oder fachliche Rücksprache nachholen.';

  @override
  String get deleteMedicationPlanQuestion => 'Einnahmeplan löschen?';

  @override
  String get deleteMedicationPlanDetail =>
      'Zugehörige Einnahmeereignisse werden ebenfalls entfernt.';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get addSupplement => 'Supplement eintragen';

  @override
  String get addMedication => 'Medikament eintragen';

  @override
  String get medicationType => 'Medikament';

  @override
  String get supplementType => 'Supplement';

  @override
  String get productTradeName => 'Produkt-/Handelsname';

  @override
  String get activeIngredientsAndDoses => 'Wirkstoffe und Dosen';

  @override
  String get activeIngredientInputHint =>
      'Ein Wirkstoff pro Zeile: Sertralin | 50 | mg';

  @override
  String recognizedIngredients(Object ingredients) {
    return 'Erkannt: $ingredients';
  }

  @override
  String get noAtcCode => 'ohne ATC';

  @override
  String get dosageFormOptional => 'Darreichungsform (optional)';

  @override
  String get dosageFormHint => 'z. B. Tablette';

  @override
  String get prescriberOptional => 'Verordnende Praxis/Person (optional)';

  @override
  String get medicationReasonOptional =>
      'Dokumentierter Einnahmegrund (optional)';

  @override
  String get foodRelatedIntakeNote => 'Hinweis zur Einnahme mit Nahrung';

  @override
  String get foodRelatedIntakeNoteHelp =>
      'Nur nach Beipackzettel oder deinem bestehenden Einnahmeplan eintragen.';

  @override
  String get foodRequirementUnknown => 'Keine Angabe';

  @override
  String get foodRequirementWithFood => 'Mit Nahrung laut Plan';

  @override
  String get foodRequirementIndependent => 'Kein Nahrungshinweis im Plan';

  @override
  String dailyAtTime(Object time) {
    return 'Täglich um $time';
  }

  @override
  String get medicationStartOptional => 'Beginn optional';

  @override
  String medicationStartAt(Object date) {
    return 'Beginn $date';
  }

  @override
  String get medicationEndOptional => 'Ende optional';

  @override
  String medicationEndAt(Object date) {
    return 'Ende $date';
  }

  @override
  String get medicationPlanDisclaimer =>
      'CarePilot dokumentiert deinen hinterlegten Plan. Die App verordnet nichts und empfiehlt keine Dosisänderung oder Nachholung.';

  @override
  String get saveLocally => 'Lokal speichern';

  @override
  String get tooManyIngredients =>
      'Höchstens 20 Wirkstoffe pro Produkt erfassen.';

  @override
  String get ingredientInputFormat =>
      'Bitte jede Zeile als Name | Menge | Einheit eingeben.';

  @override
  String get invalidIngredient =>
      'Wirkstoff, positive Menge und Einheit müssen eindeutig sein.';

  @override
  String get medicationNameAndIngredientRequired =>
      'Produktname und mindestens ein Wirkstoff sind erforderlich.';

  @override
  String get medicationEndBeforeStart =>
      'Das Enddatum darf nicht vor dem Beginn liegen.';

  @override
  String get medicationSaveFailed => 'Lokales Speichern nicht möglich.';

  @override
  String get medicationSafetyCheckBeforeSaving =>
      'Sicherheitsprüfung vor dem Speichern';

  @override
  String get medicationSafetyCheckDetail =>
      'Diese Hinweise werden vor dem Speichern angezeigt. Sie ersetzen keine ärztliche oder pharmazeutische Prüfung und enthalten keine Dosierungsanweisung.';

  @override
  String sourceLabel(Object source) {
    return 'Quelle: $source';
  }

  @override
  String get backToMedicationEntry => 'Zurück zur Eingabe';

  @override
  String get saveLocallyAnyway => 'Trotzdem lokal speichern';

  @override
  String get recordWellbeing => 'Befinden dokumentieren';

  @override
  String get observationOrPossibleSymptom =>
      'Beobachtung oder mögliches Symptom';

  @override
  String subjectiveBurden(int severity) {
    return 'Subjektive Belastung: $severity von 5';
  }

  @override
  String get observationSafetyNote =>
      'Die Zuordnung zu diesem Produkt dokumentiert nur den zeitlichen Kontext und beweist keine Ursache. Bei starken, neuen oder akuten Beschwerden medizinische Hilfe nutzen.';

  @override
  String get save => 'Speichern';
}
