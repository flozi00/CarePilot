import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_search_models.dart';
import '../../../core/catalog/catalog_text.dart';
import '../../../core/catalog/external_catalog_http.dart';
import '../../../core/domain/medication_entry_validation.dart';
import '../../../core/domain/medication_preset_catalog.dart';
import '../../../core/domain/models.dart';
import '../../../core/notifications/reminder_service.dart';
import '../../../core/domain/substance_catalog.dart';
import '../../../l10n/app_localizations.dart';
import '../data/dsld_supplement_label_lookup.dart';
import '../data/rxnorm_identity_lookup.dart';
import '../domain/product_barcode.dart';
import 'product_barcode_scanner_screen.dart';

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

/// A bounded, names-only lookup of text already documented in local plans.
/// It never exposes a source plan or copies any clinical plan detail.
typedef PersonalMedicationNameSearch =
    Future<List<String>> Function(
      String query, {
      required PersonalMedicationSearchKind kind,
      int limit,
    });

/// Explicit, consent-gated U.S. RxNorm lookup. This callback must never be
/// used while someone types in a product or ingredient field.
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

/// Test seam for the local camera route. Production always opens the scanner.
typedef ProductBarcodeScan = Future<ProductBarcode?> Function();

/// Test seams for the consent-gated provider lookups after a local scan.
typedef RxNormBarcodeLookup =
    Future<List<RxNormProductBarcodeCandidate>> Function(
      ProductBarcode barcode,
    );
typedef DsldBarcodeLookup =
    Future<List<DsldSupplementLabel>> Function(ProductBarcode barcode);

/// Identifies the editable field a person explicitly chose to look up.
///
/// This stays separate from the provider identity so changing one field can
/// invalidate only its own transient candidates without cancelling a lookup
/// for the other field.
enum _ExternalCatalogQueryField { productName, ingredient }

class AddMedicationDialog extends ConsumerStatefulWidget {
  const AddMedicationDialog({
    super.key,
    this.initialMedication,
    this.draftFromMedication,
    this.initialSupplement = false,
    this.localSubstanceSearch,
    this.personalMedicationNameSearch,
    this.rxNormIdentitySearch,
    this.rxNormApproximateIdentitySearch,
    this.dsldSupplementLabelSearch,
    this.dsldSupplementLabelDetailLookup,
    this.setRxNormLookupEnabled,
    this.setDsldSupplementLookupEnabled,
    this.productBarcodeScan,
    this.rxNormBarcodeLookup,
    this.dsldBarcodeLookup,
  }) : assert(initialMedication == null || draftFromMedication == null),
       assert(initialMedication == null || !initialSupplement),
       assert(draftFromMedication == null || !initialSupplement);

  /// The existing plan to update. Its stable ID and creation timestamp are
  /// retained when the edited plan is saved.
  final Medication? initialMedication;

  /// A local, archived plan used only to prefill an editable new-plan draft.
  ///
  /// This is intentionally distinct from [initialMedication]: a draft gets a
  /// new ID and creation time, retains no lifecycle state or history, and is
  /// always saved with create intent. Identity metadata is never copied.
  final Medication? draftFromMedication;

  /// Opens a new plan as a supplement without starting a lookup or saving
  /// anything. The entry route fixes the type for this dialog; an existing plan
  /// or a documented-plan draft always keeps its own type.
  final bool initialSupplement;

  /// Test-only local-search seam.
  ///
  /// Production builds deliberately ignore this value and always call the
  /// controller's encrypted local catalog. Keeping the seam here makes the
  /// dialog deterministic to test without letting a UI caller replace the
  /// production lookup path.
  @visibleForTesting
  final LocalSubstanceSearch? localSubstanceSearch;

  /// Test-only seam for the names-only local history index. Production builds
  /// always resolve this through the controller's encrypted database path.
  @visibleForTesting
  final PersonalMedicationNameSearch? personalMedicationNameSearch;

  /// Test-only seams. Production builds deliberately ignore these values, so
  /// every external request stays behind the controller's consent boundary.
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

  @visibleForTesting
  final ProductBarcodeScan? productBarcodeScan;

  @visibleForTesting
  final RxNormBarcodeLookup? rxNormBarcodeLookup;

  @visibleForTesting
  final DsldBarcodeLookup? dsldBarcodeLookup;

  @override
  ConsumerState<AddMedicationDialog> createState() =>
      _AddMedicationDialogState();
}

class _AddMedicationDialogState extends ConsumerState<AddMedicationDialog> {
  static const _maximumIngredients = 20;
  static const _maximumIngredientSearchResults = 12;
  static const _maximumDocumentedIngredientSuggestions = 6;
  static const _maximumDocumentedSupplementProductSuggestions = 6;
  static const _maximumIngredientNameLength = 120;
  static const _maximumAmount = 1000000.0;
  static const _maximumRxNormSearchResults = 5;
  static const _maximumDsldSearchResults = 8;
  static const _maximumDsldIngredients = 50;
  static const _maximumDsldAmounts = 4;
  static const _maximumSupplyQuantity =
      MedicationSupplySnapshot.maximumQuantity;
  static const _localSearchDebounce = Duration(milliseconds: 200);
  static final _supplyQuantityPattern = RegExp(r'^[0-9]+$');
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
  final _supplyPackQuantity = TextEditingController();
  final _supplyCountedQuantity = TextEditingController();
  final _supplyUnitsPerTakenIntake = TextEditingController();
  final _supplyReorderAtQuantity = TextEditingController();
  final _ingredientDrafts = <_IngredientDraft>[];
  final _scheduleSlots = <_ScheduleSlotDraft>[];
  Timer? _productNameSearchDebounce;
  Timer? _ingredientSearchDebounce;
  late final LocalSubstanceSearch? _debugLocalSubstanceSearch;
  late final PersonalMedicationNameSearch? _debugPersonalMedicationNameSearch;
  late final RxNormIdentitySearch? _debugRxNormIdentitySearch;
  late final RxNormIdentitySearch? _debugRxNormApproximateIdentitySearch;
  late final DsldSupplementLabelSearch? _debugDsldSupplementLabelSearch;
  late final DsldSupplementLabelDetailLookup?
  _debugDsldSupplementLabelDetailLookup;
  late final ExternalCatalogConsentSetter? _debugSetRxNormLookupEnabled;
  late final ExternalCatalogConsentSetter? _debugSetDsldSupplementLookupEnabled;
  late final ProductBarcodeScan? _debugProductBarcodeScan;
  late final RxNormBarcodeLookup? _debugRxNormBarcodeLookup;
  late final DsldBarcodeLookup? _debugDsldBarcodeLookup;

  DateTime? _startDate;
  DateTime? _endDate;
  DateTime? _archivedAt;
  var _supplement = false;
  var _foodRequirement = MedicationFoodRequirement.unknown;
  var _foodRequirementConfirmed = false;
  var _saving = false;
  var _searchingProductName = false;
  var _searchingIngredients = false;
  var _productNameSearchCompleted = false;
  var _ingredientSearchCompleted = false;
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
  var _rxNormSearchCompleted = false;
  var _rxNormApproximateSearchFailed = false;
  var _rxNormApproximateSearchCompleted = false;
  var _rxNormApproximateFallbackAvailable = false;
  var _dsldSearchFailed = false;
  var _dsldSearchCompleted = false;
  var _dsldLabelFailed = false;
  var _barcodeLookupInFlight = false;
  var _barcodeLookupFailed = false;
  var _barcodeLookupCompleted = false;
  var _barcodeLookupGeneration = 0;
  ProductBarcode? _scannedBarcode;
  _ExternalCatalogQueryField? _rxNormSearchField;
  _ExternalCatalogQueryField? _rxNormApproximateSearchField;
  _ExternalCatalogQueryField? _dsldSearchField;
  var _nextIngredientId = 0;
  List<SubstanceSearchResult> _productNameSearchResults = const [];
  List<SubstanceSearchResult> _ingredientSearchResults = const [];
  List<String> _documentedIngredientSuggestions = const [];
  List<String> _documentedSupplementProductSuggestions = const [];
  List<RxNormIdentityCandidate> _rxNormSearchResults = const [];
  List<RxNormIdentityCandidate> _rxNormApproximateSearchResults = const [];
  List<DsldLabelSearchCandidate> _dsldSearchResults = const [];
  List<RxNormProductBarcodeCandidate> _rxNormBarcodeResults = const [];
  List<DsldSupplementLabel> _dsldBarcodeResults = const [];

  bool get _isEditing => widget.initialMedication != null;

  /// A malformed source fails closed to a normal empty draft. The screen only
  /// exposes this action for archived, persisted plans; this guard keeps a
  /// future caller from creating a duplicate active plan or an incomplete
  /// clone from a corrupt source.
  bool get _isDraftFromDocumentedPlan {
    final source = widget.draftFromMedication;
    if (source == null ||
        !source.isArchived ||
        !_isValidProductName(source.name) ||
        source.ingredients.isEmpty ||
        source.ingredients.length > _maximumIngredients ||
        !source.ingredients.every(_isValidReusableSourceIngredient)) {
      return false;
    }
    final dosageForm = source.dosageForm;
    if (dosageForm != null &&
        !_isSafeBoundedText(dosageForm, maximumLength: 80)) {
      return false;
    }
    final slots = source.dailyScheduleSlots;
    if (slots.isEmpty ||
        slots.length > MedicationEntryValidator.maximumScheduleSlots) {
      return false;
    }
    final scheduledMinutes = <int>{};
    return slots.every(
      (slot) =>
          slot.hour >= 0 &&
          slot.hour <= 23 &&
          slot.minute >= 0 &&
          slot.minute <= 59 &&
          scheduledMinutes.add(slot.hour * 60 + slot.minute),
    );
  }

  bool _isValidReusableSourceIngredient(MedicationIngredient ingredient) =>
      _isValidIngredientName(ingredient.name) &&
      (ingredient.isCompatibilityUnresolved ||
          const MedicationEntryValidator().usesCurrentIngredientSyntax(
            ingredient,
          ));

  @override
  void initState() {
    super.initState();
    _debugLocalSubstanceSearch = _debugOnlyCallback(
      widget.localSubstanceSearch,
    );
    _debugPersonalMedicationNameSearch = _debugOnlyCallback(
      widget.personalMedicationNameSearch,
    );
    _debugRxNormIdentitySearch = _debugOnlyCallback(
      widget.rxNormIdentitySearch,
    );
    _debugRxNormApproximateIdentitySearch = _debugOnlyCallback(
      widget.rxNormApproximateIdentitySearch,
    );
    _debugDsldSupplementLabelSearch = _debugOnlyCallback(
      widget.dsldSupplementLabelSearch,
    );
    _debugDsldSupplementLabelDetailLookup = _debugOnlyCallback(
      widget.dsldSupplementLabelDetailLookup,
    );
    _debugSetRxNormLookupEnabled = _debugOnlyCallback(
      widget.setRxNormLookupEnabled,
    );
    _debugSetDsldSupplementLookupEnabled = _debugOnlyCallback(
      widget.setDsldSupplementLookupEnabled,
    );
    _debugProductBarcodeScan = _debugOnlyCallback(widget.productBarcodeScan);
    _debugRxNormBarcodeLookup = _debugOnlyCallback(widget.rxNormBarcodeLookup);
    _debugDsldBarcodeLookup = _debugOnlyCallback(widget.dsldBarcodeLookup);
    final medication = widget.initialMedication;
    if (medication == null) {
      final source = widget.draftFromMedication;
      if (_isDraftFromDocumentedPlan) {
        _initializeDraftFromDocumentedPlan(source!);
        return;
      }
      _supplement = widget.initialSupplement;
      _scheduleSlots.add(
        _ScheduleSlotDraft(
          id: const Uuid().v7(),
          time: const TimeOfDay(hour: 8, minute: 0),
        ),
      );
      return;
    }

    _initializeExistingMedication(medication);
  }

  /// Keeps callback injection available to widget tests while release builds
  /// can only use controller-owned lookup and consent actions.
  static T? _debugOnlyCallback<T>(T? callback) {
    T? debugCallback;
    assert(() {
      debugCallback = callback;
      return true;
    }());
    return debugCallback;
  }

  void _initializeExistingMedication(Medication medication) {
    _name.text = medication.name;
    _dosageForm.text = medication.dosageForm ?? '';
    _prescriber.text = medication.prescriber ?? '';
    _reason.text = medication.reason ?? '';
    final supply = medication.supply;
    if (supply != null) {
      _supplyPackQuantity.text = supply.packQuantity.toString();
      _supplyCountedQuantity.text = supply.countedQuantity.toString();
      _supplyUnitsPerTakenIntake.text = supply.unitsPerDocumentedIntake
          .toString();
      _supplyReorderAtQuantity.text =
          supply.reorderAtQuantity?.toString() ?? '';
    }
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

  /// Copies only product details that can act as an editable starting point.
  ///
  /// A source is fully validated before this method runs. Its dates, archive
  /// state, reminders, observations, intakes, reasons, prescriber, catalog
  /// metadata, and identity trust deliberately do not transfer. The displayed
  /// times are only unconfirmed local hints, each with a new slot ID, and every
  /// copied ingredient remains manually reviewed and safety-unresolved until a
  /// person explicitly chooses a current trusted local match.
  void _initializeDraftFromDocumentedPlan(Medication source) {
    _name.text = source.name;
    _dosageForm.text = source.dosageForm ?? '';
    _supplement = source.isSupplement;

    for (final ingredient in source.ingredients) {
      final draft = _IngredientDraft(
        id: '${_nextIngredientId++}',
        name: ingredient.name,
        requiresUnresolvedConfirmation: true,
        requiresManualIdentityReview: true,
        requiresDocumentedPlanIdentityConfirmation: true,
      );
      if (ingredient.isCompatibilityUnresolved) {
        // Historic compatibility syntax is display-only on its source plan.
        // Reusing it would turn an old record into a new, unreviewed entry.
        _ingredientDrafts.add(draft);
        continue;
      }
      if (ingredient.amount.isFinite &&
          ingredient.amount > 0 &&
          ingredient.amount <= _maximumAmount) {
        draft.amount.text = ingredient.amount.toString();
      }
      if (_units.contains(ingredient.unit)) {
        draft.unit = ingredient.unit;
      }
      _ingredientDrafts.add(draft);
    }

    for (final slot in source.dailyScheduleSlots) {
      _scheduleSlots.add(
        _ScheduleSlotDraft(
          id: const Uuid().v7(),
          time: TimeOfDay(hour: slot.hour, minute: slot.minute),
        ),
      );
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
    _supplyPackQuantity.dispose();
    _supplyCountedQuantity.dispose();
    _supplyUnitsPerTakenIntake.dispose();
    _supplyReorderAtQuantity.dispose();
    for (final ingredient in _ingredientDrafts) {
      ingredient.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final compactLayout = MediaQuery.sizeOf(context).width < 400;
    final documentedIngredientSuggestions =
        _visibleDocumentedIngredientSuggestions;
    final documentedSupplementProductSuggestions =
        _visibleDocumentedSupplementProductSuggestions;
    final quickAddPresets = _showQuickAdd
        ? MedicationPresetCatalog.presets
              .where((preset) => preset.isSupplement == _supplement)
              .toList(growable: false)
        : const <MedicationPresetDefinition>[];
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: compactLayout ? 12 : 40,
          vertical: 24,
        ),
        contentPadding: compactLayout
            ? const EdgeInsets.fromLTRB(16, 20, 16, 0)
            : null,
        actionsPadding: compactLayout
            ? const EdgeInsets.fromLTRB(16, 0, 16, 12)
            : null,
        title: Text(
          _isEditing
              ? l10n.editMedicationPlan
              : _isDraftFromDocumentedPlan
              ? l10n.newPlanFromDocumentedPlan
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
                  if (_isDraftFromDocumentedPlan) ...[
                    Card(
                      key: const Key('medication-reuse-notice'),
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(l10n.newPlanFromDocumentedPlanNotice),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (quickAddPresets.isNotEmpty) ...[
                    Text(
                      l10n.medicationQuickAdd,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preset in quickAddPresets)
                          ActionChip(
                            key: Key('medication-preset-${preset.id}'),
                            onPressed: () => _applyPreset(preset),
                            avatar: const Icon(
                              Icons.playlist_add_outlined,
                              size: 18,
                            ),
                            label: Text(preset.label),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.medicationQuickAddHelp,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    key: const Key('medication-product-name'),
                    controller: _name,
                    maxLength: 160,
                    onChanged: _onProductNameChanged,
                    decoration: InputDecoration(
                      labelText: l10n.productTradeName,
                      counterText: '',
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
                  OutlinedButton.icon(
                    key: const Key('medication-product-barcode-scan'),
                    onPressed: _barcodeLookupInFlight
                        ? null
                        : _scanProductBarcode,
                    icon: _barcodeLookupInFlight
                        ? const _ButtonProgressIndicator()
                        : const Icon(Icons.qr_code_scanner_outlined),
                    label: Text(
                      _supplement
                          ? l10n.scanSupplementBarcode
                          : l10n.scanMedicationBarcode,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      l10n.productBarcodeLookupHelp,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (_barcodeLookupInFlight)
                    _LookupGuidance(text: l10n.productBarcodeSearching),
                  if (_barcodeLookupFailed)
                    _ExternalCatalogError(
                      text: l10n.productBarcodeLookupUnavailable,
                    ),
                  if (_barcodeLookupCompleted &&
                      _scannedBarcode != null &&
                      _rxNormBarcodeResults.isEmpty &&
                      _dsldBarcodeResults.isEmpty)
                    _LookupGuidance(
                      text: _supplement
                          ? l10n.supplementBarcodeNoResults(
                              _scannedBarcode!.displayValue,
                            )
                          : l10n.medicationBarcodeNoResults(
                              _scannedBarcode!.displayValue,
                            ),
                    ),
                  if (_rxNormBarcodeResults.isNotEmpty)
                    _MedicationBarcodeResults(
                      results: _rxNormBarcodeResults,
                      onSelected: _applyMedicationBarcodeCandidate,
                    ),
                  if (_dsldBarcodeResults.isNotEmpty)
                    _SupplementBarcodeResults(
                      results: _dsldBarcodeResults,
                      onSelected: _reviewScannedSupplementLabel,
                    ),
                  if (documentedSupplementProductSuggestions.isNotEmpty)
                    _DocumentedSupplementProductSuggestions(
                      names: documentedSupplementProductSuggestions,
                      onSelected: _selectDocumentedSupplementProductName,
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
                  if (_productNameSearchCompleted &&
                      _productNameSearchResults.isEmpty &&
                      !_productNameSearchFailed)
                    _LookupGuidance(text: l10n.productNameLocalNoMatches),
                  if (_productNameSearchResults.isNotEmpty)
                    _IngredientSearchResults(
                      results: _productNameSearchResults,
                      onSelected: _addProductNameLocalCandidate,
                      title: l10n.productNameLocalIngredientMatches,
                      helperText: l10n.productNameLocalIngredientMatchesHelp,
                      candidateKeyPrefix: 'medication-product-local-candidate',
                    ),
                  if (_canSearchExternalCatalogFor(
                    _ExternalCatalogQueryField.productName,
                  )) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.productNameOnlineLookup,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      key: Key(
                        _supplement
                            ? 'medication-product-dsld-search'
                            : 'medication-product-rxnorm-search',
                      ),
                      onPressed: _supplement
                          ? (_dsldSearchRequestInFlight || _searchingDsld
                                ? null
                                : () => _searchDsldExplicitly(
                                    field:
                                        _ExternalCatalogQueryField.productName,
                                  ))
                          : (_isRxNormSearchBusy
                                ? null
                                : () => _searchRxNormExplicitly(
                                    field:
                                        _ExternalCatalogQueryField.productName,
                                  )),
                      icon: _supplement
                          ? (_dsldSearchRequestInFlight || _searchingDsld
                                ? const _ButtonProgressIndicator()
                                : const Icon(Icons.inventory_2_outlined))
                          : (_isRxNormSearchBusy
                                ? const _ButtonProgressIndicator()
                                : const Icon(Icons.travel_explore_outlined)),
                      label: Text(
                        _supplement
                            ? l10n.searchDsldProductOnline
                            : l10n.searchRxNormProductOnline,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _supplement
                            ? l10n.dsldProductOnlineSearchHelper
                            : l10n.rxNormProductOnlineSearchHelper,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ] else if (_hasProductNameThatCannotSearchOnline)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.productNameOnlineSearchRequirements,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (_rxNormSearchField ==
                          _ExternalCatalogQueryField.productName &&
                      _rxNormSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_rxNormSearchField ==
                          _ExternalCatalogQueryField.productName &&
                      _rxNormSearchResults.isNotEmpty)
                    _RxNormSearchResults(
                      results: _rxNormSearchResults,
                      onSelected: _addProductNameRxNormCandidate,
                      title: l10n.rxNormProductSearchResults,
                      candidateKeyPrefix: 'medication-product-rxnorm-candidate',
                      candidateManualReviewText:
                          l10n.rxNormProductCandidateManualReview,
                    ),
                  if (_hasCompletedRxNormSearchWithNoResultsFor(
                    _ExternalCatalogQueryField.productName,
                  ))
                    _LookupGuidance(text: l10n.rxNormNoResults),
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.productName &&
                      _dsldSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.productName &&
                      _fetchingDsldLabel)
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
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.productName &&
                      _dsldLabelFailed)
                    _ExternalCatalogError(text: l10n.dsldLabelUnavailable),
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.productName &&
                      _dsldSearchResults.isNotEmpty)
                    _DsldSearchResults(
                      results: _dsldSearchResults,
                      onSelected:
                          _confirmingDsldLabel || _dsldLabelRequestInFlight
                          ? null
                          : _confirmAndFetchDsldLabel,
                      title: l10n.dsldProductSearchResults,
                      helperText: l10n.dsldProductSearchResultsHelper,
                      candidateKeyPrefix: 'medication-product-dsld-candidate',
                    ),
                  if (_hasCompletedDsldSearchWithNoResultsFor(
                    _ExternalCatalogQueryField.productName,
                  ))
                    _LookupGuidance(text: l10n.dsldNoResults),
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
                      counterText: '',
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
                  if (_ingredientSearchCompleted &&
                      _ingredientSearchResults.isEmpty &&
                      !_ingredientSearchFailed)
                    _LookupGuidance(text: l10n.localIngredientNoMatches),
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
                  ] else if (_hasIngredientThatCannotSearchOnline)
                    _LookupGuidance(
                      text: l10n.ingredientOnlineSearchRequirements,
                    ),
                  if (_rxNormSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _rxNormSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_rxNormSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _rxNormSearchResults.isNotEmpty)
                    _RxNormSearchResults(
                      results: _rxNormSearchResults,
                      onSelected: _addRxNormCandidate,
                    ),
                  if (_hasCompletedRxNormSearchWithNoResultsFor(
                    _ExternalCatalogQueryField.ingredient,
                  ))
                    _LookupGuidance(text: l10n.rxNormNoResults),
                  if (_rxNormApproximateSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _rxNormApproximateSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_rxNormApproximateSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _rxNormApproximateSearchResults.isNotEmpty)
                    _RxNormSearchResults(
                      results: _rxNormApproximateSearchResults,
                      onSelected: _addRxNormCandidate,
                      isApproximateFallback: true,
                    ),
                  if (_hasCompletedApproximateRxNormSearchWithNoResults)
                    _LookupGuidance(text: l10n.rxNormNoApproximateResults),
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
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _dsldSearchFailed)
                    _ExternalCatalogError(
                      text: l10n.externalCatalogSearchUnavailable,
                    ),
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _fetchingDsldLabel)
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
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _dsldLabelFailed)
                    _ExternalCatalogError(text: l10n.dsldLabelUnavailable),
                  if (_dsldSearchField ==
                          _ExternalCatalogQueryField.ingredient &&
                      _dsldSearchResults.isNotEmpty)
                    _DsldSearchResults(
                      results: _dsldSearchResults,
                      onSelected:
                          _confirmingDsldLabel || _dsldLabelRequestInFlight
                          ? null
                          : _confirmAndFetchDsldLabel,
                    ),
                  if (_hasCompletedDsldSearchWithNoResultsFor(
                    _ExternalCatalogQueryField.ingredient,
                  ))
                    _LookupGuidance(text: l10n.dsldNoResults),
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
                  const SizedBox(height: 4),
                  ExpansionTile(
                    key: const Key('medication-details'),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 4),
                    title: Text(l10n.medicationDetailsOptional),
                    children: _buildOptionalPlanDetails(l10n),
                  ),
                  ExpansionTile(
                    key: const Key('medication-supply-details'),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 4),
                    title: Text(l10n.medicationSupplyTracking),
                    children: _buildSupplyDetails(l10n),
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

  bool get _showQuickAdd =>
      !_isEditing &&
      !_isDraftFromDocumentedPlan &&
      _name.text.trim().isEmpty &&
      _ingredientDrafts.isEmpty &&
      _dosageForm.text.trim().isEmpty;

  List<Widget> _buildOptionalPlanDetails(AppLocalizations l10n) => [
    TextField(
      key: const Key('medication-dosage-form'),
      controller: _dosageForm,
      maxLength: 80,
      decoration: InputDecoration(
        labelText: l10n.dosageFormOptional,
        hintText: l10n.dosageFormHint,
        counterText: '',
      ),
    ),
    TextField(
      key: const Key('medication-prescriber'),
      controller: _prescriber,
      maxLength: 160,
      decoration: InputDecoration(
        labelText: l10n.prescriberOptional,
        counterText: '',
      ),
    ),
    TextField(
      key: const Key('medication-reason'),
      controller: _reason,
      maxLength: 300,
      decoration: InputDecoration(
        labelText: l10n.medicationReasonOptional,
        counterText: '',
      ),
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () => _pickDate(isStart: true),
          icon: const Icon(Icons.play_arrow_outlined),
          label: Text(
            _startDate == null
                ? l10n.medicationStartOptional
                : l10n.medicationStartAt(_dateLabel(context, _startDate!)),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _pickDate(isStart: false),
          icon: const Icon(Icons.stop_outlined),
          label: Text(
            _endDate == null
                ? l10n.medicationEndOptional
                : l10n.medicationEndAt(_dateLabel(context, _endDate!)),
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
  ];

  List<Widget> _buildSupplyDetails(AppLocalizations l10n) => [
    Text(
      l10n.medicationSupplyTrackingHelp,
      style: Theme.of(context).textTheme.bodySmall,
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _supplyField(
          key: const Key('medication-supply-pack-quantity'),
          controller: _supplyPackQuantity,
          label: l10n.medicationSupplyPackQuantity,
        ),
        _supplyField(
          key: const Key('medication-supply-counted-quantity'),
          controller: _supplyCountedQuantity,
          label: l10n.medicationSupplyCountedQuantity,
        ),
        _supplyField(
          key: const Key('medication-supply-units-per-taken'),
          controller: _supplyUnitsPerTakenIntake,
          label: l10n.medicationSupplyUnitsPerTakenIntake,
        ),
        _supplyField(
          key: const Key('medication-supply-reorder-threshold'),
          controller: _supplyReorderAtQuantity,
          label: l10n.medicationSupplyReorderThresholdOptional,
        ),
      ],
    ),
    if (_hasAnySupplyInput && !_isSupplyDraftValid)
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          l10n.medicationSupplyInvalid,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
  ];

  Widget _supplyField({
    required Key key,
    required TextEditingController controller,
    required String label,
  }) => SizedBox(
    width: 250,
    child: TextField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: 7,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label, counterText: ''),
    ),
  );

  bool get _shouldExplainMinimumSearchLength {
    final query = _ingredientSearch.text.trim();
    return query.isNotEmpty && query.runes.length < 2;
  }

  bool get _canOfferUnresolvedIngredient =>
      _isValidIngredientName(_ingredientSearch.text);

  bool get _canSearchExternalCatalog =>
      _canSearchExternalCatalogFor(_ExternalCatalogQueryField.ingredient);

  bool get _hasProductNameThatCannotSearchOnline {
    final productName = _name.text.trim();
    return _isValidProductName(productName) &&
        !_canSearchExternalCatalogFor(_ExternalCatalogQueryField.productName);
  }

  bool get _hasIngredientThatCannotSearchOnline {
    final ingredient = _ingredientSearch.text.trim();
    return _isValidIngredientName(ingredient) && !_canSearchExternalCatalog;
  }

  bool _canSearchExternalCatalogFor(_ExternalCatalogQueryField field) =>
      _externalCatalogQueryFor(field) != null;

  /// Reuses the request boundary's validation before enabling an online
  /// action. Product names may be longer than the external API allows, so we
  /// leave the local text untouched and simply do not send an unsafe query.
  String? _externalCatalogQueryFor(_ExternalCatalogQueryField field) {
    final value = switch (field) {
      _ExternalCatalogQueryField.productName => _name.text,
      _ExternalCatalogQueryField.ingredient => _ingredientSearch.text,
    };
    try {
      return ExternalCatalogText.requiredSearchQuery(value);
    } on FormatException {
      return null;
    }
  }

  /// RxNorm permits one active lookup at a time per provider. Keeping the
  /// exact and close-name actions mutually exclusive avoids a second tap
  /// turning into a provider-level in-progress error.
  bool get _isRxNormSearchBusy =>
      _rxNormRequestInFlight ||
      _rxNormApproximateRequestInFlight ||
      _searchingRxNorm ||
      _searchingRxNormApproximate;

  bool _hasCompletedRxNormSearchWithNoResultsFor(
    _ExternalCatalogQueryField field,
  ) =>
      _rxNormSearchField == field &&
      _rxNormSearchCompleted &&
      !_rxNormSearchFailed &&
      !_rxNormRequestInFlight &&
      _rxNormSearchResults.isEmpty;

  bool get _hasCompletedApproximateRxNormSearchWithNoResults =>
      _rxNormApproximateSearchField == _ExternalCatalogQueryField.ingredient &&
      _rxNormApproximateSearchCompleted &&
      !_rxNormApproximateSearchFailed &&
      !_rxNormApproximateRequestInFlight &&
      _rxNormApproximateSearchResults.isEmpty;

  bool _hasCompletedDsldSearchWithNoResultsFor(
    _ExternalCatalogQueryField field,
  ) =>
      _dsldSearchField == field &&
      _dsldSearchCompleted &&
      !_dsldSearchFailed &&
      !_dsldSearchRequestInFlight &&
      _dsldSearchResults.isEmpty;

  bool get _canSave =>
      !_saving &&
      _isValidProductName(_name.text) &&
      _ingredientDrafts.isNotEmpty &&
      _ingredientDrafts.every(_isCompleteIngredient) &&
      _scheduleSlots.isNotEmpty &&
      _scheduleSlots.every((slot) => slot.confirmed) &&
      _foodRequirementConfirmed &&
      _isSupplyDraftValid &&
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
    _clearExternalCatalogSearchStates(
      onlyFor: _ExternalCatalogQueryField.productName,
    );
    if (query.runes.length < 2 || !_isValidProductName(query)) {
      setState(() {
        _searchingProductName = false;
        _productNameSearchCompleted = false;
        _productNameSearchFailed = false;
        _productNameSearchResults = const [];
        _documentedSupplementProductSuggestions = const [];
      });
      return;
    }
    setState(() {
      _searchingProductName = true;
      _productNameSearchCompleted = false;
      _productNameSearchFailed = false;
      _productNameSearchResults = const [];
      _documentedSupplementProductSuggestions = const [];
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
    _productNameSearchCompleted = false;
    _productNameSearchFailed = false;
    _productNameSearchResults = const [];
    _documentedSupplementProductSuggestions = const [];
  }

  void _onIngredientSearchChanged(String value) {
    final generation = ++_searchGeneration;
    final query = value.trim();
    _ingredientSearchDebounce?.cancel();
    _ingredientSearchDebounce = null;
    _clearExternalCatalogSearchStates(
      onlyFor: _ExternalCatalogQueryField.ingredient,
    );
    if (query.runes.length < 2 || !_isValidIngredientName(query)) {
      setState(() {
        _searchingIngredients = false;
        _ingredientSearchCompleted = false;
        _ingredientSearchFailed = false;
        _ingredientSearchResults = const [];
        _documentedIngredientSuggestions = const [];
      });
      return;
    }
    setState(() {
      _searchingIngredients = true;
      _ingredientSearchCompleted = false;
      _ingredientSearchFailed = false;
      _ingredientSearchResults = const [];
      _documentedIngredientSuggestions = const [];
    });
    _ingredientSearchDebounce = Timer(_localSearchDebounce, () {
      _ingredientSearchDebounce = null;
      if (!mounted || generation != _searchGeneration) return;
      unawaited(_searchLocalIngredients(query, generation));
    });
  }

  void _clearExternalCatalogSearchStates({
    _ExternalCatalogQueryField? onlyFor,
  }) {
    _clearRxNormSearchState(onlyFor: onlyFor);
    _clearDsldSearchState(onlyFor: onlyFor);
  }

  void _clearRxNormSearchState({_ExternalCatalogQueryField? onlyFor}) {
    if (onlyFor != null &&
        _rxNormSearchField != onlyFor &&
        _rxNormApproximateSearchField != onlyFor) {
      return;
    }
    _rxNormSearchGeneration++;
    _rxNormApproximateSearchGeneration++;
    _searchingRxNorm = false;
    _searchingRxNormApproximate = false;
    _rxNormSearchCompleted = false;
    _rxNormApproximateSearchCompleted = false;
    _rxNormSearchFailed = false;
    _rxNormApproximateSearchFailed = false;
    _rxNormApproximateFallbackAvailable = false;
    _rxNormSearchResults = const [];
    _rxNormApproximateSearchResults = const [];
    _rxNormSearchField = null;
    _rxNormApproximateSearchField = null;
  }

  void _clearDsldSearchState({_ExternalCatalogQueryField? onlyFor}) {
    if (onlyFor != null && _dsldSearchField != onlyFor) return;
    _dsldSearchGeneration++;
    _dsldDetailGeneration++;
    _searchingDsld = false;
    _fetchingDsldLabel = false;
    _dsldSearchCompleted = false;
    _dsldSearchFailed = false;
    _dsldLabelFailed = false;
    _dsldSearchResults = const [];
    _dsldSearchField = null;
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
      List<String> documentedNames;
      try {
        documentedNames = await _searchPersonalMedicationNames(
          query,
          kind: PersonalMedicationSearchKind.ingredient,
        );
      } on Object {
        // The indexed history is a convenience only. A damaged or temporarily
        // unavailable personal-name index must not hide valid local catalog
        // identity suggestions.
        documentedNames = const [];
      }
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _searchingIngredients = false;
        _ingredientSearchCompleted = true;
        _ingredientSearchResults = safeResults;
        _documentedIngredientSuggestions = documentedNames;
      });
    } on Object {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _searchingIngredients = false;
        _ingredientSearchCompleted = false;
        _ingredientSearchFailed = true;
        _ingredientSearchResults = const [];
        _documentedIngredientSuggestions = const [];
      });
    }
  }

  Future<void> _searchLocalProductName(String query, int generation) async {
    try {
      final isSupplementProductSearch = _supplement;
      final safeResults = await _searchLocalCandidates(
        query,
        isCurrent: () => mounted && generation == _productNameSearchGeneration,
      );
      if (safeResults == null ||
          !mounted ||
          generation != _productNameSearchGeneration) {
        return;
      }
      List<String> documentedNames = const [];
      if (isSupplementProductSearch) {
        try {
          documentedNames = await _searchPersonalMedicationNames(
            query,
            kind: PersonalMedicationSearchKind.supplementProduct,
          );
        } on Object {
          // Keep the separate on-device identity search usable if this
          // optional names-only history index cannot be read.
        }
      }
      if (!mounted ||
          generation != _productNameSearchGeneration ||
          isSupplementProductSearch != _supplement) {
        return;
      }
      setState(() {
        _searchingProductName = false;
        _productNameSearchCompleted = true;
        _productNameSearchResults = safeResults;
        _documentedSupplementProductSuggestions = documentedNames;
      });
    } on Object {
      if (!mounted || generation != _productNameSearchGeneration) return;
      setState(() {
        _searchingProductName = false;
        _productNameSearchCompleted = false;
        _productNameSearchFailed = true;
        _productNameSearchResults = const [];
        _documentedSupplementProductSuggestions = const [];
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
    var safeResults = _safeSearchResults(await _runLocalSubstanceSearch(query));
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
    final search = _debugLocalSubstanceSearch;
    return search != null
        ? search(query, limit: _maximumIngredientSearchResults)
        : ref
              .read(carePilotControllerProvider.notifier)
              .searchSubstances(query, limit: _maximumIngredientSearchResults);
  }

  Future<List<String>> _searchPersonalMedicationNames(
    String query, {
    required PersonalMedicationSearchKind kind,
  }) async {
    final limit = kind == PersonalMedicationSearchKind.ingredient
        ? _maximumDocumentedIngredientSuggestions
        : _maximumDocumentedSupplementProductSuggestions;
    final search = _debugPersonalMedicationNameSearch;
    final values = search != null
        ? await search(query, kind: kind, limit: limit)
        : await ref
              .read(carePilotControllerProvider.notifier)
              .searchPersonalMedicationNames(query, kind: kind, limit: limit);
    return _safePersonalMedicationNameSuggestions(values, kind: kind);
  }

  List<String> _safePersonalMedicationNameSuggestions(
    List<String> values, {
    required PersonalMedicationSearchKind kind,
  }) {
    final maximumLength = kind == PersonalMedicationSearchKind.ingredient
        ? _maximumIngredientNameLength
        : MedicationEntryValidator.maximumNameLength;
    final limit = kind == PersonalMedicationSearchKind.ingredient
        ? _maximumDocumentedIngredientSuggestions
        : _maximumDocumentedSupplementProductSuggestions;
    final seen = <String>{};
    final safe = <String>[];
    for (final value in values) {
      final name = value.trim();
      if (name.isEmpty ||
          name.length > maximumLength ||
          CatalogText.hasUnsafeText(name) ||
          (kind == PersonalMedicationSearchKind.ingredient
              ? !_isValidIngredientName(name)
              : !_isValidProductName(name))) {
        continue;
      }
      final normalized = CatalogText.normalizeSearchTerm(
        name,
        maximumInput: maximumLength,
      );
      if (normalized.isEmpty || !seen.add(normalized)) continue;
      safe.add(name);
      if (safe.length == limit) break;
    }
    return List<String>.unmodifiable(safe);
  }

  List<String> get _visibleDocumentedIngredientSuggestions {
    final selectedNames = {
      for (final ingredient in _ingredientDrafts)
        _ingredientNameKey(ingredient.name.text),
    };
    return _documentedIngredientSuggestions
        .where((name) => !selectedNames.contains(_ingredientNameKey(name)))
        .toList(growable: false);
  }

  List<String> get _visibleDocumentedSupplementProductSuggestions {
    final typedName = _productNameKey(_name.text);
    if (typedName.isEmpty) return _documentedSupplementProductSuggestions;
    return _documentedSupplementProductSuggestions
        .where((name) => _productNameKey(name) != typedName)
        .toList(growable: false);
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

  Future<void> _scanProductBarcode() async {
    if (_barcodeLookupInFlight) return;
    final barcode = await _openProductBarcodeScanner();
    if (!mounted || barcode == null) return;

    final generation = ++_barcodeLookupGeneration;
    setState(() {
      _barcodeLookupInFlight = true;
      _barcodeLookupFailed = false;
      _barcodeLookupCompleted = false;
      _scannedBarcode = barcode;
      _rxNormBarcodeResults = const [];
      _dsldBarcodeResults = const [];
    });
    try {
      if (_supplement) {
        final labels = await _fetchDsldBarcodeWithConsent(barcode, generation);
        if (!mounted || generation != _barcodeLookupGeneration) return;
        if (labels == null) return;
        final seen = <String>{};
        final safe = <DsldSupplementLabel>[];
        for (final label in labels) {
          if (!_isSafeDsldLabel(label) ||
              label.barcode != barcode.displayValue ||
              !_isValidProductName(label.productName) ||
              !seen.add(label.labelId)) {
            continue;
          }
          safe.add(label);
          if (safe.length >= _maximumDsldSearchResults) break;
        }
        setState(() {
          _barcodeLookupCompleted = true;
          _dsldBarcodeResults = List.unmodifiable(safe);
        });
      } else {
        final candidates = await _fetchRxNormBarcodeWithConsent(
          barcode,
          generation,
        );
        if (!mounted || generation != _barcodeLookupGeneration) return;
        if (candidates == null) return;
        final seen = <String>{};
        final safe = <RxNormProductBarcodeCandidate>[];
        for (final candidate in candidates) {
          if (!_isSafeRxNormBarcodeCandidate(candidate) ||
              !seen.add(candidate.rxcui)) {
            continue;
          }
          safe.add(candidate);
          if (safe.length >= _maximumRxNormSearchResults) break;
        }
        setState(() {
          _barcodeLookupCompleted = true;
          _rxNormBarcodeResults = List.unmodifiable(safe);
        });
      }
    } on Object {
      if (!mounted || generation != _barcodeLookupGeneration) return;
      setState(() => _barcodeLookupFailed = true);
    } finally {
      if (mounted && generation == _barcodeLookupGeneration) {
        setState(() => _barcodeLookupInFlight = false);
      }
    }
  }

  Future<ProductBarcode?> _openProductBarcodeScanner() {
    final scan = _debugProductBarcodeScan;
    if (scan != null) return scan();
    return Navigator.of(context).push<ProductBarcode>(
      MaterialPageRoute(
        builder: (_) => ProductBarcodeScannerScreen(isSupplement: _supplement),
      ),
    );
  }

  Future<List<RxNormProductBarcodeCandidate>?> _fetchRxNormBarcodeWithConsent(
    ProductBarcode barcode,
    int generation,
  ) async {
    try {
      return await _runRxNormBarcodeLookup(barcode);
    } on ExternalCatalogConsentRequired {
      if (!mounted || generation != _barcodeLookupGeneration) return null;
      final consented = await _confirmRxNormBarcodeConsent();
      if (!mounted || generation != _barcodeLookupGeneration || !consented) {
        return null;
      }
      return _runRxNormBarcodeLookup(barcode);
    }
  }

  Future<List<RxNormProductBarcodeCandidate>> _runRxNormBarcodeLookup(
    ProductBarcode barcode,
  ) {
    final lookup = _debugRxNormBarcodeLookup;
    return lookup != null
        ? lookup(barcode)
        : ref
              .read(carePilotControllerProvider.notifier)
              .lookupRxNormMedicationBarcode(barcode);
  }

  Future<List<DsldSupplementLabel>?> _fetchDsldBarcodeWithConsent(
    ProductBarcode barcode,
    int generation,
  ) async {
    try {
      return await _runDsldBarcodeLookup(barcode);
    } on ExternalCatalogConsentRequired {
      if (!mounted || generation != _barcodeLookupGeneration) return null;
      final consented = await _confirmDsldBarcodeConsent();
      if (!mounted || generation != _barcodeLookupGeneration || !consented) {
        return null;
      }
      return _runDsldBarcodeLookup(barcode);
    }
  }

  Future<List<DsldSupplementLabel>> _runDsldBarcodeLookup(
    ProductBarcode barcode,
  ) {
    final lookup = _debugDsldBarcodeLookup;
    return lookup != null
        ? lookup(barcode)
        : ref
              .read(carePilotControllerProvider.notifier)
              .lookupDsldSupplementBarcode(barcode);
  }

  Future<bool> _confirmRxNormBarcodeConsent() => _confirmExternalCatalogConsent(
    title: AppLocalizations.of(context)!.rxNormBarcodeConsentTitle,
    detail: AppLocalizations.of(context)!.rxNormBarcodeConsentDetail,
    approveLabel: AppLocalizations.of(context)!.enableRxNormBarcodeLookup,
    enable: () {
      final setEnabled = _debugSetRxNormLookupEnabled;
      return setEnabled != null
          ? setEnabled(true)
          : ref
                .read(carePilotControllerProvider.notifier)
                .setRxNormLookupEnabled(true);
    },
  );

  Future<bool> _confirmDsldBarcodeConsent() => _confirmExternalCatalogConsent(
    title: AppLocalizations.of(context)!.dsldBarcodeConsentTitle,
    detail: AppLocalizations.of(context)!.dsldBarcodeConsentDetail,
    approveLabel: AppLocalizations.of(context)!.enableDsldBarcodeLookup,
    enable: () {
      final setEnabled = _debugSetDsldSupplementLookupEnabled;
      return setEnabled != null
          ? setEnabled(true)
          : ref
                .read(carePilotControllerProvider.notifier)
                .setDsldSupplementLookupEnabled(true);
    },
  );

  bool _isSafeRxNormBarcodeCandidate(RxNormProductBarcodeCandidate candidate) =>
      _isNumericIdentifier(candidate.rxcui) &&
      RegExp(r'^\d{11}$').hasMatch(candidate.ndc11) &&
      _isValidProductName(candidate.productName);

  void _applyMedicationBarcodeCandidate(
    RxNormProductBarcodeCandidate candidate,
  ) {
    if (!_isSafeRxNormBarcodeCandidate(candidate)) return;
    final productName = candidate.productName.trim();
    setState(() {
      _name.text = productName;
      _name.selection = TextSelection.collapsed(offset: productName.length);
      _clearBarcodeLookupState();
    });
    _onProductNameChanged(productName);
  }

  Future<void> _reviewScannedSupplementLabel(DsldSupplementLabel label) async {
    final barcode = _scannedBarcode;
    if (!_supplement ||
        barcode == null ||
        label.barcode != barcode.displayValue ||
        !_isSafeDsldLabel(label) ||
        !_isValidProductName(label.productName)) {
      return;
    }
    final selection = await showDialog<_DsldLabelReviewSelection>(
      context: context,
      builder: (context) => _DsldLabelReviewDialog(label: label),
    );
    if (!mounted || selection == null) return;
    if (selection.copyFacts) {
      _copyDsldLabelFacts(label, replaceProductName: true);
    } else {
      final ingredientName = selection.ingredientName;
      if (ingredientName == null || !_isValidIngredientName(ingredientName)) {
        return;
      }
      final productName = label.productName.trim();
      setState(() {
        _name.text = productName;
        _clearProductNameSearchState();
        _clearBarcodeLookupState();
      });
      _addIngredientDraft(
        name: ingredientName,
        requiresUnresolvedConfirmation: true,
        requiresManualIdentityReview: true,
      );
    }
  }

  void _clearBarcodeLookupState() {
    _barcodeLookupGeneration++;
    _barcodeLookupInFlight = false;
    _barcodeLookupFailed = false;
    _barcodeLookupCompleted = false;
    _scannedBarcode = null;
    _rxNormBarcodeResults = const [];
    _dsldBarcodeResults = const [];
  }

  /// Starts an RxNorm request only from the explicit button. Typing remains
  /// local-only; neither this query nor a remote candidate is persisted.
  Future<void> _searchRxNormExplicitly({
    _ExternalCatalogQueryField field = _ExternalCatalogQueryField.ingredient,
  }) async {
    final query = _externalCatalogQueryFor(field);
    if (_isRxNormSearchBusy || query == null) return;
    _rxNormRequestInFlight = true;
    final generation = ++_rxNormSearchGeneration;
    setState(() {
      _rxNormSearchField = field;
      _rxNormApproximateSearchField = null;
      _rxNormApproximateSearchGeneration++;
      _searchingRxNorm = true;
      _rxNormSearchCompleted = false;
      _rxNormSearchFailed = false;
      _rxNormSearchResults = const [];
      _rxNormApproximateFallbackAvailable = false;
      _rxNormApproximateSearchCompleted = false;
      _rxNormApproximateSearchFailed = false;
      _rxNormApproximateSearchResults = const [];
    });
    try {
      final results = await _fetchRxNormWithConsent(
        query,
        search: _runRxNormSearch,
        isCurrentSearch: () =>
            generation == _rxNormSearchGeneration &&
            _rxNormSearchField == field,
      );
      if (!mounted ||
          generation != _rxNormSearchGeneration ||
          _rxNormSearchField != field) {
        return;
      }
      if (results == null) {
        setState(() => _searchingRxNorm = false);
        return;
      }
      final safeResults = _safeRxNormSearchResults(results);
      setState(() {
        _searchingRxNorm = false;
        _rxNormSearchCompleted = true;
        _rxNormSearchResults = safeResults;
        _rxNormApproximateFallbackAvailable =
            field == _ExternalCatalogQueryField.ingredient &&
            safeResults.isEmpty;
      });
    } on Object {
      if (!mounted ||
          generation != _rxNormSearchGeneration ||
          _rxNormSearchField != field) {
        return;
      }
      setState(() {
        _searchingRxNorm = false;
        _rxNormSearchCompleted = false;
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
    final query = _externalCatalogQueryFor(
      _ExternalCatalogQueryField.ingredient,
    );
    if (!_rxNormApproximateFallbackAvailable ||
        _isRxNormSearchBusy ||
        query == null ||
        _rxNormSearchField != _ExternalCatalogQueryField.ingredient) {
      return;
    }
    _rxNormApproximateRequestInFlight = true;
    final generation = ++_rxNormApproximateSearchGeneration;
    setState(() {
      _rxNormApproximateSearchField = _ExternalCatalogQueryField.ingredient;
      _searchingRxNormApproximate = true;
      _rxNormApproximateSearchCompleted = false;
      _rxNormApproximateSearchFailed = false;
      _rxNormApproximateSearchResults = const [];
    });
    try {
      final results = await _fetchRxNormWithConsent(
        query,
        search: _runRxNormApproximateSearch,
        isCurrentSearch: () =>
            generation == _rxNormApproximateSearchGeneration &&
            _rxNormApproximateSearchField ==
                _ExternalCatalogQueryField.ingredient,
      );
      if (!mounted ||
          generation != _rxNormApproximateSearchGeneration ||
          _rxNormApproximateSearchField !=
              _ExternalCatalogQueryField.ingredient) {
        return;
      }
      if (results == null) {
        setState(() => _searchingRxNormApproximate = false);
        return;
      }
      setState(() {
        _searchingRxNormApproximate = false;
        _rxNormApproximateSearchCompleted = true;
        _rxNormApproximateSearchResults = _safeRxNormSearchResults(
          results,
          approximateOnly: true,
        );
      });
    } on Object {
      if (!mounted ||
          generation != _rxNormApproximateSearchGeneration ||
          _rxNormApproximateSearchField !=
              _ExternalCatalogQueryField.ingredient) {
        return;
      }
      setState(() {
        _searchingRxNormApproximate = false;
        _rxNormApproximateSearchCompleted = false;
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
    final search = _debugRxNormIdentitySearch;
    return search != null
        ? search(query)
        : ref
              .read(carePilotControllerProvider.notifier)
              .searchRxNormIdentity(query);
  }

  Future<List<RxNormIdentityCandidate>> _runRxNormApproximateSearch(
    String query,
  ) {
    final search = _debugRxNormApproximateIdentitySearch;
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
      final setEnabled = _debugSetRxNormLookupEnabled;
      return setEnabled != null
          ? setEnabled(true)
          : ref
                .read(carePilotControllerProvider.notifier)
                .setRxNormLookupEnabled(true);
    },
  );

  /// Starts a DSLD query only from the supplement-specific explicit button.
  Future<void> _searchDsldExplicitly({
    _ExternalCatalogQueryField field = _ExternalCatalogQueryField.ingredient,
  }) async {
    final query = _externalCatalogQueryFor(field);
    if (_dsldSearchRequestInFlight || !_supplement || query == null) {
      return;
    }
    _dsldSearchRequestInFlight = true;
    final generation = ++_dsldSearchGeneration;
    setState(() {
      _dsldSearchField = field;
      _searchingDsld = true;
      _dsldSearchCompleted = false;
      _dsldSearchFailed = false;
      _dsldLabelFailed = false;
      _dsldSearchResults = const [];
    });
    try {
      final results = await _fetchDsldSearchWithConsent(
        query,
        generation,
        field: field,
      );
      if (!mounted ||
          generation != _dsldSearchGeneration ||
          _dsldSearchField != field ||
          !_supplement) {
        return;
      }
      if (results == null) {
        setState(() => _searchingDsld = false);
        return;
      }
      setState(() {
        _searchingDsld = false;
        _dsldSearchCompleted = true;
        _dsldSearchResults = _safeDsldSearchResults(results);
      });
    } on Object {
      if (!mounted ||
          generation != _dsldSearchGeneration ||
          _dsldSearchField != field) {
        return;
      }
      setState(() {
        _searchingDsld = false;
        _dsldSearchCompleted = false;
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
    int generation, {
    required _ExternalCatalogQueryField field,
  }) async {
    try {
      return await _runDsldSearch(query);
    } on ExternalCatalogConsentRequired {
      if (!mounted ||
          generation != _dsldSearchGeneration ||
          _dsldSearchField != field) {
        return null;
      }
      final consented = await _confirmDsldConsent();
      if (!mounted ||
          generation != _dsldSearchGeneration ||
          _dsldSearchField != field ||
          !consented) {
        return null;
      }
      return _runDsldSearch(query);
    }
  }

  Future<List<DsldLabelSearchCandidate>> _runDsldSearch(String query) {
    final search = _debugDsldSupplementLabelSearch;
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
      final setEnabled = _debugSetDsldSupplementLookupEnabled;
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
    final searchField = _dsldSearchField;
    if (_confirmingDsldLabel ||
        _dsldLabelRequestInFlight ||
        !_supplement ||
        searchField == null ||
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
        searchGeneration != _dsldSearchGeneration ||
        _dsldSearchField != searchField) {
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
        field: searchField,
      );
      if (!mounted ||
          generation != _dsldDetailGeneration ||
          _dsldSearchField != searchField ||
          !_supplement) {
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
      if (!mounted ||
          generation != _dsldDetailGeneration ||
          _dsldSearchField != searchField) {
        return;
      }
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
      if (!mounted ||
          generation != _dsldDetailGeneration ||
          _dsldSearchField != searchField) {
        return;
      }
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
    int generation, {
    required _ExternalCatalogQueryField field,
  }) async {
    try {
      return _DsldLabelLookupResult.completed(
        await _runDsldLabelLookup(labelId),
      );
    } on ExternalCatalogConsentRequired {
      if (!mounted ||
          generation != _dsldDetailGeneration ||
          _dsldSearchField != field) {
        return const _DsldLabelLookupResult.cancelled();
      }
      final consented = await _confirmDsldConsent();
      if (!mounted ||
          generation != _dsldDetailGeneration ||
          _dsldSearchField != field ||
          !consented) {
        return const _DsldLabelLookupResult.cancelled();
      }
      return _DsldLabelLookupResult.completed(
        await _runDsldLabelLookup(labelId),
      );
    }
  }

  Future<DsldSupplementLabel?> _runDsldLabelLookup(String labelId) {
    final lookup = _debugDsldSupplementLabelDetailLookup;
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

  /// Copies only a selected local product name. It deliberately does not
  /// start a new lookup or revive any ingredients or other plan state.
  void _selectDocumentedSupplementProductName(String value) {
    final name = value.trim();
    if (!_supplement || !_isValidProductName(name)) return;
    setState(() {
      _name.text = name;
      _clearProductNameSearchState();
      _clearExternalCatalogSearchStates(
        onlyFor: _ExternalCatalogQueryField.productName,
      );
    });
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

  /// Applies only a reviewed package-label template. It never provides a
  /// schedule, food instruction, dates, prescriber, reason, consent, or a
  /// remote lookup. The catalog is resolved again so a future caller cannot
  /// pass catalog-shaped but unverified template data into this form.
  void _applyPreset(MedicationPresetDefinition candidate) {
    final preset = MedicationPresetCatalog.resolve(candidate.id);
    if (preset == null || preset.isSupplement != _supplement) return;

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

  /// RxNorm's identifier intentionally stops here. Every remote display name
  /// becomes an editable, unresolved ingredient draft; generic confirmation
  /// cannot make it a trusted local safety identity. The person must choose
  /// the explicit local-match action when one is available. No RxCUI or
  /// clinical metadata can reach save.
  void _addRxNormCandidate(RxNormIdentityCandidate candidate) {
    final rawName = candidate.displayName.trim();
    if (!_isValidIngredientName(rawName)) return;
    final shouldCopyProductName =
        _name.text.trim().isEmpty && _isValidProductName(rawName);
    final added = _addIngredientDraft(
      name: rawName,
      requiresUnresolvedConfirmation: true,
      requiresManualIdentityReview: true,
    );
    if (added && shouldCopyProductName) _name.text = rawName;
  }

  /// A product-name RxNorm result is not evidence that the returned concept
  /// names this person's active ingredient. Keep the typed product intact and
  /// add the selected display text only as an explicitly unresolved name.
  /// No strength, form, schedule, identity metadata, or safety conclusion is
  /// transferred across this boundary.
  void _addProductNameRxNormCandidate(RxNormIdentityCandidate candidate) {
    if (!_isSafeRxNormCandidate(candidate) ||
        !_isValidProductName(_name.text)) {
      return;
    }
    _addIngredientDraft(
      name: candidate.displayName.trim(),
      requiresUnresolvedConfirmation: true,
      requiresManualIdentityReview: true,
    );
  }

  /// Copies only selected-label names into the editable local form.
  ///
  /// DSLD's per-serving amounts are reference facts, not the person's dose,
  /// so they are deliberately never copied. Neither schedule nor safety
  /// metadata exists on this path. Every imported name stays unresolved until
  /// the person separately selects a trusted local catalog match.
  void _copyDsldLabelFacts(
    DsldSupplementLabel label, {
    bool replaceProductName = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    if (!_isSafeDsldLabel(label)) return;

    final productName = label.productName.trim();
    final shouldCopyProductName =
        _isValidProductName(productName) &&
        (replaceProductName || _name.text.trim().isEmpty);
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
        _clearProductNameSearchState();
      }
      _ingredientDrafts.addAll(drafts);
      _searchGeneration++;
      _searchingIngredients = false;
      _ingredientSearchCompleted = false;
      _ingredientSearchFailed = false;
      _ingredientSearchResults = const [];
      _documentedIngredientSuggestions =
          _visibleDocumentedIngredientSuggestions;
      if (replaceProductName) _clearBarcodeLookupState();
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

  String _productNameKey(String value) {
    final normalized = CatalogText.normalizeSearchTerm(
      value,
      maximumInput: MedicationEntryValidator.maximumNameLength,
    );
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
      // Only a selected, verified CarePilot-curated candidate may start with
      // a trusted identity. Free text and every other source stay unresolved
      // until the person explicitly chooses a current local match.
      requiresManualIdentityReview:
          requiresManualIdentityReview ||
          localCandidate?.isCarePilotCurated != true,
    );
    _ingredientSearchDebounce?.cancel();
    _ingredientSearchDebounce = null;
    setState(() {
      _ingredientDrafts.add(ingredient);
      _searchGeneration++;
      _searchingIngredients = false;
      _ingredientSearchCompleted = false;
      _ingredientSearchResults = const [];
      _ingredientSearchFailed = false;
      _documentedIngredientSuggestions =
          _visibleDocumentedIngredientSuggestions;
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
      ingredient.requiresManualIdentityReview = true;
      ingredient.requiresDocumentedPlanIdentityConfirmation = false;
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
    final isDocumentedPlanIngredient =
        ingredient.requiresDocumentedPlanIdentityConfirmation;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isDocumentedPlanIngredient
              ? l10n.confirmDocumentedPlanIngredient
              : isOfflineRxNormIdentity
              ? l10n.confirmRxNormIdentityIngredient
              : l10n.confirmEditedUnresolvedIngredient,
        ),
        content: Text(
          isDocumentedPlanIngredient
              ? l10n.documentedPlanIngredientConfirmation(rawName)
              : isOfflineRxNormIdentity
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
              isDocumentedPlanIngredient
                  ? l10n.confirmDocumentedPlanIngredient
                  : isOfflineRxNormIdentity
                  ? l10n.confirmRxNormIdentityIngredient
                  : l10n.confirmEditedUnresolvedIngredient,
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      ingredient.requiresUnresolvedConfirmation = false;
      ingredient.requiresDocumentedPlanIdentityConfirmation = false;
    });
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
      ingredient.requiresDocumentedPlanIdentityConfirmation = false;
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
    if (!_isSupplyDraftValid) {
      return _showError(l10n.medicationSupplyInvalid);
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final scheduleSlots = _normalizedScheduleSlots();
      final createdAt = widget.initialMedication?.createdAt ?? DateTime.now();
      final supply = _supplyFromDraft();
      final medication = Medication(
        id: widget.initialMedication?.id ?? const Uuid().v7(),
        name: _name.text.trim(),
        ingredients: _ingredientDrafts.map(_ingredientFromDraft).toList(),
        scheduleHour: scheduleSlots.first.hour,
        scheduleMinute: scheduleSlots.first.minute,
        isSupplement: _supplement,
        createdAt: createdAt,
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
        supply: supply,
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
          .saveMedication(
            medication,
            intent: widget.initialMedication == null
                ? MedicationSaveIntent.create
                : MedicationSaveIntent.update,
          );
      if (mounted) Navigator.pop(context);
    } on MedicationPlanHistoryLocked {
      if (mounted) _showError(l10n.medicationPlanHistoryLocked);
    } on MedicationPlanArchived {
      if (mounted) _showError(l10n.medicationPlanArchivedReadOnly);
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

  bool get _hasAnySupplyInput => [
    _supplyPackQuantity,
    _supplyCountedQuantity,
    _supplyUnitsPerTakenIntake,
    _supplyReorderAtQuantity,
  ].any((controller) => controller.text.trim().isNotEmpty);

  bool get _isSupplyDraftValid {
    if (!_hasAnySupplyInput) return true;
    final packQuantity = _supplyQuantityFromText(_supplyPackQuantity.text);
    final countedQuantity = _supplyQuantityFromText(
      _supplyCountedQuantity.text,
    );
    final unitsPerTakenIntake = _supplyQuantityFromText(
      _supplyUnitsPerTakenIntake.text,
    );
    final reorderText = _supplyReorderAtQuantity.text.trim();
    final reorderAtQuantity = reorderText.isEmpty
        ? null
        : _supplyQuantityFromText(reorderText);
    return packQuantity != null &&
        packQuantity > 0 &&
        packQuantity <= _maximumSupplyQuantity &&
        countedQuantity != null &&
        countedQuantity <= packQuantity &&
        unitsPerTakenIntake != null &&
        unitsPerTakenIntake > 0 &&
        unitsPerTakenIntake <= packQuantity &&
        (reorderText.isEmpty ||
            (reorderAtQuantity != null && reorderAtQuantity <= packQuantity));
  }

  int? _supplyQuantityFromText(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty || !_supplyQuantityPattern.hasMatch(normalized)) {
      return null;
    }
    return int.tryParse(normalized);
  }

  MedicationSupplySnapshot? _supplyFromDraft() {
    if (!_hasAnySupplyInput) return null;
    final packQuantity = _supplyQuantityFromText(_supplyPackQuantity.text)!;
    final countedQuantity = _supplyQuantityFromText(
      _supplyCountedQuantity.text,
    )!;
    final unitsPerTakenIntake = _supplyQuantityFromText(
      _supplyUnitsPerTakenIntake.text,
    )!;
    final reorderText = _supplyReorderAtQuantity.text.trim();
    final reorderAtQuantity = reorderText.isEmpty
        ? null
        : _supplyQuantityFromText(reorderText)!;
    final existing = widget.initialMedication?.supply;
    return MedicationSupplySnapshot(
      packQuantity: packQuantity,
      countedQuantity: countedQuantity,
      unitsPerDocumentedIntake: unitsPerTakenIntake,
      documentedAt:
          existing != null &&
              existing.packQuantity == packQuantity &&
              existing.countedQuantity == countedQuantity &&
              existing.unitsPerDocumentedIntake == unitsPerTakenIntake
          ? existing.documentedAt
          : DateTime.now().toUtc(),
      reorderAtQuantity: reorderAtQuantity,
    );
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

class _DocumentedSupplementProductSuggestions extends StatelessWidget {
  const _DocumentedSupplementProductSuggestions({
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
              l10n.documentedSupplementProductSuggestions,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.documentedSupplementProductSuggestionsHelp,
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
                key: Key('medication-documented-supplement-product-$index'),
                leading: const Icon(Icons.history_outlined),
                title: Text(name),
                subtitle: Text(l10n.documentedSupplementProductNameOnly),
                trailing: const Icon(Icons.input_outlined),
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

class _LookupGuidance extends StatelessWidget {
  const _LookupGuidance({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

class _RxNormSearchResults extends StatelessWidget {
  const _RxNormSearchResults({
    required this.results,
    required this.onSelected,
    this.isApproximateFallback = false,
    this.title,
    this.candidateKeyPrefix = 'medication-rxnorm-candidate',
    this.candidateManualReviewText,
  });

  final List<RxNormIdentityCandidate> results;
  final ValueChanged<RxNormIdentityCandidate> onSelected;
  final bool isApproximateFallback;
  final String? title;
  final String candidateKeyPrefix;
  final String? candidateManualReviewText;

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
              title ??
                  (isApproximateFallback
                      ? l10n.rxNormApproximateSearchResults
                      : l10n.rxNormSearchResults),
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
                      : '$candidateKeyPrefix-$index',
                ),
                leading: const Icon(Icons.public_outlined),
                title: Text(result.displayName),
                subtitle: Text(
                  candidateManualReviewText ??
                      (isApproximateFallback
                          ? l10n.rxNormApproximateCandidateManualReview
                          : l10n.rxNormCandidateManualReview),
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

class _MedicationBarcodeResults extends StatelessWidget {
  const _MedicationBarcodeResults({
    required this.results,
    required this.onSelected,
  });

  final List<RxNormProductBarcodeCandidate> results;
  final ValueChanged<RxNormProductBarcodeCandidate> onSelected;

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
              l10n.medicationBarcodeResults,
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
          for (var index = 0; index < results.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            ListTile(
              key: Key('medication-barcode-candidate-$index'),
              leading: const Icon(Icons.medication_outlined),
              title: Text(results[index].productName),
              subtitle: Text(
                l10n.medicationBarcodeCandidateReview(results[index].ndc11),
              ),
              trailing: const Icon(Icons.arrow_forward_outlined),
              onTap: () => onSelected(results[index]),
            ),
          ],
        ],
      ),
    );
  }
}

class _SupplementBarcodeResults extends StatelessWidget {
  const _SupplementBarcodeResults({
    required this.results,
    required this.onSelected,
  });

  final List<DsldSupplementLabel> results;
  final ValueChanged<DsldSupplementLabel> onSelected;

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
              l10n.supplementBarcodeResults,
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
          for (var index = 0; index < results.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            ListTile(
              key: Key('supplement-barcode-candidate-$index'),
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(results[index].productName),
              subtitle: Text(
                [
                  if (results[index].brandName != null)
                    results[index].brandName!,
                  l10n.supplementBarcodeCandidateReview,
                ].join('\n'),
              ),
              trailing: const Icon(Icons.arrow_forward_outlined),
              onTap: () => onSelected(results[index]),
            ),
          ],
        ],
      ),
    );
  }
}

class _DsldSearchResults extends StatelessWidget {
  const _DsldSearchResults({
    required this.results,
    required this.onSelected,
    this.title,
    this.helperText,
    this.candidateKeyPrefix = 'medication-dsld-candidate',
  });

  final List<DsldLabelSearchCandidate> results;
  final ValueChanged<DsldLabelSearchCandidate>? onSelected;
  final String? title;
  final String? helperText;
  final String candidateKeyPrefix;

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
              title ?? l10n.dsldSearchResults,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              helperText == null
                  ? l10n.dsldSourceAttribution
                  : '${helperText!}\n${l10n.dsldSourceAttribution}',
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
                key: Key('$candidateKeyPrefix-$index'),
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
              decoration: InputDecoration(
                labelText: l10n.ingredientName,
                counterText: '',
              ),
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
                    ingredient.requiresDocumentedPlanIdentityConfirmation
                        ? l10n.confirmDocumentedPlanIngredient
                        : isOfflineRxNormIdentity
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
                      counterText: '',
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
    this.requiresDocumentedPlanIdentityConfirmation = false,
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
  bool requiresDocumentedPlanIdentityConfirmation;
  String? unit;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}
