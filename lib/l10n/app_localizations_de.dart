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

  @override
  String get manualWorkouts => 'Eigene Workouts';

  @override
  String get recordWorkout => 'Workout erfassen';

  @override
  String get noManualWorkouts =>
      'Noch kein manuelles Workout in den letzten 14 Tagen.';

  @override
  String workoutSummary(Object dateTime, int duration, int effort) {
    return '$dateTime · $duration Min. · Anstrengung $effort/10';
  }

  @override
  String workoutSetDetails(int repetitions, Object weight) {
    return '$repetitions × $weight kg';
  }

  @override
  String get documentedTrainingVolume => 'Dokumentiertes Trainingsvolumen';

  @override
  String workoutTrainingVolumeValue(Object weight) {
    return '$weight kg';
  }

  @override
  String get deleteWorkout => 'Workout löschen';

  @override
  String get deviceData => 'Gerätedaten';

  @override
  String get healthDataReadOnly =>
      'HealthKit und Health Connect werden nur lesend und pro Datentyp freigegeben. CarePilot verspricht keine Echtzeit- oder Notfallüberwachung.';

  @override
  String get whoopIndirectData =>
      'WHOOP-Daten können indirekt erscheinen, wenn WHOOP sie an HealthKit oder Health Connect freigibt. Eine direkte WHOOP-Anmeldung ist in der vollständig serverlosen App nicht eingebaut.';

  @override
  String get syncHealthData => 'Health-Daten synchronisieren';

  @override
  String get noHealthData =>
      'Noch keine freigegebenen Gesundheitsdaten importiert.';

  @override
  String healthMetricDetails(int count, Object sources) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kanonische Werte',
      one: '1 kanonischer Wert',
    );
    return '$_temp0 · $sources';
  }

  @override
  String get preferredHealthSource => 'Bevorzugte Quelle';

  @override
  String get healthSourceAutomatic => 'Automatisch';

  @override
  String get wearableEnergyNutritionNote =>
      'Wearable-Energie wird zur Orientierung angezeigt, aber nicht auf das Ernährungslimit aufgeschlagen.';

  @override
  String healthSyncImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Datensätze lokal importiert.',
      one: '1 Datensatz lokal importiert.',
    );
    return '$_temp0';
  }

  @override
  String get healthSyncUnavailable =>
      'Synchronisierung nicht möglich. Bitte Verfügbarkeit und Berechtigungen prüfen.';

  @override
  String get healthMetricSteps => 'Schritte';

  @override
  String get healthMetricWorkouts => 'Workouts';

  @override
  String get healthMetricActiveEnergy => 'Aktive Energie';

  @override
  String get healthMetricSleep => 'Schlaf';

  @override
  String get healthMetricHeartRate => 'Herzfrequenz';

  @override
  String get healthMetricRestingHeartRate => 'Ruhepuls';

  @override
  String get healthMetricHrv => 'HRV';

  @override
  String get healthMetricHeight => 'Größe';

  @override
  String get healthMetricWeight => 'Gewicht';

  @override
  String get healthMetricBodyFat => 'Körperfett';

  @override
  String get workoutDialogTitle => 'Workout dokumentieren';

  @override
  String get workoutActivity => 'Aktivität';

  @override
  String get workoutDurationMinutes => 'Dauer (Minuten)';

  @override
  String workoutSubjectiveEffort(int effort) {
    return 'Subjektive Anstrengung: $effort von 10';
  }

  @override
  String get workoutSetsOptional => 'Sätze (optional)';

  @override
  String get workoutSetsHint => 'Kniebeuge | 8 | 60\nKniebeuge | 8 | 60';

  @override
  String get workoutSetsHelp =>
      'Eine Zeile pro Satz: Übung | Wiederholungen | kg';

  @override
  String get workoutNotesOptional =>
      'Befinden, Beschwerden oder Notiz (optional)';

  @override
  String get workoutSafetyNote =>
      'Schmerzen oder Beschwerden haben Vorrang vor einer App-Empfehlung. CarePilot diagnostiziert keine Verletzung.';

  @override
  String get workoutDurationInvalid => 'Bitte eine plausible Dauer angeben.';

  @override
  String get workoutTooManySets => 'Höchstens 200 Sätze erfassen.';

  @override
  String get workoutSetsInvalid =>
      'Sätze bitte als Übung | Wiederholungen | kg eingeben.';

  @override
  String get workoutSaveFailed => 'Workout konnte nicht gespeichert werden.';

  @override
  String get workoutTypeStrength => 'Krafttraining';

  @override
  String get workoutTypeCardio => 'Ausdauertraining';

  @override
  String get workoutTypeMobility => 'Beweglichkeit';

  @override
  String get workoutTypeWalk => 'Spaziergang';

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
      other: '$count Laborwerte anzeigen',
      one: '1 Laborwert anzeigen',
      zero: 'Laborwerte dokumentieren',
    );
    return '$_temp0';
  }

  @override
  String get trendProtein => 'Protein';

  @override
  String get trendFiber => 'Ballaststoffe';

  @override
  String trendGramsPerDay(Object grams) {
    return '$grams g/Tag';
  }

  @override
  String get trendCapturedDays => 'Erfasste Tage';

  @override
  String trendDaysOfSeven(int count) {
    return '$count von 7';
  }

  @override
  String get trendAdherence => 'Adhärenz';

  @override
  String trendPercent(Object percent) {
    return '$percent %';
  }

  @override
  String get notAssessable => 'nicht beurteilbar';

  @override
  String get trendPriorities => 'Prioritäten';

  @override
  String get trendInsufficientData => 'Nicht ausreichend beurteilbar';

  @override
  String get trendsDisclaimer =>
      'Trends zeigen Zusammenhänge, keine medizinischen Ursachen.';

  @override
  String get recordWeight => 'Gewicht dokumentieren';

  @override
  String get weightInKilograms => 'Gewicht in kg';

  @override
  String get weightInvalid =>
      'Bitte einen Wert zwischen 20 und 500 kg eingeben.';

  @override
  String get weightAndBodyData => 'Gewicht & Körperdaten';

  @override
  String get noReliableManualWeight =>
      'Noch kein ausreichend verlässlicher, manuell bestätigter Wert.';

  @override
  String weightLatestSummary(Object weight, Object date) {
    return '$weight kg am $date';
  }

  @override
  String weightMovingAverage(int count, Object weight) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mittelwert aus $count Einträgen: $weight kg',
      one: 'Mittelwert aus 1 Eintrag: $weight kg',
    );
    return '$_temp0';
  }

  @override
  String get weightTrendInsufficient =>
      'Für eine ruhige Verlaufseinordnung fehlen noch manuelle Werte.';

  @override
  String get weightTrendLower =>
      'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt niedriger.';

  @override
  String get weightTrendStable =>
      'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt ähnlich.';

  @override
  String get weightTrendHigher =>
      'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt höher.';

  @override
  String get addWeight => 'Eintragen';

  @override
  String get bodyMeasurementsOptional => 'Körpermaße (optional)';

  @override
  String get noBodyMeasurements =>
      'Noch keine Maße dokumentiert. Werte bleiben neutral und lokal.';

  @override
  String get recordMeasurement => 'Messen';

  @override
  String get documentedBodyMeasurements => 'Dokumentierte Körpermaße';

  @override
  String get noBodyMeasurementsRecorded => 'Keine Messungen vorhanden.';

  @override
  String get deleteMeasurement => 'Messung löschen';

  @override
  String get close => 'Schließen';

  @override
  String get deleteMeasurementQuestion => 'Messung löschen?';

  @override
  String get deleteMeasurementDetail =>
      'Diese lokale Messung wird dauerhaft entfernt.';

  @override
  String get measurementDeleteFailed =>
      'Die Messung konnte nicht gelöscht werden.';

  @override
  String get recordBodyMeasurement => 'Körpermaß dokumentieren';

  @override
  String get bodyMeasurementNeutralNote =>
      'Optionaler lokaler Verlauf, keine Bewertung deines Körpers oder Gesundheitszustands.';

  @override
  String get measurementSite => 'Messstelle';

  @override
  String get circumferenceInCentimeters => 'Umfang in cm';

  @override
  String get bodyMeasurementInvalid =>
      'Bitte einen Wert zwischen 20 und 300 cm eingeben.';

  @override
  String bodyMeasurementSummary(Object type, Object value) {
    return '$type: $value cm';
  }

  @override
  String get bodyMeasurementWaist => 'Taille';

  @override
  String get bodyMeasurementHip => 'Hüfte';

  @override
  String get bodyMeasurementChest => 'Brustkorb';

  @override
  String get bodyMeasurementUpperArm => 'Oberarm';

  @override
  String get bodyMeasurementThigh => 'Oberschenkel';

  @override
  String get labResultsTitle => 'Laborwerte dokumentieren';

  @override
  String get labResultsDisclosure =>
      'CarePilot speichert den abgelesenen Wert und den Referenzbereich des konkreten Labors. Die App interpretiert keine Diagnose, überträgt keine Bereiche zwischen Laboren und empfiehlt keine Therapieänderung.';

  @override
  String get transferLabValue => 'Wert manuell übertragen';

  @override
  String get noLabResults => 'Noch keine Laborwerte lokal dokumentiert.';

  @override
  String labResultDetails(Object date, Object source, Object range) {
    return '$date · Quelle: $source$range';
  }

  @override
  String labResultValue(Object value, Object unit) {
    return '$value $unit';
  }

  @override
  String get deleteLabResult => 'Wert löschen';

  @override
  String get labResultOutsideNote =>
      '„Außerhalb“ bedeutet nur: außerhalb des von dir eingetragenen Laborbereichs. Ursachen und Handlungsbedarf müssen fachlich beurteilt werden.';

  @override
  String get transferLabValueTitle => 'Laborwert übertragen';

  @override
  String get labResultName => 'Bezeichnung';

  @override
  String get labResultValueLabel => 'Wert';

  @override
  String get labResultUnit => 'Einheit';

  @override
  String get labResultMinimumOptional => 'Labor-Minimum (optional)';

  @override
  String get labResultMaximumOptional => 'Labor-Maximum (optional)';

  @override
  String get labResultSource => 'Quelle/Labor';

  @override
  String get labResultDefaultSource => 'Manuell vom Laborbefund';

  @override
  String get labResultInvalid => 'Wert, Einheit und Laborbereich prüfen.';

  @override
  String labResultRange(Object minimum, Object maximum, Object unit) {
    return ' · Laborbereich $minimum–$maximum $unit';
  }

  @override
  String get trendPriorityMoreMealDays =>
      'Mahlzeiten an mehr Tagen vollständig erfassen';

  @override
  String get trendPriorityProtein => 'Proteinversorgung regelmäßig ergänzen';

  @override
  String get trendPriorityFiber => 'Ballaststoff- und Gemüsevielfalt erhöhen';

  @override
  String get trendPriorityMedication => 'Einnahmen konsistenter dokumentieren';

  @override
  String get trendPriorityKeepRoutines => 'Bestehende Routinen beibehalten';

  @override
  String get trendLimitationIncompleteMeals =>
      'Nicht alle Tage enthalten vollständige Mahlzeiten';

  @override
  String trendEstimatedFoods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Lebensmittel wurden geschätzt',
      one: '1 Lebensmittel wurde geschätzt',
    );
    return '$_temp0';
  }

  @override
  String get trendLimitationNoMedicationPlans =>
      'Keine Einnahmepläne für eine Adhärenzbewertung vorhanden';

  @override
  String get polypharmacyDashboardTitle => 'Medikamentenliste auf einen Blick';

  @override
  String get polypharmacyDashboardBoundary =>
      'Diese Übersicht zählt und ordnet deine dokumentierten Angaben. Sie beurteilt keine Verträglichkeit und gibt keine Dosierungs- oder Einnahmeanweisung.';

  @override
  String get polypharmacyDashboardEmpty =>
      'Für heute liegen keine vollständigen aktiven Medikamentenpläne vor.';

  @override
  String polypharmacyActivePlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aktive Pläne',
      one: '1 aktiver Plan',
    );
    return '$_temp0';
  }

  @override
  String polypharmacyActiveIngredientEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Wirkstoff-Einträge',
      one: '1 Wirkstoff-Eintrag',
    );
    return '$_temp0';
  }

  @override
  String polypharmacyUniqueIngredientNames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unterschiedliche Wirkstoffnamen',
      one: '1 unterschiedlicher Wirkstoffname',
    );
    return '$_temp0';
  }

  @override
  String get polypharmacyByPrescriber => 'Nach verordnender Stelle';

  @override
  String get polypharmacyPrescriberUndocumented => 'Nicht dokumentiert';

  @override
  String get polypharmacyReconciliationList => 'Liste zum Abgleichen';

  @override
  String get polypharmacyReviewQuestions =>
      'Neutrale Fragen für Apotheke oder Termin';

  @override
  String polypharmacyDuplicateIngredient(Object ingredient, Object plans) {
    return 'Der dokumentierte Wirkstoff „$ingredient“ erscheint in mehr als einem aktiven Plan: $plans.';
  }

  @override
  String polypharmacySharedClass(Object category, Object ingredients) {
    return 'Mehrere dokumentierte Wirkstoffe tragen die gleiche hinterlegte Kategorie „$category“: $ingredients.';
  }

  @override
  String polypharmacyListAndMore(Object items, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere',
      one: '1 weitere',
    );
    return '$items und $_temp0';
  }

  @override
  String get polypharmacyQuestionCurrentList =>
      'Ist meine aktuelle Medikamentenliste vollständig und aktuell dokumentiert?';

  @override
  String get polypharmacyQuestionMultiplePrescribers =>
      'Können wir die Einträge aus verschiedenen verordnenden Stellen gemeinsam abgleichen?';

  @override
  String get polypharmacyQuestionMissingPrescriber =>
      'Bei welchen Einträgen sollte ich die verordnende Stelle noch ergänzen?';

  @override
  String get polypharmacyQuestionDuplicateIngredients =>
      'Können wir die mehrfach dokumentierten Wirkstoffnamen auf meiner Liste gemeinsam abgleichen?';

  @override
  String get polypharmacyQuestionSharedClasses =>
      'Können wir die dokumentierten Kategorien auf meiner Liste gemeinsam durchgehen?';

  @override
  String get todayQuestionTitle => 'Was ist heute sinnvoll?';

  @override
  String get todayQuestionSubtitle =>
      'Eine priorisierte Handlung – nachvollziehbar aus deinen lokalen Daten.';

  @override
  String get todayMoreOptions => 'Weitere sinnvolle Optionen';

  @override
  String get todayBestNextAction => 'Beste nächste Handlung';

  @override
  String get todayAlternative => 'Alternative';

  @override
  String get recommendationWhy => 'Warum sehe ich das?';

  @override
  String recommendationSources(Object sources) {
    return 'Quellen: $sources';
  }

  @override
  String recommendationLimitations(Object limitations) {
    return 'Grenzen: $limitations';
  }

  @override
  String get todayNutrition => 'Ernährung';

  @override
  String todayCalorieRange(Object minimum, Object maximum) {
    return '$minimum–$maximum kcal sinnvoller Bereich';
  }

  @override
  String todayConfirmedMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bestätigte Mahlzeiten',
      one: '1 bestätigte Mahlzeit',
    );
    return '$_temp0';
  }

  @override
  String todayProteinFiber(Object protein, Object fiber) {
    return '$protein g Protein · $fiber g Ballaststoffe';
  }

  @override
  String get todayMedicationSupplements => 'Medikamente & Supplements';

  @override
  String todayActivePlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aktive Pläne',
      one: '1 aktiver Plan',
    );
    return '$_temp0';
  }

  @override
  String todayIntakesDocumented(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Heute $count Einnahmen dokumentiert',
      one: 'Heute 1 Einnahme dokumentiert',
      zero: 'Heute keine Einnahme dokumentiert',
    );
    return '$_temp0';
  }

  @override
  String get todaySafetyCheckPending => 'Prüfung offen';

  @override
  String get todayOptionalFastingWindow => 'Optionales Fastenfenster';

  @override
  String todayFastingCurrent(Object duration) {
    return 'Fastenfenster · noch $duration';
  }

  @override
  String todayFastingNext(Object duration) {
    return 'Nächstes Fastenfenster in $duration';
  }

  @override
  String todayFastingSchedule(
    Object schedule,
    int fastingHours,
    int eatingHours,
  ) {
    return '$schedule · $fastingHours:$eatingHours Rhythmus';
  }

  @override
  String todayFastingWithFood(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hinterlegte Einnahmehinweise „mit Nahrung“ im Zeitfenster',
      one: '1 hinterlegter Einnahmehinweis „mit Nahrung“ im Zeitfenster',
    );
    return '$_temp0';
  }

  @override
  String get todayFastingSafetyNote =>
      'Einnahmepläne nie wegen des Fastens ändern. Prüfe den Beipackzettel oder frage die Apotheke.';

  @override
  String todayFastingUnknownFoodNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einnahmepläne liegen im Zeitfenster, aber ohne Nahrungshinweis. Ergänze sie nur aus deinen bestehenden Plänen oder den Beipackzetteln.',
      one:
          '1 Einnahmeplan liegt im Zeitfenster, aber ohne Nahrungshinweis. Ergänze ihn nur aus deinem bestehenden Plan oder dem Beipackzettel.',
    );
    return '$_temp0';
  }

  @override
  String get todayFastingNeutralNote =>
      'Eine optionale Zeitansicht, keine Ernährungs- oder Gesundheitsanweisung.';

  @override
  String durationHours(int hours) {
    return '$hours h';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes Min.';
  }

  @override
  String get todayPrivateDocumentation => 'Private Dokumentationsübersicht';

  @override
  String get todayDocumentedLocally => 'Heute lokal dokumentiert';

  @override
  String get todayDocumentationOptional => 'Dokumentation bleibt freiwillig';

  @override
  String todayDocumentedDays(int count) {
    return '$count von 14 Tagen mit einem lokalen Eintrag';
  }

  @override
  String todayConsecutiveDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zusammenhängende Tage',
      one: '1 zusammenhängender Tag',
    );
    return '$_temp0';
  }

  @override
  String get todayConsistencyFootnote =>
      'Keine Zielvorgabe, kein Verlust und keine Benachrichtigungen. Diese Ansicht bleibt auf diesem Gerät.';

  @override
  String get todayWater => 'Trinken';

  @override
  String todayWaterDocumented(Object milliliters) {
    return '$milliliters ml heute dokumentiert';
  }

  @override
  String get todayWaterNote =>
      'Nur bestätigte Mengen; kein individuelles Trinkziel wird vorgegeben.';

  @override
  String todayAddWater(int milliliters) {
    return '+$milliliters ml';
  }

  @override
  String get todayWaterSaveFailed =>
      'Wasser konnte nicht lokal gespeichert werden.';

  @override
  String get todayActivityRecovery => 'Aktivität & Erholung';

  @override
  String todaySleepHours(Object hours) {
    return '$hours Stunden Schlaf';
  }

  @override
  String get todayNoSleepData => 'Noch keine Schlafdaten';

  @override
  String todayStepsImported(Object steps) {
    return '$steps Schritte importiert';
  }

  @override
  String get todayHealthAccessOptional => 'Health-Zugriff optional verbinden';

  @override
  String get recommendationMedicationTitle => 'Geplante Einnahme prüfen';

  @override
  String recommendationMedicationDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einnahmen sind laut deinem hinterlegten Plan fällig.',
      one: 'Eine Einnahme ist laut deinem hinterlegten Plan fällig.',
    );
    return '$_temp0';
  }

  @override
  String get recommendationMedicationAction =>
      'Dokumentiere die Einnahme. Bei Unsicherheit nicht eigenständig nachholen oder dosieren.';

  @override
  String get recommendationQualityTitle => 'Datenbasis vervollständigen';

  @override
  String get recommendationQualityExplanation =>
      'Für eine belastbare Tagesempfehlung fehlen noch bestätigte Angaben.';

  @override
  String get recommendationQualityAction =>
      'Erfasse deine letzte Mahlzeit oder dein aktuelles Energielevel.';

  @override
  String get recommendationNutritionProtein => 'Protein';

  @override
  String get recommendationNutritionFiber => 'Ballaststoffe';

  @override
  String get recommendationNutritionProteinFiber => 'Protein und Ballaststoffe';

  @override
  String recommendationNutritionTitle(Object nutrients) {
    return '$nutrients sinnvoll ergänzen';
  }

  @override
  String recommendationNutritionExplanation(Object nutrients) {
    return 'Die bisher bestätigten Mahlzeiten liegen heute vor allem bei $nutrients unter deinem Zielbereich.';
  }

  @override
  String get recommendationNutritionAction =>
      'Ergänze bei der nächsten Mahlzeit eine bereits von dir verträgliche Protein- oder Ballaststoffquelle und bestätige die Portion.';

  @override
  String get recommendationRecoveryTitle => 'Belastung heute moderat halten';

  @override
  String get recommendationRecoveryExplanation =>
      'Die erfasste Schlafdauer lag unter sechs Stunden. Ein einzelner Wert ist keine Diagnose.';

  @override
  String get recommendationRecoveryAction =>
      'Wähle einen lockeren Spaziergang oder Mobility statt hoher Intensität.';

  @override
  String get recommendationTrainingTitle => 'Trainingsbelastung bewusst prüfen';

  @override
  String recommendationTrainingExplanation(int minutes, int highEffort) {
    return 'Die bestätigten Einheiten der letzten drei Tage summieren sich auf $minutes Minuten; $highEffort davon wurden als hoch anstrengend markiert.';
  }

  @override
  String get recommendationTrainingAction =>
      'Prüfe Energie, Muskelkater und Beschwerden. Wenn du dich nicht erholt fühlst, wähle heute eine lockere Einheit oder Pause.';

  @override
  String get recommendationActivityTitle => 'Kurze Bewegungspause einplanen';

  @override
  String get recommendationActivityExplanation =>
      'Die bisher importierte Tagesaktivität ist niedrig.';

  @override
  String get recommendationActivityAction =>
      'Wenn es sich gut anfühlt: 15–25 Minuten locker gehen.';

  @override
  String get recommendationWorkoutTitle => 'Passende Bewegung einplanen';

  @override
  String get recommendationWorkoutExplanation =>
      'In den bestätigten Daten liegt seit mindestens drei Tagen keine Trainingseinheit vor.';

  @override
  String get recommendationWorkoutAction =>
      'Wähle passend zu Zeit und Befinden Krafttraining, 20–30 Minuten lockeres Cardio oder Mobility.';

  @override
  String get recommendationSourceLocalMedicationPlan => 'Lokaler Einnahmeplan';

  @override
  String get recommendationSourceDataQuality => 'Lokale Datenqualitätsprüfung';

  @override
  String get recommendationSourceConfirmedMeals => 'Bestätigte Mahlzeiten';

  @override
  String get recommendationSourceLocalTargets => 'Lokale Zielbereiche';

  @override
  String get recommendationSourceImportedSleep => 'Importierte Schlafdauer';

  @override
  String get recommendationSourceManualWorkouts =>
      'Bestätigte manuelle Workouts';

  @override
  String get recommendationSourceImportedSteps => 'Importierte Schritte';

  @override
  String get recommendationLimitNoDosing =>
      'Keine Dosierungs- oder Therapieempfehlung';

  @override
  String get recommendationLimitNoMissingDataConclusion =>
      'Keine Schlussfolgerung aus fehlenden Daten';

  @override
  String get recommendationLimitEstimatedFood =>
      'Mindestens ein Lebensmittel wurde geschätzt';

  @override
  String get recommendationLimitAllergies =>
      'Hinterlegte Allergien und Unverträglichkeiten haben bei jeder Auswahl Vorrang';

  @override
  String get recommendationLimitNoMedicalCause =>
      'Keine medizinische Ursache abgeleitet';

  @override
  String get recommendationLimitTrainingNotDiagnostic =>
      'Subjektive Anstrengung und Dauer ersetzen keine medizinische Belastungsdiagnostik';

  @override
  String get recommendationLimitInjuriesFirst =>
      'Verletzungen und Beschwerden haben Vorrang';

  @override
  String get recommendationLimitSymptomsFirst =>
      'Beschwerden und Verletzungen haben Vorrang';

  @override
  String get recommendationLimitNoCurrentRuleSource =>
      'Keine aktuelle fachliche Regelquelle verfügbar';

  @override
  String get mealEntryReviewChanged =>
      'Profil- oder Produktangaben haben sich geändert. Bitte die aktuelle Prüfung erneut ansehen.';

  @override
  String get mealEntryReviewSemanticLabel =>
      'Prüfung vor dem lokalen Speichern';

  @override
  String get mealEntryUnavailableFoodMessage =>
      'Mindestens ein ausgewähltes Lebensmittel wurde geändert oder ist nicht mehr verfügbar. Der Eintrag wird deshalb nicht gespeichert.';

  @override
  String get mealEntryUnavailableProfileMessage =>
      'Das Profil ist noch nicht geladen oder nicht verfügbar. Die ausgewählten Lebensmittel werden deshalb nicht gespeichert.';

  @override
  String mealEntrySelectedFoods(Object foods) {
    return 'Ausgewählt: $foods';
  }

  @override
  String get mealEntrySafetyBoundary =>
      'Diese Prüfung vergleicht nur gelistete Produkt- und aktuelle Profilangaben. Sie bestätigt nicht, ob ein Lebensmittel für dich geeignet ist.';

  @override
  String get mealEntryLocalOnlyBoundary =>
      'Du kannst zum Bearbeiten zurückkehren. Wenn du fortfährst, wird nur ein lokaler Tagebucheintrag gespeichert; daraus folgt keine Eignungs- oder Sicherheitsentscheidung.';

  @override
  String get mealEntryAcknowledgementTitle => 'Hinweise gelesen';

  @override
  String get mealEntryAcknowledgementSubtitle =>
      'Ich möchte den Eintrag nur lokal dokumentieren.';

  @override
  String get mealEntryBackToEditing => 'Zurück zum Bearbeiten';

  @override
  String get mealEntryFoodUnavailableTitle => 'Lebensmittel nicht verfügbar';

  @override
  String get mealEntryProfileUnavailableTitle => 'Profil nicht verfügbar';

  @override
  String get mealEntryConflictsTitle => 'Profilhinweise im Eintrag';

  @override
  String get mealEntryUnclearDataTitle => 'Allergenangaben unvollständig';

  @override
  String get mealEntryProfileNotConfiguredTitle =>
      'Kein persönlicher Abgleich eingerichtet';

  @override
  String get mealEntryFoodUnavailableDetail =>
      'Dieses Lebensmittel ist nicht mehr in den aktuellen lokalen Produktdaten verfügbar.';

  @override
  String get mealEntryConflictDetailNoTags =>
      'In den gelisteten Angaben gibt es einen zu deinem Profil passenden Hinweis.';

  @override
  String mealEntryConflictDetailTags(Object terms) {
    return 'Passende gelistete Angabe: $terms.';
  }

  @override
  String get mealEntryUnclearDetail =>
      'Allergen- oder Spurenangaben sind für dieses Lebensmittel nicht vollständig verfügbar.';

  @override
  String get mealEntryProfileNotConfiguredDetail =>
      'Für dein Profil sind keine passenden Allergie- oder Sicherheitsangaben hinterlegt. Ein individueller Abgleich ist nicht möglich.';

  @override
  String get mealEntryProfileUnavailableDetail => 'Profil ist nicht verfügbar.';

  @override
  String get mealEntryNoListedConflictDetail =>
      'Keine passende gelistete Angabe gefunden.';

  @override
  String mealEntryTraceLabel(Object term) {
    return 'Spuren: $term';
  }

  @override
  String get mealEntryCopyYesterdayScopeDescription =>
      'Diese einmalige Bestätigung gilt für alle neuen Mahlzeiten, die von gestern übernommen werden.';

  @override
  String get reportShareSectionTitle => 'Teilbarer Bericht';

  @override
  String get textReportShareTitle => 'Gesundheitsbericht teilen';

  @override
  String get textReportShareSubtitle =>
      'Erzeugt lokal eine unverschlüsselte Textdatei mit Wochenwerten, Einnahmeplänen, Beobachtungen, Workouts und Laborwerten.';

  @override
  String get pdfReportShareTitle => 'Gesundheitsbericht als PDF teilen';

  @override
  String get pdfReportShareSubtitle =>
      'Erzeugt lokal eine unverschlüsselte PDF desselben gewählten Zeitraums. Teile sie nur bewusst.';

  @override
  String get csvExportTitle => 'CSV-Daten exportieren';

  @override
  String get csvExportSubtitle =>
      'Wähle einen Zeitraum für Mahlzeiten, Gewicht, Körpermessungen und Laborwerte. Die Dateien sind unverschlüsselt.';

  @override
  String get reportDateRangeHelp => 'Berichtszeitraum auswählen';

  @override
  String get textReportConfirmationTitle =>
      'Unverschlüsselten Bericht erstellen?';

  @override
  String get pdfReportConfirmationTitle => 'Unverschlüsselte PDF erstellen?';

  @override
  String get textReportShareConsent =>
      'Die Datei enthält sensible Gesundheitsdaten des gewählten Zeitraums im Klartext. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.';

  @override
  String get pdfReportShareConsent =>
      'Die PDF enthält sensible Gesundheitsdaten des gewählten Zeitraums und ist nicht verschlüsselt. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.';

  @override
  String get reportGenerateAction => 'Bericht erzeugen';

  @override
  String get pdfReportShareFileTitle => 'CarePilot Gesundheitsbericht (PDF)';

  @override
  String get textReportShareFileTitle => 'CarePilot Gesundheitsbericht';

  @override
  String get pdfReportUnsupportedCharacters =>
      'Der PDF-Bericht enthält Zeichen, die dieses lokale PDF nicht verlustfrei darstellen kann. Teile den Textbericht oder entferne das Zeichen aus den Angaben.';

  @override
  String get reportNoExportableContents =>
      'Der Bericht enthält keine exportierbaren Inhalte oder ist zu umfangreich.';

  @override
  String get reportShareFailed =>
      'Bericht konnte nicht erstellt oder geteilt werden.';

  @override
  String get csvDateRangeHelp => 'CSV-Zeitraum auswählen';

  @override
  String get csvShareConfirmationTitle =>
      'Unverschlüsselte CSV-Dateien erstellen?';

  @override
  String get csvShareConsent =>
      'Die Dateien enthalten sensible Gesundheitsdaten im Klartext. Die Ausgangsdateien werden nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.';

  @override
  String get csvGenerateAction => 'Dateien erzeugen';

  @override
  String get csvShareFileTitle => 'CarePilot CSV-Export';

  @override
  String get csvShareFailed => 'CSV-Export konnte nicht erstellt werden.';

  @override
  String get backupSectionTitle => 'Portables, verschlüsseltes Backup';

  @override
  String get backupExportTitle => 'Backup exportieren';

  @override
  String get backupExportSubtitle =>
      'Argon2id und AES-256-GCM; Zielort wird von dir gewählt.';

  @override
  String get backupShareFileTitle => 'Verschlüsseltes CarePilot-Backup';

  @override
  String get backupFilePickerLabel => 'CarePilot-Backup';

  @override
  String get pdfReportDocumentTitle => 'CarePilot Gesundheitsbericht';

  @override
  String get pdfReportDocumentSubject =>
      'Lokal erzeugter, unverschlüsselter Gesundheitsbericht';

  @override
  String get pdfReportUnencryptedFileNotice =>
      'Unverschlüsselte Datei: Nur bewusst teilen. Empfänger und Ziel-App wählst du.';

  @override
  String get sharePrivacyNotice =>
      'Geteilte Gesundheitsberichte sind unverschlüsselte Dateien. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Verschlüsselte Backups verbleiben am selbst gewählten Speicherort. Bereits exportierte, geteilte oder an externe Anbieter gesendete Kopien werden durch das lokale Löschen nicht entfernt.';

  @override
  String get settingsPrivacyTitle => 'Datenschutz im Überblick';

  @override
  String get settingsPrivacyLocalStorage =>
      'CarePilot hat kein Konto, kein CarePilot-Backend, keine Werbung und keine automatische Telemetrie. Gesundheitsdaten werden verschlüsselt auf diesem Gerät gespeichert. System-Backups der App-Daten sind deaktiviert.';

  @override
  String get settingsPrivacyOptionalTransfers =>
      'Nur separat aktivierte Funktionen senden Daten: Open Food Facts erhält bei einer gestarteten Abfrage den GTIN-Barcode und technisch notwendige Netzwerkmetadaten. Ein selbst konfigurierter KI-Endpunkt erhält erst nach einer Vorschau und Bestätigung das ausgewählte Lebensmittelbild, begrenzten OCR-Text, die Modellangabe und den API-Schlüssel im Autorisierungs-Header. Der Schlüssel wird sicher auf dem Gerät gespeichert und nicht in CarePilot-Backups aufgenommen. Profil-, Medikamenten-, Labor- und Wearable-Daten werden nicht beigefügt. Für Aufbewahrung, Training, Übermittlung und Sicherheit gelten die Bedingungen des jeweiligen unabhängigen Anbieters.';

  @override
  String get settingsPrivacyBuildNotice =>
      'Offizielle oder veränderte Builds müssen eine eigene, erreichbare Datenschutzerklärung und verantwortliche Kontaktstelle bereitstellen.';

  @override
  String get healthReportRangeTitle =>
      'CarePilot - lokal erzeugter Zeitraumbericht';

  @override
  String get healthReportWeeklyTitle =>
      'CarePilot - lokal erzeugter Gesundheitsbericht';

  @override
  String healthReportGeneratedAt(Object value) {
    return 'Erstellt: $value';
  }

  @override
  String healthReportPeriod(Object start, Object end) {
    return 'Zeitraum: $start bis $end';
  }

  @override
  String get healthReportWellnessNotice =>
      'Hinweis: Wellness-Dokumentation, keine Diagnose oder Therapieempfehlung. Werte und Zusammenhänge müssen fachlich geprüft werden.';

  @override
  String get healthReportProfileHeading => 'PROFIL';

  @override
  String healthReportGoal(Object value) {
    return 'Ziel: $value';
  }

  @override
  String healthReportDiet(Object value) {
    return 'Ernährungsform: $value';
  }

  @override
  String healthReportActivityLevel(Object value) {
    return 'Aktivitätsniveau: $value';
  }

  @override
  String get healthReportRangeNutritionHeading => 'ERNÄHRUNG IM ZEITRAUM';

  @override
  String healthReportConfirmedMeals(int count) {
    return 'Bestätigte Mahlzeiten: $count';
  }

  @override
  String healthReportMealDocumentationDays(int mealDays, int totalDays) {
    return 'Tage mit Mahlzeitendokumentation: $mealDays/$totalDays';
  }

  @override
  String healthReportAverageProtein(Object amount) {
    return 'Durchschnitt Protein: $amount g/Tag';
  }

  @override
  String healthReportAverageFiber(Object amount) {
    return 'Durchschnitt Ballaststoffe: $amount g/Tag';
  }

  @override
  String healthReportAverageEnergy(Object amount) {
    return 'Durchschnitt Energie: $amount kcal/Tag';
  }

  @override
  String get healthReportMealsBySlotHeading => 'MAHLZEITEN NACH ZEITFENSTER';

  @override
  String get healthReportMealsByWeekdayHeading => 'MAHLZEITEN NACH WOCHENTAG';

  @override
  String healthReportEstimatedFoodLimitation(int count) {
    return 'Einschränkung: $count Lebensmittelwerte wurden als geschätzt markiert.';
  }

  @override
  String get healthReportMedicationsHeading => 'MEDIKAMENTE UND SUPPLEMENTE';

  @override
  String get healthReportNoEntries => 'Keine Einträge.';

  @override
  String healthReportMedicationEntry(
    Object name,
    Object ingredients,
    Object schedule,
  ) {
    return '- $name: $ingredients; Plan $schedule';
  }

  @override
  String get healthReportRangeObservationsHeading =>
      'DOKUMENTIERTE BEOBACHTUNGEN IM ZEITRAUM';

  @override
  String get healthReportWeeklyObservationsHeading =>
      'DOKUMENTIERTE BEOBACHTUNGEN';

  @override
  String healthReportObservationEntry(
    Object dateTime,
    int severity,
    Object text,
  ) {
    return '- $dateTime; Belastung $severity/5: $text (keine Kausalitätsaussage)';
  }

  @override
  String get healthReportRangeWorkoutsHeading =>
      'MANUELLE WORKOUTS IM ZEITRAUM';

  @override
  String get healthReportWeeklyWorkoutsHeading =>
      'MANUELLE WORKOUTS, LETZTE 14 TAGE';

  @override
  String healthReportWorkoutEntry(
    Object dateTime,
    Object type,
    int durationMinutes,
    int perceivedExertion,
  ) {
    return '- $dateTime; $type; $durationMinutes Min.; RPE $perceivedExertion/10';
  }

  @override
  String get healthReportRangeLabsHeading =>
      'MANUELL ÜBERTRAGENE LABORWERTE IM ZEITRAUM';

  @override
  String get healthReportWeeklyLabsHeading => 'MANUELL ÜBERTRAGENE LABORWERTE';

  @override
  String healthReportLabEntry(
    Object date,
    Object testName,
    Object value,
    Object unit,
    Object range,
    Object source,
  ) {
    return '- $date; $testName: $value $unit; $range; Quelle $source';
  }

  @override
  String get healthReportBodyMeasurementsHeading =>
      'KÖRPERMESSUNGEN IM ZEITRAUM';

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
      'Dieser Bericht wurde bewusst als unverschlüsselter Text für eine vom Nutzer gestartete Weitergabe erzeugt.';

  @override
  String get healthReportRecentSevenDaysHeading => 'LETZTE 7 TAGE';

  @override
  String healthReportWeeklyProtein(Object amount) {
    return 'Protein: $amount g/Tag';
  }

  @override
  String healthReportWeeklyFiber(Object amount) {
    return 'Ballaststoffe: $amount g/Tag';
  }

  @override
  String healthReportWeeklyMealDays(int count) {
    return 'Erfasste Mahlzeitentage: $count/7';
  }

  @override
  String healthReportWeeklyAdherence(Object value) {
    return 'Dokumentierte Einnahme-Adhärenz: $value';
  }

  @override
  String get healthReportAdherenceNotAssessable => 'nicht beurteilbar';

  @override
  String get healthReportLimitationsHeading => 'Einschränkungen:';

  @override
  String get healthReportNoLaboratoryRange => 'kein Laborbereich erfasst';

  @override
  String healthReportLaboratoryRange(
    Object minimum,
    Object maximum,
    Object unit,
  ) {
    return 'Laborbereich $minimum bis $maximum $unit';
  }

  @override
  String get healthReportNotSpecified => 'nicht angegeben';

  @override
  String get healthReportSlotBreakfast => 'Frühstück';

  @override
  String get healthReportSlotLunch => 'Mittagessen';

  @override
  String get healthReportSlotDinner => 'Abendessen';

  @override
  String get healthReportSlotSnacks => 'Snacks';

  @override
  String get healthReportSlotOther => 'Sonstiges';

  @override
  String get healthReportSlotNone => 'Ohne Zeitfenster';

  @override
  String get healthReportWeekdayMonday => 'Montag';

  @override
  String get healthReportWeekdayTuesday => 'Dienstag';

  @override
  String get healthReportWeekdayWednesday => 'Mittwoch';

  @override
  String get healthReportWeekdayThursday => 'Donnerstag';

  @override
  String get healthReportWeekdayFriday => 'Freitag';

  @override
  String get healthReportWeekdaySaturday => 'Samstag';

  @override
  String get healthReportWeekdaySunday => 'Sonntag';
}
