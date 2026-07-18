import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In de, this message translates to:
  /// **'CarePilot'**
  String get appName;

  /// No description provided for @today.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get today;

  /// No description provided for @capture.
  ///
  /// In de, this message translates to:
  /// **'Erfassen'**
  String get capture;

  /// No description provided for @nutrition.
  ///
  /// In de, this message translates to:
  /// **'Ernährung'**
  String get nutrition;

  /// No description provided for @medication.
  ///
  /// In de, this message translates to:
  /// **'Medikation'**
  String get medication;

  /// No description provided for @activity.
  ///
  /// In de, this message translates to:
  /// **'Aktivität'**
  String get activity;

  /// No description provided for @trends.
  ///
  /// In de, this message translates to:
  /// **'Trends'**
  String get trends;

  /// No description provided for @settings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settings;

  /// No description provided for @medicationSafetyPackActive.
  ///
  /// In de, this message translates to:
  /// **'Signiertes Regelpaket {version} aktiv. Warnungen bleiben fachliche Hinweise und ändern keine Verordnung.'**
  String medicationSafetyPackActive(Object version);

  /// No description provided for @medicationSafetyPackUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Diese Entwicklungsversion enthält noch keine aktuelle lizenzierte klinische Interaktionsdatenbank. Kombinationen werden deshalb nicht als sicher freigegeben.'**
  String get medicationSafetyPackUnavailable;

  /// No description provided for @medicationEvidenceSource.
  ///
  /// In de, this message translates to:
  /// **'Evidenz: {evidence} · Quelle: {source}'**
  String medicationEvidenceSource(Object evidence, Object source);

  /// No description provided for @medicationReviewedAt.
  ///
  /// In de, this message translates to:
  /// **'Fachlich geprüft: {date}'**
  String medicationReviewedAt(Object date);

  /// No description provided for @medicationPlans.
  ///
  /// In de, this message translates to:
  /// **'Einnahmepläne'**
  String get medicationPlans;

  /// No description provided for @newMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get newMedicationPlan;

  /// No description provided for @noMedicationPlans.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Einnahmeplan angelegt.'**
  String get noMedicationPlans;

  /// No description provided for @medicationScheduleStatus.
  ///
  /// In de, this message translates to:
  /// **'{schedule} · {status}'**
  String medicationScheduleStatus(Object schedule, Object status);

  /// No description provided for @intakeStatusTaken.
  ///
  /// In de, this message translates to:
  /// **'dokumentiert'**
  String get intakeStatusTaken;

  /// No description provided for @intakeStatusMissed.
  ///
  /// In de, this message translates to:
  /// **'ausgelassen'**
  String get intakeStatusMissed;

  /// No description provided for @intakeStatusUnknown.
  ///
  /// In de, this message translates to:
  /// **'unklar'**
  String get intakeStatusUnknown;

  /// No description provided for @intakeStatusOpen.
  ///
  /// In de, this message translates to:
  /// **'offen'**
  String get intakeStatusOpen;

  /// No description provided for @documentedMedicationContext.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierter Kontext'**
  String get documentedMedicationContext;

  /// No description provided for @medicationPlanInactive.
  ///
  /// In de, this message translates to:
  /// **'Plan außerhalb des dokumentierten Zeitraums'**
  String get medicationPlanInactive;

  /// No description provided for @medicationPlanInactiveDetail.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Plan werden keine neuen Erinnerungen geplant.'**
  String get medicationPlanInactiveDetail;

  /// No description provided for @medicationObservationDetails.
  ///
  /// In de, this message translates to:
  /// **'{recordedAt} · Belastung {severity}/5 · keine Kausalitätsaussage'**
  String medicationObservationDetails(Object recordedAt, int severity);

  /// No description provided for @intakeTaken.
  ///
  /// In de, this message translates to:
  /// **'Eingenommen'**
  String get intakeTaken;

  /// No description provided for @intakeMissed.
  ///
  /// In de, this message translates to:
  /// **'Ausgelassen'**
  String get intakeMissed;

  /// No description provided for @medicationWellbeing.
  ///
  /// In de, this message translates to:
  /// **'Befinden'**
  String get medicationWellbeing;

  /// No description provided for @deleteMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Plan löschen'**
  String get deleteMedicationPlan;

  /// No description provided for @missedMedicationSafetyNote.
  ///
  /// In de, this message translates to:
  /// **'Ausgelassene Einnahmen niemals ohne Packungsangabe oder fachliche Rücksprache nachholen.'**
  String get missedMedicationSafetyNote;

  /// No description provided for @deleteMedicationPlanQuestion.
  ///
  /// In de, this message translates to:
  /// **'Einnahmeplan löschen?'**
  String get deleteMedicationPlanQuestion;

  /// No description provided for @deleteMedicationPlanDetail.
  ///
  /// In de, this message translates to:
  /// **'Zugehörige Einnahmeereignisse werden ebenfalls entfernt.'**
  String get deleteMedicationPlanDetail;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @addSupplement.
  ///
  /// In de, this message translates to:
  /// **'Supplement eintragen'**
  String get addSupplement;

  /// No description provided for @addMedication.
  ///
  /// In de, this message translates to:
  /// **'Medikament eintragen'**
  String get addMedication;

  /// No description provided for @medicationType.
  ///
  /// In de, this message translates to:
  /// **'Medikament'**
  String get medicationType;

  /// No description provided for @supplementType.
  ///
  /// In de, this message translates to:
  /// **'Supplement'**
  String get supplementType;

  /// No description provided for @productTradeName.
  ///
  /// In de, this message translates to:
  /// **'Produkt-/Handelsname'**
  String get productTradeName;

  /// No description provided for @activeIngredientsAndDoses.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoffe und Dosen'**
  String get activeIngredientsAndDoses;

  /// No description provided for @activeIngredientInputHint.
  ///
  /// In de, this message translates to:
  /// **'Ein Wirkstoff pro Zeile: Sertralin | 50 | mg'**
  String get activeIngredientInputHint;

  /// No description provided for @recognizedIngredients.
  ///
  /// In de, this message translates to:
  /// **'Erkannt: {ingredients}'**
  String recognizedIngredients(Object ingredients);

  /// No description provided for @noAtcCode.
  ///
  /// In de, this message translates to:
  /// **'ohne ATC'**
  String get noAtcCode;

  /// No description provided for @dosageFormOptional.
  ///
  /// In de, this message translates to:
  /// **'Darreichungsform (optional)'**
  String get dosageFormOptional;

  /// No description provided for @dosageFormHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Tablette'**
  String get dosageFormHint;

  /// No description provided for @prescriberOptional.
  ///
  /// In de, this message translates to:
  /// **'Verordnende Praxis/Person (optional)'**
  String get prescriberOptional;

  /// No description provided for @medicationReasonOptional.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierter Einnahmegrund (optional)'**
  String get medicationReasonOptional;

  /// No description provided for @foodRelatedIntakeNote.
  ///
  /// In de, this message translates to:
  /// **'Hinweis zur Einnahme mit Nahrung'**
  String get foodRelatedIntakeNote;

  /// No description provided for @foodRelatedIntakeNoteHelp.
  ///
  /// In de, this message translates to:
  /// **'Nur nach Beipackzettel oder deinem bestehenden Einnahmeplan eintragen.'**
  String get foodRelatedIntakeNoteHelp;

  /// No description provided for @foodRequirementUnknown.
  ///
  /// In de, this message translates to:
  /// **'Keine Angabe'**
  String get foodRequirementUnknown;

  /// No description provided for @foodRequirementWithFood.
  ///
  /// In de, this message translates to:
  /// **'Mit Nahrung laut Plan'**
  String get foodRequirementWithFood;

  /// No description provided for @foodRequirementIndependent.
  ///
  /// In de, this message translates to:
  /// **'Kein Nahrungshinweis im Plan'**
  String get foodRequirementIndependent;

  /// No description provided for @dailyAtTime.
  ///
  /// In de, this message translates to:
  /// **'Täglich um {time}'**
  String dailyAtTime(Object time);

  /// No description provided for @medicationStartOptional.
  ///
  /// In de, this message translates to:
  /// **'Beginn optional'**
  String get medicationStartOptional;

  /// No description provided for @medicationStartAt.
  ///
  /// In de, this message translates to:
  /// **'Beginn {date}'**
  String medicationStartAt(Object date);

  /// No description provided for @medicationEndOptional.
  ///
  /// In de, this message translates to:
  /// **'Ende optional'**
  String get medicationEndOptional;

  /// No description provided for @medicationEndAt.
  ///
  /// In de, this message translates to:
  /// **'Ende {date}'**
  String medicationEndAt(Object date);

  /// No description provided for @medicationPlanDisclaimer.
  ///
  /// In de, this message translates to:
  /// **'CarePilot dokumentiert deinen hinterlegten Plan. Die App verordnet nichts und empfiehlt keine Dosisänderung oder Nachholung.'**
  String get medicationPlanDisclaimer;

  /// No description provided for @saveLocally.
  ///
  /// In de, this message translates to:
  /// **'Lokal speichern'**
  String get saveLocally;

  /// No description provided for @tooManyIngredients.
  ///
  /// In de, this message translates to:
  /// **'Höchstens 20 Wirkstoffe pro Produkt erfassen.'**
  String get tooManyIngredients;

  /// No description provided for @ingredientInputFormat.
  ///
  /// In de, this message translates to:
  /// **'Bitte jede Zeile als Name | Menge | Einheit eingeben.'**
  String get ingredientInputFormat;

  /// No description provided for @invalidIngredient.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoff, positive Menge und Einheit müssen eindeutig sein.'**
  String get invalidIngredient;

  /// No description provided for @medicationNameAndIngredientRequired.
  ///
  /// In de, this message translates to:
  /// **'Produktname und mindestens ein Wirkstoff sind erforderlich.'**
  String get medicationNameAndIngredientRequired;

  /// No description provided for @medicationEndBeforeStart.
  ///
  /// In de, this message translates to:
  /// **'Das Enddatum darf nicht vor dem Beginn liegen.'**
  String get medicationEndBeforeStart;

  /// No description provided for @medicationSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Lokales Speichern nicht möglich.'**
  String get medicationSaveFailed;

  /// No description provided for @medicationSafetyCheckBeforeSaving.
  ///
  /// In de, this message translates to:
  /// **'Sicherheitsprüfung vor dem Speichern'**
  String get medicationSafetyCheckBeforeSaving;

  /// No description provided for @medicationSafetyCheckDetail.
  ///
  /// In de, this message translates to:
  /// **'Diese Hinweise werden vor dem Speichern angezeigt. Sie ersetzen keine ärztliche oder pharmazeutische Prüfung und enthalten keine Dosierungsanweisung.'**
  String get medicationSafetyCheckDetail;

  /// No description provided for @sourceLabel.
  ///
  /// In de, this message translates to:
  /// **'Quelle: {source}'**
  String sourceLabel(Object source);

  /// No description provided for @backToMedicationEntry.
  ///
  /// In de, this message translates to:
  /// **'Zurück zur Eingabe'**
  String get backToMedicationEntry;

  /// No description provided for @saveLocallyAnyway.
  ///
  /// In de, this message translates to:
  /// **'Trotzdem lokal speichern'**
  String get saveLocallyAnyway;

  /// No description provided for @recordWellbeing.
  ///
  /// In de, this message translates to:
  /// **'Befinden dokumentieren'**
  String get recordWellbeing;

  /// No description provided for @observationOrPossibleSymptom.
  ///
  /// In de, this message translates to:
  /// **'Beobachtung oder mögliches Symptom'**
  String get observationOrPossibleSymptom;

  /// No description provided for @subjectiveBurden.
  ///
  /// In de, this message translates to:
  /// **'Subjektive Belastung: {severity} von 5'**
  String subjectiveBurden(int severity);

  /// No description provided for @observationSafetyNote.
  ///
  /// In de, this message translates to:
  /// **'Die Zuordnung zu diesem Produkt dokumentiert nur den zeitlichen Kontext und beweist keine Ursache. Bei starken, neuen oder akuten Beschwerden medizinische Hilfe nutzen.'**
  String get observationSafetyNote;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @manualWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Eigene Workouts'**
  String get manualWorkouts;

  /// No description provided for @recordWorkout.
  ///
  /// In de, this message translates to:
  /// **'Workout erfassen'**
  String get recordWorkout;

  /// No description provided for @noManualWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Noch kein manuelles Workout in den letzten 14 Tagen.'**
  String get noManualWorkouts;

  /// No description provided for @workoutSummary.
  ///
  /// In de, this message translates to:
  /// **'{dateTime} · {duration} Min. · Anstrengung {effort}/10'**
  String workoutSummary(Object dateTime, int duration, int effort);

  /// No description provided for @workoutSetDetails.
  ///
  /// In de, this message translates to:
  /// **'{repetitions} × {weight} kg'**
  String workoutSetDetails(int repetitions, Object weight);

  /// No description provided for @documentedTrainingVolume.
  ///
  /// In de, this message translates to:
  /// **'Dokumentiertes Trainingsvolumen'**
  String get documentedTrainingVolume;

  /// No description provided for @workoutTrainingVolumeValue.
  ///
  /// In de, this message translates to:
  /// **'{weight} kg'**
  String workoutTrainingVolumeValue(Object weight);

  /// No description provided for @deleteWorkout.
  ///
  /// In de, this message translates to:
  /// **'Workout löschen'**
  String get deleteWorkout;

  /// No description provided for @deviceData.
  ///
  /// In de, this message translates to:
  /// **'Gerätedaten'**
  String get deviceData;

  /// No description provided for @healthDataReadOnly.
  ///
  /// In de, this message translates to:
  /// **'HealthKit und Health Connect werden nur lesend und pro Datentyp freigegeben. CarePilot verspricht keine Echtzeit- oder Notfallüberwachung.'**
  String get healthDataReadOnly;

  /// No description provided for @whoopIndirectData.
  ///
  /// In de, this message translates to:
  /// **'WHOOP-Daten können indirekt erscheinen, wenn WHOOP sie an HealthKit oder Health Connect freigibt. Eine direkte WHOOP-Anmeldung ist in der vollständig serverlosen App nicht eingebaut.'**
  String get whoopIndirectData;

  /// No description provided for @syncHealthData.
  ///
  /// In de, this message translates to:
  /// **'Health-Daten synchronisieren'**
  String get syncHealthData;

  /// No description provided for @noHealthData.
  ///
  /// In de, this message translates to:
  /// **'Noch keine freigegebenen Gesundheitsdaten importiert.'**
  String get noHealthData;

  /// No description provided for @healthMetricDetails.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 kanonischer Wert} other{{count} kanonische Werte}} · {sources}'**
  String healthMetricDetails(int count, Object sources);

  /// No description provided for @preferredHealthSource.
  ///
  /// In de, this message translates to:
  /// **'Bevorzugte Quelle'**
  String get preferredHealthSource;

  /// No description provided for @healthSourceAutomatic.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get healthSourceAutomatic;

  /// No description provided for @wearableEnergyNutritionNote.
  ///
  /// In de, this message translates to:
  /// **'Wearable-Energie wird zur Orientierung angezeigt, aber nicht auf das Ernährungslimit aufgeschlagen.'**
  String get wearableEnergyNutritionNote;

  /// No description provided for @healthSyncImported.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Datensatz lokal importiert.} other{{count} Datensätze lokal importiert.}}'**
  String healthSyncImported(int count);

  /// No description provided for @healthSyncUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung nicht möglich. Bitte Verfügbarkeit und Berechtigungen prüfen.'**
  String get healthSyncUnavailable;

  /// No description provided for @healthMetricSteps.
  ///
  /// In de, this message translates to:
  /// **'Schritte'**
  String get healthMetricSteps;

  /// No description provided for @healthMetricWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Workouts'**
  String get healthMetricWorkouts;

  /// No description provided for @healthMetricActiveEnergy.
  ///
  /// In de, this message translates to:
  /// **'Aktive Energie'**
  String get healthMetricActiveEnergy;

  /// No description provided for @healthMetricSleep.
  ///
  /// In de, this message translates to:
  /// **'Schlaf'**
  String get healthMetricSleep;

  /// No description provided for @healthMetricHeartRate.
  ///
  /// In de, this message translates to:
  /// **'Herzfrequenz'**
  String get healthMetricHeartRate;

  /// No description provided for @healthMetricRestingHeartRate.
  ///
  /// In de, this message translates to:
  /// **'Ruhepuls'**
  String get healthMetricRestingHeartRate;

  /// No description provided for @healthMetricHrv.
  ///
  /// In de, this message translates to:
  /// **'HRV'**
  String get healthMetricHrv;

  /// No description provided for @healthMetricHeight.
  ///
  /// In de, this message translates to:
  /// **'Größe'**
  String get healthMetricHeight;

  /// No description provided for @healthMetricWeight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht'**
  String get healthMetricWeight;

  /// No description provided for @healthMetricBodyFat.
  ///
  /// In de, this message translates to:
  /// **'Körperfett'**
  String get healthMetricBodyFat;

  /// No description provided for @workoutDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'Workout dokumentieren'**
  String get workoutDialogTitle;

  /// No description provided for @workoutActivity.
  ///
  /// In de, this message translates to:
  /// **'Aktivität'**
  String get workoutActivity;

  /// No description provided for @workoutDurationMinutes.
  ///
  /// In de, this message translates to:
  /// **'Dauer (Minuten)'**
  String get workoutDurationMinutes;

  /// No description provided for @workoutSubjectiveEffort.
  ///
  /// In de, this message translates to:
  /// **'Subjektive Anstrengung: {effort} von 10'**
  String workoutSubjectiveEffort(int effort);

  /// No description provided for @workoutSetsOptional.
  ///
  /// In de, this message translates to:
  /// **'Sätze (optional)'**
  String get workoutSetsOptional;

  /// No description provided for @workoutSetsHint.
  ///
  /// In de, this message translates to:
  /// **'Kniebeuge | 8 | 60\nKniebeuge | 8 | 60'**
  String get workoutSetsHint;

  /// No description provided for @workoutSetsHelp.
  ///
  /// In de, this message translates to:
  /// **'Eine Zeile pro Satz: Übung | Wiederholungen | kg'**
  String get workoutSetsHelp;

  /// No description provided for @workoutNotesOptional.
  ///
  /// In de, this message translates to:
  /// **'Befinden, Beschwerden oder Notiz (optional)'**
  String get workoutNotesOptional;

  /// No description provided for @workoutSafetyNote.
  ///
  /// In de, this message translates to:
  /// **'Schmerzen oder Beschwerden haben Vorrang vor einer App-Empfehlung. CarePilot diagnostiziert keine Verletzung.'**
  String get workoutSafetyNote;

  /// No description provided for @workoutDurationInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine plausible Dauer angeben.'**
  String get workoutDurationInvalid;

  /// No description provided for @workoutTooManySets.
  ///
  /// In de, this message translates to:
  /// **'Höchstens 200 Sätze erfassen.'**
  String get workoutTooManySets;

  /// No description provided for @workoutSetsInvalid.
  ///
  /// In de, this message translates to:
  /// **'Sätze bitte als Übung | Wiederholungen | kg eingeben.'**
  String get workoutSetsInvalid;

  /// No description provided for @workoutSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Workout konnte nicht gespeichert werden.'**
  String get workoutSaveFailed;

  /// No description provided for @workoutTypeStrength.
  ///
  /// In de, this message translates to:
  /// **'Krafttraining'**
  String get workoutTypeStrength;

  /// No description provided for @workoutTypeCardio.
  ///
  /// In de, this message translates to:
  /// **'Ausdauertraining'**
  String get workoutTypeCardio;

  /// No description provided for @workoutTypeMobility.
  ///
  /// In de, this message translates to:
  /// **'Beweglichkeit'**
  String get workoutTypeMobility;

  /// No description provided for @workoutTypeWalk.
  ///
  /// In de, this message translates to:
  /// **'Spaziergang'**
  String get workoutTypeWalk;

  /// No description provided for @workoutTypeSport.
  ///
  /// In de, this message translates to:
  /// **'Sport'**
  String get workoutTypeSport;

  /// No description provided for @trendsDateRange.
  ///
  /// In de, this message translates to:
  /// **'{start} – {end}'**
  String trendsDateRange(Object start, Object end);

  /// No description provided for @labResultsAction.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Laborwerte dokumentieren} =1{1 Laborwert anzeigen} other{{count} Laborwerte anzeigen}}'**
  String labResultsAction(int count);

  /// No description provided for @trendProtein.
  ///
  /// In de, this message translates to:
  /// **'Protein'**
  String get trendProtein;

  /// No description provided for @trendFiber.
  ///
  /// In de, this message translates to:
  /// **'Ballaststoffe'**
  String get trendFiber;

  /// No description provided for @trendGramsPerDay.
  ///
  /// In de, this message translates to:
  /// **'{grams} g/Tag'**
  String trendGramsPerDay(Object grams);

  /// No description provided for @trendCapturedDays.
  ///
  /// In de, this message translates to:
  /// **'Erfasste Tage'**
  String get trendCapturedDays;

  /// No description provided for @trendDaysOfSeven.
  ///
  /// In de, this message translates to:
  /// **'{count} von 7'**
  String trendDaysOfSeven(int count);

  /// No description provided for @trendAdherence.
  ///
  /// In de, this message translates to:
  /// **'Adhärenz'**
  String get trendAdherence;

  /// No description provided for @trendPercent.
  ///
  /// In de, this message translates to:
  /// **'{percent} %'**
  String trendPercent(Object percent);

  /// No description provided for @notAssessable.
  ///
  /// In de, this message translates to:
  /// **'nicht beurteilbar'**
  String get notAssessable;

  /// No description provided for @trendPriorities.
  ///
  /// In de, this message translates to:
  /// **'Prioritäten'**
  String get trendPriorities;

  /// No description provided for @trendInsufficientData.
  ///
  /// In de, this message translates to:
  /// **'Nicht ausreichend beurteilbar'**
  String get trendInsufficientData;

  /// No description provided for @trendsDisclaimer.
  ///
  /// In de, this message translates to:
  /// **'Trends zeigen Zusammenhänge, keine medizinischen Ursachen.'**
  String get trendsDisclaimer;

  /// No description provided for @recordWeight.
  ///
  /// In de, this message translates to:
  /// **'Gewicht dokumentieren'**
  String get recordWeight;

  /// No description provided for @weightInKilograms.
  ///
  /// In de, this message translates to:
  /// **'Gewicht in kg'**
  String get weightInKilograms;

  /// No description provided for @weightInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Wert zwischen 20 und 500 kg eingeben.'**
  String get weightInvalid;

  /// No description provided for @weightAndBodyData.
  ///
  /// In de, this message translates to:
  /// **'Gewicht & Körperdaten'**
  String get weightAndBodyData;

  /// No description provided for @noReliableManualWeight.
  ///
  /// In de, this message translates to:
  /// **'Noch kein ausreichend verlässlicher, manuell bestätigter Wert.'**
  String get noReliableManualWeight;

  /// No description provided for @weightLatestSummary.
  ///
  /// In de, this message translates to:
  /// **'{weight} kg am {date}'**
  String weightLatestSummary(Object weight, Object date);

  /// No description provided for @weightMovingAverage.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Mittelwert aus 1 Eintrag: {weight} kg} other{Mittelwert aus {count} Einträgen: {weight} kg}}'**
  String weightMovingAverage(int count, Object weight);

  /// No description provided for @weightTrendInsufficient.
  ///
  /// In de, this message translates to:
  /// **'Für eine ruhige Verlaufseinordnung fehlen noch manuelle Werte.'**
  String get weightTrendInsufficient;

  /// No description provided for @weightTrendLower.
  ///
  /// In de, this message translates to:
  /// **'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt niedriger.'**
  String get weightTrendLower;

  /// No description provided for @weightTrendStable.
  ///
  /// In de, this message translates to:
  /// **'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt ähnlich.'**
  String get weightTrendStable;

  /// No description provided for @weightTrendHigher.
  ///
  /// In de, this message translates to:
  /// **'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt höher.'**
  String get weightTrendHigher;

  /// No description provided for @addWeight.
  ///
  /// In de, this message translates to:
  /// **'Eintragen'**
  String get addWeight;

  /// No description provided for @bodyMeasurementsOptional.
  ///
  /// In de, this message translates to:
  /// **'Körpermaße (optional)'**
  String get bodyMeasurementsOptional;

  /// No description provided for @noBodyMeasurements.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Maße dokumentiert. Werte bleiben neutral und lokal.'**
  String get noBodyMeasurements;

  /// No description provided for @recordMeasurement.
  ///
  /// In de, this message translates to:
  /// **'Messen'**
  String get recordMeasurement;

  /// No description provided for @documentedBodyMeasurements.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte Körpermaße'**
  String get documentedBodyMeasurements;

  /// No description provided for @noBodyMeasurementsRecorded.
  ///
  /// In de, this message translates to:
  /// **'Keine Messungen vorhanden.'**
  String get noBodyMeasurementsRecorded;

  /// No description provided for @deleteMeasurement.
  ///
  /// In de, this message translates to:
  /// **'Messung löschen'**
  String get deleteMeasurement;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @deleteMeasurementQuestion.
  ///
  /// In de, this message translates to:
  /// **'Messung löschen?'**
  String get deleteMeasurementQuestion;

  /// No description provided for @deleteMeasurementDetail.
  ///
  /// In de, this message translates to:
  /// **'Diese lokale Messung wird dauerhaft entfernt.'**
  String get deleteMeasurementDetail;

  /// No description provided for @measurementDeleteFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Messung konnte nicht gelöscht werden.'**
  String get measurementDeleteFailed;

  /// No description provided for @recordBodyMeasurement.
  ///
  /// In de, this message translates to:
  /// **'Körpermaß dokumentieren'**
  String get recordBodyMeasurement;

  /// No description provided for @bodyMeasurementNeutralNote.
  ///
  /// In de, this message translates to:
  /// **'Optionaler lokaler Verlauf, keine Bewertung deines Körpers oder Gesundheitszustands.'**
  String get bodyMeasurementNeutralNote;

  /// No description provided for @measurementSite.
  ///
  /// In de, this message translates to:
  /// **'Messstelle'**
  String get measurementSite;

  /// No description provided for @circumferenceInCentimeters.
  ///
  /// In de, this message translates to:
  /// **'Umfang in cm'**
  String get circumferenceInCentimeters;

  /// No description provided for @bodyMeasurementInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Wert zwischen 20 und 300 cm eingeben.'**
  String get bodyMeasurementInvalid;

  /// No description provided for @bodyMeasurementSummary.
  ///
  /// In de, this message translates to:
  /// **'{type}: {value} cm'**
  String bodyMeasurementSummary(Object type, Object value);

  /// No description provided for @bodyMeasurementWaist.
  ///
  /// In de, this message translates to:
  /// **'Taille'**
  String get bodyMeasurementWaist;

  /// No description provided for @bodyMeasurementHip.
  ///
  /// In de, this message translates to:
  /// **'Hüfte'**
  String get bodyMeasurementHip;

  /// No description provided for @bodyMeasurementChest.
  ///
  /// In de, this message translates to:
  /// **'Brustkorb'**
  String get bodyMeasurementChest;

  /// No description provided for @bodyMeasurementUpperArm.
  ///
  /// In de, this message translates to:
  /// **'Oberarm'**
  String get bodyMeasurementUpperArm;

  /// No description provided for @bodyMeasurementThigh.
  ///
  /// In de, this message translates to:
  /// **'Oberschenkel'**
  String get bodyMeasurementThigh;

  /// No description provided for @labResultsTitle.
  ///
  /// In de, this message translates to:
  /// **'Laborwerte dokumentieren'**
  String get labResultsTitle;

  /// No description provided for @labResultsDisclosure.
  ///
  /// In de, this message translates to:
  /// **'CarePilot speichert den abgelesenen Wert und den Referenzbereich des konkreten Labors. Die App interpretiert keine Diagnose, überträgt keine Bereiche zwischen Laboren und empfiehlt keine Therapieänderung.'**
  String get labResultsDisclosure;

  /// No description provided for @transferLabValue.
  ///
  /// In de, this message translates to:
  /// **'Wert manuell übertragen'**
  String get transferLabValue;

  /// No description provided for @noLabResults.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Laborwerte lokal dokumentiert.'**
  String get noLabResults;

  /// No description provided for @labResultDetails.
  ///
  /// In de, this message translates to:
  /// **'{date} · Quelle: {source}{range}'**
  String labResultDetails(Object date, Object source, Object range);

  /// No description provided for @labResultValue.
  ///
  /// In de, this message translates to:
  /// **'{value} {unit}'**
  String labResultValue(Object value, Object unit);

  /// No description provided for @deleteLabResult.
  ///
  /// In de, this message translates to:
  /// **'Wert löschen'**
  String get deleteLabResult;

  /// No description provided for @labResultOutsideNote.
  ///
  /// In de, this message translates to:
  /// **'„Außerhalb“ bedeutet nur: außerhalb des von dir eingetragenen Laborbereichs. Ursachen und Handlungsbedarf müssen fachlich beurteilt werden.'**
  String get labResultOutsideNote;

  /// No description provided for @transferLabValueTitle.
  ///
  /// In de, this message translates to:
  /// **'Laborwert übertragen'**
  String get transferLabValueTitle;

  /// No description provided for @labResultName.
  ///
  /// In de, this message translates to:
  /// **'Bezeichnung'**
  String get labResultName;

  /// No description provided for @labResultValueLabel.
  ///
  /// In de, this message translates to:
  /// **'Wert'**
  String get labResultValueLabel;

  /// No description provided for @labResultUnit.
  ///
  /// In de, this message translates to:
  /// **'Einheit'**
  String get labResultUnit;

  /// No description provided for @labResultMinimumOptional.
  ///
  /// In de, this message translates to:
  /// **'Labor-Minimum (optional)'**
  String get labResultMinimumOptional;

  /// No description provided for @labResultMaximumOptional.
  ///
  /// In de, this message translates to:
  /// **'Labor-Maximum (optional)'**
  String get labResultMaximumOptional;

  /// No description provided for @labResultSource.
  ///
  /// In de, this message translates to:
  /// **'Quelle/Labor'**
  String get labResultSource;

  /// No description provided for @labResultDefaultSource.
  ///
  /// In de, this message translates to:
  /// **'Manuell vom Laborbefund'**
  String get labResultDefaultSource;

  /// No description provided for @labResultInvalid.
  ///
  /// In de, this message translates to:
  /// **'Wert, Einheit und Laborbereich prüfen.'**
  String get labResultInvalid;

  /// No description provided for @labResultRange.
  ///
  /// In de, this message translates to:
  /// **' · Laborbereich {minimum}–{maximum} {unit}'**
  String labResultRange(Object minimum, Object maximum, Object unit);

  /// No description provided for @trendPriorityMoreMealDays.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeiten an mehr Tagen vollständig erfassen'**
  String get trendPriorityMoreMealDays;

  /// No description provided for @trendPriorityProtein.
  ///
  /// In de, this message translates to:
  /// **'Proteinversorgung regelmäßig ergänzen'**
  String get trendPriorityProtein;

  /// No description provided for @trendPriorityFiber.
  ///
  /// In de, this message translates to:
  /// **'Ballaststoff- und Gemüsevielfalt erhöhen'**
  String get trendPriorityFiber;

  /// No description provided for @trendPriorityMedication.
  ///
  /// In de, this message translates to:
  /// **'Einnahmen konsistenter dokumentieren'**
  String get trendPriorityMedication;

  /// No description provided for @trendPriorityKeepRoutines.
  ///
  /// In de, this message translates to:
  /// **'Bestehende Routinen beibehalten'**
  String get trendPriorityKeepRoutines;

  /// No description provided for @trendLimitationIncompleteMeals.
  ///
  /// In de, this message translates to:
  /// **'Nicht alle Tage enthalten vollständige Mahlzeiten'**
  String get trendLimitationIncompleteMeals;

  /// No description provided for @trendEstimatedFoods.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Lebensmittel wurde geschätzt} other{{count} Lebensmittel wurden geschätzt}}'**
  String trendEstimatedFoods(int count);

  /// No description provided for @trendLimitationNoMedicationPlans.
  ///
  /// In de, this message translates to:
  /// **'Keine Einnahmepläne für eine Adhärenzbewertung vorhanden'**
  String get trendLimitationNoMedicationPlans;

  /// No description provided for @polypharmacyDashboardTitle.
  ///
  /// In de, this message translates to:
  /// **'Medikamentenliste auf einen Blick'**
  String get polypharmacyDashboardTitle;

  /// No description provided for @polypharmacyDashboardBoundary.
  ///
  /// In de, this message translates to:
  /// **'Diese Übersicht zählt und ordnet deine dokumentierten Angaben. Sie beurteilt keine Verträglichkeit und gibt keine Dosierungs- oder Einnahmeanweisung.'**
  String get polypharmacyDashboardBoundary;

  /// No description provided for @polypharmacyDashboardEmpty.
  ///
  /// In de, this message translates to:
  /// **'Für heute liegen keine vollständigen aktiven Medikamentenpläne vor.'**
  String get polypharmacyDashboardEmpty;

  /// No description provided for @polypharmacyActivePlans.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 aktiver Plan} other{{count} aktive Pläne}}'**
  String polypharmacyActivePlans(int count);

  /// No description provided for @polypharmacyActiveIngredientEntries.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Wirkstoff-Eintrag} other{{count} Wirkstoff-Einträge}}'**
  String polypharmacyActiveIngredientEntries(int count);

  /// No description provided for @polypharmacyUniqueIngredientNames.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 unterschiedlicher Wirkstoffname} other{{count} unterschiedliche Wirkstoffnamen}}'**
  String polypharmacyUniqueIngredientNames(int count);

  /// No description provided for @polypharmacyByPrescriber.
  ///
  /// In de, this message translates to:
  /// **'Nach verordnender Stelle'**
  String get polypharmacyByPrescriber;

  /// No description provided for @polypharmacyPrescriberUndocumented.
  ///
  /// In de, this message translates to:
  /// **'Nicht dokumentiert'**
  String get polypharmacyPrescriberUndocumented;

  /// No description provided for @polypharmacyReconciliationList.
  ///
  /// In de, this message translates to:
  /// **'Liste zum Abgleichen'**
  String get polypharmacyReconciliationList;

  /// No description provided for @polypharmacyReviewQuestions.
  ///
  /// In de, this message translates to:
  /// **'Neutrale Fragen für Apotheke oder Termin'**
  String get polypharmacyReviewQuestions;

  /// No description provided for @polypharmacyDuplicateIngredient.
  ///
  /// In de, this message translates to:
  /// **'Der dokumentierte Wirkstoff „{ingredient}“ erscheint in mehr als einem aktiven Plan: {plans}.'**
  String polypharmacyDuplicateIngredient(Object ingredient, Object plans);

  /// No description provided for @polypharmacySharedClass.
  ///
  /// In de, this message translates to:
  /// **'Mehrere dokumentierte Wirkstoffe tragen die gleiche hinterlegte Kategorie „{category}“: {ingredients}.'**
  String polypharmacySharedClass(Object category, Object ingredients);

  /// No description provided for @polypharmacyListAndMore.
  ///
  /// In de, this message translates to:
  /// **'{items} und {count, plural, =1{1 weitere} other{{count} weitere}}'**
  String polypharmacyListAndMore(Object items, int count);

  /// No description provided for @polypharmacyQuestionCurrentList.
  ///
  /// In de, this message translates to:
  /// **'Ist meine aktuelle Medikamentenliste vollständig und aktuell dokumentiert?'**
  String get polypharmacyQuestionCurrentList;

  /// No description provided for @polypharmacyQuestionMultiplePrescribers.
  ///
  /// In de, this message translates to:
  /// **'Können wir die Einträge aus verschiedenen verordnenden Stellen gemeinsam abgleichen?'**
  String get polypharmacyQuestionMultiplePrescribers;

  /// No description provided for @polypharmacyQuestionMissingPrescriber.
  ///
  /// In de, this message translates to:
  /// **'Bei welchen Einträgen sollte ich die verordnende Stelle noch ergänzen?'**
  String get polypharmacyQuestionMissingPrescriber;

  /// No description provided for @polypharmacyQuestionDuplicateIngredients.
  ///
  /// In de, this message translates to:
  /// **'Können wir die mehrfach dokumentierten Wirkstoffnamen auf meiner Liste gemeinsam abgleichen?'**
  String get polypharmacyQuestionDuplicateIngredients;

  /// No description provided for @polypharmacyQuestionSharedClasses.
  ///
  /// In de, this message translates to:
  /// **'Können wir die dokumentierten Kategorien auf meiner Liste gemeinsam durchgehen?'**
  String get polypharmacyQuestionSharedClasses;

  /// No description provided for @todayQuestionTitle.
  ///
  /// In de, this message translates to:
  /// **'Was ist heute sinnvoll?'**
  String get todayQuestionTitle;

  /// No description provided for @todayQuestionSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Eine priorisierte Handlung – nachvollziehbar aus deinen lokalen Daten.'**
  String get todayQuestionSubtitle;

  /// No description provided for @todayMoreOptions.
  ///
  /// In de, this message translates to:
  /// **'Weitere sinnvolle Optionen'**
  String get todayMoreOptions;

  /// No description provided for @todayBestNextAction.
  ///
  /// In de, this message translates to:
  /// **'Beste nächste Handlung'**
  String get todayBestNextAction;

  /// No description provided for @todayAlternative.
  ///
  /// In de, this message translates to:
  /// **'Alternative'**
  String get todayAlternative;

  /// No description provided for @recommendationWhy.
  ///
  /// In de, this message translates to:
  /// **'Warum sehe ich das?'**
  String get recommendationWhy;

  /// No description provided for @recommendationSources.
  ///
  /// In de, this message translates to:
  /// **'Quellen: {sources}'**
  String recommendationSources(Object sources);

  /// No description provided for @recommendationLimitations.
  ///
  /// In de, this message translates to:
  /// **'Grenzen: {limitations}'**
  String recommendationLimitations(Object limitations);

  /// No description provided for @todayNutrition.
  ///
  /// In de, this message translates to:
  /// **'Ernährung'**
  String get todayNutrition;

  /// No description provided for @todayCalorieRange.
  ///
  /// In de, this message translates to:
  /// **'{minimum}–{maximum} kcal sinnvoller Bereich'**
  String todayCalorieRange(Object minimum, Object maximum);

  /// No description provided for @todayConfirmedMeals.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 bestätigte Mahlzeit} other{{count} bestätigte Mahlzeiten}}'**
  String todayConfirmedMeals(int count);

  /// No description provided for @todayProteinFiber.
  ///
  /// In de, this message translates to:
  /// **'{protein} g Protein · {fiber} g Ballaststoffe'**
  String todayProteinFiber(Object protein, Object fiber);

  /// No description provided for @todayMedicationSupplements.
  ///
  /// In de, this message translates to:
  /// **'Medikamente & Supplements'**
  String get todayMedicationSupplements;

  /// No description provided for @todayActivePlans.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 aktiver Plan} other{{count} aktive Pläne}}'**
  String todayActivePlans(int count);

  /// No description provided for @todayIntakesDocumented.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Heute keine Einnahme dokumentiert} =1{Heute 1 Einnahme dokumentiert} other{Heute {count} Einnahmen dokumentiert}}'**
  String todayIntakesDocumented(int count);

  /// No description provided for @todaySafetyCheckPending.
  ///
  /// In de, this message translates to:
  /// **'Prüfung offen'**
  String get todaySafetyCheckPending;

  /// No description provided for @todayOptionalFastingWindow.
  ///
  /// In de, this message translates to:
  /// **'Optionales Fastenfenster'**
  String get todayOptionalFastingWindow;

  /// No description provided for @todayFastingCurrent.
  ///
  /// In de, this message translates to:
  /// **'Fastenfenster · noch {duration}'**
  String todayFastingCurrent(Object duration);

  /// No description provided for @todayFastingNext.
  ///
  /// In de, this message translates to:
  /// **'Nächstes Fastenfenster in {duration}'**
  String todayFastingNext(Object duration);

  /// No description provided for @todayFastingSchedule.
  ///
  /// In de, this message translates to:
  /// **'{schedule} · {fastingHours}:{eatingHours} Rhythmus'**
  String todayFastingSchedule(
    Object schedule,
    int fastingHours,
    int eatingHours,
  );

  /// No description provided for @todayFastingWithFood.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 hinterlegter Einnahmehinweis „mit Nahrung“ im Zeitfenster} other{{count} hinterlegte Einnahmehinweise „mit Nahrung“ im Zeitfenster}}'**
  String todayFastingWithFood(int count);

  /// No description provided for @todayFastingSafetyNote.
  ///
  /// In de, this message translates to:
  /// **'Einnahmepläne nie wegen des Fastens ändern. Prüfe den Beipackzettel oder frage die Apotheke.'**
  String get todayFastingSafetyNote;

  /// No description provided for @todayFastingUnknownFoodNote.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Einnahmeplan liegt im Zeitfenster, aber ohne Nahrungshinweis. Ergänze ihn nur aus deinem bestehenden Plan oder dem Beipackzettel.} other{{count} Einnahmepläne liegen im Zeitfenster, aber ohne Nahrungshinweis. Ergänze sie nur aus deinen bestehenden Plänen oder den Beipackzetteln.}}'**
  String todayFastingUnknownFoodNote(int count);

  /// No description provided for @todayFastingNeutralNote.
  ///
  /// In de, this message translates to:
  /// **'Eine optionale Zeitansicht, keine Ernährungs- oder Gesundheitsanweisung.'**
  String get todayFastingNeutralNote;

  /// No description provided for @durationHours.
  ///
  /// In de, this message translates to:
  /// **'{hours} h'**
  String durationHours(int hours);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In de, this message translates to:
  /// **'{hours} h {minutes} Min.'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @todayPrivateDocumentation.
  ///
  /// In de, this message translates to:
  /// **'Private Dokumentationsübersicht'**
  String get todayPrivateDocumentation;

  /// No description provided for @todayDocumentedLocally.
  ///
  /// In de, this message translates to:
  /// **'Heute lokal dokumentiert'**
  String get todayDocumentedLocally;

  /// No description provided for @todayDocumentationOptional.
  ///
  /// In de, this message translates to:
  /// **'Dokumentation bleibt freiwillig'**
  String get todayDocumentationOptional;

  /// No description provided for @todayDocumentedDays.
  ///
  /// In de, this message translates to:
  /// **'{count} von 14 Tagen mit einem lokalen Eintrag'**
  String todayDocumentedDays(int count);

  /// No description provided for @todayConsecutiveDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 zusammenhängender Tag} other{{count} zusammenhängende Tage}}'**
  String todayConsecutiveDays(int count);

  /// No description provided for @todayConsistencyFootnote.
  ///
  /// In de, this message translates to:
  /// **'Keine Zielvorgabe, kein Verlust und keine Benachrichtigungen. Diese Ansicht bleibt auf diesem Gerät.'**
  String get todayConsistencyFootnote;

  /// No description provided for @todayWater.
  ///
  /// In de, this message translates to:
  /// **'Trinken'**
  String get todayWater;

  /// No description provided for @todayWaterDocumented.
  ///
  /// In de, this message translates to:
  /// **'{milliliters} ml heute dokumentiert'**
  String todayWaterDocumented(Object milliliters);

  /// No description provided for @todayWaterNote.
  ///
  /// In de, this message translates to:
  /// **'Nur bestätigte Mengen; kein individuelles Trinkziel wird vorgegeben.'**
  String get todayWaterNote;

  /// No description provided for @todayAddWater.
  ///
  /// In de, this message translates to:
  /// **'+{milliliters} ml'**
  String todayAddWater(int milliliters);

  /// No description provided for @todayWaterSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Wasser konnte nicht lokal gespeichert werden.'**
  String get todayWaterSaveFailed;

  /// No description provided for @todayActivityRecovery.
  ///
  /// In de, this message translates to:
  /// **'Aktivität & Erholung'**
  String get todayActivityRecovery;

  /// No description provided for @todaySleepHours.
  ///
  /// In de, this message translates to:
  /// **'{hours} Stunden Schlaf'**
  String todaySleepHours(Object hours);

  /// No description provided for @todayNoSleepData.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Schlafdaten'**
  String get todayNoSleepData;

  /// No description provided for @todayStepsImported.
  ///
  /// In de, this message translates to:
  /// **'{steps} Schritte importiert'**
  String todayStepsImported(Object steps);

  /// No description provided for @todayHealthAccessOptional.
  ///
  /// In de, this message translates to:
  /// **'Health-Zugriff optional verbinden'**
  String get todayHealthAccessOptional;

  /// No description provided for @recommendationMedicationTitle.
  ///
  /// In de, this message translates to:
  /// **'Geplante Einnahme prüfen'**
  String get recommendationMedicationTitle;

  /// No description provided for @recommendationMedicationDue.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Eine Einnahme ist laut deinem hinterlegten Plan fällig.} other{{count} Einnahmen sind laut deinem hinterlegten Plan fällig.}}'**
  String recommendationMedicationDue(int count);

  /// No description provided for @recommendationMedicationAction.
  ///
  /// In de, this message translates to:
  /// **'Dokumentiere die Einnahme. Bei Unsicherheit nicht eigenständig nachholen oder dosieren.'**
  String get recommendationMedicationAction;

  /// No description provided for @recommendationQualityTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenbasis vervollständigen'**
  String get recommendationQualityTitle;

  /// No description provided for @recommendationQualityExplanation.
  ///
  /// In de, this message translates to:
  /// **'Für eine belastbare Tagesempfehlung fehlen noch bestätigte Angaben.'**
  String get recommendationQualityExplanation;

  /// No description provided for @recommendationQualityAction.
  ///
  /// In de, this message translates to:
  /// **'Erfasse deine letzte Mahlzeit oder dein aktuelles Energielevel.'**
  String get recommendationQualityAction;

  /// No description provided for @recommendationNutritionProtein.
  ///
  /// In de, this message translates to:
  /// **'Protein'**
  String get recommendationNutritionProtein;

  /// No description provided for @recommendationNutritionFiber.
  ///
  /// In de, this message translates to:
  /// **'Ballaststoffe'**
  String get recommendationNutritionFiber;

  /// No description provided for @recommendationNutritionProteinFiber.
  ///
  /// In de, this message translates to:
  /// **'Protein und Ballaststoffe'**
  String get recommendationNutritionProteinFiber;

  /// No description provided for @recommendationNutritionTitle.
  ///
  /// In de, this message translates to:
  /// **'{nutrients} sinnvoll ergänzen'**
  String recommendationNutritionTitle(Object nutrients);

  /// No description provided for @recommendationNutritionExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die bisher bestätigten Mahlzeiten liegen heute vor allem bei {nutrients} unter deinem Zielbereich.'**
  String recommendationNutritionExplanation(Object nutrients);

  /// No description provided for @recommendationNutritionAction.
  ///
  /// In de, this message translates to:
  /// **'Ergänze bei der nächsten Mahlzeit eine bereits von dir verträgliche Protein- oder Ballaststoffquelle und bestätige die Portion.'**
  String get recommendationNutritionAction;

  /// No description provided for @recommendationRecoveryTitle.
  ///
  /// In de, this message translates to:
  /// **'Belastung heute moderat halten'**
  String get recommendationRecoveryTitle;

  /// No description provided for @recommendationRecoveryExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die erfasste Schlafdauer lag unter sechs Stunden. Ein einzelner Wert ist keine Diagnose.'**
  String get recommendationRecoveryExplanation;

  /// No description provided for @recommendationRecoveryAction.
  ///
  /// In de, this message translates to:
  /// **'Wähle einen lockeren Spaziergang oder Mobility statt hoher Intensität.'**
  String get recommendationRecoveryAction;

  /// No description provided for @recommendationTrainingTitle.
  ///
  /// In de, this message translates to:
  /// **'Trainingsbelastung bewusst prüfen'**
  String get recommendationTrainingTitle;

  /// No description provided for @recommendationTrainingExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die bestätigten Einheiten der letzten drei Tage summieren sich auf {minutes} Minuten; {highEffort} davon wurden als hoch anstrengend markiert.'**
  String recommendationTrainingExplanation(int minutes, int highEffort);

  /// No description provided for @recommendationTrainingAction.
  ///
  /// In de, this message translates to:
  /// **'Prüfe Energie, Muskelkater und Beschwerden. Wenn du dich nicht erholt fühlst, wähle heute eine lockere Einheit oder Pause.'**
  String get recommendationTrainingAction;

  /// No description provided for @recommendationActivityTitle.
  ///
  /// In de, this message translates to:
  /// **'Kurze Bewegungspause einplanen'**
  String get recommendationActivityTitle;

  /// No description provided for @recommendationActivityExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die bisher importierte Tagesaktivität ist niedrig.'**
  String get recommendationActivityExplanation;

  /// No description provided for @recommendationActivityAction.
  ///
  /// In de, this message translates to:
  /// **'Wenn es sich gut anfühlt: 15–25 Minuten locker gehen.'**
  String get recommendationActivityAction;

  /// No description provided for @recommendationWorkoutTitle.
  ///
  /// In de, this message translates to:
  /// **'Passende Bewegung einplanen'**
  String get recommendationWorkoutTitle;

  /// No description provided for @recommendationWorkoutExplanation.
  ///
  /// In de, this message translates to:
  /// **'In den bestätigten Daten liegt seit mindestens drei Tagen keine Trainingseinheit vor.'**
  String get recommendationWorkoutExplanation;

  /// No description provided for @recommendationWorkoutAction.
  ///
  /// In de, this message translates to:
  /// **'Wähle passend zu Zeit und Befinden Krafttraining, 20–30 Minuten lockeres Cardio oder Mobility.'**
  String get recommendationWorkoutAction;

  /// No description provided for @recommendationSourceLocalMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Einnahmeplan'**
  String get recommendationSourceLocalMedicationPlan;

  /// No description provided for @recommendationSourceDataQuality.
  ///
  /// In de, this message translates to:
  /// **'Lokale Datenqualitätsprüfung'**
  String get recommendationSourceDataQuality;

  /// No description provided for @recommendationSourceConfirmedMeals.
  ///
  /// In de, this message translates to:
  /// **'Bestätigte Mahlzeiten'**
  String get recommendationSourceConfirmedMeals;

  /// No description provided for @recommendationSourceLocalTargets.
  ///
  /// In de, this message translates to:
  /// **'Lokale Zielbereiche'**
  String get recommendationSourceLocalTargets;

  /// No description provided for @recommendationSourceImportedSleep.
  ///
  /// In de, this message translates to:
  /// **'Importierte Schlafdauer'**
  String get recommendationSourceImportedSleep;

  /// No description provided for @recommendationSourceManualWorkouts.
  ///
  /// In de, this message translates to:
  /// **'Bestätigte manuelle Workouts'**
  String get recommendationSourceManualWorkouts;

  /// No description provided for @recommendationSourceImportedSteps.
  ///
  /// In de, this message translates to:
  /// **'Importierte Schritte'**
  String get recommendationSourceImportedSteps;

  /// No description provided for @recommendationLimitNoDosing.
  ///
  /// In de, this message translates to:
  /// **'Keine Dosierungs- oder Therapieempfehlung'**
  String get recommendationLimitNoDosing;

  /// No description provided for @recommendationLimitNoMissingDataConclusion.
  ///
  /// In de, this message translates to:
  /// **'Keine Schlussfolgerung aus fehlenden Daten'**
  String get recommendationLimitNoMissingDataConclusion;

  /// No description provided for @recommendationLimitEstimatedFood.
  ///
  /// In de, this message translates to:
  /// **'Mindestens ein Lebensmittel wurde geschätzt'**
  String get recommendationLimitEstimatedFood;

  /// No description provided for @recommendationLimitAllergies.
  ///
  /// In de, this message translates to:
  /// **'Hinterlegte Allergien und Unverträglichkeiten haben bei jeder Auswahl Vorrang'**
  String get recommendationLimitAllergies;

  /// No description provided for @recommendationLimitNoMedicalCause.
  ///
  /// In de, this message translates to:
  /// **'Keine medizinische Ursache abgeleitet'**
  String get recommendationLimitNoMedicalCause;

  /// No description provided for @recommendationLimitTrainingNotDiagnostic.
  ///
  /// In de, this message translates to:
  /// **'Subjektive Anstrengung und Dauer ersetzen keine medizinische Belastungsdiagnostik'**
  String get recommendationLimitTrainingNotDiagnostic;

  /// No description provided for @recommendationLimitInjuriesFirst.
  ///
  /// In de, this message translates to:
  /// **'Verletzungen und Beschwerden haben Vorrang'**
  String get recommendationLimitInjuriesFirst;

  /// No description provided for @recommendationLimitSymptomsFirst.
  ///
  /// In de, this message translates to:
  /// **'Beschwerden und Verletzungen haben Vorrang'**
  String get recommendationLimitSymptomsFirst;

  /// No description provided for @recommendationLimitNoCurrentRuleSource.
  ///
  /// In de, this message translates to:
  /// **'Keine aktuelle fachliche Regelquelle verfügbar'**
  String get recommendationLimitNoCurrentRuleSource;

  /// No description provided for @mealEntryReviewChanged.
  ///
  /// In de, this message translates to:
  /// **'Profil- oder Produktangaben haben sich geändert. Bitte die aktuelle Prüfung erneut ansehen.'**
  String get mealEntryReviewChanged;

  /// No description provided for @mealEntryReviewSemanticLabel.
  ///
  /// In de, this message translates to:
  /// **'Prüfung vor dem lokalen Speichern'**
  String get mealEntryReviewSemanticLabel;

  /// No description provided for @mealEntryUnavailableFoodMessage.
  ///
  /// In de, this message translates to:
  /// **'Mindestens ein ausgewähltes Lebensmittel wurde geändert oder ist nicht mehr verfügbar. Der Eintrag wird deshalb nicht gespeichert.'**
  String get mealEntryUnavailableFoodMessage;

  /// No description provided for @mealEntryUnavailableProfileMessage.
  ///
  /// In de, this message translates to:
  /// **'Das Profil ist noch nicht geladen oder nicht verfügbar. Die ausgewählten Lebensmittel werden deshalb nicht gespeichert.'**
  String get mealEntryUnavailableProfileMessage;

  /// No description provided for @mealEntrySelectedFoods.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählt: {foods}'**
  String mealEntrySelectedFoods(Object foods);

  /// No description provided for @mealEntrySafetyBoundary.
  ///
  /// In de, this message translates to:
  /// **'Diese Prüfung vergleicht nur gelistete Produkt- und aktuelle Profilangaben. Sie bestätigt nicht, ob ein Lebensmittel für dich geeignet ist.'**
  String get mealEntrySafetyBoundary;

  /// No description provided for @mealEntryLocalOnlyBoundary.
  ///
  /// In de, this message translates to:
  /// **'Du kannst zum Bearbeiten zurückkehren. Wenn du fortfährst, wird nur ein lokaler Tagebucheintrag gespeichert; daraus folgt keine Eignungs- oder Sicherheitsentscheidung.'**
  String get mealEntryLocalOnlyBoundary;

  /// No description provided for @mealEntryAcknowledgementTitle.
  ///
  /// In de, this message translates to:
  /// **'Hinweise gelesen'**
  String get mealEntryAcknowledgementTitle;

  /// No description provided for @mealEntryAcknowledgementSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Ich möchte den Eintrag nur lokal dokumentieren.'**
  String get mealEntryAcknowledgementSubtitle;

  /// No description provided for @mealEntryBackToEditing.
  ///
  /// In de, this message translates to:
  /// **'Zurück zum Bearbeiten'**
  String get mealEntryBackToEditing;

  /// No description provided for @mealEntryFoodUnavailableTitle.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel nicht verfügbar'**
  String get mealEntryFoodUnavailableTitle;

  /// No description provided for @mealEntryProfileUnavailableTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil nicht verfügbar'**
  String get mealEntryProfileUnavailableTitle;

  /// No description provided for @mealEntryConflictsTitle.
  ///
  /// In de, this message translates to:
  /// **'Profilhinweise im Eintrag'**
  String get mealEntryConflictsTitle;

  /// No description provided for @mealEntryUnclearDataTitle.
  ///
  /// In de, this message translates to:
  /// **'Allergenangaben unvollständig'**
  String get mealEntryUnclearDataTitle;

  /// No description provided for @mealEntryProfileNotConfiguredTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein persönlicher Abgleich eingerichtet'**
  String get mealEntryProfileNotConfiguredTitle;

  /// No description provided for @mealEntryFoodUnavailableDetail.
  ///
  /// In de, this message translates to:
  /// **'Dieses Lebensmittel ist nicht mehr in den aktuellen lokalen Produktdaten verfügbar.'**
  String get mealEntryFoodUnavailableDetail;

  /// No description provided for @mealEntryConflictDetailNoTags.
  ///
  /// In de, this message translates to:
  /// **'In den gelisteten Angaben gibt es einen zu deinem Profil passenden Hinweis.'**
  String get mealEntryConflictDetailNoTags;

  /// No description provided for @mealEntryConflictDetailTags.
  ///
  /// In de, this message translates to:
  /// **'Passende gelistete Angabe: {terms}.'**
  String mealEntryConflictDetailTags(Object terms);

  /// No description provided for @mealEntryUnclearDetail.
  ///
  /// In de, this message translates to:
  /// **'Allergen- oder Spurenangaben sind für dieses Lebensmittel nicht vollständig verfügbar.'**
  String get mealEntryUnclearDetail;

  /// No description provided for @mealEntryProfileNotConfiguredDetail.
  ///
  /// In de, this message translates to:
  /// **'Für dein Profil sind keine passenden Allergie- oder Sicherheitsangaben hinterlegt. Ein individueller Abgleich ist nicht möglich.'**
  String get mealEntryProfileNotConfiguredDetail;

  /// No description provided for @mealEntryProfileUnavailableDetail.
  ///
  /// In de, this message translates to:
  /// **'Profil ist nicht verfügbar.'**
  String get mealEntryProfileUnavailableDetail;

  /// No description provided for @mealEntryNoListedConflictDetail.
  ///
  /// In de, this message translates to:
  /// **'Keine passende gelistete Angabe gefunden.'**
  String get mealEntryNoListedConflictDetail;

  /// No description provided for @mealEntryTraceLabel.
  ///
  /// In de, this message translates to:
  /// **'Spuren: {term}'**
  String mealEntryTraceLabel(Object term);

  /// No description provided for @mealEntryCopyYesterdayScopeDescription.
  ///
  /// In de, this message translates to:
  /// **'Diese einmalige Bestätigung gilt für alle neuen Mahlzeiten, die von gestern übernommen werden.'**
  String get mealEntryCopyYesterdayScopeDescription;

  /// No description provided for @reportShareSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Teilbarer Bericht'**
  String get reportShareSectionTitle;

  /// No description provided for @textReportShareTitle.
  ///
  /// In de, this message translates to:
  /// **'Gesundheitsbericht teilen'**
  String get textReportShareTitle;

  /// No description provided for @textReportShareSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erzeugt lokal eine unverschlüsselte Textdatei mit Wochenwerten, Einnahmeplänen, Beobachtungen, Workouts und Laborwerten.'**
  String get textReportShareSubtitle;

  /// No description provided for @pdfReportShareTitle.
  ///
  /// In de, this message translates to:
  /// **'Gesundheitsbericht als PDF teilen'**
  String get pdfReportShareTitle;

  /// No description provided for @pdfReportShareSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erzeugt lokal eine unverschlüsselte PDF desselben gewählten Zeitraums. Teile sie nur bewusst.'**
  String get pdfReportShareSubtitle;

  /// No description provided for @csvExportTitle.
  ///
  /// In de, this message translates to:
  /// **'CSV-Daten exportieren'**
  String get csvExportTitle;

  /// No description provided for @csvExportSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wähle einen Zeitraum für Mahlzeiten, Gewicht, Körpermessungen und Laborwerte. Die Dateien sind unverschlüsselt.'**
  String get csvExportSubtitle;

  /// No description provided for @reportDateRangeHelp.
  ///
  /// In de, this message translates to:
  /// **'Berichtszeitraum auswählen'**
  String get reportDateRangeHelp;

  /// No description provided for @textReportConfirmationTitle.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselten Bericht erstellen?'**
  String get textReportConfirmationTitle;

  /// No description provided for @pdfReportConfirmationTitle.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselte PDF erstellen?'**
  String get pdfReportConfirmationTitle;

  /// No description provided for @textReportShareConsent.
  ///
  /// In de, this message translates to:
  /// **'Die Datei enthält sensible Gesundheitsdaten des gewählten Zeitraums im Klartext. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.'**
  String get textReportShareConsent;

  /// No description provided for @pdfReportShareConsent.
  ///
  /// In de, this message translates to:
  /// **'Die PDF enthält sensible Gesundheitsdaten des gewählten Zeitraums und ist nicht verschlüsselt. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.'**
  String get pdfReportShareConsent;

  /// No description provided for @reportGenerateAction.
  ///
  /// In de, this message translates to:
  /// **'Bericht erzeugen'**
  String get reportGenerateAction;

  /// No description provided for @pdfReportShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'CarePilot Gesundheitsbericht (PDF)'**
  String get pdfReportShareFileTitle;

  /// No description provided for @textReportShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'CarePilot Gesundheitsbericht'**
  String get textReportShareFileTitle;

  /// No description provided for @pdfReportUnsupportedCharacters.
  ///
  /// In de, this message translates to:
  /// **'Der PDF-Bericht enthält Zeichen, die dieses lokale PDF nicht verlustfrei darstellen kann. Teile den Textbericht oder entferne das Zeichen aus den Angaben.'**
  String get pdfReportUnsupportedCharacters;

  /// No description provided for @reportNoExportableContents.
  ///
  /// In de, this message translates to:
  /// **'Der Bericht enthält keine exportierbaren Inhalte oder ist zu umfangreich.'**
  String get reportNoExportableContents;

  /// No description provided for @reportShareFailed.
  ///
  /// In de, this message translates to:
  /// **'Bericht konnte nicht erstellt oder geteilt werden.'**
  String get reportShareFailed;

  /// No description provided for @csvDateRangeHelp.
  ///
  /// In de, this message translates to:
  /// **'CSV-Zeitraum auswählen'**
  String get csvDateRangeHelp;

  /// No description provided for @csvShareConfirmationTitle.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselte CSV-Dateien erstellen?'**
  String get csvShareConfirmationTitle;

  /// No description provided for @csvShareConsent.
  ///
  /// In de, this message translates to:
  /// **'Die Dateien enthalten sensible Gesundheitsdaten im Klartext. Die Ausgangsdateien werden nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.'**
  String get csvShareConsent;

  /// No description provided for @csvGenerateAction.
  ///
  /// In de, this message translates to:
  /// **'Dateien erzeugen'**
  String get csvGenerateAction;

  /// No description provided for @csvShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'CarePilot CSV-Export'**
  String get csvShareFileTitle;

  /// No description provided for @csvShareFailed.
  ///
  /// In de, this message translates to:
  /// **'CSV-Export konnte nicht erstellt werden.'**
  String get csvShareFailed;

  /// No description provided for @backupSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Portables, verschlüsseltes Backup'**
  String get backupSectionTitle;

  /// No description provided for @backupExportTitle.
  ///
  /// In de, this message translates to:
  /// **'Backup exportieren'**
  String get backupExportTitle;

  /// No description provided for @backupExportSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Argon2id und AES-256-GCM; Zielort wird von dir gewählt.'**
  String get backupExportSubtitle;

  /// No description provided for @backupShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsseltes CarePilot-Backup'**
  String get backupShareFileTitle;

  /// No description provided for @backupFilePickerLabel.
  ///
  /// In de, this message translates to:
  /// **'CarePilot-Backup'**
  String get backupFilePickerLabel;

  /// No description provided for @pdfReportDocumentTitle.
  ///
  /// In de, this message translates to:
  /// **'CarePilot Gesundheitsbericht'**
  String get pdfReportDocumentTitle;

  /// No description provided for @pdfReportDocumentSubject.
  ///
  /// In de, this message translates to:
  /// **'Lokal erzeugter, unverschlüsselter Gesundheitsbericht'**
  String get pdfReportDocumentSubject;

  /// No description provided for @pdfReportUnencryptedFileNotice.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselte Datei: Nur bewusst teilen. Empfänger und Ziel-App wählst du.'**
  String get pdfReportUnencryptedFileNotice;

  /// No description provided for @sharePrivacyNotice.
  ///
  /// In de, this message translates to:
  /// **'Geteilte Gesundheitsberichte sind unverschlüsselte Dateien. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen CarePilot-Freigabe bereinigt CarePilot nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Verschlüsselte Backups verbleiben am selbst gewählten Speicherort. Bereits exportierte, geteilte oder an externe Anbieter gesendete Kopien werden durch das lokale Löschen nicht entfernt.'**
  String get sharePrivacyNotice;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz im Überblick'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacyLocalStorage.
  ///
  /// In de, this message translates to:
  /// **'CarePilot hat kein Konto, kein CarePilot-Backend, keine Werbung und keine automatische Telemetrie. Gesundheitsdaten werden verschlüsselt auf diesem Gerät gespeichert. System-Backups der App-Daten sind deaktiviert.'**
  String get settingsPrivacyLocalStorage;

  /// No description provided for @settingsPrivacyOptionalTransfers.
  ///
  /// In de, this message translates to:
  /// **'Nur separat aktivierte Funktionen senden Daten: Open Food Facts erhält bei einer gestarteten Abfrage den GTIN-Barcode und technisch notwendige Netzwerkmetadaten. Ein selbst konfigurierter KI-Endpunkt erhält erst nach einer Vorschau und Bestätigung das ausgewählte Lebensmittelbild, begrenzten OCR-Text, die Modellangabe und den API-Schlüssel im Autorisierungs-Header. Der Schlüssel wird sicher auf dem Gerät gespeichert und nicht in CarePilot-Backups aufgenommen. Profil-, Medikamenten-, Labor- und Wearable-Daten werden nicht beigefügt. Für Aufbewahrung, Training, Übermittlung und Sicherheit gelten die Bedingungen des jeweiligen unabhängigen Anbieters.'**
  String get settingsPrivacyOptionalTransfers;

  /// No description provided for @settingsPrivacyBuildNotice.
  ///
  /// In de, this message translates to:
  /// **'Offizielle oder veränderte Builds müssen eine eigene, erreichbare Datenschutzerklärung und verantwortliche Kontaktstelle bereitstellen.'**
  String get settingsPrivacyBuildNotice;

  /// No description provided for @healthReportRangeTitle.
  ///
  /// In de, this message translates to:
  /// **'CarePilot - lokal erzeugter Zeitraumbericht'**
  String get healthReportRangeTitle;

  /// No description provided for @healthReportWeeklyTitle.
  ///
  /// In de, this message translates to:
  /// **'CarePilot - lokal erzeugter Gesundheitsbericht'**
  String get healthReportWeeklyTitle;

  /// No description provided for @healthReportGeneratedAt.
  ///
  /// In de, this message translates to:
  /// **'Erstellt: {value}'**
  String healthReportGeneratedAt(Object value);

  /// No description provided for @healthReportPeriod.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum: {start} bis {end}'**
  String healthReportPeriod(Object start, Object end);

  /// No description provided for @healthReportWellnessNotice.
  ///
  /// In de, this message translates to:
  /// **'Hinweis: Wellness-Dokumentation, keine Diagnose oder Therapieempfehlung. Werte und Zusammenhänge müssen fachlich geprüft werden.'**
  String get healthReportWellnessNotice;

  /// No description provided for @healthReportProfileHeading.
  ///
  /// In de, this message translates to:
  /// **'PROFIL'**
  String get healthReportProfileHeading;

  /// No description provided for @healthReportGoal.
  ///
  /// In de, this message translates to:
  /// **'Ziel: {value}'**
  String healthReportGoal(Object value);

  /// No description provided for @healthReportDiet.
  ///
  /// In de, this message translates to:
  /// **'Ernährungsform: {value}'**
  String healthReportDiet(Object value);

  /// No description provided for @healthReportActivityLevel.
  ///
  /// In de, this message translates to:
  /// **'Aktivitätsniveau: {value}'**
  String healthReportActivityLevel(Object value);

  /// No description provided for @healthReportRangeNutritionHeading.
  ///
  /// In de, this message translates to:
  /// **'ERNÄHRUNG IM ZEITRAUM'**
  String get healthReportRangeNutritionHeading;

  /// No description provided for @healthReportConfirmedMeals.
  ///
  /// In de, this message translates to:
  /// **'Bestätigte Mahlzeiten: {count}'**
  String healthReportConfirmedMeals(int count);

  /// No description provided for @healthReportMealDocumentationDays.
  ///
  /// In de, this message translates to:
  /// **'Tage mit Mahlzeitendokumentation: {mealDays}/{totalDays}'**
  String healthReportMealDocumentationDays(int mealDays, int totalDays);

  /// No description provided for @healthReportAverageProtein.
  ///
  /// In de, this message translates to:
  /// **'Durchschnitt Protein: {amount} g/Tag'**
  String healthReportAverageProtein(Object amount);

  /// No description provided for @healthReportAverageFiber.
  ///
  /// In de, this message translates to:
  /// **'Durchschnitt Ballaststoffe: {amount} g/Tag'**
  String healthReportAverageFiber(Object amount);

  /// No description provided for @healthReportAverageEnergy.
  ///
  /// In de, this message translates to:
  /// **'Durchschnitt Energie: {amount} kcal/Tag'**
  String healthReportAverageEnergy(Object amount);

  /// No description provided for @healthReportMealsBySlotHeading.
  ///
  /// In de, this message translates to:
  /// **'MAHLZEITEN NACH ZEITFENSTER'**
  String get healthReportMealsBySlotHeading;

  /// No description provided for @healthReportMealsByWeekdayHeading.
  ///
  /// In de, this message translates to:
  /// **'MAHLZEITEN NACH WOCHENTAG'**
  String get healthReportMealsByWeekdayHeading;

  /// No description provided for @healthReportEstimatedFoodLimitation.
  ///
  /// In de, this message translates to:
  /// **'Einschränkung: {count} Lebensmittelwerte wurden als geschätzt markiert.'**
  String healthReportEstimatedFoodLimitation(int count);

  /// No description provided for @healthReportMedicationsHeading.
  ///
  /// In de, this message translates to:
  /// **'MEDIKAMENTE UND SUPPLEMENTE'**
  String get healthReportMedicationsHeading;

  /// No description provided for @healthReportNoEntries.
  ///
  /// In de, this message translates to:
  /// **'Keine Einträge.'**
  String get healthReportNoEntries;

  /// No description provided for @healthReportMedicationEntry.
  ///
  /// In de, this message translates to:
  /// **'- {name}: {ingredients}; Plan {schedule}'**
  String healthReportMedicationEntry(
    Object name,
    Object ingredients,
    Object schedule,
  );

  /// No description provided for @healthReportRangeObservationsHeading.
  ///
  /// In de, this message translates to:
  /// **'DOKUMENTIERTE BEOBACHTUNGEN IM ZEITRAUM'**
  String get healthReportRangeObservationsHeading;

  /// No description provided for @healthReportWeeklyObservationsHeading.
  ///
  /// In de, this message translates to:
  /// **'DOKUMENTIERTE BEOBACHTUNGEN'**
  String get healthReportWeeklyObservationsHeading;

  /// No description provided for @healthReportObservationEntry.
  ///
  /// In de, this message translates to:
  /// **'- {dateTime}; Belastung {severity}/5: {text} (keine Kausalitätsaussage)'**
  String healthReportObservationEntry(
    Object dateTime,
    int severity,
    Object text,
  );

  /// No description provided for @healthReportRangeWorkoutsHeading.
  ///
  /// In de, this message translates to:
  /// **'MANUELLE WORKOUTS IM ZEITRAUM'**
  String get healthReportRangeWorkoutsHeading;

  /// No description provided for @healthReportWeeklyWorkoutsHeading.
  ///
  /// In de, this message translates to:
  /// **'MANUELLE WORKOUTS, LETZTE 14 TAGE'**
  String get healthReportWeeklyWorkoutsHeading;

  /// No description provided for @healthReportWorkoutEntry.
  ///
  /// In de, this message translates to:
  /// **'- {dateTime}; {type}; {durationMinutes} Min.; RPE {perceivedExertion}/10'**
  String healthReportWorkoutEntry(
    Object dateTime,
    Object type,
    int durationMinutes,
    int perceivedExertion,
  );

  /// No description provided for @healthReportRangeLabsHeading.
  ///
  /// In de, this message translates to:
  /// **'MANUELL ÜBERTRAGENE LABORWERTE IM ZEITRAUM'**
  String get healthReportRangeLabsHeading;

  /// No description provided for @healthReportWeeklyLabsHeading.
  ///
  /// In de, this message translates to:
  /// **'MANUELL ÜBERTRAGENE LABORWERTE'**
  String get healthReportWeeklyLabsHeading;

  /// No description provided for @healthReportLabEntry.
  ///
  /// In de, this message translates to:
  /// **'- {date}; {testName}: {value} {unit}; {range}; Quelle {source}'**
  String healthReportLabEntry(
    Object date,
    Object testName,
    Object value,
    Object unit,
    Object range,
    Object source,
  );

  /// No description provided for @healthReportBodyMeasurementsHeading.
  ///
  /// In de, this message translates to:
  /// **'KÖRPERMESSUNGEN IM ZEITRAUM'**
  String get healthReportBodyMeasurementsHeading;

  /// No description provided for @healthReportBodyMeasurementEntry.
  ///
  /// In de, this message translates to:
  /// **'- {date}; {type}: {centimeters} cm'**
  String healthReportBodyMeasurementEntry(
    Object date,
    Object type,
    Object centimeters,
  );

  /// No description provided for @healthReportLocalShareNotice.
  ///
  /// In de, this message translates to:
  /// **'Dieser Bericht wurde bewusst als unverschlüsselter Text für eine vom Nutzer gestartete Weitergabe erzeugt.'**
  String get healthReportLocalShareNotice;

  /// No description provided for @healthReportRecentSevenDaysHeading.
  ///
  /// In de, this message translates to:
  /// **'LETZTE 7 TAGE'**
  String get healthReportRecentSevenDaysHeading;

  /// No description provided for @healthReportWeeklyProtein.
  ///
  /// In de, this message translates to:
  /// **'Protein: {amount} g/Tag'**
  String healthReportWeeklyProtein(Object amount);

  /// No description provided for @healthReportWeeklyFiber.
  ///
  /// In de, this message translates to:
  /// **'Ballaststoffe: {amount} g/Tag'**
  String healthReportWeeklyFiber(Object amount);

  /// No description provided for @healthReportWeeklyMealDays.
  ///
  /// In de, this message translates to:
  /// **'Erfasste Mahlzeitentage: {count}/7'**
  String healthReportWeeklyMealDays(int count);

  /// No description provided for @healthReportWeeklyAdherence.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte Einnahme-Adhärenz: {value}'**
  String healthReportWeeklyAdherence(Object value);

  /// No description provided for @healthReportAdherenceNotAssessable.
  ///
  /// In de, this message translates to:
  /// **'nicht beurteilbar'**
  String get healthReportAdherenceNotAssessable;

  /// No description provided for @healthReportLimitationsHeading.
  ///
  /// In de, this message translates to:
  /// **'Einschränkungen:'**
  String get healthReportLimitationsHeading;

  /// No description provided for @healthReportNoLaboratoryRange.
  ///
  /// In de, this message translates to:
  /// **'kein Laborbereich erfasst'**
  String get healthReportNoLaboratoryRange;

  /// No description provided for @healthReportLaboratoryRange.
  ///
  /// In de, this message translates to:
  /// **'Laborbereich {minimum} bis {maximum} {unit}'**
  String healthReportLaboratoryRange(
    Object minimum,
    Object maximum,
    Object unit,
  );

  /// No description provided for @healthReportNotSpecified.
  ///
  /// In de, this message translates to:
  /// **'nicht angegeben'**
  String get healthReportNotSpecified;

  /// No description provided for @healthReportSlotBreakfast.
  ///
  /// In de, this message translates to:
  /// **'Frühstück'**
  String get healthReportSlotBreakfast;

  /// No description provided for @healthReportSlotLunch.
  ///
  /// In de, this message translates to:
  /// **'Mittagessen'**
  String get healthReportSlotLunch;

  /// No description provided for @healthReportSlotDinner.
  ///
  /// In de, this message translates to:
  /// **'Abendessen'**
  String get healthReportSlotDinner;

  /// No description provided for @healthReportSlotSnacks.
  ///
  /// In de, this message translates to:
  /// **'Snacks'**
  String get healthReportSlotSnacks;

  /// No description provided for @healthReportSlotOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get healthReportSlotOther;

  /// No description provided for @healthReportSlotNone.
  ///
  /// In de, this message translates to:
  /// **'Ohne Zeitfenster'**
  String get healthReportSlotNone;

  /// No description provided for @healthReportWeekdayMonday.
  ///
  /// In de, this message translates to:
  /// **'Montag'**
  String get healthReportWeekdayMonday;

  /// No description provided for @healthReportWeekdayTuesday.
  ///
  /// In de, this message translates to:
  /// **'Dienstag'**
  String get healthReportWeekdayTuesday;

  /// No description provided for @healthReportWeekdayWednesday.
  ///
  /// In de, this message translates to:
  /// **'Mittwoch'**
  String get healthReportWeekdayWednesday;

  /// No description provided for @healthReportWeekdayThursday.
  ///
  /// In de, this message translates to:
  /// **'Donnerstag'**
  String get healthReportWeekdayThursday;

  /// No description provided for @healthReportWeekdayFriday.
  ///
  /// In de, this message translates to:
  /// **'Freitag'**
  String get healthReportWeekdayFriday;

  /// No description provided for @healthReportWeekdaySaturday.
  ///
  /// In de, this message translates to:
  /// **'Samstag'**
  String get healthReportWeekdaySaturday;

  /// No description provided for @healthReportWeekdaySunday.
  ///
  /// In de, this message translates to:
  /// **'Sonntag'**
  String get healthReportWeekdaySunday;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
