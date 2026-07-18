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
