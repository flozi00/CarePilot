// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Capi';

  @override
  String get today => 'Today';

  @override
  String get quickStart => 'Quick start';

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
  String get cycleTrackingTitle => 'Cycle tracking';

  @override
  String get cycleTrackingDisabledTitle => 'Cycle tracking is off';

  @override
  String get cycleTrackingDisabledBody =>
      'Actively enable it before cycle data is shown or new entries can be saved.';

  @override
  String get cycleTrackingEnableAction => 'Enable cycle tracking';

  @override
  String get cycleTrackingSubtitle =>
      'Record bleeding and symptoms so cycle dates can be viewed alongside meals, activity, and health data.';

  @override
  String get cyclePrivacyNotice =>
      'Cycle data is encrypted on this device. It leaves the device only when you explicitly create a backup, report, or export.';

  @override
  String get cycleLogToday => 'Log today';

  @override
  String get cycleEditToday => 'Edit today';

  @override
  String get cycleHistory => 'Recorded days';

  @override
  String get cycleNoEntries => 'No cycle days have been recorded yet.';

  @override
  String cycleCurrentDay(int day) {
    return 'Cycle day $day from the latest recorded bleeding start';
  }

  @override
  String cycleAverageLength(Object days) {
    return 'Recorded average: $days days';
  }

  @override
  String cycleRecordedStarts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bleeding starts recorded',
      one: '1 bleeding start recorded',
      zero: 'No bleeding starts recorded',
    );
    return '$_temp0';
  }

  @override
  String get cycleAddEntryTitle => 'Record cycle day';

  @override
  String get cycleEditEntryTitle => 'Edit cycle day';

  @override
  String get cycleDate => 'Date';

  @override
  String get cycleFlow => 'Bleeding';

  @override
  String get cycleFlowNone => 'None';

  @override
  String get cycleFlowSpotting => 'Spotting';

  @override
  String get cycleFlowLight => 'Light';

  @override
  String get cycleFlowMedium => 'Medium';

  @override
  String get cycleFlowHeavy => 'Heavy';

  @override
  String get cycleNoBleedingHelp =>
      'Recording days without bleeding makes comparisons more useful.';

  @override
  String get cycleSymptoms => 'Symptoms';

  @override
  String get cycleSymptomCramps => 'Cramps';

  @override
  String get cycleSymptomHeadache => 'Headache';

  @override
  String get cycleSymptomBloating => 'Bloating';

  @override
  String get cycleSymptomFatigue => 'Fatigue';

  @override
  String get cycleSymptomMoodChanges => 'Mood changes';

  @override
  String get cycleSymptomBreastTenderness => 'Breast tenderness';

  @override
  String get cycleSymptomAcne => 'Acne';

  @override
  String get cycleSymptomCravings => 'Cravings';

  @override
  String get cycleSymptomIntensity => 'Overall symptom intensity';

  @override
  String get cycleSymptomIntensityHelp =>
      'Rate the combined impact of the selected symptoms. This can support future comparisons.';

  @override
  String get cycleSymptomIntensityVeryMild => '1 · Very mild';

  @override
  String get cycleSymptomIntensityMild => '2 · Mild';

  @override
  String get cycleSymptomIntensityModerate => '3 · Moderate';

  @override
  String get cycleSymptomIntensityStrong => '4 · Strong';

  @override
  String get cycleSymptomIntensityVeryStrong => '5 · Very strong';

  @override
  String cycleSymptomIntensitySummary(int intensity) {
    return 'Symptom intensity: $intensity/5';
  }

  @override
  String get cycleNotes => 'Notes (optional)';

  @override
  String cycleEntryDetails(Object date, Object flow) {
    return '$date · $flow';
  }

  @override
  String get cycleDeleteTitle => 'Delete this cycle entry?';

  @override
  String get cycleDeleteBody =>
      'This permanently removes the entry from this device.';

  @override
  String get cycleSaveFailed => 'The cycle entry could not be saved.';

  @override
  String get cycleInsightsTitle => 'Cross-data comparisons';

  @override
  String get cycleInsightsSubtitle =>
      'Capi compares recorded bleeding days with other explicitly tracked cycle days.';

  @override
  String cycleCoverage(int tracked, int meals, int workouts, int health) {
    return '$tracked cycle days · meals on $meals · workouts on $workouts · health data on $health';
  }

  @override
  String get cycleInsightsNotReady =>
      'Record at least two bleeding days and two days without bleeding that also contain the same kind of data.';

  @override
  String get cycleMetricMealEnergy => 'Logged meal energy';

  @override
  String get cycleMetricWorkoutMinutes => 'Logged workout duration';

  @override
  String get cycleMetricSleep => 'Sleep';

  @override
  String get cycleMetricRestingHeartRate => 'Resting heart rate';

  @override
  String cycleComparison(
    Object bleeding,
    Object unit,
    int bleedingDays,
    Object other,
    int otherDays,
  ) {
    return 'Bleeding days: $bleeding $unit ($bleedingDays days) · other days: $other $unit ($otherDays days)';
  }

  @override
  String get cycleAssociationDisclaimer =>
      'These are descriptive associations in your recorded data. They do not show cause, predict fertility or periods, or provide medical advice.';

  @override
  String cycleTrackingAction(int count) {
    return 'Cycle tracking ($count)';
  }

  @override
  String get quickStartCycleTitle => 'Cycle';

  @override
  String get quickStartCycleSubtitle => 'Record today\'s bleeding or symptoms.';

  @override
  String get quickStartCycleAction => 'Open cycle tracking';

  @override
  String get settings => 'Settings';

  @override
  String get settingsCycleTrackingTitle => 'Enable cycle tracking';

  @override
  String get settingsCycleTrackingSubtitle =>
      'Off by default. It appears in Quick start and Trends only after you enable it. Turning it off hides the feature without deleting saved entries.';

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
  String get medicationSafetySection => 'Safety notices';

  @override
  String get medicationReconciliationSection => 'Medication list review';

  @override
  String get medicationPlanActions => 'Plan actions';

  @override
  String get newMedicationPlan => 'New';

  @override
  String get startNewPlanFromThisPlan => 'Start a new plan from this one';

  @override
  String get startNewPlanFromThisPlanDetail =>
      'Creates an editable local starting point. It does not change this archived plan or its documented intakes, and it is not a recommendation.';

  @override
  String get newPlanFromDocumentedPlan => 'New plan from documented plan';

  @override
  String get newPlanFromDocumentedPlanNotice =>
      'This is an editable starting point, not a recommendation. It does not change the archived source or its documented intakes. Check every product field. Confirm daily times and the food-related note again. Start and end dates, reminders, archive state, intake history, safety results, and identity trust are not copied.';

  @override
  String get editMedicationPlan => 'Edit medication plan';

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
  String medicationIntakeAvailableAt(Object time) {
    return 'Available to document at $time.';
  }

  @override
  String get documentedMedicationContext => 'Recorded context';

  @override
  String medicationPlanStartsOn(Object date) {
    return 'Plan starts on $date';
  }

  @override
  String get medicationPlanFutureDetail =>
      'Intake can be recorded from this date. If local notifications are available, reminders start then.';

  @override
  String medicationPlanEndedOn(Object date) {
    return 'Plan ended on $date';
  }

  @override
  String get medicationPlanEndedDetail =>
      'Intake actions are unavailable; no new reminders are scheduled.';

  @override
  String medicationPlanArchivedOn(Object date) {
    return 'Plan archived on $date';
  }

  @override
  String get medicationPlanArchivedDetail =>
      'This historical plan is retained. New intake actions and reminders are unavailable; historical observations can still be corrected before the archive time.';

  @override
  String medicationObservationDetails(Object recordedAt, int severity) {
    return '$recordedAt · burden $severity/5 · no causal claim';
  }

  @override
  String get intakeTaken => 'Taken';

  @override
  String get intakeMissed => 'Missed';

  @override
  String medicationIntakeRecorded(Object status) {
    return '$status was documented. You can undo this change.';
  }

  @override
  String get medicationIntakeUndo => 'Undo';

  @override
  String get medicationIntakeSaveFailed =>
      'Could not document the intake. Check the plan and try again.';

  @override
  String get medicationIntakeNotDueYet =>
      'This planned intake is not due yet, so it was not documented.';

  @override
  String get medicationIntakeRemoved => 'The intake record was removed.';

  @override
  String get medicationIntakeRestored =>
      'The previous intake status was restored.';

  @override
  String get medicationIntakeUndoFailed =>
      'Could not undo the intake. Check the current status and try again.';

  @override
  String get medicationWellbeing => 'Wellbeing';

  @override
  String get archiveMedicationPlan => 'End and archive';

  @override
  String get archiveMedicationPlanQuestion =>
      'End and archive this plan today?';

  @override
  String get archiveMedicationPlanDetail =>
      'This stops reminders and active tracking today. The plan, documented intakes, observations, and report history stay on this device.';

  @override
  String get permanentlyDeleteMedicationPlan => 'Permanently delete';

  @override
  String get permanentlyDeleteMedicationPlanQuestion =>
      'Permanently delete this plan and its history?';

  @override
  String get permanentlyDeleteMedicationPlanDetail =>
      'This permanently removes the plan, related intake events, and observations from this device. It cannot be undone.';

  @override
  String get deletePermanently => 'Delete permanently';

  @override
  String get missedMedicationSafetyNote =>
      'Never make up missed doses without the package information or professional advice.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get addSupplement => 'Add supplement';

  @override
  String get addMedication => 'Add medication';

  @override
  String get medicationQuickAdd => 'Quick add';

  @override
  String get medicationQuickAddHelp =>
      'Fills the listed package strength and form only. Check the current label; this is not dosing or schedule advice.';

  @override
  String get productTradeName => 'Product/trade name';

  @override
  String get scanMedicationBarcode => 'Scan medication barcode';

  @override
  String get scanSupplementBarcode => 'Scan supplement barcode';

  @override
  String get medicationBarcodeScannerTitle => 'Scan medication package';

  @override
  String get supplementBarcodeScannerTitle => 'Scan supplement package';

  @override
  String get productBarcodeScannerInstructions =>
      'Hold the package barcode inside the frame. Scanning stays on this device until you choose an online lookup.';

  @override
  String get medicationBarcodeNotSupported =>
      'This is not a supported U.S. medication NDC barcode. Try the package UPC, GS1 DataMatrix, or GS1-128 code.';

  @override
  String get supplementBarcodeNotSupported =>
      'This is not a valid product UPC or GTIN. Try another barcode on the supplement package.';

  @override
  String get productBarcodeLookupHelp =>
      'The camera reads the package code locally. After a valid scan, an online U.S. catalog lookup starts only with your consent. Always compare the result with the current package.';

  @override
  String get productBarcodeSearching => 'Looking up the scanned product…';

  @override
  String get productBarcodeLookupUnavailable =>
      'The scanned product could not be looked up. Nothing was changed.';

  @override
  String medicationBarcodeNoResults(Object barcode) {
    return 'No active U.S. RxNorm medication matched barcode $barcode. Nothing was changed; enter the package details manually.';
  }

  @override
  String supplementBarcodeNoResults(Object barcode) {
    return 'No exact U.S. supplement-label match was found for barcode $barcode. Nothing was changed; enter the package details manually.';
  }

  @override
  String get medicationBarcodeResults => 'Medication barcode matches (U.S.)';

  @override
  String medicationBarcodeCandidateReview(Object ndc) {
    return 'NDC $ndc · Active RxNorm product. Compare the name and strength with the package; dose and schedule are not filled.';
  }

  @override
  String get supplementBarcodeResults => 'Supplement barcode matches (U.S.)';

  @override
  String get supplementBarcodeCandidateReview =>
      'Exact DSLD barcode match. Review the label record before copying names; it is not a current formulation or safety check.';

  @override
  String get rxNormBarcodeConsentTitle => 'Look up this medication barcode?';

  @override
  String get rxNormBarcodeConsentDetail =>
      'Capi will send only the NDC candidates derived from the scanned package barcode and necessary network metadata to RxNorm, a U.S. National Library of Medicine service. Profile, diary, dose, schedule, and safety data are not sent. A match is a product transcription aid, not prescribing or safety advice. You can turn this lookup off later.';

  @override
  String get enableRxNormBarcodeLookup => 'Look up barcode';

  @override
  String get dsldBarcodeConsentTitle => 'Look up this supplement barcode?';

  @override
  String get dsldBarcodeConsentDetail =>
      'Capi will send only the scanned UPC/GTIN and necessary network metadata to the U.S. NIH Dietary Supplement Label Database. To verify an exact match, it may retrieve the returned label records and compare their stored barcode. Profile, diary, dose, schedule, and safety data are not sent. Label data may be historical and is not a current formulation, quality, or safety check. You can turn this lookup off later.';

  @override
  String get enableDsldBarcodeLookup => 'Look up barcode';

  @override
  String get productNameLocalNoMatches =>
      'No on-device ingredient identity match for this product name. Your product name stays unchanged; check the current package label before adding an ingredient.';

  @override
  String get productNameLocalIngredientMatches =>
      'On-device ingredient matches';

  @override
  String get productNameLocalIngredientMatchesHelp =>
      'Select a match to add only its ingredient identity. Your product name stays unchanged; enter and verify the actual amount, unit, dosage form, and schedule.';

  @override
  String get productNameOnlineLookup => 'Search this product name online';

  @override
  String get productNameOnlineSearchRequirements =>
      'Online product lookup needs a safe 2–120-character product name. Your local product text stays unchanged.';

  @override
  String get activeIngredientsAndDoses => 'Active ingredients and doses';

  @override
  String get ingredientEntryHelp =>
      'Search the on-device ingredient catalog, choose a name, then enter the actual amount and unit. Identity-only matches are marked, must be confirmed, and are not safety-checked.';

  @override
  String get searchLocalIngredient => 'Search on-device ingredient catalog';

  @override
  String get searchLocalIngredientHint =>
      'Name or package text, e.g. sertraline 50 mg';

  @override
  String get searchLocalIngredientMinimum =>
      'Type at least 2 characters to search the on-device catalog.';

  @override
  String get localIngredientNoMatches =>
      'No on-device identity match. Check the current package label, search online only if you choose to, or add a clearly marked unresolved ingredient.';

  @override
  String get ingredientOnlineSearchRequirements =>
      'Online identity or supplement-label lookup needs a safe 2–120-character term. Your text remains local.';

  @override
  String get localIngredientSearchUnavailable =>
      'The on-device ingredient catalog is unavailable. You can still add a clearly marked unresolved ingredient.';

  @override
  String localIngredientCandidateAlias(Object alias) {
    return 'Capi catalog match: $alias';
  }

  @override
  String localIngredientCandidateSelected(Object ingredient) {
    return 'Capi catalog match: $ingredient';
  }

  @override
  String get localIngredientCandidateSafetyNotice =>
      'This Capi catalog match is an identity candidate, not a dose or safety result. The raw name is checked again before storage.';

  @override
  String get documentedIngredientSuggestions => 'Previously documented locally';

  @override
  String get documentedIngredientSuggestionsHelp =>
      'Uses only this saved ingredient name. Re-enter and confirm the current amount, unit, and schedule; choose a trusted on-device catalog match separately if offered.';

  @override
  String get documentedIngredientNameOnly =>
      'Name only — not a dose, schedule, or safety result.';

  @override
  String get documentedSupplementProductSuggestions =>
      'Your documented supplement products';

  @override
  String get documentedSupplementProductSuggestionsHelp =>
      'Uses only this saved product name. It does not reuse ingredients, amounts, form, schedule, supply, or safety status.';

  @override
  String get documentedSupplementProductNameOnly =>
      'Product name only — no ingredients, dose, schedule, supply, or safety result.';

  @override
  String get useTrustedLocalCatalogMatch =>
      'Use trusted on-device catalog match';

  @override
  String identityOnlyCatalogCandidateAlias(Object alias) {
    return 'On-device identity-only match: $alias — not safety-checked.';
  }

  @override
  String rxNormLocalIdentityAlias(Object alias) {
    return 'Offline U.S. RxNorm identity match: $alias — may be a constituent; verify package label; not safety-checked.';
  }

  @override
  String get rxNormLocalIdentitySelected =>
      'Offline U.S. RxNorm identity — not safety-checked';

  @override
  String get rxNormLocalIdentityWarning =>
      'This offline U.S. RxNorm match is an identity suggestion only. It may be a constituent rather than the medication\'s active ingredient. Verify the package label, then check the ingredient name and enter your actual dose; it is not a dose, schedule, or safety result.';

  @override
  String get addUnresolvedIngredient => 'Add as unresolved ingredient';

  @override
  String unresolvedIngredientAddConfirmation(Object ingredient) {
    return 'Add “$ingredient” as an unresolved ingredient? It cannot be reliably safety-checked, and this is not a safety result.';
  }

  @override
  String get unresolvedIngredient => 'Unresolved — not safety-checked';

  @override
  String get unresolvedIngredientSafetyWarning =>
      'Unresolved — cannot be reliably safety-checked. This is not a safety result.';

  @override
  String get ingredientName => 'Ingredient name';

  @override
  String get ingredientAmount => 'Amount';

  @override
  String get ingredientUnit => 'Unit';

  @override
  String get selectIngredientUnit => 'Select unit';

  @override
  String get removeIngredient => 'Remove ingredient';

  @override
  String get ingredientDoseAndUnitRequired =>
      'Enter a positive amount and select a unit for every ingredient.';

  @override
  String get ingredientAlreadyAdded =>
      'This ingredient is already in the product.';

  @override
  String get invalidIngredientName =>
      'Enter a safe ingredient name of up to 120 characters.';

  @override
  String get confirmEditedUnresolvedIngredient =>
      'Confirm edited unresolved ingredient';

  @override
  String editedUnresolvedIngredientConfirmation(Object ingredient) {
    return 'The edited candidate is now unresolved. Keep “$ingredient” as a free-text ingredient? It cannot be reliably safety-checked, and this is not a safety result.';
  }

  @override
  String get confirmDocumentedPlanIngredient => 'Confirm documented ingredient';

  @override
  String documentedPlanIngredientConfirmation(Object ingredient) {
    return 'Use “$ingredient” only as an unresolved name from the earlier plan? Verify the current package label. It is not a current identity, dose, schedule, or safety result.';
  }

  @override
  String get confirmRxNormIdentityIngredient =>
      'Confirm RxNorm identity ingredient';

  @override
  String rxNormLocalIdentityConfirmation(Object ingredient) {
    return 'Keep “$ingredient” as an offline U.S. RxNorm identity-only ingredient? It may be a constituent rather than the medication\'s active ingredient. Verify the package label. It is not safety-checked and is not a dose, schedule, or safety result.';
  }

  @override
  String get searchRxNormOnline => 'Search RxNorm online';

  @override
  String get rxNormOnlineSearchHelper =>
      'Manual U.S. identity lookup. It runs only when you tap this button; typing stays local.';

  @override
  String get searchRxNormProductOnline =>
      'Search this product name in RxNorm (U.S.)';

  @override
  String get rxNormProductOnlineSearchHelper =>
      'Only after you tap, Capi sends this product/trade name and normal network metadata to RxNorm. Suggestions are temporary; selecting one adds only an unresolved name for manual ingredient review.';

  @override
  String get searchRxNormApproximateOnline =>
      'Find close RxNorm names (manual review)';

  @override
  String get rxNormApproximateSearchHelper =>
      'For a misspelled or near term after no exact result. It runs only when you tap; suggestions are approximate and need manual review.';

  @override
  String get rxNormConsentTitle => 'Enable RxNorm identity lookup?';

  @override
  String get rxNormConsentDetail =>
      'To enable future RxNorm searches from this device, Capi sends the complete text entered in the separate lookup field — for example a product, trade, or ingredient name — and technically required network metadata to RxNorm, a U.S. National Library of Medicine service. Do not enter health or personal notes in that field. Capi does not add your profile, diary, medication plan, dose, schedule, or safety data. Candidates are manual identity suggestions, not a dose, schedule, or safety result. You can turn this setting off later.';

  @override
  String get enableRxNormLookup => 'Enable RxNorm lookup';

  @override
  String get rxNormSearchResults => 'RxNorm manual identity suggestions (U.S.)';

  @override
  String get rxNormNoResults =>
      'RxNorm returned no identity suggestions for the typed term. Nothing was saved; check the current package label.';

  @override
  String get rxNormCandidateManualReview =>
      'Review manually; no dose, schedule, or safety result.';

  @override
  String get rxNormProductSearchResults =>
      'RxNorm product-name suggestions (U.S.)';

  @override
  String get rxNormProductCandidateManualReview =>
      'Product-name suggestion — add only for manual ingredient review; no dose, schedule, or safety result.';

  @override
  String get rxNormApproximateSearchResults =>
      'Approximate RxNorm suggestions (U.S.)';

  @override
  String get rxNormNoApproximateResults =>
      'RxNorm returned no close-name suggestions for the typed term. Nothing was saved; check the spelling and current package label.';

  @override
  String get rxNormApproximateCandidateManualReview =>
      'Approximate match — review manually; no dose, schedule, or safety result.';

  @override
  String get rxNormSourceAttribution =>
      'Publicly available U.S. National Library of Medicine RxNorm data. NLM does not endorse or recommend this app or any product.';

  @override
  String get searchDsldOnline => 'Search U.S. supplement labels online';

  @override
  String get dsldOnlineSearchHelper =>
      'Supplement-label lookup only. It runs only when you tap this button; typing stays local.';

  @override
  String get searchDsldProductOnline =>
      'Search U.S. supplement labels for this product';

  @override
  String get dsldProductOnlineSearchHelper =>
      'Only after you tap, Capi sends this product/trade name and normal network metadata to the NIH supplement-label database. Results are temporary and require manual review.';

  @override
  String get dsldConsentTitle => 'Enable U.S. supplement-label lookup?';

  @override
  String get dsldConsentDetail =>
      'To enable future U.S. supplement-label searches from this device, Capi will send only the typed product or ingredient term and normal network metadata to the NIH Dietary Supplement Label Database. It does not send your profile, diary, medication plan, dose, schedule, or safety data. Results are U.S. label references, not a current formulation, dose, schedule, or safety result. You can turn this setting off later.';

  @override
  String get enableDsldLookup => 'Enable supplement-label lookup';

  @override
  String get dsldSearchResults => 'U.S. supplement-label candidates';

  @override
  String get dsldNoResults =>
      'No U.S. supplement-label candidates were returned for the typed term. Nothing was saved; check the current package label.';

  @override
  String get dsldProductSearchResults =>
      'U.S. supplement-label suggestions for this product';

  @override
  String get dsldProductSearchResultsHelper =>
      'Select a label to review it before any names are copied. Nothing is saved automatically.';

  @override
  String get dsldSourceAttribution =>
      'U.S. NIH Office of Dietary Supplements label data. It is not a current formulation, availability, quality, or endorsement check.';

  @override
  String get dsldUsLabelCandidate => 'U.S. supplement-label candidate';

  @override
  String dsldBrandCandidate(Object brand) {
    return 'Brand: $brand · U.S. supplement-label candidate';
  }

  @override
  String get dsldLabelDetailTitle => 'Retrieve this U.S. label?';

  @override
  String dsldLabelDetailConfirmation(Object labelId) {
    return 'Capi will send only the selected DSLD label ID ($labelId) and normal network metadata to retrieve label details. This is a separate request; no profile, diary, medication plan, dose, schedule, or safety data is sent.';
  }

  @override
  String get retrieveDsldLabelDetails => 'Retrieve label details';

  @override
  String get dsldLabelLoading => 'Retrieving selected U.S. label…';

  @override
  String get dsldLabelUnavailable =>
      'The selected online label details are unavailable. Nothing was saved.';

  @override
  String get dsldLabelReviewTitle => 'Review U.S. supplement label';

  @override
  String dsldMarketStatus(Object status) {
    return 'Market status: $status';
  }

  @override
  String get dsldMarketOnMarket => 'listed as on market';

  @override
  String get dsldMarketOffMarket => 'listed as off market';

  @override
  String get dsldMarketUnknown => 'not stated';

  @override
  String dsldEntryDate(Object date) {
    return 'Label entry date: $date';
  }

  @override
  String get dsldEntryDateUnknown => 'Label entry date: not stated';

  @override
  String get dsldLabelReferenceNotice =>
      'Declared label amounts are reference only. They are not your actual dose, schedule, or medical advice.';

  @override
  String dsldDeclaredAmountReference(Object amounts) {
    return 'Declared per serving (reference only): $amounts';
  }

  @override
  String get dsldNoDeclaredAmount =>
      'No declared per-serving amount is available in this label record.';

  @override
  String get noDsldDeclaredIngredients =>
      'No declared ingredients are available in this label record.';

  @override
  String get addDsldIngredientRawName => 'Add name only (enter your dose)';

  @override
  String get copyDsldLabelFacts => 'Copy label name and ingredient names';

  @override
  String get copyDsldLabelFactsHelp =>
      'Copies only names for review. Declared amounts, units, schedule, and safety are not copied.';

  @override
  String get externalCatalogSearchUnavailable =>
      'Online catalog search is unavailable right now. Nothing was saved.';

  @override
  String get openFoodFactsTextSearchConsentTitle =>
      'Allow Open Food Facts on this device?';

  @override
  String openFoodFactsTextSearchConsentRequestedTerm(String productName) {
    return 'Open Food Facts will be searched for “$productName”. Only this previously shown product name is sent.';
  }

  @override
  String get openFoodFactsTextSearchConsentExclusions =>
      'Capi never adds your profile, meals, health records, medications, or intake plans. Only technical connection metadata is sent in addition to the product name.';

  @override
  String get openFoodFactsTextSearchConsentStorage =>
      'Open Food Facts is a worldwide community database. After you type at least 3 characters and pause, online results refresh alongside results from this device. Requests are paced to protect the service. Results are never saved or adopted automatically. Permission is stored only on this device and can be turned off later in Settings.';

  @override
  String get openFoodFactsTextSearchConsentDeny => 'Don’t allow';

  @override
  String get openFoodFactsTextSearchConsentAllow => 'Allow and search';

  @override
  String get mealFavoriteSaveFailed => 'Could not save favorite.';

  @override
  String get localSpeechRecognitionUnavailable =>
      'Local speech recognition is unavailable on this device.';

  @override
  String get mealSaveFailed => 'Could not save locally.';

  @override
  String get manualFoodReviewOnlineTitle => 'Review online values with package';

  @override
  String get manualFoodReviewLabelTitle => 'Transcribe nutrition label';

  @override
  String get manualFoodReviewOnlineInstructions =>
      'The suggested values are only a working aid. Check them per 100 g or 100 ml against the current package. Decimal values may use a comma or period; do not use thousands separators.';

  @override
  String get manualFoodReviewLabelInstructions =>
      'Enter the values per 100 g or 100 ml directly from the manufacturer label. Decimal values may use a comma or period; do not use thousands separators.';

  @override
  String get manualFoodReviewOnlineNoFurtherSearch =>
      'This form does not start another online search. The values are saved locally only after your review.';

  @override
  String get manualFoodReviewLabelNoFurtherSearch =>
      'This form does not start an online search. The values are saved locally only after your review.';

  @override
  String get manualFoodReviewCurrentPackage =>
      'I compared the product name, barcode, and values with the current package.';

  @override
  String get manualFoodReviewRequired =>
      'Confirm the review to save the local entry.';

  @override
  String get manualFoodOnlineProductMetadataCleared =>
      'The product name or barcode changed. Online package and allergen details will not be saved.';

  @override
  String get manualFoodOnlineProductMetadataTitle =>
      'Reported online product details';

  @override
  String manualFoodOnlineAllergenTags(Object tags) {
    return 'Reported allergens: $tags';
  }

  @override
  String manualFoodOnlineTraceTags(Object tags) {
    return 'Reported traces: $tags';
  }

  @override
  String manualFoodOnlineIngredientAnalysisTags(Object tags) {
    return 'Reported ingredient analysis: $tags';
  }

  @override
  String manualFoodOnlineSafetyCategories(Object tags) {
    return 'Reported food categories: $tags';
  }

  @override
  String get manualFoodOnlineMetadataNotReported => 'Not reported';

  @override
  String get manualFoodOnlineAllergenDataIncomplete =>
      'The online source did not provide both allergen and trace fields. This entry will remain unclear for allergy screening.';

  @override
  String get manualFoodOnlineAllergenDataUnknownTerms =>
      'Some reported allergen or trace terms are not understood locally. This entry will remain unclear for allergy screening.';

  @override
  String get manualFoodOnlineAllergenDataRequiresReview =>
      'Online data alone cannot show that no allergens are listed. Check these details against the current package.';

  @override
  String get manualFoodOnlineProductMetadataReview =>
      'I checked the reported allergens, traces, ingredient analysis, and food categories against the current package.';

  @override
  String get manualFoodOnlineProductMetadataReviewRequired =>
      'Confirm the online product details to save them locally.';

  @override
  String manualFoodReportedServingQuantity(Object quantity) {
    return 'Reported serving quantity: $quantity';
  }

  @override
  String get manualFoodServingLabelOptional => 'Serving label (optional)';

  @override
  String get manualFoodServingLabelHelper =>
      'Copy the serving wording from the package, for example \"1 slice (30 g)\".';

  @override
  String get manualFoodServingQuantityOptional =>
      'Listed serving amount (g/ml, optional)';

  @override
  String get manualFoodServingQuantityHelper =>
      'Enter the number printed for this serving. A label and amount are saved together.';

  @override
  String get manualFoodServingBothRequired =>
      'Enter both the serving label and listed amount, or leave both blank.';

  @override
  String get manualFoodServingLabelInvalid =>
      'Use a short, visible serving label from the package.';

  @override
  String get manualFoodServingQuantityInvalid =>
      'Enter one explicit gram amount from the serving label, between 0 and 5000.';

  @override
  String manualFoodConfidenceStatement(Object confidence) {
    return 'Confidence: $confidence. A meal entry is created only after a separate confirmation.';
  }

  @override
  String get manualFoodConfidenceManufacturer => 'manufacturer label';

  @override
  String get manualFoodConfidenceVerified => 'verified';

  @override
  String get manualFoodConfidenceCommunity =>
      'community value, reviewed locally';

  @override
  String get manualFoodConfidenceEstimated => 'estimate';

  @override
  String get manualFoodConfidenceGeneric => 'general data value';

  @override
  String get manualFoodSourceManualLabel =>
      'Manually transcribed manufacturer label';

  @override
  String get manualFoodDuplicateBarcode =>
      'This barcode is already saved. The existing entry was not replaced. Change the barcode or select the existing entry.';

  @override
  String get manualFoodSaveFailed => 'Could not save product.';

  @override
  String get photoAiPayloadConsentTitle => 'Confirm external payload';

  @override
  String photoAiPayloadConsentDetail(Object kilobytes, Object characters) {
    return 'The following will be sent:\\n\\n• this compressed photo ($kilobytes KB)\\n• up to $characters characters of locally recognized OCR text\\n• a technical extraction instruction\\n\\nThe OCR text may combine up to three local label views. Only this primary photo is sent; other views stay on this device.\\n\\nYour profile, medications, health data, earlier meals, and device identifiers are not sent. The configured provider may process the request under its own terms.';
  }

  @override
  String get photoAiPayloadConsentDeny => 'Do not send';

  @override
  String get photoAiPayloadConsentApprove => 'Send once';

  @override
  String get photoLocalAiPayloadConsentTitle =>
      'Analyze with your local vision model?';

  @override
  String photoLocalAiPayloadConsentDetail(Object kilobytes, Object characters) {
    return 'The following will be sent only to your configured local model address:\\n\\n• this compressed photo ($kilobytes KB)\\n• up to $characters characters of locally recognized OCR text\\n• a structured extraction instruction\\n\\nCapi does not contact an external AI provider for this analysis. If the model runs on another device, the payload travels over your local network; HTTP traffic is not encrypted and the model server controls any retention.\\n\\nYour profile, medications, health data, earlier meals, and device identifiers are not included.';
  }

  @override
  String get photoLocalAiPayloadConsentDeny => 'Cancel';

  @override
  String get photoLocalAiPayloadConsentApprove => 'Analyze locally';

  @override
  String get photoCaptureTitle => 'Food photo';

  @override
  String get photoCaptureLocalPrivacyNotice =>
      'This photo stays in the active capture flow for barcode and text recognition. A configured local or external vision model receives it only after your separate confirmation.';

  @override
  String get photoCaptureCamera => 'Camera';

  @override
  String get photoCaptureGallery => 'Gallery';

  @override
  String get photoCaptureLiveLabelScan => 'Live label scan';

  @override
  String get liveLabelScanTitle => 'Live ingredient scan';

  @override
  String get liveLabelScanInstructions =>
      'Hold the ingredient list inside the frame. Recognized words are outlined live; text becomes stable when at least 70% of matching frames agree. Tap the label to refocus. Recognition stays on this device and is not an all-clear.';

  @override
  String get liveLabelScanCameraUnavailable =>
      'The live camera is unavailable. You can still use a photo from the camera or gallery.';

  @override
  String liveLabelScanProgress(int frames, int lines) {
    return 'Frames checked: $frames · stable lines: $lines';
  }

  @override
  String get liveLabelScanWaiting =>
      'Waiting for matching text. Stable text alone is not an all-clear.';

  @override
  String get liveLabelScanIncomplete =>
      'Some text is stable, but this scan is incomplete and cannot clear the label.';

  @override
  String get liveLabelScanReady =>
      'Text is ready for label-only review; it is not an all-clear.';

  @override
  String get liveLabelScanEnd => 'End scanning';

  @override
  String liveLabelScanConflict(Object terms) {
    return 'Found: $terms';
  }

  @override
  String get liveLabelScanClear =>
      'No matching ingredients found in this complete scan.';

  @override
  String get liveLabelScanNoMatchSoFar =>
      'No matching ingredients found so far. Keep scanning — this is not an all-clear.';

  @override
  String get liveLabelScanUnclear =>
      'Keep scanning — this label is not clear yet.';

  @override
  String get liveLabelScanNotConfigured =>
      'Set up a food profile before screening ingredients.';

  @override
  String photoCaptureBarcodeTitle(Object barcode) {
    return 'Barcode $barcode';
  }

  @override
  String get photoCaptureBarcodeCacheThenOptionalOnline =>
      'The local catalog is checked first; an allowed Open Food Facts lookup may follow.';

  @override
  String get photoCaptureBarcodeLocalOnly =>
      'Only the local food catalog is searched.';

  @override
  String get photoCaptureSearchBarcode => 'Search barcode';

  @override
  String photoCaptureLabelViews(int accepted, int maximum) {
    return 'Label views: $accepted/$maximum';
  }

  @override
  String get photoCaptureAddLabelView => 'Add label view';

  @override
  String get photoCaptureOcrTextLabel =>
      'Locally recognized text — review and correct it';

  @override
  String get photoCaptureSavingLabelReview => 'Saving label review…';

  @override
  String get photoCaptureSaveLabelReview => 'Save label review locally';

  @override
  String get photoCaptureSaveLabelReviewHint =>
      'Saves only the OCR text and local check in encrypted review history; it does not create a food or diary entry.';

  @override
  String get photoCaptureSaveCrossCheckedReview =>
      'Save product and label check locally';

  @override
  String get photoCaptureSaveCrossCheckedReviewHint =>
      'Saves the current product data and captured label as one local check. The result stays unclear if they disagree or you do not confirm that the ingredients came from the same physical package as the scanned barcode.';

  @override
  String get photoCaptureLabelReviewUnavailable =>
      'The local check is loading or unavailable. The label review was not saved.';

  @override
  String photoCaptureNutrientCandidates(int count) {
    return 'Label nutrient candidates ($count)';
  }

  @override
  String get photoCaptureNutrientCandidatesHint =>
      'Values come from OCR text. Check the original label before creating a food.';

  @override
  String get photoCaptureAnalyzeMeal => 'Analyze photo with vision model';

  @override
  String get photoCaptureAiDisabled =>
      'Configure a local vision model such as Ollama or LM Studio, or turn on an external AI provider in Settings. The photo and local OCR text are sent only after your confirmation.';

  @override
  String get photoCaptureAiNeedsPhoto =>
      'A live label scan stays on this device and cannot be used for meal image analysis.';

  @override
  String get photoCaptureAiCandidates => 'AI candidates';

  @override
  String photoCaptureEstimateDetails(int minimum, int maximum, int confidence) {
    return 'Estimate: $minimum–$maximum g · Confidence: $confidence%';
  }

  @override
  String get photoCaptureConfirmFoods => 'Confirm foods';

  @override
  String get photoCaptureMaximumLabelViewsReached =>
      'Three label views are already recorded. Check the original label.';

  @override
  String get photoCaptureImageInvalid =>
      'The selected image is empty or larger than 8 MB.';

  @override
  String get photoCaptureOcrTextTooLong =>
      'This view contains too much OCR text. Take a closer photo of only the label.';

  @override
  String get photoCaptureOcrNoText =>
      'No text was recognized in this view. Check the label directly or photograph it again.';

  @override
  String get photoCaptureRecognitionFailed =>
      'Local image recognition failed. You can choose another photo.';

  @override
  String get photoCaptureBarcodeNotFound =>
      'No product found. Check the label.';

  @override
  String get photoCaptureBarcodeLookupFailed => 'Barcode lookup failed.';

  @override
  String get photoCaptureLabelTextInvalid =>
      'The label text cannot be saved. Check the visible text.';

  @override
  String get photoCaptureSaveLabelReviewTitle => 'Save label review?';

  @override
  String get photoCaptureSaveLabelReviewDetail =>
      'The currently displayed local label text and this text check are saved in encrypted review history. No food or diary entry is created. You can delete the entry individually or all at once later.';

  @override
  String get photoCaptureSaveCrossCheckedReviewTitle =>
      'Save product and label check?';

  @override
  String get photoCaptureSaveCrossCheckedReviewDetail =>
      'This saves the current product data and captured label as one local check. The result stays unclear if they disagree or you do not confirm that the ingredients came from the same physical package as the scanned barcode.';

  @override
  String get photoCaptureDoNotSave => 'Do not save';

  @override
  String get photoCaptureLabelReviewSaved =>
      'Label review saved locally. No diary entry was created.';

  @override
  String get photoCaptureCrossCheckedReviewSaved =>
      'Product and label check saved locally.';

  @override
  String get photoCaptureLabelReviewSaveFailed =>
      'Could not save label review.';

  @override
  String get photoCaptureAnalysisFailed =>
      'Analysis failed. Check the endpoint, model, key, and network.';

  @override
  String get photoCaptureSafetyConflictTitle =>
      'Profile-relevant note in OCR text';

  @override
  String get photoCaptureSafetyConflictTraceDetail =>
      'A possible trace warning was recognized. Check the label.';

  @override
  String get photoCaptureSafetyConflictDetail =>
      'A profile-relevant term was recognized. Check the label.';

  @override
  String get photoCaptureSafetyProfileNotConfiguredTitle =>
      'No shopping profile set up';

  @override
  String get photoCaptureSafetyProfileNotConfiguredDetail =>
      'Add allergies, intolerances, or dietary profiles to interpret OCR notes.';

  @override
  String get photoCaptureSafetyUnclearTitle =>
      'OCR text is not enough for an all-clear';

  @override
  String get photoCaptureSafetyUnclearDetail =>
      'No matching term was recognized. A photo can still be incomplete or read incorrectly, so there is no green clearance.';

  @override
  String get photoCaptureOcrGuidanceNoText =>
      'No readable OCR text. Check the label directly or photograph it again.';

  @override
  String photoCaptureOcrGuidanceOneView(int maximum) {
    return '1 of $maximum label views. Another view may reveal hidden text; it is not an all-clear.';
  }

  @override
  String photoCaptureOcrGuidancePartialViews(int accepted, int maximum) {
    return '$accepted of $maximum label views. The text remains unverified OCR and is not an all-clear.';
  }

  @override
  String photoCaptureOcrGuidanceFullViews(int maximum) {
    return '$maximum of $maximum label views. The text remains unverified OCR and is not an all-clear.';
  }

  @override
  String photoCaptureOcrCharacterLimit(int maximum) {
    return 'Visible OCR text is limited to $maximum characters; check the original label.';
  }

  @override
  String get photoCaptureOcrNoLiveProof =>
      'This text was not captured as one complete live scan. It cannot give an all-clear.';

  @override
  String get photoCaptureOcrTextChanged =>
      'The displayed text changed after scanning. Scan the label again without editing it.';

  @override
  String get photoCaptureOcrMissingIngredientStart =>
      'The Ingredients heading was not read. Capture the heading and list together.';

  @override
  String get photoCaptureOcrMissingIngredientEnd =>
      'The end of the ingredient list was not read. Capture the complete list through the next section.';

  @override
  String get photoCaptureOcrNeedSteadierScan =>
      'The ingredient text was not stable across enough frames. Hold the package still and scan again.';

  @override
  String get photoCaptureOcrDisconnectedFrames =>
      'The scan was interrupted or changed labels. Start a new scan of one package.';

  @override
  String get photoCaptureOcrAmbiguousAllergenTerm =>
      'A word may be a misread allergen. Check the original package label.';

  @override
  String get photoCaptureOcrEditedText =>
      'Edited text cannot give an all-clear. Scan the label again without editing it.';

  @override
  String get photoCaptureOcrTooManyViews =>
      'Too many label views were combined. Start a new scan of one package.';

  @override
  String get photoCaptureOcrLineLimit =>
      'The scan reached its line limit. Check the original label or scan fewer lines at once.';

  @override
  String get photoMealReviewTitle => 'Confirm meal';

  @override
  String get photoMealReviewInstructions =>
      'AI candidates are only hints. Include only suitable candidates, choose the local food yourself, and check the amount. Only then is it saved.';

  @override
  String photoMealModelRange(Object minimum, Object maximum) {
    return 'Model range: $minimum–$maximum g. Not mapped.';
  }

  @override
  String get photoMealCopyCandidateToSearch =>
      'Use AI term only as search text';

  @override
  String get photoMealLocalFoodSearch => 'Search local food';

  @override
  String get photoMealLocalFoodSearchHint => 'At least 2 characters';

  @override
  String get photoMealLocalFoodSearchHelper =>
      'Searches only your local food catalog.';

  @override
  String get photoMealSelectToMap =>
      'Choose include first to map it deliberately.';

  @override
  String get photoMealConfirmedAmount => 'Confirmed amount (g)';

  @override
  String get photoMealConfirmedAmountHint =>
      'Enter grams yourself. For ml, use a verified matching gram amount.';

  @override
  String get photoMealSaveAction => 'Save confirmed';

  @override
  String get photoMealInvalidCandidates =>
      'For every included candidate, choose a food and enter a plausible amount.';

  @override
  String get photoMealNoCandidates =>
      'Choose at least one candidate deliberately and map it to a local food.';

  @override
  String get photoMealConfirmedLabel => 'Confirmed photo meal';

  @override
  String get photoMealSaveFailed => 'Could not save meal.';

  @override
  String get photoMealNoLocalFoodSelected => 'No local food selected yet.';

  @override
  String photoMealSelectedFood(Object food) {
    return 'Selected: $food';
  }

  @override
  String get photoMealLocalSearchUnavailable =>
      'Local search is unavailable. Try again.';

  @override
  String foodEnergyPer100g(Object energy) {
    return '$energy kcal per 100 g';
  }

  @override
  String get nutritionToolsTitle => 'Recipes & pantry';

  @override
  String get nutritionToolsWeeklyPlan => 'Weekly plan';

  @override
  String get nutritionToolsNoWeeklyPlanTeaser =>
      'A local draft appears here as soon as you have a saved recipe that can be used safely.';

  @override
  String get nutritionToolsWeeklyPlanTeaser =>
      'An optional draft with one serving per day. It does not record a meal or add anything to the shopping list automatically.';

  @override
  String get nutritionToolsPlanHint => 'Info';

  @override
  String get nutritionToolsViewSevenDays => 'View 7 days';

  @override
  String get nutritionToolsSuitableRecipes => 'Suitable saved recipes';

  @override
  String get nutritionSuggestionWhy => 'Why it fits';

  @override
  String nutritionSuggestionProtein(Object amount) {
    return '$amount g protein per serving';
  }

  @override
  String nutritionSuggestionFiber(Object amount) {
    return '$amount g fibre per serving';
  }

  @override
  String nutritionSuggestionPantry(Object amount) {
    return '$amount% already in your pantry';
  }

  @override
  String get nutritionSuggestionSavedRecipe => 'A recipe you saved';

  @override
  String get nutritionSuggestionReviewNotice =>
      'Recipes with recorded food conflicts are excluded. Check the recipe and current label before eating.';

  @override
  String get nutritionToolsIncompleteNutritionRanking =>
      'Daily nutrition totals are incomplete, so protein, fibre, and calorie values do not determine this order.';

  @override
  String get nutritionToolsDietaryCompatibilityCheck =>
      'Check dietary profile and ingredient compatibility again before choosing.';

  @override
  String get nutritionToolsShoppingList => 'List';

  @override
  String get nutritionToolsLog => 'Record';

  @override
  String get nutritionToolsRecipes => 'Saved recipes';

  @override
  String get nutritionToolsRecipe => 'Recipe';

  @override
  String get nutritionToolsNoRecipes => 'No local recipe has been saved yet.';

  @override
  String nutritionToolsRecipeSummary(
    int ingredients,
    int servings,
    int minutes,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      ingredients,
      locale: localeName,
      other: '$ingredients ingredients',
      one: '1 ingredient',
    );
    String _temp1 = intl.Intl.pluralLogic(
      servings,
      locale: localeName,
      other: '$servings servings',
      one: '1 serving',
    );
    return '$_temp0 · $_temp1 · $minutes min';
  }

  @override
  String get nutritionToolsRecordOneServing => 'Record one serving';

  @override
  String get nutritionToolsDeleteRecipe => 'Delete recipe';

  @override
  String get nutritionToolsPantry => 'Pantry';

  @override
  String get nutritionToolsStock => 'Stock';

  @override
  String get nutritionToolsNoPantry =>
      'No local pantry item has been recorded yet.';

  @override
  String nutritionToolsPantryAmount(Object grams) {
    return '$grams g';
  }

  @override
  String nutritionToolsPantryAmountWithExpiry(Object grams, Object date) {
    return '$grams g · expires $date';
  }

  @override
  String get nutritionToolsDeletePantry => 'Delete pantry item';

  @override
  String get nutritionToolsPantryFootnote =>
      'Meals do not reduce pantry quantities automatically. This avoids incorrect stock levels; every change remains a deliberate confirmation.';

  @override
  String get nutritionToolsRecipeLogFailed => 'Could not record recipe.';

  @override
  String get nutritionToolsNoWeeklyPlanTitle => 'No weekly plan available';

  @override
  String get nutritionToolsNoWeeklyPlanDetails =>
      'Save at least one of your own recipes with complete ingredients that fit your profile. The draft remains empty when details are unclear or important safety notices are present.';

  @override
  String get nutritionToolsSevenDayDraft => '7-day draft';

  @override
  String get nutritionToolsWeeklyPlanDetails =>
      'One serving per day as a planning aid. Choosing, preparing, and recording remain your decision.';

  @override
  String nutritionToolsPlanDaySummary(
    Object recipe,
    int minutes,
    int coverage,
  ) {
    return '$recipe · $minutes min · $coverage% in pantry';
  }

  @override
  String get nutritionToolsListForPlan => 'List for this plan';

  @override
  String get nutritionToolsSaveRecipe => 'Save recipe';

  @override
  String get nutritionToolsRecipeName => 'Recipe name';

  @override
  String get nutritionToolsServings => 'Servings';

  @override
  String get nutritionToolsPreparationMinutes => 'Preparation (min)';

  @override
  String get nutritionToolsSearchLocalIngredient => 'Search local ingredient';

  @override
  String get nutritionToolsAmountGramsMilliliters => 'Amount (g/ml)';

  @override
  String get nutritionToolsRemoveIngredient => 'Remove ingredient';

  @override
  String get nutritionToolsAddIngredient => 'Add ingredient';

  @override
  String get nutritionToolsNotesOptional => 'Note (optional)';

  @override
  String get nutritionToolsRecipeItemsInvalid =>
      'Check every ingredient and amount.';

  @override
  String get nutritionToolsRecipeDetailsInvalid =>
      'Check the name, servings, and preparation time.';

  @override
  String get nutritionToolsRecipeSaveFailed => 'Could not save recipe.';

  @override
  String get nutritionToolsRecordPantry => 'Record pantry item';

  @override
  String get nutritionToolsSearchLocalFood => 'Search local food';

  @override
  String get nutritionToolsPantryAmountGramsMilliliters => 'Stock (g/ml)';

  @override
  String get nutritionToolsExpiryOptional => 'Expiry date (optional)';

  @override
  String get nutritionToolsPantryInvalid => 'Check the food and stock amount.';

  @override
  String get nutritionToolsPantrySaveFailed => 'Could not save pantry item.';

  @override
  String nutritionToolsLocalSearchSemantics(Object label) {
    return '$label. Local search only.';
  }

  @override
  String get nutritionToolsLocalSearchHint => 'At least 2 characters';

  @override
  String get nutritionToolsLocalSearchHelper =>
      'Searches only on this device. No online search or data transfer.';

  @override
  String get nutritionToolsNoFoodSelected => 'No food selected yet.';

  @override
  String get nutritionToolsSelectedFromLocalCatalog =>
      'Selected from the local catalog';

  @override
  String get nutritionToolsClearSelection => 'Clear selection';

  @override
  String get nutritionToolsLocalSearchMinimum =>
      'Type at least two characters to search locally.';

  @override
  String get nutritionToolsLocalSearchUnavailable =>
      'Local search is unavailable right now. Please try again.';

  @override
  String get nutritionToolsNoLocalResults =>
      'No local results. This dialog does not start an online search.';

  @override
  String get nutritionToolsShoppingListTitle => 'Shopping list';

  @override
  String get nutritionToolsShoppingListEmpty =>
      'The suggested recipes do not need any additional pantry items.';

  @override
  String get nutritionToolsShoppingListDetails =>
      'This list is the total for the suggested single servings minus your confirmed pantry quantities. Marking an item as purchased increases the pantry only after your confirmation.';

  @override
  String nutritionToolsShoppingListItem(Object missing, Object available) {
    return '$missing g needed · $available g in pantry';
  }

  @override
  String nutritionToolsShoppingListItemNoPantry(Object missing) {
    return '$missing g needed';
  }

  @override
  String get nutritionToolsPantryUpdateFailed =>
      'Could not update pantry item.';

  @override
  String get nutritionDiaryPlanning => 'Planning';

  @override
  String get nutritionNutrientCarbohydrates => 'Carbohydrates';

  @override
  String get nutritionNutrientFat => 'Fat';

  @override
  String get nutritionNutrientEnergy => 'Energy';

  @override
  String get nutritionMicronutrientsFourteenDays =>
      'Micronutrients over 14 days';

  @override
  String get nutritionMicronutrientsNoConfirmedData =>
      'No confirmed micronutrient data yet';

  @override
  String nutritionMicronutrientsWithSourceValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nutrients with source values',
      one: '1 nutrient with source values',
    );
    return '$_temp0';
  }

  @override
  String get nutritionMicronutrientsMissingLabelValues =>
      'Missing label values are not treated as zero. Record manufacturer values before a trend is shown.';

  @override
  String nutritionMicronutrientDailyValue(Object value, Object unit) {
    return '$value $unit/day';
  }

  @override
  String get nutritionMicronutrientSourceAverageNotice =>
      'This is a source average, not a diagnosis. Without personal professional targets, it does not claim a deficiency.';

  @override
  String get nutritionTodayMeals => 'Today\'s meals';

  @override
  String get nutritionMealDiaryTitle => 'Meal diary';

  @override
  String get nutritionMealDiaryPreviousDay => 'Previous day';

  @override
  String get nutritionMealDiaryNextDay => 'Next day';

  @override
  String get nutritionMealDiaryLocalDateHelp =>
      'Meals are shown for the selected local calendar day.';

  @override
  String get nutritionMealDiaryLoadFailed =>
      'Could not load meals for this day.';

  @override
  String get nutritionMealDiaryNoMeals =>
      'No confirmed meals recorded for this day.';

  @override
  String get nutritionCopyYesterdayTooltip =>
      'Copy meals from yesterday that are not already present';

  @override
  String get nutritionNoConfirmedMeals => 'No confirmed meal recorded yet.';

  @override
  String nutritionMealItemDetails(int grams, Object source) {
    return '$grams g · Source: $source';
  }

  @override
  String get nutritionMealSlotUnassigned => 'No meal slot';

  @override
  String get nutritionDeleteMeal => 'Delete meal';

  @override
  String get nutritionDeleteMealQuestion => 'Delete meal?';

  @override
  String get nutritionDeleteMealDetails =>
      'The entry will be removed and daily and weekly values will be recalculated.';

  @override
  String get nutritionCopyYesterdayNoNewMeals =>
      'No new meals from yesterday were found.';

  @override
  String nutritionCopyYesterdaySuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meals copied from yesterday.',
      one: '1 meal copied from yesterday.',
    );
    return '$_temp0';
  }

  @override
  String get nutritionCopyYesterdayFailed => 'Meals could not be copied.';

  @override
  String get nutritionDayTypeTitle => 'Today\'s energy view';

  @override
  String get nutritionDayTypeRegular => 'Baseline';

  @override
  String get nutritionDayTypeTraining => 'Training';

  @override
  String get nutritionDayTypeRest => 'Rest';

  @override
  String get nutritionDayTypeExplanation =>
      'Applies only today and changes neither your meals nor your baseline target.';

  @override
  String get mealAddTitle => 'Record meal';

  @override
  String get mealEditTitle => 'Edit meal';

  @override
  String get mealDescriptionLabel => 'Search for a product or meal';

  @override
  String get mealDescriptionHint => 'e.g. Dr. Schär Kaiser rolls';

  @override
  String get mealCapturePhotoAction => 'Photo or label';

  @override
  String get mealStopDictation => 'Stop dictation';

  @override
  String get mealSpeechStarting => 'Starting speech recognition';

  @override
  String get mealDictateLocally => 'Dictate locally';

  @override
  String get mealRecognizeDescriptionAction => 'Add foods from description';

  @override
  String get mealRecognizeDescriptionEmpty =>
      'Enter a food description before recognizing it.';

  @override
  String get mealParsedHeading => 'Recognized suggestions';

  @override
  String get mealParsedSafetyNotice =>
      'Nothing is added automatically. Choose each item deliberately and check the amount below.';

  @override
  String get mealSelectedFoodsHeading => 'Selected foods';

  @override
  String get mealFrequentlyUsed => 'Frequently used';

  @override
  String get mealQuickAdd => 'Quick add';

  @override
  String mealRecentCompleteMealDetails(int count) {
    return '$count foods · tap to edit';
  }

  @override
  String get mealLabelOptional => 'Label (optional)';

  @override
  String get mealDetailsOptional => 'Meal details (optional)';

  @override
  String get mealSlotLabel => 'Meal slot';

  @override
  String get mealRecordedAtLabel => 'When did you eat this?';

  @override
  String get mealRecordedAtHelp =>
      'Choose the date and time the meal was eaten. Future meal entries are not allowed.';

  @override
  String get mealRecordedAtFutureError =>
      'Choose a date and time that are not in the future.';

  @override
  String get mealConfirm => 'Confirm';

  @override
  String get mealSaveChanges => 'Save changes';

  @override
  String get mealEditAction => 'Edit';

  @override
  String get quickNutritionAction => 'Known totals';

  @override
  String get quickNutritionAddTitle => 'Record known nutrition totals';

  @override
  String get quickNutritionEditTitle => 'Edit known nutrition totals';

  @override
  String get quickNutritionDialogSemanticLabel =>
      'Known nutrition totals entry';

  @override
  String get quickNutritionIntro =>
      'Record only calorie and macronutrient totals you know. Leave a field blank when that value is unknown.';

  @override
  String get quickNutritionAdditiveNotice =>
      'This adds to your diary. Do not enter totals already covered by logged foods.';

  @override
  String get quickNutritionUnknownDataNotice =>
      'No foods, ingredients, fibre, micronutrients, allergen data, or medication–food safety check are recorded for this entry.';

  @override
  String get quickNutritionPartialDataNotice =>
      'Only entered calorie and macronutrient totals are counted. Blank values and all food-level data remain unknown.';

  @override
  String get quickNutritionEntryTitle => 'Known nutrition totals';

  @override
  String get nutritionDiaryQuickNutritionRecordedTotal =>
      'Recorded known total';

  @override
  String get todayQuickNutritionRecordedTotal => 'Known nutrition total';

  @override
  String get quickNutritionEnergyLabel => 'Energy (kcal)';

  @override
  String get quickNutritionProteinLabel => 'Protein (g)';

  @override
  String get quickNutritionCarbsLabel => 'Carbohydrates (g)';

  @override
  String get quickNutritionFatLabel => 'Fat (g)';

  @override
  String get quickNutritionValuesRequired =>
      'Enter at least one known total greater than zero.';

  @override
  String get quickNutritionValueInvalid =>
      'Enter finite, non-negative values within the allowed limits.';

  @override
  String get quickNutritionSaveFailed =>
      'Known nutrition totals could not be saved. Check the values and try again.';

  @override
  String get quickNutritionReviewSemanticLabel =>
      'Known nutrition totals limitation review';

  @override
  String get quickNutritionReviewTitle => 'Review known-total limitations';

  @override
  String get quickNutritionReviewBoundary =>
      'These exact totals can be saved, but ingredients, allergens, food categories, fibre, micronutrients, and medication–food compatibility remain unknown.';

  @override
  String get quickNutritionAcknowledgementTitle =>
      'I understand these totals do not identify foods or prove medication-food compatibility.';

  @override
  String get quickNutritionAcknowledgementSubtitle =>
      'Save only the exact totals shown in this entry. A changed value, date, slot, label, or profile needs a new review.';

  @override
  String get quickNutritionReviewChanged =>
      'The totals, diary details, or profile changed. Review the limitation again.';

  @override
  String get quickNutritionProfileUnavailableTitle => 'Profile unavailable';

  @override
  String get quickNutritionProfileUnavailableDetail =>
      'Known nutrition totals cannot be saved until the current local profile is available for this limitation review.';

  @override
  String get quickNutritionDeleteAction => 'Delete known totals';

  @override
  String get quickNutritionDeleteQuestion =>
      'Delete these known nutrition totals?';

  @override
  String get quickNutritionDeleteDetails =>
      'This local aggregate entry will be permanently removed. It does not remove any food entry.';

  @override
  String get quickNutritionInvalidEditTarget =>
      'This editor is only available for a known nutrition totals entry.';

  @override
  String healthReportQuickNutritionLimitation(int count) {
    return '$count known nutrition total entries have no food-level detail. Their ingredients, fibre, micronutrients, allergen data, and medication–food compatibility remain unknown.';
  }

  @override
  String trendLimitationQuickNutritionTotals(int count) {
    return 'Trend totals include $count known nutrition total entries without food-level detail. Interpret calorie and macronutrient completeness accordingly.';
  }

  @override
  String mealParsedCandidateDetails(Object grams, int confidence) {
    return '$grams g · $confidence% recognition confidence';
  }

  @override
  String mealParsedPackageServingDefault(Object label) {
    return 'Package serving prefilled: $label. Change it if you ate a different amount.';
  }

  @override
  String get mealAmountGrams => 'Amount (g)';

  @override
  String get mealAmountGramsHelper =>
      'Enter grams only. A volume in ml needs a verified matching gram amount.';

  @override
  String get mealAmountGramsConfirmationHelp =>
      'Confirm a verified amount in grams. A volume in ml is not converted automatically.';

  @override
  String mealLastUsedAmountHint(Object amount) {
    return 'Last used: $amount g. You can change it.';
  }

  @override
  String mealQuickChoiceLastAmount(Object food, Object amount) {
    return '$food · last: $amount g';
  }

  @override
  String get mealPersonalNamesAction => 'Personal names';

  @override
  String mealItemMoreActions(Object food) {
    return 'More actions for $food';
  }

  @override
  String mealPersonalNamesTitle(Object food) {
    return 'Personal names for $food';
  }

  @override
  String mealPersonalNamesCanonicalFood(Object food) {
    return 'Food: $food';
  }

  @override
  String mealPersonalNamesSource(Object source) {
    return 'Source: $source';
  }

  @override
  String get mealPersonalNamesHelp =>
      'Personal names only help you find this food on this device. They do not change its product name, nutrition, source, or saved meal history.';

  @override
  String get mealPersonalNamesInputLabel => 'Add a personal name';

  @override
  String get mealPersonalNamesInputHint => 'e.g. morning oats';

  @override
  String get mealPersonalNamesAdd => 'Add name';

  @override
  String get mealPersonalNamesEmpty => 'No personal names yet.';

  @override
  String get mealPersonalNamesInvalid =>
      'Enter a safe personal name with at least 2 searchable characters, up to 120 characters, and 12 words.';

  @override
  String mealPersonalNamesLimitReached(int count) {
    return 'You can save up to $count personal names for this food.';
  }

  @override
  String mealPersonalNamesRemoveTooltip(Object alias) {
    return 'Remove personal name $alias';
  }

  @override
  String get mealPersonalNamesRetry => 'Try again';

  @override
  String get mealPersonalNamesLoadFailed =>
      'Personal names could not be loaded.';

  @override
  String get mealPersonalNamesSaveFailed =>
      'Personal name could not be saved. Check the selected food and try again.';

  @override
  String get mealPersonalNamesDeleteFailed =>
      'Personal name could not be removed. Try again.';

  @override
  String get mealFavoriteRemove => 'Remove from favorites';

  @override
  String get mealFavoriteAdd => 'Add to favorites';

  @override
  String mealRemoveFoodTooltip(Object food) {
    return 'Remove $food';
  }

  @override
  String mealOfflineResultSource(Object source) {
    return 'On this device · $source';
  }

  @override
  String get mealOfflineSearchUnavailable =>
      'Results on this device are unavailable right now.';

  @override
  String get mealOnlineSearchUnavailable =>
      'Online results cannot refresh right now. Results on this device still work.';

  @override
  String get mealOnlineSearchNotEnabled =>
      'Online results were not enabled. Results on this device still work.';

  @override
  String get mealSearchEmpty =>
      'No matching food found. Try a shorter name or scan the package.';

  @override
  String get mealUnsafeText =>
      'The text contains invisible control characters. Please describe the meal again.';

  @override
  String get mealParseNoMatch =>
      'Not recognized clearly. Please choose items manually.';

  @override
  String get mealParseUnavailable =>
      'Local food search is unavailable right now. Try again or choose items manually.';

  @override
  String mealParseTooManyItems(int count) {
    return 'You can resolve up to $count foods at once. Split this list into smaller groups.';
  }

  @override
  String mealServingPreset(Object label) {
    return 'Serving: $label';
  }

  @override
  String mealStandardAmount(Object amount) {
    return '$amount g';
  }

  @override
  String get mealSlotBreakfast => 'Breakfast';

  @override
  String get mealSlotLunch => 'Lunch';

  @override
  String get mealSlotDinner => 'Dinner';

  @override
  String get mealSlotSnacks => 'Snacks';

  @override
  String get mealSlotOther => 'Other';

  @override
  String get openFoodFactsTextSearchSource =>
      'Open Food Facts (community-contributed)';

  @override
  String get openFoodFactsTextSearchRegionDisclosure =>
      'Open Food Facts is a global community database; product labels and availability can vary by country or region.';

  @override
  String get openFoodFactsTextSearchUncertaintyNote =>
      'Community-contributed values can be incomplete or outdated. Verify the current package label before saving.';

  @override
  String openFoodFactsTextSearchReviewedSource(Object source) {
    return '$source; reviewed locally';
  }

  @override
  String get openFoodFactsTextSearchReviewMissingNutrients =>
      'Missing nutrients are intentionally left blank. Copy them from the current package and confirm the review before saving locally.';

  @override
  String get openFoodFactsTextSearchIdentityUnverified =>
      'Product identity could not be verified from this result. Barcode, package details, and safety metadata will not be saved; compare the current package yourself.';

  @override
  String get manualFoodNameHelper => 'Use the name on the current package.';

  @override
  String manualFoodValueRequired(int maximum) {
    return 'Enter a label value from 0 to $maximum.';
  }

  @override
  String get manualFoodNameRequired => 'Enter a product name.';

  @override
  String get manualFoodNameTooLong =>
      'Product name may contain at most 200 characters.';

  @override
  String get manualFoodNameUnsafeText =>
      'Product name contains unsupported control characters.';

  @override
  String get manualFoodProductName => 'Product name';

  @override
  String get manualFoodBarcodeOptional => 'Barcode (optional)';

  @override
  String get manualFoodBarcodeValidation => 'Enter 8–14 digits.';

  @override
  String get manualFoodEnergy => 'Energy (kcal)';

  @override
  String get manualFoodProtein => 'Protein (g)';

  @override
  String get manualFoodCarbohydrates => 'Carbohydrates (g)';

  @override
  String get manualFoodFat => 'Fat (g)';

  @override
  String get manualFoodFiber => 'Fibre (g)';

  @override
  String manualFoodValuePer100(Object label) {
    return '$label per 100 g/ml';
  }

  @override
  String get manualFoodMicronutrientsOptional => 'Micronutrients (optional)';

  @override
  String get manualFoodMicronutrientsHelp =>
      'Enter only values shown on the label.';

  @override
  String manualFoodOptionalValueInvalid(int maximum) {
    return 'Enter a label value from 0 to $maximum, or leave it blank.';
  }

  @override
  String get manualFoodMicronutrientCalcium => 'Calcium';

  @override
  String get manualFoodMicronutrientMagnesium => 'Magnesium';

  @override
  String get manualFoodMicronutrientIron => 'Iron';

  @override
  String get manualFoodMicronutrientPotassium => 'Potassium';

  @override
  String get manualFoodMicronutrientZinc => 'Zinc';

  @override
  String get manualFoodMicronutrientSodium => 'Sodium';

  @override
  String get manualFoodMicronutrientVitaminC => 'Vitamin C';

  @override
  String get manualFoodMicronutrientVitaminD => 'Vitamin D';

  @override
  String get manualFoodMicronutrientVitaminB12 => 'Vitamin B12';

  @override
  String get manualFoodMicronutrientFolate => 'Folate';

  @override
  String get manualFoodMicronutrientOmega3 => 'Omega-3 fatty acids';

  @override
  String manualFoodNutrientWithUnit(Object nutrient, Object unit) {
    return '$nutrient ($unit)';
  }

  @override
  String get medicationDetailsOptional => 'Plan details (optional)';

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
  String get foodRequirementSelectionRequired =>
      'Select the note from your leaflet or existing plan.';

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
  String get medicationTimeSelectionRequired => 'Choose documented daily time';

  @override
  String get medicationDocumentedDailyTimes => 'Documented daily times';

  @override
  String get medicationDocumentedDailyTimesHelp =>
      'Add each daily time you actually document. This does not recommend changing a time.';

  @override
  String get medicationAddDailyTime => 'Add documented daily time';

  @override
  String get medicationRemoveDailyTime => 'Remove documented daily time';

  @override
  String get medicationDuplicateDailyTime =>
      'Each documented daily time must be different.';

  @override
  String get medicationTooManyDailyTimes => 'Too many documented daily times.';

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
  String get medicationSupplyTracking => 'Local package count (optional)';

  @override
  String get medicationSupplyTrackingHelp =>
      'Leave all fields blank when no local package count is set. A changed count is documented now and starts a new estimate; only later local Taken records reduce it. If you choose a local reorder threshold, a separately enabled generic device reminder may prompt you to review the documented count after it reaches that threshold. It does not predict a refill or advise a treatment change.';

  @override
  String get medicationSupplyPackQuantity => 'Units in this package';

  @override
  String get medicationSupplyCountedQuantity => 'Units counted now';

  @override
  String get medicationSupplyUnitsPerTakenIntake =>
      'Units for one documented Taken record';

  @override
  String get medicationSupplyReorderThresholdOptional =>
      'Local reorder threshold (optional)';

  @override
  String get medicationSupplyInvalid =>
      'Enter a package size, current count, and units per documented Taken record. Counts must be whole numbers within the package.';

  @override
  String get medicationSupplyNotSet => 'Local package count not set';

  @override
  String get medicationSupplyNotSetDetail =>
      'Capi cannot estimate remaining supply until you document a local package count.';

  @override
  String medicationSupplyEstimatedRemaining(int quantity) {
    return 'Estimated local count: $quantity units';
  }

  @override
  String medicationSupplyTakenSinceCount(int count) {
    return 'Based on $count later local Taken records';
  }

  @override
  String medicationSupplyCompletePlanDays(int days) {
    return '$days complete documented schedule days represented';
  }

  @override
  String get medicationSupplyFewerThanOneCompletePlanDay =>
      'Fewer than one complete documented schedule day represented';

  @override
  String medicationSupplyLocalThresholdReached(int quantity) {
    return 'Your local threshold of $quantity units is reached.';
  }

  @override
  String get medicationSupplyDepleted =>
      'The local estimate is zero units. Verify the physical count before acting.';

  @override
  String get medicationSupplyReminderTitle => 'Low-supply reminder';

  @override
  String get medicationSupplyReminderDetail =>
      'Optional and local. Capi shows one general notification only when an active documented package count with your chosen local threshold reaches that threshold. It does not show a medicine name or amount, predict a refill, or recommend treatment changes.';

  @override
  String get medicationSupplyReminderUnavailableDetail =>
      'Set a local reorder threshold on an active medication plan before enabling this reminder.';

  @override
  String get medicationSupplyReminderPermissionDenied =>
      'Notifications were not allowed, so the low-supply reminder remains off.';

  @override
  String get medicationSupplyReminderNotificationTitle => 'Capi reminder';

  @override
  String get medicationSupplyReminderNotificationBody =>
      'A private record may be ready to review.';

  @override
  String medicationDatedReminderHorizon(int count) {
    return 'If local notifications are available, this dated plan keeps its next $count reminder times within device limits. Opening Capi refreshes this window; your saved plan is unchanged.';
  }

  @override
  String get medicationPlanDisclaimer =>
      'Capi documents your saved plan. The app does not prescribe anything and does not recommend changing a dose or making up a missed dose.';

  @override
  String get saveLocally => 'Save locally';

  @override
  String get tooManyIngredients =>
      'Record no more than 20 active ingredients per product.';

  @override
  String get medicationNameAndIngredientRequired =>
      'A product name and at least one active ingredient are required.';

  @override
  String get medicationScheduleAndFoodRequired =>
      'Confirm the documented time and food-related note before saving.';

  @override
  String get medicationEndBeforeStart =>
      'The end date cannot be before the start date.';

  @override
  String get medicationSaveFailed => 'Could not save locally.';

  @override
  String get medicationPlanHistoryLocked =>
      'This plan already has documented intakes. To change it, end and archive this plan, then create a revised plan.';

  @override
  String get medicationPlanArchivedReadOnly =>
      'Archived plans are read-only. Create a revised plan to make changes.';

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
  String observationRecordedAt(Object dateTime) {
    return 'Recorded at: $dateTime';
  }

  @override
  String get observationRecordedAtHelp =>
      'Choose a time within this plan\'s documented period. For an ended or archived plan, it must be before it ended or was archived.';

  @override
  String get observationRecordedAtFutureError =>
      'The observation time cannot be in the future.';

  @override
  String get observationOutsidePlanWindow =>
      'Choose a time within this plan\'s documented period, before it ended or was archived.';

  @override
  String subjectiveBurden(int severity) {
    return 'Subjective burden: $severity out of 5';
  }

  @override
  String get observationSafetyNote =>
      'The association with this product records only the temporal context and does not prove a cause. Seek medical help for severe, new, or acute symptoms.';

  @override
  String get observationBurdenLow => 'Low burden';

  @override
  String get observationBurdenHigh => 'High burden';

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
      'HealthKit and Health Connect are shared read-only and separately for each data type. Capi does not promise real-time or emergency monitoring.';

  @override
  String get whoopIndirectData =>
      'WHOOP data can appear here when WHOOP shares it with HealthKit or Health Connect. Capi imports supported activity, sleep, and vitals; WHOOP Recovery and Strain scores remain in WHOOP. Direct WHOOP sign-in is not included.';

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
  String healthLatestValue(Object value, Object unit) {
    return 'Latest: $value $unit';
  }

  @override
  String get healthTrend14Days => '14-day daily trend';

  @override
  String healthTrendAverage(Object value, Object unit) {
    return 'Average: $value $unit';
  }

  @override
  String healthTrendRange(Object minimum, Object maximum, Object unit) {
    return 'Range: $minimum–$maximum $unit';
  }

  @override
  String healthTrendAccessibility(
    Object metric,
    Object average,
    Object unit,
    Object minimum,
    Object maximum,
  ) {
    return '$metric, 14-day trend. Daily average $average $unit. Range $minimum to $maximum $unit.';
  }

  @override
  String healthOlderSamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count older samples remain stored locally.',
      one: '1 older sample remains stored locally.',
    );
    return '$_temp0';
  }

  @override
  String get healthDataDetails => 'Data details';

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
  String get healthMetricRespiratoryRate => 'Respiratory rate';

  @override
  String get healthMetricOxygenSaturation => 'Blood oxygen';

  @override
  String get healthUnitBreathsPerMinute => 'breaths/min';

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
  String get workoutEffortEasy => 'Easy';

  @override
  String get workoutEffortMaximum => 'Maximum';

  @override
  String get workoutSetsOptional => 'Sets (optional)';

  @override
  String get workoutSetsHint => 'Squat | 8 | 60\nSquat | 8 | 60';

  @override
  String get workoutSetsHelp =>
      'Add an optional row for each set you want to keep.';

  @override
  String get workoutAddSet => 'Add set';

  @override
  String get workoutSetExercise => 'Exercise';

  @override
  String get workoutSetRepetitions => 'Repetitions';

  @override
  String get workoutSetWeightKg => 'Weight (kg)';

  @override
  String get workoutRemoveSet => 'Remove set';

  @override
  String get workoutNotesOptional =>
      'How you felt, symptoms, or note (optional)';

  @override
  String get workoutSafetyNote =>
      'Pain or symptoms take priority over a self-care prompt. Capi does not diagnose injuries.';

  @override
  String get workoutDurationInvalid => 'Enter a plausible duration.';

  @override
  String get workoutTooManySets => 'Record no more than 200 sets.';

  @override
  String get workoutSetsInvalid =>
      'Complete each set with an exercise, 1–1000 repetitions, and 0–2000 kg.';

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
      'Capi stores the value you read and the reference range from that specific laboratory. The app does not interpret a diagnosis, transfer ranges between laboratories, or recommend changing treatment.';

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
  String get trendLimitationMedicationScheduleChanged =>
      'The documented daily times changed during this report, so adherence cannot be calculated reliably.';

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
  String get todayQuestionTitle => 'Your self-care overview';

  @override
  String get todayQuestionSubtitle =>
      'Recorded details and optional prompts from your local data.';

  @override
  String get todayMoreOptions => 'Other self-care prompts';

  @override
  String get todayBestNextAction => 'Self-care prompt';

  @override
  String get todayAlternative => 'Alternative';

  @override
  String get recommendationWhy => 'How was this prompt created?';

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
    return '$minimum–$maximum kcal saved range';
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
      'Confirmed information is still missing for a fuller self-care summary today.';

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
    return 'Review recorded $nutrients';
  }

  @override
  String recommendationNutritionExplanation(Object nutrients) {
    return 'Today’s confirmed meals are mainly below your target range for $nutrients.';
  }

  @override
  String get recommendationNutritionAction =>
      'If you choose to add another food, use one you already know and confirm the portion.';

  @override
  String get recommendationRecoveryTitle =>
      'Review sleep before planning activity';

  @override
  String get recommendationRecoveryExplanation =>
      'Recorded sleep was under six hours. A single value is not a diagnosis.';

  @override
  String get recommendationRecoveryAction =>
      'Plan activity from how you feel and your usual routine; the app does not assess readiness.';

  @override
  String get recommendationTrainingTitle => 'Review training load thoughtfully';

  @override
  String recommendationTrainingExplanation(int minutes, int highEffort) {
    return 'Confirmed sessions over the last three days total $minutes minutes; $highEffort were marked as highly strenuous.';
  }

  @override
  String get recommendationTrainingAction =>
      'Compare this record with how you feel and your usual routine; the app does not assess training readiness.';

  @override
  String get recommendationActivityTitle => 'Review today’s recorded activity';

  @override
  String get recommendationActivityExplanation =>
      'Imported activity so far today is low.';

  @override
  String get recommendationActivityAction =>
      'If you choose to move, use an activity and duration that are already comfortable for you.';

  @override
  String get recommendationWorkoutTitle => 'No recent workout recorded';

  @override
  String get recommendationWorkoutExplanation =>
      'The confirmed data show no workout for at least three days.';

  @override
  String get recommendationWorkoutAction =>
      'Use your own routine and how you feel when deciding whether to record an activity.';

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
  String get mealEntryUnsupportedEatingProfileTitle =>
      'Dietary profile cannot be checked';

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
  String get mealEntryUnsupportedEatingProfileDetail =>
      'Capi cannot check this saved dietary profile from the current local product data. This result is unclear and does not confirm that the food fits the profile.';

  @override
  String get mealEntryProfileNotConfiguredDetail =>
      'No relevant allergy or safety information is saved in your profile. An individual check is not possible.';

  @override
  String get mealEntryUnsupportedEatingProfileAcknowledgementTitle =>
      'I understand this dietary profile is not checked';

  @override
  String get mealEntryUnsupportedEatingProfileAcknowledgementSubtitle =>
      'I want to document this entry locally without a suitability or safety conclusion.';

  @override
  String get foodSafetyUnsupportedEatingProfileTitle =>
      'Dietary profile cannot be checked';

  @override
  String get foodSafetyUnsupportedEatingProfileDetail =>
      'Capi cannot check the saved dietary profile from the current local product or label data. The result remains unclear and does not confirm suitability.';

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
  String get mealEntryEditScopeDescription =>
      'This confirmation applies to the edited meal and the current local food and profile details.';

  @override
  String get reportShareSectionTitle => 'Shareable self-care summary';

  @override
  String get textReportShareTitle => 'Share self-care summary';

  @override
  String get textReportShareSubtitle =>
      'Creates a local, unencrypted text file with weekly values, intake plans, observations, workouts, and laboratory results.';

  @override
  String get pdfReportShareTitle => 'Share self-care summary as PDF';

  @override
  String get pdfReportShareSubtitle =>
      'Creates a local, unencrypted PDF for the same selected period. Share it deliberately.';

  @override
  String get csvExportTitle => 'Export CSV data';

  @override
  String get csvExportSubtitle =>
      'Select a period for meals, known nutrition totals, weight, body measurements, cycle records, and laboratory results. Known totals are exported separately in capi_quick_nutrition.csv. The files are unencrypted.';

  @override
  String get reportDateRangeHelp => 'Select summary period';

  @override
  String get textReportConfirmationTitle =>
      'Create unencrypted self-care summary?';

  @override
  String get pdfReportConfirmationTitle =>
      'Create unencrypted self-care summary PDF?';

  @override
  String get textReportShareConsent =>
      'The file contains sensitive health data for the selected period in plain text. The source file is deleted after sharing. On Android, the system share feature can also create a temporary app-cache copy. Before a new Capi share, Capi removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. You choose the recipient and target app in the next step.';

  @override
  String get pdfReportShareConsent =>
      'The PDF contains sensitive health data for the selected period and is not encrypted. The source file is deleted after sharing. On Android, the system share feature can also create a temporary app-cache copy. Before a new Capi share, Capi removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. You choose the recipient and target app in the next step.';

  @override
  String get reportGenerateAction => 'Create summary';

  @override
  String get pdfReportShareFileTitle => 'Capi self-care summary (PDF)';

  @override
  String get textReportShareFileTitle => 'Capi self-care summary';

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
      'The files contain sensitive health data in plain text. The source files are deleted after sharing. On Android, the system share feature can also create a temporary app-cache copy. Before a new Capi share, Capi removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. You choose the recipient and target app in the next step.';

  @override
  String get csvGenerateAction => 'Create files';

  @override
  String get csvShareFileTitle => 'Capi CSV export';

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
  String get backupShareFileTitle => 'Encrypted Capi backup';

  @override
  String get backupFilePickerLabel => 'Capi backup';

  @override
  String get backupImportTitle => 'Import backup';

  @override
  String get backupImportSubtitle =>
      'After successful decryption and validation, this backup replaces the current Capi data on this device.';

  @override
  String get backupImportConfirmationTitle =>
      'Replace local data with this backup?';

  @override
  String get backupImportConfirmationBody =>
      'After successful decryption and validation, this replaces the current Capi data on this device. Cancel keeps your current data unchanged.';

  @override
  String get backupImportConfirmAction => 'Replace and import';

  @override
  String get backupImportSuccess => 'Backup imported successfully.';

  @override
  String get pdfReportDocumentTitle => 'Capi self-care summary';

  @override
  String get pdfReportDocumentSubject =>
      'Locally generated, unencrypted self-care summary';

  @override
  String get pdfReportUnencryptedFileNotice =>
      'Unencrypted file: Share only deliberately. You choose the recipient and target app.';

  @override
  String get sharePrivacyNotice =>
      'Shared self-care summaries are unencrypted files and can contain sensitive health data. On Android, the system share feature can also create a temporary app-cache copy. Before a new Capi share, Capi removes only known stale copies of its own files and does not delete the active share copy after sharing starts. The platform sharing component can remove an earlier temporary copy when a later share starts. Encrypted backups remain in the location you choose. Local deletion does not remove copies that have already been exported, shared, or sent to external providers.';

  @override
  String get settingsPrivacyTitle => 'Privacy at a glance';

  @override
  String get settingsPrivacyLocalStorage =>
      'Capi has no account, no Capi backend, no advertising, and no automatic telemetry. Health data is stored encrypted on this device. System backups of app data are disabled.';

  @override
  String get settingsPrivacyOptionalTransfers =>
      'Only separately enabled features send data: Open Food Facts receives the GTIN barcode for a barcode request you start, or the short product name when local meal search has no result and its text search is separately permitted. RxNorm receives the complete text entered in its separate lookup field (for example a product, trade, or ingredient name) for its separately permitted identity search. Do not enter health or personal notes in that field. The NIH Dietary Supplement Label Database receives only the typed product or supplement term for its separately permitted supplement search. Each request also carries technically required network metadata. RxNorm and NIH requests start only after their respective deliberate action. Search results are not cached and are only manually reviewed, non-clinical suggestions. Capi records only the provider, action, result count, and time locally — never the search term or result content; this activity is not included in Capi backups. A self-configured vision endpoint receives the selected food image, limited OCR text, and model name only after a preview and confirmation. Loopback and private-network endpoints receive no stored API key; HTTP traffic to a model on another device is not encrypted. An external HTTPS endpoint additionally receives its API key in the authorization header. The key is stored securely on this device and is not included in Capi backups. Capi does not add profile, medication, laboratory, or wearable data. The configured model server or independent provider controls retention, training, transfer, and security.';

  @override
  String get settingsOpenFoodFactsTextSearchTitle =>
      'Open Food Facts: allow text search';

  @override
  String get settingsOpenFoodFactsTextSearchSubtitle =>
      'When local meal search has no result, the short product name and technically required network metadata are sent automatically to Open Food Facts. Capi does not add profile or diary data. Results are not saved and must be reviewed before a local save; they are not nutrition or safety advice.';

  @override
  String get settingsRxNormLookupTitle =>
      'RxNorm: allow product and ingredient search';

  @override
  String get settingsRxNormLookupSubtitle =>
      'For every search you start, the complete text entered in the separate RxNorm lookup field and technically required network metadata are sent to the U.S. NLM. Do not enter health or personal notes in that field. Capi does not add profile, plan, or health data. Results are identity suggestions only, not dose, timing, or safety advice, and are not saved.';

  @override
  String get settingsDsldSupplementLookupTitle =>
      'NIH DSLD: search supplement labels';

  @override
  String get settingsDsldSupplementLookupSubtitle =>
      'For every search you start, only the typed product or supplement term and technically required network metadata are sent to the NIH database of U.S. labels. No profile, plan, or health data is sent. Label facts are U.S. sources to review manually, not a current-product, quality, dose, or safety confirmation; results are not saved.';

  @override
  String get settingsPrivacyBuildNotice =>
      'Official or modified builds must provide their own reachable privacy policy and responsible contact point.';

  @override
  String get healthReportRangeTitle =>
      'Capi - locally generated self-care summary';

  @override
  String get healthReportWeeklyTitle =>
      'Capi - locally generated weekly self-care summary';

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
      'Personal self-care organization only. This summary does not provide healthcare or medical advice, make a diagnosis, or give a treatment recommendation. It must not be used to make or change a medical decision.';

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
  String get healthReportRangeCycleHeading => 'CYCLE ENTRIES FOR THE PERIOD';

  @override
  String healthReportCycleEntry(
    Object date,
    Object flow,
    Object symptoms,
    Object intensity,
    Object notes,
  ) {
    return '- $date; bleeding: $flow; symptoms: $symptoms; symptom intensity: $intensity; notes: $notes';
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

  @override
  String get shoppingGuardScannerTitle => 'Scan barcode';

  @override
  String get shoppingGuardHistoryTooltip => 'Local check history';

  @override
  String get shoppingGuardScannerPrivacyNotice =>
      'Only the barcode is sent to Open Food Facts when online lookup is enabled.';

  @override
  String get shoppingGuardEnterLabel => 'Enter label manually';

  @override
  String get shoppingGuardCaptureLabel => 'Capture ingredient label locally';

  @override
  String get shoppingGuardCrossCheckCapture => 'Cross-check product and label';

  @override
  String get shoppingGuardLabelCaptureTitle => 'Capture ingredient label';

  @override
  String get shoppingGuardLabelCapturePrivacyNotice =>
      'Take one or more photos of the ingredient list. Text recognition stays on this device. This check can flag a relevant allergen, but it cannot confirm that a product is safe.';

  @override
  String get shoppingGuardLabelCaptureBarcodeNotice =>
      'This local label review will be linked to the scanned barcode when you explicitly save it.';

  @override
  String get shoppingGuardCrossCheckCaptureNotice =>
      'When you save, the scanned product and captured label become one local cross-check. If they differ, the result stays unclear.';

  @override
  String get shoppingGuardSamePackageAttestationTitle =>
      'I confirm these ingredients are from the same physical package';

  @override
  String get shoppingGuardSamePackageAttestationDetail =>
      'I scanned this package\'s barcode and captured its ingredient list. This is your confirmation, not automatic physical-package verification; without it, the product-and-label result stays unclear.';

  @override
  String get shoppingGuardSamePackageNotConfirmed =>
      'Confirm that the captured ingredient list is from the same physical package as the scanned barcode before an all-clear can be saved.';

  @override
  String get shoppingGuardNonPortableCaptureAttestation =>
      'This historic package confirmation cannot be reused as current live proof. Review the product and label again before relying on an all-clear.';

  @override
  String get shoppingGuardCrossCheckPreviewTitle => 'Product and label preview';

  @override
  String get shoppingGuardCrossCheckPreviewDetail =>
      'Product data and the ingredient label are shown separately. The result is finalized when you save.';

  @override
  String get shoppingGuardCrossCheckDisagreementTitle =>
      'Sources disagree — result remains unclear';

  @override
  String get shoppingGuardCrossCheckDisagreementDetail =>
      'Product data and the label do not agree. The combined check stays unclear; check the package.';

  @override
  String shoppingGuardCrossCheckSourceSummary(Object source, Object verdict) {
    return '$source: $verdict';
  }

  @override
  String get shoppingGuardCrossCheckProductSource => 'Product data';

  @override
  String shoppingGuardCrossCheckProductTerms(Object terms) {
    return 'Product-data notes: $terms';
  }

  @override
  String get shoppingGuardCrossCheckLabelSource => 'Ingredient label';

  @override
  String shoppingGuardCrossCheckLabelTerms(Object terms) {
    return 'Label notes: $terms';
  }

  @override
  String shoppingGuardCrossCheckLabelUncertainty(Object reasons) {
    return 'Label uncertainty: $reasons';
  }

  @override
  String get shoppingGuardSavingCheck => 'Saving check…';

  @override
  String get shoppingGuardSaveUnclear => 'Save as unclear without a label';

  @override
  String get shoppingGuardSearchingProduct =>
      'Checking the local catalog first. If there is no match, the barcode may be sent to Open Food Facts when online lookup is enabled…';

  @override
  String get shoppingGuardProductFound =>
      'Product found. Check the safety details before using it.';

  @override
  String get shoppingGuardProductNotFound =>
      'No match. You can now enter the manufacturer label locally.';

  @override
  String get shoppingGuardLookupFailed =>
      'Lookup failed. Check the connection or enter the label manually.';

  @override
  String get shoppingGuardCheckSaved =>
      'Check saved locally. No diary entry was created.';

  @override
  String get shoppingGuardCheckSaveFailed => 'Could not save the check.';

  @override
  String get shoppingGuardUnclearCheckSaved =>
      'Unclear check saved locally. Continue to check the label.';

  @override
  String get shoppingGuardConflictTitle => 'Does not match your profile';

  @override
  String get shoppingGuardConflictTraceDetail =>
      'A profile-relevant trace notice was found in the product data.';

  @override
  String get shoppingGuardConflictDetail =>
      'A profile-relevant allergen was found in the product data.';

  @override
  String get shoppingGuardNoListedAllergensTitle =>
      'No matching allergens in the product data';

  @override
  String get shoppingGuardNoListedAllergensDetail =>
      'This only reflects the listed data, not a safety guarantee. Check the label when unsure.';

  @override
  String get shoppingGuardUnclearTitle => 'Allergen details incomplete';

  @override
  String get shoppingGuardUnclearDetail =>
      'Usable allergen or trace details are missing for your profile. Check the manufacturer label.';

  @override
  String get shoppingGuardProfileNotConfiguredTitle =>
      'No shopping profile set up';

  @override
  String get shoppingGuardProfileNotConfiguredDetail =>
      'Add allergies, intolerances, or a gluten-free dietary profile to receive a personal notice.';

  @override
  String shoppingGuardServingSize(Object servingSize) {
    return 'Serving: $servingSize';
  }

  @override
  String shoppingGuardNutriScore(Object grade) {
    return 'Nutri-Score: $grade';
  }

  @override
  String get shoppingGuardRecordNotice =>
      'The history saves this displayed check only after you tap. It does not create a diary entry.';

  @override
  String get shoppingGuardSaveCheck => 'Save check locally';

  @override
  String get shoppingGuardUseProduct => 'Use product';

  @override
  String get shoppingGuardHistoryTitle => 'Local check history';

  @override
  String get shoppingGuardHistoryReload => 'Reload';

  @override
  String get shoppingGuardHistoryClearTooltip => 'Clear check history';

  @override
  String get shoppingGuardHistoryNotice =>
      'History is a snapshot of the check that was displayed at that time. Check again after a profile change, new recipe, or uncertainty. Entries appear only in a backup you create; device-local product and live-label all-clears restore as unclear and need a new review.';

  @override
  String get shoppingGuardHistoryClearTitle => 'Clear check history?';

  @override
  String shoppingGuardHistoryClearDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved checks will be removed from this device.',
      one: '1 saved check will be removed from this device.',
    );
    return '$_temp0 Diary and foods remain unchanged.';
  }

  @override
  String get shoppingGuardKeepHistory => 'Keep';

  @override
  String get shoppingGuardHistoryClear => 'Clear history';

  @override
  String shoppingGuardHistoryDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count checks were removed.',
      one: '1 check was removed.',
    );
    return '$_temp0';
  }

  @override
  String get shoppingGuardHistoryClearFailed =>
      'Could not clear the check history.';

  @override
  String get shoppingGuardHistoryEmptyTitle => 'No checks saved yet';

  @override
  String get shoppingGuardHistoryEmptyDetail =>
      'A check is saved only when you tap “Save check locally” in the scanner. It does not create a diary entry and stays on this device until you delete it.';

  @override
  String get shoppingGuardStoredLabel => 'Saved label';

  @override
  String shoppingGuardBarcodeTitle(Object barcode) {
    return 'Barcode $barcode';
  }

  @override
  String get shoppingGuardHistoryDeleteTooltip => 'Delete check';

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
    return 'Recognized notes: $terms';
  }

  @override
  String get shoppingGuardViewStoredLabel => 'View saved label text';

  @override
  String get shoppingGuardStoredLabelTitle => 'Saved label text';

  @override
  String get shoppingGuardHistoryDeleteTitle => 'Delete check?';

  @override
  String get shoppingGuardHistoryDeleteDetail =>
      'This local history check will be removed. Diary and foods remain unchanged.';

  @override
  String get shoppingGuardHistoryDeleteFailed => 'Could not delete the check.';

  @override
  String get shoppingGuardHistoryConflict =>
      'Did not match the profile at that time';

  @override
  String get shoppingGuardHistoryNoListedAllergens =>
      'No matching allergens listed';

  @override
  String get shoppingGuardHistoryUnclear => 'Unclear — check the label';

  @override
  String get shoppingGuardHistoryProfileNotConfigured =>
      'No shopping profile was set up';

  @override
  String get shoppingGuardHistoryProductData => 'Product data';

  @override
  String get shoppingGuardHistoryLabelText => 'Label text';

  @override
  String get shoppingGuardHistoryCrossChecked =>
      'Product data + ingredient label';

  @override
  String get captureTitle => 'What would you like to log?';

  @override
  String get captureMealTitle => 'Log a meal';

  @override
  String get captureMealSubtitle =>
      'Search your local catalog or confirm the details';

  @override
  String get captureBarcodeTitle => 'Scan a barcode';

  @override
  String get captureBarcodeOnlineSubtitle =>
      'Local cache first, then an optional GTIN-only lookup';

  @override
  String get captureBarcodeOfflineSubtitle =>
      'Local cache only; online lookup is off';

  @override
  String get captureGlutenAllergenScanTitle => 'Gluten & allergen scan';

  @override
  String get captureGlutenAllergenScanSubtitle =>
      'Photograph the ingredient label; on-device OCR flags possible matches';

  @override
  String get captureManualFoodTitle => 'Enter a nutrition label';

  @override
  String get captureManualFoodSubtitle =>
      'Save manufacturer values per 100 g/ml locally';

  @override
  String get captureMedicationTitle => 'Medication or supplement';

  @override
  String get captureMedicationSubtitle =>
      'Active ingredient, actual dose, and schedule';

  @override
  String get captureWorkoutTitle => 'Log a workout';

  @override
  String get captureWorkoutSubtitle => 'Duration, effort, sets, and weights';

  @override
  String get captureCopyLastMealTitle => 'Copy last meal';

  @override
  String captureCopyLastMealSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Confirm $count foods again',
      one: 'Confirm 1 food again',
    );
    return '$_temp0';
  }

  @override
  String get capturePhotoTitle => 'Food photo, label & photo barcode';

  @override
  String get capturePhotoSubtitle =>
      'On-device OCR; optional AI only after payload confirmation';

  @override
  String get quickStartTitle => 'Scan or log';

  @override
  String get quickStartSubtitle => 'Start with what you have in front of you.';

  @override
  String get quickStartLogHeading => 'Log now';

  @override
  String get quickStartScanTitle => 'Scan ingredients live';

  @override
  String get quickStartScanSubtitle =>
      'Point at an ingredient list for immediate red, green, or review-needed feedback.';

  @override
  String get quickStartScanAction => 'Start ingredient scan';

  @override
  String get quickStartFoodTitle => 'Food';

  @override
  String get quickStartFoodSubtitle =>
      'Use a barcode, text, or photo. Photo analysis stays optional and needs your approval.';

  @override
  String get quickStartBarcode => 'Barcode';

  @override
  String get quickStartText => 'Text';

  @override
  String get quickStartPhoto => 'Photo';

  @override
  String get quickStartWaterTitle => 'Water';

  @override
  String get quickStartWaterSubtitle => 'Add what you drank in one tap.';

  @override
  String quickStartWaterAmount(int amount) {
    return '+$amount ml';
  }

  @override
  String get quickStartMedicationTitle => 'Medication & supplements';

  @override
  String get quickStartMedicationSubtitle =>
      'Document a planned intake without opening a plan.';

  @override
  String get quickStartMedicationEmpty =>
      'Add a medication or supplement in its own area before recording an intake here.';

  @override
  String get quickStartMedicationAction => 'Record intake';

  @override
  String get quickStartMedicationSheetTitle => 'Record an intake';
}
