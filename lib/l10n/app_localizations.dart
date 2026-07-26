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
  /// **'Capi'**
  String get appName;

  /// No description provided for @today.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get today;

  /// No description provided for @quickStart.
  ///
  /// In de, this message translates to:
  /// **'Schnellstart'**
  String get quickStart;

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

  /// No description provided for @cycleTrackingTitle.
  ///
  /// In de, this message translates to:
  /// **'Zyklustracking'**
  String get cycleTrackingTitle;

  /// No description provided for @cycleTrackingDisabledTitle.
  ///
  /// In de, this message translates to:
  /// **'Zyklustracking ist ausgeschaltet'**
  String get cycleTrackingDisabledTitle;

  /// No description provided for @cycleTrackingDisabledBody.
  ///
  /// In de, this message translates to:
  /// **'Aktiviere es bewusst, bevor Zyklusdaten angezeigt oder neue Einträge gespeichert werden.'**
  String get cycleTrackingDisabledBody;

  /// No description provided for @cycleTrackingEnableAction.
  ///
  /// In de, this message translates to:
  /// **'Zyklustracking aktivieren'**
  String get cycleTrackingEnableAction;

  /// No description provided for @cycleTrackingSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Dokumentiere Blutung und Symptome, um Zyklusdaten gemeinsam mit Mahlzeiten, Aktivität und Gesundheitsdaten zu betrachten.'**
  String get cycleTrackingSubtitle;

  /// No description provided for @cyclePrivacyNotice.
  ///
  /// In de, this message translates to:
  /// **'Zyklusdaten werden verschlüsselt auf diesem Gerät gespeichert. Sie verlassen es nur, wenn du ausdrücklich ein Backup, einen Bericht oder Export erstellst.'**
  String get cyclePrivacyNotice;

  /// No description provided for @cycleLogToday.
  ///
  /// In de, this message translates to:
  /// **'Heute erfassen'**
  String get cycleLogToday;

  /// No description provided for @cycleEditToday.
  ///
  /// In de, this message translates to:
  /// **'Heute bearbeiten'**
  String get cycleEditToday;

  /// No description provided for @cycleHistory.
  ///
  /// In de, this message translates to:
  /// **'Erfasste Tage'**
  String get cycleHistory;

  /// No description provided for @cycleNoEntries.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Zyklustage erfasst.'**
  String get cycleNoEntries;

  /// No description provided for @cycleCurrentDay.
  ///
  /// In de, this message translates to:
  /// **'Zyklustag {day} seit dem letzten erfassten Blutungsbeginn'**
  String cycleCurrentDay(int day);

  /// No description provided for @cycleAverageLength.
  ///
  /// In de, this message translates to:
  /// **'Erfasster Durchschnitt: {days} Tage'**
  String cycleAverageLength(Object days);

  /// No description provided for @cycleRecordedStarts.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Keine Blutungsbeginne erfasst} =1{1 Blutungsbeginn erfasst} other{{count} Blutungsbeginne erfasst}}'**
  String cycleRecordedStarts(int count);

  /// No description provided for @cycleAddEntryTitle.
  ///
  /// In de, this message translates to:
  /// **'Zyklustag erfassen'**
  String get cycleAddEntryTitle;

  /// No description provided for @cycleEditEntryTitle.
  ///
  /// In de, this message translates to:
  /// **'Zyklustag bearbeiten'**
  String get cycleEditEntryTitle;

  /// No description provided for @cycleDate.
  ///
  /// In de, this message translates to:
  /// **'Datum'**
  String get cycleDate;

  /// No description provided for @cycleFlow.
  ///
  /// In de, this message translates to:
  /// **'Blutung'**
  String get cycleFlow;

  /// No description provided for @cycleFlowNone.
  ///
  /// In de, this message translates to:
  /// **'Keine'**
  String get cycleFlowNone;

  /// No description provided for @cycleFlowSpotting.
  ///
  /// In de, this message translates to:
  /// **'Schmierblutung'**
  String get cycleFlowSpotting;

  /// No description provided for @cycleFlowLight.
  ///
  /// In de, this message translates to:
  /// **'Leicht'**
  String get cycleFlowLight;

  /// No description provided for @cycleFlowMedium.
  ///
  /// In de, this message translates to:
  /// **'Mittel'**
  String get cycleFlowMedium;

  /// No description provided for @cycleFlowHeavy.
  ///
  /// In de, this message translates to:
  /// **'Stark'**
  String get cycleFlowHeavy;

  /// No description provided for @cycleNoBleedingHelp.
  ///
  /// In de, this message translates to:
  /// **'Tage ohne Blutung machen Vergleiche aussagekräftiger.'**
  String get cycleNoBleedingHelp;

  /// No description provided for @cycleSymptoms.
  ///
  /// In de, this message translates to:
  /// **'Symptome'**
  String get cycleSymptoms;

  /// No description provided for @cycleSymptomCramps.
  ///
  /// In de, this message translates to:
  /// **'Krämpfe'**
  String get cycleSymptomCramps;

  /// No description provided for @cycleSymptomHeadache.
  ///
  /// In de, this message translates to:
  /// **'Kopfschmerzen'**
  String get cycleSymptomHeadache;

  /// No description provided for @cycleSymptomBloating.
  ///
  /// In de, this message translates to:
  /// **'Blähgefühl'**
  String get cycleSymptomBloating;

  /// No description provided for @cycleSymptomFatigue.
  ///
  /// In de, this message translates to:
  /// **'Erschöpfung'**
  String get cycleSymptomFatigue;

  /// No description provided for @cycleSymptomMoodChanges.
  ///
  /// In de, this message translates to:
  /// **'Stimmungsveränderungen'**
  String get cycleSymptomMoodChanges;

  /// No description provided for @cycleSymptomBreastTenderness.
  ///
  /// In de, this message translates to:
  /// **'Brustspannen'**
  String get cycleSymptomBreastTenderness;

  /// No description provided for @cycleSymptomAcne.
  ///
  /// In de, this message translates to:
  /// **'Akne'**
  String get cycleSymptomAcne;

  /// No description provided for @cycleSymptomCravings.
  ///
  /// In de, this message translates to:
  /// **'Heißhunger'**
  String get cycleSymptomCravings;

  /// No description provided for @cycleSymptomIntensity.
  ///
  /// In de, this message translates to:
  /// **'Gesamtintensität der Symptome'**
  String get cycleSymptomIntensity;

  /// No description provided for @cycleSymptomIntensityHelp.
  ///
  /// In de, this message translates to:
  /// **'Bewerte die gemeinsame Belastung durch die ausgewählten Symptome. Das kann spätere Vergleiche unterstützen.'**
  String get cycleSymptomIntensityHelp;

  /// No description provided for @cycleSymptomIntensityVeryMild.
  ///
  /// In de, this message translates to:
  /// **'1 · Sehr leicht'**
  String get cycleSymptomIntensityVeryMild;

  /// No description provided for @cycleSymptomIntensityMild.
  ///
  /// In de, this message translates to:
  /// **'2 · Leicht'**
  String get cycleSymptomIntensityMild;

  /// No description provided for @cycleSymptomIntensityModerate.
  ///
  /// In de, this message translates to:
  /// **'3 · Mittel'**
  String get cycleSymptomIntensityModerate;

  /// No description provided for @cycleSymptomIntensityStrong.
  ///
  /// In de, this message translates to:
  /// **'4 · Stark'**
  String get cycleSymptomIntensityStrong;

  /// No description provided for @cycleSymptomIntensityVeryStrong.
  ///
  /// In de, this message translates to:
  /// **'5 · Sehr stark'**
  String get cycleSymptomIntensityVeryStrong;

  /// No description provided for @cycleSymptomIntensitySummary.
  ///
  /// In de, this message translates to:
  /// **'Symptomintensität: {intensity}/5'**
  String cycleSymptomIntensitySummary(int intensity);

  /// No description provided for @cycleNotes.
  ///
  /// In de, this message translates to:
  /// **'Notizen (optional)'**
  String get cycleNotes;

  /// No description provided for @cycleEntryDetails.
  ///
  /// In de, this message translates to:
  /// **'{date} · {flow}'**
  String cycleEntryDetails(Object date, Object flow);

  /// No description provided for @cycleDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Diesen Zykluseintrag löschen?'**
  String get cycleDeleteTitle;

  /// No description provided for @cycleDeleteBody.
  ///
  /// In de, this message translates to:
  /// **'Der Eintrag wird dauerhaft von diesem Gerät entfernt.'**
  String get cycleDeleteBody;

  /// No description provided for @cycleSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Der Zykluseintrag konnte nicht gespeichert werden.'**
  String get cycleSaveFailed;

  /// No description provided for @cycleInsightsTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenübergreifende Vergleiche'**
  String get cycleInsightsTitle;

  /// No description provided for @cycleInsightsSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Capi vergleicht erfasste Blutungstage mit anderen ausdrücklich erfassten Zyklustagen.'**
  String get cycleInsightsSubtitle;

  /// No description provided for @cycleCoverage.
  ///
  /// In de, this message translates to:
  /// **'{tracked} Zyklustage · Mahlzeiten an {meals} · Workouts an {workouts} · Gesundheitsdaten an {health}'**
  String cycleCoverage(int tracked, int meals, int workouts, int health);

  /// No description provided for @cycleInsightsNotReady.
  ///
  /// In de, this message translates to:
  /// **'Erfasse mindestens zwei Blutungstage und zwei Tage ohne Blutung, an denen jeweils dieselbe Datenart vorliegt.'**
  String get cycleInsightsNotReady;

  /// No description provided for @cycleMetricMealEnergy.
  ///
  /// In de, this message translates to:
  /// **'Erfasste Mahlzeitenenergie'**
  String get cycleMetricMealEnergy;

  /// No description provided for @cycleMetricWorkoutMinutes.
  ///
  /// In de, this message translates to:
  /// **'Erfasste Workoutdauer'**
  String get cycleMetricWorkoutMinutes;

  /// No description provided for @cycleMetricSleep.
  ///
  /// In de, this message translates to:
  /// **'Schlaf'**
  String get cycleMetricSleep;

  /// No description provided for @cycleMetricRestingHeartRate.
  ///
  /// In de, this message translates to:
  /// **'Ruhepuls'**
  String get cycleMetricRestingHeartRate;

  /// No description provided for @cycleComparison.
  ///
  /// In de, this message translates to:
  /// **'Blutungstage: {bleeding} {unit} ({bleedingDays} Tage) · andere Tage: {other} {unit} ({otherDays} Tage)'**
  String cycleComparison(
    Object bleeding,
    Object unit,
    int bleedingDays,
    Object other,
    int otherDays,
  );

  /// No description provided for @cycleAssociationDisclaimer.
  ///
  /// In de, this message translates to:
  /// **'Dies sind beschreibende Zusammenhänge in deinen erfassten Daten. Sie zeigen keine Ursache, sagen weder Fruchtbarkeit noch Blutungen voraus und sind keine medizinische Beratung.'**
  String get cycleAssociationDisclaimer;

  /// No description provided for @cycleTrackingAction.
  ///
  /// In de, this message translates to:
  /// **'Zyklustracking ({count})'**
  String cycleTrackingAction(int count);

  /// No description provided for @quickStartCycleTitle.
  ///
  /// In de, this message translates to:
  /// **'Zyklus'**
  String get quickStartCycleTitle;

  /// No description provided for @quickStartCycleSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erfasse die heutige Blutung oder Symptome.'**
  String get quickStartCycleSubtitle;

  /// No description provided for @quickStartCycleAction.
  ///
  /// In de, this message translates to:
  /// **'Zyklustracking öffnen'**
  String get quickStartCycleAction;

  /// No description provided for @settings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settings;

  /// No description provided for @settingsCycleTrackingTitle.
  ///
  /// In de, this message translates to:
  /// **'Zyklustracking aktivieren'**
  String get settingsCycleTrackingTitle;

  /// No description provided for @settingsCycleTrackingSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Standardmäßig aus. Erst nach deiner Aktivierung erscheint die Funktion in Schnellstart und Trends. Ausschalten blendet sie aus, ohne gespeicherte Einträge zu löschen.'**
  String get settingsCycleTrackingSubtitle;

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

  /// No description provided for @medicationSafetySection.
  ///
  /// In de, this message translates to:
  /// **'Sicherheitshinweise'**
  String get medicationSafetySection;

  /// No description provided for @medicationReconciliationSection.
  ///
  /// In de, this message translates to:
  /// **'Medikamentenliste abgleichen'**
  String get medicationReconciliationSection;

  /// No description provided for @medicationPlanActions.
  ///
  /// In de, this message translates to:
  /// **'Plan-Aktionen'**
  String get medicationPlanActions;

  /// No description provided for @newMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get newMedicationPlan;

  /// No description provided for @startNewPlanFromThisPlan.
  ///
  /// In de, this message translates to:
  /// **'Neuen Plan auf Basis dieses Plans starten'**
  String get startNewPlanFromThisPlan;

  /// No description provided for @startNewPlanFromThisPlanDetail.
  ///
  /// In de, this message translates to:
  /// **'Erstellt einen bearbeitbaren lokalen Ausgangspunkt. Dieser archivierte Plan und seine dokumentierten Einnahmen werden nicht geändert; es ist keine Empfehlung.'**
  String get startNewPlanFromThisPlanDetail;

  /// No description provided for @newPlanFromDocumentedPlan.
  ///
  /// In de, this message translates to:
  /// **'Neuer Plan aus dokumentiertem Plan'**
  String get newPlanFromDocumentedPlan;

  /// No description provided for @newPlanFromDocumentedPlanNotice.
  ///
  /// In de, this message translates to:
  /// **'Dies ist ein bearbeitbarer Ausgangspunkt, keine Empfehlung. Der archivierte Ausgangsplan und seine dokumentierten Einnahmen werden nicht geändert. Prüfe jedes Produktfeld. Bestätige tägliche Uhrzeiten und den Hinweis zur Einnahme mit Nahrung erneut. Start- und Enddaten, Erinnerungen, Archivstatus, Einnahmehistorie, Sicherheitsergebnisse und Identitätsvertrauen werden nicht übernommen.'**
  String get newPlanFromDocumentedPlanNotice;

  /// No description provided for @editMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Plan bearbeiten'**
  String get editMedicationPlan;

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

  /// No description provided for @medicationIntakeAvailableAt.
  ///
  /// In de, this message translates to:
  /// **'Ab {time} dokumentierbar.'**
  String medicationIntakeAvailableAt(Object time);

  /// No description provided for @documentedMedicationContext.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierter Kontext'**
  String get documentedMedicationContext;

  /// No description provided for @medicationPlanStartsOn.
  ///
  /// In de, this message translates to:
  /// **'Plan beginnt am {date}'**
  String medicationPlanStartsOn(Object date);

  /// No description provided for @medicationPlanFutureDetail.
  ///
  /// In de, this message translates to:
  /// **'Einnahmen können ab diesem Datum dokumentiert werden. Wenn Benachrichtigungen verfügbar sind, beginnen Erinnerungen dann.'**
  String get medicationPlanFutureDetail;

  /// No description provided for @medicationPlanEndedOn.
  ///
  /// In de, this message translates to:
  /// **'Plan endete am {date}'**
  String medicationPlanEndedOn(Object date);

  /// No description provided for @medicationPlanEndedDetail.
  ///
  /// In de, this message translates to:
  /// **'Einnahmeaktionen sind nicht verfügbar; es werden keine neuen Erinnerungen geplant.'**
  String get medicationPlanEndedDetail;

  /// No description provided for @medicationPlanArchivedOn.
  ///
  /// In de, this message translates to:
  /// **'Plan archiviert am {date}'**
  String medicationPlanArchivedOn(Object date);

  /// No description provided for @medicationPlanArchivedDetail.
  ///
  /// In de, this message translates to:
  /// **'Dieser historische Plan bleibt erhalten. Neue Einnahmeaktionen und Erinnerungen sind nicht verfügbar; frühere Befinden-Einträge können noch vor dem Archivzeitpunkt korrigiert werden.'**
  String get medicationPlanArchivedDetail;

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

  /// No description provided for @medicationIntakeRecorded.
  ///
  /// In de, this message translates to:
  /// **'{status} wurde dokumentiert. Du kannst diese Änderung rückgängig machen.'**
  String medicationIntakeRecorded(Object status);

  /// No description provided for @medicationIntakeUndo.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get medicationIntakeUndo;

  /// No description provided for @medicationIntakeSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Einnahme konnte nicht dokumentiert werden. Prüfe den Plan und versuche es erneut.'**
  String get medicationIntakeSaveFailed;

  /// No description provided for @medicationIntakeNotDueYet.
  ///
  /// In de, this message translates to:
  /// **'Diese geplante Einnahme ist noch nicht fällig und wurde nicht dokumentiert.'**
  String get medicationIntakeNotDueYet;

  /// No description provided for @medicationIntakeRemoved.
  ///
  /// In de, this message translates to:
  /// **'Der Einnahmeeintrag wurde entfernt.'**
  String get medicationIntakeRemoved;

  /// No description provided for @medicationIntakeRestored.
  ///
  /// In de, this message translates to:
  /// **'Der vorherige Einnahmestatus wurde wiederhergestellt.'**
  String get medicationIntakeRestored;

  /// No description provided for @medicationIntakeUndoFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Änderung konnte nicht rückgängig gemacht werden. Prüfe den aktuellen Status und versuche es erneut.'**
  String get medicationIntakeUndoFailed;

  /// No description provided for @medicationWellbeing.
  ///
  /// In de, this message translates to:
  /// **'Befinden'**
  String get medicationWellbeing;

  /// No description provided for @archiveMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Beenden und archivieren'**
  String get archiveMedicationPlan;

  /// No description provided for @archiveMedicationPlanQuestion.
  ///
  /// In de, this message translates to:
  /// **'Diesen Plan heute beenden und archivieren?'**
  String get archiveMedicationPlanQuestion;

  /// No description provided for @archiveMedicationPlanDetail.
  ///
  /// In de, this message translates to:
  /// **'Das beendet Erinnerungen und die aktive Nachverfolgung heute. Plan, dokumentierte Einnahmen, Beobachtungen und Berichtshistorie bleiben auf diesem Gerät erhalten.'**
  String get archiveMedicationPlanDetail;

  /// No description provided for @permanentlyDeleteMedicationPlan.
  ///
  /// In de, this message translates to:
  /// **'Dauerhaft löschen'**
  String get permanentlyDeleteMedicationPlan;

  /// No description provided for @permanentlyDeleteMedicationPlanQuestion.
  ///
  /// In de, this message translates to:
  /// **'Diesen Plan und seine Historie dauerhaft löschen?'**
  String get permanentlyDeleteMedicationPlanQuestion;

  /// No description provided for @permanentlyDeleteMedicationPlanDetail.
  ///
  /// In de, this message translates to:
  /// **'Das entfernt den Plan, zugehörige Einnahmeereignisse und Beobachtungen dauerhaft von diesem Gerät. Dies kann nicht rückgängig gemacht werden.'**
  String get permanentlyDeleteMedicationPlanDetail;

  /// No description provided for @deletePermanently.
  ///
  /// In de, this message translates to:
  /// **'Dauerhaft löschen'**
  String get deletePermanently;

  /// No description provided for @missedMedicationSafetyNote.
  ///
  /// In de, this message translates to:
  /// **'Ausgelassene Einnahmen niemals ohne Packungsangabe oder fachliche Rücksprache nachholen.'**
  String get missedMedicationSafetyNote;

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

  /// No description provided for @medicationQuickAdd.
  ///
  /// In de, this message translates to:
  /// **'Schnell hinzufügen'**
  String get medicationQuickAdd;

  /// No description provided for @medicationQuickAddHelp.
  ///
  /// In de, this message translates to:
  /// **'Übernimmt nur Packungsstärke und Darreichungsform. Prüfe die aktuelle Packungsangabe; dies ist keine Dosis- oder Zeitplanberatung.'**
  String get medicationQuickAddHelp;

  /// No description provided for @productTradeName.
  ///
  /// In de, this message translates to:
  /// **'Produkt-/Handelsname'**
  String get productTradeName;

  /// No description provided for @scanMedicationBarcode.
  ///
  /// In de, this message translates to:
  /// **'Medikamenten-Barcode scannen'**
  String get scanMedicationBarcode;

  /// No description provided for @scanSupplementBarcode.
  ///
  /// In de, this message translates to:
  /// **'Supplement-Barcode scannen'**
  String get scanSupplementBarcode;

  /// No description provided for @medicationBarcodeScannerTitle.
  ///
  /// In de, this message translates to:
  /// **'Medikamentenpackung scannen'**
  String get medicationBarcodeScannerTitle;

  /// No description provided for @supplementBarcodeScannerTitle.
  ///
  /// In de, this message translates to:
  /// **'Supplementpackung scannen'**
  String get supplementBarcodeScannerTitle;

  /// No description provided for @productBarcodeScannerInstructions.
  ///
  /// In de, this message translates to:
  /// **'Halte den Packungs-Barcode in den Rahmen. Der Scan bleibt auf diesem Gerät, bis du eine Online-Suche auswählst.'**
  String get productBarcodeScannerInstructions;

  /// No description provided for @medicationBarcodeNotSupported.
  ///
  /// In de, this message translates to:
  /// **'Dies ist kein unterstützter US-Medikamenten-Barcode mit NDC. Probiere den UPC-, GS1-DataMatrix- oder GS1-128-Code der Packung.'**
  String get medicationBarcodeNotSupported;

  /// No description provided for @supplementBarcodeNotSupported.
  ///
  /// In de, this message translates to:
  /// **'Dies ist kein gültiger Produkt-UPC oder GTIN. Probiere einen anderen Barcode auf der Supplementpackung.'**
  String get supplementBarcodeNotSupported;

  /// No description provided for @productBarcodeLookupHelp.
  ///
  /// In de, this message translates to:
  /// **'Die Kamera liest den Packungscode lokal. Nach einem gültigen Scan startet eine Online-Suche in einem US-Katalog nur mit deiner Zustimmung. Vergleiche den Treffer immer mit der aktuellen Packung.'**
  String get productBarcodeLookupHelp;

  /// No description provided for @productBarcodeSearching.
  ///
  /// In de, this message translates to:
  /// **'Gescanntes Produkt wird gesucht …'**
  String get productBarcodeSearching;

  /// No description provided for @productBarcodeLookupUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Das gescannte Produkt konnte nicht gesucht werden. Es wurde nichts geändert.'**
  String get productBarcodeLookupUnavailable;

  /// No description provided for @medicationBarcodeNoResults.
  ///
  /// In de, this message translates to:
  /// **'Für den Barcode {barcode} wurde kein aktives US-Medikament in RxNorm gefunden. Es wurde nichts geändert; trage die Packungsangaben manuell ein.'**
  String medicationBarcodeNoResults(Object barcode);

  /// No description provided for @supplementBarcodeNoResults.
  ///
  /// In de, this message translates to:
  /// **'Für den Barcode {barcode} wurde kein exakter Treffer in den US-Supplementetiketten gefunden. Es wurde nichts geändert; trage die Packungsangaben manuell ein.'**
  String supplementBarcodeNoResults(Object barcode);

  /// No description provided for @medicationBarcodeResults.
  ///
  /// In de, this message translates to:
  /// **'Medikamenten-Barcode-Treffer (USA)'**
  String get medicationBarcodeResults;

  /// No description provided for @medicationBarcodeCandidateReview.
  ///
  /// In de, this message translates to:
  /// **'NDC {ndc} · Aktives RxNorm-Produkt. Vergleiche Name und Stärke mit der Packung; Dosis und Zeitplan werden nicht übernommen.'**
  String medicationBarcodeCandidateReview(Object ndc);

  /// No description provided for @supplementBarcodeResults.
  ///
  /// In de, this message translates to:
  /// **'Supplement-Barcode-Treffer (USA)'**
  String get supplementBarcodeResults;

  /// No description provided for @supplementBarcodeCandidateReview.
  ///
  /// In de, this message translates to:
  /// **'Exakter DSLD-Barcode-Treffer. Prüfe den Etiketteintrag, bevor du Namen übernimmst; dies ist keine aktuelle Rezeptur- oder Sicherheitsprüfung.'**
  String get supplementBarcodeCandidateReview;

  /// No description provided for @rxNormBarcodeConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Diesen Medikamenten-Barcode suchen?'**
  String get rxNormBarcodeConsentTitle;

  /// No description provided for @rxNormBarcodeConsentDetail.
  ///
  /// In de, this message translates to:
  /// **'Capi sendet nur die aus dem gescannten Packungs-Barcode abgeleiteten NDC-Kandidaten und technisch notwendige Netzwerkmetadaten an RxNorm, einen Dienst der U.S. National Library of Medicine. Profil-, Tagebuch-, Dosis-, Zeitplan- und Sicherheitsdaten werden nicht gesendet. Ein Treffer ist eine Eingabehilfe für das Produkt, keine Verordnungs- oder Sicherheitsberatung. Du kannst diese Suche später wieder ausschalten.'**
  String get rxNormBarcodeConsentDetail;

  /// No description provided for @enableRxNormBarcodeLookup.
  ///
  /// In de, this message translates to:
  /// **'Barcode suchen'**
  String get enableRxNormBarcodeLookup;

  /// No description provided for @dsldBarcodeConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Diesen Supplement-Barcode suchen?'**
  String get dsldBarcodeConsentTitle;

  /// No description provided for @dsldBarcodeConsentDetail.
  ///
  /// In de, this message translates to:
  /// **'Capi sendet nur den gescannten UPC/GTIN und technisch notwendige Netzwerkmetadaten an die US-amerikanische NIH-Datenbank für Supplementetiketten. Zur Prüfung eines exakten Treffers können zurückgegebene Etiketteinträge abgerufen und deren gespeicherte Barcodes verglichen werden. Profil-, Tagebuch-, Dosis-, Zeitplan- und Sicherheitsdaten werden nicht gesendet. Etikettdaten können historisch sein und sind keine aktuelle Rezeptur-, Qualitäts- oder Sicherheitsprüfung. Du kannst diese Suche später wieder ausschalten.'**
  String get dsldBarcodeConsentDetail;

  /// No description provided for @enableDsldBarcodeLookup.
  ///
  /// In de, this message translates to:
  /// **'Barcode suchen'**
  String get enableDsldBarcodeLookup;

  /// No description provided for @productNameLocalNoMatches.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Produktnamen gibt es keinen lokalen Wirkstoffidentitätstreffer. Dein Produktname bleibt unverändert; prüfe die aktuelle Packungsangabe, bevor du einen Wirkstoff hinzufügst.'**
  String get productNameLocalNoMatches;

  /// No description provided for @productNameLocalIngredientMatches.
  ///
  /// In de, this message translates to:
  /// **'Lokale Wirkstofftreffer'**
  String get productNameLocalIngredientMatches;

  /// No description provided for @productNameLocalIngredientMatchesHelp.
  ///
  /// In de, this message translates to:
  /// **'Wähle einen Treffer, um nur die Wirkstoffidentität hinzuzufügen. Der Produktname bleibt unverändert; tatsächliche Menge, Einheit, Darreichungsform und Einnahmezeitplan eingeben und prüfen.'**
  String get productNameLocalIngredientMatchesHelp;

  /// No description provided for @productNameOnlineLookup.
  ///
  /// In de, this message translates to:
  /// **'Diesen Produktnamen online suchen'**
  String get productNameOnlineLookup;

  /// No description provided for @productNameOnlineSearchRequirements.
  ///
  /// In de, this message translates to:
  /// **'Für die Online-Produktsuche ist ein sicherer Produktname mit 2 bis 120 Zeichen nötig. Dein lokaler Produkttext bleibt unverändert.'**
  String get productNameOnlineSearchRequirements;

  /// No description provided for @activeIngredientsAndDoses.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoffe und Dosen'**
  String get activeIngredientsAndDoses;

  /// No description provided for @ingredientEntryHelp.
  ///
  /// In de, this message translates to:
  /// **'Durchsuche den Wirkstoffkatalog auf diesem Gerät, wähle einen Namen und trage dann deine tatsächliche Menge und Einheit ein. Nur-Identitäts-Treffer sind markiert, müssen bestätigt werden und sind nicht sicherheitsgeprüft.'**
  String get ingredientEntryHelp;

  /// No description provided for @searchLocalIngredient.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoffkatalog auf diesem Gerät durchsuchen'**
  String get searchLocalIngredient;

  /// No description provided for @searchLocalIngredientHint.
  ///
  /// In de, this message translates to:
  /// **'Name oder Packungstext, z. B. Sertralin 50 mg'**
  String get searchLocalIngredientHint;

  /// No description provided for @searchLocalIngredientMinimum.
  ///
  /// In de, this message translates to:
  /// **'Mindestens 2 Zeichen eingeben, um den Wirkstoffkatalog auf diesem Gerät zu durchsuchen.'**
  String get searchLocalIngredientMinimum;

  /// No description provided for @localIngredientNoMatches.
  ///
  /// In de, this message translates to:
  /// **'Kein lokaler Wirkstoffidentitätstreffer. Prüfe die aktuelle Packungsangabe, suche nur nach deiner Auswahl online oder füge einen deutlich markierten ungeklärten Wirkstoff hinzu.'**
  String get localIngredientNoMatches;

  /// No description provided for @ingredientOnlineSearchRequirements.
  ///
  /// In de, this message translates to:
  /// **'Für die Online-Identitäts- oder Supplementetikettensuche ist ein sicherer Begriff mit 2 bis 120 Zeichen nötig. Dein Text bleibt lokal.'**
  String get ingredientOnlineSearchRequirements;

  /// No description provided for @localIngredientSearchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Der Wirkstoffkatalog auf diesem Gerät ist gerade nicht verfügbar. Du kannst einen deutlich markierten ungeklärten Wirkstoff hinzufügen.'**
  String get localIngredientSearchUnavailable;

  /// No description provided for @localIngredientCandidateAlias.
  ///
  /// In de, this message translates to:
  /// **'Treffer im Capi-Katalog: {alias}'**
  String localIngredientCandidateAlias(Object alias);

  /// No description provided for @localIngredientCandidateSelected.
  ///
  /// In de, this message translates to:
  /// **'Treffer im Capi-Katalog: {ingredient}'**
  String localIngredientCandidateSelected(Object ingredient);

  /// No description provided for @localIngredientCandidateSafetyNotice.
  ///
  /// In de, this message translates to:
  /// **'Dieser Treffer im Capi-Katalog ist ein Identitätskandidat, keine Dosis- oder Sicherheitsbewertung. Der Rohname wird vor dem Speichern erneut geprüft.'**
  String get localIngredientCandidateSafetyNotice;

  /// No description provided for @documentedIngredientSuggestions.
  ///
  /// In de, this message translates to:
  /// **'Lokal zuvor dokumentiert'**
  String get documentedIngredientSuggestions;

  /// No description provided for @documentedIngredientSuggestionsHelp.
  ///
  /// In de, this message translates to:
  /// **'Es wird nur dieser gespeicherte Wirkstoffname verwendet. Aktuelle Menge, Einheit und Zeitplan erneut eintragen und bestätigen; einen vertrauenswürdigen Katalogtreffer auf diesem Gerät bei Bedarf separat wählen.'**
  String get documentedIngredientSuggestionsHelp;

  /// No description provided for @documentedIngredientNameOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur Name — kein Dosis-, Zeitplan- oder Sicherheitsergebnis.'**
  String get documentedIngredientNameOnly;

  /// No description provided for @documentedSupplementProductSuggestions.
  ///
  /// In de, this message translates to:
  /// **'Deine dokumentierten Supplementprodukte'**
  String get documentedSupplementProductSuggestions;

  /// No description provided for @documentedSupplementProductSuggestionsHelp.
  ///
  /// In de, this message translates to:
  /// **'Es wird nur dieser gespeicherte Produktname verwendet. Wirkstoffe, Mengen, Darreichungsform, Zeitplan, Bestand und Sicherheitsstatus werden nicht übernommen.'**
  String get documentedSupplementProductSuggestionsHelp;

  /// No description provided for @documentedSupplementProductNameOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur Produktname — keine Wirkstoffe, Dosis, Zeitplan-, Bestands- oder Sicherheitsangabe.'**
  String get documentedSupplementProductNameOnly;

  /// No description provided for @useTrustedLocalCatalogMatch.
  ///
  /// In de, this message translates to:
  /// **'Vertrauenswürdigen Katalogtreffer auf diesem Gerät verwenden'**
  String get useTrustedLocalCatalogMatch;

  /// No description provided for @identityOnlyCatalogCandidateAlias.
  ///
  /// In de, this message translates to:
  /// **'Nur-Identitäts-Treffer auf diesem Gerät: {alias} — nicht sicherheitsgeprüft.'**
  String identityOnlyCatalogCandidateAlias(Object alias);

  /// No description provided for @rxNormLocalIdentityAlias.
  ///
  /// In de, this message translates to:
  /// **'Offline-RxNorm-Identitätstreffer (USA): {alias} — kann ein Bestandteil sein; Packungsangaben prüfen; nicht sicherheitsgeprüft.'**
  String rxNormLocalIdentityAlias(Object alias);

  /// No description provided for @rxNormLocalIdentitySelected.
  ///
  /// In de, this message translates to:
  /// **'Offline-RxNorm-Identität (USA) — nicht sicherheitsgeprüft'**
  String get rxNormLocalIdentitySelected;

  /// No description provided for @rxNormLocalIdentityWarning.
  ///
  /// In de, this message translates to:
  /// **'Dieser Offline-RxNorm-Treffer (USA) ist nur ein Identitätsvorschlag. Er kann ein Bestandteil statt des Wirkstoffs des Medikaments sein. Prüfe die Packungsangaben, dann den Wirkstoffnamen und trage deine tatsächliche Dosis ein; er ist kein Dosis-, Zeitplan- oder Sicherheitsergebnis.'**
  String get rxNormLocalIdentityWarning;

  /// No description provided for @addUnresolvedIngredient.
  ///
  /// In de, this message translates to:
  /// **'Als ungeklärten Wirkstoff hinzufügen'**
  String get addUnresolvedIngredient;

  /// No description provided for @unresolvedIngredientAddConfirmation.
  ///
  /// In de, this message translates to:
  /// **'„{ingredient}“ als ungeklärten Wirkstoff hinzufügen? Er kann nicht zuverlässig sicherheitsgeprüft werden; das ist kein Sicherheitsergebnis.'**
  String unresolvedIngredientAddConfirmation(Object ingredient);

  /// No description provided for @unresolvedIngredient.
  ///
  /// In de, this message translates to:
  /// **'Ungeklärt — nicht sicherheitsgeprüft'**
  String get unresolvedIngredient;

  /// No description provided for @unresolvedIngredientSafetyWarning.
  ///
  /// In de, this message translates to:
  /// **'Ungeklärt — kann nicht zuverlässig sicherheitsgeprüft werden. Das ist kein Sicherheitsergebnis.'**
  String get unresolvedIngredientSafetyWarning;

  /// No description provided for @ingredientName.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoffname'**
  String get ingredientName;

  /// No description provided for @ingredientAmount.
  ///
  /// In de, this message translates to:
  /// **'Menge'**
  String get ingredientAmount;

  /// No description provided for @ingredientUnit.
  ///
  /// In de, this message translates to:
  /// **'Einheit'**
  String get ingredientUnit;

  /// No description provided for @selectIngredientUnit.
  ///
  /// In de, this message translates to:
  /// **'Einheit wählen'**
  String get selectIngredientUnit;

  /// No description provided for @removeIngredient.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoff entfernen'**
  String get removeIngredient;

  /// No description provided for @ingredientDoseAndUnitRequired.
  ///
  /// In de, this message translates to:
  /// **'Für jeden Wirkstoff eine positive Menge und eine Einheit eintragen.'**
  String get ingredientDoseAndUnitRequired;

  /// No description provided for @ingredientAlreadyAdded.
  ///
  /// In de, this message translates to:
  /// **'Dieser Wirkstoff ist bereits im Produkt enthalten.'**
  String get ingredientAlreadyAdded;

  /// No description provided for @invalidIngredientName.
  ///
  /// In de, this message translates to:
  /// **'Einen sicheren Wirkstoffnamen mit höchstens 120 Zeichen eingeben.'**
  String get invalidIngredientName;

  /// No description provided for @confirmEditedUnresolvedIngredient.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiteten ungeklärten Wirkstoff bestätigen'**
  String get confirmEditedUnresolvedIngredient;

  /// No description provided for @editedUnresolvedIngredientConfirmation.
  ///
  /// In de, this message translates to:
  /// **'Der bearbeitete Treffer ist jetzt ungeklärt. „{ingredient}“ als Freitext-Wirkstoff beibehalten? Er kann nicht zuverlässig sicherheitsgeprüft werden; das ist kein Sicherheitsergebnis.'**
  String editedUnresolvedIngredientConfirmation(Object ingredient);

  /// No description provided for @confirmDocumentedPlanIngredient.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierten Wirkstoff bestätigen'**
  String get confirmDocumentedPlanIngredient;

  /// No description provided for @documentedPlanIngredientConfirmation.
  ///
  /// In de, this message translates to:
  /// **'„{ingredient}“ nur als ungeklärten Namen aus dem früheren Plan verwenden? Prüfe die aktuelle Packungsangabe. Dies ist keine aktuelle Identität, Dosis-, Zeitplan- oder Sicherheitsbewertung.'**
  String documentedPlanIngredientConfirmation(Object ingredient);

  /// No description provided for @confirmRxNormIdentityIngredient.
  ///
  /// In de, this message translates to:
  /// **'RxNorm-Identitätswirkstoff bestätigen'**
  String get confirmRxNormIdentityIngredient;

  /// No description provided for @rxNormLocalIdentityConfirmation.
  ///
  /// In de, this message translates to:
  /// **'„{ingredient}“ als Offline-RxNorm-Identitätswirkstoff (USA) beibehalten? Er kann ein Bestandteil statt des Wirkstoffs des Medikaments sein. Prüfe die Packungsangaben. Er ist nicht sicherheitsgeprüft und kein Dosis-, Zeitplan- oder Sicherheitsergebnis.'**
  String rxNormLocalIdentityConfirmation(Object ingredient);

  /// No description provided for @searchRxNormOnline.
  ///
  /// In de, this message translates to:
  /// **'RxNorm online durchsuchen'**
  String get searchRxNormOnline;

  /// No description provided for @rxNormOnlineSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Manuelle US-Identitätssuche. Sie startet nur über diese Schaltfläche; die Eingabe bleibt lokal.'**
  String get rxNormOnlineSearchHelper;

  /// No description provided for @searchRxNormProductOnline.
  ///
  /// In de, this message translates to:
  /// **'Diesen Produktnamen in RxNorm suchen (USA)'**
  String get searchRxNormProductOnline;

  /// No description provided for @rxNormProductOnlineSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Erst nach Antippen sendet Capi diesen Produkt-/Handelsnamen und übliche Netzwerkmetadaten an RxNorm. Treffer sind vorübergehend; eine Auswahl fügt nur einen ungeklärten Namen zur manuellen Wirkstoffprüfung hinzu.'**
  String get rxNormProductOnlineSearchHelper;

  /// No description provided for @searchRxNormApproximateOnline.
  ///
  /// In de, this message translates to:
  /// **'Ähnliche RxNorm-Namen finden (selbst prüfen)'**
  String get searchRxNormApproximateOnline;

  /// No description provided for @rxNormApproximateSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Für falsch geschriebene oder ähnliche Begriffe ohne exakten Treffer. Sie startet nur über diese Schaltfläche; Vorschläge sind nur näherungsweise und müssen selbst geprüft werden.'**
  String get rxNormApproximateSearchHelper;

  /// No description provided for @rxNormConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'RxNorm-Identitätssuche aktivieren?'**
  String get rxNormConsentTitle;

  /// No description provided for @rxNormConsentDetail.
  ///
  /// In de, this message translates to:
  /// **'Um zukünftige RxNorm-Suchen auf diesem Gerät zu aktivieren, sendet Capi den vollständigen Text aus dem separaten Suchfeld — zum Beispiel einen Produkt-, Handels- oder Wirkstoffnamen — und technisch notwendige Netzwerkmetadaten an RxNorm, einen Dienst der U.S. National Library of Medicine. Gib keine Gesundheits- oder persönlichen Notizen in dieses Feld ein. Capi fügt keine Profil-, Tagebuch-, Einnahmeplan-, Dosis-, Zeitplan- oder Sicherheitsdaten hinzu. Treffer sind manuelle Identitätsvorschläge, kein Dosis-, Zeitplan- oder Sicherheitsergebnis. Du kannst diese Einstellung später wieder ausschalten.'**
  String get rxNormConsentDetail;

  /// No description provided for @enableRxNormLookup.
  ///
  /// In de, this message translates to:
  /// **'RxNorm-Suche aktivieren'**
  String get enableRxNormLookup;

  /// No description provided for @rxNormSearchResults.
  ///
  /// In de, this message translates to:
  /// **'Manuelle RxNorm-Identitätsvorschläge (USA)'**
  String get rxNormSearchResults;

  /// No description provided for @rxNormNoResults.
  ///
  /// In de, this message translates to:
  /// **'RxNorm hat für den eingegebenen Begriff keine Identitätsvorschläge zurückgegeben. Es wurde nichts gespeichert; prüfe die aktuelle Packungsangabe.'**
  String get rxNormNoResults;

  /// No description provided for @rxNormCandidateManualReview.
  ///
  /// In de, this message translates to:
  /// **'Selbst prüfen; kein Dosis-, Zeitplan- oder Sicherheitsergebnis.'**
  String get rxNormCandidateManualReview;

  /// No description provided for @rxNormProductSearchResults.
  ///
  /// In de, this message translates to:
  /// **'RxNorm-Produktnamenvorschläge (USA)'**
  String get rxNormProductSearchResults;

  /// No description provided for @rxNormProductCandidateManualReview.
  ///
  /// In de, this message translates to:
  /// **'Produktnamenvorschlag — nur zur manuellen Wirkstoffprüfung hinzufügen; kein Dosis-, Zeitplan- oder Sicherheitsergebnis.'**
  String get rxNormProductCandidateManualReview;

  /// No description provided for @rxNormApproximateSearchResults.
  ///
  /// In de, this message translates to:
  /// **'Näherungsweise RxNorm-Vorschläge (USA)'**
  String get rxNormApproximateSearchResults;

  /// No description provided for @rxNormNoApproximateResults.
  ///
  /// In de, this message translates to:
  /// **'RxNorm hat für den eingegebenen Begriff keine ähnlichen Namensvorschläge zurückgegeben. Es wurde nichts gespeichert; prüfe Schreibweise und aktuelle Packungsangabe.'**
  String get rxNormNoApproximateResults;

  /// No description provided for @rxNormApproximateCandidateManualReview.
  ///
  /// In de, this message translates to:
  /// **'Näherungstreffer — selbst prüfen; kein Dosis-, Zeitplan- oder Sicherheitsergebnis.'**
  String get rxNormApproximateCandidateManualReview;

  /// No description provided for @rxNormSourceAttribution.
  ///
  /// In de, this message translates to:
  /// **'Öffentlich verfügbare RxNorm-Daten der U.S. National Library of Medicine. Die NLM empfiehlt oder unterstützt diese App oder ein Produkt nicht.'**
  String get rxNormSourceAttribution;

  /// No description provided for @searchDsldOnline.
  ///
  /// In de, this message translates to:
  /// **'US-Supplementetiketten online durchsuchen'**
  String get searchDsldOnline;

  /// No description provided for @dsldOnlineSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Nur Suche nach Supplementetiketten. Sie startet nur über diese Schaltfläche; die Eingabe bleibt lokal.'**
  String get dsldOnlineSearchHelper;

  /// No description provided for @searchDsldProductOnline.
  ///
  /// In de, this message translates to:
  /// **'US-Supplementetiketten für dieses Produkt suchen'**
  String get searchDsldProductOnline;

  /// No description provided for @dsldProductOnlineSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Erst nach Antippen sendet Capi diesen Produkt-/Handelsnamen und übliche Netzwerkmetadaten an die NIH-Datenbank für Supplementetiketten. Treffer sind vorübergehend und müssen manuell geprüft werden.'**
  String get dsldProductOnlineSearchHelper;

  /// No description provided for @dsldConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Suche in US-Supplementetiketten aktivieren?'**
  String get dsldConsentTitle;

  /// No description provided for @dsldConsentDetail.
  ///
  /// In de, this message translates to:
  /// **'Um zukünftige Suchen in US-Supplementetiketten auf diesem Gerät zu aktivieren, sendet Capi nur den eingegebenen Produkt- oder Wirkstoffbegriff und übliche Netzwerkmetadaten an die NIH Dietary Supplement Label Database. Profil, Tagebuch, Einnahmeplan, Dosis, Zeitplan und Sicherheitsdaten werden nicht gesendet. Treffer sind US-Etikettenreferenzen, keine aktuelle Rezeptur-, Dosis-, Zeitplan- oder Sicherheitsbewertung. Du kannst diese Einstellung später wieder ausschalten.'**
  String get dsldConsentDetail;

  /// No description provided for @enableDsldLookup.
  ///
  /// In de, this message translates to:
  /// **'Etikettensuche aktivieren'**
  String get enableDsldLookup;

  /// No description provided for @dsldSearchResults.
  ///
  /// In de, this message translates to:
  /// **'US-Supplementetikett-Treffer'**
  String get dsldSearchResults;

  /// No description provided for @dsldNoResults.
  ///
  /// In de, this message translates to:
  /// **'Für den eingegebenen Begriff wurden keine US-Supplementetikett-Treffer zurückgegeben. Es wurde nichts gespeichert; prüfe die aktuelle Packungsangabe.'**
  String get dsldNoResults;

  /// No description provided for @dsldProductSearchResults.
  ///
  /// In de, this message translates to:
  /// **'US-Supplementetikett-Vorschläge für dieses Produkt'**
  String get dsldProductSearchResults;

  /// No description provided for @dsldProductSearchResultsHelper.
  ///
  /// In de, this message translates to:
  /// **'Wähle ein Etikett zur Prüfung, bevor Namen übernommen werden. Es wird nichts automatisch gespeichert.'**
  String get dsldProductSearchResultsHelper;

  /// No description provided for @dsldSourceAttribution.
  ///
  /// In de, this message translates to:
  /// **'Etikettendaten des U.S. NIH Office of Dietary Supplements. Sie prüfen weder aktuelle Rezeptur, Verfügbarkeit oder Qualität und sind keine Empfehlung.'**
  String get dsldSourceAttribution;

  /// No description provided for @dsldUsLabelCandidate.
  ///
  /// In de, this message translates to:
  /// **'US-Supplementetikett-Treffer'**
  String get dsldUsLabelCandidate;

  /// No description provided for @dsldBrandCandidate.
  ///
  /// In de, this message translates to:
  /// **'Marke: {brand} · US-Supplementetikett-Treffer'**
  String dsldBrandCandidate(Object brand);

  /// No description provided for @dsldLabelDetailTitle.
  ///
  /// In de, this message translates to:
  /// **'Dieses US-Etikett abrufen?'**
  String get dsldLabelDetailTitle;

  /// No description provided for @dsldLabelDetailConfirmation.
  ///
  /// In de, this message translates to:
  /// **'Capi sendet nur die ausgewählte DSLD-Etikett-ID ({labelId}) und übliche Netzwerkmetadaten, um Etikettdetails abzurufen. Das ist eine getrennte Anfrage; Profil, Tagebuch, Einnahmeplan, Dosis, Zeitplan und Sicherheitsdaten werden nicht gesendet.'**
  String dsldLabelDetailConfirmation(Object labelId);

  /// No description provided for @retrieveDsldLabelDetails.
  ///
  /// In de, this message translates to:
  /// **'Etikettdetails abrufen'**
  String get retrieveDsldLabelDetails;

  /// No description provided for @dsldLabelLoading.
  ///
  /// In de, this message translates to:
  /// **'Ausgewähltes US-Etikett wird abgerufen …'**
  String get dsldLabelLoading;

  /// No description provided for @dsldLabelUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die Details des ausgewählten Online-Etiketts sind nicht verfügbar. Es wurde nichts gespeichert.'**
  String get dsldLabelUnavailable;

  /// No description provided for @dsldLabelReviewTitle.
  ///
  /// In de, this message translates to:
  /// **'US-Supplementetikett prüfen'**
  String get dsldLabelReviewTitle;

  /// No description provided for @dsldMarketStatus.
  ///
  /// In de, this message translates to:
  /// **'Marktstatus: {status}'**
  String dsldMarketStatus(Object status);

  /// No description provided for @dsldMarketOnMarket.
  ///
  /// In de, this message translates to:
  /// **'als verfügbar gelistet'**
  String get dsldMarketOnMarket;

  /// No description provided for @dsldMarketOffMarket.
  ///
  /// In de, this message translates to:
  /// **'als nicht verfügbar gelistet'**
  String get dsldMarketOffMarket;

  /// No description provided for @dsldMarketUnknown.
  ///
  /// In de, this message translates to:
  /// **'nicht angegeben'**
  String get dsldMarketUnknown;

  /// No description provided for @dsldEntryDate.
  ///
  /// In de, this message translates to:
  /// **'Etiketteintragsdatum: {date}'**
  String dsldEntryDate(Object date);

  /// No description provided for @dsldEntryDateUnknown.
  ///
  /// In de, this message translates to:
  /// **'Etiketteintragsdatum: nicht angegeben'**
  String get dsldEntryDateUnknown;

  /// No description provided for @dsldLabelReferenceNotice.
  ///
  /// In de, this message translates to:
  /// **'Deklarierte Etikettmengen sind nur Referenzwerte. Sie sind nicht deine tatsächliche Dosis, dein Zeitplan oder medizinischer Rat.'**
  String get dsldLabelReferenceNotice;

  /// No description provided for @dsldDeclaredAmountReference.
  ///
  /// In de, this message translates to:
  /// **'Deklariert pro Portion (nur Referenz): {amounts}'**
  String dsldDeclaredAmountReference(Object amounts);

  /// No description provided for @dsldNoDeclaredAmount.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Etiketteintrag ist keine deklarierte Menge pro Portion verfügbar.'**
  String get dsldNoDeclaredAmount;

  /// No description provided for @noDsldDeclaredIngredients.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Etiketteintrag sind keine deklarierten Wirkstoffe verfügbar.'**
  String get noDsldDeclaredIngredients;

  /// No description provided for @addDsldIngredientRawName.
  ///
  /// In de, this message translates to:
  /// **'Nur Namen hinzufügen (eigene Dosis eintragen)'**
  String get addDsldIngredientRawName;

  /// No description provided for @copyDsldLabelFacts.
  ///
  /// In de, this message translates to:
  /// **'Etikettenname und Wirkstoffnamen übernehmen'**
  String get copyDsldLabelFacts;

  /// No description provided for @copyDsldLabelFactsHelp.
  ///
  /// In de, this message translates to:
  /// **'Übernimmt nur Namen zur Prüfung. Deklarierte Mengen, Einheiten, Zeitplan und Sicherheitsbewertung werden nicht übernommen.'**
  String get copyDsldLabelFactsHelp;

  /// No description provided for @externalCatalogSearchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die Online-Katalogsuche ist gerade nicht verfügbar. Es wurde nichts gespeichert.'**
  String get externalCatalogSearchUnavailable;

  /// No description provided for @openFoodFactsTextSearchConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts auf diesem Gerät erlauben?'**
  String get openFoodFactsTextSearchConsentTitle;

  /// No description provided for @openFoodFactsTextSearchConsentRequestedTerm.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts wird nach „{productName}“ durchsucht. Nur dieser zuvor angezeigte Produktname wird gesendet.'**
  String openFoodFactsTextSearchConsentRequestedTerm(String productName);

  /// No description provided for @openFoodFactsTextSearchConsentExclusions.
  ///
  /// In de, this message translates to:
  /// **'Capi fügt niemals Profil, Mahlzeiten, Gesundheitsdaten, Medikamente oder Einnahmepläne hinzu. Zusätzlich zum Produktnamen werden nur technische Verbindungsdaten übertragen.'**
  String get openFoodFactsTextSearchConsentExclusions;

  /// No description provided for @openFoodFactsTextSearchConsentStorage.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts ist eine weltweite Community-Datenbank. Nachdem du mindestens 3 Zeichen eingegeben und kurz gewartet hast, werden Online-Treffer zusammen mit den Treffern auf diesem Gerät aktualisiert. Anfragen werden zum Schutz des Dienstes begrenzt. Ergebnisse werden weder automatisch gespeichert noch übernommen. Die Freigabe wird nur auf diesem Gerät gespeichert und kann später in den Einstellungen wieder ausgeschaltet werden.'**
  String get openFoodFactsTextSearchConsentStorage;

  /// No description provided for @openFoodFactsTextSearchConsentDeny.
  ///
  /// In de, this message translates to:
  /// **'Nicht erlauben'**
  String get openFoodFactsTextSearchConsentDeny;

  /// No description provided for @openFoodFactsTextSearchConsentAllow.
  ///
  /// In de, this message translates to:
  /// **'Erlauben und suchen'**
  String get openFoodFactsTextSearchConsentAllow;

  /// No description provided for @mealFavoriteSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Favorit konnte nicht gespeichert werden.'**
  String get mealFavoriteSaveFailed;

  /// No description provided for @localSpeechRecognitionUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Lokale Spracherkennung ist auf diesem Gerät nicht verfügbar.'**
  String get localSpeechRecognitionUnavailable;

  /// No description provided for @mealSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Lokales Speichern nicht möglich.'**
  String get mealSaveFailed;

  /// No description provided for @manualFoodReviewOnlineTitle.
  ///
  /// In de, this message translates to:
  /// **'Online-Angaben mit Packung prüfen'**
  String get manualFoodReviewOnlineTitle;

  /// No description provided for @manualFoodReviewLabelTitle.
  ///
  /// In de, this message translates to:
  /// **'Nährwertetikett übertragen'**
  String get manualFoodReviewLabelTitle;

  /// No description provided for @manualFoodReviewOnlineInstructions.
  ///
  /// In de, this message translates to:
  /// **'Die Vorschlagswerte sind nur eine Arbeitshilfe. Prüfe sie pro 100 g beziehungsweise 100 ml an der aktuellen Packung. Dezimalstellen können ein Komma oder einen Punkt verwenden; keine Tausendertrennzeichen.'**
  String get manualFoodReviewOnlineInstructions;

  /// No description provided for @manualFoodReviewLabelInstructions.
  ///
  /// In de, this message translates to:
  /// **'Trage die Angaben pro 100 g beziehungsweise 100 ml direkt vom Herstelleretikett ein. Dezimalstellen können ein Komma oder einen Punkt verwenden; keine Tausendertrennzeichen.'**
  String get manualFoodReviewLabelInstructions;

  /// No description provided for @manualFoodReviewOnlineNoFurtherSearch.
  ///
  /// In de, this message translates to:
  /// **'Dieses Formular startet keine weitere Online-Suche. Die Angaben werden erst nach deiner Prüfung lokal gespeichert.'**
  String get manualFoodReviewOnlineNoFurtherSearch;

  /// No description provided for @manualFoodReviewLabelNoFurtherSearch.
  ///
  /// In de, this message translates to:
  /// **'Dieses Formular startet keine Online-Suche. Die Angaben werden erst nach deiner Prüfung lokal gespeichert.'**
  String get manualFoodReviewLabelNoFurtherSearch;

  /// No description provided for @manualFoodReviewCurrentPackage.
  ///
  /// In de, this message translates to:
  /// **'Ich habe Produktname, Barcode und Werte mit der aktuellen Packung abgeglichen.'**
  String get manualFoodReviewCurrentPackage;

  /// No description provided for @manualFoodReviewRequired.
  ///
  /// In de, this message translates to:
  /// **'Bestätige die Prüfung, um den lokalen Eintrag zu speichern.'**
  String get manualFoodReviewRequired;

  /// No description provided for @manualFoodOnlineProductMetadataCleared.
  ///
  /// In de, this message translates to:
  /// **'Produktname oder Barcode wurde geändert. Online-Packungs- und Allergenangaben werden nicht gespeichert.'**
  String get manualFoodOnlineProductMetadataCleared;

  /// No description provided for @manualFoodOnlineProductMetadataTitle.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Online-Produktangaben'**
  String get manualFoodOnlineProductMetadataTitle;

  /// No description provided for @manualFoodOnlineAllergenTags.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Allergene: {tags}'**
  String manualFoodOnlineAllergenTags(Object tags);

  /// No description provided for @manualFoodOnlineTraceTags.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Spurenhinweise: {tags}'**
  String manualFoodOnlineTraceTags(Object tags);

  /// No description provided for @manualFoodOnlineIngredientAnalysisTags.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Zutatenanalyse: {tags}'**
  String manualFoodOnlineIngredientAnalysisTags(Object tags);

  /// No description provided for @manualFoodOnlineSafetyCategories.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Lebensmittelkategorien: {tags}'**
  String manualFoodOnlineSafetyCategories(Object tags);

  /// No description provided for @manualFoodOnlineMetadataNotReported.
  ///
  /// In de, this message translates to:
  /// **'Nicht angegeben'**
  String get manualFoodOnlineMetadataNotReported;

  /// No description provided for @manualFoodOnlineAllergenDataIncomplete.
  ///
  /// In de, this message translates to:
  /// **'Die Online-Quelle hat nicht beide Allergen- und Spurenfelder geliefert. Dieser Eintrag bleibt für die Allergieprüfung unklar.'**
  String get manualFoodOnlineAllergenDataIncomplete;

  /// No description provided for @manualFoodOnlineAllergenDataUnknownTerms.
  ///
  /// In de, this message translates to:
  /// **'Einige gemeldete Allergen- oder Spurenbegriffe werden lokal nicht verstanden. Dieser Eintrag bleibt für die Allergieprüfung unklar.'**
  String get manualFoodOnlineAllergenDataUnknownTerms;

  /// No description provided for @manualFoodOnlineAllergenDataRequiresReview.
  ///
  /// In de, this message translates to:
  /// **'Online-Daten allein zeigen nicht, dass keine Allergene aufgeführt sind. Prüfe diese Angaben an der aktuellen Packung.'**
  String get manualFoodOnlineAllergenDataRequiresReview;

  /// No description provided for @manualFoodOnlineProductMetadataReview.
  ///
  /// In de, this message translates to:
  /// **'Ich habe die gemeldeten Allergene, Spuren, Zutatenanalyse und Lebensmittelkategorien mit der aktuellen Packung abgeglichen.'**
  String get manualFoodOnlineProductMetadataReview;

  /// No description provided for @manualFoodOnlineProductMetadataReviewRequired.
  ///
  /// In de, this message translates to:
  /// **'Bestätige die Online-Produktangaben, um sie lokal zu speichern.'**
  String get manualFoodOnlineProductMetadataReviewRequired;

  /// No description provided for @manualFoodReportedServingQuantity.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Portionsmenge: {quantity}'**
  String manualFoodReportedServingQuantity(Object quantity);

  /// No description provided for @manualFoodServingLabelOptional.
  ///
  /// In de, this message translates to:
  /// **'Portionsbezeichnung (optional)'**
  String get manualFoodServingLabelOptional;

  /// No description provided for @manualFoodServingLabelHelper.
  ///
  /// In de, this message translates to:
  /// **'Übernimm die Portionsangabe von der Packung, zum Beispiel \"1 Scheibe (30 g)\".'**
  String get manualFoodServingLabelHelper;

  /// No description provided for @manualFoodServingQuantityOptional.
  ///
  /// In de, this message translates to:
  /// **'Angegebene Portionsmenge (g/ml, optional)'**
  String get manualFoodServingQuantityOptional;

  /// No description provided for @manualFoodServingQuantityHelper.
  ///
  /// In de, this message translates to:
  /// **'Trage die für diese Portion aufgedruckte Zahl ein. Bezeichnung und Menge werden zusammen gespeichert.'**
  String get manualFoodServingQuantityHelper;

  /// No description provided for @manualFoodServingBothRequired.
  ///
  /// In de, this message translates to:
  /// **'Gib Portionsbezeichnung und angegebene Menge ein oder lasse beides leer.'**
  String get manualFoodServingBothRequired;

  /// No description provided for @manualFoodServingLabelInvalid.
  ///
  /// In de, this message translates to:
  /// **'Verwende eine kurze, sichtbare Portionsangabe von der Packung.'**
  String get manualFoodServingLabelInvalid;

  /// No description provided for @manualFoodServingQuantityInvalid.
  ///
  /// In de, this message translates to:
  /// **'Gib eine ausdrücklich auf der Portionsangabe genannte Grammmenge zwischen 0 und 5000 ein.'**
  String get manualFoodServingQuantityInvalid;

  /// No description provided for @manualFoodConfidenceStatement.
  ///
  /// In de, this message translates to:
  /// **'Vertrauensstufe: {confidence}. Ein Mahlzeiteneintrag entsteht erst nach einer separaten Bestätigung.'**
  String manualFoodConfidenceStatement(Object confidence);

  /// No description provided for @manualFoodConfidenceManufacturer.
  ///
  /// In de, this message translates to:
  /// **'Herstelleretikett'**
  String get manualFoodConfidenceManufacturer;

  /// No description provided for @manualFoodConfidenceVerified.
  ///
  /// In de, this message translates to:
  /// **'verifiziert'**
  String get manualFoodConfidenceVerified;

  /// No description provided for @manualFoodConfidenceCommunity.
  ///
  /// In de, this message translates to:
  /// **'Community-Angabe, lokal geprüft'**
  String get manualFoodConfidenceCommunity;

  /// No description provided for @manualFoodConfidenceEstimated.
  ///
  /// In de, this message translates to:
  /// **'Schätzung'**
  String get manualFoodConfidenceEstimated;

  /// No description provided for @manualFoodConfidenceGeneric.
  ///
  /// In de, this message translates to:
  /// **'allgemeiner Datenwert'**
  String get manualFoodConfidenceGeneric;

  /// No description provided for @manualFoodSourceManualLabel.
  ///
  /// In de, this message translates to:
  /// **'Manuell übertragenes Herstelleretikett'**
  String get manualFoodSourceManualLabel;

  /// No description provided for @manualFoodDuplicateBarcode.
  ///
  /// In de, this message translates to:
  /// **'Dieser Barcode ist bereits gespeichert. Der vorhandene Eintrag wurde nicht ersetzt. Ändere den Barcode oder wähle den vorhandenen Eintrag.'**
  String get manualFoodDuplicateBarcode;

  /// No description provided for @manualFoodSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Produkt konnte nicht gespeichert werden.'**
  String get manualFoodSaveFailed;

  /// No description provided for @photoAiPayloadConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Externe Payload bestätigen'**
  String get photoAiPayloadConsentTitle;

  /// No description provided for @photoAiPayloadConsentDetail.
  ///
  /// In de, this message translates to:
  /// **'Gesendet werden:\\n\\n• dieses komprimierte Foto ({kilobytes} KB)\\n• bis zu {characters} Zeichen lokal erkannten OCR-Texts\\n• eine technische Extraktionsanweisung\\n\\nDer OCR-Text kann aus bis zu drei lokalen Etikettansichten zusammengeführt sein. Gesendet wird aber nur dieses primäre Foto; weitere Ansichten bleiben auf dem Gerät.\\n\\nNicht gesendet werden Profil, Medikamente, Gesundheitsdaten, frühere Mahlzeiten oder Gerätekennungen. Der konfigurierte Anbieter kann die Anfrage gemäß seinen eigenen Bedingungen verarbeiten.'**
  String photoAiPayloadConsentDetail(Object kilobytes, Object characters);

  /// No description provided for @photoAiPayloadConsentDeny.
  ///
  /// In de, this message translates to:
  /// **'Nicht senden'**
  String get photoAiPayloadConsentDeny;

  /// No description provided for @photoAiPayloadConsentApprove.
  ///
  /// In de, this message translates to:
  /// **'Einmalig senden'**
  String get photoAiPayloadConsentApprove;

  /// No description provided for @photoLocalAiPayloadConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Mit deinem lokalen Vision-Modell analysieren?'**
  String get photoLocalAiPayloadConsentTitle;

  /// No description provided for @photoLocalAiPayloadConsentDetail.
  ///
  /// In de, this message translates to:
  /// **'Nur an deine konfigurierte lokale Modelladresse werden gesendet:\\n\\n• dieses komprimierte Foto ({kilobytes} KB)\\n• bis zu {characters} Zeichen lokal erkannten OCR-Texts\\n• eine strukturierte Extraktionsanweisung\\n\\nCapi kontaktiert für diese Analyse keinen externen KI-Anbieter. Läuft das Modell auf einem anderen Gerät, wird die Payload über dein lokales Netzwerk übertragen; HTTP ist dabei nicht verschlüsselt und der Modellserver bestimmt eine mögliche Aufbewahrung.\\n\\nProfil, Medikamente, Gesundheitsdaten, frühere Mahlzeiten und Gerätekennungen werden nicht beigefügt.'**
  String photoLocalAiPayloadConsentDetail(Object kilobytes, Object characters);

  /// No description provided for @photoLocalAiPayloadConsentDeny.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get photoLocalAiPayloadConsentDeny;

  /// No description provided for @photoLocalAiPayloadConsentApprove.
  ///
  /// In de, this message translates to:
  /// **'Lokal analysieren'**
  String get photoLocalAiPayloadConsentApprove;

  /// No description provided for @photoCaptureTitle.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel fotografieren'**
  String get photoCaptureTitle;

  /// No description provided for @photoCaptureLocalPrivacyNotice.
  ///
  /// In de, this message translates to:
  /// **'Dieses Foto bleibt für Barcode- und Texterkennung im aktiven Erfassungsablauf. Ein konfiguriertes lokales oder externes Vision-Modell erhält es erst nach deiner separaten Bestätigung.'**
  String get photoCaptureLocalPrivacyNotice;

  /// No description provided for @photoCaptureCamera.
  ///
  /// In de, this message translates to:
  /// **'Kamera'**
  String get photoCaptureCamera;

  /// No description provided for @photoCaptureGallery.
  ///
  /// In de, this message translates to:
  /// **'Galerie'**
  String get photoCaptureGallery;

  /// No description provided for @photoCaptureLiveLabelScan.
  ///
  /// In de, this message translates to:
  /// **'Etikett live scannen'**
  String get photoCaptureLiveLabelScan;

  /// No description provided for @liveLabelScanTitle.
  ///
  /// In de, this message translates to:
  /// **'Zutaten live scannen'**
  String get liveLabelScanTitle;

  /// No description provided for @liveLabelScanInstructions.
  ///
  /// In de, this message translates to:
  /// **'Halte die Zutatenliste in den Rahmen. Erkannte Wörter werden live markiert; Text wird stabil, wenn mindestens 70 % der passenden Kamerabilder übereinstimmen. Tippe zum Nachfokussieren auf das Etikett. Die Erkennung bleibt auf diesem Gerät und ist keine Entwarnung.'**
  String get liveLabelScanInstructions;

  /// No description provided for @liveLabelScanCameraUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die Live-Kamera ist nicht verfügbar. Du kannst weiterhin ein Foto mit der Kamera oder aus der Galerie verwenden.'**
  String get liveLabelScanCameraUnavailable;

  /// No description provided for @liveLabelScanProgress.
  ///
  /// In de, this message translates to:
  /// **'Geprüfte Bilder: {frames} · stabile Zeilen: {lines}'**
  String liveLabelScanProgress(int frames, int lines);

  /// No description provided for @liveLabelScanWaiting.
  ///
  /// In de, this message translates to:
  /// **'Warte auf übereinstimmenden Text. Stabiler Text allein ist keine Entwarnung.'**
  String get liveLabelScanWaiting;

  /// No description provided for @liveLabelScanIncomplete.
  ///
  /// In de, this message translates to:
  /// **'Ein Teil des Textes ist stabil, aber der Scan ist unvollständig und kann keine Entwarnung geben.'**
  String get liveLabelScanIncomplete;

  /// No description provided for @liveLabelScanReady.
  ///
  /// In de, this message translates to:
  /// **'Der Text ist für eine reine Etikettprüfung bereit; er ist keine Sicherheitszusage.'**
  String get liveLabelScanReady;

  /// No description provided for @liveLabelScanEnd.
  ///
  /// In de, this message translates to:
  /// **'Scan beenden'**
  String get liveLabelScanEnd;

  /// No description provided for @liveLabelScanConflict.
  ///
  /// In de, this message translates to:
  /// **'Gefunden: {terms}'**
  String liveLabelScanConflict(Object terms);

  /// No description provided for @liveLabelScanClear.
  ///
  /// In de, this message translates to:
  /// **'In diesem vollständigen Scan wurden keine passenden Zutaten gefunden.'**
  String get liveLabelScanClear;

  /// No description provided for @liveLabelScanNoMatchSoFar.
  ///
  /// In de, this message translates to:
  /// **'Bisher wurden keine passenden Zutaten gefunden. Scanne weiter – das ist noch keine Entwarnung.'**
  String get liveLabelScanNoMatchSoFar;

  /// No description provided for @liveLabelScanUnclear.
  ///
  /// In de, this message translates to:
  /// **'Weiter scannen – dieses Etikett ist noch nicht eindeutig.'**
  String get liveLabelScanUnclear;

  /// No description provided for @liveLabelScanNotConfigured.
  ///
  /// In de, this message translates to:
  /// **'Richte zuerst ein Ernährungsprofil ein, bevor du Zutaten prüfst.'**
  String get liveLabelScanNotConfigured;

  /// No description provided for @photoCaptureBarcodeTitle.
  ///
  /// In de, this message translates to:
  /// **'Barcode {barcode}'**
  String photoCaptureBarcodeTitle(Object barcode);

  /// No description provided for @photoCaptureBarcodeCacheThenOptionalOnline.
  ///
  /// In de, this message translates to:
  /// **'Zuerst wird im lokalen Katalog gesucht; danach kann eine freigegebene Open-Food-Facts-Abfrage folgen.'**
  String get photoCaptureBarcodeCacheThenOptionalOnline;

  /// No description provided for @photoCaptureBarcodeLocalOnly.
  ///
  /// In de, this message translates to:
  /// **'Es wird nur dein lokaler Lebensmittelkatalog durchsucht.'**
  String get photoCaptureBarcodeLocalOnly;

  /// No description provided for @photoCaptureSearchBarcode.
  ///
  /// In de, this message translates to:
  /// **'Barcode suchen'**
  String get photoCaptureSearchBarcode;

  /// No description provided for @photoCaptureLabelViews.
  ///
  /// In de, this message translates to:
  /// **'Etikettansichten: {accepted}/{maximum}'**
  String photoCaptureLabelViews(int accepted, int maximum);

  /// No description provided for @photoCaptureAddLabelView.
  ///
  /// In de, this message translates to:
  /// **'Weitere Etikettansicht'**
  String get photoCaptureAddLabelView;

  /// No description provided for @photoCaptureOcrTextLabel.
  ///
  /// In de, this message translates to:
  /// **'Lokal erkannter Text – bitte prüfen und korrigieren'**
  String get photoCaptureOcrTextLabel;

  /// No description provided for @photoCaptureSavingLabelReview.
  ///
  /// In de, this message translates to:
  /// **'Etikettprüfung wird gespeichert…'**
  String get photoCaptureSavingLabelReview;

  /// No description provided for @photoCaptureSaveLabelReview.
  ///
  /// In de, this message translates to:
  /// **'Etikettprüfung lokal speichern'**
  String get photoCaptureSaveLabelReview;

  /// No description provided for @photoCaptureSaveLabelReviewHint.
  ///
  /// In de, this message translates to:
  /// **'Speichert nur OCR-Text und lokale Prüfung im verschlüsselten Prüfverlauf; es entsteht kein Lebensmittel oder Tagebucheintrag.'**
  String get photoCaptureSaveLabelReviewHint;

  /// No description provided for @photoCaptureSaveCrossCheckedReview.
  ///
  /// In de, this message translates to:
  /// **'Produkt- und Etikettprüfung lokal speichern'**
  String get photoCaptureSaveCrossCheckedReview;

  /// No description provided for @photoCaptureSaveCrossCheckedReviewHint.
  ///
  /// In de, this message translates to:
  /// **'Speichert die aktuellen Produktdaten und das erfasste Etikett als eine lokale Prüfung. Das Ergebnis bleibt unklar, wenn sie abweichen oder du nicht bestätigst, dass die Zutaten von derselben physischen Packung wie der gescannte Barcode stammen.'**
  String get photoCaptureSaveCrossCheckedReviewHint;

  /// No description provided for @photoCaptureLabelReviewUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Prüfung wird geladen oder ist nicht verfügbar. Die Etikettprüfung wurde nicht gespeichert.'**
  String get photoCaptureLabelReviewUnavailable;

  /// No description provided for @photoCaptureNutrientCandidates.
  ///
  /// In de, this message translates to:
  /// **'Nährwertkandidaten vom Etikett ({count})'**
  String photoCaptureNutrientCandidates(int count);

  /// No description provided for @photoCaptureNutrientCandidatesHint.
  ///
  /// In de, this message translates to:
  /// **'Die Werte stammen aus dem OCR-Text. Prüfe das Originaletikett, bevor du ein Lebensmittel anlegst.'**
  String get photoCaptureNutrientCandidatesHint;

  /// No description provided for @photoCaptureAnalyzeMeal.
  ///
  /// In de, this message translates to:
  /// **'Foto mit Vision-Modell analysieren'**
  String get photoCaptureAnalyzeMeal;

  /// No description provided for @photoCaptureAiDisabled.
  ///
  /// In de, this message translates to:
  /// **'Konfiguriere in den Einstellungen ein lokales Vision-Modell wie Ollama oder LM Studio oder aktiviere einen externen KI-Anbieter. Foto und lokaler OCR-Text werden erst nach deiner Bestätigung gesendet.'**
  String get photoCaptureAiDisabled;

  /// No description provided for @photoCaptureAiNeedsPhoto.
  ///
  /// In de, this message translates to:
  /// **'Ein Live-Etikettscan bleibt auf diesem Gerät und kann nicht für die Mahlzeit-Bildanalyse verwendet werden.'**
  String get photoCaptureAiNeedsPhoto;

  /// No description provided for @photoCaptureAiCandidates.
  ///
  /// In de, this message translates to:
  /// **'KI-Kandidaten'**
  String get photoCaptureAiCandidates;

  /// No description provided for @photoCaptureEstimateDetails.
  ///
  /// In de, this message translates to:
  /// **'Schätzung: {minimum}–{maximum} g · Vertrauen: {confidence}%'**
  String photoCaptureEstimateDetails(int minimum, int maximum, int confidence);

  /// No description provided for @photoCaptureConfirmFoods.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel bestätigen'**
  String get photoCaptureConfirmFoods;

  /// No description provided for @photoCaptureMaximumLabelViewsReached.
  ///
  /// In de, this message translates to:
  /// **'Es sind bereits drei Etikettansichten erfasst. Prüfe das Originaletikett.'**
  String get photoCaptureMaximumLabelViewsReached;

  /// No description provided for @photoCaptureImageInvalid.
  ///
  /// In de, this message translates to:
  /// **'Das ausgewählte Bild ist leer oder größer als 8 MB.'**
  String get photoCaptureImageInvalid;

  /// No description provided for @photoCaptureOcrTextTooLong.
  ///
  /// In de, this message translates to:
  /// **'Diese Ansicht enthält zu viel OCR-Text. Bitte näher und nur das Etikett fotografieren.'**
  String get photoCaptureOcrTextTooLong;

  /// No description provided for @photoCaptureOcrNoText.
  ///
  /// In de, this message translates to:
  /// **'Auf dieser Ansicht wurde kein Text erkannt. Bitte das Etikett direkt prüfen oder erneut fotografieren.'**
  String get photoCaptureOcrNoText;

  /// No description provided for @photoCaptureRecognitionFailed.
  ///
  /// In de, this message translates to:
  /// **'Lokale Bilderkennung fehlgeschlagen. Du kannst ein anderes Foto wählen.'**
  String get photoCaptureRecognitionFailed;

  /// No description provided for @photoCaptureBarcodeNotFound.
  ///
  /// In de, this message translates to:
  /// **'Kein Produkt gefunden. Bitte Etikett prüfen.'**
  String get photoCaptureBarcodeNotFound;

  /// No description provided for @photoCaptureBarcodeLookupFailed.
  ///
  /// In de, this message translates to:
  /// **'Barcode-Abfrage fehlgeschlagen.'**
  String get photoCaptureBarcodeLookupFailed;

  /// No description provided for @photoCaptureLabelTextInvalid.
  ///
  /// In de, this message translates to:
  /// **'Der Etiketttext ist nicht speicherbar. Bitte sichtbaren Text prüfen.'**
  String get photoCaptureLabelTextInvalid;

  /// No description provided for @photoCaptureSaveLabelReviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Etikettprüfung speichern?'**
  String get photoCaptureSaveLabelReviewTitle;

  /// No description provided for @photoCaptureSaveLabelReviewDetail.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert werden der aktuell angezeigte lokale Etiketttext und diese Textprüfung im verschlüsselten Prüfverlauf. Es wird kein Lebensmittel und kein Tagebucheintrag erstellt. Der Eintrag kann später einzeln oder vollständig gelöscht werden.'**
  String get photoCaptureSaveLabelReviewDetail;

  /// No description provided for @photoCaptureSaveCrossCheckedReviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Produkt- und Etikettprüfung speichern?'**
  String get photoCaptureSaveCrossCheckedReviewTitle;

  /// No description provided for @photoCaptureSaveCrossCheckedReviewDetail.
  ///
  /// In de, this message translates to:
  /// **'Dies speichert aktuelle Produktdaten und erfasstes Etikett als eine lokale Prüfung. Das Ergebnis bleibt unklar, wenn sie abweichen oder du nicht bestätigst, dass die Zutaten von derselben physischen Packung wie der gescannte Barcode stammen.'**
  String get photoCaptureSaveCrossCheckedReviewDetail;

  /// No description provided for @photoCaptureDoNotSave.
  ///
  /// In de, this message translates to:
  /// **'Nicht speichern'**
  String get photoCaptureDoNotSave;

  /// No description provided for @photoCaptureLabelReviewSaved.
  ///
  /// In de, this message translates to:
  /// **'Etikettprüfung lokal gespeichert. Es wurde kein Tagebucheintrag angelegt.'**
  String get photoCaptureLabelReviewSaved;

  /// No description provided for @photoCaptureCrossCheckedReviewSaved.
  ///
  /// In de, this message translates to:
  /// **'Produkt- und Etikettprüfung lokal gespeichert.'**
  String get photoCaptureCrossCheckedReviewSaved;

  /// No description provided for @photoCaptureLabelReviewSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Etikettprüfung konnte nicht gespeichert werden.'**
  String get photoCaptureLabelReviewSaveFailed;

  /// No description provided for @photoCaptureAnalysisFailed.
  ///
  /// In de, this message translates to:
  /// **'Analyse fehlgeschlagen. Endpunkt, Modell, Schlüssel und Netzwerk prüfen.'**
  String get photoCaptureAnalysisFailed;

  /// No description provided for @photoCaptureSafetyConflictTitle.
  ///
  /// In de, this message translates to:
  /// **'Profilrelevanter Hinweis im OCR-Text'**
  String get photoCaptureSafetyConflictTitle;

  /// No description provided for @photoCaptureSafetyConflictTraceDetail.
  ///
  /// In de, this message translates to:
  /// **'Ein möglicher Spurenhinweis wurde erkannt. Bitte das Etikett kontrollieren.'**
  String get photoCaptureSafetyConflictTraceDetail;

  /// No description provided for @photoCaptureSafetyConflictDetail.
  ///
  /// In de, this message translates to:
  /// **'Ein profilrelevanter Begriff wurde erkannt. Bitte das Etikett kontrollieren.'**
  String get photoCaptureSafetyConflictDetail;

  /// No description provided for @photoCaptureSafetyProfileNotConfiguredTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein Einkaufsprofil eingerichtet'**
  String get photoCaptureSafetyProfileNotConfiguredTitle;

  /// No description provided for @photoCaptureSafetyProfileNotConfiguredDetail.
  ///
  /// In de, this message translates to:
  /// **'Lege Allergien, Unverträglichkeiten oder Ernährungsprofile an, um OCR-Hinweise einzuordnen.'**
  String get photoCaptureSafetyProfileNotConfiguredDetail;

  /// No description provided for @photoCaptureSafetyUnclearTitle.
  ///
  /// In de, this message translates to:
  /// **'OCR-Text nicht ausreichend für Entwarnung'**
  String get photoCaptureSafetyUnclearTitle;

  /// No description provided for @photoCaptureSafetyUnclearDetail.
  ///
  /// In de, this message translates to:
  /// **'Kein passender Begriff erkannt. Ein Foto kann aber unvollständig oder falsch gelesen sein; daher gibt es keine grüne Freigabe.'**
  String get photoCaptureSafetyUnclearDetail;

  /// No description provided for @photoCaptureOcrGuidanceNoText.
  ///
  /// In de, this message translates to:
  /// **'Kein lesbarer OCR-Text. Prüfe das Etikett direkt oder fotografiere es erneut.'**
  String get photoCaptureOcrGuidanceNoText;

  /// No description provided for @photoCaptureOcrGuidanceOneView.
  ///
  /// In de, this message translates to:
  /// **'1 von {maximum} Ansichten. Eine weitere Ansicht kann verdeckten Text zeigen; sie ist keine Entwarnung.'**
  String photoCaptureOcrGuidanceOneView(int maximum);

  /// No description provided for @photoCaptureOcrGuidancePartialViews.
  ///
  /// In de, this message translates to:
  /// **'{accepted} von {maximum} Ansichten. Der Text bleibt unbestätigtes OCR und keine Entwarnung.'**
  String photoCaptureOcrGuidancePartialViews(int accepted, int maximum);

  /// No description provided for @photoCaptureOcrGuidanceFullViews.
  ///
  /// In de, this message translates to:
  /// **'{maximum} von {maximum} Ansichten. Der Text bleibt unbestätigtes OCR und keine Entwarnung.'**
  String photoCaptureOcrGuidanceFullViews(int maximum);

  /// No description provided for @photoCaptureOcrCharacterLimit.
  ///
  /// In de, this message translates to:
  /// **'Der sichtbare OCR-Text ist auf {maximum} Zeichen begrenzt; prüfe das Originaletikett.'**
  String photoCaptureOcrCharacterLimit(int maximum);

  /// No description provided for @photoCaptureOcrNoLiveProof.
  ///
  /// In de, this message translates to:
  /// **'Dieser Text wurde nicht als vollständiger Live-Scan erfasst. Er kann keine Entwarnung geben.'**
  String get photoCaptureOcrNoLiveProof;

  /// No description provided for @photoCaptureOcrTextChanged.
  ///
  /// In de, this message translates to:
  /// **'Der angezeigte Text wurde nach dem Scan geändert. Scanne das Etikett erneut, ohne den Text zu bearbeiten.'**
  String get photoCaptureOcrTextChanged;

  /// No description provided for @photoCaptureOcrMissingIngredientStart.
  ///
  /// In de, this message translates to:
  /// **'Die Überschrift „Zutaten“ wurde nicht gelesen. Erfasse Überschrift und Liste zusammen.'**
  String get photoCaptureOcrMissingIngredientStart;

  /// No description provided for @photoCaptureOcrMissingIngredientEnd.
  ///
  /// In de, this message translates to:
  /// **'Das Ende der Zutatenliste wurde nicht gelesen. Erfasse die vollständige Liste bis zum nächsten Abschnitt.'**
  String get photoCaptureOcrMissingIngredientEnd;

  /// No description provided for @photoCaptureOcrNeedSteadierScan.
  ///
  /// In de, this message translates to:
  /// **'Der Zutatentext war nicht über genügend Bilder stabil. Halte die Packung ruhig und scanne erneut.'**
  String get photoCaptureOcrNeedSteadierScan;

  /// No description provided for @photoCaptureOcrDisconnectedFrames.
  ///
  /// In de, this message translates to:
  /// **'Der Scan wurde unterbrochen oder wechselte das Etikett. Starte einen neuen Scan eines Produkts.'**
  String get photoCaptureOcrDisconnectedFrames;

  /// No description provided for @photoCaptureOcrAmbiguousAllergenTerm.
  ///
  /// In de, this message translates to:
  /// **'Ein Wort könnte ein falsch erkannter Allergenbegriff sein. Prüfe das Originaletikett.'**
  String get photoCaptureOcrAmbiguousAllergenTerm;

  /// No description provided for @photoCaptureOcrEditedText.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiteter Text kann keine Entwarnung geben. Scanne das Etikett erneut, ohne ihn zu bearbeiten.'**
  String get photoCaptureOcrEditedText;

  /// No description provided for @photoCaptureOcrTooManyViews.
  ///
  /// In de, this message translates to:
  /// **'Zu viele Etikettansichten wurden kombiniert. Starte einen neuen Scan eines Produkts.'**
  String get photoCaptureOcrTooManyViews;

  /// No description provided for @photoCaptureOcrLineLimit.
  ///
  /// In de, this message translates to:
  /// **'Der Scan hat sein Zeilenlimit erreicht. Prüfe das Originaletikett oder scanne weniger Zeilen gleichzeitig.'**
  String get photoCaptureOcrLineLimit;

  /// No description provided for @photoMealReviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit bestätigen'**
  String get photoMealReviewTitle;

  /// No description provided for @photoMealReviewInstructions.
  ///
  /// In de, this message translates to:
  /// **'Die KI-Kandidaten sind nur Hinweise. Nimm nur passende Kandidaten auf, suche das lokale Lebensmittel selbst aus und prüfe die Menge. Erst danach wird gespeichert.'**
  String get photoMealReviewInstructions;

  /// No description provided for @photoMealModelRange.
  ///
  /// In de, this message translates to:
  /// **'Modellbereich: {minimum}–{maximum} g. Nicht zugeordnet.'**
  String photoMealModelRange(Object minimum, Object maximum);

  /// No description provided for @photoMealCopyCandidateToSearch.
  ///
  /// In de, this message translates to:
  /// **'KI-Begriff nur als Suchtext übernehmen'**
  String get photoMealCopyCandidateToSearch;

  /// No description provided for @photoMealLocalFoodSearch.
  ///
  /// In de, this message translates to:
  /// **'Lokales Lebensmittel suchen'**
  String get photoMealLocalFoodSearch;

  /// No description provided for @photoMealLocalFoodSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Mindestens 2 Zeichen'**
  String get photoMealLocalFoodSearchHint;

  /// No description provided for @photoMealLocalFoodSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Durchsucht nur deinen lokalen Lebensmittelkatalog.'**
  String get photoMealLocalFoodSearchHelper;

  /// No description provided for @photoMealSelectToMap.
  ///
  /// In de, this message translates to:
  /// **'Zum Zuordnen zuerst bewusst aufnehmen auswählen.'**
  String get photoMealSelectToMap;

  /// No description provided for @photoMealConfirmedAmount.
  ///
  /// In de, this message translates to:
  /// **'Bestätigte Menge (g)'**
  String get photoMealConfirmedAmount;

  /// No description provided for @photoMealConfirmedAmountHint.
  ///
  /// In de, this message translates to:
  /// **'Gramm selbst eintragen. Für ml eine geprüfte passende Grammmenge verwenden.'**
  String get photoMealConfirmedAmountHint;

  /// No description provided for @photoMealSaveAction.
  ///
  /// In de, this message translates to:
  /// **'Bestätigt speichern'**
  String get photoMealSaveAction;

  /// No description provided for @photoMealInvalidCandidates.
  ///
  /// In de, this message translates to:
  /// **'Für alle eingeschlossenen Kandidaten Lebensmittel und plausible Menge angeben.'**
  String get photoMealInvalidCandidates;

  /// No description provided for @photoMealNoCandidates.
  ///
  /// In de, this message translates to:
  /// **'Wähle mindestens einen Kandidaten bewusst aus und ordne ein lokales Lebensmittel zu.'**
  String get photoMealNoCandidates;

  /// No description provided for @photoMealConfirmedLabel.
  ///
  /// In de, this message translates to:
  /// **'Bestätigte Foto-Mahlzeit'**
  String get photoMealConfirmedLabel;

  /// No description provided for @photoMealSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit konnte nicht gespeichert werden.'**
  String get photoMealSaveFailed;

  /// No description provided for @photoMealNoLocalFoodSelected.
  ///
  /// In de, this message translates to:
  /// **'Noch kein lokales Lebensmittel ausgewählt.'**
  String get photoMealNoLocalFoodSelected;

  /// No description provided for @photoMealSelectedFood.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählt: {food}'**
  String photoMealSelectedFood(Object food);

  /// No description provided for @photoMealLocalSearchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Lokale Suche nicht verfügbar. Versuche es erneut.'**
  String get photoMealLocalSearchUnavailable;

  /// No description provided for @foodEnergyPer100g.
  ///
  /// In de, this message translates to:
  /// **'{energy} kcal je 100 g'**
  String foodEnergyPer100g(Object energy);

  /// No description provided for @nutritionToolsTitle.
  ///
  /// In de, this message translates to:
  /// **'Rezepte & Vorrat'**
  String get nutritionToolsTitle;

  /// No description provided for @nutritionToolsWeeklyPlan.
  ///
  /// In de, this message translates to:
  /// **'Wochenplan'**
  String get nutritionToolsWeeklyPlan;

  /// No description provided for @nutritionToolsNoWeeklyPlanTeaser.
  ///
  /// In de, this message translates to:
  /// **'Sobald ein sicher nutzbares eigenes Rezept gespeichert ist, erscheint hier ein lokaler Entwurf.'**
  String get nutritionToolsNoWeeklyPlanTeaser;

  /// No description provided for @nutritionToolsWeeklyPlanTeaser.
  ///
  /// In de, this message translates to:
  /// **'Ein unverbindlicher Entwurf mit einer Portion pro Tag. Er erfasst keine Mahlzeit und fügt nichts automatisch zur Einkaufsliste hinzu.'**
  String get nutritionToolsWeeklyPlanTeaser;

  /// No description provided for @nutritionToolsPlanHint.
  ///
  /// In de, this message translates to:
  /// **'Hinweis'**
  String get nutritionToolsPlanHint;

  /// No description provided for @nutritionToolsViewSevenDays.
  ///
  /// In de, this message translates to:
  /// **'7 Tage ansehen'**
  String get nutritionToolsViewSevenDays;

  /// No description provided for @nutritionToolsSuitableRecipes.
  ///
  /// In de, this message translates to:
  /// **'Passende eigene Rezepte'**
  String get nutritionToolsSuitableRecipes;

  /// No description provided for @nutritionSuggestionWhy.
  ///
  /// In de, this message translates to:
  /// **'Darum passt es'**
  String get nutritionSuggestionWhy;

  /// No description provided for @nutritionSuggestionProtein.
  ///
  /// In de, this message translates to:
  /// **'{amount} g Protein pro Portion'**
  String nutritionSuggestionProtein(Object amount);

  /// No description provided for @nutritionSuggestionFiber.
  ///
  /// In de, this message translates to:
  /// **'{amount} g Ballaststoffe pro Portion'**
  String nutritionSuggestionFiber(Object amount);

  /// No description provided for @nutritionSuggestionPantry.
  ///
  /// In de, this message translates to:
  /// **'{amount}% bereits im Vorrat'**
  String nutritionSuggestionPantry(Object amount);

  /// No description provided for @nutritionSuggestionSavedRecipe.
  ///
  /// In de, this message translates to:
  /// **'Ein von dir gespeichertes Rezept'**
  String get nutritionSuggestionSavedRecipe;

  /// No description provided for @nutritionSuggestionReviewNotice.
  ///
  /// In de, this message translates to:
  /// **'Rezepte mit dokumentierten Lebensmittelkonflikten werden ausgeblendet. Rezept und aktuelles Etikett vor dem Essen prüfen.'**
  String get nutritionSuggestionReviewNotice;

  /// No description provided for @nutritionToolsIncompleteNutritionRanking.
  ///
  /// In de, this message translates to:
  /// **'Tagesnährwerte sind unvollständig; Protein-, Ballaststoff- und Kalorienwerte bestimmen diese Reihenfolge nicht.'**
  String get nutritionToolsIncompleteNutritionRanking;

  /// No description provided for @nutritionToolsDietaryCompatibilityCheck.
  ///
  /// In de, this message translates to:
  /// **'Ernährungsform und Zutatenverträglichkeit vor Auswahl erneut prüfen.'**
  String get nutritionToolsDietaryCompatibilityCheck;

  /// No description provided for @nutritionToolsShoppingList.
  ///
  /// In de, this message translates to:
  /// **'Liste'**
  String get nutritionToolsShoppingList;

  /// No description provided for @nutritionToolsLog.
  ///
  /// In de, this message translates to:
  /// **'Erfassen'**
  String get nutritionToolsLog;

  /// No description provided for @nutritionToolsRecipes.
  ///
  /// In de, this message translates to:
  /// **'Eigene Rezepte'**
  String get nutritionToolsRecipes;

  /// No description provided for @nutritionToolsRecipe.
  ///
  /// In de, this message translates to:
  /// **'Rezept'**
  String get nutritionToolsRecipe;

  /// No description provided for @nutritionToolsNoRecipes.
  ///
  /// In de, this message translates to:
  /// **'Noch kein lokales Rezept gespeichert.'**
  String get nutritionToolsNoRecipes;

  /// No description provided for @nutritionToolsRecipeSummary.
  ///
  /// In de, this message translates to:
  /// **'{ingredients, plural, =1{1 Zutat} other{{ingredients} Zutaten}} · {servings, plural, =1{1 Portion} other{{servings} Portionen}} · {minutes} Min.'**
  String nutritionToolsRecipeSummary(
    int ingredients,
    int servings,
    int minutes,
  );

  /// No description provided for @nutritionToolsRecordOneServing.
  ///
  /// In de, this message translates to:
  /// **'Eine Portion erfassen'**
  String get nutritionToolsRecordOneServing;

  /// No description provided for @nutritionToolsDeleteRecipe.
  ///
  /// In de, this message translates to:
  /// **'Rezept löschen'**
  String get nutritionToolsDeleteRecipe;

  /// No description provided for @nutritionToolsPantry.
  ///
  /// In de, this message translates to:
  /// **'Vorrat'**
  String get nutritionToolsPantry;

  /// No description provided for @nutritionToolsStock.
  ///
  /// In de, this message translates to:
  /// **'Bestand'**
  String get nutritionToolsStock;

  /// No description provided for @nutritionToolsNoPantry.
  ///
  /// In de, this message translates to:
  /// **'Noch kein lokaler Vorrat erfasst.'**
  String get nutritionToolsNoPantry;

  /// No description provided for @nutritionToolsPantryAmount.
  ///
  /// In de, this message translates to:
  /// **'{grams} g'**
  String nutritionToolsPantryAmount(Object grams);

  /// No description provided for @nutritionToolsPantryAmountWithExpiry.
  ///
  /// In de, this message translates to:
  /// **'{grams} g · bis {date}'**
  String nutritionToolsPantryAmountWithExpiry(Object grams, Object date);

  /// No description provided for @nutritionToolsDeletePantry.
  ///
  /// In de, this message translates to:
  /// **'Vorrat löschen'**
  String get nutritionToolsDeletePantry;

  /// No description provided for @nutritionToolsPantryFootnote.
  ///
  /// In de, this message translates to:
  /// **'Vorräte werden nicht automatisch durch Mahlzeiten reduziert. So vermeidet Capi falsche Bestände; jede Änderung bleibt eine bewusste Bestätigung.'**
  String get nutritionToolsPantryFootnote;

  /// No description provided for @nutritionToolsRecipeLogFailed.
  ///
  /// In de, this message translates to:
  /// **'Rezept konnte nicht erfasst werden.'**
  String get nutritionToolsRecipeLogFailed;

  /// No description provided for @nutritionToolsNoWeeklyPlanTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein Wochenplan verfügbar'**
  String get nutritionToolsNoWeeklyPlanTitle;

  /// No description provided for @nutritionToolsNoWeeklyPlanDetails.
  ///
  /// In de, this message translates to:
  /// **'Speichere mindestens ein eigenes Rezept mit vollständigen, zu deinem Profil passenden Zutaten. Bei ungeklärten Angaben oder wichtigen Sicherheitsmeldungen bleibt der Entwurf leer.'**
  String get nutritionToolsNoWeeklyPlanDetails;

  /// No description provided for @nutritionToolsSevenDayDraft.
  ///
  /// In de, this message translates to:
  /// **'7-Tage-Entwurf'**
  String get nutritionToolsSevenDayDraft;

  /// No description provided for @nutritionToolsWeeklyPlanDetails.
  ///
  /// In de, this message translates to:
  /// **'Eine Portion pro Tag als Planungshilfe. Auswahl, Zubereitung und Erfassen bleiben deine Entscheidung.'**
  String get nutritionToolsWeeklyPlanDetails;

  /// No description provided for @nutritionToolsPlanDaySummary.
  ///
  /// In de, this message translates to:
  /// **'{recipe} · {minutes} Min. · {coverage} % im Vorrat'**
  String nutritionToolsPlanDaySummary(Object recipe, int minutes, int coverage);

  /// No description provided for @nutritionToolsListForPlan.
  ///
  /// In de, this message translates to:
  /// **'Liste für Entwurf'**
  String get nutritionToolsListForPlan;

  /// No description provided for @nutritionToolsSaveRecipe.
  ///
  /// In de, this message translates to:
  /// **'Rezept speichern'**
  String get nutritionToolsSaveRecipe;

  /// No description provided for @nutritionToolsRecipeName.
  ///
  /// In de, this message translates to:
  /// **'Rezeptname'**
  String get nutritionToolsRecipeName;

  /// No description provided for @nutritionToolsServings.
  ///
  /// In de, this message translates to:
  /// **'Portionen'**
  String get nutritionToolsServings;

  /// No description provided for @nutritionToolsPreparationMinutes.
  ///
  /// In de, this message translates to:
  /// **'Zubereitung (Min.)'**
  String get nutritionToolsPreparationMinutes;

  /// No description provided for @nutritionToolsSearchLocalIngredient.
  ///
  /// In de, this message translates to:
  /// **'Zutat lokal suchen'**
  String get nutritionToolsSearchLocalIngredient;

  /// No description provided for @nutritionToolsAmountGramsMilliliters.
  ///
  /// In de, this message translates to:
  /// **'Menge (g/ml)'**
  String get nutritionToolsAmountGramsMilliliters;

  /// No description provided for @nutritionToolsRemoveIngredient.
  ///
  /// In de, this message translates to:
  /// **'Zutat entfernen'**
  String get nutritionToolsRemoveIngredient;

  /// No description provided for @nutritionToolsAddIngredient.
  ///
  /// In de, this message translates to:
  /// **'Zutat hinzufügen'**
  String get nutritionToolsAddIngredient;

  /// No description provided for @nutritionToolsNotesOptional.
  ///
  /// In de, this message translates to:
  /// **'Notiz (optional)'**
  String get nutritionToolsNotesOptional;

  /// No description provided for @nutritionToolsRecipeItemsInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte alle Zutaten und Mengen prüfen.'**
  String get nutritionToolsRecipeItemsInvalid;

  /// No description provided for @nutritionToolsRecipeDetailsInvalid.
  ///
  /// In de, this message translates to:
  /// **'Name, Portionen und Zubereitungszeit prüfen.'**
  String get nutritionToolsRecipeDetailsInvalid;

  /// No description provided for @nutritionToolsRecipeSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Rezept konnte nicht gespeichert werden.'**
  String get nutritionToolsRecipeSaveFailed;

  /// No description provided for @nutritionToolsRecordPantry.
  ///
  /// In de, this message translates to:
  /// **'Vorrat erfassen'**
  String get nutritionToolsRecordPantry;

  /// No description provided for @nutritionToolsSearchLocalFood.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel lokal suchen'**
  String get nutritionToolsSearchLocalFood;

  /// No description provided for @nutritionToolsPantryAmountGramsMilliliters.
  ///
  /// In de, this message translates to:
  /// **'Bestand (g/ml)'**
  String get nutritionToolsPantryAmountGramsMilliliters;

  /// No description provided for @nutritionToolsExpiryOptional.
  ///
  /// In de, this message translates to:
  /// **'Mindestdatum optional'**
  String get nutritionToolsExpiryOptional;

  /// No description provided for @nutritionToolsPantryInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte Lebensmittel und Bestand prüfen.'**
  String get nutritionToolsPantryInvalid;

  /// No description provided for @nutritionToolsPantrySaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Vorrat konnte nicht gespeichert werden.'**
  String get nutritionToolsPantrySaveFailed;

  /// No description provided for @nutritionToolsLocalSearchSemantics.
  ///
  /// In de, this message translates to:
  /// **'{label}. Nur lokale Suche.'**
  String nutritionToolsLocalSearchSemantics(Object label);

  /// No description provided for @nutritionToolsLocalSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Mindestens 2 Zeichen'**
  String get nutritionToolsLocalSearchHint;

  /// No description provided for @nutritionToolsLocalSearchHelper.
  ///
  /// In de, this message translates to:
  /// **'Sucht nur auf diesem Gerät. Keine Online-Suche oder Datenübertragung.'**
  String get nutritionToolsLocalSearchHelper;

  /// No description provided for @nutritionToolsNoFoodSelected.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Lebensmittel ausgewählt.'**
  String get nutritionToolsNoFoodSelected;

  /// No description provided for @nutritionToolsSelectedFromLocalCatalog.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählt aus dem lokalen Katalog'**
  String get nutritionToolsSelectedFromLocalCatalog;

  /// No description provided for @nutritionToolsClearSelection.
  ///
  /// In de, this message translates to:
  /// **'Auswahl aufheben'**
  String get nutritionToolsClearSelection;

  /// No description provided for @nutritionToolsLocalSearchMinimum.
  ///
  /// In de, this message translates to:
  /// **'Tippe mindestens zwei Zeichen, um lokal zu suchen.'**
  String get nutritionToolsLocalSearchMinimum;

  /// No description provided for @nutritionToolsLocalSearchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Suche ist gerade nicht verfügbar. Bitte versuche es erneut.'**
  String get nutritionToolsLocalSearchUnavailable;

  /// No description provided for @nutritionToolsNoLocalResults.
  ///
  /// In de, this message translates to:
  /// **'Keine lokalen Treffer. Dieser Dialog startet keine Online-Suche.'**
  String get nutritionToolsNoLocalResults;

  /// No description provided for @nutritionToolsShoppingListTitle.
  ///
  /// In de, this message translates to:
  /// **'Einkaufsliste'**
  String get nutritionToolsShoppingListTitle;

  /// No description provided for @nutritionToolsShoppingListEmpty.
  ///
  /// In de, this message translates to:
  /// **'Für die vorgeschlagenen Rezepte fehlen keine Vorräte.'**
  String get nutritionToolsShoppingListEmpty;

  /// No description provided for @nutritionToolsShoppingListDetails.
  ///
  /// In de, this message translates to:
  /// **'Die Liste ist die Summe der vorgeschlagenen Einzelportionen minus deiner bestätigten Vorräte. „Gekauft“ erhöht den Vorrat nur nach deiner Bestätigung.'**
  String get nutritionToolsShoppingListDetails;

  /// No description provided for @nutritionToolsShoppingListItem.
  ///
  /// In de, this message translates to:
  /// **'{missing} g fehlen · {available} g im Vorrat'**
  String nutritionToolsShoppingListItem(Object missing, Object available);

  /// No description provided for @nutritionToolsShoppingListItemNoPantry.
  ///
  /// In de, this message translates to:
  /// **'{missing} g fehlen'**
  String nutritionToolsShoppingListItemNoPantry(Object missing);

  /// No description provided for @nutritionToolsPantryUpdateFailed.
  ///
  /// In de, this message translates to:
  /// **'Vorrat konnte nicht aktualisiert werden.'**
  String get nutritionToolsPantryUpdateFailed;

  /// No description provided for @nutritionDiaryPlanning.
  ///
  /// In de, this message translates to:
  /// **'Planung'**
  String get nutritionDiaryPlanning;

  /// No description provided for @nutritionNutrientCarbohydrates.
  ///
  /// In de, this message translates to:
  /// **'Kohlenhydrate'**
  String get nutritionNutrientCarbohydrates;

  /// No description provided for @nutritionNutrientFat.
  ///
  /// In de, this message translates to:
  /// **'Fett'**
  String get nutritionNutrientFat;

  /// No description provided for @nutritionNutrientEnergy.
  ///
  /// In de, this message translates to:
  /// **'Energie'**
  String get nutritionNutrientEnergy;

  /// No description provided for @nutritionMicronutrientsFourteenDays.
  ///
  /// In de, this message translates to:
  /// **'Mikronährstoffe über 14 Tage'**
  String get nutritionMicronutrientsFourteenDays;

  /// No description provided for @nutritionMicronutrientsNoConfirmedData.
  ///
  /// In de, this message translates to:
  /// **'Noch keine bestätigten Mikronährstoffdaten'**
  String get nutritionMicronutrientsNoConfirmedData;

  /// No description provided for @nutritionMicronutrientsWithSourceValues.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Nährstoff mit Quellenwerten} other{{count} Nährstoffe mit Quellenwerten}}'**
  String nutritionMicronutrientsWithSourceValues(int count);

  /// No description provided for @nutritionMicronutrientsMissingLabelValues.
  ///
  /// In de, this message translates to:
  /// **'Fehlende Etikettwerte werden nicht als null angenommen. Erfasse Herstellerwerte, bevor ein Trend angezeigt wird.'**
  String get nutritionMicronutrientsMissingLabelValues;

  /// No description provided for @nutritionMicronutrientDailyValue.
  ///
  /// In de, this message translates to:
  /// **'{value} {unit}/Tag'**
  String nutritionMicronutrientDailyValue(Object value, Object unit);

  /// No description provided for @nutritionMicronutrientSourceAverageNotice.
  ///
  /// In de, this message translates to:
  /// **'Dies ist ein Quellenmittelwert, keine Diagnose. Ohne persönliche fachliche Zielwerte wird kein Mangel behauptet.'**
  String get nutritionMicronutrientSourceAverageNotice;

  /// No description provided for @nutritionTodayMeals.
  ///
  /// In de, this message translates to:
  /// **'Heutige Mahlzeiten'**
  String get nutritionTodayMeals;

  /// No description provided for @nutritionMealDiaryTitle.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeitentagebuch'**
  String get nutritionMealDiaryTitle;

  /// No description provided for @nutritionMealDiaryPreviousDay.
  ///
  /// In de, this message translates to:
  /// **'Vorheriger Tag'**
  String get nutritionMealDiaryPreviousDay;

  /// No description provided for @nutritionMealDiaryNextDay.
  ///
  /// In de, this message translates to:
  /// **'Nächster Tag'**
  String get nutritionMealDiaryNextDay;

  /// No description provided for @nutritionMealDiaryLocalDateHelp.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeiten werden für den ausgewählten lokalen Kalendertag angezeigt.'**
  String get nutritionMealDiaryLocalDateHelp;

  /// No description provided for @nutritionMealDiaryLoadFailed.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeiten für diesen Tag konnten nicht geladen werden.'**
  String get nutritionMealDiaryLoadFailed;

  /// No description provided for @nutritionMealDiaryNoMeals.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Tag sind keine bestätigten Mahlzeiten erfasst.'**
  String get nutritionMealDiaryNoMeals;

  /// No description provided for @nutritionCopyYesterdayTooltip.
  ///
  /// In de, this message translates to:
  /// **'Nicht vorhandene Mahlzeiten von gestern übernehmen'**
  String get nutritionCopyYesterdayTooltip;

  /// No description provided for @nutritionNoConfirmedMeals.
  ///
  /// In de, this message translates to:
  /// **'Noch keine bestätigte Mahlzeit erfasst.'**
  String get nutritionNoConfirmedMeals;

  /// No description provided for @nutritionMealItemDetails.
  ///
  /// In de, this message translates to:
  /// **'{grams} g · Quelle: {source}'**
  String nutritionMealItemDetails(int grams, Object source);

  /// No description provided for @nutritionMealSlotUnassigned.
  ///
  /// In de, this message translates to:
  /// **'Ohne Slot'**
  String get nutritionMealSlotUnassigned;

  /// No description provided for @nutritionDeleteMeal.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit löschen'**
  String get nutritionDeleteMeal;

  /// No description provided for @nutritionDeleteMealQuestion.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit löschen?'**
  String get nutritionDeleteMealQuestion;

  /// No description provided for @nutritionDeleteMealDetails.
  ///
  /// In de, this message translates to:
  /// **'Der Eintrag wird entfernt und Tages- sowie Wochenwerte werden neu berechnet.'**
  String get nutritionDeleteMealDetails;

  /// No description provided for @nutritionCopyYesterdayNoNewMeals.
  ///
  /// In de, this message translates to:
  /// **'Keine neuen Mahlzeiten von gestern gefunden.'**
  String get nutritionCopyYesterdayNoNewMeals;

  /// No description provided for @nutritionCopyYesterdaySuccess.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Mahlzeit von gestern übernommen.} other{{count} Mahlzeiten von gestern übernommen.}}'**
  String nutritionCopyYesterdaySuccess(int count);

  /// No description provided for @nutritionCopyYesterdayFailed.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeiten konnten nicht übernommen werden.'**
  String get nutritionCopyYesterdayFailed;

  /// No description provided for @nutritionDayTypeTitle.
  ///
  /// In de, this message translates to:
  /// **'Heutige Energieansicht'**
  String get nutritionDayTypeTitle;

  /// No description provided for @nutritionDayTypeRegular.
  ///
  /// In de, this message translates to:
  /// **'Basis'**
  String get nutritionDayTypeRegular;

  /// No description provided for @nutritionDayTypeTraining.
  ///
  /// In de, this message translates to:
  /// **'Training'**
  String get nutritionDayTypeTraining;

  /// No description provided for @nutritionDayTypeRest.
  ///
  /// In de, this message translates to:
  /// **'Ruhe'**
  String get nutritionDayTypeRest;

  /// No description provided for @nutritionDayTypeExplanation.
  ///
  /// In de, this message translates to:
  /// **'Gilt nur für heute und ändert weder deine Mahlzeiten noch deinen Grundwert.'**
  String get nutritionDayTypeExplanation;

  /// No description provided for @mealAddTitle.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit erfassen'**
  String get mealAddTitle;

  /// No description provided for @mealEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit bearbeiten'**
  String get mealEditTitle;

  /// No description provided for @mealDescriptionLabel.
  ///
  /// In de, this message translates to:
  /// **'Produkt oder Mahlzeit suchen'**
  String get mealDescriptionLabel;

  /// No description provided for @mealDescriptionHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Dr. Schär Kaisersemmeln'**
  String get mealDescriptionHint;

  /// No description provided for @mealCapturePhotoAction.
  ///
  /// In de, this message translates to:
  /// **'Foto oder Etikett'**
  String get mealCapturePhotoAction;

  /// No description provided for @mealStopDictation.
  ///
  /// In de, this message translates to:
  /// **'Spracheingabe beenden'**
  String get mealStopDictation;

  /// No description provided for @mealSpeechStarting.
  ///
  /// In de, this message translates to:
  /// **'Spracherkennung wird gestartet'**
  String get mealSpeechStarting;

  /// No description provided for @mealDictateLocally.
  ///
  /// In de, this message translates to:
  /// **'Lokal diktieren'**
  String get mealDictateLocally;

  /// No description provided for @mealRecognizeDescriptionAction.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel aus Text hinzufügen'**
  String get mealRecognizeDescriptionAction;

  /// No description provided for @mealRecognizeDescriptionEmpty.
  ///
  /// In de, this message translates to:
  /// **'Gib vor dem Erkennen eine Lebensmittelbeschreibung ein.'**
  String get mealRecognizeDescriptionEmpty;

  /// No description provided for @mealParsedHeading.
  ///
  /// In de, this message translates to:
  /// **'Erkannte Vorschläge'**
  String get mealParsedHeading;

  /// No description provided for @mealParsedSafetyNotice.
  ///
  /// In de, this message translates to:
  /// **'Nichts wird automatisch hinzugefügt. Wähle jeden Eintrag bewusst aus und prüfe die Menge darunter.'**
  String get mealParsedSafetyNotice;

  /// No description provided for @mealSelectedFoodsHeading.
  ///
  /// In de, this message translates to:
  /// **'Ausgewählte Lebensmittel'**
  String get mealSelectedFoodsHeading;

  /// No description provided for @mealFrequentlyUsed.
  ///
  /// In de, this message translates to:
  /// **'Häufig verwendet'**
  String get mealFrequentlyUsed;

  /// No description provided for @mealQuickAdd.
  ///
  /// In de, this message translates to:
  /// **'Schnell hinzufügen'**
  String get mealQuickAdd;

  /// No description provided for @mealRecentCompleteMealDetails.
  ///
  /// In de, this message translates to:
  /// **'{count} Lebensmittel · zum Bearbeiten antippen'**
  String mealRecentCompleteMealDetails(int count);

  /// No description provided for @mealLabelOptional.
  ///
  /// In de, this message translates to:
  /// **'Bezeichnung (optional)'**
  String get mealLabelOptional;

  /// No description provided for @mealDetailsOptional.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeitendetails (optional)'**
  String get mealDetailsOptional;

  /// No description provided for @mealSlotLabel.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit-Slot'**
  String get mealSlotLabel;

  /// No description provided for @mealRecordedAtLabel.
  ///
  /// In de, this message translates to:
  /// **'Wann hast du diese Mahlzeit gegessen?'**
  String get mealRecordedAtLabel;

  /// No description provided for @mealRecordedAtHelp.
  ///
  /// In de, this message translates to:
  /// **'Wähle Datum und Uhrzeit, zu denen du die Mahlzeit gegessen hast. Mahlzeiten können nicht in der Zukunft liegen.'**
  String get mealRecordedAtHelp;

  /// No description provided for @mealRecordedAtFutureError.
  ///
  /// In de, this message translates to:
  /// **'Wähle ein Datum und eine Uhrzeit, die nicht in der Zukunft liegen.'**
  String get mealRecordedAtFutureError;

  /// No description provided for @mealConfirm.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get mealConfirm;

  /// No description provided for @mealSaveChanges.
  ///
  /// In de, this message translates to:
  /// **'Änderungen speichern'**
  String get mealSaveChanges;

  /// No description provided for @mealEditAction.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get mealEditAction;

  /// No description provided for @quickNutritionAction.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Summen'**
  String get quickNutritionAction;

  /// No description provided for @quickNutritionAddTitle.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Nährwertsummen erfassen'**
  String get quickNutritionAddTitle;

  /// No description provided for @quickNutritionEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Nährwertsummen bearbeiten'**
  String get quickNutritionEditTitle;

  /// No description provided for @quickNutritionDialogSemanticLabel.
  ///
  /// In de, this message translates to:
  /// **'Eintrag mit bekannten Nährwertsummen'**
  String get quickNutritionDialogSemanticLabel;

  /// No description provided for @quickNutritionIntro.
  ///
  /// In de, this message translates to:
  /// **'Trage nur Kalorien- und Makronährstoffsummen ein, die du kennst. Lass ein Feld leer, wenn der Wert unbekannt ist.'**
  String get quickNutritionIntro;

  /// No description provided for @quickNutritionAdditiveNotice.
  ///
  /// In de, this message translates to:
  /// **'Diese Werte werden zum Tagebuch addiert. Trage keine Summen ein, die bereits durch dokumentierte Lebensmittel enthalten sind.'**
  String get quickNutritionAdditiveNotice;

  /// No description provided for @quickNutritionUnknownDataNotice.
  ///
  /// In de, this message translates to:
  /// **'Für diesen Eintrag sind keine Lebensmittel, Zutaten, Ballaststoffe, Mikronährstoffe, Allergeninformationen oder Medikament-Lebensmittel-Prüfung dokumentiert.'**
  String get quickNutritionUnknownDataNotice;

  /// No description provided for @quickNutritionPartialDataNotice.
  ///
  /// In de, this message translates to:
  /// **'Nur eingetragene Kalorien- und Makronährstoffsummen werden gezählt. Leere Werte und alle lebensmittelbezogenen Daten bleiben unbekannt.'**
  String get quickNutritionPartialDataNotice;

  /// No description provided for @quickNutritionEntryTitle.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Nährwertsummen'**
  String get quickNutritionEntryTitle;

  /// No description provided for @nutritionDiaryQuickNutritionRecordedTotal.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte bekannte Summe'**
  String get nutritionDiaryQuickNutritionRecordedTotal;

  /// No description provided for @todayQuickNutritionRecordedTotal.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Nährwertsumme'**
  String get todayQuickNutritionRecordedTotal;

  /// No description provided for @quickNutritionEnergyLabel.
  ///
  /// In de, this message translates to:
  /// **'Energie (kcal)'**
  String get quickNutritionEnergyLabel;

  /// No description provided for @quickNutritionProteinLabel.
  ///
  /// In de, this message translates to:
  /// **'Protein (g)'**
  String get quickNutritionProteinLabel;

  /// No description provided for @quickNutritionCarbsLabel.
  ///
  /// In de, this message translates to:
  /// **'Kohlenhydrate (g)'**
  String get quickNutritionCarbsLabel;

  /// No description provided for @quickNutritionFatLabel.
  ///
  /// In de, this message translates to:
  /// **'Fett (g)'**
  String get quickNutritionFatLabel;

  /// No description provided for @quickNutritionValuesRequired.
  ///
  /// In de, this message translates to:
  /// **'Gib mindestens eine bekannte Summe größer als null ein.'**
  String get quickNutritionValuesRequired;

  /// No description provided for @quickNutritionValueInvalid.
  ///
  /// In de, this message translates to:
  /// **'Gib endliche, nicht negative Werte innerhalb der zulässigen Grenzen ein.'**
  String get quickNutritionValueInvalid;

  /// No description provided for @quickNutritionSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Die bekannten Nährwertsummen konnten nicht gespeichert werden. Prüfe die Werte und versuche es erneut.'**
  String get quickNutritionSaveFailed;

  /// No description provided for @quickNutritionReviewSemanticLabel.
  ///
  /// In de, this message translates to:
  /// **'Prüfung der Grenzen bekannter Nährwertsummen'**
  String get quickNutritionReviewSemanticLabel;

  /// No description provided for @quickNutritionReviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Grenzen bekannter Summen prüfen'**
  String get quickNutritionReviewTitle;

  /// No description provided for @quickNutritionReviewBoundary.
  ///
  /// In de, this message translates to:
  /// **'Diese exakten Summen können gespeichert werden, aber Zutaten, Allergene, Lebensmittelkategorien, Ballaststoffe, Mikronährstoffe und Medikament-Lebensmittel-Verträglichkeit bleiben unbekannt.'**
  String get quickNutritionReviewBoundary;

  /// No description provided for @quickNutritionAcknowledgementTitle.
  ///
  /// In de, this message translates to:
  /// **'Ich verstehe, dass diese Summen keine Lebensmittel identifizieren und keine Medikament-Lebensmittel-Verträglichkeit belegen.'**
  String get quickNutritionAcknowledgementTitle;

  /// No description provided for @quickNutritionAcknowledgementSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Speichere nur die in diesem Eintrag gezeigten exakten Summen. Bei geändertem Wert, Datum, Slot, Bezeichnung oder Profil ist eine neue Prüfung nötig.'**
  String get quickNutritionAcknowledgementSubtitle;

  /// No description provided for @quickNutritionReviewChanged.
  ///
  /// In de, this message translates to:
  /// **'Die Summen, Tagebuchdetails oder das Profil haben sich geändert. Prüfe die Einschränkung erneut.'**
  String get quickNutritionReviewChanged;

  /// No description provided for @quickNutritionProfileUnavailableTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil nicht verfügbar'**
  String get quickNutritionProfileUnavailableTitle;

  /// No description provided for @quickNutritionProfileUnavailableDetail.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Nährwertsummen können erst gespeichert werden, wenn das aktuelle lokale Profil für diese Einschränkungsprüfung verfügbar ist.'**
  String get quickNutritionProfileUnavailableDetail;

  /// No description provided for @quickNutritionDeleteAction.
  ///
  /// In de, this message translates to:
  /// **'Bekannte Summen löschen'**
  String get quickNutritionDeleteAction;

  /// No description provided for @quickNutritionDeleteQuestion.
  ///
  /// In de, this message translates to:
  /// **'Diese bekannten Nährwertsummen löschen?'**
  String get quickNutritionDeleteQuestion;

  /// No description provided for @quickNutritionDeleteDetails.
  ///
  /// In de, this message translates to:
  /// **'Dieser lokale Summeneintrag wird dauerhaft entfernt. Er entfernt keinen Lebensmitteleintrag.'**
  String get quickNutritionDeleteDetails;

  /// No description provided for @quickNutritionInvalidEditTarget.
  ///
  /// In de, this message translates to:
  /// **'Dieser Editor ist nur für einen Eintrag mit bekannten Nährwertsummen verfügbar.'**
  String get quickNutritionInvalidEditTarget;

  /// No description provided for @healthReportQuickNutritionLimitation.
  ///
  /// In de, this message translates to:
  /// **'{count} Einträge mit bekannten Nährwertsummen enthalten keine lebensmittelbezogenen Details. Zutaten, Ballaststoffe, Mikronährstoffe, Allergeninformationen und Medikament-Lebensmittel-Verträglichkeit bleiben unbekannt.'**
  String healthReportQuickNutritionLimitation(int count);

  /// No description provided for @trendLimitationQuickNutritionTotals.
  ///
  /// In de, this message translates to:
  /// **'Trendwerte enthalten {count} Einträge mit bekannten Nährwertsummen ohne lebensmittelbezogene Details. Kalorien- und Makronährstoffvollständigkeit entsprechend einordnen.'**
  String trendLimitationQuickNutritionTotals(int count);

  /// No description provided for @mealParsedCandidateDetails.
  ///
  /// In de, this message translates to:
  /// **'{grams} g · {confidence}% Erkennungssicherheit'**
  String mealParsedCandidateDetails(Object grams, int confidence);

  /// No description provided for @mealParsedPackageServingDefault.
  ///
  /// In de, this message translates to:
  /// **'Packungsportion vorausgefüllt: {label}. Ändere sie, wenn du eine andere Menge gegessen hast.'**
  String mealParsedPackageServingDefault(Object label);

  /// No description provided for @mealAmountGrams.
  ///
  /// In de, this message translates to:
  /// **'Menge (g)'**
  String get mealAmountGrams;

  /// No description provided for @mealAmountGramsHelper.
  ///
  /// In de, this message translates to:
  /// **'Nur Gramm eingeben. Für eine Menge in ml brauchst du eine geprüfte passende Grammmenge.'**
  String get mealAmountGramsHelper;

  /// No description provided for @mealAmountGramsConfirmationHelp.
  ///
  /// In de, this message translates to:
  /// **'Bestätige eine geprüfte Grammmenge. Eine Menge in ml wird nicht automatisch umgerechnet.'**
  String get mealAmountGramsConfirmationHelp;

  /// No description provided for @mealLastUsedAmountHint.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt verwendet: {amount} g. Du kannst die Menge ändern.'**
  String mealLastUsedAmountHint(Object amount);

  /// No description provided for @mealQuickChoiceLastAmount.
  ///
  /// In de, this message translates to:
  /// **'{food} · zuletzt: {amount} g'**
  String mealQuickChoiceLastAmount(Object food, Object amount);

  /// No description provided for @mealPersonalNamesAction.
  ///
  /// In de, this message translates to:
  /// **'Eigene Namen'**
  String get mealPersonalNamesAction;

  /// No description provided for @mealItemMoreActions.
  ///
  /// In de, this message translates to:
  /// **'Weitere Aktionen für {food}'**
  String mealItemMoreActions(Object food);

  /// No description provided for @mealPersonalNamesTitle.
  ///
  /// In de, this message translates to:
  /// **'Eigene Namen für {food}'**
  String mealPersonalNamesTitle(Object food);

  /// No description provided for @mealPersonalNamesCanonicalFood.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel: {food}'**
  String mealPersonalNamesCanonicalFood(Object food);

  /// No description provided for @mealPersonalNamesSource.
  ///
  /// In de, this message translates to:
  /// **'Quelle: {source}'**
  String mealPersonalNamesSource(Object source);

  /// No description provided for @mealPersonalNamesHelp.
  ///
  /// In de, this message translates to:
  /// **'Eigene Namen helfen nur, dieses Lebensmittel auf diesem Gerät zu finden. Sie ändern weder Produktname, Nährwerte, Quelle noch gespeicherte Mahlzeiten.'**
  String get mealPersonalNamesHelp;

  /// No description provided for @mealPersonalNamesInputLabel.
  ///
  /// In de, this message translates to:
  /// **'Eigenen Namen hinzufügen'**
  String get mealPersonalNamesInputLabel;

  /// No description provided for @mealPersonalNamesInputHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. Frühstückshafer'**
  String get mealPersonalNamesInputHint;

  /// No description provided for @mealPersonalNamesAdd.
  ///
  /// In de, this message translates to:
  /// **'Namen hinzufügen'**
  String get mealPersonalNamesAdd;

  /// No description provided for @mealPersonalNamesEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine eigenen Namen.'**
  String get mealPersonalNamesEmpty;

  /// No description provided for @mealPersonalNamesInvalid.
  ///
  /// In de, this message translates to:
  /// **'Gib einen sicheren eigenen Namen mit mindestens 2 suchbaren Zeichen sowie höchstens 120 Zeichen und 12 Wörtern ein.'**
  String get mealPersonalNamesInvalid;

  /// No description provided for @mealPersonalNamesLimitReached.
  ///
  /// In de, this message translates to:
  /// **'Du kannst höchstens {count} eigene Namen für dieses Lebensmittel speichern.'**
  String mealPersonalNamesLimitReached(int count);

  /// No description provided for @mealPersonalNamesRemoveTooltip.
  ///
  /// In de, this message translates to:
  /// **'Eigenen Namen {alias} entfernen'**
  String mealPersonalNamesRemoveTooltip(Object alias);

  /// No description provided for @mealPersonalNamesRetry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get mealPersonalNamesRetry;

  /// No description provided for @mealPersonalNamesLoadFailed.
  ///
  /// In de, this message translates to:
  /// **'Eigene Namen konnten nicht geladen werden.'**
  String get mealPersonalNamesLoadFailed;

  /// No description provided for @mealPersonalNamesSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Der eigene Name konnte nicht gespeichert werden. Prüfe das ausgewählte Lebensmittel und versuche es erneut.'**
  String get mealPersonalNamesSaveFailed;

  /// No description provided for @mealPersonalNamesDeleteFailed.
  ///
  /// In de, this message translates to:
  /// **'Der eigene Name konnte nicht entfernt werden. Bitte versuche es erneut.'**
  String get mealPersonalNamesDeleteFailed;

  /// No description provided for @mealFavoriteRemove.
  ///
  /// In de, this message translates to:
  /// **'Aus Favoriten entfernen'**
  String get mealFavoriteRemove;

  /// No description provided for @mealFavoriteAdd.
  ///
  /// In de, this message translates to:
  /// **'Zu Favoriten hinzufügen'**
  String get mealFavoriteAdd;

  /// No description provided for @mealRemoveFoodTooltip.
  ///
  /// In de, this message translates to:
  /// **'{food} entfernen'**
  String mealRemoveFoodTooltip(Object food);

  /// No description provided for @mealOfflineResultSource.
  ///
  /// In de, this message translates to:
  /// **'Auf diesem Gerät · {source}'**
  String mealOfflineResultSource(Object source);

  /// No description provided for @mealOfflineSearchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Treffer auf diesem Gerät sind gerade nicht verfügbar.'**
  String get mealOfflineSearchUnavailable;

  /// No description provided for @mealOnlineSearchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Online-Treffer können gerade nicht aktualisiert werden. Die Suche auf diesem Gerät funktioniert weiterhin.'**
  String get mealOnlineSearchUnavailable;

  /// No description provided for @mealOnlineSearchNotEnabled.
  ///
  /// In de, this message translates to:
  /// **'Online-Treffer wurden nicht aktiviert. Die Suche auf diesem Gerät funktioniert weiterhin.'**
  String get mealOnlineSearchNotEnabled;

  /// No description provided for @mealSearchEmpty.
  ///
  /// In de, this message translates to:
  /// **'Kein passendes Lebensmittel gefunden. Versuche einen kürzeren Namen oder scanne die Verpackung.'**
  String get mealSearchEmpty;

  /// No description provided for @mealUnsafeText.
  ///
  /// In de, this message translates to:
  /// **'Der Text enthält nicht sichtbare Steuerzeichen. Bitte formuliere die Mahlzeit neu.'**
  String get mealUnsafeText;

  /// No description provided for @mealParseNoMatch.
  ///
  /// In de, this message translates to:
  /// **'Nicht eindeutig erkannt. Bitte strukturiert auswählen.'**
  String get mealParseNoMatch;

  /// No description provided for @mealParseUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Lebensmittelsuche ist gerade nicht verfügbar. Bitte versuche es erneut oder wähle strukturiert aus.'**
  String get mealParseUnavailable;

  /// No description provided for @mealParseTooManyItems.
  ///
  /// In de, this message translates to:
  /// **'Du kannst höchstens {count} Lebensmittel gleichzeitig auflösen. Teile die Liste in kleinere Gruppen.'**
  String mealParseTooManyItems(int count);

  /// No description provided for @mealServingPreset.
  ///
  /// In de, this message translates to:
  /// **'Portion: {label}'**
  String mealServingPreset(Object label);

  /// No description provided for @mealStandardAmount.
  ///
  /// In de, this message translates to:
  /// **'{amount} g'**
  String mealStandardAmount(Object amount);

  /// No description provided for @mealSlotBreakfast.
  ///
  /// In de, this message translates to:
  /// **'Frühstück'**
  String get mealSlotBreakfast;

  /// No description provided for @mealSlotLunch.
  ///
  /// In de, this message translates to:
  /// **'Mittagessen'**
  String get mealSlotLunch;

  /// No description provided for @mealSlotDinner.
  ///
  /// In de, this message translates to:
  /// **'Abendessen'**
  String get mealSlotDinner;

  /// No description provided for @mealSlotSnacks.
  ///
  /// In de, this message translates to:
  /// **'Snacks'**
  String get mealSlotSnacks;

  /// No description provided for @mealSlotOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get mealSlotOther;

  /// No description provided for @openFoodFactsTextSearchSource.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts (Community-Daten)'**
  String get openFoodFactsTextSearchSource;

  /// No description provided for @openFoodFactsTextSearchRegionDisclosure.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts ist eine weltweite Community-Datenbank; Produktetiketten und Verfügbarkeit können je nach Land oder Region abweichen.'**
  String get openFoodFactsTextSearchRegionDisclosure;

  /// No description provided for @openFoodFactsTextSearchUncertaintyNote.
  ///
  /// In de, this message translates to:
  /// **'Community-Angaben können unvollständig oder veraltet sein. Prüfe vor dem Speichern die aktuelle Packungsangabe.'**
  String get openFoodFactsTextSearchUncertaintyNote;

  /// No description provided for @openFoodFactsTextSearchReviewedSource.
  ///
  /// In de, this message translates to:
  /// **'{source}; lokal geprüft'**
  String openFoodFactsTextSearchReviewedSource(Object source);

  /// No description provided for @openFoodFactsTextSearchReviewMissingNutrients.
  ///
  /// In de, this message translates to:
  /// **'Fehlende Nährwerte bleiben absichtlich leer. Übertrage sie von der aktuellen Packungsangabe und bestätige die Prüfung, bevor du lokal speicherst.'**
  String get openFoodFactsTextSearchReviewMissingNutrients;

  /// No description provided for @openFoodFactsTextSearchIdentityUnverified.
  ///
  /// In de, this message translates to:
  /// **'Die Produktidentität dieses Treffers konnte nicht bestätigt werden. Barcode, Packungsdetails und Sicherheitsmetadaten werden nicht gespeichert; bitte selbst mit der aktuellen Verpackung vergleichen.'**
  String get openFoodFactsTextSearchIdentityUnverified;

  /// No description provided for @manualFoodNameHelper.
  ///
  /// In de, this message translates to:
  /// **'Nutze den Namen auf der aktuellen Packung.'**
  String get manualFoodNameHelper;

  /// No description provided for @manualFoodValueRequired.
  ///
  /// In de, this message translates to:
  /// **'Etikettwert zwischen 0 und {maximum} erforderlich'**
  String manualFoodValueRequired(int maximum);

  /// No description provided for @manualFoodNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Produktname erforderlich.'**
  String get manualFoodNameRequired;

  /// No description provided for @manualFoodNameTooLong.
  ///
  /// In de, this message translates to:
  /// **'Der Produktname darf höchstens 200 Zeichen enthalten.'**
  String get manualFoodNameTooLong;

  /// No description provided for @manualFoodNameUnsafeText.
  ///
  /// In de, this message translates to:
  /// **'Produktname enthält nicht sichtbare Steuerzeichen'**
  String get manualFoodNameUnsafeText;

  /// No description provided for @manualFoodProductName.
  ///
  /// In de, this message translates to:
  /// **'Produktname'**
  String get manualFoodProductName;

  /// No description provided for @manualFoodBarcodeOptional.
  ///
  /// In de, this message translates to:
  /// **'Barcode (optional)'**
  String get manualFoodBarcodeOptional;

  /// No description provided for @manualFoodBarcodeValidation.
  ///
  /// In de, this message translates to:
  /// **'8–14 Ziffern erforderlich'**
  String get manualFoodBarcodeValidation;

  /// No description provided for @manualFoodEnergy.
  ///
  /// In de, this message translates to:
  /// **'Energie (kcal)'**
  String get manualFoodEnergy;

  /// No description provided for @manualFoodProtein.
  ///
  /// In de, this message translates to:
  /// **'Protein (g)'**
  String get manualFoodProtein;

  /// No description provided for @manualFoodCarbohydrates.
  ///
  /// In de, this message translates to:
  /// **'Kohlenhydrate (g)'**
  String get manualFoodCarbohydrates;

  /// No description provided for @manualFoodFat.
  ///
  /// In de, this message translates to:
  /// **'Fett (g)'**
  String get manualFoodFat;

  /// No description provided for @manualFoodFiber.
  ///
  /// In de, this message translates to:
  /// **'Ballaststoffe (g)'**
  String get manualFoodFiber;

  /// No description provided for @manualFoodValuePer100.
  ///
  /// In de, this message translates to:
  /// **'{label} pro 100 g/ml'**
  String manualFoodValuePer100(Object label);

  /// No description provided for @manualFoodMicronutrientsOptional.
  ///
  /// In de, this message translates to:
  /// **'Mikronährstoffe (optional)'**
  String get manualFoodMicronutrientsOptional;

  /// No description provided for @manualFoodMicronutrientsHelp.
  ///
  /// In de, this message translates to:
  /// **'Nur Werte eintragen, die auf dem Etikett stehen.'**
  String get manualFoodMicronutrientsHelp;

  /// No description provided for @manualFoodOptionalValueInvalid.
  ///
  /// In de, this message translates to:
  /// **'Etikettwert zwischen 0 und {maximum} eintragen oder leer lassen.'**
  String manualFoodOptionalValueInvalid(int maximum);

  /// No description provided for @manualFoodMicronutrientCalcium.
  ///
  /// In de, this message translates to:
  /// **'Calcium'**
  String get manualFoodMicronutrientCalcium;

  /// No description provided for @manualFoodMicronutrientMagnesium.
  ///
  /// In de, this message translates to:
  /// **'Magnesium'**
  String get manualFoodMicronutrientMagnesium;

  /// No description provided for @manualFoodMicronutrientIron.
  ///
  /// In de, this message translates to:
  /// **'Eisen'**
  String get manualFoodMicronutrientIron;

  /// No description provided for @manualFoodMicronutrientPotassium.
  ///
  /// In de, this message translates to:
  /// **'Kalium'**
  String get manualFoodMicronutrientPotassium;

  /// No description provided for @manualFoodMicronutrientZinc.
  ///
  /// In de, this message translates to:
  /// **'Zink'**
  String get manualFoodMicronutrientZinc;

  /// No description provided for @manualFoodMicronutrientSodium.
  ///
  /// In de, this message translates to:
  /// **'Natrium'**
  String get manualFoodMicronutrientSodium;

  /// No description provided for @manualFoodMicronutrientVitaminC.
  ///
  /// In de, this message translates to:
  /// **'Vitamin C'**
  String get manualFoodMicronutrientVitaminC;

  /// No description provided for @manualFoodMicronutrientVitaminD.
  ///
  /// In de, this message translates to:
  /// **'Vitamin D'**
  String get manualFoodMicronutrientVitaminD;

  /// No description provided for @manualFoodMicronutrientVitaminB12.
  ///
  /// In de, this message translates to:
  /// **'Vitamin B12'**
  String get manualFoodMicronutrientVitaminB12;

  /// No description provided for @manualFoodMicronutrientFolate.
  ///
  /// In de, this message translates to:
  /// **'Folat'**
  String get manualFoodMicronutrientFolate;

  /// No description provided for @manualFoodMicronutrientOmega3.
  ///
  /// In de, this message translates to:
  /// **'Omega-3-Fettsäuren'**
  String get manualFoodMicronutrientOmega3;

  /// No description provided for @manualFoodNutrientWithUnit.
  ///
  /// In de, this message translates to:
  /// **'{nutrient} ({unit})'**
  String manualFoodNutrientWithUnit(Object nutrient, Object unit);

  /// No description provided for @medicationDetailsOptional.
  ///
  /// In de, this message translates to:
  /// **'Plandetails (optional)'**
  String get medicationDetailsOptional;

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

  /// No description provided for @foodRequirementSelectionRequired.
  ///
  /// In de, this message translates to:
  /// **'Hinweis aus Beipackzettel oder bestehendem Plan auswählen.'**
  String get foodRequirementSelectionRequired;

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

  /// No description provided for @medicationTimeSelectionRequired.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte tägliche Uhrzeit wählen'**
  String get medicationTimeSelectionRequired;

  /// No description provided for @medicationDocumentedDailyTimes.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte tägliche Uhrzeiten'**
  String get medicationDocumentedDailyTimes;

  /// No description provided for @medicationDocumentedDailyTimesHelp.
  ///
  /// In de, this message translates to:
  /// **'Füge jede tägliche Uhrzeit hinzu, die du tatsächlich dokumentierst. Dadurch wird keine Uhrzeit empfohlen oder geändert.'**
  String get medicationDocumentedDailyTimesHelp;

  /// No description provided for @medicationAddDailyTime.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte tägliche Uhrzeit hinzufügen'**
  String get medicationAddDailyTime;

  /// No description provided for @medicationRemoveDailyTime.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte tägliche Uhrzeit entfernen'**
  String get medicationRemoveDailyTime;

  /// No description provided for @medicationDuplicateDailyTime.
  ///
  /// In de, this message translates to:
  /// **'Jede dokumentierte tägliche Uhrzeit muss unterschiedlich sein.'**
  String get medicationDuplicateDailyTime;

  /// No description provided for @medicationTooManyDailyTimes.
  ///
  /// In de, this message translates to:
  /// **'Zu viele dokumentierte tägliche Uhrzeiten.'**
  String get medicationTooManyDailyTimes;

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

  /// No description provided for @medicationSupplyTracking.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Packungsstand (optional)'**
  String get medicationSupplyTracking;

  /// No description provided for @medicationSupplyTrackingHelp.
  ///
  /// In de, this message translates to:
  /// **'Lass alle Felder leer, wenn kein lokaler Packungsstand dokumentiert ist. Ein geänderter Stand wird jetzt dokumentiert und beginnt eine neue Schätzung; nur später lokal als eingenommen markierte Einträge verringern sie. Wenn du eine lokale Nachbestell-Schwelle wählst, kann eine separat aktivierte allgemeine Geräteerinnerung nach Erreichen dieser Schwelle zur Prüfung des dokumentierten Stands auffordern. Sie sagt keine Nachbestellung voraus und empfiehlt keine Behandlungsänderung.'**
  String get medicationSupplyTrackingHelp;

  /// No description provided for @medicationSupplyPackQuantity.
  ///
  /// In de, this message translates to:
  /// **'Einheiten in dieser Packung'**
  String get medicationSupplyPackQuantity;

  /// No description provided for @medicationSupplyCountedQuantity.
  ///
  /// In de, this message translates to:
  /// **'Jetzt gezählte Einheiten'**
  String get medicationSupplyCountedQuantity;

  /// No description provided for @medicationSupplyUnitsPerTakenIntake.
  ///
  /// In de, this message translates to:
  /// **'Einheiten für einen dokumentierten Einnahme-Eintrag'**
  String get medicationSupplyUnitsPerTakenIntake;

  /// No description provided for @medicationSupplyReorderThresholdOptional.
  ///
  /// In de, this message translates to:
  /// **'Lokale Nachbestell-Schwelle (optional)'**
  String get medicationSupplyReorderThresholdOptional;

  /// No description provided for @medicationSupplyInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte Packungsgröße, aktuellen Stand und Einheiten pro dokumentiertem Einnahme-Eintrag eingeben. Die Werte müssen ganze Zahlen innerhalb der Packungsgröße sein.'**
  String get medicationSupplyInvalid;

  /// No description provided for @medicationSupplyNotSet.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Packungsstand nicht dokumentiert'**
  String get medicationSupplyNotSet;

  /// No description provided for @medicationSupplyNotSetDetail.
  ///
  /// In de, this message translates to:
  /// **'Capi kann den verbleibenden Bestand erst schätzen, wenn du einen lokalen Packungsstand dokumentierst.'**
  String get medicationSupplyNotSetDetail;

  /// No description provided for @medicationSupplyEstimatedRemaining.
  ///
  /// In de, this message translates to:
  /// **'Geschätzter lokaler Bestand: {quantity} Einheiten'**
  String medicationSupplyEstimatedRemaining(int quantity);

  /// No description provided for @medicationSupplyTakenSinceCount.
  ///
  /// In de, this message translates to:
  /// **'Basiert auf {count} späteren lokal als eingenommen markierten Einträgen'**
  String medicationSupplyTakenSinceCount(int count);

  /// No description provided for @medicationSupplyCompletePlanDays.
  ///
  /// In de, this message translates to:
  /// **'Entspricht {days} vollständigen dokumentierten Plan-Tagen'**
  String medicationSupplyCompletePlanDays(int days);

  /// No description provided for @medicationSupplyFewerThanOneCompletePlanDay.
  ///
  /// In de, this message translates to:
  /// **'Entspricht weniger als einem vollständigen dokumentierten Plan-Tag'**
  String get medicationSupplyFewerThanOneCompletePlanDay;

  /// No description provided for @medicationSupplyLocalThresholdReached.
  ///
  /// In de, this message translates to:
  /// **'Deine lokale Schwelle von {quantity} Einheiten ist erreicht.'**
  String medicationSupplyLocalThresholdReached(int quantity);

  /// No description provided for @medicationSupplyDepleted.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Schätzung liegt bei null Einheiten. Prüfe den tatsächlichen Stand, bevor du handelst.'**
  String get medicationSupplyDepleted;

  /// No description provided for @medicationSupplyReminderTitle.
  ///
  /// In de, this message translates to:
  /// **'Erinnerung bei niedrigem Packungsstand'**
  String get medicationSupplyReminderTitle;

  /// No description provided for @medicationSupplyReminderDetail.
  ///
  /// In de, this message translates to:
  /// **'Optional und nur lokal. Capi zeigt eine allgemeine Benachrichtigung nur einmal, wenn ein aktiver dokumentierter Packungsstand mit deiner gewählten lokalen Schwelle diese erreicht. Sie enthält keinen Medikamentennamen oder Mengenwert, sagt keine Nachbestellung voraus und empfiehlt keine Behandlungsänderung.'**
  String get medicationSupplyReminderDetail;

  /// No description provided for @medicationSupplyReminderUnavailableDetail.
  ///
  /// In de, this message translates to:
  /// **'Lege zuerst in einem aktiven Medikamentenplan eine lokale Nachbestell-Schwelle fest, bevor du diese Erinnerung aktivierst.'**
  String get medicationSupplyReminderUnavailableDetail;

  /// No description provided for @medicationSupplyReminderPermissionDenied.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen wurden nicht erlaubt. Die Erinnerung bei niedrigem Packungsstand bleibt aus.'**
  String get medicationSupplyReminderPermissionDenied;

  /// No description provided for @medicationSupplyReminderNotificationTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi-Erinnerung'**
  String get medicationSupplyReminderNotificationTitle;

  /// No description provided for @medicationSupplyReminderNotificationBody.
  ///
  /// In de, this message translates to:
  /// **'Eine private Dokumentation kann jetzt geprüft werden.'**
  String get medicationSupplyReminderNotificationBody;

  /// No description provided for @medicationDatedReminderHorizon.
  ///
  /// In de, this message translates to:
  /// **'Wenn lokale Benachrichtigungen verfügbar sind, hält dieser befristete Plan die nächsten {count} Erinnerungszeiten innerhalb der Gerätebegrenzungen vor. Beim Öffnen von Capi wird dieses Zeitfenster aktualisiert; dein gespeicherter Plan bleibt unverändert.'**
  String medicationDatedReminderHorizon(int count);

  /// No description provided for @medicationPlanDisclaimer.
  ///
  /// In de, this message translates to:
  /// **'Capi dokumentiert deinen hinterlegten Plan. Die App verordnet nichts und empfiehlt keine Dosisänderung oder Nachholung.'**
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

  /// No description provided for @medicationNameAndIngredientRequired.
  ///
  /// In de, this message translates to:
  /// **'Produktname und mindestens ein Wirkstoff sind erforderlich.'**
  String get medicationNameAndIngredientRequired;

  /// No description provided for @medicationScheduleAndFoodRequired.
  ///
  /// In de, this message translates to:
  /// **'Dokumentierte Uhrzeit und Hinweis zur Einnahme mit Nahrung vor dem Speichern bestätigen.'**
  String get medicationScheduleAndFoodRequired;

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

  /// No description provided for @medicationPlanHistoryLocked.
  ///
  /// In de, this message translates to:
  /// **'Dieser Plan enthält bereits dokumentierte Einnahmen. Zum Ändern den Plan beenden und archivieren und anschließend einen neuen Plan anlegen.'**
  String get medicationPlanHistoryLocked;

  /// No description provided for @medicationPlanArchivedReadOnly.
  ///
  /// In de, this message translates to:
  /// **'Archivierte Pläne sind schreibgeschützt. Lege zum Ändern einen überarbeiteten Plan an.'**
  String get medicationPlanArchivedReadOnly;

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

  /// No description provided for @observationRecordedAt.
  ///
  /// In de, this message translates to:
  /// **'Dokumentiert am: {dateTime}'**
  String observationRecordedAt(Object dateTime);

  /// No description provided for @observationRecordedAtHelp.
  ///
  /// In de, this message translates to:
  /// **'Einen Zeitpunkt innerhalb des dokumentierten Zeitraums dieses Plans wählen. Bei einem beendeten oder archivierten Plan muss er vor dem Ende oder Archivieren liegen.'**
  String get observationRecordedAtHelp;

  /// No description provided for @observationRecordedAtFutureError.
  ///
  /// In de, this message translates to:
  /// **'Der Zeitpunkt der Beobachtung darf nicht in der Zukunft liegen.'**
  String get observationRecordedAtFutureError;

  /// No description provided for @observationOutsidePlanWindow.
  ///
  /// In de, this message translates to:
  /// **'Einen Zeitpunkt innerhalb des dokumentierten Zeitraums und vor dem Ende oder Archivieren dieses Plans wählen.'**
  String get observationOutsidePlanWindow;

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

  /// No description provided for @observationBurdenLow.
  ///
  /// In de, this message translates to:
  /// **'Geringe Belastung'**
  String get observationBurdenLow;

  /// No description provided for @observationBurdenHigh.
  ///
  /// In de, this message translates to:
  /// **'Hohe Belastung'**
  String get observationBurdenHigh;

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
  /// **'HealthKit und Health Connect werden nur lesend und pro Datentyp freigegeben. Capi verspricht keine Echtzeit- oder Notfallüberwachung.'**
  String get healthDataReadOnly;

  /// No description provided for @whoopIndirectData.
  ///
  /// In de, this message translates to:
  /// **'WHOOP-Daten können hier erscheinen, wenn WHOOP sie an HealthKit oder Health Connect freigibt. Capi importiert unterstützte Aktivitäts-, Schlaf- und Vitaldaten; WHOOP Recovery und Strain bleiben in WHOOP. Eine direkte WHOOP-Anmeldung ist nicht eingebaut.'**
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

  /// No description provided for @healthLatestValue.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt: {value} {unit}'**
  String healthLatestValue(Object value, Object unit);

  /// No description provided for @healthTrend14Days.
  ///
  /// In de, this message translates to:
  /// **'Tagestrend über 14 Tage'**
  String get healthTrend14Days;

  /// No description provided for @healthTrendAverage.
  ///
  /// In de, this message translates to:
  /// **'Durchschnitt: {value} {unit}'**
  String healthTrendAverage(Object value, Object unit);

  /// No description provided for @healthTrendRange.
  ///
  /// In de, this message translates to:
  /// **'Spanne: {minimum}–{maximum} {unit}'**
  String healthTrendRange(Object minimum, Object maximum, Object unit);

  /// No description provided for @healthTrendAccessibility.
  ///
  /// In de, this message translates to:
  /// **'{metric}, 14-Tage-Trend. Tagesdurchschnitt {average} {unit}. Spanne {minimum} bis {maximum} {unit}.'**
  String healthTrendAccessibility(
    Object metric,
    Object average,
    Object unit,
    Object minimum,
    Object maximum,
  );

  /// No description provided for @healthOlderSamples.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 älterer Wert bleibt lokal gespeichert.} other{{count} ältere Werte bleiben lokal gespeichert.}}'**
  String healthOlderSamples(int count);

  /// No description provided for @healthDataDetails.
  ///
  /// In de, this message translates to:
  /// **'Daten-Details'**
  String get healthDataDetails;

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

  /// No description provided for @healthMetricRespiratoryRate.
  ///
  /// In de, this message translates to:
  /// **'Atemfrequenz'**
  String get healthMetricRespiratoryRate;

  /// No description provided for @healthMetricOxygenSaturation.
  ///
  /// In de, this message translates to:
  /// **'Blutsauerstoff'**
  String get healthMetricOxygenSaturation;

  /// No description provided for @healthUnitBreathsPerMinute.
  ///
  /// In de, this message translates to:
  /// **'Atemzüge/min'**
  String get healthUnitBreathsPerMinute;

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

  /// No description provided for @workoutEffortEasy.
  ///
  /// In de, this message translates to:
  /// **'Leicht'**
  String get workoutEffortEasy;

  /// No description provided for @workoutEffortMaximum.
  ///
  /// In de, this message translates to:
  /// **'Maximal'**
  String get workoutEffortMaximum;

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
  /// **'Für jeden Satz, den du festhalten möchtest, eine optionale Zeile hinzufügen.'**
  String get workoutSetsHelp;

  /// No description provided for @workoutAddSet.
  ///
  /// In de, this message translates to:
  /// **'Satz hinzufügen'**
  String get workoutAddSet;

  /// No description provided for @workoutSetExercise.
  ///
  /// In de, this message translates to:
  /// **'Übung'**
  String get workoutSetExercise;

  /// No description provided for @workoutSetRepetitions.
  ///
  /// In de, this message translates to:
  /// **'Wiederholungen'**
  String get workoutSetRepetitions;

  /// No description provided for @workoutSetWeightKg.
  ///
  /// In de, this message translates to:
  /// **'Gewicht (kg)'**
  String get workoutSetWeightKg;

  /// No description provided for @workoutRemoveSet.
  ///
  /// In de, this message translates to:
  /// **'Satz entfernen'**
  String get workoutRemoveSet;

  /// No description provided for @workoutNotesOptional.
  ///
  /// In de, this message translates to:
  /// **'Befinden, Beschwerden oder Notiz (optional)'**
  String get workoutNotesOptional;

  /// No description provided for @workoutSafetyNote.
  ///
  /// In de, this message translates to:
  /// **'Schmerzen oder Beschwerden haben Vorrang vor einem Self-Care-Impuls. Capi diagnostiziert keine Verletzung.'**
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
  /// **'Jeden Satz mit Übung, 1–1000 Wiederholungen und 0–2000 kg vollständig ausfüllen.'**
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
  /// **'Capi speichert den abgelesenen Wert und den Referenzbereich des konkreten Labors. Die App interpretiert keine Diagnose, überträgt keine Bereiche zwischen Laboren und empfiehlt keine Therapieänderung.'**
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

  /// No description provided for @trendLimitationMedicationScheduleChanged.
  ///
  /// In de, this message translates to:
  /// **'Die dokumentierten täglichen Uhrzeiten haben sich in diesem Bericht geändert; die Adhärenz kann deshalb nicht zuverlässig berechnet werden.'**
  String get trendLimitationMedicationScheduleChanged;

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
  /// **'Deine Self-Care-Übersicht'**
  String get todayQuestionTitle;

  /// No description provided for @todayQuestionSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erfasste Angaben und optionale Hinweise aus deinen lokalen Daten.'**
  String get todayQuestionSubtitle;

  /// No description provided for @todayMoreOptions.
  ///
  /// In de, this message translates to:
  /// **'Weitere Self-Care-Hinweise'**
  String get todayMoreOptions;

  /// No description provided for @todayBestNextAction.
  ///
  /// In de, this message translates to:
  /// **'Self-Care-Hinweis'**
  String get todayBestNextAction;

  /// No description provided for @todayAlternative.
  ///
  /// In de, this message translates to:
  /// **'Alternative'**
  String get todayAlternative;

  /// No description provided for @recommendationWhy.
  ///
  /// In de, this message translates to:
  /// **'Wie entstand dieser Hinweis?'**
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
  /// **'{minimum}–{maximum} kcal gespeicherter Bereich'**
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
  /// **'Für eine vollständigere Self-Care-Übersicht fehlen heute noch bestätigte Angaben.'**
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
  /// **'Erfasste {nutrients} ansehen'**
  String recommendationNutritionTitle(Object nutrients);

  /// No description provided for @recommendationNutritionExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die bisher bestätigten Mahlzeiten liegen heute vor allem bei {nutrients} unter deinem Zielbereich.'**
  String recommendationNutritionExplanation(Object nutrients);

  /// No description provided for @recommendationNutritionAction.
  ///
  /// In de, this message translates to:
  /// **'Wenn du noch etwas erfassen möchtest, nutze ein dir bereits bekanntes Lebensmittel und bestätige die Portion.'**
  String get recommendationNutritionAction;

  /// No description provided for @recommendationRecoveryTitle.
  ///
  /// In de, this message translates to:
  /// **'Schlaf vor der Aktivitätsplanung ansehen'**
  String get recommendationRecoveryTitle;

  /// No description provided for @recommendationRecoveryExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die erfasste Schlafdauer lag unter sechs Stunden. Ein einzelner Wert ist keine Diagnose.'**
  String get recommendationRecoveryExplanation;

  /// No description provided for @recommendationRecoveryAction.
  ///
  /// In de, this message translates to:
  /// **'Plane Aktivität nach deinem Befinden und deiner üblichen Routine; die App beurteilt keine Belastbarkeit.'**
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
  /// **'Vergleiche den Eintrag mit deinem Befinden und deiner üblichen Routine; die App beurteilt keine Trainingsbereitschaft.'**
  String get recommendationTrainingAction;

  /// No description provided for @recommendationActivityTitle.
  ///
  /// In de, this message translates to:
  /// **'Heute erfasste Aktivität ansehen'**
  String get recommendationActivityTitle;

  /// No description provided for @recommendationActivityExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die bisher importierte Tagesaktivität ist niedrig.'**
  String get recommendationActivityExplanation;

  /// No description provided for @recommendationActivityAction.
  ///
  /// In de, this message translates to:
  /// **'Wenn du dich bewegen möchtest, wähle eine Aktivität und Dauer, die dir bereits vertraut sind.'**
  String get recommendationActivityAction;

  /// No description provided for @recommendationWorkoutTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein aktuelles Workout erfasst'**
  String get recommendationWorkoutTitle;

  /// No description provided for @recommendationWorkoutExplanation.
  ///
  /// In de, this message translates to:
  /// **'In den bestätigten Daten liegt seit mindestens drei Tagen keine Trainingseinheit vor.'**
  String get recommendationWorkoutExplanation;

  /// No description provided for @recommendationWorkoutAction.
  ///
  /// In de, this message translates to:
  /// **'Entscheide anhand deiner eigenen Routine und deines Befindens, ob du eine Aktivität erfassen möchtest.'**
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

  /// No description provided for @mealEntryUnsupportedEatingProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Ernährungsprofil kann nicht geprüft werden'**
  String get mealEntryUnsupportedEatingProfileTitle;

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

  /// No description provided for @mealEntryUnsupportedEatingProfileDetail.
  ///
  /// In de, this message translates to:
  /// **'Capi kann dieses gespeicherte Ernährungsprofil mit den aktuellen lokalen Produktdaten nicht prüfen. Das Ergebnis bleibt unklar und bestätigt nicht, dass das Lebensmittel zum Profil passt.'**
  String get mealEntryUnsupportedEatingProfileDetail;

  /// No description provided for @mealEntryProfileNotConfiguredDetail.
  ///
  /// In de, this message translates to:
  /// **'Für dein Profil sind keine passenden Allergie- oder Sicherheitsangaben hinterlegt. Ein individueller Abgleich ist nicht möglich.'**
  String get mealEntryProfileNotConfiguredDetail;

  /// No description provided for @mealEntryUnsupportedEatingProfileAcknowledgementTitle.
  ///
  /// In de, this message translates to:
  /// **'Ich verstehe, dass dieses Ernährungsprofil nicht geprüft wird'**
  String get mealEntryUnsupportedEatingProfileAcknowledgementTitle;

  /// No description provided for @mealEntryUnsupportedEatingProfileAcknowledgementSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Ich möchte den Eintrag nur lokal dokumentieren, ohne Eignungs- oder Sicherheitsentscheidung.'**
  String get mealEntryUnsupportedEatingProfileAcknowledgementSubtitle;

  /// No description provided for @foodSafetyUnsupportedEatingProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Ernährungsprofil kann nicht geprüft werden'**
  String get foodSafetyUnsupportedEatingProfileTitle;

  /// No description provided for @foodSafetyUnsupportedEatingProfileDetail.
  ///
  /// In de, this message translates to:
  /// **'Capi kann das gespeicherte Ernährungsprofil mit den aktuellen lokalen Produkt- oder Etikettdaten nicht prüfen. Das Ergebnis bleibt unklar und bestätigt keine Eignung.'**
  String get foodSafetyUnsupportedEatingProfileDetail;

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

  /// No description provided for @mealEntryEditScopeDescription.
  ///
  /// In de, this message translates to:
  /// **'Diese Bestätigung gilt für die bearbeitete Mahlzeit und die aktuellen lokalen Lebensmittel- und Profildaten.'**
  String get mealEntryEditScopeDescription;

  /// No description provided for @reportShareSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Teilbare Self-Care-Übersicht'**
  String get reportShareSectionTitle;

  /// No description provided for @textReportShareTitle.
  ///
  /// In de, this message translates to:
  /// **'Self-Care-Übersicht teilen'**
  String get textReportShareTitle;

  /// No description provided for @textReportShareSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Erzeugt lokal eine unverschlüsselte Textdatei mit Wochenwerten, Einnahmeplänen, Beobachtungen, Workouts und Laborwerten.'**
  String get textReportShareSubtitle;

  /// No description provided for @pdfReportShareTitle.
  ///
  /// In de, this message translates to:
  /// **'Self-Care-Übersicht als PDF teilen'**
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
  /// **'Wähle einen Zeitraum für Mahlzeiten, bekannte Nährwertsummen, Gewicht, Körpermessungen, Zykluseinträge und Laborwerte. Bekannte Nährwertsummen werden separat in capi_quick_nutrition.csv exportiert. Die Dateien sind unverschlüsselt.'**
  String get csvExportSubtitle;

  /// No description provided for @reportDateRangeHelp.
  ///
  /// In de, this message translates to:
  /// **'Zeitraum der Übersicht auswählen'**
  String get reportDateRangeHelp;

  /// No description provided for @textReportConfirmationTitle.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselte Self-Care-Übersicht erstellen?'**
  String get textReportConfirmationTitle;

  /// No description provided for @pdfReportConfirmationTitle.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselte Self-Care-Übersicht als PDF erstellen?'**
  String get pdfReportConfirmationTitle;

  /// No description provided for @textReportShareConsent.
  ///
  /// In de, this message translates to:
  /// **'Die Datei enthält sensible Gesundheitsdaten des gewählten Zeitraums im Klartext. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.'**
  String get textReportShareConsent;

  /// No description provided for @pdfReportShareConsent.
  ///
  /// In de, this message translates to:
  /// **'Die PDF enthält sensible Gesundheitsdaten des gewählten Zeitraums und ist nicht verschlüsselt. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.'**
  String get pdfReportShareConsent;

  /// No description provided for @reportGenerateAction.
  ///
  /// In de, this message translates to:
  /// **'Übersicht erstellen'**
  String get reportGenerateAction;

  /// No description provided for @pdfReportShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi Self-Care-Übersicht (PDF)'**
  String get pdfReportShareFileTitle;

  /// No description provided for @textReportShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi Self-Care-Übersicht'**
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
  /// **'Die Dateien enthalten sensible Gesundheitsdaten im Klartext. Die Ausgangsdateien werden nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.'**
  String get csvShareConsent;

  /// No description provided for @csvGenerateAction.
  ///
  /// In de, this message translates to:
  /// **'Dateien erzeugen'**
  String get csvGenerateAction;

  /// No description provided for @csvShareFileTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi CSV-Export'**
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
  /// **'Verschlüsseltes Capi-Backup'**
  String get backupShareFileTitle;

  /// No description provided for @backupFilePickerLabel.
  ///
  /// In de, this message translates to:
  /// **'Capi-Backup'**
  String get backupFilePickerLabel;

  /// No description provided for @backupImportTitle.
  ///
  /// In de, this message translates to:
  /// **'Backup importieren'**
  String get backupImportTitle;

  /// No description provided for @backupImportSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Nach erfolgreicher Entschlüsselung und Prüfung ersetzt dieses Backup die aktuellen Capi-Daten auf diesem Gerät.'**
  String get backupImportSubtitle;

  /// No description provided for @backupImportConfirmationTitle.
  ///
  /// In de, this message translates to:
  /// **'Lokale Daten durch dieses Backup ersetzen?'**
  String get backupImportConfirmationTitle;

  /// No description provided for @backupImportConfirmationBody.
  ///
  /// In de, this message translates to:
  /// **'Nach erfolgreicher Entschlüsselung und Prüfung ersetzt dies die aktuellen Capi-Daten auf diesem Gerät. Abbrechen lässt deine aktuellen Daten unverändert.'**
  String get backupImportConfirmationBody;

  /// No description provided for @backupImportConfirmAction.
  ///
  /// In de, this message translates to:
  /// **'Ersetzen und importieren'**
  String get backupImportConfirmAction;

  /// No description provided for @backupImportSuccess.
  ///
  /// In de, this message translates to:
  /// **'Backup erfolgreich importiert.'**
  String get backupImportSuccess;

  /// No description provided for @pdfReportDocumentTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi Self-Care-Übersicht'**
  String get pdfReportDocumentTitle;

  /// No description provided for @pdfReportDocumentSubject.
  ///
  /// In de, this message translates to:
  /// **'Lokal erzeugte, unverschlüsselte Self-Care-Übersicht'**
  String get pdfReportDocumentSubject;

  /// No description provided for @pdfReportUnencryptedFileNotice.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselte Datei: Nur bewusst teilen. Empfänger und Ziel-App wählst du.'**
  String get pdfReportUnencryptedFileNotice;

  /// No description provided for @sharePrivacyNotice.
  ///
  /// In de, this message translates to:
  /// **'Geteilte Self-Care-Übersichten sind unverschlüsselte Dateien und können sensible Gesundheitsdaten enthalten. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Verschlüsselte Backups verbleiben am selbst gewählten Speicherort. Bereits exportierte, geteilte oder an externe Anbieter gesendete Kopien werden durch das lokale Löschen nicht entfernt.'**
  String get sharePrivacyNotice;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz im Überblick'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacyLocalStorage.
  ///
  /// In de, this message translates to:
  /// **'Capi hat kein Konto, kein Capi-Backend, keine Werbung und keine automatische Telemetrie. Gesundheitsdaten werden verschlüsselt auf diesem Gerät gespeichert. System-Backups der App-Daten sind deaktiviert.'**
  String get settingsPrivacyLocalStorage;

  /// No description provided for @settingsPrivacyOptionalTransfers.
  ///
  /// In de, this message translates to:
  /// **'Nur separat aktivierte Funktionen senden Daten: Open Food Facts erhält bei einer gestarteten Barcode-Abfrage den GTIN-Barcode; bei der separat erlaubten Textsuche den kurzen Produktnamen, wenn die lokale Mahlzeitensuche keinen Treffer findet. RxNorm erhält bei einer separat erlaubten Identitätssuche den vollständigen Text aus seinem separaten Suchfeld (zum Beispiel einen Produkt-, Handels- oder Wirkstoffnamen). Gib keine Gesundheits- oder persönlichen Notizen in dieses Feld ein. Die NIH Dietary Supplement Label Database erhält bei einer separat erlaubten Supplement-Suche nur den eingegebenen Produkt- oder Ergänzungsbegriff. Jede dieser Abfragen überträgt zusätzlich technisch notwendige Netzwerkmetadaten. RxNorm- und NIH-Abfragen starten erst nach der jeweiligen bewussten Aktion. Suchergebnisse werden nicht zwischengespeichert und sind nur manuell zu prüfende, nicht-klinische Vorschläge. Capi protokolliert lokal nur Anbieter, Aktion, Trefferanzahl und Zeitpunkt — niemals Suchbegriff oder Trefferinhalt; diese Aktivität wird nicht in Capi-Backups aufgenommen. Ein selbst konfigurierter Vision-Endpunkt erhält erst nach Vorschau und Bestätigung das ausgewählte Lebensmittelbild, begrenzten OCR-Text und die Modellangabe. Loopback- und private Netzwerkadressen erhalten keinen gespeicherten API-Schlüssel; HTTP zu einem Modell auf einem anderen Gerät ist nicht verschlüsselt. Ein externer HTTPS-Endpunkt erhält zusätzlich seinen API-Schlüssel im Autorisierungs-Header. Der Schlüssel wird sicher auf diesem Gerät gespeichert und nicht in Capi-Backups aufgenommen. Capi fügt keine Profil-, Medikamenten-, Labor- oder Wearable-Daten hinzu. Der konfigurierte Modellserver oder unabhängige Anbieter bestimmt Aufbewahrung, Training, Übermittlung und Sicherheit.'**
  String get settingsPrivacyOptionalTransfers;

  /// No description provided for @settingsOpenFoodFactsTextSearchTitle.
  ///
  /// In de, this message translates to:
  /// **'Open Food Facts: Textsuche erlauben'**
  String get settingsOpenFoodFactsTextSearchTitle;

  /// No description provided for @settingsOpenFoodFactsTextSearchSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wenn die lokale Mahlzeitensuche keinen Treffer findet, werden der kurze Produktname und technisch notwendige Netzwerkmetadaten automatisch an Open Food Facts übertragen. Capi fügt keine Profil- oder Tagebuchdaten hinzu. Treffer bleiben ungespeichert und müssen vor lokaler Übernahme geprüft werden; keine Ernährungs- oder Sicherheitsbewertung.'**
  String get settingsOpenFoodFactsTextSearchSubtitle;

  /// No description provided for @settingsRxNormLookupTitle.
  ///
  /// In de, this message translates to:
  /// **'RxNorm: Produkt- und Wirkstoffsuche erlauben'**
  String get settingsRxNormLookupTitle;

  /// No description provided for @settingsRxNormLookupSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Bei jeder selbst gestarteten Suche werden der vollständige Text aus dem separaten RxNorm-Suchfeld und technisch notwendige Netzwerkmetadaten an die US-NLM übertragen. Gib keine Gesundheits- oder persönlichen Notizen in dieses Feld ein. Capi fügt keine Profil-, Plan- oder Gesundheitsdaten hinzu. Treffer sind nur Identitätsvorschläge, keine Dosis-, Einnahmezeit- oder Sicherheitsbewertung und bleiben ungespeichert.'**
  String get settingsRxNormLookupSubtitle;

  /// No description provided for @settingsDsldSupplementLookupTitle.
  ///
  /// In de, this message translates to:
  /// **'NIH DSLD: Supplement-Etiketten suchen'**
  String get settingsDsldSupplementLookupTitle;

  /// No description provided for @settingsDsldSupplementLookupSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Bei jeder selbst gestarteten Suche wird nur der eingegebene Produkt- oder Ergänzungsbegriff plus technisch notwendige Netzwerkmetadaten an die NIH-Datenbank für US-Etiketten übertragen. Keine Profil-, Plan- oder Gesundheitsdaten. Etikettangaben sind nur manuell zu prüfende US-Quellen, keine aktuelle Produkt-, Qualitäts-, Dosierungs- oder Sicherheitsbestätigung; Treffer bleiben ungespeichert.'**
  String get settingsDsldSupplementLookupSubtitle;

  /// No description provided for @settingsPrivacyBuildNotice.
  ///
  /// In de, this message translates to:
  /// **'Offizielle oder veränderte Builds müssen eine eigene, erreichbare Datenschutzerklärung und verantwortliche Kontaktstelle bereitstellen.'**
  String get settingsPrivacyBuildNotice;

  /// No description provided for @healthReportRangeTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi - lokal erzeugte Self-Care-Übersicht'**
  String get healthReportRangeTitle;

  /// No description provided for @healthReportWeeklyTitle.
  ///
  /// In de, this message translates to:
  /// **'Capi - lokal erzeugte wöchentliche Self-Care-Übersicht'**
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
  /// **'Nur zur persönlichen Self-Care-Organisation. Diese Übersicht bietet keine Gesundheitsversorgung oder medizinische Beratung und enthält keine Diagnose oder Therapieempfehlung. Sie darf nicht für medizinische Entscheidungen oder Änderungen daran genutzt werden.'**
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

  /// No description provided for @healthReportRangeCycleHeading.
  ///
  /// In de, this message translates to:
  /// **'ZYKLUSEINTRÄGE IM ZEITRAUM'**
  String get healthReportRangeCycleHeading;

  /// No description provided for @healthReportCycleEntry.
  ///
  /// In de, this message translates to:
  /// **'- {date}; Blutung: {flow}; Symptome: {symptoms}; Symptomintensität: {intensity}; Notizen: {notes}'**
  String healthReportCycleEntry(
    Object date,
    Object flow,
    Object symptoms,
    Object intensity,
    Object notes,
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

  /// No description provided for @shoppingGuardScannerTitle.
  ///
  /// In de, this message translates to:
  /// **'Barcode scannen'**
  String get shoppingGuardScannerTitle;

  /// No description provided for @shoppingGuardHistoryTooltip.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Prüfverlauf'**
  String get shoppingGuardHistoryTooltip;

  /// No description provided for @shoppingGuardScannerPrivacyNotice.
  ///
  /// In de, this message translates to:
  /// **'Nur der Barcode wird bei aktivierter Online-Abfrage an Open Food Facts gesendet.'**
  String get shoppingGuardScannerPrivacyNotice;

  /// No description provided for @shoppingGuardEnterLabel.
  ///
  /// In de, this message translates to:
  /// **'Etikett manuell eingeben'**
  String get shoppingGuardEnterLabel;

  /// No description provided for @shoppingGuardCaptureLabel.
  ///
  /// In de, this message translates to:
  /// **'Zutatenetikett lokal erfassen'**
  String get shoppingGuardCaptureLabel;

  /// No description provided for @shoppingGuardCrossCheckCapture.
  ///
  /// In de, this message translates to:
  /// **'Produkt und Etikett abgleichen'**
  String get shoppingGuardCrossCheckCapture;

  /// No description provided for @shoppingGuardLabelCaptureTitle.
  ///
  /// In de, this message translates to:
  /// **'Zutatenetikett erfassen'**
  String get shoppingGuardLabelCaptureTitle;

  /// No description provided for @shoppingGuardLabelCapturePrivacyNotice.
  ///
  /// In de, this message translates to:
  /// **'Fotografiere eine oder mehrere Ansichten der Zutatenliste. Die Texterkennung bleibt auf diesem Gerät. Die Prüfung kann auf ein relevantes Allergen hinweisen, aber kein Produkt als sicher bestätigen.'**
  String get shoppingGuardLabelCapturePrivacyNotice;

  /// No description provided for @shoppingGuardLabelCaptureBarcodeNotice.
  ///
  /// In de, this message translates to:
  /// **'Diese lokale Etikettprüfung wird beim ausdrücklichen Speichern mit dem gescannten Barcode verknüpft.'**
  String get shoppingGuardLabelCaptureBarcodeNotice;

  /// No description provided for @shoppingGuardCrossCheckCaptureNotice.
  ///
  /// In de, this message translates to:
  /// **'Beim Speichern werden gescanntes Produkt und erfasstes Etikett als eine lokale Gegenprüfung gespeichert. Bei Abweichung bleibt das Ergebnis unklar.'**
  String get shoppingGuardCrossCheckCaptureNotice;

  /// No description provided for @shoppingGuardSamePackageAttestationTitle.
  ///
  /// In de, this message translates to:
  /// **'Ich bestätige: Diese Zutaten stammen von derselben physischen Packung'**
  String get shoppingGuardSamePackageAttestationTitle;

  /// No description provided for @shoppingGuardSamePackageAttestationDetail.
  ///
  /// In de, this message translates to:
  /// **'Ich habe den Barcode dieser Packung gescannt und ihre Zutatenliste erfasst. Das ist deine Bestätigung, keine automatische Prüfung der physischen Packungsidentität; ohne sie bleibt das Produkt- und Etikettergebnis unklar.'**
  String get shoppingGuardSamePackageAttestationDetail;

  /// No description provided for @shoppingGuardSamePackageNotConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Bestätige, dass die erfasste Zutatenliste von derselben physischen Packung wie der gescannte Barcode stammt, bevor ein Entwarnungsergebnis gespeichert werden kann.'**
  String get shoppingGuardSamePackageNotConfirmed;

  /// No description provided for @shoppingGuardNonPortableCaptureAttestation.
  ///
  /// In de, this message translates to:
  /// **'Diese historische Packungsbestätigung kann nicht als aktueller Live-Nachweis wiederverwendet werden. Prüfe Produkt und Etikett erneut, bevor du dich auf eine Entwarnung verlässt.'**
  String get shoppingGuardNonPortableCaptureAttestation;

  /// No description provided for @shoppingGuardCrossCheckPreviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Produkt- und Etikettvorschau'**
  String get shoppingGuardCrossCheckPreviewTitle;

  /// No description provided for @shoppingGuardCrossCheckPreviewDetail.
  ///
  /// In de, this message translates to:
  /// **'Produktdaten und Zutatenetikett werden getrennt angezeigt. Das Ergebnis wird beim Speichern abschließend geprüft.'**
  String get shoppingGuardCrossCheckPreviewDetail;

  /// No description provided for @shoppingGuardCrossCheckDisagreementTitle.
  ///
  /// In de, this message translates to:
  /// **'Quellen widersprechen sich – Ergebnis bleibt unklar'**
  String get shoppingGuardCrossCheckDisagreementTitle;

  /// No description provided for @shoppingGuardCrossCheckDisagreementDetail.
  ///
  /// In de, this message translates to:
  /// **'Produktdaten und Etikett stimmen nicht überein. Die kombinierte Prüfung bleibt unklar; prüfe die Packung.'**
  String get shoppingGuardCrossCheckDisagreementDetail;

  /// No description provided for @shoppingGuardCrossCheckSourceSummary.
  ///
  /// In de, this message translates to:
  /// **'{source}: {verdict}'**
  String shoppingGuardCrossCheckSourceSummary(Object source, Object verdict);

  /// No description provided for @shoppingGuardCrossCheckProductSource.
  ///
  /// In de, this message translates to:
  /// **'Produktdaten'**
  String get shoppingGuardCrossCheckProductSource;

  /// No description provided for @shoppingGuardCrossCheckProductTerms.
  ///
  /// In de, this message translates to:
  /// **'Hinweise aus Produktdaten: {terms}'**
  String shoppingGuardCrossCheckProductTerms(Object terms);

  /// No description provided for @shoppingGuardCrossCheckLabelSource.
  ///
  /// In de, this message translates to:
  /// **'Zutatenetikett'**
  String get shoppingGuardCrossCheckLabelSource;

  /// No description provided for @shoppingGuardCrossCheckLabelTerms.
  ///
  /// In de, this message translates to:
  /// **'Hinweise aus Etikett: {terms}'**
  String shoppingGuardCrossCheckLabelTerms(Object terms);

  /// No description provided for @shoppingGuardCrossCheckLabelUncertainty.
  ///
  /// In de, this message translates to:
  /// **'Etikettunsicherheit: {reasons}'**
  String shoppingGuardCrossCheckLabelUncertainty(Object reasons);

  /// No description provided for @shoppingGuardSavingCheck.
  ///
  /// In de, this message translates to:
  /// **'Prüfung wird gespeichert …'**
  String get shoppingGuardSavingCheck;

  /// No description provided for @shoppingGuardSaveUnclear.
  ///
  /// In de, this message translates to:
  /// **'Ohne Etikett als unklar speichern'**
  String get shoppingGuardSaveUnclear;

  /// No description provided for @shoppingGuardSearchingProduct.
  ///
  /// In de, this message translates to:
  /// **'Zuerst wird der lokale Katalog geprüft. Bei keinem Treffer kann der Barcode bei aktivierter Online-Abfrage an Open Food Facts gesendet werden …'**
  String get shoppingGuardSearchingProduct;

  /// No description provided for @shoppingGuardProductFound.
  ///
  /// In de, this message translates to:
  /// **'Produkt gefunden. Sicherheitsangaben vor dem Übernehmen prüfen.'**
  String get shoppingGuardProductFound;

  /// No description provided for @shoppingGuardProductNotFound.
  ///
  /// In de, this message translates to:
  /// **'Kein Treffer. Du kannst das Herstelleretikett jetzt lokal übertragen.'**
  String get shoppingGuardProductNotFound;

  /// No description provided for @shoppingGuardLookupFailed.
  ///
  /// In de, this message translates to:
  /// **'Abfrage fehlgeschlagen. Bitte Verbindung prüfen oder das Etikett manuell erfassen.'**
  String get shoppingGuardLookupFailed;

  /// No description provided for @shoppingGuardCheckSaved.
  ///
  /// In de, this message translates to:
  /// **'Prüfung lokal gespeichert. Es wurde kein Tagebucheintrag angelegt.'**
  String get shoppingGuardCheckSaved;

  /// No description provided for @shoppingGuardCheckSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Prüfung konnte nicht gespeichert werden.'**
  String get shoppingGuardCheckSaveFailed;

  /// No description provided for @shoppingGuardUnclearCheckSaved.
  ///
  /// In de, this message translates to:
  /// **'Unklare Prüfung lokal gespeichert. Bitte das Etikett weiterhin prüfen.'**
  String get shoppingGuardUnclearCheckSaved;

  /// No description provided for @shoppingGuardConflictTitle.
  ///
  /// In de, this message translates to:
  /// **'Passt nicht zu deinem Profil'**
  String get shoppingGuardConflictTitle;

  /// No description provided for @shoppingGuardConflictTraceDetail.
  ///
  /// In de, this message translates to:
  /// **'Ein profilrelevanter Spurenhinweis wurde in den Produktdaten gefunden.'**
  String get shoppingGuardConflictTraceDetail;

  /// No description provided for @shoppingGuardConflictDetail.
  ///
  /// In de, this message translates to:
  /// **'Ein profilrelevantes Allergen wurde in den Produktdaten gefunden.'**
  String get shoppingGuardConflictDetail;

  /// No description provided for @shoppingGuardNoListedAllergensTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine passenden Allergene in den Produktdaten'**
  String get shoppingGuardNoListedAllergensTitle;

  /// No description provided for @shoppingGuardNoListedAllergensDetail.
  ///
  /// In de, this message translates to:
  /// **'Das ist eine Aussage über die gelisteten Daten, keine Sicherheitsgarantie. Bei Unsicherheit Etikett prüfen.'**
  String get shoppingGuardNoListedAllergensDetail;

  /// No description provided for @shoppingGuardUnclearTitle.
  ///
  /// In de, this message translates to:
  /// **'Allergenangaben unvollständig'**
  String get shoppingGuardUnclearTitle;

  /// No description provided for @shoppingGuardUnclearDetail.
  ///
  /// In de, this message translates to:
  /// **'Für dein Profil fehlen verwertbare Allergen- oder Spurenangaben. Herstelleretikett prüfen.'**
  String get shoppingGuardUnclearDetail;

  /// No description provided for @shoppingGuardProfileNotConfiguredTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein Einkaufsprofil eingerichtet'**
  String get shoppingGuardProfileNotConfiguredTitle;

  /// No description provided for @shoppingGuardProfileNotConfiguredDetail.
  ///
  /// In de, this message translates to:
  /// **'Lege Allergien, Unverträglichkeiten oder ein glutenfreies Ernährungsprofil an, um einen persönlichen Hinweis zu erhalten.'**
  String get shoppingGuardProfileNotConfiguredDetail;

  /// No description provided for @shoppingGuardServingSize.
  ///
  /// In de, this message translates to:
  /// **'Portion: {servingSize}'**
  String shoppingGuardServingSize(Object servingSize);

  /// No description provided for @shoppingGuardNutriScore.
  ///
  /// In de, this message translates to:
  /// **'Nutri-Score: {grade}'**
  String shoppingGuardNutriScore(Object grade);

  /// No description provided for @shoppingGuardRecordNotice.
  ///
  /// In de, this message translates to:
  /// **'Der Verlauf speichert diese angezeigte Prüfung nur nach deinem Tippen. Er legt keinen Tagebucheintrag an.'**
  String get shoppingGuardRecordNotice;

  /// No description provided for @shoppingGuardSaveCheck.
  ///
  /// In de, this message translates to:
  /// **'Prüfung lokal speichern'**
  String get shoppingGuardSaveCheck;

  /// No description provided for @shoppingGuardUseProduct.
  ///
  /// In de, this message translates to:
  /// **'Produkt übernehmen'**
  String get shoppingGuardUseProduct;

  /// No description provided for @shoppingGuardHistoryTitle.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Prüfverlauf'**
  String get shoppingGuardHistoryTitle;

  /// No description provided for @shoppingGuardHistoryReload.
  ///
  /// In de, this message translates to:
  /// **'Erneut laden'**
  String get shoppingGuardHistoryReload;

  /// No description provided for @shoppingGuardHistoryClearTooltip.
  ///
  /// In de, this message translates to:
  /// **'Prüfverlauf leeren'**
  String get shoppingGuardHistoryClearTooltip;

  /// No description provided for @shoppingGuardHistoryNotice.
  ///
  /// In de, this message translates to:
  /// **'Der Verlauf ist eine Momentaufnahme der damals angezeigten Prüfung. Bei geändertem Profil, neuer Rezeptur oder Unsicherheit bitte erneut prüfen. Einträge erscheinen nur in einem von dir erstellten verschlüsselten Backup; gerätelokale Produkt- und Live-Etikett-Entwarnungen werden nach der Wiederherstellung als unklar gespeichert und müssen neu geprüft werden.'**
  String get shoppingGuardHistoryNotice;

  /// No description provided for @shoppingGuardHistoryClearTitle.
  ///
  /// In de, this message translates to:
  /// **'Prüfverlauf leeren?'**
  String get shoppingGuardHistoryClearTitle;

  /// No description provided for @shoppingGuardHistoryClearDetail.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 gespeicherte Prüfung wird von diesem Gerät entfernt.} other{{count} gespeicherte Prüfungen werden von diesem Gerät entfernt.}} Tagebuch und Lebensmittel bleiben unverändert.'**
  String shoppingGuardHistoryClearDetail(int count);

  /// No description provided for @shoppingGuardKeepHistory.
  ///
  /// In de, this message translates to:
  /// **'Behalten'**
  String get shoppingGuardKeepHistory;

  /// No description provided for @shoppingGuardHistoryClear.
  ///
  /// In de, this message translates to:
  /// **'Verlauf leeren'**
  String get shoppingGuardHistoryClear;

  /// No description provided for @shoppingGuardHistoryDeleted.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Prüfung wurde entfernt.} other{{count} Prüfungen wurden entfernt.}}'**
  String shoppingGuardHistoryDeleted(int count);

  /// No description provided for @shoppingGuardHistoryClearFailed.
  ///
  /// In de, this message translates to:
  /// **'Prüfverlauf konnte nicht geleert werden.'**
  String get shoppingGuardHistoryClearFailed;

  /// No description provided for @shoppingGuardHistoryEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Prüfungen gespeichert'**
  String get shoppingGuardHistoryEmptyTitle;

  /// No description provided for @shoppingGuardHistoryEmptyDetail.
  ///
  /// In de, this message translates to:
  /// **'Eine Prüfung wird nur gespeichert, wenn du im Scanner auf „Prüfung lokal speichern“ tippst. Sie erstellt keinen Tagebucheintrag und bleibt auf diesem Gerät, bis du sie löschst.'**
  String get shoppingGuardHistoryEmptyDetail;

  /// No description provided for @shoppingGuardStoredLabel.
  ///
  /// In de, this message translates to:
  /// **'Gespeichertes Etikett'**
  String get shoppingGuardStoredLabel;

  /// No description provided for @shoppingGuardBarcodeTitle.
  ///
  /// In de, this message translates to:
  /// **'Barcode {barcode}'**
  String shoppingGuardBarcodeTitle(Object barcode);

  /// No description provided for @shoppingGuardHistoryDeleteTooltip.
  ///
  /// In de, this message translates to:
  /// **'Prüfung löschen'**
  String get shoppingGuardHistoryDeleteTooltip;

  /// No description provided for @shoppingGuardHistorySummary.
  ///
  /// In de, this message translates to:
  /// **'{verdict} · {basis} · {timestamp}'**
  String shoppingGuardHistorySummary(
    Object verdict,
    Object basis,
    Object timestamp,
  );

  /// No description provided for @shoppingGuardHistoryRecognizedNotes.
  ///
  /// In de, this message translates to:
  /// **'Erkannte Hinweise: {terms}'**
  String shoppingGuardHistoryRecognizedNotes(Object terms);

  /// No description provided for @shoppingGuardViewStoredLabel.
  ///
  /// In de, this message translates to:
  /// **'Gespeicherten Etiketttext ansehen'**
  String get shoppingGuardViewStoredLabel;

  /// No description provided for @shoppingGuardStoredLabelTitle.
  ///
  /// In de, this message translates to:
  /// **'Gespeicherter Etiketttext'**
  String get shoppingGuardStoredLabelTitle;

  /// No description provided for @shoppingGuardHistoryDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Prüfung löschen?'**
  String get shoppingGuardHistoryDeleteTitle;

  /// No description provided for @shoppingGuardHistoryDeleteDetail.
  ///
  /// In de, this message translates to:
  /// **'Diese lokale Verlaufsprüfung wird entfernt. Tagebuch und Lebensmittel bleiben unverändert.'**
  String get shoppingGuardHistoryDeleteDetail;

  /// No description provided for @shoppingGuardHistoryDeleteFailed.
  ///
  /// In de, this message translates to:
  /// **'Prüfung konnte nicht gelöscht werden.'**
  String get shoppingGuardHistoryDeleteFailed;

  /// No description provided for @shoppingGuardHistoryConflict.
  ///
  /// In de, this message translates to:
  /// **'Passte damals nicht zum Profil'**
  String get shoppingGuardHistoryConflict;

  /// No description provided for @shoppingGuardHistoryNoListedAllergens.
  ///
  /// In de, this message translates to:
  /// **'Keine passenden Allergene gelistet'**
  String get shoppingGuardHistoryNoListedAllergens;

  /// No description provided for @shoppingGuardHistoryUnclear.
  ///
  /// In de, this message translates to:
  /// **'Unklar – Etikett prüfen'**
  String get shoppingGuardHistoryUnclear;

  /// No description provided for @shoppingGuardHistoryProfileNotConfigured.
  ///
  /// In de, this message translates to:
  /// **'Kein Einkaufsprofil eingerichtet'**
  String get shoppingGuardHistoryProfileNotConfigured;

  /// No description provided for @shoppingGuardHistoryProductData.
  ///
  /// In de, this message translates to:
  /// **'Produktdaten'**
  String get shoppingGuardHistoryProductData;

  /// No description provided for @shoppingGuardHistoryLabelText.
  ///
  /// In de, this message translates to:
  /// **'Etiketttext'**
  String get shoppingGuardHistoryLabelText;

  /// No description provided for @shoppingGuardHistoryCrossChecked.
  ///
  /// In de, this message translates to:
  /// **'Produktdaten + Zutatenetikett'**
  String get shoppingGuardHistoryCrossChecked;

  /// No description provided for @captureTitle.
  ///
  /// In de, this message translates to:
  /// **'Was möchtest du erfassen?'**
  String get captureTitle;

  /// No description provided for @captureMealTitle.
  ///
  /// In de, this message translates to:
  /// **'Mahlzeit per Text oder Auswahl'**
  String get captureMealTitle;

  /// No description provided for @captureMealSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Lokalen Katalog durchsuchen oder Angaben bestätigen'**
  String get captureMealSubtitle;

  /// No description provided for @captureBarcodeTitle.
  ///
  /// In de, this message translates to:
  /// **'Barcode scannen'**
  String get captureBarcodeTitle;

  /// No description provided for @captureBarcodeOnlineSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Cache, dann optionale GTIN-Abfrage'**
  String get captureBarcodeOnlineSubtitle;

  /// No description provided for @captureBarcodeOfflineSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Nur lokaler Cache; Online-Abfrage ist aus'**
  String get captureBarcodeOfflineSubtitle;

  /// No description provided for @captureGlutenAllergenScanTitle.
  ///
  /// In de, this message translates to:
  /// **'Gluten- & Allergen-Scan'**
  String get captureGlutenAllergenScanTitle;

  /// No description provided for @captureGlutenAllergenScanSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Zutatenetikett fotografieren; On-Device-OCR erkennt mögliche Treffer'**
  String get captureGlutenAllergenScanSubtitle;

  /// No description provided for @captureManualFoodTitle.
  ///
  /// In de, this message translates to:
  /// **'Nährwertetikett manuell übertragen'**
  String get captureManualFoodTitle;

  /// No description provided for @captureManualFoodSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Herstellerwerte pro 100 g/ml lokal speichern'**
  String get captureManualFoodSubtitle;

  /// No description provided for @captureMedicationTitle.
  ///
  /// In de, this message translates to:
  /// **'Medikament oder Supplement'**
  String get captureMedicationTitle;

  /// No description provided for @captureMedicationSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wirkstoff, tatsächliche Dosis und Einnahmeplan'**
  String get captureMedicationSubtitle;

  /// No description provided for @captureWorkoutTitle.
  ///
  /// In de, this message translates to:
  /// **'Workout dokumentieren'**
  String get captureWorkoutTitle;

  /// No description provided for @captureWorkoutSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Dauer, Belastung sowie Sätze und Gewichte'**
  String get captureWorkoutSubtitle;

  /// No description provided for @captureCopyLastMealTitle.
  ///
  /// In de, this message translates to:
  /// **'Letzte Mahlzeit kopieren'**
  String get captureCopyLastMealTitle;

  /// No description provided for @captureCopyLastMealSubtitle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Lebensmittel erneut bestätigen} other{{count} Lebensmittel erneut bestätigen}}'**
  String captureCopyLastMealSubtitle(int count);

  /// No description provided for @capturePhotoTitle.
  ///
  /// In de, this message translates to:
  /// **'Essensfoto, Etikett & Foto-Barcode'**
  String get capturePhotoTitle;

  /// No description provided for @capturePhotoSubtitle.
  ///
  /// In de, this message translates to:
  /// **'On-Device-OCR; optionale KI nur nach Payload-Bestätigung'**
  String get capturePhotoSubtitle;

  /// No description provided for @quickStartTitle.
  ///
  /// In de, this message translates to:
  /// **'Scannen oder erfassen'**
  String get quickStartTitle;

  /// No description provided for @quickStartSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Starte mit dem, was gerade vor dir liegt.'**
  String get quickStartSubtitle;

  /// No description provided for @quickStartLogHeading.
  ///
  /// In de, this message translates to:
  /// **'Jetzt erfassen'**
  String get quickStartLogHeading;

  /// No description provided for @quickStartScanTitle.
  ///
  /// In de, this message translates to:
  /// **'Zutaten live scannen'**
  String get quickStartScanTitle;

  /// No description provided for @quickStartScanSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Halte die Zutatenliste in die Kamera und erhalte direkt rote, grüne oder prüfbedürftige Hinweise.'**
  String get quickStartScanSubtitle;

  /// No description provided for @quickStartScanAction.
  ///
  /// In de, this message translates to:
  /// **'Zutaten-Scan starten'**
  String get quickStartScanAction;

  /// No description provided for @quickStartFoodTitle.
  ///
  /// In de, this message translates to:
  /// **'Lebensmittel'**
  String get quickStartFoodTitle;

  /// No description provided for @quickStartFoodSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Barcode, Text oder Foto verwenden. Die Fotoanalyse bleibt optional und braucht deine Zustimmung.'**
  String get quickStartFoodSubtitle;

  /// No description provided for @quickStartBarcode.
  ///
  /// In de, this message translates to:
  /// **'Barcode'**
  String get quickStartBarcode;

  /// No description provided for @quickStartText.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get quickStartText;

  /// No description provided for @quickStartPhoto.
  ///
  /// In de, this message translates to:
  /// **'Foto'**
  String get quickStartPhoto;

  /// No description provided for @quickStartWaterTitle.
  ///
  /// In de, this message translates to:
  /// **'Trinken'**
  String get quickStartWaterTitle;

  /// No description provided for @quickStartWaterSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Getrunkene Menge mit einem Tipp dokumentieren.'**
  String get quickStartWaterSubtitle;

  /// No description provided for @quickStartWaterAmount.
  ///
  /// In de, this message translates to:
  /// **'+{amount} ml'**
  String quickStartWaterAmount(int amount);

  /// No description provided for @quickStartMedicationTitle.
  ///
  /// In de, this message translates to:
  /// **'Medikamente & Supplemente'**
  String get quickStartMedicationTitle;

  /// No description provided for @quickStartMedicationSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Eine geplante Einnahme dokumentieren, ohne einen Plan zu öffnen.'**
  String get quickStartMedicationSubtitle;

  /// No description provided for @quickStartMedicationEmpty.
  ///
  /// In de, this message translates to:
  /// **'Lege ein Medikament oder Supplement in seinem eigenen Bereich an, bevor du hier eine Einnahme dokumentierst.'**
  String get quickStartMedicationEmpty;

  /// No description provided for @quickStartMedicationAction.
  ///
  /// In de, this message translates to:
  /// **'Einnahme dokumentieren'**
  String get quickStartMedicationAction;

  /// No description provided for @quickStartMedicationSheetTitle.
  ///
  /// In de, this message translates to:
  /// **'Einnahme dokumentieren'**
  String get quickStartMedicationSheetTitle;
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
