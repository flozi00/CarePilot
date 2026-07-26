// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'Capi';

  @override
  String get today => 'Heute';

  @override
  String get quickStart => 'Schnellstart';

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
  String get cycleTrackingTitle => 'Zyklustracking';

  @override
  String get cycleTrackingDisabledTitle => 'Zyklustracking ist ausgeschaltet';

  @override
  String get cycleTrackingDisabledBody =>
      'Aktiviere es bewusst, bevor Zyklusdaten angezeigt oder neue Einträge gespeichert werden.';

  @override
  String get cycleTrackingEnableAction => 'Zyklustracking aktivieren';

  @override
  String get cycleTrackingSubtitle =>
      'Dokumentiere Blutung und Symptome, um Zyklusdaten gemeinsam mit Mahlzeiten, Aktivität und Gesundheitsdaten zu betrachten.';

  @override
  String get cyclePrivacyNotice =>
      'Zyklusdaten werden verschlüsselt auf diesem Gerät gespeichert. Sie verlassen es nur, wenn du ausdrücklich ein Backup, einen Bericht oder Export erstellst.';

  @override
  String get cycleLogToday => 'Heute erfassen';

  @override
  String get cycleEditToday => 'Heute bearbeiten';

  @override
  String get cycleHistory => 'Erfasste Tage';

  @override
  String get cycleNoEntries => 'Noch keine Zyklustage erfasst.';

  @override
  String cycleCurrentDay(int day) {
    return 'Zyklustag $day seit dem letzten erfassten Blutungsbeginn';
  }

  @override
  String cycleAverageLength(Object days) {
    return 'Erfasster Durchschnitt: $days Tage';
  }

  @override
  String cycleRecordedStarts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Blutungsbeginne erfasst',
      one: '1 Blutungsbeginn erfasst',
      zero: 'Keine Blutungsbeginne erfasst',
    );
    return '$_temp0';
  }

  @override
  String get cycleAddEntryTitle => 'Zyklustag erfassen';

  @override
  String get cycleEditEntryTitle => 'Zyklustag bearbeiten';

  @override
  String get cycleDate => 'Datum';

  @override
  String get cycleFlow => 'Blutung';

  @override
  String get cycleFlowNone => 'Keine';

  @override
  String get cycleFlowSpotting => 'Schmierblutung';

  @override
  String get cycleFlowLight => 'Leicht';

  @override
  String get cycleFlowMedium => 'Mittel';

  @override
  String get cycleFlowHeavy => 'Stark';

  @override
  String get cycleNoBleedingHelp =>
      'Tage ohne Blutung machen Vergleiche aussagekräftiger.';

  @override
  String get cycleSymptoms => 'Symptome';

  @override
  String get cycleSymptomCramps => 'Krämpfe';

  @override
  String get cycleSymptomHeadache => 'Kopfschmerzen';

  @override
  String get cycleSymptomBloating => 'Blähgefühl';

  @override
  String get cycleSymptomFatigue => 'Erschöpfung';

  @override
  String get cycleSymptomMoodChanges => 'Stimmungsveränderungen';

  @override
  String get cycleSymptomBreastTenderness => 'Brustspannen';

  @override
  String get cycleSymptomAcne => 'Akne';

  @override
  String get cycleSymptomCravings => 'Heißhunger';

  @override
  String get cycleSymptomIntensity => 'Gesamtintensität der Symptome';

  @override
  String get cycleSymptomIntensityHelp =>
      'Bewerte die gemeinsame Belastung durch die ausgewählten Symptome. Das kann spätere Vergleiche unterstützen.';

  @override
  String get cycleSymptomIntensityVeryMild => '1 · Sehr leicht';

  @override
  String get cycleSymptomIntensityMild => '2 · Leicht';

  @override
  String get cycleSymptomIntensityModerate => '3 · Mittel';

  @override
  String get cycleSymptomIntensityStrong => '4 · Stark';

  @override
  String get cycleSymptomIntensityVeryStrong => '5 · Sehr stark';

  @override
  String cycleSymptomIntensitySummary(int intensity) {
    return 'Symptomintensität: $intensity/5';
  }

  @override
  String get cycleNotes => 'Notizen (optional)';

  @override
  String cycleEntryDetails(Object date, Object flow) {
    return '$date · $flow';
  }

  @override
  String get cycleDeleteTitle => 'Diesen Zykluseintrag löschen?';

  @override
  String get cycleDeleteBody =>
      'Der Eintrag wird dauerhaft von diesem Gerät entfernt.';

  @override
  String get cycleSaveFailed =>
      'Der Zykluseintrag konnte nicht gespeichert werden.';

  @override
  String get cycleInsightsTitle => 'Datenübergreifende Vergleiche';

  @override
  String get cycleInsightsSubtitle =>
      'Capi vergleicht erfasste Blutungstage mit anderen ausdrücklich erfassten Zyklustagen.';

  @override
  String cycleCoverage(int tracked, int meals, int workouts, int health) {
    return '$tracked Zyklustage · Mahlzeiten an $meals · Workouts an $workouts · Gesundheitsdaten an $health';
  }

  @override
  String get cycleInsightsNotReady =>
      'Erfasse mindestens zwei Blutungstage und zwei Tage ohne Blutung, an denen jeweils dieselbe Datenart vorliegt.';

  @override
  String get cycleMetricMealEnergy => 'Erfasste Mahlzeitenenergie';

  @override
  String get cycleMetricWorkoutMinutes => 'Erfasste Workoutdauer';

  @override
  String get cycleMetricSleep => 'Schlaf';

  @override
  String get cycleMetricRestingHeartRate => 'Ruhepuls';

  @override
  String cycleComparison(
    Object bleeding,
    Object unit,
    int bleedingDays,
    Object other,
    int otherDays,
  ) {
    return 'Blutungstage: $bleeding $unit ($bleedingDays Tage) · andere Tage: $other $unit ($otherDays Tage)';
  }

  @override
  String get cycleAssociationDisclaimer =>
      'Dies sind beschreibende Zusammenhänge in deinen erfassten Daten. Sie zeigen keine Ursache, sagen weder Fruchtbarkeit noch Blutungen voraus und sind keine medizinische Beratung.';

  @override
  String cycleTrackingAction(int count) {
    return 'Zyklustracking ($count)';
  }

  @override
  String get quickStartCycleTitle => 'Zyklus';

  @override
  String get quickStartCycleSubtitle =>
      'Erfasse die heutige Blutung oder Symptome.';

  @override
  String get quickStartCycleAction => 'Zyklustracking öffnen';

  @override
  String get settings => 'Einstellungen';

  @override
  String get settingsCycleTrackingTitle => 'Zyklustracking aktivieren';

  @override
  String get settingsCycleTrackingSubtitle =>
      'Standardmäßig aus. Erst nach deiner Aktivierung erscheint die Funktion in Schnellstart und Trends. Ausschalten blendet sie aus, ohne gespeicherte Einträge zu löschen.';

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
  String get medicationSafetySection => 'Sicherheitshinweise';

  @override
  String get medicationReconciliationSection => 'Medikamentenliste abgleichen';

  @override
  String get medicationPlanActions => 'Plan-Aktionen';

  @override
  String get newMedicationPlan => 'Neu';

  @override
  String get startNewPlanFromThisPlan =>
      'Neuen Plan auf Basis dieses Plans starten';

  @override
  String get startNewPlanFromThisPlanDetail =>
      'Erstellt einen bearbeitbaren lokalen Ausgangspunkt. Dieser archivierte Plan und seine dokumentierten Einnahmen werden nicht geändert; es ist keine Empfehlung.';

  @override
  String get newPlanFromDocumentedPlan => 'Neuer Plan aus dokumentiertem Plan';

  @override
  String get newPlanFromDocumentedPlanNotice =>
      'Dies ist ein bearbeitbarer Ausgangspunkt, keine Empfehlung. Der archivierte Ausgangsplan und seine dokumentierten Einnahmen werden nicht geändert. Prüfe jedes Produktfeld. Bestätige tägliche Uhrzeiten und den Hinweis zur Einnahme mit Nahrung erneut. Start- und Enddaten, Erinnerungen, Archivstatus, Einnahmehistorie, Sicherheitsergebnisse und Identitätsvertrauen werden nicht übernommen.';

  @override
  String get editMedicationPlan => 'Plan bearbeiten';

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
  String medicationIntakeAvailableAt(Object time) {
    return 'Ab $time dokumentierbar.';
  }

  @override
  String get documentedMedicationContext => 'Dokumentierter Kontext';

  @override
  String medicationPlanStartsOn(Object date) {
    return 'Plan beginnt am $date';
  }

  @override
  String get medicationPlanFutureDetail =>
      'Einnahmen können ab diesem Datum dokumentiert werden. Wenn Benachrichtigungen verfügbar sind, beginnen Erinnerungen dann.';

  @override
  String medicationPlanEndedOn(Object date) {
    return 'Plan endete am $date';
  }

  @override
  String get medicationPlanEndedDetail =>
      'Einnahmeaktionen sind nicht verfügbar; es werden keine neuen Erinnerungen geplant.';

  @override
  String medicationPlanArchivedOn(Object date) {
    return 'Plan archiviert am $date';
  }

  @override
  String get medicationPlanArchivedDetail =>
      'Dieser historische Plan bleibt erhalten. Neue Einnahmeaktionen und Erinnerungen sind nicht verfügbar; frühere Befinden-Einträge können noch vor dem Archivzeitpunkt korrigiert werden.';

  @override
  String medicationObservationDetails(Object recordedAt, int severity) {
    return '$recordedAt · Belastung $severity/5 · keine Kausalitätsaussage';
  }

  @override
  String get intakeTaken => 'Eingenommen';

  @override
  String get intakeMissed => 'Ausgelassen';

  @override
  String medicationIntakeRecorded(Object status) {
    return '$status wurde dokumentiert. Du kannst diese Änderung rückgängig machen.';
  }

  @override
  String get medicationIntakeUndo => 'Rückgängig';

  @override
  String get medicationIntakeSaveFailed =>
      'Die Einnahme konnte nicht dokumentiert werden. Prüfe den Plan und versuche es erneut.';

  @override
  String get medicationIntakeNotDueYet =>
      'Diese geplante Einnahme ist noch nicht fällig und wurde nicht dokumentiert.';

  @override
  String get medicationIntakeRemoved => 'Der Einnahmeeintrag wurde entfernt.';

  @override
  String get medicationIntakeRestored =>
      'Der vorherige Einnahmestatus wurde wiederhergestellt.';

  @override
  String get medicationIntakeUndoFailed =>
      'Die Änderung konnte nicht rückgängig gemacht werden. Prüfe den aktuellen Status und versuche es erneut.';

  @override
  String get medicationWellbeing => 'Befinden';

  @override
  String get archiveMedicationPlan => 'Beenden und archivieren';

  @override
  String get archiveMedicationPlanQuestion =>
      'Diesen Plan heute beenden und archivieren?';

  @override
  String get archiveMedicationPlanDetail =>
      'Das beendet Erinnerungen und die aktive Nachverfolgung heute. Plan, dokumentierte Einnahmen, Beobachtungen und Berichtshistorie bleiben auf diesem Gerät erhalten.';

  @override
  String get permanentlyDeleteMedicationPlan => 'Dauerhaft löschen';

  @override
  String get permanentlyDeleteMedicationPlanQuestion =>
      'Diesen Plan und seine Historie dauerhaft löschen?';

  @override
  String get permanentlyDeleteMedicationPlanDetail =>
      'Das entfernt den Plan, zugehörige Einnahmeereignisse und Beobachtungen dauerhaft von diesem Gerät. Dies kann nicht rückgängig gemacht werden.';

  @override
  String get deletePermanently => 'Dauerhaft löschen';

  @override
  String get missedMedicationSafetyNote =>
      'Ausgelassene Einnahmen niemals ohne Packungsangabe oder fachliche Rücksprache nachholen.';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get addSupplement => 'Supplement eintragen';

  @override
  String get addMedication => 'Medikament eintragen';

  @override
  String get medicationQuickAdd => 'Schnell hinzufügen';

  @override
  String get medicationQuickAddHelp =>
      'Übernimmt nur Packungsstärke und Darreichungsform. Prüfe die aktuelle Packungsangabe; dies ist keine Dosis- oder Zeitplanberatung.';

  @override
  String get productTradeName => 'Produkt-/Handelsname';

  @override
  String get scanMedicationBarcode => 'Medikamenten-Barcode scannen';

  @override
  String get scanSupplementBarcode => 'Supplement-Barcode scannen';

  @override
  String get medicationBarcodeScannerTitle => 'Medikamentenpackung scannen';

  @override
  String get supplementBarcodeScannerTitle => 'Supplementpackung scannen';

  @override
  String get productBarcodeScannerInstructions =>
      'Halte den Packungs-Barcode in den Rahmen. Der Scan bleibt auf diesem Gerät, bis du eine Online-Suche auswählst.';

  @override
  String get medicationBarcodeNotSupported =>
      'Dies ist kein unterstützter US-Medikamenten-Barcode mit NDC. Probiere den UPC-, GS1-DataMatrix- oder GS1-128-Code der Packung.';

  @override
  String get supplementBarcodeNotSupported =>
      'Dies ist kein gültiger Produkt-UPC oder GTIN. Probiere einen anderen Barcode auf der Supplementpackung.';

  @override
  String get productBarcodeLookupHelp =>
      'Die Kamera liest den Packungscode lokal. Nach einem gültigen Scan startet eine Online-Suche in einem US-Katalog nur mit deiner Zustimmung. Vergleiche den Treffer immer mit der aktuellen Packung.';

  @override
  String get productBarcodeSearching => 'Gescanntes Produkt wird gesucht …';

  @override
  String get productBarcodeLookupUnavailable =>
      'Das gescannte Produkt konnte nicht gesucht werden. Es wurde nichts geändert.';

  @override
  String medicationBarcodeNoResults(Object barcode) {
    return 'Für den Barcode $barcode wurde kein aktives US-Medikament in RxNorm gefunden. Es wurde nichts geändert; trage die Packungsangaben manuell ein.';
  }

  @override
  String supplementBarcodeNoResults(Object barcode) {
    return 'Für den Barcode $barcode wurde kein exakter Treffer in den US-Supplementetiketten gefunden. Es wurde nichts geändert; trage die Packungsangaben manuell ein.';
  }

  @override
  String get medicationBarcodeResults => 'Medikamenten-Barcode-Treffer (USA)';

  @override
  String medicationBarcodeCandidateReview(Object ndc) {
    return 'NDC $ndc · Aktives RxNorm-Produkt. Vergleiche Name und Stärke mit der Packung; Dosis und Zeitplan werden nicht übernommen.';
  }

  @override
  String get supplementBarcodeResults => 'Supplement-Barcode-Treffer (USA)';

  @override
  String get supplementBarcodeCandidateReview =>
      'Exakter DSLD-Barcode-Treffer. Prüfe den Etiketteintrag, bevor du Namen übernimmst; dies ist keine aktuelle Rezeptur- oder Sicherheitsprüfung.';

  @override
  String get rxNormBarcodeConsentTitle => 'Diesen Medikamenten-Barcode suchen?';

  @override
  String get rxNormBarcodeConsentDetail =>
      'Capi sendet nur die aus dem gescannten Packungs-Barcode abgeleiteten NDC-Kandidaten und technisch notwendige Netzwerkmetadaten an RxNorm, einen Dienst der U.S. National Library of Medicine. Profil-, Tagebuch-, Dosis-, Zeitplan- und Sicherheitsdaten werden nicht gesendet. Ein Treffer ist eine Eingabehilfe für das Produkt, keine Verordnungs- oder Sicherheitsberatung. Du kannst diese Suche später wieder ausschalten.';

  @override
  String get enableRxNormBarcodeLookup => 'Barcode suchen';

  @override
  String get dsldBarcodeConsentTitle => 'Diesen Supplement-Barcode suchen?';

  @override
  String get dsldBarcodeConsentDetail =>
      'Capi sendet nur den gescannten UPC/GTIN und technisch notwendige Netzwerkmetadaten an die US-amerikanische NIH-Datenbank für Supplementetiketten. Zur Prüfung eines exakten Treffers können zurückgegebene Etiketteinträge abgerufen und deren gespeicherte Barcodes verglichen werden. Profil-, Tagebuch-, Dosis-, Zeitplan- und Sicherheitsdaten werden nicht gesendet. Etikettdaten können historisch sein und sind keine aktuelle Rezeptur-, Qualitäts- oder Sicherheitsprüfung. Du kannst diese Suche später wieder ausschalten.';

  @override
  String get enableDsldBarcodeLookup => 'Barcode suchen';

  @override
  String get productNameLocalNoMatches =>
      'Für diesen Produktnamen gibt es keinen lokalen Wirkstoffidentitätstreffer. Dein Produktname bleibt unverändert; prüfe die aktuelle Packungsangabe, bevor du einen Wirkstoff hinzufügst.';

  @override
  String get productNameLocalIngredientMatches => 'Lokale Wirkstofftreffer';

  @override
  String get productNameLocalIngredientMatchesHelp =>
      'Wähle einen Treffer, um nur die Wirkstoffidentität hinzuzufügen. Der Produktname bleibt unverändert; tatsächliche Menge, Einheit, Darreichungsform und Einnahmezeitplan eingeben und prüfen.';

  @override
  String get productNameOnlineLookup => 'Diesen Produktnamen online suchen';

  @override
  String get productNameOnlineSearchRequirements =>
      'Für die Online-Produktsuche ist ein sicherer Produktname mit 2 bis 120 Zeichen nötig. Dein lokaler Produkttext bleibt unverändert.';

  @override
  String get activeIngredientsAndDoses => 'Wirkstoffe und Dosen';

  @override
  String get ingredientEntryHelp =>
      'Durchsuche den Wirkstoffkatalog auf diesem Gerät, wähle einen Namen und trage dann deine tatsächliche Menge und Einheit ein. Nur-Identitäts-Treffer sind markiert, müssen bestätigt werden und sind nicht sicherheitsgeprüft.';

  @override
  String get searchLocalIngredient =>
      'Wirkstoffkatalog auf diesem Gerät durchsuchen';

  @override
  String get searchLocalIngredientHint =>
      'Name oder Packungstext, z. B. Sertralin 50 mg';

  @override
  String get searchLocalIngredientMinimum =>
      'Mindestens 2 Zeichen eingeben, um den Wirkstoffkatalog auf diesem Gerät zu durchsuchen.';

  @override
  String get localIngredientNoMatches =>
      'Kein lokaler Wirkstoffidentitätstreffer. Prüfe die aktuelle Packungsangabe, suche nur nach deiner Auswahl online oder füge einen deutlich markierten ungeklärten Wirkstoff hinzu.';

  @override
  String get ingredientOnlineSearchRequirements =>
      'Für die Online-Identitäts- oder Supplementetikettensuche ist ein sicherer Begriff mit 2 bis 120 Zeichen nötig. Dein Text bleibt lokal.';

  @override
  String get localIngredientSearchUnavailable =>
      'Der Wirkstoffkatalog auf diesem Gerät ist gerade nicht verfügbar. Du kannst einen deutlich markierten ungeklärten Wirkstoff hinzufügen.';

  @override
  String localIngredientCandidateAlias(Object alias) {
    return 'Treffer im Capi-Katalog: $alias';
  }

  @override
  String localIngredientCandidateSelected(Object ingredient) {
    return 'Treffer im Capi-Katalog: $ingredient';
  }

  @override
  String get localIngredientCandidateSafetyNotice =>
      'Dieser Treffer im Capi-Katalog ist ein Identitätskandidat, keine Dosis- oder Sicherheitsbewertung. Der Rohname wird vor dem Speichern erneut geprüft.';

  @override
  String get documentedIngredientSuggestions => 'Lokal zuvor dokumentiert';

  @override
  String get documentedIngredientSuggestionsHelp =>
      'Es wird nur dieser gespeicherte Wirkstoffname verwendet. Aktuelle Menge, Einheit und Zeitplan erneut eintragen und bestätigen; einen vertrauenswürdigen Katalogtreffer auf diesem Gerät bei Bedarf separat wählen.';

  @override
  String get documentedIngredientNameOnly =>
      'Nur Name — kein Dosis-, Zeitplan- oder Sicherheitsergebnis.';

  @override
  String get documentedSupplementProductSuggestions =>
      'Deine dokumentierten Supplementprodukte';

  @override
  String get documentedSupplementProductSuggestionsHelp =>
      'Es wird nur dieser gespeicherte Produktname verwendet. Wirkstoffe, Mengen, Darreichungsform, Zeitplan, Bestand und Sicherheitsstatus werden nicht übernommen.';

  @override
  String get documentedSupplementProductNameOnly =>
      'Nur Produktname — keine Wirkstoffe, Dosis, Zeitplan-, Bestands- oder Sicherheitsangabe.';

  @override
  String get useTrustedLocalCatalogMatch =>
      'Vertrauenswürdigen Katalogtreffer auf diesem Gerät verwenden';

  @override
  String identityOnlyCatalogCandidateAlias(Object alias) {
    return 'Nur-Identitäts-Treffer auf diesem Gerät: $alias — nicht sicherheitsgeprüft.';
  }

  @override
  String rxNormLocalIdentityAlias(Object alias) {
    return 'Offline-RxNorm-Identitätstreffer (USA): $alias — kann ein Bestandteil sein; Packungsangaben prüfen; nicht sicherheitsgeprüft.';
  }

  @override
  String get rxNormLocalIdentitySelected =>
      'Offline-RxNorm-Identität (USA) — nicht sicherheitsgeprüft';

  @override
  String get rxNormLocalIdentityWarning =>
      'Dieser Offline-RxNorm-Treffer (USA) ist nur ein Identitätsvorschlag. Er kann ein Bestandteil statt des Wirkstoffs des Medikaments sein. Prüfe die Packungsangaben, dann den Wirkstoffnamen und trage deine tatsächliche Dosis ein; er ist kein Dosis-, Zeitplan- oder Sicherheitsergebnis.';

  @override
  String get addUnresolvedIngredient => 'Als ungeklärten Wirkstoff hinzufügen';

  @override
  String unresolvedIngredientAddConfirmation(Object ingredient) {
    return '„$ingredient“ als ungeklärten Wirkstoff hinzufügen? Er kann nicht zuverlässig sicherheitsgeprüft werden; das ist kein Sicherheitsergebnis.';
  }

  @override
  String get unresolvedIngredient => 'Ungeklärt — nicht sicherheitsgeprüft';

  @override
  String get unresolvedIngredientSafetyWarning =>
      'Ungeklärt — kann nicht zuverlässig sicherheitsgeprüft werden. Das ist kein Sicherheitsergebnis.';

  @override
  String get ingredientName => 'Wirkstoffname';

  @override
  String get ingredientAmount => 'Menge';

  @override
  String get ingredientUnit => 'Einheit';

  @override
  String get selectIngredientUnit => 'Einheit wählen';

  @override
  String get removeIngredient => 'Wirkstoff entfernen';

  @override
  String get ingredientDoseAndUnitRequired =>
      'Für jeden Wirkstoff eine positive Menge und eine Einheit eintragen.';

  @override
  String get ingredientAlreadyAdded =>
      'Dieser Wirkstoff ist bereits im Produkt enthalten.';

  @override
  String get invalidIngredientName =>
      'Einen sicheren Wirkstoffnamen mit höchstens 120 Zeichen eingeben.';

  @override
  String get confirmEditedUnresolvedIngredient =>
      'Bearbeiteten ungeklärten Wirkstoff bestätigen';

  @override
  String editedUnresolvedIngredientConfirmation(Object ingredient) {
    return 'Der bearbeitete Treffer ist jetzt ungeklärt. „$ingredient“ als Freitext-Wirkstoff beibehalten? Er kann nicht zuverlässig sicherheitsgeprüft werden; das ist kein Sicherheitsergebnis.';
  }

  @override
  String get confirmDocumentedPlanIngredient =>
      'Dokumentierten Wirkstoff bestätigen';

  @override
  String documentedPlanIngredientConfirmation(Object ingredient) {
    return '„$ingredient“ nur als ungeklärten Namen aus dem früheren Plan verwenden? Prüfe die aktuelle Packungsangabe. Dies ist keine aktuelle Identität, Dosis-, Zeitplan- oder Sicherheitsbewertung.';
  }

  @override
  String get confirmRxNormIdentityIngredient =>
      'RxNorm-Identitätswirkstoff bestätigen';

  @override
  String rxNormLocalIdentityConfirmation(Object ingredient) {
    return '„$ingredient“ als Offline-RxNorm-Identitätswirkstoff (USA) beibehalten? Er kann ein Bestandteil statt des Wirkstoffs des Medikaments sein. Prüfe die Packungsangaben. Er ist nicht sicherheitsgeprüft und kein Dosis-, Zeitplan- oder Sicherheitsergebnis.';
  }

  @override
  String get searchRxNormOnline => 'RxNorm online durchsuchen';

  @override
  String get rxNormOnlineSearchHelper =>
      'Manuelle US-Identitätssuche. Sie startet nur über diese Schaltfläche; die Eingabe bleibt lokal.';

  @override
  String get searchRxNormProductOnline =>
      'Diesen Produktnamen in RxNorm suchen (USA)';

  @override
  String get rxNormProductOnlineSearchHelper =>
      'Erst nach Antippen sendet Capi diesen Produkt-/Handelsnamen und übliche Netzwerkmetadaten an RxNorm. Treffer sind vorübergehend; eine Auswahl fügt nur einen ungeklärten Namen zur manuellen Wirkstoffprüfung hinzu.';

  @override
  String get searchRxNormApproximateOnline =>
      'Ähnliche RxNorm-Namen finden (selbst prüfen)';

  @override
  String get rxNormApproximateSearchHelper =>
      'Für falsch geschriebene oder ähnliche Begriffe ohne exakten Treffer. Sie startet nur über diese Schaltfläche; Vorschläge sind nur näherungsweise und müssen selbst geprüft werden.';

  @override
  String get rxNormConsentTitle => 'RxNorm-Identitätssuche aktivieren?';

  @override
  String get rxNormConsentDetail =>
      'Um zukünftige RxNorm-Suchen auf diesem Gerät zu aktivieren, sendet Capi den vollständigen Text aus dem separaten Suchfeld — zum Beispiel einen Produkt-, Handels- oder Wirkstoffnamen — und technisch notwendige Netzwerkmetadaten an RxNorm, einen Dienst der U.S. National Library of Medicine. Gib keine Gesundheits- oder persönlichen Notizen in dieses Feld ein. Capi fügt keine Profil-, Tagebuch-, Einnahmeplan-, Dosis-, Zeitplan- oder Sicherheitsdaten hinzu. Treffer sind manuelle Identitätsvorschläge, kein Dosis-, Zeitplan- oder Sicherheitsergebnis. Du kannst diese Einstellung später wieder ausschalten.';

  @override
  String get enableRxNormLookup => 'RxNorm-Suche aktivieren';

  @override
  String get rxNormSearchResults =>
      'Manuelle RxNorm-Identitätsvorschläge (USA)';

  @override
  String get rxNormNoResults =>
      'RxNorm hat für den eingegebenen Begriff keine Identitätsvorschläge zurückgegeben. Es wurde nichts gespeichert; prüfe die aktuelle Packungsangabe.';

  @override
  String get rxNormCandidateManualReview =>
      'Selbst prüfen; kein Dosis-, Zeitplan- oder Sicherheitsergebnis.';

  @override
  String get rxNormProductSearchResults =>
      'RxNorm-Produktnamenvorschläge (USA)';

  @override
  String get rxNormProductCandidateManualReview =>
      'Produktnamenvorschlag — nur zur manuellen Wirkstoffprüfung hinzufügen; kein Dosis-, Zeitplan- oder Sicherheitsergebnis.';

  @override
  String get rxNormApproximateSearchResults =>
      'Näherungsweise RxNorm-Vorschläge (USA)';

  @override
  String get rxNormNoApproximateResults =>
      'RxNorm hat für den eingegebenen Begriff keine ähnlichen Namensvorschläge zurückgegeben. Es wurde nichts gespeichert; prüfe Schreibweise und aktuelle Packungsangabe.';

  @override
  String get rxNormApproximateCandidateManualReview =>
      'Näherungstreffer — selbst prüfen; kein Dosis-, Zeitplan- oder Sicherheitsergebnis.';

  @override
  String get rxNormSourceAttribution =>
      'Öffentlich verfügbare RxNorm-Daten der U.S. National Library of Medicine. Die NLM empfiehlt oder unterstützt diese App oder ein Produkt nicht.';

  @override
  String get searchDsldOnline => 'US-Supplementetiketten online durchsuchen';

  @override
  String get dsldOnlineSearchHelper =>
      'Nur Suche nach Supplementetiketten. Sie startet nur über diese Schaltfläche; die Eingabe bleibt lokal.';

  @override
  String get searchDsldProductOnline =>
      'US-Supplementetiketten für dieses Produkt suchen';

  @override
  String get dsldProductOnlineSearchHelper =>
      'Erst nach Antippen sendet Capi diesen Produkt-/Handelsnamen und übliche Netzwerkmetadaten an die NIH-Datenbank für Supplementetiketten. Treffer sind vorübergehend und müssen manuell geprüft werden.';

  @override
  String get dsldConsentTitle => 'Suche in US-Supplementetiketten aktivieren?';

  @override
  String get dsldConsentDetail =>
      'Um zukünftige Suchen in US-Supplementetiketten auf diesem Gerät zu aktivieren, sendet Capi nur den eingegebenen Produkt- oder Wirkstoffbegriff und übliche Netzwerkmetadaten an die NIH Dietary Supplement Label Database. Profil, Tagebuch, Einnahmeplan, Dosis, Zeitplan und Sicherheitsdaten werden nicht gesendet. Treffer sind US-Etikettenreferenzen, keine aktuelle Rezeptur-, Dosis-, Zeitplan- oder Sicherheitsbewertung. Du kannst diese Einstellung später wieder ausschalten.';

  @override
  String get enableDsldLookup => 'Etikettensuche aktivieren';

  @override
  String get dsldSearchResults => 'US-Supplementetikett-Treffer';

  @override
  String get dsldNoResults =>
      'Für den eingegebenen Begriff wurden keine US-Supplementetikett-Treffer zurückgegeben. Es wurde nichts gespeichert; prüfe die aktuelle Packungsangabe.';

  @override
  String get dsldProductSearchResults =>
      'US-Supplementetikett-Vorschläge für dieses Produkt';

  @override
  String get dsldProductSearchResultsHelper =>
      'Wähle ein Etikett zur Prüfung, bevor Namen übernommen werden. Es wird nichts automatisch gespeichert.';

  @override
  String get dsldSourceAttribution =>
      'Etikettendaten des U.S. NIH Office of Dietary Supplements. Sie prüfen weder aktuelle Rezeptur, Verfügbarkeit oder Qualität und sind keine Empfehlung.';

  @override
  String get dsldUsLabelCandidate => 'US-Supplementetikett-Treffer';

  @override
  String dsldBrandCandidate(Object brand) {
    return 'Marke: $brand · US-Supplementetikett-Treffer';
  }

  @override
  String get dsldLabelDetailTitle => 'Dieses US-Etikett abrufen?';

  @override
  String dsldLabelDetailConfirmation(Object labelId) {
    return 'Capi sendet nur die ausgewählte DSLD-Etikett-ID ($labelId) und übliche Netzwerkmetadaten, um Etikettdetails abzurufen. Das ist eine getrennte Anfrage; Profil, Tagebuch, Einnahmeplan, Dosis, Zeitplan und Sicherheitsdaten werden nicht gesendet.';
  }

  @override
  String get retrieveDsldLabelDetails => 'Etikettdetails abrufen';

  @override
  String get dsldLabelLoading => 'Ausgewähltes US-Etikett wird abgerufen …';

  @override
  String get dsldLabelUnavailable =>
      'Die Details des ausgewählten Online-Etiketts sind nicht verfügbar. Es wurde nichts gespeichert.';

  @override
  String get dsldLabelReviewTitle => 'US-Supplementetikett prüfen';

  @override
  String dsldMarketStatus(Object status) {
    return 'Marktstatus: $status';
  }

  @override
  String get dsldMarketOnMarket => 'als verfügbar gelistet';

  @override
  String get dsldMarketOffMarket => 'als nicht verfügbar gelistet';

  @override
  String get dsldMarketUnknown => 'nicht angegeben';

  @override
  String dsldEntryDate(Object date) {
    return 'Etiketteintragsdatum: $date';
  }

  @override
  String get dsldEntryDateUnknown => 'Etiketteintragsdatum: nicht angegeben';

  @override
  String get dsldLabelReferenceNotice =>
      'Deklarierte Etikettmengen sind nur Referenzwerte. Sie sind nicht deine tatsächliche Dosis, dein Zeitplan oder medizinischer Rat.';

  @override
  String dsldDeclaredAmountReference(Object amounts) {
    return 'Deklariert pro Portion (nur Referenz): $amounts';
  }

  @override
  String get dsldNoDeclaredAmount =>
      'Für diesen Etiketteintrag ist keine deklarierte Menge pro Portion verfügbar.';

  @override
  String get noDsldDeclaredIngredients =>
      'Für diesen Etiketteintrag sind keine deklarierten Wirkstoffe verfügbar.';

  @override
  String get addDsldIngredientRawName =>
      'Nur Namen hinzufügen (eigene Dosis eintragen)';

  @override
  String get copyDsldLabelFacts =>
      'Etikettenname und Wirkstoffnamen übernehmen';

  @override
  String get copyDsldLabelFactsHelp =>
      'Übernimmt nur Namen zur Prüfung. Deklarierte Mengen, Einheiten, Zeitplan und Sicherheitsbewertung werden nicht übernommen.';

  @override
  String get externalCatalogSearchUnavailable =>
      'Die Online-Katalogsuche ist gerade nicht verfügbar. Es wurde nichts gespeichert.';

  @override
  String get openFoodFactsTextSearchConsentTitle =>
      'Open Food Facts auf diesem Gerät erlauben?';

  @override
  String openFoodFactsTextSearchConsentRequestedTerm(String productName) {
    return 'Open Food Facts wird nach „$productName“ durchsucht. Nur dieser zuvor angezeigte Produktname wird gesendet.';
  }

  @override
  String get openFoodFactsTextSearchConsentExclusions =>
      'Capi fügt niemals Profil, Mahlzeiten, Gesundheitsdaten, Medikamente oder Einnahmepläne hinzu. Zusätzlich zum Produktnamen werden nur technische Verbindungsdaten übertragen.';

  @override
  String get openFoodFactsTextSearchConsentStorage =>
      'Open Food Facts ist eine weltweite Community-Datenbank. Nachdem du mindestens 3 Zeichen eingegeben und kurz gewartet hast, werden Online-Treffer zusammen mit den Treffern auf diesem Gerät aktualisiert. Anfragen werden zum Schutz des Dienstes begrenzt. Ergebnisse werden weder automatisch gespeichert noch übernommen. Die Freigabe wird nur auf diesem Gerät gespeichert und kann später in den Einstellungen wieder ausgeschaltet werden.';

  @override
  String get openFoodFactsTextSearchConsentDeny => 'Nicht erlauben';

  @override
  String get openFoodFactsTextSearchConsentAllow => 'Erlauben und suchen';

  @override
  String get mealFavoriteSaveFailed =>
      'Favorit konnte nicht gespeichert werden.';

  @override
  String get localSpeechRecognitionUnavailable =>
      'Lokale Spracherkennung ist auf diesem Gerät nicht verfügbar.';

  @override
  String get mealSaveFailed => 'Lokales Speichern nicht möglich.';

  @override
  String get manualFoodReviewOnlineTitle => 'Online-Angaben mit Packung prüfen';

  @override
  String get manualFoodReviewLabelTitle => 'Nährwertetikett übertragen';

  @override
  String get manualFoodReviewOnlineInstructions =>
      'Die Vorschlagswerte sind nur eine Arbeitshilfe. Prüfe sie pro 100 g beziehungsweise 100 ml an der aktuellen Packung. Dezimalstellen können ein Komma oder einen Punkt verwenden; keine Tausendertrennzeichen.';

  @override
  String get manualFoodReviewLabelInstructions =>
      'Trage die Angaben pro 100 g beziehungsweise 100 ml direkt vom Herstelleretikett ein. Dezimalstellen können ein Komma oder einen Punkt verwenden; keine Tausendertrennzeichen.';

  @override
  String get manualFoodReviewOnlineNoFurtherSearch =>
      'Dieses Formular startet keine weitere Online-Suche. Die Angaben werden erst nach deiner Prüfung lokal gespeichert.';

  @override
  String get manualFoodReviewLabelNoFurtherSearch =>
      'Dieses Formular startet keine Online-Suche. Die Angaben werden erst nach deiner Prüfung lokal gespeichert.';

  @override
  String get manualFoodReviewCurrentPackage =>
      'Ich habe Produktname, Barcode und Werte mit der aktuellen Packung abgeglichen.';

  @override
  String get manualFoodReviewRequired =>
      'Bestätige die Prüfung, um den lokalen Eintrag zu speichern.';

  @override
  String get manualFoodOnlineProductMetadataCleared =>
      'Produktname oder Barcode wurde geändert. Online-Packungs- und Allergenangaben werden nicht gespeichert.';

  @override
  String get manualFoodOnlineProductMetadataTitle =>
      'Gemeldete Online-Produktangaben';

  @override
  String manualFoodOnlineAllergenTags(Object tags) {
    return 'Gemeldete Allergene: $tags';
  }

  @override
  String manualFoodOnlineTraceTags(Object tags) {
    return 'Gemeldete Spurenhinweise: $tags';
  }

  @override
  String manualFoodOnlineIngredientAnalysisTags(Object tags) {
    return 'Gemeldete Zutatenanalyse: $tags';
  }

  @override
  String manualFoodOnlineSafetyCategories(Object tags) {
    return 'Gemeldete Lebensmittelkategorien: $tags';
  }

  @override
  String get manualFoodOnlineMetadataNotReported => 'Nicht angegeben';

  @override
  String get manualFoodOnlineAllergenDataIncomplete =>
      'Die Online-Quelle hat nicht beide Allergen- und Spurenfelder geliefert. Dieser Eintrag bleibt für die Allergieprüfung unklar.';

  @override
  String get manualFoodOnlineAllergenDataUnknownTerms =>
      'Einige gemeldete Allergen- oder Spurenbegriffe werden lokal nicht verstanden. Dieser Eintrag bleibt für die Allergieprüfung unklar.';

  @override
  String get manualFoodOnlineAllergenDataRequiresReview =>
      'Online-Daten allein zeigen nicht, dass keine Allergene aufgeführt sind. Prüfe diese Angaben an der aktuellen Packung.';

  @override
  String get manualFoodOnlineProductMetadataReview =>
      'Ich habe die gemeldeten Allergene, Spuren, Zutatenanalyse und Lebensmittelkategorien mit der aktuellen Packung abgeglichen.';

  @override
  String get manualFoodOnlineProductMetadataReviewRequired =>
      'Bestätige die Online-Produktangaben, um sie lokal zu speichern.';

  @override
  String manualFoodReportedServingQuantity(Object quantity) {
    return 'Gemeldete Portionsmenge: $quantity';
  }

  @override
  String get manualFoodServingLabelOptional => 'Portionsbezeichnung (optional)';

  @override
  String get manualFoodServingLabelHelper =>
      'Übernimm die Portionsangabe von der Packung, zum Beispiel \"1 Scheibe (30 g)\".';

  @override
  String get manualFoodServingQuantityOptional =>
      'Angegebene Portionsmenge (g/ml, optional)';

  @override
  String get manualFoodServingQuantityHelper =>
      'Trage die für diese Portion aufgedruckte Zahl ein. Bezeichnung und Menge werden zusammen gespeichert.';

  @override
  String get manualFoodServingBothRequired =>
      'Gib Portionsbezeichnung und angegebene Menge ein oder lasse beides leer.';

  @override
  String get manualFoodServingLabelInvalid =>
      'Verwende eine kurze, sichtbare Portionsangabe von der Packung.';

  @override
  String get manualFoodServingQuantityInvalid =>
      'Gib eine ausdrücklich auf der Portionsangabe genannte Grammmenge zwischen 0 und 5000 ein.';

  @override
  String manualFoodConfidenceStatement(Object confidence) {
    return 'Vertrauensstufe: $confidence. Ein Mahlzeiteneintrag entsteht erst nach einer separaten Bestätigung.';
  }

  @override
  String get manualFoodConfidenceManufacturer => 'Herstelleretikett';

  @override
  String get manualFoodConfidenceVerified => 'verifiziert';

  @override
  String get manualFoodConfidenceCommunity => 'Community-Angabe, lokal geprüft';

  @override
  String get manualFoodConfidenceEstimated => 'Schätzung';

  @override
  String get manualFoodConfidenceGeneric => 'allgemeiner Datenwert';

  @override
  String get manualFoodSourceManualLabel =>
      'Manuell übertragenes Herstelleretikett';

  @override
  String get manualFoodDuplicateBarcode =>
      'Dieser Barcode ist bereits gespeichert. Der vorhandene Eintrag wurde nicht ersetzt. Ändere den Barcode oder wähle den vorhandenen Eintrag.';

  @override
  String get manualFoodSaveFailed => 'Produkt konnte nicht gespeichert werden.';

  @override
  String get photoAiPayloadConsentTitle => 'Externe Payload bestätigen';

  @override
  String photoAiPayloadConsentDetail(Object kilobytes, Object characters) {
    return 'Gesendet werden:\\n\\n• dieses komprimierte Foto ($kilobytes KB)\\n• bis zu $characters Zeichen lokal erkannten OCR-Texts\\n• eine technische Extraktionsanweisung\\n\\nDer OCR-Text kann aus bis zu drei lokalen Etikettansichten zusammengeführt sein. Gesendet wird aber nur dieses primäre Foto; weitere Ansichten bleiben auf dem Gerät.\\n\\nNicht gesendet werden Profil, Medikamente, Gesundheitsdaten, frühere Mahlzeiten oder Gerätekennungen. Der konfigurierte Anbieter kann die Anfrage gemäß seinen eigenen Bedingungen verarbeiten.';
  }

  @override
  String get photoAiPayloadConsentDeny => 'Nicht senden';

  @override
  String get photoAiPayloadConsentApprove => 'Einmalig senden';

  @override
  String get photoLocalAiPayloadConsentTitle =>
      'Mit deinem lokalen Vision-Modell analysieren?';

  @override
  String photoLocalAiPayloadConsentDetail(Object kilobytes, Object characters) {
    return 'Nur an deine konfigurierte lokale Modelladresse werden gesendet:\\n\\n• dieses komprimierte Foto ($kilobytes KB)\\n• bis zu $characters Zeichen lokal erkannten OCR-Texts\\n• eine strukturierte Extraktionsanweisung\\n\\nCapi kontaktiert für diese Analyse keinen externen KI-Anbieter. Läuft das Modell auf einem anderen Gerät, wird die Payload über dein lokales Netzwerk übertragen; HTTP ist dabei nicht verschlüsselt und der Modellserver bestimmt eine mögliche Aufbewahrung.\\n\\nProfil, Medikamente, Gesundheitsdaten, frühere Mahlzeiten und Gerätekennungen werden nicht beigefügt.';
  }

  @override
  String get photoLocalAiPayloadConsentDeny => 'Abbrechen';

  @override
  String get photoLocalAiPayloadConsentApprove => 'Lokal analysieren';

  @override
  String get photoCaptureTitle => 'Lebensmittel fotografieren';

  @override
  String get photoCaptureLocalPrivacyNotice =>
      'Dieses Foto bleibt für Barcode- und Texterkennung im aktiven Erfassungsablauf. Ein konfiguriertes lokales oder externes Vision-Modell erhält es erst nach deiner separaten Bestätigung.';

  @override
  String get photoCaptureCamera => 'Kamera';

  @override
  String get photoCaptureGallery => 'Galerie';

  @override
  String get photoCaptureLiveLabelScan => 'Etikett live scannen';

  @override
  String get liveLabelScanTitle => 'Zutaten live scannen';

  @override
  String get liveLabelScanInstructions =>
      'Halte die Zutatenliste in den Rahmen. Erkannte Wörter werden live markiert; Text wird stabil, wenn mindestens 70 % der passenden Kamerabilder übereinstimmen. Tippe zum Nachfokussieren auf das Etikett. Die Erkennung bleibt auf diesem Gerät und ist keine Entwarnung.';

  @override
  String get liveLabelScanCameraUnavailable =>
      'Die Live-Kamera ist nicht verfügbar. Du kannst weiterhin ein Foto mit der Kamera oder aus der Galerie verwenden.';

  @override
  String liveLabelScanProgress(int frames, int lines) {
    return 'Geprüfte Bilder: $frames · stabile Zeilen: $lines';
  }

  @override
  String get liveLabelScanWaiting =>
      'Warte auf übereinstimmenden Text. Stabiler Text allein ist keine Entwarnung.';

  @override
  String get liveLabelScanIncomplete =>
      'Ein Teil des Textes ist stabil, aber der Scan ist unvollständig und kann keine Entwarnung geben.';

  @override
  String get liveLabelScanReady =>
      'Der Text ist für eine reine Etikettprüfung bereit; er ist keine Sicherheitszusage.';

  @override
  String get liveLabelScanEnd => 'Scan beenden';

  @override
  String liveLabelScanConflict(Object terms) {
    return 'Gefunden: $terms';
  }

  @override
  String get liveLabelScanClear =>
      'In diesem vollständigen Scan wurden keine passenden Zutaten gefunden.';

  @override
  String get liveLabelScanNoMatchSoFar =>
      'Bisher wurden keine passenden Zutaten gefunden. Scanne weiter – das ist noch keine Entwarnung.';

  @override
  String get liveLabelScanUnclear =>
      'Weiter scannen – dieses Etikett ist noch nicht eindeutig.';

  @override
  String get liveLabelScanNotConfigured =>
      'Richte zuerst ein Ernährungsprofil ein, bevor du Zutaten prüfst.';

  @override
  String photoCaptureBarcodeTitle(Object barcode) {
    return 'Barcode $barcode';
  }

  @override
  String get photoCaptureBarcodeCacheThenOptionalOnline =>
      'Zuerst wird im lokalen Katalog gesucht; danach kann eine freigegebene Open-Food-Facts-Abfrage folgen.';

  @override
  String get photoCaptureBarcodeLocalOnly =>
      'Es wird nur dein lokaler Lebensmittelkatalog durchsucht.';

  @override
  String get photoCaptureSearchBarcode => 'Barcode suchen';

  @override
  String photoCaptureLabelViews(int accepted, int maximum) {
    return 'Etikettansichten: $accepted/$maximum';
  }

  @override
  String get photoCaptureAddLabelView => 'Weitere Etikettansicht';

  @override
  String get photoCaptureOcrTextLabel =>
      'Lokal erkannter Text – bitte prüfen und korrigieren';

  @override
  String get photoCaptureSavingLabelReview =>
      'Etikettprüfung wird gespeichert…';

  @override
  String get photoCaptureSaveLabelReview => 'Etikettprüfung lokal speichern';

  @override
  String get photoCaptureSaveLabelReviewHint =>
      'Speichert nur OCR-Text und lokale Prüfung im verschlüsselten Prüfverlauf; es entsteht kein Lebensmittel oder Tagebucheintrag.';

  @override
  String get photoCaptureSaveCrossCheckedReview =>
      'Produkt- und Etikettprüfung lokal speichern';

  @override
  String get photoCaptureSaveCrossCheckedReviewHint =>
      'Speichert die aktuellen Produktdaten und das erfasste Etikett als eine lokale Prüfung. Das Ergebnis bleibt unklar, wenn sie abweichen oder du nicht bestätigst, dass die Zutaten von derselben physischen Packung wie der gescannte Barcode stammen.';

  @override
  String get photoCaptureLabelReviewUnavailable =>
      'Die lokale Prüfung wird geladen oder ist nicht verfügbar. Die Etikettprüfung wurde nicht gespeichert.';

  @override
  String photoCaptureNutrientCandidates(int count) {
    return 'Nährwertkandidaten vom Etikett ($count)';
  }

  @override
  String get photoCaptureNutrientCandidatesHint =>
      'Die Werte stammen aus dem OCR-Text. Prüfe das Originaletikett, bevor du ein Lebensmittel anlegst.';

  @override
  String get photoCaptureAnalyzeMeal => 'Foto mit Vision-Modell analysieren';

  @override
  String get photoCaptureAiDisabled =>
      'Konfiguriere in den Einstellungen ein lokales Vision-Modell wie Ollama oder LM Studio oder aktiviere einen externen KI-Anbieter. Foto und lokaler OCR-Text werden erst nach deiner Bestätigung gesendet.';

  @override
  String get photoCaptureAiNeedsPhoto =>
      'Ein Live-Etikettscan bleibt auf diesem Gerät und kann nicht für die Mahlzeit-Bildanalyse verwendet werden.';

  @override
  String get photoCaptureAiCandidates => 'KI-Kandidaten';

  @override
  String photoCaptureEstimateDetails(int minimum, int maximum, int confidence) {
    return 'Schätzung: $minimum–$maximum g · Vertrauen: $confidence%';
  }

  @override
  String get photoCaptureConfirmFoods => 'Lebensmittel bestätigen';

  @override
  String get photoCaptureMaximumLabelViewsReached =>
      'Es sind bereits drei Etikettansichten erfasst. Prüfe das Originaletikett.';

  @override
  String get photoCaptureImageInvalid =>
      'Das ausgewählte Bild ist leer oder größer als 8 MB.';

  @override
  String get photoCaptureOcrTextTooLong =>
      'Diese Ansicht enthält zu viel OCR-Text. Bitte näher und nur das Etikett fotografieren.';

  @override
  String get photoCaptureOcrNoText =>
      'Auf dieser Ansicht wurde kein Text erkannt. Bitte das Etikett direkt prüfen oder erneut fotografieren.';

  @override
  String get photoCaptureRecognitionFailed =>
      'Lokale Bilderkennung fehlgeschlagen. Du kannst ein anderes Foto wählen.';

  @override
  String get photoCaptureBarcodeNotFound =>
      'Kein Produkt gefunden. Bitte Etikett prüfen.';

  @override
  String get photoCaptureBarcodeLookupFailed =>
      'Barcode-Abfrage fehlgeschlagen.';

  @override
  String get photoCaptureLabelTextInvalid =>
      'Der Etiketttext ist nicht speicherbar. Bitte sichtbaren Text prüfen.';

  @override
  String get photoCaptureSaveLabelReviewTitle => 'Etikettprüfung speichern?';

  @override
  String get photoCaptureSaveLabelReviewDetail =>
      'Gespeichert werden der aktuell angezeigte lokale Etiketttext und diese Textprüfung im verschlüsselten Prüfverlauf. Es wird kein Lebensmittel und kein Tagebucheintrag erstellt. Der Eintrag kann später einzeln oder vollständig gelöscht werden.';

  @override
  String get photoCaptureSaveCrossCheckedReviewTitle =>
      'Produkt- und Etikettprüfung speichern?';

  @override
  String get photoCaptureSaveCrossCheckedReviewDetail =>
      'Dies speichert aktuelle Produktdaten und erfasstes Etikett als eine lokale Prüfung. Das Ergebnis bleibt unklar, wenn sie abweichen oder du nicht bestätigst, dass die Zutaten von derselben physischen Packung wie der gescannte Barcode stammen.';

  @override
  String get photoCaptureDoNotSave => 'Nicht speichern';

  @override
  String get photoCaptureLabelReviewSaved =>
      'Etikettprüfung lokal gespeichert. Es wurde kein Tagebucheintrag angelegt.';

  @override
  String get photoCaptureCrossCheckedReviewSaved =>
      'Produkt- und Etikettprüfung lokal gespeichert.';

  @override
  String get photoCaptureLabelReviewSaveFailed =>
      'Etikettprüfung konnte nicht gespeichert werden.';

  @override
  String get photoCaptureAnalysisFailed =>
      'Analyse fehlgeschlagen. Endpunkt, Modell, Schlüssel und Netzwerk prüfen.';

  @override
  String get photoCaptureSafetyConflictTitle =>
      'Profilrelevanter Hinweis im OCR-Text';

  @override
  String get photoCaptureSafetyConflictTraceDetail =>
      'Ein möglicher Spurenhinweis wurde erkannt. Bitte das Etikett kontrollieren.';

  @override
  String get photoCaptureSafetyConflictDetail =>
      'Ein profilrelevanter Begriff wurde erkannt. Bitte das Etikett kontrollieren.';

  @override
  String get photoCaptureSafetyProfileNotConfiguredTitle =>
      'Kein Einkaufsprofil eingerichtet';

  @override
  String get photoCaptureSafetyProfileNotConfiguredDetail =>
      'Lege Allergien, Unverträglichkeiten oder Ernährungsprofile an, um OCR-Hinweise einzuordnen.';

  @override
  String get photoCaptureSafetyUnclearTitle =>
      'OCR-Text nicht ausreichend für Entwarnung';

  @override
  String get photoCaptureSafetyUnclearDetail =>
      'Kein passender Begriff erkannt. Ein Foto kann aber unvollständig oder falsch gelesen sein; daher gibt es keine grüne Freigabe.';

  @override
  String get photoCaptureOcrGuidanceNoText =>
      'Kein lesbarer OCR-Text. Prüfe das Etikett direkt oder fotografiere es erneut.';

  @override
  String photoCaptureOcrGuidanceOneView(int maximum) {
    return '1 von $maximum Ansichten. Eine weitere Ansicht kann verdeckten Text zeigen; sie ist keine Entwarnung.';
  }

  @override
  String photoCaptureOcrGuidancePartialViews(int accepted, int maximum) {
    return '$accepted von $maximum Ansichten. Der Text bleibt unbestätigtes OCR und keine Entwarnung.';
  }

  @override
  String photoCaptureOcrGuidanceFullViews(int maximum) {
    return '$maximum von $maximum Ansichten. Der Text bleibt unbestätigtes OCR und keine Entwarnung.';
  }

  @override
  String photoCaptureOcrCharacterLimit(int maximum) {
    return 'Der sichtbare OCR-Text ist auf $maximum Zeichen begrenzt; prüfe das Originaletikett.';
  }

  @override
  String get photoCaptureOcrNoLiveProof =>
      'Dieser Text wurde nicht als vollständiger Live-Scan erfasst. Er kann keine Entwarnung geben.';

  @override
  String get photoCaptureOcrTextChanged =>
      'Der angezeigte Text wurde nach dem Scan geändert. Scanne das Etikett erneut, ohne den Text zu bearbeiten.';

  @override
  String get photoCaptureOcrMissingIngredientStart =>
      'Die Überschrift „Zutaten“ wurde nicht gelesen. Erfasse Überschrift und Liste zusammen.';

  @override
  String get photoCaptureOcrMissingIngredientEnd =>
      'Das Ende der Zutatenliste wurde nicht gelesen. Erfasse die vollständige Liste bis zum nächsten Abschnitt.';

  @override
  String get photoCaptureOcrNeedSteadierScan =>
      'Der Zutatentext war nicht über genügend Bilder stabil. Halte die Packung ruhig und scanne erneut.';

  @override
  String get photoCaptureOcrDisconnectedFrames =>
      'Der Scan wurde unterbrochen oder wechselte das Etikett. Starte einen neuen Scan eines Produkts.';

  @override
  String get photoCaptureOcrAmbiguousAllergenTerm =>
      'Ein Wort könnte ein falsch erkannter Allergenbegriff sein. Prüfe das Originaletikett.';

  @override
  String get photoCaptureOcrEditedText =>
      'Bearbeiteter Text kann keine Entwarnung geben. Scanne das Etikett erneut, ohne ihn zu bearbeiten.';

  @override
  String get photoCaptureOcrTooManyViews =>
      'Zu viele Etikettansichten wurden kombiniert. Starte einen neuen Scan eines Produkts.';

  @override
  String get photoCaptureOcrLineLimit =>
      'Der Scan hat sein Zeilenlimit erreicht. Prüfe das Originaletikett oder scanne weniger Zeilen gleichzeitig.';

  @override
  String get photoMealReviewTitle => 'Mahlzeit bestätigen';

  @override
  String get photoMealReviewInstructions =>
      'Die KI-Kandidaten sind nur Hinweise. Nimm nur passende Kandidaten auf, suche das lokale Lebensmittel selbst aus und prüfe die Menge. Erst danach wird gespeichert.';

  @override
  String photoMealModelRange(Object minimum, Object maximum) {
    return 'Modellbereich: $minimum–$maximum g. Nicht zugeordnet.';
  }

  @override
  String get photoMealCopyCandidateToSearch =>
      'KI-Begriff nur als Suchtext übernehmen';

  @override
  String get photoMealLocalFoodSearch => 'Lokales Lebensmittel suchen';

  @override
  String get photoMealLocalFoodSearchHint => 'Mindestens 2 Zeichen';

  @override
  String get photoMealLocalFoodSearchHelper =>
      'Durchsucht nur deinen lokalen Lebensmittelkatalog.';

  @override
  String get photoMealSelectToMap =>
      'Zum Zuordnen zuerst bewusst aufnehmen auswählen.';

  @override
  String get photoMealConfirmedAmount => 'Bestätigte Menge (g)';

  @override
  String get photoMealConfirmedAmountHint =>
      'Gramm selbst eintragen. Für ml eine geprüfte passende Grammmenge verwenden.';

  @override
  String get photoMealSaveAction => 'Bestätigt speichern';

  @override
  String get photoMealInvalidCandidates =>
      'Für alle eingeschlossenen Kandidaten Lebensmittel und plausible Menge angeben.';

  @override
  String get photoMealNoCandidates =>
      'Wähle mindestens einen Kandidaten bewusst aus und ordne ein lokales Lebensmittel zu.';

  @override
  String get photoMealConfirmedLabel => 'Bestätigte Foto-Mahlzeit';

  @override
  String get photoMealSaveFailed => 'Mahlzeit konnte nicht gespeichert werden.';

  @override
  String get photoMealNoLocalFoodSelected =>
      'Noch kein lokales Lebensmittel ausgewählt.';

  @override
  String photoMealSelectedFood(Object food) {
    return 'Ausgewählt: $food';
  }

  @override
  String get photoMealLocalSearchUnavailable =>
      'Lokale Suche nicht verfügbar. Versuche es erneut.';

  @override
  String foodEnergyPer100g(Object energy) {
    return '$energy kcal je 100 g';
  }

  @override
  String get nutritionToolsTitle => 'Rezepte & Vorrat';

  @override
  String get nutritionToolsWeeklyPlan => 'Wochenplan';

  @override
  String get nutritionToolsNoWeeklyPlanTeaser =>
      'Sobald ein sicher nutzbares eigenes Rezept gespeichert ist, erscheint hier ein lokaler Entwurf.';

  @override
  String get nutritionToolsWeeklyPlanTeaser =>
      'Ein unverbindlicher Entwurf mit einer Portion pro Tag. Er erfasst keine Mahlzeit und fügt nichts automatisch zur Einkaufsliste hinzu.';

  @override
  String get nutritionToolsPlanHint => 'Hinweis';

  @override
  String get nutritionToolsViewSevenDays => '7 Tage ansehen';

  @override
  String get nutritionToolsSuitableRecipes => 'Passende eigene Rezepte';

  @override
  String get nutritionSuggestionWhy => 'Darum passt es';

  @override
  String nutritionSuggestionProtein(Object amount) {
    return '$amount g Protein pro Portion';
  }

  @override
  String nutritionSuggestionFiber(Object amount) {
    return '$amount g Ballaststoffe pro Portion';
  }

  @override
  String nutritionSuggestionPantry(Object amount) {
    return '$amount% bereits im Vorrat';
  }

  @override
  String get nutritionSuggestionSavedRecipe =>
      'Ein von dir gespeichertes Rezept';

  @override
  String get nutritionSuggestionReviewNotice =>
      'Rezepte mit dokumentierten Lebensmittelkonflikten werden ausgeblendet. Rezept und aktuelles Etikett vor dem Essen prüfen.';

  @override
  String get nutritionToolsIncompleteNutritionRanking =>
      'Tagesnährwerte sind unvollständig; Protein-, Ballaststoff- und Kalorienwerte bestimmen diese Reihenfolge nicht.';

  @override
  String get nutritionToolsDietaryCompatibilityCheck =>
      'Ernährungsform und Zutatenverträglichkeit vor Auswahl erneut prüfen.';

  @override
  String get nutritionToolsShoppingList => 'Liste';

  @override
  String get nutritionToolsLog => 'Erfassen';

  @override
  String get nutritionToolsRecipes => 'Eigene Rezepte';

  @override
  String get nutritionToolsRecipe => 'Rezept';

  @override
  String get nutritionToolsNoRecipes => 'Noch kein lokales Rezept gespeichert.';

  @override
  String nutritionToolsRecipeSummary(
    int ingredients,
    int servings,
    int minutes,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      ingredients,
      locale: localeName,
      other: '$ingredients Zutaten',
      one: '1 Zutat',
    );
    String _temp1 = intl.Intl.pluralLogic(
      servings,
      locale: localeName,
      other: '$servings Portionen',
      one: '1 Portion',
    );
    return '$_temp0 · $_temp1 · $minutes Min.';
  }

  @override
  String get nutritionToolsRecordOneServing => 'Eine Portion erfassen';

  @override
  String get nutritionToolsDeleteRecipe => 'Rezept löschen';

  @override
  String get nutritionToolsPantry => 'Vorrat';

  @override
  String get nutritionToolsStock => 'Bestand';

  @override
  String get nutritionToolsNoPantry => 'Noch kein lokaler Vorrat erfasst.';

  @override
  String nutritionToolsPantryAmount(Object grams) {
    return '$grams g';
  }

  @override
  String nutritionToolsPantryAmountWithExpiry(Object grams, Object date) {
    return '$grams g · bis $date';
  }

  @override
  String get nutritionToolsDeletePantry => 'Vorrat löschen';

  @override
  String get nutritionToolsPantryFootnote =>
      'Vorräte werden nicht automatisch durch Mahlzeiten reduziert. So vermeidet Capi falsche Bestände; jede Änderung bleibt eine bewusste Bestätigung.';

  @override
  String get nutritionToolsRecipeLogFailed =>
      'Rezept konnte nicht erfasst werden.';

  @override
  String get nutritionToolsNoWeeklyPlanTitle => 'Kein Wochenplan verfügbar';

  @override
  String get nutritionToolsNoWeeklyPlanDetails =>
      'Speichere mindestens ein eigenes Rezept mit vollständigen, zu deinem Profil passenden Zutaten. Bei ungeklärten Angaben oder wichtigen Sicherheitsmeldungen bleibt der Entwurf leer.';

  @override
  String get nutritionToolsSevenDayDraft => '7-Tage-Entwurf';

  @override
  String get nutritionToolsWeeklyPlanDetails =>
      'Eine Portion pro Tag als Planungshilfe. Auswahl, Zubereitung und Erfassen bleiben deine Entscheidung.';

  @override
  String nutritionToolsPlanDaySummary(
    Object recipe,
    int minutes,
    int coverage,
  ) {
    return '$recipe · $minutes Min. · $coverage % im Vorrat';
  }

  @override
  String get nutritionToolsListForPlan => 'Liste für Entwurf';

  @override
  String get nutritionToolsSaveRecipe => 'Rezept speichern';

  @override
  String get nutritionToolsRecipeName => 'Rezeptname';

  @override
  String get nutritionToolsServings => 'Portionen';

  @override
  String get nutritionToolsPreparationMinutes => 'Zubereitung (Min.)';

  @override
  String get nutritionToolsSearchLocalIngredient => 'Zutat lokal suchen';

  @override
  String get nutritionToolsAmountGramsMilliliters => 'Menge (g/ml)';

  @override
  String get nutritionToolsRemoveIngredient => 'Zutat entfernen';

  @override
  String get nutritionToolsAddIngredient => 'Zutat hinzufügen';

  @override
  String get nutritionToolsNotesOptional => 'Notiz (optional)';

  @override
  String get nutritionToolsRecipeItemsInvalid =>
      'Bitte alle Zutaten und Mengen prüfen.';

  @override
  String get nutritionToolsRecipeDetailsInvalid =>
      'Name, Portionen und Zubereitungszeit prüfen.';

  @override
  String get nutritionToolsRecipeSaveFailed =>
      'Rezept konnte nicht gespeichert werden.';

  @override
  String get nutritionToolsRecordPantry => 'Vorrat erfassen';

  @override
  String get nutritionToolsSearchLocalFood => 'Lebensmittel lokal suchen';

  @override
  String get nutritionToolsPantryAmountGramsMilliliters => 'Bestand (g/ml)';

  @override
  String get nutritionToolsExpiryOptional => 'Mindestdatum optional';

  @override
  String get nutritionToolsPantryInvalid =>
      'Bitte Lebensmittel und Bestand prüfen.';

  @override
  String get nutritionToolsPantrySaveFailed =>
      'Vorrat konnte nicht gespeichert werden.';

  @override
  String nutritionToolsLocalSearchSemantics(Object label) {
    return '$label. Nur lokale Suche.';
  }

  @override
  String get nutritionToolsLocalSearchHint => 'Mindestens 2 Zeichen';

  @override
  String get nutritionToolsLocalSearchHelper =>
      'Sucht nur auf diesem Gerät. Keine Online-Suche oder Datenübertragung.';

  @override
  String get nutritionToolsNoFoodSelected =>
      'Noch kein Lebensmittel ausgewählt.';

  @override
  String get nutritionToolsSelectedFromLocalCatalog =>
      'Ausgewählt aus dem lokalen Katalog';

  @override
  String get nutritionToolsClearSelection => 'Auswahl aufheben';

  @override
  String get nutritionToolsLocalSearchMinimum =>
      'Tippe mindestens zwei Zeichen, um lokal zu suchen.';

  @override
  String get nutritionToolsLocalSearchUnavailable =>
      'Die lokale Suche ist gerade nicht verfügbar. Bitte versuche es erneut.';

  @override
  String get nutritionToolsNoLocalResults =>
      'Keine lokalen Treffer. Dieser Dialog startet keine Online-Suche.';

  @override
  String get nutritionToolsShoppingListTitle => 'Einkaufsliste';

  @override
  String get nutritionToolsShoppingListEmpty =>
      'Für die vorgeschlagenen Rezepte fehlen keine Vorräte.';

  @override
  String get nutritionToolsShoppingListDetails =>
      'Die Liste ist die Summe der vorgeschlagenen Einzelportionen minus deiner bestätigten Vorräte. „Gekauft“ erhöht den Vorrat nur nach deiner Bestätigung.';

  @override
  String nutritionToolsShoppingListItem(Object missing, Object available) {
    return '$missing g fehlen · $available g im Vorrat';
  }

  @override
  String nutritionToolsShoppingListItemNoPantry(Object missing) {
    return '$missing g fehlen';
  }

  @override
  String get nutritionToolsPantryUpdateFailed =>
      'Vorrat konnte nicht aktualisiert werden.';

  @override
  String get nutritionDiaryPlanning => 'Planung';

  @override
  String get nutritionNutrientCarbohydrates => 'Kohlenhydrate';

  @override
  String get nutritionNutrientFat => 'Fett';

  @override
  String get nutritionNutrientEnergy => 'Energie';

  @override
  String get nutritionMicronutrientsFourteenDays =>
      'Mikronährstoffe über 14 Tage';

  @override
  String get nutritionMicronutrientsNoConfirmedData =>
      'Noch keine bestätigten Mikronährstoffdaten';

  @override
  String nutritionMicronutrientsWithSourceValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Nährstoffe mit Quellenwerten',
      one: '1 Nährstoff mit Quellenwerten',
    );
    return '$_temp0';
  }

  @override
  String get nutritionMicronutrientsMissingLabelValues =>
      'Fehlende Etikettwerte werden nicht als null angenommen. Erfasse Herstellerwerte, bevor ein Trend angezeigt wird.';

  @override
  String nutritionMicronutrientDailyValue(Object value, Object unit) {
    return '$value $unit/Tag';
  }

  @override
  String get nutritionMicronutrientSourceAverageNotice =>
      'Dies ist ein Quellenmittelwert, keine Diagnose. Ohne persönliche fachliche Zielwerte wird kein Mangel behauptet.';

  @override
  String get nutritionTodayMeals => 'Heutige Mahlzeiten';

  @override
  String get nutritionMealDiaryTitle => 'Mahlzeitentagebuch';

  @override
  String get nutritionMealDiaryPreviousDay => 'Vorheriger Tag';

  @override
  String get nutritionMealDiaryNextDay => 'Nächster Tag';

  @override
  String get nutritionMealDiaryLocalDateHelp =>
      'Mahlzeiten werden für den ausgewählten lokalen Kalendertag angezeigt.';

  @override
  String get nutritionMealDiaryLoadFailed =>
      'Mahlzeiten für diesen Tag konnten nicht geladen werden.';

  @override
  String get nutritionMealDiaryNoMeals =>
      'Für diesen Tag sind keine bestätigten Mahlzeiten erfasst.';

  @override
  String get nutritionCopyYesterdayTooltip =>
      'Nicht vorhandene Mahlzeiten von gestern übernehmen';

  @override
  String get nutritionNoConfirmedMeals =>
      'Noch keine bestätigte Mahlzeit erfasst.';

  @override
  String nutritionMealItemDetails(int grams, Object source) {
    return '$grams g · Quelle: $source';
  }

  @override
  String get nutritionMealSlotUnassigned => 'Ohne Slot';

  @override
  String get nutritionDeleteMeal => 'Mahlzeit löschen';

  @override
  String get nutritionDeleteMealQuestion => 'Mahlzeit löschen?';

  @override
  String get nutritionDeleteMealDetails =>
      'Der Eintrag wird entfernt und Tages- sowie Wochenwerte werden neu berechnet.';

  @override
  String get nutritionCopyYesterdayNoNewMeals =>
      'Keine neuen Mahlzeiten von gestern gefunden.';

  @override
  String nutritionCopyYesterdaySuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Mahlzeiten von gestern übernommen.',
      one: '1 Mahlzeit von gestern übernommen.',
    );
    return '$_temp0';
  }

  @override
  String get nutritionCopyYesterdayFailed =>
      'Mahlzeiten konnten nicht übernommen werden.';

  @override
  String get nutritionDayTypeTitle => 'Heutige Energieansicht';

  @override
  String get nutritionDayTypeRegular => 'Basis';

  @override
  String get nutritionDayTypeTraining => 'Training';

  @override
  String get nutritionDayTypeRest => 'Ruhe';

  @override
  String get nutritionDayTypeExplanation =>
      'Gilt nur für heute und ändert weder deine Mahlzeiten noch deinen Grundwert.';

  @override
  String get mealAddTitle => 'Mahlzeit erfassen';

  @override
  String get mealEditTitle => 'Mahlzeit bearbeiten';

  @override
  String get mealDescriptionLabel => 'Produkt oder Mahlzeit suchen';

  @override
  String get mealDescriptionHint => 'z. B. Dr. Schär Kaisersemmeln';

  @override
  String get mealCapturePhotoAction => 'Foto oder Etikett';

  @override
  String get mealStopDictation => 'Spracheingabe beenden';

  @override
  String get mealSpeechStarting => 'Spracherkennung wird gestartet';

  @override
  String get mealDictateLocally => 'Lokal diktieren';

  @override
  String get mealRecognizeDescriptionAction =>
      'Lebensmittel aus Text hinzufügen';

  @override
  String get mealRecognizeDescriptionEmpty =>
      'Gib vor dem Erkennen eine Lebensmittelbeschreibung ein.';

  @override
  String get mealParsedHeading => 'Erkannte Vorschläge';

  @override
  String get mealParsedSafetyNotice =>
      'Nichts wird automatisch hinzugefügt. Wähle jeden Eintrag bewusst aus und prüfe die Menge darunter.';

  @override
  String get mealSelectedFoodsHeading => 'Ausgewählte Lebensmittel';

  @override
  String get mealFrequentlyUsed => 'Häufig verwendet';

  @override
  String get mealQuickAdd => 'Schnell hinzufügen';

  @override
  String mealRecentCompleteMealDetails(int count) {
    return '$count Lebensmittel · zum Bearbeiten antippen';
  }

  @override
  String get mealLabelOptional => 'Bezeichnung (optional)';

  @override
  String get mealDetailsOptional => 'Mahlzeitendetails (optional)';

  @override
  String get mealSlotLabel => 'Mahlzeit-Slot';

  @override
  String get mealRecordedAtLabel => 'Wann hast du diese Mahlzeit gegessen?';

  @override
  String get mealRecordedAtHelp =>
      'Wähle Datum und Uhrzeit, zu denen du die Mahlzeit gegessen hast. Mahlzeiten können nicht in der Zukunft liegen.';

  @override
  String get mealRecordedAtFutureError =>
      'Wähle ein Datum und eine Uhrzeit, die nicht in der Zukunft liegen.';

  @override
  String get mealConfirm => 'Bestätigen';

  @override
  String get mealSaveChanges => 'Änderungen speichern';

  @override
  String get mealEditAction => 'Bearbeiten';

  @override
  String get quickNutritionAction => 'Bekannte Summen';

  @override
  String get quickNutritionAddTitle => 'Bekannte Nährwertsummen erfassen';

  @override
  String get quickNutritionEditTitle => 'Bekannte Nährwertsummen bearbeiten';

  @override
  String get quickNutritionDialogSemanticLabel =>
      'Eintrag mit bekannten Nährwertsummen';

  @override
  String get quickNutritionIntro =>
      'Trage nur Kalorien- und Makronährstoffsummen ein, die du kennst. Lass ein Feld leer, wenn der Wert unbekannt ist.';

  @override
  String get quickNutritionAdditiveNotice =>
      'Diese Werte werden zum Tagebuch addiert. Trage keine Summen ein, die bereits durch dokumentierte Lebensmittel enthalten sind.';

  @override
  String get quickNutritionUnknownDataNotice =>
      'Für diesen Eintrag sind keine Lebensmittel, Zutaten, Ballaststoffe, Mikronährstoffe, Allergeninformationen oder Medikament-Lebensmittel-Prüfung dokumentiert.';

  @override
  String get quickNutritionPartialDataNotice =>
      'Nur eingetragene Kalorien- und Makronährstoffsummen werden gezählt. Leere Werte und alle lebensmittelbezogenen Daten bleiben unbekannt.';

  @override
  String get quickNutritionEntryTitle => 'Bekannte Nährwertsummen';

  @override
  String get nutritionDiaryQuickNutritionRecordedTotal =>
      'Dokumentierte bekannte Summe';

  @override
  String get todayQuickNutritionRecordedTotal => 'Bekannte Nährwertsumme';

  @override
  String get quickNutritionEnergyLabel => 'Energie (kcal)';

  @override
  String get quickNutritionProteinLabel => 'Protein (g)';

  @override
  String get quickNutritionCarbsLabel => 'Kohlenhydrate (g)';

  @override
  String get quickNutritionFatLabel => 'Fett (g)';

  @override
  String get quickNutritionValuesRequired =>
      'Gib mindestens eine bekannte Summe größer als null ein.';

  @override
  String get quickNutritionValueInvalid =>
      'Gib endliche, nicht negative Werte innerhalb der zulässigen Grenzen ein.';

  @override
  String get quickNutritionSaveFailed =>
      'Die bekannten Nährwertsummen konnten nicht gespeichert werden. Prüfe die Werte und versuche es erneut.';

  @override
  String get quickNutritionReviewSemanticLabel =>
      'Prüfung der Grenzen bekannter Nährwertsummen';

  @override
  String get quickNutritionReviewTitle => 'Grenzen bekannter Summen prüfen';

  @override
  String get quickNutritionReviewBoundary =>
      'Diese exakten Summen können gespeichert werden, aber Zutaten, Allergene, Lebensmittelkategorien, Ballaststoffe, Mikronährstoffe und Medikament-Lebensmittel-Verträglichkeit bleiben unbekannt.';

  @override
  String get quickNutritionAcknowledgementTitle =>
      'Ich verstehe, dass diese Summen keine Lebensmittel identifizieren und keine Medikament-Lebensmittel-Verträglichkeit belegen.';

  @override
  String get quickNutritionAcknowledgementSubtitle =>
      'Speichere nur die in diesem Eintrag gezeigten exakten Summen. Bei geändertem Wert, Datum, Slot, Bezeichnung oder Profil ist eine neue Prüfung nötig.';

  @override
  String get quickNutritionReviewChanged =>
      'Die Summen, Tagebuchdetails oder das Profil haben sich geändert. Prüfe die Einschränkung erneut.';

  @override
  String get quickNutritionProfileUnavailableTitle => 'Profil nicht verfügbar';

  @override
  String get quickNutritionProfileUnavailableDetail =>
      'Bekannte Nährwertsummen können erst gespeichert werden, wenn das aktuelle lokale Profil für diese Einschränkungsprüfung verfügbar ist.';

  @override
  String get quickNutritionDeleteAction => 'Bekannte Summen löschen';

  @override
  String get quickNutritionDeleteQuestion =>
      'Diese bekannten Nährwertsummen löschen?';

  @override
  String get quickNutritionDeleteDetails =>
      'Dieser lokale Summeneintrag wird dauerhaft entfernt. Er entfernt keinen Lebensmitteleintrag.';

  @override
  String get quickNutritionInvalidEditTarget =>
      'Dieser Editor ist nur für einen Eintrag mit bekannten Nährwertsummen verfügbar.';

  @override
  String healthReportQuickNutritionLimitation(int count) {
    return '$count Einträge mit bekannten Nährwertsummen enthalten keine lebensmittelbezogenen Details. Zutaten, Ballaststoffe, Mikronährstoffe, Allergeninformationen und Medikament-Lebensmittel-Verträglichkeit bleiben unbekannt.';
  }

  @override
  String trendLimitationQuickNutritionTotals(int count) {
    return 'Trendwerte enthalten $count Einträge mit bekannten Nährwertsummen ohne lebensmittelbezogene Details. Kalorien- und Makronährstoffvollständigkeit entsprechend einordnen.';
  }

  @override
  String mealParsedCandidateDetails(Object grams, int confidence) {
    return '$grams g · $confidence% Erkennungssicherheit';
  }

  @override
  String mealParsedPackageServingDefault(Object label) {
    return 'Packungsportion vorausgefüllt: $label. Ändere sie, wenn du eine andere Menge gegessen hast.';
  }

  @override
  String get mealAmountGrams => 'Menge (g)';

  @override
  String get mealAmountGramsHelper =>
      'Nur Gramm eingeben. Für eine Menge in ml brauchst du eine geprüfte passende Grammmenge.';

  @override
  String get mealAmountGramsConfirmationHelp =>
      'Bestätige eine geprüfte Grammmenge. Eine Menge in ml wird nicht automatisch umgerechnet.';

  @override
  String mealLastUsedAmountHint(Object amount) {
    return 'Zuletzt verwendet: $amount g. Du kannst die Menge ändern.';
  }

  @override
  String mealQuickChoiceLastAmount(Object food, Object amount) {
    return '$food · zuletzt: $amount g';
  }

  @override
  String get mealPersonalNamesAction => 'Eigene Namen';

  @override
  String mealItemMoreActions(Object food) {
    return 'Weitere Aktionen für $food';
  }

  @override
  String mealPersonalNamesTitle(Object food) {
    return 'Eigene Namen für $food';
  }

  @override
  String mealPersonalNamesCanonicalFood(Object food) {
    return 'Lebensmittel: $food';
  }

  @override
  String mealPersonalNamesSource(Object source) {
    return 'Quelle: $source';
  }

  @override
  String get mealPersonalNamesHelp =>
      'Eigene Namen helfen nur, dieses Lebensmittel auf diesem Gerät zu finden. Sie ändern weder Produktname, Nährwerte, Quelle noch gespeicherte Mahlzeiten.';

  @override
  String get mealPersonalNamesInputLabel => 'Eigenen Namen hinzufügen';

  @override
  String get mealPersonalNamesInputHint => 'z. B. Frühstückshafer';

  @override
  String get mealPersonalNamesAdd => 'Namen hinzufügen';

  @override
  String get mealPersonalNamesEmpty => 'Noch keine eigenen Namen.';

  @override
  String get mealPersonalNamesInvalid =>
      'Gib einen sicheren eigenen Namen mit mindestens 2 suchbaren Zeichen sowie höchstens 120 Zeichen und 12 Wörtern ein.';

  @override
  String mealPersonalNamesLimitReached(int count) {
    return 'Du kannst höchstens $count eigene Namen für dieses Lebensmittel speichern.';
  }

  @override
  String mealPersonalNamesRemoveTooltip(Object alias) {
    return 'Eigenen Namen $alias entfernen';
  }

  @override
  String get mealPersonalNamesRetry => 'Erneut versuchen';

  @override
  String get mealPersonalNamesLoadFailed =>
      'Eigene Namen konnten nicht geladen werden.';

  @override
  String get mealPersonalNamesSaveFailed =>
      'Der eigene Name konnte nicht gespeichert werden. Prüfe das ausgewählte Lebensmittel und versuche es erneut.';

  @override
  String get mealPersonalNamesDeleteFailed =>
      'Der eigene Name konnte nicht entfernt werden. Bitte versuche es erneut.';

  @override
  String get mealFavoriteRemove => 'Aus Favoriten entfernen';

  @override
  String get mealFavoriteAdd => 'Zu Favoriten hinzufügen';

  @override
  String mealRemoveFoodTooltip(Object food) {
    return '$food entfernen';
  }

  @override
  String mealOfflineResultSource(Object source) {
    return 'Auf diesem Gerät · $source';
  }

  @override
  String get mealOfflineSearchUnavailable =>
      'Treffer auf diesem Gerät sind gerade nicht verfügbar.';

  @override
  String get mealOnlineSearchUnavailable =>
      'Online-Treffer können gerade nicht aktualisiert werden. Die Suche auf diesem Gerät funktioniert weiterhin.';

  @override
  String get mealOnlineSearchNotEnabled =>
      'Online-Treffer wurden nicht aktiviert. Die Suche auf diesem Gerät funktioniert weiterhin.';

  @override
  String get mealSearchEmpty =>
      'Kein passendes Lebensmittel gefunden. Versuche einen kürzeren Namen oder scanne die Verpackung.';

  @override
  String get mealUnsafeText =>
      'Der Text enthält nicht sichtbare Steuerzeichen. Bitte formuliere die Mahlzeit neu.';

  @override
  String get mealParseNoMatch =>
      'Nicht eindeutig erkannt. Bitte strukturiert auswählen.';

  @override
  String get mealParseUnavailable =>
      'Die lokale Lebensmittelsuche ist gerade nicht verfügbar. Bitte versuche es erneut oder wähle strukturiert aus.';

  @override
  String mealParseTooManyItems(int count) {
    return 'Du kannst höchstens $count Lebensmittel gleichzeitig auflösen. Teile die Liste in kleinere Gruppen.';
  }

  @override
  String mealServingPreset(Object label) {
    return 'Portion: $label';
  }

  @override
  String mealStandardAmount(Object amount) {
    return '$amount g';
  }

  @override
  String get mealSlotBreakfast => 'Frühstück';

  @override
  String get mealSlotLunch => 'Mittagessen';

  @override
  String get mealSlotDinner => 'Abendessen';

  @override
  String get mealSlotSnacks => 'Snacks';

  @override
  String get mealSlotOther => 'Sonstiges';

  @override
  String get openFoodFactsTextSearchSource =>
      'Open Food Facts (Community-Daten)';

  @override
  String get openFoodFactsTextSearchRegionDisclosure =>
      'Open Food Facts ist eine weltweite Community-Datenbank; Produktetiketten und Verfügbarkeit können je nach Land oder Region abweichen.';

  @override
  String get openFoodFactsTextSearchUncertaintyNote =>
      'Community-Angaben können unvollständig oder veraltet sein. Prüfe vor dem Speichern die aktuelle Packungsangabe.';

  @override
  String openFoodFactsTextSearchReviewedSource(Object source) {
    return '$source; lokal geprüft';
  }

  @override
  String get openFoodFactsTextSearchReviewMissingNutrients =>
      'Fehlende Nährwerte bleiben absichtlich leer. Übertrage sie von der aktuellen Packungsangabe und bestätige die Prüfung, bevor du lokal speicherst.';

  @override
  String get openFoodFactsTextSearchIdentityUnverified =>
      'Die Produktidentität dieses Treffers konnte nicht bestätigt werden. Barcode, Packungsdetails und Sicherheitsmetadaten werden nicht gespeichert; bitte selbst mit der aktuellen Verpackung vergleichen.';

  @override
  String get manualFoodNameHelper =>
      'Nutze den Namen auf der aktuellen Packung.';

  @override
  String manualFoodValueRequired(int maximum) {
    return 'Etikettwert zwischen 0 und $maximum erforderlich';
  }

  @override
  String get manualFoodNameRequired => 'Produktname erforderlich.';

  @override
  String get manualFoodNameTooLong =>
      'Der Produktname darf höchstens 200 Zeichen enthalten.';

  @override
  String get manualFoodNameUnsafeText =>
      'Produktname enthält nicht sichtbare Steuerzeichen';

  @override
  String get manualFoodProductName => 'Produktname';

  @override
  String get manualFoodBarcodeOptional => 'Barcode (optional)';

  @override
  String get manualFoodBarcodeValidation => '8–14 Ziffern erforderlich';

  @override
  String get manualFoodEnergy => 'Energie (kcal)';

  @override
  String get manualFoodProtein => 'Protein (g)';

  @override
  String get manualFoodCarbohydrates => 'Kohlenhydrate (g)';

  @override
  String get manualFoodFat => 'Fett (g)';

  @override
  String get manualFoodFiber => 'Ballaststoffe (g)';

  @override
  String manualFoodValuePer100(Object label) {
    return '$label pro 100 g/ml';
  }

  @override
  String get manualFoodMicronutrientsOptional => 'Mikronährstoffe (optional)';

  @override
  String get manualFoodMicronutrientsHelp =>
      'Nur Werte eintragen, die auf dem Etikett stehen.';

  @override
  String manualFoodOptionalValueInvalid(int maximum) {
    return 'Etikettwert zwischen 0 und $maximum eintragen oder leer lassen.';
  }

  @override
  String get manualFoodMicronutrientCalcium => 'Calcium';

  @override
  String get manualFoodMicronutrientMagnesium => 'Magnesium';

  @override
  String get manualFoodMicronutrientIron => 'Eisen';

  @override
  String get manualFoodMicronutrientPotassium => 'Kalium';

  @override
  String get manualFoodMicronutrientZinc => 'Zink';

  @override
  String get manualFoodMicronutrientSodium => 'Natrium';

  @override
  String get manualFoodMicronutrientVitaminC => 'Vitamin C';

  @override
  String get manualFoodMicronutrientVitaminD => 'Vitamin D';

  @override
  String get manualFoodMicronutrientVitaminB12 => 'Vitamin B12';

  @override
  String get manualFoodMicronutrientFolate => 'Folat';

  @override
  String get manualFoodMicronutrientOmega3 => 'Omega-3-Fettsäuren';

  @override
  String manualFoodNutrientWithUnit(Object nutrient, Object unit) {
    return '$nutrient ($unit)';
  }

  @override
  String get medicationDetailsOptional => 'Plandetails (optional)';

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
  String get foodRequirementSelectionRequired =>
      'Hinweis aus Beipackzettel oder bestehendem Plan auswählen.';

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
  String get medicationTimeSelectionRequired =>
      'Dokumentierte tägliche Uhrzeit wählen';

  @override
  String get medicationDocumentedDailyTimes =>
      'Dokumentierte tägliche Uhrzeiten';

  @override
  String get medicationDocumentedDailyTimesHelp =>
      'Füge jede tägliche Uhrzeit hinzu, die du tatsächlich dokumentierst. Dadurch wird keine Uhrzeit empfohlen oder geändert.';

  @override
  String get medicationAddDailyTime =>
      'Dokumentierte tägliche Uhrzeit hinzufügen';

  @override
  String get medicationRemoveDailyTime =>
      'Dokumentierte tägliche Uhrzeit entfernen';

  @override
  String get medicationDuplicateDailyTime =>
      'Jede dokumentierte tägliche Uhrzeit muss unterschiedlich sein.';

  @override
  String get medicationTooManyDailyTimes =>
      'Zu viele dokumentierte tägliche Uhrzeiten.';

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
  String get medicationSupplyTracking => 'Lokaler Packungsstand (optional)';

  @override
  String get medicationSupplyTrackingHelp =>
      'Lass alle Felder leer, wenn kein lokaler Packungsstand dokumentiert ist. Ein geänderter Stand wird jetzt dokumentiert und beginnt eine neue Schätzung; nur später lokal als eingenommen markierte Einträge verringern sie. Wenn du eine lokale Nachbestell-Schwelle wählst, kann eine separat aktivierte allgemeine Geräteerinnerung nach Erreichen dieser Schwelle zur Prüfung des dokumentierten Stands auffordern. Sie sagt keine Nachbestellung voraus und empfiehlt keine Behandlungsänderung.';

  @override
  String get medicationSupplyPackQuantity => 'Einheiten in dieser Packung';

  @override
  String get medicationSupplyCountedQuantity => 'Jetzt gezählte Einheiten';

  @override
  String get medicationSupplyUnitsPerTakenIntake =>
      'Einheiten für einen dokumentierten Einnahme-Eintrag';

  @override
  String get medicationSupplyReorderThresholdOptional =>
      'Lokale Nachbestell-Schwelle (optional)';

  @override
  String get medicationSupplyInvalid =>
      'Bitte Packungsgröße, aktuellen Stand und Einheiten pro dokumentiertem Einnahme-Eintrag eingeben. Die Werte müssen ganze Zahlen innerhalb der Packungsgröße sein.';

  @override
  String get medicationSupplyNotSet =>
      'Lokaler Packungsstand nicht dokumentiert';

  @override
  String get medicationSupplyNotSetDetail =>
      'Capi kann den verbleibenden Bestand erst schätzen, wenn du einen lokalen Packungsstand dokumentierst.';

  @override
  String medicationSupplyEstimatedRemaining(int quantity) {
    return 'Geschätzter lokaler Bestand: $quantity Einheiten';
  }

  @override
  String medicationSupplyTakenSinceCount(int count) {
    return 'Basiert auf $count späteren lokal als eingenommen markierten Einträgen';
  }

  @override
  String medicationSupplyCompletePlanDays(int days) {
    return 'Entspricht $days vollständigen dokumentierten Plan-Tagen';
  }

  @override
  String get medicationSupplyFewerThanOneCompletePlanDay =>
      'Entspricht weniger als einem vollständigen dokumentierten Plan-Tag';

  @override
  String medicationSupplyLocalThresholdReached(int quantity) {
    return 'Deine lokale Schwelle von $quantity Einheiten ist erreicht.';
  }

  @override
  String get medicationSupplyDepleted =>
      'Die lokale Schätzung liegt bei null Einheiten. Prüfe den tatsächlichen Stand, bevor du handelst.';

  @override
  String get medicationSupplyReminderTitle =>
      'Erinnerung bei niedrigem Packungsstand';

  @override
  String get medicationSupplyReminderDetail =>
      'Optional und nur lokal. Capi zeigt eine allgemeine Benachrichtigung nur einmal, wenn ein aktiver dokumentierter Packungsstand mit deiner gewählten lokalen Schwelle diese erreicht. Sie enthält keinen Medikamentennamen oder Mengenwert, sagt keine Nachbestellung voraus und empfiehlt keine Behandlungsänderung.';

  @override
  String get medicationSupplyReminderUnavailableDetail =>
      'Lege zuerst in einem aktiven Medikamentenplan eine lokale Nachbestell-Schwelle fest, bevor du diese Erinnerung aktivierst.';

  @override
  String get medicationSupplyReminderPermissionDenied =>
      'Benachrichtigungen wurden nicht erlaubt. Die Erinnerung bei niedrigem Packungsstand bleibt aus.';

  @override
  String get medicationSupplyReminderNotificationTitle => 'Capi-Erinnerung';

  @override
  String get medicationSupplyReminderNotificationBody =>
      'Eine private Dokumentation kann jetzt geprüft werden.';

  @override
  String medicationDatedReminderHorizon(int count) {
    return 'Wenn lokale Benachrichtigungen verfügbar sind, hält dieser befristete Plan die nächsten $count Erinnerungszeiten innerhalb der Gerätebegrenzungen vor. Beim Öffnen von Capi wird dieses Zeitfenster aktualisiert; dein gespeicherter Plan bleibt unverändert.';
  }

  @override
  String get medicationPlanDisclaimer =>
      'Capi dokumentiert deinen hinterlegten Plan. Die App verordnet nichts und empfiehlt keine Dosisänderung oder Nachholung.';

  @override
  String get saveLocally => 'Lokal speichern';

  @override
  String get tooManyIngredients =>
      'Höchstens 20 Wirkstoffe pro Produkt erfassen.';

  @override
  String get medicationNameAndIngredientRequired =>
      'Produktname und mindestens ein Wirkstoff sind erforderlich.';

  @override
  String get medicationScheduleAndFoodRequired =>
      'Dokumentierte Uhrzeit und Hinweis zur Einnahme mit Nahrung vor dem Speichern bestätigen.';

  @override
  String get medicationEndBeforeStart =>
      'Das Enddatum darf nicht vor dem Beginn liegen.';

  @override
  String get medicationSaveFailed => 'Lokales Speichern nicht möglich.';

  @override
  String get medicationPlanHistoryLocked =>
      'Dieser Plan enthält bereits dokumentierte Einnahmen. Zum Ändern den Plan beenden und archivieren und anschließend einen neuen Plan anlegen.';

  @override
  String get medicationPlanArchivedReadOnly =>
      'Archivierte Pläne sind schreibgeschützt. Lege zum Ändern einen überarbeiteten Plan an.';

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
  String observationRecordedAt(Object dateTime) {
    return 'Dokumentiert am: $dateTime';
  }

  @override
  String get observationRecordedAtHelp =>
      'Einen Zeitpunkt innerhalb des dokumentierten Zeitraums dieses Plans wählen. Bei einem beendeten oder archivierten Plan muss er vor dem Ende oder Archivieren liegen.';

  @override
  String get observationRecordedAtFutureError =>
      'Der Zeitpunkt der Beobachtung darf nicht in der Zukunft liegen.';

  @override
  String get observationOutsidePlanWindow =>
      'Einen Zeitpunkt innerhalb des dokumentierten Zeitraums und vor dem Ende oder Archivieren dieses Plans wählen.';

  @override
  String subjectiveBurden(int severity) {
    return 'Subjektive Belastung: $severity von 5';
  }

  @override
  String get observationSafetyNote =>
      'Die Zuordnung zu diesem Produkt dokumentiert nur den zeitlichen Kontext und beweist keine Ursache. Bei starken, neuen oder akuten Beschwerden medizinische Hilfe nutzen.';

  @override
  String get observationBurdenLow => 'Geringe Belastung';

  @override
  String get observationBurdenHigh => 'Hohe Belastung';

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
      'HealthKit und Health Connect werden nur lesend und pro Datentyp freigegeben. Capi verspricht keine Echtzeit- oder Notfallüberwachung.';

  @override
  String get whoopIndirectData =>
      'WHOOP-Daten können hier erscheinen, wenn WHOOP sie an HealthKit oder Health Connect freigibt. Capi importiert unterstützte Aktivitäts-, Schlaf- und Vitaldaten; WHOOP Recovery und Strain bleiben in WHOOP. Eine direkte WHOOP-Anmeldung ist nicht eingebaut.';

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
  String healthLatestValue(Object value, Object unit) {
    return 'Zuletzt: $value $unit';
  }

  @override
  String get healthTrend14Days => 'Tagestrend über 14 Tage';

  @override
  String healthTrendAverage(Object value, Object unit) {
    return 'Durchschnitt: $value $unit';
  }

  @override
  String healthTrendRange(Object minimum, Object maximum, Object unit) {
    return 'Spanne: $minimum–$maximum $unit';
  }

  @override
  String healthTrendAccessibility(
    Object metric,
    Object average,
    Object unit,
    Object minimum,
    Object maximum,
  ) {
    return '$metric, 14-Tage-Trend. Tagesdurchschnitt $average $unit. Spanne $minimum bis $maximum $unit.';
  }

  @override
  String healthOlderSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ältere Werte bleiben lokal gespeichert.',
      one: '1 älterer Wert bleibt lokal gespeichert.',
    );
    return '$_temp0';
  }

  @override
  String get healthDataDetails => 'Daten-Details';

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
  String get healthMetricRespiratoryRate => 'Atemfrequenz';

  @override
  String get healthMetricOxygenSaturation => 'Blutsauerstoff';

  @override
  String get healthUnitBreathsPerMinute => 'Atemzüge/min';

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
  String get workoutEffortEasy => 'Leicht';

  @override
  String get workoutEffortMaximum => 'Maximal';

  @override
  String get workoutSetsOptional => 'Sätze (optional)';

  @override
  String get workoutSetsHint => 'Kniebeuge | 8 | 60\nKniebeuge | 8 | 60';

  @override
  String get workoutSetsHelp =>
      'Für jeden Satz, den du festhalten möchtest, eine optionale Zeile hinzufügen.';

  @override
  String get workoutAddSet => 'Satz hinzufügen';

  @override
  String get workoutSetExercise => 'Übung';

  @override
  String get workoutSetRepetitions => 'Wiederholungen';

  @override
  String get workoutSetWeightKg => 'Gewicht (kg)';

  @override
  String get workoutRemoveSet => 'Satz entfernen';

  @override
  String get workoutNotesOptional =>
      'Befinden, Beschwerden oder Notiz (optional)';

  @override
  String get workoutSafetyNote =>
      'Schmerzen oder Beschwerden haben Vorrang vor einem Self-Care-Impuls. Capi diagnostiziert keine Verletzung.';

  @override
  String get workoutDurationInvalid => 'Bitte eine plausible Dauer angeben.';

  @override
  String get workoutTooManySets => 'Höchstens 200 Sätze erfassen.';

  @override
  String get workoutSetsInvalid =>
      'Jeden Satz mit Übung, 1–1000 Wiederholungen und 0–2000 kg vollständig ausfüllen.';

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
      'Capi speichert den abgelesenen Wert und den Referenzbereich des konkreten Labors. Die App interpretiert keine Diagnose, überträgt keine Bereiche zwischen Laboren und empfiehlt keine Therapieänderung.';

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
  String get trendLimitationMedicationScheduleChanged =>
      'Die dokumentierten täglichen Uhrzeiten haben sich in diesem Bericht geändert; die Adhärenz kann deshalb nicht zuverlässig berechnet werden.';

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
  String get todayQuestionTitle => 'Deine Self-Care-Übersicht';

  @override
  String get todayQuestionSubtitle =>
      'Erfasste Angaben und optionale Hinweise aus deinen lokalen Daten.';

  @override
  String get todayMoreOptions => 'Weitere Self-Care-Hinweise';

  @override
  String get todayBestNextAction => 'Self-Care-Hinweis';

  @override
  String get todayAlternative => 'Alternative';

  @override
  String get recommendationWhy => 'Wie entstand dieser Hinweis?';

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
    return '$minimum–$maximum kcal gespeicherter Bereich';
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
      'Für eine vollständigere Self-Care-Übersicht fehlen heute noch bestätigte Angaben.';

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
    return 'Erfasste $nutrients ansehen';
  }

  @override
  String recommendationNutritionExplanation(Object nutrients) {
    return 'Die bisher bestätigten Mahlzeiten liegen heute vor allem bei $nutrients unter deinem Zielbereich.';
  }

  @override
  String get recommendationNutritionAction =>
      'Wenn du noch etwas erfassen möchtest, nutze ein dir bereits bekanntes Lebensmittel und bestätige die Portion.';

  @override
  String get recommendationRecoveryTitle =>
      'Schlaf vor der Aktivitätsplanung ansehen';

  @override
  String get recommendationRecoveryExplanation =>
      'Die erfasste Schlafdauer lag unter sechs Stunden. Ein einzelner Wert ist keine Diagnose.';

  @override
  String get recommendationRecoveryAction =>
      'Plane Aktivität nach deinem Befinden und deiner üblichen Routine; die App beurteilt keine Belastbarkeit.';

  @override
  String get recommendationTrainingTitle => 'Trainingsbelastung bewusst prüfen';

  @override
  String recommendationTrainingExplanation(int minutes, int highEffort) {
    return 'Die bestätigten Einheiten der letzten drei Tage summieren sich auf $minutes Minuten; $highEffort davon wurden als hoch anstrengend markiert.';
  }

  @override
  String get recommendationTrainingAction =>
      'Vergleiche den Eintrag mit deinem Befinden und deiner üblichen Routine; die App beurteilt keine Trainingsbereitschaft.';

  @override
  String get recommendationActivityTitle => 'Heute erfasste Aktivität ansehen';

  @override
  String get recommendationActivityExplanation =>
      'Die bisher importierte Tagesaktivität ist niedrig.';

  @override
  String get recommendationActivityAction =>
      'Wenn du dich bewegen möchtest, wähle eine Aktivität und Dauer, die dir bereits vertraut sind.';

  @override
  String get recommendationWorkoutTitle => 'Kein aktuelles Workout erfasst';

  @override
  String get recommendationWorkoutExplanation =>
      'In den bestätigten Daten liegt seit mindestens drei Tagen keine Trainingseinheit vor.';

  @override
  String get recommendationWorkoutAction =>
      'Entscheide anhand deiner eigenen Routine und deines Befindens, ob du eine Aktivität erfassen möchtest.';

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
  String get mealEntryUnsupportedEatingProfileTitle =>
      'Ernährungsprofil kann nicht geprüft werden';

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
  String get mealEntryUnsupportedEatingProfileDetail =>
      'Capi kann dieses gespeicherte Ernährungsprofil mit den aktuellen lokalen Produktdaten nicht prüfen. Das Ergebnis bleibt unklar und bestätigt nicht, dass das Lebensmittel zum Profil passt.';

  @override
  String get mealEntryProfileNotConfiguredDetail =>
      'Für dein Profil sind keine passenden Allergie- oder Sicherheitsangaben hinterlegt. Ein individueller Abgleich ist nicht möglich.';

  @override
  String get mealEntryUnsupportedEatingProfileAcknowledgementTitle =>
      'Ich verstehe, dass dieses Ernährungsprofil nicht geprüft wird';

  @override
  String get mealEntryUnsupportedEatingProfileAcknowledgementSubtitle =>
      'Ich möchte den Eintrag nur lokal dokumentieren, ohne Eignungs- oder Sicherheitsentscheidung.';

  @override
  String get foodSafetyUnsupportedEatingProfileTitle =>
      'Ernährungsprofil kann nicht geprüft werden';

  @override
  String get foodSafetyUnsupportedEatingProfileDetail =>
      'Capi kann das gespeicherte Ernährungsprofil mit den aktuellen lokalen Produkt- oder Etikettdaten nicht prüfen. Das Ergebnis bleibt unklar und bestätigt keine Eignung.';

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
  String get mealEntryEditScopeDescription =>
      'Diese Bestätigung gilt für die bearbeitete Mahlzeit und die aktuellen lokalen Lebensmittel- und Profildaten.';

  @override
  String get reportShareSectionTitle => 'Teilbare Self-Care-Übersicht';

  @override
  String get textReportShareTitle => 'Self-Care-Übersicht teilen';

  @override
  String get textReportShareSubtitle =>
      'Erzeugt lokal eine unverschlüsselte Textdatei mit Wochenwerten, Einnahmeplänen, Beobachtungen, Workouts und Laborwerten.';

  @override
  String get pdfReportShareTitle => 'Self-Care-Übersicht als PDF teilen';

  @override
  String get pdfReportShareSubtitle =>
      'Erzeugt lokal eine unverschlüsselte PDF desselben gewählten Zeitraums. Teile sie nur bewusst.';

  @override
  String get csvExportTitle => 'CSV-Daten exportieren';

  @override
  String get csvExportSubtitle =>
      'Wähle einen Zeitraum für Mahlzeiten, bekannte Nährwertsummen, Gewicht, Körpermessungen, Zykluseinträge und Laborwerte. Bekannte Nährwertsummen werden separat in capi_quick_nutrition.csv exportiert. Die Dateien sind unverschlüsselt.';

  @override
  String get reportDateRangeHelp => 'Zeitraum der Übersicht auswählen';

  @override
  String get textReportConfirmationTitle =>
      'Unverschlüsselte Self-Care-Übersicht erstellen?';

  @override
  String get pdfReportConfirmationTitle =>
      'Unverschlüsselte Self-Care-Übersicht als PDF erstellen?';

  @override
  String get textReportShareConsent =>
      'Die Datei enthält sensible Gesundheitsdaten des gewählten Zeitraums im Klartext. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.';

  @override
  String get pdfReportShareConsent =>
      'Die PDF enthält sensible Gesundheitsdaten des gewählten Zeitraums und ist nicht verschlüsselt. Die Ausgangsdatei wird nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.';

  @override
  String get reportGenerateAction => 'Übersicht erstellen';

  @override
  String get pdfReportShareFileTitle => 'Capi Self-Care-Übersicht (PDF)';

  @override
  String get textReportShareFileTitle => 'Capi Self-Care-Übersicht';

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
      'Die Dateien enthalten sensible Gesundheitsdaten im Klartext. Die Ausgangsdateien werden nach der Freigabe gelöscht. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Du entscheidest im nächsten Schritt über Empfänger und Ziel-App.';

  @override
  String get csvGenerateAction => 'Dateien erzeugen';

  @override
  String get csvShareFileTitle => 'Capi CSV-Export';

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
  String get backupShareFileTitle => 'Verschlüsseltes Capi-Backup';

  @override
  String get backupFilePickerLabel => 'Capi-Backup';

  @override
  String get backupImportTitle => 'Backup importieren';

  @override
  String get backupImportSubtitle =>
      'Nach erfolgreicher Entschlüsselung und Prüfung ersetzt dieses Backup die aktuellen Capi-Daten auf diesem Gerät.';

  @override
  String get backupImportConfirmationTitle =>
      'Lokale Daten durch dieses Backup ersetzen?';

  @override
  String get backupImportConfirmationBody =>
      'Nach erfolgreicher Entschlüsselung und Prüfung ersetzt dies die aktuellen Capi-Daten auf diesem Gerät. Abbrechen lässt deine aktuellen Daten unverändert.';

  @override
  String get backupImportConfirmAction => 'Ersetzen und importieren';

  @override
  String get backupImportSuccess => 'Backup erfolgreich importiert.';

  @override
  String get pdfReportDocumentTitle => 'Capi Self-Care-Übersicht';

  @override
  String get pdfReportDocumentSubject =>
      'Lokal erzeugte, unverschlüsselte Self-Care-Übersicht';

  @override
  String get pdfReportUnencryptedFileNotice =>
      'Unverschlüsselte Datei: Nur bewusst teilen. Empfänger und Ziel-App wählst du.';

  @override
  String get sharePrivacyNotice =>
      'Geteilte Self-Care-Übersichten sind unverschlüsselte Dateien und können sensible Gesundheitsdaten enthalten. Auf Android kann die Systemfreigabe zusätzlich eine temporäre App-Cache-Kopie anlegen. Vor einer neuen Capi-Freigabe bereinigt Capi nur bekannte alte Kopien eigener Dateien und löscht nach dem Start keine Kopie der aktiven Freigabe. Die Plattformfreigabe kann jedoch beim Start einer späteren Freigabe eine frühere temporäre Kopie entfernen. Verschlüsselte Backups verbleiben am selbst gewählten Speicherort. Bereits exportierte, geteilte oder an externe Anbieter gesendete Kopien werden durch das lokale Löschen nicht entfernt.';

  @override
  String get settingsPrivacyTitle => 'Datenschutz im Überblick';

  @override
  String get settingsPrivacyLocalStorage =>
      'Capi hat kein Konto, kein Capi-Backend, keine Werbung und keine automatische Telemetrie. Gesundheitsdaten werden verschlüsselt auf diesem Gerät gespeichert. System-Backups der App-Daten sind deaktiviert.';

  @override
  String get settingsPrivacyOptionalTransfers =>
      'Nur separat aktivierte Funktionen senden Daten: Open Food Facts erhält bei einer gestarteten Barcode-Abfrage den GTIN-Barcode; bei der separat erlaubten Textsuche den kurzen Produktnamen, wenn die lokale Mahlzeitensuche keinen Treffer findet. RxNorm erhält bei einer separat erlaubten Identitätssuche den vollständigen Text aus seinem separaten Suchfeld (zum Beispiel einen Produkt-, Handels- oder Wirkstoffnamen). Gib keine Gesundheits- oder persönlichen Notizen in dieses Feld ein. Die NIH Dietary Supplement Label Database erhält bei einer separat erlaubten Supplement-Suche nur den eingegebenen Produkt- oder Ergänzungsbegriff. Jede dieser Abfragen überträgt zusätzlich technisch notwendige Netzwerkmetadaten. RxNorm- und NIH-Abfragen starten erst nach der jeweiligen bewussten Aktion. Suchergebnisse werden nicht zwischengespeichert und sind nur manuell zu prüfende, nicht-klinische Vorschläge. Capi protokolliert lokal nur Anbieter, Aktion, Trefferanzahl und Zeitpunkt — niemals Suchbegriff oder Trefferinhalt; diese Aktivität wird nicht in Capi-Backups aufgenommen. Ein selbst konfigurierter Vision-Endpunkt erhält erst nach Vorschau und Bestätigung das ausgewählte Lebensmittelbild, begrenzten OCR-Text und die Modellangabe. Loopback- und private Netzwerkadressen erhalten keinen gespeicherten API-Schlüssel; HTTP zu einem Modell auf einem anderen Gerät ist nicht verschlüsselt. Ein externer HTTPS-Endpunkt erhält zusätzlich seinen API-Schlüssel im Autorisierungs-Header. Der Schlüssel wird sicher auf diesem Gerät gespeichert und nicht in Capi-Backups aufgenommen. Capi fügt keine Profil-, Medikamenten-, Labor- oder Wearable-Daten hinzu. Der konfigurierte Modellserver oder unabhängige Anbieter bestimmt Aufbewahrung, Training, Übermittlung und Sicherheit.';

  @override
  String get settingsOpenFoodFactsTextSearchTitle =>
      'Open Food Facts: Textsuche erlauben';

  @override
  String get settingsOpenFoodFactsTextSearchSubtitle =>
      'Wenn die lokale Mahlzeitensuche keinen Treffer findet, werden der kurze Produktname und technisch notwendige Netzwerkmetadaten automatisch an Open Food Facts übertragen. Capi fügt keine Profil- oder Tagebuchdaten hinzu. Treffer bleiben ungespeichert und müssen vor lokaler Übernahme geprüft werden; keine Ernährungs- oder Sicherheitsbewertung.';

  @override
  String get settingsRxNormLookupTitle =>
      'RxNorm: Produkt- und Wirkstoffsuche erlauben';

  @override
  String get settingsRxNormLookupSubtitle =>
      'Bei jeder selbst gestarteten Suche werden der vollständige Text aus dem separaten RxNorm-Suchfeld und technisch notwendige Netzwerkmetadaten an die US-NLM übertragen. Gib keine Gesundheits- oder persönlichen Notizen in dieses Feld ein. Capi fügt keine Profil-, Plan- oder Gesundheitsdaten hinzu. Treffer sind nur Identitätsvorschläge, keine Dosis-, Einnahmezeit- oder Sicherheitsbewertung und bleiben ungespeichert.';

  @override
  String get settingsDsldSupplementLookupTitle =>
      'NIH DSLD: Supplement-Etiketten suchen';

  @override
  String get settingsDsldSupplementLookupSubtitle =>
      'Bei jeder selbst gestarteten Suche wird nur der eingegebene Produkt- oder Ergänzungsbegriff plus technisch notwendige Netzwerkmetadaten an die NIH-Datenbank für US-Etiketten übertragen. Keine Profil-, Plan- oder Gesundheitsdaten. Etikettangaben sind nur manuell zu prüfende US-Quellen, keine aktuelle Produkt-, Qualitäts-, Dosierungs- oder Sicherheitsbestätigung; Treffer bleiben ungespeichert.';

  @override
  String get settingsPrivacyBuildNotice =>
      'Offizielle oder veränderte Builds müssen eine eigene, erreichbare Datenschutzerklärung und verantwortliche Kontaktstelle bereitstellen.';

  @override
  String get healthReportRangeTitle =>
      'Capi - lokal erzeugte Self-Care-Übersicht';

  @override
  String get healthReportWeeklyTitle =>
      'Capi - lokal erzeugte wöchentliche Self-Care-Übersicht';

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
      'Nur zur persönlichen Self-Care-Organisation. Diese Übersicht bietet keine Gesundheitsversorgung oder medizinische Beratung und enthält keine Diagnose oder Therapieempfehlung. Sie darf nicht für medizinische Entscheidungen oder Änderungen daran genutzt werden.';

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
  String get healthReportRangeCycleHeading => 'ZYKLUSEINTRÄGE IM ZEITRAUM';

  @override
  String healthReportCycleEntry(
    Object date,
    Object flow,
    Object symptoms,
    Object intensity,
    Object notes,
  ) {
    return '- $date; Blutung: $flow; Symptome: $symptoms; Symptomintensität: $intensity; Notizen: $notes';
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

  @override
  String get shoppingGuardScannerTitle => 'Barcode scannen';

  @override
  String get shoppingGuardHistoryTooltip => 'Lokaler Prüfverlauf';

  @override
  String get shoppingGuardScannerPrivacyNotice =>
      'Nur der Barcode wird bei aktivierter Online-Abfrage an Open Food Facts gesendet.';

  @override
  String get shoppingGuardEnterLabel => 'Etikett manuell eingeben';

  @override
  String get shoppingGuardCaptureLabel => 'Zutatenetikett lokal erfassen';

  @override
  String get shoppingGuardCrossCheckCapture => 'Produkt und Etikett abgleichen';

  @override
  String get shoppingGuardLabelCaptureTitle => 'Zutatenetikett erfassen';

  @override
  String get shoppingGuardLabelCapturePrivacyNotice =>
      'Fotografiere eine oder mehrere Ansichten der Zutatenliste. Die Texterkennung bleibt auf diesem Gerät. Die Prüfung kann auf ein relevantes Allergen hinweisen, aber kein Produkt als sicher bestätigen.';

  @override
  String get shoppingGuardLabelCaptureBarcodeNotice =>
      'Diese lokale Etikettprüfung wird beim ausdrücklichen Speichern mit dem gescannten Barcode verknüpft.';

  @override
  String get shoppingGuardCrossCheckCaptureNotice =>
      'Beim Speichern werden gescanntes Produkt und erfasstes Etikett als eine lokale Gegenprüfung gespeichert. Bei Abweichung bleibt das Ergebnis unklar.';

  @override
  String get shoppingGuardSamePackageAttestationTitle =>
      'Ich bestätige: Diese Zutaten stammen von derselben physischen Packung';

  @override
  String get shoppingGuardSamePackageAttestationDetail =>
      'Ich habe den Barcode dieser Packung gescannt und ihre Zutatenliste erfasst. Das ist deine Bestätigung, keine automatische Prüfung der physischen Packungsidentität; ohne sie bleibt das Produkt- und Etikettergebnis unklar.';

  @override
  String get shoppingGuardSamePackageNotConfirmed =>
      'Bestätige, dass die erfasste Zutatenliste von derselben physischen Packung wie der gescannte Barcode stammt, bevor ein Entwarnungsergebnis gespeichert werden kann.';

  @override
  String get shoppingGuardNonPortableCaptureAttestation =>
      'Diese historische Packungsbestätigung kann nicht als aktueller Live-Nachweis wiederverwendet werden. Prüfe Produkt und Etikett erneut, bevor du dich auf eine Entwarnung verlässt.';

  @override
  String get shoppingGuardCrossCheckPreviewTitle =>
      'Produkt- und Etikettvorschau';

  @override
  String get shoppingGuardCrossCheckPreviewDetail =>
      'Produktdaten und Zutatenetikett werden getrennt angezeigt. Das Ergebnis wird beim Speichern abschließend geprüft.';

  @override
  String get shoppingGuardCrossCheckDisagreementTitle =>
      'Quellen widersprechen sich – Ergebnis bleibt unklar';

  @override
  String get shoppingGuardCrossCheckDisagreementDetail =>
      'Produktdaten und Etikett stimmen nicht überein. Die kombinierte Prüfung bleibt unklar; prüfe die Packung.';

  @override
  String shoppingGuardCrossCheckSourceSummary(Object source, Object verdict) {
    return '$source: $verdict';
  }

  @override
  String get shoppingGuardCrossCheckProductSource => 'Produktdaten';

  @override
  String shoppingGuardCrossCheckProductTerms(Object terms) {
    return 'Hinweise aus Produktdaten: $terms';
  }

  @override
  String get shoppingGuardCrossCheckLabelSource => 'Zutatenetikett';

  @override
  String shoppingGuardCrossCheckLabelTerms(Object terms) {
    return 'Hinweise aus Etikett: $terms';
  }

  @override
  String shoppingGuardCrossCheckLabelUncertainty(Object reasons) {
    return 'Etikettunsicherheit: $reasons';
  }

  @override
  String get shoppingGuardSavingCheck => 'Prüfung wird gespeichert …';

  @override
  String get shoppingGuardSaveUnclear => 'Ohne Etikett als unklar speichern';

  @override
  String get shoppingGuardSearchingProduct =>
      'Zuerst wird der lokale Katalog geprüft. Bei keinem Treffer kann der Barcode bei aktivierter Online-Abfrage an Open Food Facts gesendet werden …';

  @override
  String get shoppingGuardProductFound =>
      'Produkt gefunden. Sicherheitsangaben vor dem Übernehmen prüfen.';

  @override
  String get shoppingGuardProductNotFound =>
      'Kein Treffer. Du kannst das Herstelleretikett jetzt lokal übertragen.';

  @override
  String get shoppingGuardLookupFailed =>
      'Abfrage fehlgeschlagen. Bitte Verbindung prüfen oder das Etikett manuell erfassen.';

  @override
  String get shoppingGuardCheckSaved =>
      'Prüfung lokal gespeichert. Es wurde kein Tagebucheintrag angelegt.';

  @override
  String get shoppingGuardCheckSaveFailed =>
      'Prüfung konnte nicht gespeichert werden.';

  @override
  String get shoppingGuardUnclearCheckSaved =>
      'Unklare Prüfung lokal gespeichert. Bitte das Etikett weiterhin prüfen.';

  @override
  String get shoppingGuardConflictTitle => 'Passt nicht zu deinem Profil';

  @override
  String get shoppingGuardConflictTraceDetail =>
      'Ein profilrelevanter Spurenhinweis wurde in den Produktdaten gefunden.';

  @override
  String get shoppingGuardConflictDetail =>
      'Ein profilrelevantes Allergen wurde in den Produktdaten gefunden.';

  @override
  String get shoppingGuardNoListedAllergensTitle =>
      'Keine passenden Allergene in den Produktdaten';

  @override
  String get shoppingGuardNoListedAllergensDetail =>
      'Das ist eine Aussage über die gelisteten Daten, keine Sicherheitsgarantie. Bei Unsicherheit Etikett prüfen.';

  @override
  String get shoppingGuardUnclearTitle => 'Allergenangaben unvollständig';

  @override
  String get shoppingGuardUnclearDetail =>
      'Für dein Profil fehlen verwertbare Allergen- oder Spurenangaben. Herstelleretikett prüfen.';

  @override
  String get shoppingGuardProfileNotConfiguredTitle =>
      'Kein Einkaufsprofil eingerichtet';

  @override
  String get shoppingGuardProfileNotConfiguredDetail =>
      'Lege Allergien, Unverträglichkeiten oder ein glutenfreies Ernährungsprofil an, um einen persönlichen Hinweis zu erhalten.';

  @override
  String shoppingGuardServingSize(Object servingSize) {
    return 'Portion: $servingSize';
  }

  @override
  String shoppingGuardNutriScore(Object grade) {
    return 'Nutri-Score: $grade';
  }

  @override
  String get shoppingGuardRecordNotice =>
      'Der Verlauf speichert diese angezeigte Prüfung nur nach deinem Tippen. Er legt keinen Tagebucheintrag an.';

  @override
  String get shoppingGuardSaveCheck => 'Prüfung lokal speichern';

  @override
  String get shoppingGuardUseProduct => 'Produkt übernehmen';

  @override
  String get shoppingGuardHistoryTitle => 'Lokaler Prüfverlauf';

  @override
  String get shoppingGuardHistoryReload => 'Erneut laden';

  @override
  String get shoppingGuardHistoryClearTooltip => 'Prüfverlauf leeren';

  @override
  String get shoppingGuardHistoryNotice =>
      'Der Verlauf ist eine Momentaufnahme der damals angezeigten Prüfung. Bei geändertem Profil, neuer Rezeptur oder Unsicherheit bitte erneut prüfen. Einträge erscheinen nur in einem von dir erstellten verschlüsselten Backup; gerätelokale Produkt- und Live-Etikett-Entwarnungen werden nach der Wiederherstellung als unklar gespeichert und müssen neu geprüft werden.';

  @override
  String get shoppingGuardHistoryClearTitle => 'Prüfverlauf leeren?';

  @override
  String shoppingGuardHistoryClearDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gespeicherte Prüfungen werden von diesem Gerät entfernt.',
      one: '1 gespeicherte Prüfung wird von diesem Gerät entfernt.',
    );
    return '$_temp0 Tagebuch und Lebensmittel bleiben unverändert.';
  }

  @override
  String get shoppingGuardKeepHistory => 'Behalten';

  @override
  String get shoppingGuardHistoryClear => 'Verlauf leeren';

  @override
  String shoppingGuardHistoryDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Prüfungen wurden entfernt.',
      one: '1 Prüfung wurde entfernt.',
    );
    return '$_temp0';
  }

  @override
  String get shoppingGuardHistoryClearFailed =>
      'Prüfverlauf konnte nicht geleert werden.';

  @override
  String get shoppingGuardHistoryEmptyTitle =>
      'Noch keine Prüfungen gespeichert';

  @override
  String get shoppingGuardHistoryEmptyDetail =>
      'Eine Prüfung wird nur gespeichert, wenn du im Scanner auf „Prüfung lokal speichern“ tippst. Sie erstellt keinen Tagebucheintrag und bleibt auf diesem Gerät, bis du sie löschst.';

  @override
  String get shoppingGuardStoredLabel => 'Gespeichertes Etikett';

  @override
  String shoppingGuardBarcodeTitle(Object barcode) {
    return 'Barcode $barcode';
  }

  @override
  String get shoppingGuardHistoryDeleteTooltip => 'Prüfung löschen';

  @override
  String shoppingGuardHistorySummary(
    Object verdict,
    Object basis,
    Object timestamp,
  ) {
    return '$verdict · $basis · $timestamp';
  }

  @override
  String shoppingGuardHistoryRecognizedNotes(Object terms) {
    return 'Erkannte Hinweise: $terms';
  }

  @override
  String get shoppingGuardViewStoredLabel =>
      'Gespeicherten Etiketttext ansehen';

  @override
  String get shoppingGuardStoredLabelTitle => 'Gespeicherter Etiketttext';

  @override
  String get shoppingGuardHistoryDeleteTitle => 'Prüfung löschen?';

  @override
  String get shoppingGuardHistoryDeleteDetail =>
      'Diese lokale Verlaufsprüfung wird entfernt. Tagebuch und Lebensmittel bleiben unverändert.';

  @override
  String get shoppingGuardHistoryDeleteFailed =>
      'Prüfung konnte nicht gelöscht werden.';

  @override
  String get shoppingGuardHistoryConflict => 'Passte damals nicht zum Profil';

  @override
  String get shoppingGuardHistoryNoListedAllergens =>
      'Keine passenden Allergene gelistet';

  @override
  String get shoppingGuardHistoryUnclear => 'Unklar – Etikett prüfen';

  @override
  String get shoppingGuardHistoryProfileNotConfigured =>
      'Kein Einkaufsprofil eingerichtet';

  @override
  String get shoppingGuardHistoryProductData => 'Produktdaten';

  @override
  String get shoppingGuardHistoryLabelText => 'Etiketttext';

  @override
  String get shoppingGuardHistoryCrossChecked =>
      'Produktdaten + Zutatenetikett';

  @override
  String get captureTitle => 'Was möchtest du erfassen?';

  @override
  String get captureMealTitle => 'Mahlzeit per Text oder Auswahl';

  @override
  String get captureMealSubtitle =>
      'Lokalen Katalog durchsuchen oder Angaben bestätigen';

  @override
  String get captureBarcodeTitle => 'Barcode scannen';

  @override
  String get captureBarcodeOnlineSubtitle =>
      'Lokaler Cache, dann optionale GTIN-Abfrage';

  @override
  String get captureBarcodeOfflineSubtitle =>
      'Nur lokaler Cache; Online-Abfrage ist aus';

  @override
  String get captureGlutenAllergenScanTitle => 'Gluten- & Allergen-Scan';

  @override
  String get captureGlutenAllergenScanSubtitle =>
      'Zutatenetikett fotografieren; On-Device-OCR erkennt mögliche Treffer';

  @override
  String get captureManualFoodTitle => 'Nährwertetikett manuell übertragen';

  @override
  String get captureManualFoodSubtitle =>
      'Herstellerwerte pro 100 g/ml lokal speichern';

  @override
  String get captureMedicationTitle => 'Medikament oder Supplement';

  @override
  String get captureMedicationSubtitle =>
      'Wirkstoff, tatsächliche Dosis und Einnahmeplan';

  @override
  String get captureWorkoutTitle => 'Workout dokumentieren';

  @override
  String get captureWorkoutSubtitle =>
      'Dauer, Belastung sowie Sätze und Gewichte';

  @override
  String get captureCopyLastMealTitle => 'Letzte Mahlzeit kopieren';

  @override
  String captureCopyLastMealSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Lebensmittel erneut bestätigen',
      one: '1 Lebensmittel erneut bestätigen',
    );
    return '$_temp0';
  }

  @override
  String get capturePhotoTitle => 'Essensfoto, Etikett & Foto-Barcode';

  @override
  String get capturePhotoSubtitle =>
      'On-Device-OCR; optionale KI nur nach Payload-Bestätigung';

  @override
  String get quickStartTitle => 'Scannen oder erfassen';

  @override
  String get quickStartSubtitle => 'Starte mit dem, was gerade vor dir liegt.';

  @override
  String get quickStartLogHeading => 'Jetzt erfassen';

  @override
  String get quickStartScanTitle => 'Zutaten live scannen';

  @override
  String get quickStartScanSubtitle =>
      'Halte die Zutatenliste in die Kamera und erhalte direkt rote, grüne oder prüfbedürftige Hinweise.';

  @override
  String get quickStartScanAction => 'Zutaten-Scan starten';

  @override
  String get quickStartFoodTitle => 'Lebensmittel';

  @override
  String get quickStartFoodSubtitle =>
      'Barcode, Text oder Foto verwenden. Die Fotoanalyse bleibt optional und braucht deine Zustimmung.';

  @override
  String get quickStartBarcode => 'Barcode';

  @override
  String get quickStartText => 'Text';

  @override
  String get quickStartPhoto => 'Foto';

  @override
  String get quickStartWaterTitle => 'Trinken';

  @override
  String get quickStartWaterSubtitle =>
      'Getrunkene Menge mit einem Tipp dokumentieren.';

  @override
  String quickStartWaterAmount(int amount) {
    return '+$amount ml';
  }

  @override
  String get quickStartMedicationTitle => 'Medikamente & Supplemente';

  @override
  String get quickStartMedicationSubtitle =>
      'Eine geplante Einnahme dokumentieren, ohne einen Plan zu öffnen.';

  @override
  String get quickStartMedicationEmpty =>
      'Lege ein Medikament oder Supplement in seinem eigenen Bereich an, bevor du hier eine Einnahme dokumentierst.';

  @override
  String get quickStartMedicationAction => 'Einnahme dokumentieren';

  @override
  String get quickStartMedicationSheetTitle => 'Einnahme dokumentieren';
}
