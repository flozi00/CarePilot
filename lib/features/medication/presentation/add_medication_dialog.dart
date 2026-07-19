import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_search_models.dart';
import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/medication_entry_validation.dart';
import '../../../core/domain/medication_preset_catalog.dart';
import '../../../core/domain/models.dart';
import '../../../core/notifications/reminder_service.dart';
import '../../../core/domain/substance_catalog.dart';
import '../../../l10n/app_localizations.dart';
import '../data/dsld_supplement_label_lookup.dart';
import '../data/rxnorm_identity_lookup.dart';

/// A bounded, device-local search for ingredient identity candidates.
///
/// The callback must not access the network. Returned candidates are only
/// display suggestions: this dialog persists the selected raw name and the
/// controller re-validates it immediately before safety preview and storage.
/// Only candidates that exactly match the immutable CarePilot catalog can
/// avoid the unresolved confirmation step; every other local identity source
/// remains unresolved.
typedef LocalSubstanceSearch =
    Future<List<SubstanceSearchResult>> Function(String query, {int limit});

/// Explicit, consent-gated U.S. RxNorm lookup. This callback must never be
/// used while someone types in the local ingredient field.
typedef RxNormIdentitySearch =
    Future<List<RxNormIdentityCandidate>> Function(String query);

/// Explicit, consent-gated U.S. Dietary Supplement Label Database search.
typedef DsldSupplementLabelSearch =
    Future<List<DsldLabelSearchCandidate>> Function(String query);

/// Retrieves only a U.S. label that a person explicitly selected.
typedef DsldSupplementLabelDetailLookup =
    Future<DsldSupplementLabel?> Function(String labelId);

/// Stores local consent for one external catalog. It must not start a lookup.
typedef ExternalCatalogConsentSetter = Future<void> Function(bool enabled);

class AddMedicationDialog extends ConsumerStatefulWidget {
  const AddMedicationDialog({
    super.key,
    this.initialMedication,
    this.localSubstanceSearch,
    this.documentedIngredientNames = const [],
    this.rxNormIdentitySearch,
    this.rxNormApproximateIdentitySearch,
    this.dsldSupplementLabelSearch,
    this.dsldSupplementLabelDetailLookup,
    this.setRxNormLookupEnabled,
    this.setDsldSupplementLookupEnabled,
  });

  /// The existing plan to update. Its stable ID and creation timestamp are
  /// retained when the edited plan is saved.
  final Medication? initialMedication;

  final LocalSubstanceSearch? localSubstanceSearch;

  /// Ingredient names from the person's existing local medication plans.
  ///
  /// This is intentionally names-only: a prior amount, unit, schedule,
  /// prescriber, and safety state must never become an implicit new plan.
  /// Every selected name stays explicitly unresolved until the person chooses
  /// a trusted current local catalog match in the ingredient editor.
  final List<String> documentedIngredientNames;

  /// Test-only seams. Production entry points leave these unset so every
  /// external request stays behind the controller's consent boundary.
  @visibleForTesting
  final RxNormIdentitySearch? rxNormIdentitySearch;

  /// Test-only seam for the separately initiated close-name fallback.
  @visibleForTesting
  final RxNormIdentitySearch? rxNormApproximateIdentitySearch;

  @visibleForTesting
  final DsldSupplementLabelSearch? dsldSupplementLabelSearch;

  @visibleForTesting
  final DsldSupplementLabelDetailLookup? dsldSupplementLabelDetailLookup;

  @visibleForTesting
  final ExternalCatalogConsentSetter? setRxNormLookupEnabled;

  @visibleForTesting
  final ExternalCatalogConsentSetter? setDsldSupplementLookupEnabled;

  @override
  ConsumerState<AddMedicationDialog> createState() =>
      _AddMedicationDialogState();
}

class _AddMedicationDialogState extends ConsumerState<AddMedicationDialog> {
  static const _maximumIngredients = 20;
  static const _maximumIngredientSearchResults = 12;
  static const _maximumDocumentedIngredientSuggestions = 6;
  static const _maximumDocumentedIngredientSourceNames = 120;
  static const _maximumIngredientNameLength = 120;
  static const _maximumAmount = 1000000.0;
  static const _maximumRxNormSearchResults = 5;
  static const _maximumDsldSearchResults = 8;
  static const _maximumDsldIngredients = 50;
  static const _maximumDsldAmounts = 4;
  static const _localSearchDebounce = Duration(milliseconds: 200);
  static final _trailingStrengthSegment = RegExp(
    r'\s+\d+(?:[.,]\d+)?\s*(?:mcg|µg|μg|ug|ng|mg|g|kg|ml|l|iu|ie|u|mmol|meq|%)(?=\b|\s|/|$).*$',
    caseSensitive: false,
  );

  static const _units = MedicationPresetCatalog.entryUnits;

  final _name = TextEditingController();
  final _ingredientSearch = TextEditingController();
  final _dosageForm = TextEditingController();
  final _prescriber = TextEditingController();
  final _reason = TextEditingController();
  final _ingredientDrafts = <_IngredientDraft>[];
  final _scheduleSlots = <_ScheduleSlotDraft>[];
  Timer? _productNameSearchDebounce;
  Timer? _ingredientSearchDebounce;

  DateTime? _startDate;
  DateTime? _endDate;
  DateTime? _archivedAt;
  var _supplement = false;
  var _foodRequirement = MedicationFoodRequirement.unknown;
  var _foodRequirementConfirmed = false;
  var _saving = false;
  var _searchingProductName = false;
  var _searchingIngredients = false;
  var _productNameSearchFailed = false;
  var _ingredientSearchFailed = false;
  var _productNameSearchGeneration = 0;
  var _searchGeneration = 0;
  var _rxNormSearchGeneration = 0;
  var _rxNormApproximateSearchGeneration = 0;
  var _dsldSearchGeneration = 0;
  var _dsldDetailGeneration = 0;
  var _searchingRxNorm = false;
  var _searchingRxNormApproximate = false;
  var _searchingDsld = false;
  var _confirmingDsldLabel = false;
  var _fetchingDsldLabel = false;
  var _rxNormRequestInFlight = false;
  var _rxNormApproximateRequestInFlight = false;
  var _dsldSearchRequestInFlight = false;
  var _dsldLabelRequestInFlight = false;
  var _rxNormSearchFailed = false;
  var _rxNormApproximateSearchFailed = false;
  var _rxNormApproximateFallbackAvailable = false;
  var _dsldSearchFailed = false;
  var _dsldLabelFailed = false;
  var _nextIngredientId = 0;
  List<SubstanceSearchResult> _productNameSearchResults = const [];
  List<SubstanceSearchResult> _ingredientSearchResults = const [];
  List<RxNormIdentityCandidate> _rxNormSearchResults = const [];
  List<RxNormIdentityCandidate> _rxNormApproximateSearchResults = const [];
  List<DsldLabelSearchCandidate> _dsldSearchResults = const [];

  bool get _isEditing => widget.initialMedication != null;

  @override
  void initState() {
    super.initState();
    final medication = widget.initialMedication;
    if (medication == null) {
      _scheduleSlots.add(
        _ScheduleSlotDraft(
          id: const Uuid().v7(),
          time: const TimeOfDay(hour: 8, minute: 0),
        ),
      );
      return;
    }

    _name.text = medication.name;
    _dosageForm.text = medication.dosageForm ?? '';
    _prescriber.text = medication.prescriber ?? '';
    _reason.text = medication.reason ?? '';
    for (final slot in medication.dailyScheduleSlots) {
      _scheduleSlots.add(
        _ScheduleSlotDraft(
          id: slot.id,
          time: TimeOfDay(hour: slot.hour, minute: slot.minute),
          confirmed: true,
        ),
      );
    }
    _startDate = medication.startDate;
    _endDate = medication.endDate;
    _archivedAt = medication.archivedAt;
    _supplement = medication.isSupplement;
    _foodRequirement = medication.foodRequirement;
    _foodRequirementConfirmed = true;
    for (final ingredient in medication.ingredients) {
      final identityMustStayUnresolved =
          ingredient.isCompatibilityUnresolved ||
          ingredient.requiresManualIdentityReview;
      final definition = identityMustStayUnresolved
          ? null
          : SubstanceCatalog.resolve(ingredient.name);
      final draft = _IngredientDraft(
        id: '${_nextIngredientId++}',
        name: ingredient.name,
        preservesCompatibilityUnit: ingredient.isCompatibilityUnresolved,
        requiresManualIdentityReview: ingredient.requiresManualIdentityReview,
        localCandidate: definition == null
            ? null
            : SubstanceSearchResult(
                id: definition.id,
                canonicalName: definition.canonicalName,
                matchedAlias: ingredient.name,
                atcCode: definition.atcCode,
                classFlags: definition.classFlags,
                isCarePilotCurated: true,
              ),
      );
      draft.amount.text = ingredient.amount.toString();
      draft.unit = ingredient.unit;
      _ingredientDrafts.add(draft);
    }
  }

  @override
  void dispose() {
    _productNameSearchDebounce?.cancel();
    _ingredientSearchDebounce?.cancel();
    _name.dispose();
    _ingredientSearch.dispose();
    _dosageForm.dispose();
    _prescriber.dispose();
    _reason.dispose();
    for (final ingredient in _ingredientDrafts) {
      ingredient.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final documentedIngredientSuggestions = _documentedIngredientSuggestions;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          _isEditing
              ? l10n.editMedicationPlan
              : _supplement
              ? l10n.addSupplement
              : l10n.addMedication,
        ),
        content: SizedBox(
          width: 560,
          child: IgnorePointer(
            key: const Key('medication-form-lock'),
            ignoring: _saving,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(l10n.medicationType),
                        icon: const Icon(Icons.medication),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(
                          l10n.supplementType,
                          key: const Key('medication-supplement-type'),
                        ),
                        icon: const Icon(Icons.spa_outlined),
                      ),
                    ],
                    selected: {_supplement},
                    onSelectionChanged: (value) => setState(() {
                      _supplement = value.first;
                      if (!_supplement) _clearDsldSearchState();
                    }),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.medicationLabelStrengthTemplates,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.medicationLabelStrengthTemplatesHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in MedicationPresetCatalog.presets)
                        OutlinedButton.icon(
                          key: Key('medication-preset-${preset.id}'),
                          onPressed: () => _applyPreset(preset),
                          icon: const Icon(Icons.playlist_add_outlined),
                          label: Text(
                            l10n.applyMedicationLabelStrengthTemplate(
                              preset.label,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('medication-product-name'),
                    controller: _name,
                    maxLength: 160,
                    onChanged: _onProductNameChanged,
                    decoration: InputDecoration(
                      labelText: l10n.productTradeName,
                      suffixIcon: _searchingProductName
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (_productNameSearchFailed)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.localIngredientSearchUnavailable,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (_productNameSearchResults.isNotEmpty)
                    _IngredientSearchResults(
                      results: _productNameSearchResults,
                      onSelected: _addProductNameLocalCandidate,
                      title: l10n.productNameLocalIngredientMatches,
                      helperText: l10n.productNameLocalIngredientMatchesHelp,
                      candidateKeyPrefix: 'medication-product-local-candidate',
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.activeIngredientsAndDoses,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.ingredientEntryHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('medication-ingredient-search'),
                    controller: _ingredientSearch,
                    maxLength: _maximumIngredientNameLength,
                    onChanged: _onIngredientSearchChanged,
                    decoration: InputDecoration(
                      labelText: l10n.searchLocalIngredient,
                      hintText: l10n.searchLocalIngredientHint,
                      helperText: l10n.searchLocalIngredientHelper,
                      suffixIcon: _searchingIngredients
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (_ingredientSearchFailed)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.localIngredientSearchUnavailable,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (_shouldExplainMinimumSearchLength)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.searchLocalIngredientMinimum,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (_ingredientSearchResults.isNotEmpty)
                    _IngredientSearchResults(
                      results: _ingredientSearchResults,
                      onSelected: _addLocalCandidate,
                    ),
                  if (documentedIngredientSuggestions.isNotEmpty)
                    _DocumentedIngredientSuggestions(
                      names: documentedIngredientSuggestions,
                      onSelected: _addDocumentedIngredientName,
                    ),
                  if (_canSearchExternalCatalog) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('medication-rxnorm-search'),
                      onPressed: _isRxNormSearchBusy
                          ? null
                          : _searchRxNormExplicitly,
                      icon: _isRxNormSearchBusy
                          ? const _ButtonProgressIndicator()
                          : const Icon(Icons.travel_explore_outlined),
                      label: Text(l10n.searchRxNormOnline),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.rxNormOnlineSearchHelper,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (_rxNormApproximateFallbackAvailable) ...[
                      const SizedBox(height: 4),
                      OutlinedButton.icon(
                        key: const Key('medication-rxnorm-approximate-search'),
                        onPressed: _isRxNormSearchBusy
                            ? null
                            : _searchRxNormApproximateExplicitly,
                        icon: _isRxNormSearchBusy
                            ? const _ButtonProgressIndicator()
                            : const Icon(Icons.manage_search_outlined),
                        label: Text(l10n.searchRxNormApproximateOnline),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          l10n.rxNormApproximateSearchHelper,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ],
                  if (_rxNormSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_rxNormSearchResults.isNotEmpty)
                    _RxNormSearchResults(
                      results: _rxNormSearchResults,
                      onSelected: _addRxNormCandidate,
                    ),
                  if (_rxNormApproximateSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_rxNormApproximateSearchResults.isNotEmpty)
                    _RxNormSearchResults(
                      results: _rxNormApproximateSearchResults,
                      onSelected: _addRxNormCandidate,
                      isApproximateFallback: true,
                    ),
                  if (_supplement && _canSearchExternalCatalog) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('medication-dsld-search'),
                      onPressed: _dsldSearchRequestInFlight || _searchingDsld
                          ? null
                          : _searchDsldExplicitly,
                      icon: _dsldSearchRequestInFlight || _searchingDsld
                          ? const _ButtonProgressIndicator()
                          : const Icon(Icons.inventory_2_outlined),
                      label: Text(l10n.searchDsldOnline),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.dsldOnlineSearchHelper,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                  if (_dsldSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_fetchingDsldLabel)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          const _ButtonProgressIndicator(),
                          const SizedBox(width: 8),
                          Expanded(child: Text(l10n.dsldLabelLoading)),
                        ],
                      ),
                    ),
                  if (_dsldLabelFailed)
                    _ExternalCatalogError(text: l10n.dsldLabelUnavailable),
                  if (_dsldSearchResults.isNotEmpty)
                    _DsldSearchResults(
                      results: _dsldSearchResults,
                      onSelected:
                          _confirmingDsldLabel || _dsldLabelRequestInFlight
                          ? null
                          : _confirmAndFetchDsldLabel,
                    ),
                  if (_canOfferUnresolvedIngredient) ...[
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      key: const Key('medication-add-unresolved'),
                      onPressed: _confirmAddUnresolvedIngredient,
                      icon: const Icon(Icons.add_circle_outline),
                      label: Text(l10n.addUnresolvedIngredient),
                    ),
                  ],
                  if (_ingredientDrafts.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final ingredient in _ingredientDrafts) ...[
                      _IngredientDraftEditor(
                        key: ValueKey('medication-ingredient-${ingredient.id}'),
                        ingredient: ingredient,
                        units: _units,
                        onChanged: () => setState(() {}),
                        onNameChanged: (value) =>
                            _onIngredientNameChanged(ingredient, value),
                        onConfirmUnresolved: () =>
                            _confirmEditedUnresolvedIngredient(ingredient),
                        onResolveTrustedLocalIdentity:
                            ingredient.requiresManualIdentityReview &&
                                SubstanceCatalog.resolve(
                                      ingredient.name.text,
                                    ) !=
                                    null
                            ? () => _resolveTrustedLocalIdentity(ingredient)
                            : null,
                        onRemove: () => _removeIngredient(ingredient),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('medication-dosage-form'),
                    controller: _dosageForm,
                    maxLength: 80,
                    decoration: InputDecoration(
                      labelText: l10n.dosageFormOptional,
                      hintText: l10n.dosageFormHint,
                    ),
                  ),
                  TextField(
                    key: const Key('medication-prescriber'),
                    controller: _prescriber,
                    maxLength: 160,
                    decoration: InputDecoration(
                      labelText: l10n.prescriberOptional,
                    ),
                  ),
                  TextField(
                    key: const Key('medication-reason'),
                    controller: _reason,
                    maxLength: 300,
                    decoration: InputDecoration(
                      labelText: l10n.medicationReasonOptional,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MedicationFoodRequirement>(
                    initialValue: _foodRequirementConfirmed
                        ? _foodRequirement
                        : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.foodRelatedIntakeNote,
                      helperText: l10n.foodRelatedIntakeNoteHelp,
                    ),
                    hint: Text(l10n.foodRequirementSelectionRequired),
                    items: [
                      DropdownMenuItem(
                        value: MedicationFoodRequirement.unknown,
                        child: Text(l10n.foodRequirementUnknown),
                      ),
                      DropdownMenuItem(
                        value: MedicationFoodRequirement.withFood,
                        child: Text(l10n.foodRequirementWithFood),
                      ),
                      DropdownMenuItem(
                        value: MedicationFoodRequirement.independent,
                        child: Text(l10n.foodRequirementIndependent),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _foodRequirement = value;
                        _foodRequirementConfirmed = true;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.medicationDocumentedDailyTimes,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.medicationDocumentedDailyTimesHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  for (final slot in _scheduleSlots)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: Key('medication-schedule-time-${slot.id}'),
                              onPressed: () => _pickTimeForSlot(slot),
                              icon: const Icon(Icons.schedule),
                              label: Text(
                                slot.confirmed
                                    ? l10n.dailyAtTime(
                                        slot.time.format(context),
                                      )
                                    : l10n.medicationTimeSelectionRequired,
                              ),
                            ),
                          ),
                          if (_scheduleSlots.length > 1) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              key: Key(
                                'medication-remove-schedule-time-${slot.id}',
                              ),
                              tooltip: l10n.medicationRemoveDailyTime,
                              onPressed: () => _removeScheduleSlot(slot),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ],
                      ),
                    ),
                  if (_scheduleSlots.length <
                      MedicationEntryValidator.maximumScheduleSlots)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('medication-add-daily-time'),
                        onPressed: _addDailyTime,
                        icon: const Icon(Icons.add_alarm_outlined),
                        label: Text(l10n.medicationAddDailyTime),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickDate(isStart: true),
                        icon: const Icon(Icons.play_arrow_outlined),
                        label: Text(
                          _startDate == null
                              ? l10n.medicationStartOptional
                              : l10n.medicationStartAt(
                                  _dateLabel(context, _startDate!),
                                ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickDate(isStart: false),
                        icon: const Icon(Icons.stop_outlined),
                        label: Text(
                          _endDate == null
                              ? l10n.medicationEndOptional
                              : l10n.medicationEndAt(
                                  _dateLabel(context, _endDate!),
                                ),
                        ),
                      ),
                    ],
                  ),
                  if (_endDate != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        l10n.medicationDatedReminderHorizon(
                          ReminderService.maximumDatedMedicationNotifications,
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.medicationPlanDisclaimer,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('medication-save'),
            onPressed: _canSave ? _save : null,
            child: Text(_isEditing ? l10n.save : l10n.saveLocally),
          ),
        ],
      ),
    );
  }

  bool get _shouldExplainMinimumSearchLength {
    final query = _ingredientSearch.text.trim();
    return query.isNotEmpty && query.runes.length < 2;
  }

  bool get _canOfferUnresolvedIngredient =>
      _isValidIngredientName(_ingredientSearch.text);

  bool get _canSearchExternalCatalog {
    final query = _ingredientSearch.text.trim();
    return query.runes.length >= 2 && _isValidIngredientName(query);
  }

  /// RxNorm permits one active lookup at a time per provider. Keeping the
  /// exact and close-name actions mutually exclusive avoids a second tap
  /// turning into a provider-level in-progress error.
  bool get _isRxNormSearchBusy =>
      _rxNormRequestInFlight ||
      _rxNormApproximateRequestInFlight ||
      _searchingRxNorm ||
      _searchingRxNormApproximate;

  bool get _canSave =>
      !_saving &&
      _isValidProductName(_name.text) &&
      _ingredientDrafts.isNotEmpty &&
      _ingredientDrafts.every(_isCompleteIngredient) &&
      _scheduleSlots.isNotEmpty &&
      _scheduleSlots.every((slot) => slot.confirmed) &&
      _foodRequirementConfirmed &&
      !(_startDate != null &&
          _endDate != null &&
          _endDate!.isBefore(_startDate!));

  /// Searches a product or trade name on-device only. Selecting a result adds
  /// an ingredient identity, never a dose, form, schedule, or remote lookup.
  void _onProductNameChanged(String value) {
    final generation = ++_productNameSearchGeneration;
    final query = value.trim();
    _productNameSearchDebounce?.cancel();
    _productNameSearchDebounce = null;
    if (query.runes.length < 2 || !_isValidProductName(query)) {
      setState(() {
        _searchingProductName = false;
        _productNameSearchFailed = false;
        _productNameSearchResults = const [];
      });
      return;
    }
    setState(() {
      _searchingProductName = true;
      _productNameSearchFailed = false;
      _productNameSearchResults = const [];
    });
    _productNameSearchDebounce = Timer(_localSearchDebounce, () {
      _productNameSearchDebounce = null;
      if (!mounted || generation != _productNameSearchGeneration) return;
      unawaited(_searchLocalProductName(query, generation));
    });
  }

  void _clearProductNameSearchState() {
    _productNameSearchGeneration++;
    _productNameSearchDebounce?.cancel();
    _productNameSearchDebounce = null;
    _searchingProductName = false;
    _productNameSearchFailed = false;
    _productNameSearchResults = const [];
  }

  void _onIngredientSearchChanged(String value) {
    final generation = ++_searchGeneration;
    final query = value.trim();
    _ingredientSearchDebounce?.cancel();
    _ingredientSearchDebounce = null;
    if (query.runes.length < 2 || !_isValidIngredientName(query)) {
      setState(() {
        _clearExternalCatalogSearchStates();
        _searchingIngredients = false;
        _ingredientSearchFailed = false;
        _ingredientSearchResults = const [];
      });
      return;
    }
    setState(() {
      _clearExternalCatalogSearchStates();
      _searchingIngredients = true;
      _ingredientSearchFailed = false;
      _ingredientSearchResults = const [];
    });
    _ingredientSearchDebounce = Timer(_localSearchDebounce, () {
      _ingredientSearchDebounce = null;
      if (!mounted || generation != _searchGeneration) return;
      unawaited(_searchLocalIngredients(query, generation));
    });
  }

  void _clearExternalCatalogSearchStates() {
    _clearRxNormSearchState();
    _clearDsldSearchState();
  }

  void _clearRxNormSearchState() {
    _rxNormSearchGeneration++;
    _rxNormApproximateSearchGeneration++;
    _searchingRxNorm = false;
    _searchingRxNormApproximate = false;
    _rxNormSearchFailed = false;
    _rxNormApproximateSearchFailed = false;
    _rxNormApproximateFallbackAvailable = false;
    _rxNormSearchResults = const [];
    _rxNormApproximateSearchResults = const [];
  }

  void _clearDsldSearchState() {
    _dsldSearchGeneration++;
    _dsldDetailGeneration++;
    _searchingDsld = false;
    _fetchingDsldLabel = false;
    _dsldSearchFailed = false;
    _dsldLabelFailed = false;
    _dsldSearchResults = const [];
  }

  Future<void> _searchLocalIngredients(String query, int generation) async {
    try {
      final safeResults = await _searchLocalCandidates(
        query,
        isCurrent: () => mounted && generation == _searchGeneration,
      );
      if (safeResults == null || !mounted || generation != _searchGeneration) {
        return;
      }
      setState(() {
        _searchingIngredients = false;
        _ingredientSearchResults = safeResults;
      });
    } on Object {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _searchingIngredients = false;
        _ingredientSearchFailed = true;
        _ingredientSearchResults = const [];
      });
    }
  }

  Future<void> _searchLocalProductName(String query, int generation) async {
    try {
      final safeResults = await _searchLocalCandidates(
        query,
        isCurrent: () => mounted && generation == _productNameSearchGeneration,
      );
      if (safeResults == null ||
          !mounted ||
          generation != _productNameSearchGeneration) {
        return;
      }
      setState(() {
        _searchingProductName = false;
        _productNameSearchResults = safeResults;
      });
    } on Object {
      if (!mounted || generation != _productNameSearchGeneration) return;
      setState(() {
        _searchingProductName = false;
        _productNameSearchFailed = true;
        _productNameSearchResults = const [];
      });
    }
  }

  /// Reuses the exact local search policy for product text and ingredient
  /// text. A package's stated strength can narrow an identity lookup, but it
  /// is never adopted as the person's recorded amount.
  Future<List<SubstanceSearchResult>?> _searchLocalCandidates(
    String query, {
    required bool Function() isCurrent,
  }) async {
    var safeResults = _safeSearchResults(
      await _runLocalSubstanceSearch(query),
    );
    if (!isCurrent()) return null;
    final identityQuery = _identityQueryWithoutTrailingStrength(query);
    if (identityQuery != null &&
        !safeResults.any((result) => result.isCarePilotCurated)) {
      try {
        final fallbackResults = _safeSearchResults(
          await _runLocalSubstanceSearch(identityQuery),
        );
        if (!isCurrent()) return null;
        safeResults = _mergeLocalSearchResults(fallbackResults, safeResults);
      } on Object {
        // The original local search completed successfully. A supplementary
        // strength-free lookup must not make its result unavailable.
      }
    }
    return isCurrent() ? safeResults : null;
  }

  Future<List<SubstanceSearchResult>> _runLocalSubstanceSearch(String query) {
    final search = widget.localSubstanceSearch;
    return search == null
        ? _searchBundledSubstances(
            query,
            limit: _maximumIngredientSearchResults,
          )
        : search(query, limit: _maximumIngredientSearchResults);
  }

  /// Lets a pasted package name find an on-device identity without treating a
  /// stated strength as a documented dose. The original package text remains
  /// the product/trade-name text; a stated strength is never adopted as dose.
  String? _identityQueryWithoutTrailingStrength(String query) {
    final match = _trailingStrengthSegment.firstMatch(query);
    if (match == null) return null;
    final identityQuery = query.substring(0, match.start).trim();
    return identityQuery.runes.length >= 2 &&
            _isValidIngredientName(identityQuery)
        ? identityQuery
        : null;
  }

  List<SubstanceSearchResult> _mergeLocalSearchResults(
    List<SubstanceSearchResult> preferred,
    List<SubstanceSearchResult> secondary,
  ) {
    final merged = <SubstanceSearchResult>[];
    final seen = <String>{};
    for (final result in [...preferred, ...secondary]) {
      if (!seen.add('${result.id}\u0000${result.matchedAlias}')) continue;
      merged.add(result);
      if (merged.length == _maximumIngredientSearchResults) break;
    }
    return List<SubstanceSearchResult>.unmodifiable(merged);
  }

  /// Starts an RxNorm request only from the explicit button. Typing remains
  /// local-only; neither this query nor a remote candidate is persisted.
  Future<void> _searchRxNormExplicitly() async {
    final query = _ingredientSearch.text.trim();
    if (_isRxNormSearchBusy || !_canSearchExternalCatalog) return;
    _rxNormRequestInFlight = true;
    final generation = ++_rxNormSearchGeneration;
    setState(() {
      _searchingRxNorm = true;
      _rxNormSearchFailed = false;
      _rxNormSearchResults = const [];
      _rxNormApproximateFallbackAvailable = false;
      _rxNormApproximateSearchFailed = false;
      _rxNormApproximateSearchResults = const [];
    });
    try {
      final results = await _fetchRxNormWithConsent(
        query,
        search: _runRxNormSearch,
        isCurrentSearch: () => generation == _rxNormSearchGeneration,
      );
      if (!mounted || generation != _rxNormSearchGeneration) return;
      if (results == null) {
        setState(() => _searchingRxNorm = false);
        return;
      }
      final safeResults = _safeRxNormSearchResults(results);
      setState(() {
        _searchingRxNorm = false;
        _rxNormSearchResults = safeResults;
        _rxNormApproximateFallbackAvailable = safeResults.isEmpty;
      });
    } on Object {
      if (!mounted || generation != _rxNormSearchGeneration) return;
      setState(() {
        _searchingRxNorm = false;
        _rxNormSearchFailed = true;
        _rxNormSearchResults = const [];
        _rxNormApproximateFallbackAvailable = false;
      });
    } finally {
      if (mounted) {
        setState(() => _rxNormRequestInFlight = false);
      } else {
        _rxNormRequestInFlight = false;
      }
    }
  }

  /// Runs RxNorm's approximate endpoint only after the person deliberately
  /// asks for a close-name fallback following an empty exact search.
  Future<void> _searchRxNormApproximateExplicitly() async {
    final query = _ingredientSearch.text.trim();
    if (!_rxNormApproximateFallbackAvailable ||
        _isRxNormSearchBusy ||
        !_canSearchExternalCatalog) {
      return;
    }
    _rxNormApproximateRequestInFlight = true;
    final generation = ++_rxNormApproximateSearchGeneration;
    setState(() {
      _searchingRxNormApproximate = true;
      _rxNormApproximateSearchFailed = false;
      _rxNormApproximateSearchResults = const [];
    });
    try {
      final results = await _fetchRxNormWithConsent(
        query,
        search: _runRxNormApproximateSearch,
        isCurrentSearch: () => generation == _rxNormApproximateSearchGeneration,
      );
      if (!mounted || generation != _rxNormApproximateSearchGeneration) {
        return;
      }
      if (results == null) {
        setState(() => _searchingRxNormApproximate = false);
        return;
      }
      setState(() {
        _searchingRxNormApproximate = false;
        _rxNormApproximateSearchResults = _safeRxNormSearchResults(
          results,
          approximateOnly: true,
        );
      });
    } on Object {
      if (!mounted || generation != _rxNormApproximateSearchGeneration) {
        return;
      }
      setState(() {
        _searchingRxNormApproximate = false;
        _rxNormApproximateSearchFailed = true;
        _rxNormApproximateSearchResults = const [];
      });
    } finally {
      if (mounted) {
        setState(() => _rxNormApproximateRequestInFlight = false);
      } else {
        _rxNormApproximateRequestInFlight = false;
      }
    }
  }

  Future<List<RxNormIdentityCandidate>?> _fetchRxNormWithConsent(
    String query, {
    required RxNormIdentitySearch search,
    required bool Function() isCurrentSearch,
  }) async {
    try {
      return await search(query);
    } on ExternalCatalogConsentRequired {
      if (!mounted || !isCurrentSearch()) return null;
      final consented = await _confirmRxNormConsent();
      if (!mounted || !isCurrentSearch() || !consented) {
        return null;
      }
      return search(query);
    }
  }

  Future<List<RxNormIdentityCandidate>> _runRxNormSearch(String query) {
    final search = widget.rxNormIdentitySearch;
    return search != null
        ? search(query)
        : ref
              .read(carePilotControllerProvider.notifier)
              .searchRxNormIdentity(query);
  }

  Future<List<RxNormIdentityCandidate>> _runRxNormApproximateSearch(
    String query,
  ) {
    final search = widget.rxNormApproximateIdentitySearch;
    return search != null
        ? search(query)
        : ref
              .read(carePilotControllerProvider.notifier)
              .searchRxNormApproximateIdentity(query);
  }

  Future<bool> _confirmRxNormConsent() => _confirmExternalCatalogConsent(
    title: AppLocalizations.of(context)!.rxNormConsentTitle,
    detail: AppLocalizations.of(context)!.rxNormConsentDetail,
    approveLabel: AppLocalizations.of(context)!.enableRxNormLookup,
    enable: () {
      final setEnabled = widget.setRxNormLookupEnabled;
      return setEnabled != null
          ? setEnabled(true)
          : ref
                .read(carePilotControllerProvider.notifier)
                .setRxNormLookupEnabled(true);
    },
  );

  /// Starts a DSLD query only from the supplement-specific explicit button.
  Future<void> _searchDsldExplicitly() async {
    final query = _ingredientSearch.text.trim();
    if (_dsldSearchRequestInFlight ||
        !_supplement ||
        !_canSearchExternalCatalog) {
      return;
    }
    _dsldSearchRequestInFlight = true;
    final generation = ++_dsldSearchGeneration;
    setState(() {
      _searchingDsld = true;
      _dsldSearchFailed = false;
      _dsldLabelFailed = false;
      _dsldSearchResults = const [];
    });
    try {
      final results = await _fetchDsldSearchWithConsent(query, generation);
      if (!mounted || generation != _dsldSearchGeneration || !_supplement) {
        return;
      }
      if (results == null) {
        setState(() => _searchingDsld = false);
        return;
      }
      setState(() {
        _searchingDsld = false;
        _dsldSearchResults = _safeDsldSearchResults(results);
      });
    } on Object {
      if (!mounted || generation != _dsldSearchGeneration) return;
      setState(() {
        _searchingDsld = false;
        _dsldSearchFailed = true;
        _dsldSearchResults = const [];
      });
    } finally {
      if (mounted) {
        setState(() => _dsldSearchRequestInFlight = false);
      } else {
        _dsldSearchRequestInFlight = false;
      }
    }
  }

  Future<List<DsldLabelSearchCandidate>?> _fetchDsldSearchWithConsent(
    String query,
    int generation,
  ) async {
    try {
      return await _runDsldSearch(query);
    } on ExternalCatalogConsentRequired {
      if (!mounted || generation != _dsldSearchGeneration) return null;
      final consented = await _confirmDsldConsent();
      if (!mounted || generation != _dsldSearchGeneration || !consented) {
        return null;
      }
      return _runDsldSearch(query);
    }
  }

  Future<List<DsldLabelSearchCandidate>> _runDsldSearch(String query) {
    final search = widget.dsldSupplementLabelSearch;
    return search != null
        ? search(query)
        : ref
              .read(carePilotControllerProvider.notifier)
              .searchDsldSupplementLabels(query);
  }

  Future<bool> _confirmDsldConsent() => _confirmExternalCatalogConsent(
    title: AppLocalizations.of(context)!.dsldConsentTitle,
    detail: AppLocalizations.of(context)!.dsldConsentDetail,
    approveLabel: AppLocalizations.of(context)!.enableDsldLookup,
    enable: () {
      final setEnabled = widget.setDsldSupplementLookupEnabled;
      return setEnabled != null
          ? setEnabled(true)
          : ref
                .read(carePilotControllerProvider.notifier)
                .setDsldSupplementLookupEnabled(true);
    },
  );

  Future<bool> _confirmExternalCatalogConsent({
    required String title,
    required String detail,
    required String approveLabel,
    required Future<void> Function() enable,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(approveLabel),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return false;
    try {
      await enable();
      return mounted;
    } on Object {
      if (mounted) _showError(l10n.externalCatalogSearchUnavailable);
      return false;
    }
  }

  Future<void> _confirmAndFetchDsldLabel(
    DsldLabelSearchCandidate candidate,
  ) async {
    if (_confirmingDsldLabel ||
        _dsldLabelRequestInFlight ||
        !_supplement ||
        !_isSafeDsldSearchResult(candidate)) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final searchGeneration = _dsldSearchGeneration;
    setState(() => _confirmingDsldLabel = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dsldLabelDetailTitle),
        content: Text(l10n.dsldLabelDetailConfirmation(candidate.labelId)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.retrieveDsldLabelDetails),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _confirmingDsldLabel = false);
    if (confirmed != true ||
        !_supplement ||
        searchGeneration != _dsldSearchGeneration) {
      return;
    }

    final generation = ++_dsldDetailGeneration;
    _dsldLabelRequestInFlight = true;
    setState(() {
      _fetchingDsldLabel = true;
      _dsldLabelFailed = false;
    });
    try {
      final lookup = await _fetchDsldLabelWithConsent(
        candidate.labelId,
        generation,
      );
      if (!mounted || generation != _dsldDetailGeneration || !_supplement) {
        return;
      }
      if (lookup.cancelled) {
        setState(() => _fetchingDsldLabel = false);
        return;
      }
      final label = lookup.label;
      if (label == null || !_isSafeDsldLabel(label)) {
        setState(() {
          _fetchingDsldLabel = false;
          _dsldLabelFailed = true;
        });
        return;
      }
      setState(() => _fetchingDsldLabel = false);
      final selection = await showDialog<_DsldLabelReviewSelection>(
        context: context,
        builder: (context) => _DsldLabelReviewDialog(label: label),
      );
      if (!mounted || generation != _dsldDetailGeneration) return;
      if (selection == null) return;
      if (selection.copyFacts) {
        _copyDsldLabelFacts(label);
      } else {
        final rawIngredientName = selection.ingredientName;
        if (rawIngredientName == null ||
            !_isValidIngredientName(rawIngredientName)) {
          return;
        }
        _addIngredientDraft(
          name: rawIngredientName,
          requiresUnresolvedConfirmation: true,
          // A U.S. label is a reference, not a verified local identity.
          // Retain its raw name until the person explicitly chooses a trusted
          // on-device catalog match in the ingredient editor.
          requiresManualIdentityReview: true,
        );
      }
    } on Object {
      if (!mounted || generation != _dsldDetailGeneration) return;
      setState(() {
        _fetchingDsldLabel = false;
        _dsldLabelFailed = true;
      });
    } finally {
      if (mounted) {
        setState(() => _dsldLabelRequestInFlight = false);
      } else {
        _dsldLabelRequestInFlight = false;
      }
    }
  }

  Future<_DsldLabelLookupResult> _fetchDsldLabelWithConsent(
    String labelId,
    int generation,
  ) async {
    try {
      return _DsldLabelLookupResult.completed(
        await _runDsldLabelLookup(labelId),
      );
    } on ExternalCatalogConsentRequired {
      if (!mounted || generation != _dsldDetailGeneration) {
        return const _DsldLabelLookupResult.cancelled();
      }
      final consented = await _confirmDsldConsent();
      if (!mounted || generation != _dsldDetailGeneration || !consented) {
        return const _DsldLabelLookupResult.cancelled();
      }
      return _DsldLabelLookupResult.completed(
        await _runDsldLabelLookup(labelId),
      );
    }
  }

  Future<DsldSupplementLabel?> _runDsldLabelLookup(String labelId) {
    final lookup = widget.dsldSupplementLabelDetailLookup;
    return lookup != null
        ? lookup(labelId)
        : ref
              .read(carePilotControllerProvider.notifier)
              .lookupDsldSupplementLabel(labelId);
  }

  List<RxNormIdentityCandidate> _safeRxNormSearchResults(
    List<RxNormIdentityCandidate> results, {
    bool approximateOnly = false,
  }) {
    final safe = <RxNormIdentityCandidate>[];
    final seen = <String>{};
    for (final result in results) {
      if (approximateOnly && result.matchKind != RxNormMatchKind.approximate) {
        continue;
      }
      if (!_isSafeRxNormCandidate(result) || !seen.add(result.rxcui)) continue;
      safe.add(result);
      if (safe.length == _maximumRxNormSearchResults) break;
    }
    return List<RxNormIdentityCandidate>.unmodifiable(safe);
  }

  bool _isSafeRxNormCandidate(RxNormIdentityCandidate candidate) =>
      _isNumericIdentifier(candidate.rxcui) &&
      _isValidIngredientName(candidate.displayName);

  List<DsldLabelSearchCandidate> _safeDsldSearchResults(
    List<DsldLabelSearchCandidate> results,
  ) {
    final safe = <DsldLabelSearchCandidate>[];
    final seen = <String>{};
    for (final result in results) {
      if (!_isSafeDsldSearchResult(result) || !seen.add(result.labelId)) {
        continue;
      }
      safe.add(result);
      if (safe.length == _maximumDsldSearchResults) break;
    }
    return List<DsldLabelSearchCandidate>.unmodifiable(safe);
  }

  bool _isSafeDsldSearchResult(DsldLabelSearchCandidate candidate) =>
      _isNumericIdentifier(candidate.labelId) &&
      _isSafeDisplayText(candidate.productName, maximumLength: 240) &&
      (candidate.brandName == null ||
          _isSafeDisplayText(candidate.brandName!, maximumLength: 200));

  bool _isSafeDsldLabel(DsldSupplementLabel label) {
    if (!_isNumericIdentifier(label.labelId) ||
        !_isSafeDisplayText(label.productName, maximumLength: 240) ||
        (label.brandName != null &&
            !_isSafeDisplayText(label.brandName!, maximumLength: 200)) ||
        label.ingredients.length > _maximumDsldIngredients ||
        (label.entryDate != null &&
            (label.entryDate!.year < 1900 || label.entryDate!.year > 2100))) {
      return false;
    }
    return label.ingredients.every(
      (ingredient) =>
          _isValidIngredientName(ingredient.name) &&
          ingredient.declaredPerServingAmounts.length <= _maximumDsldAmounts &&
          ingredient.declaredPerServingAmounts.every(
            (amount) =>
                amount.amount.isFinite &&
                amount.amount > 0 &&
                amount.amount <= 1000000000 &&
                _isSafeDisplayText(amount.unit, maximumLength: 24),
          ),
    );
  }

  bool _isNumericIdentifier(String value) =>
      RegExp(r'^\d{1,12}$').hasMatch(value);

  bool _isSafeDisplayText(String value, {required int maximumLength}) =>
      _isSafeBoundedText(value, maximumLength: maximumLength);

  List<SubstanceSearchResult> _safeSearchResults(
    List<SubstanceSearchResult> results,
  ) {
    final seen = <String>{};
    final safe = <SubstanceSearchResult>[];
    for (final result in results) {
      final sanitized = _sanitizeSearchResult(result);
      if (sanitized == null) continue;
      if (!seen.add('${sanitized.id}\u0000${sanitized.matchedAlias}')) {
        continue;
      }
      safe.add(sanitized);
      if (safe.length == _maximumIngredientSearchResults) break;
    }
    return List<SubstanceSearchResult>.unmodifiable(safe);
  }

  /// Suggestions from the person's existing local plans. They deliberately
  /// carry just a name: strength, unit, schedule, and safety identity are
  /// independently re-entered and explicitly resolved in this new form.
  List<String> get _documentedIngredientSuggestions {
    final rawQuery = _ingredientSearch.text;
    if (!_isValidIngredientName(rawQuery)) return const [];
    final query = SubstanceCatalog.normalizeLoose(rawQuery);
    if (query.length < 2) return const [];

    final selectedNames = {
      for (final ingredient in _ingredientDrafts)
        _ingredientNameKey(ingredient.name.text),
    };
    final seenNames = <String>{};
    final candidates = <({String name, int score})>[];
    for (final rawName in widget.documentedIngredientNames.take(
      _maximumDocumentedIngredientSourceNames,
    )) {
      final name = rawName.trim();
      if (!_isValidIngredientName(name)) continue;
      final key = _ingredientNameKey(name);
      if (selectedNames.contains(key) || !seenNames.add(key)) continue;
      final score = _localSearchScore(
        SubstanceCatalog.normalizeLoose(name),
        query,
      );
      if (score == null) continue;
      candidates.add((name: name, score: score));
    }
    candidates.sort((left, right) {
      final score = left.score.compareTo(right.score);
      return score != 0 ? score : left.name.compareTo(right.name);
    });
    return candidates
        .take(_maximumDocumentedIngredientSuggestions)
        .map((candidate) => candidate.name)
        .toList(growable: false);
  }

  /// A callback is not a trusted safety boundary. Re-derive curation from the
  /// immutable catalog and replace metadata instead of accepting caller data.
  /// Unknown candidates remain useful name suggestions, but cannot bypass the
  /// explicit unresolved confirmation flow.
  SubstanceSearchResult? _sanitizeSearchResult(SubstanceSearchResult value) {
    if (value.id.isEmpty ||
        value.id.length > 160 ||
        CatalogText.hasUnsafeText(value.id) ||
        !_isValidIngredientName(value.canonicalName) ||
        !_isValidIngredientName(value.matchedAlias)) {
      return null;
    }
    final curated = _trustedCarePilotDefinitionFor(value);
    if (curated != null) {
      return SubstanceSearchResult(
        id: curated.id,
        canonicalName: curated.canonicalName,
        matchedAlias: value.matchedAlias.trim(),
        atcCode: curated.atcCode,
        classFlags: curated.classFlags,
        isCarePilotCurated: true,
      );
    }
    return SubstanceSearchResult(
      id: value.id,
      canonicalName: value.canonicalName.trim(),
      matchedAlias: value.matchedAlias.trim(),
      classFlags: const {},
      isBundledRxNormIdentity: value.isBundledRxNormIdentity,
    );
  }

  SubstanceDefinition? _trustedCarePilotDefinitionFor(
    SubstanceSearchResult value,
  ) {
    final normalizedCanonical = SubstanceCatalog.normalizeLoose(
      value.canonicalName,
    );
    final normalizedAlias = SubstanceCatalog.normalizeLoose(value.matchedAlias);
    for (final definition in SubstanceCatalog.entries) {
      if (definition.id != value.id ||
          SubstanceCatalog.normalizeLoose(definition.canonicalName) !=
              normalizedCanonical ||
          !definition.normalizedAliases.contains(normalizedAlias)) {
        continue;
      }
      return definition;
    }
    return null;
  }

  Future<List<SubstanceSearchResult>> _searchBundledSubstances(
    String query, {
    required int limit,
  }) async {
    final normalizedQuery = SubstanceCatalog.normalizeLoose(query);
    if (normalizedQuery.length < 2) return const [];
    final candidates = <({SubstanceSearchResult result, int score})>[];
    for (final definition in SubstanceCatalog.entries) {
      final aliases = <String>{
        definition.canonicalName,
        ...definition.aliases,
      }.toList(growable: false)..sort();
      final matchingAliases =
          aliases
              .where(
                (alias) =>
                    _localSearchScore(
                      SubstanceCatalog.normalizeLoose(alias),
                      normalizedQuery,
                    ) !=
                    null,
              )
              .toList(growable: false)
            ..sort(
              (left, right) =>
                  _localSearchScore(
                    SubstanceCatalog.normalizeLoose(left),
                    normalizedQuery,
                  )!.compareTo(
                    _localSearchScore(
                      SubstanceCatalog.normalizeLoose(right),
                      normalizedQuery,
                    )!,
                  ),
            );
      if (matchingAliases.isEmpty) continue;
      final matchedAlias = matchingAliases.first;
      candidates.add((
        result: SubstanceSearchResult(
          id: definition.id,
          canonicalName: definition.canonicalName,
          matchedAlias: matchedAlias,
          atcCode: definition.atcCode,
          classFlags: definition.classFlags,
          isCarePilotCurated: true,
        ),
        score: _localSearchScore(
          SubstanceCatalog.normalizeLoose(matchedAlias),
          normalizedQuery,
        )!,
      ));
    }
    candidates.sort((left, right) {
      final score = left.score.compareTo(right.score);
      if (score != 0) return score;
      return left.result.canonicalName.compareTo(right.result.canonicalName);
    });
    return candidates
        .take(limit)
        .map((candidate) => candidate.result)
        .toList(growable: false);
  }

  int? _localSearchScore(String value, String query) {
    if (value == query) return 0;
    if (value.startsWith(query)) return 1;
    if (value.split(' ').any((token) => token.startsWith(query))) return 2;
    return null;
  }

  /// Applies only a reviewed package-label template. It never provides a
  /// schedule, food instruction, dates, prescriber, reason, consent, or a
  /// remote lookup. The catalog is resolved again so a future caller cannot
  /// pass catalog-shaped but unverified template data into this form.
  void _applyPreset(MedicationPresetDefinition candidate) {
    final preset = MedicationPresetCatalog.resolve(candidate.id);
    if (preset == null) return;

    final definitions = <SubstanceDefinition>[];
    for (final ingredient in preset.ingredients) {
      final definition = MedicationPresetCatalog.resolveIngredient(ingredient);
      if (definition == null) return;
      definitions.add(definition);
    }
    if (definitions.isEmpty) return;

    final drafts = <_IngredientDraft>[];
    for (var index = 0; index < preset.ingredients.length; index++) {
      final ingredient = preset.ingredients[index];
      final definition = definitions[index];
      final draft = _IngredientDraft(
        id: '${_nextIngredientId + drafts.length}',
        name: ingredient.alias,
        localCandidate: SubstanceSearchResult(
          id: definition.id,
          canonicalName: definition.canonicalName,
          matchedAlias: ingredient.alias,
          atcCode: definition.atcCode,
          classFlags: definition.classFlags,
          isCarePilotCurated: true,
        ),
      );
      draft.amount.text = _formatPresetAmount(ingredient.amount);
      draft.unit = ingredient.unit;
      drafts.add(draft);
    }

    final previousDrafts = List<_IngredientDraft>.of(_ingredientDrafts);
    _productNameSearchDebounce?.cancel();
    _productNameSearchDebounce = null;
    _ingredientSearchDebounce?.cancel();
    _ingredientSearchDebounce = null;
    setState(() {
      _name.text = preset.productName;
      _dosageForm.text = preset.dosageForm;
      _supplement = preset.isSupplement;
      _ingredientDrafts
        ..clear()
        ..addAll(drafts);
      _ingredientSearch.clear();
      _searchGeneration++;
      _searchingIngredients = false;
      _ingredientSearchFailed = false;
      _ingredientSearchResults = const [];
      _clearProductNameSearchState();
      _clearExternalCatalogSearchStates();
    });
    _nextIngredientId += drafts.length;
    for (final draft in previousDrafts) {
      draft.dispose();
    }
  }

  String _formatPresetAmount(double amount) =>
      amount == amount.roundToDouble() ? amount.toInt().toString() : '$amount';

  void _addLocalCandidate(SubstanceSearchResult candidate) {
    final rawName = candidate.matchedAlias.trim();
    if (!_isValidIngredientName(rawName)) return;
    final productName = _ingredientSearch.text.trim();
    final added = _addIngredientDraft(
      name: rawName,
      localCandidate: candidate,
      requiresUnresolvedConfirmation: !candidate.isCarePilotCurated,
    );
    if (added &&
        candidate.isCarePilotCurated &&
        _name.text.trim().isEmpty &&
        _isValidProductName(productName)) {
      _name.text = productName;
    }
  }

  /// Adds only a selected local identity from the product-name search. The
  /// product field remains the person's entered package or trade text; amounts,
  /// units, form, schedule, and all other plan details stay untouched.
  void _addProductNameLocalCandidate(SubstanceSearchResult candidate) {
    final rawName = candidate.matchedAlias.trim();
    if (!_isValidIngredientName(rawName)) return;
    final added = _addIngredientDraft(
      name: rawName,
      localCandidate: candidate,
      requiresUnresolvedConfirmation: !candidate.isCarePilotCurated,
    );
    if (!added) return;
    setState(() => _clearProductNameSearchState());
  }

  void _addDocumentedIngredientName(String value) {
    final rawName = value.trim();
    if (!_isValidIngredientName(rawName)) return;

    // A prior local plan is a spelling aid, never proof that its old clinical
    // metadata, amount, unit, or schedule still applies. In particular, an
    // external or historic raw name must not regain a safety identity merely
    // because it happens to match today's catalog; the person can choose the
    // explicit trusted-local resolution action shown on the draft instead.
    _addIngredientDraft(
      name: rawName,
      requiresUnresolvedConfirmation: true,
      requiresManualIdentityReview: true,
    );
  }

  /// RxNorm's identifier intentionally stops here. The reviewed display name
  /// can fill an empty editable product-name field and becomes an editable
  /// ingredient draft; no RxCUI or clinical metadata can reach save.
  void _addRxNormCandidate(RxNormIdentityCandidate candidate) {
    final rawName = candidate.displayName.trim();
    if (!_isValidIngredientName(rawName)) return;
    final shouldCopyProductName =
        _name.text.trim().isEmpty && _isValidProductName(rawName);
    final added = _addIngredientDraft(
      name: rawName,
      requiresUnresolvedConfirmation: true,
      requiresManualIdentityReview:
          candidate.matchKind == RxNormMatchKind.approximate,
    );
    if (added && shouldCopyProductName) _name.text = rawName;
  }

  /// Copies only selected-label names into the editable local form.
  ///
  /// DSLD's per-serving amounts are reference facts, not the person's dose,
  /// so they are deliberately never copied. Neither schedule nor safety
  /// metadata exists on this path. Every imported name stays unresolved until
  /// the person separately selects a trusted local catalog match.
  void _copyDsldLabelFacts(DsldSupplementLabel label) {
    final l10n = AppLocalizations.of(context)!;
    if (!_isSafeDsldLabel(label)) return;

    final productName = label.productName.trim();
    final shouldCopyProductName =
        _name.text.trim().isEmpty && _isValidProductName(productName);
    final existingNames = {
      for (final ingredient in _ingredientDrafts)
        _ingredientNameKey(ingredient.name.text),
    };
    final namesToCopy = <String>[];
    for (final ingredient in label.ingredients) {
      final name = ingredient.name.trim();
      if (!_isValidIngredientName(name)) return;
      if (existingNames.add(_ingredientNameKey(name))) {
        namesToCopy.add(name);
      }
    }
    if (namesToCopy.isEmpty && !shouldCopyProductName) {
      _showError(l10n.ingredientAlreadyAdded);
      return;
    }
    if (_ingredientDrafts.length + namesToCopy.length > _maximumIngredients) {
      _showError(l10n.tooManyIngredients);
      return;
    }

    final drafts = [
      for (var index = 0; index < namesToCopy.length; index++)
        _IngredientDraft(
          id: '${_nextIngredientId + index}',
          name: namesToCopy[index],
          requiresUnresolvedConfirmation: true,
          requiresManualIdentityReview: true,
        ),
    ];
    _ingredientSearchDebounce?.cancel();
    _ingredientSearchDebounce = null;
    setState(() {
      if (shouldCopyProductName) {
        _name.text = productName;
      }
      _ingredientDrafts.addAll(drafts);
      _searchGeneration++;
      _searchingIngredients = false;
      _ingredientSearchFailed = false;
      _ingredientSearchResults = const [];
      _clearExternalCatalogSearchStates();
    });
    _nextIngredientId += drafts.length;
    _ingredientSearch.clear();
  }

  String _ingredientNameKey(String value) {
    final normalized = CatalogText.normalizeSearchTerm(value);
    return normalized.isEmpty
        ? 'raw:${value.trim().toLowerCase()}'
        : normalized;
  }

  Future<void> _confirmAddUnresolvedIngredient() async {
    final l10n = AppLocalizations.of(context)!;
    final rawName = _ingredientSearch.text.trim();
    if (!_isValidIngredientName(rawName)) {
      _showError(l10n.invalidIngredientName);
      return;
    }
    final shouldAdd = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.addUnresolvedIngredient),
        content: Text(l10n.unresolvedIngredientAddConfirmation(rawName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.addUnresolvedIngredient),
          ),
        ],
      ),
    );
    if (!mounted || shouldAdd != true) return;
    _addIngredientDraft(name: rawName);
  }

  bool _addIngredientDraft({
    required String name,
    SubstanceSearchResult? localCandidate,
    bool requiresUnresolvedConfirmation = false,
    bool requiresManualIdentityReview = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    if (_ingredientDrafts.length >= _maximumIngredients) {
      _showError(l10n.tooManyIngredients);
      return false;
    }
    final normalizedName = CatalogText.normalizeSearchTerm(name);
    if (_ingredientDrafts.any(
      (ingredient) =>
          CatalogText.normalizeSearchTerm(ingredient.name.text) ==
          normalizedName,
    )) {
      _showError(l10n.ingredientAlreadyAdded);
      return false;
    }
    final ingredient = _IngredientDraft(
      id: '${_nextIngredientId++}',
      name: name.trim(),
      localCandidate: localCandidate,
      requiresUnresolvedConfirmation: requiresUnresolvedConfirmation,
      requiresManualIdentityReview: requiresManualIdentityReview,
    );
    _ingredientSearchDebounce?.cancel();
    _ingredientSearchDebounce = null;
    setState(() {
      _ingredientDrafts.add(ingredient);
      _searchGeneration++;
      _searchingIngredients = false;
      _ingredientSearchResults = const [];
      _ingredientSearchFailed = false;
      _clearExternalCatalogSearchStates();
    });
    _ingredientSearch.clear();
    return true;
  }

  void _onIngredientNameChanged(_IngredientDraft ingredient, String value) {
    final changed =
        CatalogText.normalizeSearchTerm(value) !=
        CatalogText.normalizeSearchTerm(ingredient.selectedRawName);
    if (changed) {
      ingredient.localCandidate = null;
      ingredient.requiresUnresolvedConfirmation = true;
    }
    setState(() {});
  }

  Future<void> _confirmEditedUnresolvedIngredient(
    _IngredientDraft ingredient,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final rawName = ingredient.name.text.trim();
    if (!_isValidIngredientName(rawName)) {
      _showError(l10n.invalidIngredientName);
      return;
    }
    final isOfflineRxNormIdentity =
        ingredient.localCandidate?.isOfflineRxNormIdentity ?? false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isOfflineRxNormIdentity
              ? l10n.confirmRxNormIdentityIngredient
              : l10n.confirmEditedUnresolvedIngredient,
        ),
        content: Text(
          isOfflineRxNormIdentity
              ? l10n.rxNormLocalIdentityConfirmation(rawName)
              : l10n.editedUnresolvedIngredientConfirmation(rawName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              isOfflineRxNormIdentity
                  ? l10n.confirmRxNormIdentityIngredient
                  : l10n.confirmEditedUnresolvedIngredient,
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => ingredient.requiresUnresolvedConfirmation = false);
  }

  void _resolveTrustedLocalIdentity(_IngredientDraft ingredient) {
    final definition = SubstanceCatalog.resolve(ingredient.name.text);
    if (definition == null) return;
    setState(() {
      ingredient.localCandidate = SubstanceSearchResult(
        id: definition.id,
        canonicalName: definition.canonicalName,
        matchedAlias: ingredient.name.text.trim(),
        atcCode: definition.atcCode,
        classFlags: definition.classFlags,
        isCarePilotCurated: true,
      );
      ingredient.requiresManualIdentityReview = false;
      ingredient.requiresUnresolvedConfirmation = false;
    });
  }

  void _removeIngredient(_IngredientDraft ingredient) {
    setState(() => _ingredientDrafts.remove(ingredient));
    ingredient.dispose();
  }

  bool _isValidIngredientName(String value) =>
      _isSafeBoundedText(value, maximumLength: _maximumIngredientNameLength);

  bool _isValidProductName(String value) =>
      _isSafeBoundedText(value, maximumLength: 160);

  bool _isSafeBoundedText(String value, {required int maximumLength}) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty &&
        trimmed.length <= maximumLength &&
        !CatalogText.hasUnsafeText(trimmed) &&
        !trimmed.runes.any(_isAdditionalUnsafeText);
  }

  bool _isAdditionalUnsafeText(int codePoint) =>
      codePoint == 0x00ad ||
      codePoint == 0x034f ||
      codePoint == 0x180e ||
      codePoint == 0x2028 ||
      codePoint == 0x2029 ||
      (codePoint >= 0x2060 && codePoint <= 0x206f);

  Future<void> _pickTimeForSlot(_ScheduleSlotDraft slot) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: slot.time,
    );
    if (!mounted || picked == null) return;
    if (_hasDuplicateScheduleTime(picked, except: slot)) {
      return _showError(
        AppLocalizations.of(context)!.medicationDuplicateDailyTime,
      );
    }
    setState(() {
      slot.time = picked;
      slot.confirmed = true;
    });
  }

  Future<void> _addDailyTime() async {
    final l10n = AppLocalizations.of(context)!;
    if (_scheduleSlots.length >=
        MedicationEntryValidator.maximumScheduleSlots) {
      return _showError(l10n.medicationTooManyDailyTimes);
    }
    final initialTime = _scheduleSlots.isEmpty
        ? const TimeOfDay(hour: 8, minute: 0)
        : _scheduleSlots.last.time;
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (!mounted || picked == null) return;
    if (_hasDuplicateScheduleTime(picked)) {
      return _showError(l10n.medicationDuplicateDailyTime);
    }
    setState(() {
      _scheduleSlots.add(
        _ScheduleSlotDraft(
          id: const Uuid().v7(),
          time: picked,
          confirmed: true,
        ),
      );
    });
  }

  bool _hasDuplicateScheduleTime(
    TimeOfDay time, {
    _ScheduleSlotDraft? except,
  }) => _scheduleSlots.any(
    (slot) =>
        slot != except &&
        slot.confirmed &&
        slot.time.hour == time.hour &&
        slot.time.minute == time.minute,
  );

  void _removeScheduleSlot(_ScheduleSlotDraft slot) {
    if (_scheduleSlots.length <= 1) return;
    setState(() => _scheduleSlots.remove(slot));
  }

  List<MedicationScheduleSlot> _normalizedScheduleSlots() {
    final slots =
        [
          for (final slot in _scheduleSlots)
            MedicationScheduleSlot(
              id: slot.id,
              hour: slot.time.hour,
              minute: slot.time.minute,
            ),
        ]..sort(
          (first, second) =>
              first.minutesSinceMidnight.compareTo(second.minutesSinceMidnight),
        );
    return List<MedicationScheduleSlot>.unmodifiable(slots);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 20),
      initialDate: (isStart ? _startDate : _endDate) ?? now,
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  String _dateLabel(BuildContext context, DateTime value) =>
      MaterialLocalizations.of(context).formatShortDate(value);

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    if (!_isValidProductName(_name.text) || _ingredientDrafts.isEmpty) {
      return _showError(l10n.medicationNameAndIngredientRequired);
    }
    if (!_ingredientDrafts.every(_isCompleteIngredient)) {
      return _showError(l10n.ingredientDoseAndUnitRequired);
    }
    if (_scheduleSlots.isEmpty ||
        !_scheduleSlots.every((slot) => slot.confirmed) ||
        !_foodRequirementConfirmed) {
      return _showError(l10n.medicationScheduleAndFoodRequired);
    }
    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      return _showError(l10n.medicationEndBeforeStart);
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final scheduleSlots = _normalizedScheduleSlots();
      final medication = Medication(
        id: widget.initialMedication?.id ?? const Uuid().v7(),
        name: _name.text.trim(),
        ingredients: _ingredientDrafts.map(_ingredientFromDraft).toList(),
        scheduleHour: scheduleSlots.first.hour,
        scheduleMinute: scheduleSlots.first.minute,
        isSupplement: _supplement,
        createdAt: widget.initialMedication?.createdAt ?? DateTime.now(),
        dosageForm: _dosageForm.text.trim().isEmpty
            ? null
            : _dosageForm.text.trim(),
        prescriber: _prescriber.text.trim().isEmpty
            ? null
            : _prescriber.text.trim(),
        reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        archivedAt: _archivedAt,
        foodRequirement: _foodRequirement,
        scheduleSlots: scheduleSlots,
      );
      final assessments = await ref
          .read(carePilotControllerProvider.notifier)
          .previewMedicationSafety(medication);
      if (!mounted) return;
      final safetyConfirmed = await _confirmSafetyAssessments(assessments);
      if (!mounted || !safetyConfirmed) return;
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveMedication(medication);
      if (mounted) Navigator.pop(context);
    } on MedicationPlanHistoryLocked {
      if (mounted) _showError(l10n.medicationPlanHistoryLocked);
    } on Object catch (_) {
      if (mounted) _showError(l10n.medicationSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _isCompleteIngredient(_IngredientDraft ingredient) =>
      !ingredient.requiresUnresolvedConfirmation &&
      _isValidIngredientName(ingredient.name.text) &&
      _amountFromText(ingredient.amount.text) != null &&
      ingredient.unit != null &&
      _units.contains(ingredient.unit);

  double? _amountFromText(String value) {
    final amount = double.tryParse(value.trim().replaceAll(',', '.'));
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        amount > _maximumAmount) {
      return null;
    }
    return amount;
  }

  /// Deliberately omit catalog metadata. The controller's final validation
  /// pass resolves only a trusted local exact name and clears stale identity.
  MedicationIngredient _ingredientFromDraft(_IngredientDraft ingredient) =>
      MedicationIngredient(
        name: ingredient.name.text.trim(),
        amount: _amountFromText(ingredient.amount.text)!,
        unit: ingredient.unit!,
        requiresManualIdentityReview: ingredient.requiresManualIdentityReview,
      );

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirmSafetyAssessments(
    List<SafetyAssessment> assessments,
  ) async {
    if (assessments.isEmpty) return true;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.medicationSafetyCheckBeforeSaving),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.medicationSafetyCheckDetail),
                const SizedBox(height: 12),
                for (final assessment in assessments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          assessment.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(assessment.problem),
                        const SizedBox(height: 4),
                        Text(assessment.action),
                        const SizedBox(height: 4),
                        Text(
                          l10n.sourceLabel(assessment.source),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.backToMedicationEntry),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.saveLocallyAnyway),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

class _IngredientSearchResults extends StatelessWidget {
  const _IngredientSearchResults({
    required this.results,
    required this.onSelected,
    this.title,
    this.helperText,
    this.candidateKeyPrefix = 'medication-local-candidate',
  });

  final List<SubstanceSearchResult> results;
  final ValueChanged<SubstanceSearchResult> onSelected;
  final String? title;
  final String? helperText;
  final String candidateKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(top: 4),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                title!,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          if (helperText != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                helperText!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ListView.separated(
            shrinkWrap: true,
            primary: false,
            itemCount: results.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final result = results[index];
              final subtitle = result.isCarePilotCurated
                  ? l10n.localIngredientCandidateAlias(result.matchedAlias)
                  : result.isOfflineRxNormIdentity
                  ? l10n.rxNormLocalIdentityAlias(result.matchedAlias)
                  : l10n.identityOnlyCatalogCandidateAlias(result.matchedAlias);
              return ListTile(
                key: Key('$candidateKeyPrefix-$index'),
                leading: Icon(
                  result.isCarePilotCurated
                      ? Icons.storage_outlined
                      : Icons.warning_amber_rounded,
                ),
                title: Text(result.canonicalName),
                subtitle: Text(subtitle),
                trailing: const Icon(Icons.add),
                onTap: () => onSelected(result),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DocumentedIngredientSuggestions extends StatelessWidget {
  const _DocumentedIngredientSuggestions({
    required this.names,
    required this.onSelected,
  });

  final List<String> names;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              l10n.documentedIngredientSuggestions,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.documentedIngredientSuggestionsHelp,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            primary: false,
            itemCount: names.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final name = names[index];
              return ListTile(
                key: Key('medication-documented-ingredient-$index'),
                leading: const Icon(Icons.history_outlined),
                title: Text(name),
                subtitle: Text(l10n.documentedIngredientNameOnly),
                trailing: const Icon(Icons.add),
                onTap: () => onSelected(name),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ButtonProgressIndicator extends StatelessWidget {
  const _ButtonProgressIndicator();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 18,
    height: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

class _ExternalCatalogError extends StatelessWidget {
  const _ExternalCatalogError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

class _RxNormSearchResults extends StatelessWidget {
  const _RxNormSearchResults({
    required this.results,
    required this.onSelected,
    this.isApproximateFallback = false,
  });

  final List<RxNormIdentityCandidate> results;
  final ValueChanged<RxNormIdentityCandidate> onSelected;
  final bool isApproximateFallback;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              isApproximateFallback
                  ? l10n.rxNormApproximateSearchResults
                  : l10n.rxNormSearchResults,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.rxNormSourceAttribution,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            primary: false,
            itemCount: results.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final result = results[index];
              return ListTile(
                key: Key(
                  isApproximateFallback
                      ? 'medication-rxnorm-approximate-candidate-$index'
                      : 'medication-rxnorm-candidate-$index',
                ),
                leading: const Icon(Icons.public_outlined),
                title: Text(result.displayName),
                subtitle: Text(
                  isApproximateFallback
                      ? l10n.rxNormApproximateCandidateManualReview
                      : l10n.rxNormCandidateManualReview,
                ),
                trailing: const Icon(Icons.add),
                onTap: () => onSelected(result),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DsldSearchResults extends StatelessWidget {
  const _DsldSearchResults({required this.results, required this.onSelected});

  final List<DsldLabelSearchCandidate> results;
  final ValueChanged<DsldLabelSearchCandidate>? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              l10n.dsldSearchResults,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.dsldSourceAttribution,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            primary: false,
            itemCount: results.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final result = results[index];
              return ListTile(
                key: Key('medication-dsld-candidate-$index'),
                leading: const Icon(Icons.public_outlined),
                title: Text(result.productName),
                subtitle: Text(
                  result.brandName == null
                      ? l10n.dsldUsLabelCandidate
                      : l10n.dsldBrandCandidate(result.brandName!),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: onSelected == null ? null : () => onSelected!(result),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DsldLabelReviewDialog extends StatelessWidget {
  const _DsldLabelReviewDialog({required this.label});

  final DsldSupplementLabel label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final date = label.entryDate == null
        ? l10n.dsldEntryDateUnknown
        : l10n.dsldEntryDate(
            MaterialLocalizations.of(
              context,
            ).formatMediumDate(label.entryDate!.toLocal()),
          );
    final marketStatus = switch (label.marketStatus) {
      DsldMarketStatus.onMarket => l10n.dsldMarketOnMarket,
      DsldMarketStatus.offMarket => l10n.dsldMarketOffMarket,
      DsldMarketStatus.unknown => l10n.dsldMarketUnknown,
    };
    return AlertDialog(
      title: Text(l10n.dsldLabelReviewTitle),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label.productName,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (label.brandName != null) ...[
                const SizedBox(height: 4),
                Text(label.brandName!),
              ],
              const SizedBox(height: 8),
              Text(l10n.dsldMarketStatus(marketStatus)),
              Text(date),
              const SizedBox(height: 8),
              Text(
                l10n.dsldSourceAttribution,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.dsldLabelReferenceNotice,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (label.ingredients.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  key: const Key('medication-dsld-copy-label-facts'),
                  onPressed: () => Navigator.pop(
                    context,
                    const _DsldLabelReviewSelection.copyFacts(),
                  ),
                  icon: const Icon(Icons.content_copy_outlined),
                  label: Text(l10n.copyDsldLabelFacts),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.copyDsldLabelFactsHelp,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              if (label.ingredients.isEmpty)
                Text(l10n.noDsldDeclaredIngredients)
              else
                for (final ingredient in label.ingredients)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            ingredient.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ingredient.declaredPerServingAmounts.isEmpty
                                ? l10n.dsldNoDeclaredAmount
                                : l10n.dsldDeclaredAmountReference(
                                    ingredient.declaredPerServingAmounts
                                        .map(_formatDsldDeclaredAmount)
                                        .join(', '),
                                  ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: Key('medication-dsld-add-${ingredient.name}'),
                            onPressed: () => Navigator.pop(
                              context,
                              _DsldLabelReviewSelection.ingredient(
                                ingredient.name,
                              ),
                            ),
                            icon: const Icon(Icons.add_circle_outline),
                            label: Text(l10n.addDsldIngredientRawName),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }

  String _formatDsldDeclaredAmount(DsldDeclaredAmount amount) {
    final number = amount.amount == amount.amount.roundToDouble()
        ? amount.amount.toInt().toString()
        : amount.amount.toString();
    return '$number ${amount.unit}';
  }
}

class _DsldLabelLookupResult {
  const _DsldLabelLookupResult.completed(this.label) : cancelled = false;
  const _DsldLabelLookupResult.cancelled() : label = null, cancelled = true;

  final DsldSupplementLabel? label;
  final bool cancelled;
}

class _DsldLabelReviewSelection {
  const _DsldLabelReviewSelection.copyFacts()
    : copyFacts = true,
      ingredientName = null;

  const _DsldLabelReviewSelection.ingredient(this.ingredientName)
    : copyFacts = false;

  final bool copyFacts;
  final String? ingredientName;
}

class _IngredientDraftEditor extends StatelessWidget {
  const _IngredientDraftEditor({
    super.key,
    required this.ingredient,
    required this.units,
    required this.onChanged,
    required this.onNameChanged,
    required this.onConfirmUnresolved,
    required this.onResolveTrustedLocalIdentity,
    required this.onRemove,
  });

  final _IngredientDraft ingredient;
  final List<String> units;
  final VoidCallback onChanged;
  final ValueChanged<String> onNameChanged;
  final VoidCallback onConfirmUnresolved;
  final VoidCallback? onResolveTrustedLocalIdentity;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final unresolved =
        ingredient.localCandidate == null ||
        !ingredient.localCandidate!.isCarePilotCurated;
    final isOfflineRxNormIdentity =
        ingredient.localCandidate?.isOfflineRxNormIdentity ?? false;
    final compatibilityUnit = _compatibilityUnit;
    final availableUnits = compatibilityUnit == null
        ? units
        : [...units, compatibilityUnit];
    final selectedUnit = availableUnits.contains(ingredient.unit)
        ? ingredient.unit
        : null;
    final incomplete = !_isComplete;
    return Card(
      color: unresolved ? theme.colorScheme.errorContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _ResolutionBadge(
                    ingredient: ingredient,
                    unresolved: unresolved,
                  ),
                ),
                IconButton(
                  key: Key('medication-remove-ingredient-${ingredient.id}'),
                  tooltip: l10n.removeIngredient,
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: Key('medication-ingredient-name-${ingredient.id}'),
              controller: ingredient.name,
              maxLength: 120,
              onChanged: onNameChanged,
              decoration: InputDecoration(labelText: l10n.ingredientName),
            ),
            if (unresolved) ...[
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isOfflineRxNormIdentity
                          ? l10n.rxNormLocalIdentityWarning
                          : l10n.unresolvedIngredientSafetyWarning,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (ingredient.requiresUnresolvedConfirmation) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: Key(
                    'medication-confirm-edited-unresolved-${ingredient.id}',
                  ),
                  onPressed: onConfirmUnresolved,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(
                    isOfflineRxNormIdentity
                        ? l10n.confirmRxNormIdentityIngredient
                        : l10n.confirmEditedUnresolvedIngredient,
                  ),
                ),
              ],
              if (onResolveTrustedLocalIdentity != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: Key('medication-resolve-trusted-local-${ingredient.id}'),
                  onPressed: onResolveTrustedLocalIdentity,
                  icon: const Icon(Icons.verified_outlined),
                  label: Text(l10n.useTrustedLocalCatalogMatch),
                ),
              ],
            ] else ...[
              const SizedBox(height: 4),
              Text(
                l10n.localIngredientCandidateSafetyNotice,
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 210,
                  child: TextField(
                    key: Key('medication-ingredient-amount-${ingredient.id}'),
                    controller: ingredient.amount,
                    maxLength: 16,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    onChanged: (_) => onChanged(),
                    decoration: InputDecoration(
                      labelText: l10n.ingredientAmount,
                    ),
                  ),
                ),
                SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<String>(
                    key: Key('medication-ingredient-unit-${ingredient.id}'),
                    initialValue: selectedUnit,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.ingredientUnit),
                    hint: Text(l10n.selectIngredientUnit),
                    items: [
                      for (final unit in availableUnits)
                        DropdownMenuItem(
                          value: unit,
                          enabled: unit != compatibilityUnit,
                          child: unit == compatibilityUnit
                              ? Tooltip(
                                  message: unit,
                                  child: Text(
                                    unit,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : Text(unit),
                        ),
                    ],
                    onChanged: (value) {
                      // The legacy value exists only to render the current
                      // restored record. It is never accepted as a new unit.
                      if (value == null || !units.contains(value)) return;
                      ingredient.unit = value;
                      onChanged();
                    },
                  ),
                ),
              ],
            ),
            if (incomplete)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.ingredientDoseAndUnitRequired,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool get _isComplete {
    final amount = double.tryParse(
      ingredient.amount.text.trim().replaceAll(',', '.'),
    );
    return !ingredient.requiresUnresolvedConfirmation &&
        ingredient.name.text.trim().isNotEmpty &&
        amount != null &&
        amount.isFinite &&
        amount > 0 &&
        amount <= _AddMedicationDialogState._maximumAmount &&
        ingredient.unit != null &&
        units.contains(ingredient.unit);
  }

  /// An imported compatibility value is display-only: it lets someone inspect
  /// the recorded plan without turning a retired free-text unit into a choice
  /// for a new or subsequently edited ingredient.
  String? get _compatibilityUnit {
    final unit = ingredient.unit;
    if (!ingredient.preservesCompatibilityUnit ||
        unit == null ||
        unit != unit.trim() ||
        unit.isEmpty ||
        unit.length > MedicationEntryValidator.maximumUnitLength ||
        CatalogText.hasUnsafeText(unit) ||
        units.contains(unit)) {
      return null;
    }
    return unit;
  }
}

class _ResolutionBadge extends StatelessWidget {
  const _ResolutionBadge({required this.ingredient, required this.unresolved});

  final _IngredientDraft ingredient;
  final bool unresolved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (unresolved) {
      return Chip(
        avatar: const Icon(Icons.warning_amber_rounded),
        label: Text(
          ingredient.localCandidate?.isOfflineRxNormIdentity == true
              ? l10n.rxNormLocalIdentitySelected
              : l10n.unresolvedIngredient,
        ),
      );
    }
    return Chip(
      avatar: const Icon(Icons.storage_outlined),
      label: Text(
        l10n.localIngredientCandidateSelected(
          ingredient.localCandidate!.canonicalName,
        ),
      ),
    );
  }
}

class _ScheduleSlotDraft {
  _ScheduleSlotDraft({
    required this.id,
    required this.time,
    this.confirmed = false,
  });

  final String id;
  TimeOfDay time;
  bool confirmed;
}

class _IngredientDraft {
  _IngredientDraft({
    required this.id,
    required String name,
    this.preservesCompatibilityUnit = false,
    this.localCandidate,
    this.requiresUnresolvedConfirmation = false,
    this.requiresManualIdentityReview = false,
  }) : selectedRawName = name,
       name = TextEditingController(text: name);

  final String id;
  final String selectedRawName;
  final TextEditingController name;
  final TextEditingController amount = TextEditingController();
  final bool preservesCompatibilityUnit;
  SubstanceSearchResult? localCandidate;
  bool requiresUnresolvedConfirmation;
  bool requiresManualIdentityReview;
  String? unit;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}
