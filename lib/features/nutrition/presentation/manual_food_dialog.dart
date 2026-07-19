import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/food_allergen_metadata.dart';
import '../../../core/domain/food_serving_preset.dart';
import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';
import '../data/open_food_facts_product_metadata.dart';
import '../domain/nutrition_label_parser.dart';

typedef ReviewedOpenFoodFactsSaveAction = Future<Food> Function(
  Food food,
  CarePilotController controller,
);

class ManualFoodDialog extends ConsumerStatefulWidget {
  const ManualFoodDialog({
    this.initialBarcode,
    this.initialDraft,
    this.source,
    this.confidence,
    this.disclosure,
    super.key,
  }) : _reviewedProductMetadata = null,
       _onConfirmedOpenFoodFactsSave = null;

  /// Creates the local review form for one candidate that has already passed
  /// the explicit Open Food Facts search boundary. The product metadata stays
  /// tied to its source GTIN as well as the prefilled name and barcode, and is
  /// discarded if those identities no longer match.
  const ManualFoodDialog.reviewedOpenFoodFacts({
    this.initialBarcode,
    this.initialDraft,
    required this.source,
    required this.confidence,
    required this.disclosure,
    required OpenFoodFactsProductMetadata productMetadata,
    required ReviewedOpenFoodFactsSaveAction? onConfirmedOpenFoodFactsSave,
    super.key,
  }) : _reviewedProductMetadata = productMetadata,
       _onConfirmedOpenFoodFactsSave = onConfirmedOpenFoodFactsSave;

  final String? initialBarcode;
  final NutritionLabelDraft? initialDraft;

  /// Source persisted for a reviewed non-label suggestion. Omit it for the
  /// normal manual-label flow.
  final String? source;

  /// Confidence persisted with [source]. It defaults to a manufacturer label.
  final DataConfidence? confidence;

  /// Provenance and limitations shown before saving a non-label suggestion.
  final String? disclosure;

  /// Only [reviewedOpenFoodFacts] can provide remote product metadata. The
  /// ordinary manual, barcode, and label-review flows always save it empty.
  final OpenFoodFactsProductMetadata? _reviewedProductMetadata;

  /// Source-owned action supplied only by the reviewed Open Food Facts dialog
  /// helper. It constructs the private receipt after this form's visible
  /// confirmation state has passed all identity checks.
  final ReviewedOpenFoodFactsSaveAction? _onConfirmedOpenFoodFactsSave;

  @override
  ConsumerState<ManualFoodDialog> createState() => _ManualFoodDialogState();
}

class _ManualFoodDialogState extends ConsumerState<ManualFoodDialog> {
  static final _decimalPattern = RegExp(r'^\d+(?:[,.]\d+)?$');

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _barcode;
  late final TextEditingController _energy;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  late final TextEditingController _fiber;
  late final TextEditingController _servingLabel;
  late final TextEditingController _servingQuantity;
  late final Map<NutrientType, TextEditingController> _micronutrients;
  var _reviewedCurrentValues = false;
  var _reviewedOnlineProductMetadata = false;
  var _sourceNutritionEdited = false;
  var _servingEdited = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    _name = TextEditingController(text: draft?.name);
    _barcode = TextEditingController(
      text: widget.initialBarcode ?? draft?.barcode,
    );
    _energy = TextEditingController(text: _format(draft?.energyKcal));
    _protein = TextEditingController(text: _format(draft?.proteinG));
    _carbs = TextEditingController(text: _format(draft?.carbsG));
    _fat = TextEditingController(text: _format(draft?.fatG));
    _fiber = TextEditingController(text: _format(draft?.fiberG));
    _servingLabel = TextEditingController(text: draft?.servingSize);
    _servingQuantity = TextEditingController(
      text: _format(draft?.servingQuantity),
    );
    _micronutrients = {
      for (final type in NutrientType.values)
        type: TextEditingController(
          text: _format(draft?.micronutrients[type.name]),
        ),
    };
  }

  @override
  void dispose() {
    _name.dispose();
    _barcode.dispose();
    _energy.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _fiber.dispose();
    _servingLabel.dispose();
    _servingQuantity.dispose();
    for (final controller in _micronutrients.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          _isExternalReview
              ? l10n.manualFoodReviewOnlineTitle
              : l10n.manualFoodReviewLabelTitle,
        ),
        content: IgnorePointer(
          key: const Key('manual-food-content'),
          ignoring: _saving,
          child: SizedBox(
            width: 520,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _isExternalReview
                          ? l10n.manualFoodReviewOnlineInstructions
                          : l10n.manualFoodReviewLabelInstructions,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isExternalReview
                          ? l10n.manualFoodReviewOnlineNoFurtherSearch
                          : l10n.manualFoodReviewLabelNoFurtherSearch,
                      style: TextStyle(fontSize: 12),
                    ),
                    if (_reviewDisclosure != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _reviewDisclosure!,
                        key: const Key('manual-food-source-disclosure'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                    if (_reportedPackageDetails.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        _reportedPackageDetails.join(' · '),
                        key: const Key('manual-food-reported-package-details'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                    if (_visibleReviewedProductMetadata
                        case final metadata?) ...[
                      const SizedBox(height: 12),
                      Text(
                        l10n.manualFoodOnlineProductMetadataTitle,
                        key: const Key('manual-food-online-product-metadata'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.manualFoodOnlineAllergenTags(
                          _metadataTagsForDisplay(l10n, metadata.allergenTags),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        l10n.manualFoodOnlineTraceTags(
                          _metadataTagsForDisplay(l10n, metadata.traceTags),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        l10n.manualFoodOnlineIngredientAnalysisTags(
                          _metadataTagsForDisplay(
                            l10n,
                            metadata.ingredientAnalysisTags,
                          ),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        l10n.manualFoodOnlineSafetyCategories(
                          _metadataTagsForDisplay(
                            l10n,
                            metadata.safetyCategories,
                          ),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _metadataReviewNote(l10n, metadata),
                        key: const Key(
                          'manual-food-online-product-metadata-note',
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (_metadataReviewRequired) ...[
                        CheckboxListTile(
                          key: const Key(
                            'manual-food-online-product-metadata-review',
                          ),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _reviewedOnlineProductMetadata,
                          onChanged: _saving
                              ? null
                              : (checked) => setState(
                                  () => _reviewedOnlineProductMetadata =
                                      checked ?? false,
                                ),
                          title: Text(
                            l10n.manualFoodOnlineProductMetadataReview,
                          ),
                        ),
                        if (!_reviewedOnlineProductMetadata)
                          Text(
                            l10n
                                .manualFoodOnlineProductMetadataReviewRequired,
                            style: const TextStyle(fontSize: 12),
                          ),
                      ],
                    ],
                    if (_hasDiscardedReviewedProductMetadata) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n.manualFoodOnlineProductMetadataCleared,
                        key: const Key(
                          'manual-food-online-product-metadata-cleared',
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _name,
                      maxLength: 200,
                      decoration: InputDecoration(
                        labelText: l10n.manualFoodProductName,
                        helperText: l10n.manualFoodNameHelper,
                      ),
                      onChanged: _invalidateProductIdentityReview,
                      validator: (value) => _validateName(l10n, value),
                    ),
                    TextFormField(
                      controller: _barcode,
                      maxLength: 14,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.manualFoodBarcodeOptional,
                      ),
                      validator: (value) {
                        final normalized = value?.trim() ?? '';
                        if (normalized.isEmpty) return null;
                        return RegExp(r'^\d{8,14}$').hasMatch(normalized)
                            ? null
                            : l10n.manualFoodBarcodeValidation;
                      },
                      onChanged: _invalidateProductIdentityReview,
                    ),
                    const SizedBox(height: 8),
                    _numberField(l10n, _energy, l10n.manualFoodEnergy, 1000),
                    _numberField(l10n, _protein, l10n.manualFoodProtein, 100),
                    _numberField(
                      l10n,
                      _carbs,
                      l10n.manualFoodCarbohydrates,
                      100,
                    ),
                    _numberField(l10n, _fat, l10n.manualFoodFat, 100),
                    _numberField(l10n, _fiber, l10n.manualFoodFiber, 100),
                    ExpansionTile(
                      key: const Key('manual-food-serving-section'),
                      tilePadding: EdgeInsets.zero,
                      title: Text(l10n.manualFoodServingLabelOptional),
                      subtitle: Text(l10n.manualFoodServingLabelHelper),
                      children: [
                        TextFormField(
                          key: const Key('manual-food-serving-label'),
                          controller: _servingLabel,
                          maxLength:
                              FoodServingSourceMetadata.maximumLabelRunes,
                          decoration: InputDecoration(
                            labelText: l10n.manualFoodServingLabelOptional,
                          ),
                          onChanged: _invalidateReviewedServingReview,
                          validator: (value) =>
                              _validateServingLabel(l10n, value),
                        ),
                        TextFormField(
                          key: const Key('manual-food-serving-quantity'),
                          controller: _servingQuantity,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.manualFoodServingQuantityOptional,
                            helperText: l10n.manualFoodServingQuantityHelper,
                          ),
                          onChanged: _invalidateReviewedServingReview,
                          validator: (value) =>
                              _validateServingQuantity(l10n, value),
                        ),
                      ],
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(l10n.manualFoodMicronutrientsOptional),
                      subtitle: Text(l10n.manualFoodMicronutrientsHelp),
                      children: [
                        for (final type in NutrientType.values)
                          _optionalNumberField(
                            l10n,
                            _micronutrients[type]!,
                            l10n.manualFoodNutrientWithUnit(
                              _micronutrientLabel(l10n, type),
                              type.unit,
                            ),
                            type == NutrientType.omega3 ? 100 : 100000,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.manualFoodConfidenceStatement(
                        _confidenceLabel(l10n),
                      ),
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      key: const Key('manual-food-review'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _reviewedCurrentValues,
                      onChanged: _saving
                          ? null
                          : (checked) => setState(
                              () => _reviewedCurrentValues = checked ?? false,
                            ),
                      title: Text(l10n.manualFoodReviewCurrentPackage),
                    ),
                    if (!_reviewedCurrentValues)
                      Text(
                        l10n.manualFoodReviewRequired,
                        style: TextStyle(fontSize: 12),
                      ),
                  ],
                ),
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
            onPressed: _saving || !_canSave ? null : _save,
            child: Text(l10n.saveLocally),
          ),
        ],
      ),
    );
  }

  bool get _isExternalReview =>
      widget.source?.trim().isNotEmpty == true ||
      widget.disclosure?.trim().isNotEmpty == true;

  String? get _reviewDisclosure {
    final disclosure = widget.disclosure?.trim();
    return disclosure == null || disclosure.isEmpty ? null : disclosure;
  }

  /// Only the barcode flow can provide this source-owned callback. A
  /// free-text Open Food Facts result deliberately has no such path, so its
  /// prefilled values remain an unverified manual entry after saving.
  bool get _hasReceiptBackedRemoteSavePath =>
      widget._onConfirmedOpenFoodFactsSave != null;

  OpenFoodFactsProductMetadata? get _visibleReviewedProductMetadata {
    final metadata = widget._reviewedProductMetadata;
    return _hasReceiptBackedRemoteSavePath &&
            metadata != null &&
            _canKeepReviewedRemoteProvenance(metadata) &&
            metadata.sourceGtin != null
        ? metadata
        : null;
  }

  bool _hasSourceProductMetadata(OpenFoodFactsProductMetadata metadata) =>
      metadata.hasAllergenAndTraceTagArrays ||
      metadata.allergenTags.isNotEmpty ||
      metadata.traceTags.isNotEmpty ||
      metadata.ingredientAnalysisTags.isNotEmpty ||
      metadata.safetyCategories.isNotEmpty;

  bool get _metadataReviewRequired {
    final metadata = _visibleReviewedProductMetadata;
    return metadata != null && _hasSourceProductMetadata(metadata);
  }

  bool get _canSave =>
      _reviewedCurrentValues &&
      (!_metadataReviewRequired || _reviewedOnlineProductMetadata);

  String _metadataTagsForDisplay(
    AppLocalizations l10n,
    Iterable<String> tags,
  ) => tags.isEmpty
      ? l10n.manualFoodOnlineMetadataNotReported
      : tags
            .map((tag) => tag.replaceFirst(RegExp(r'^[a-z]{2}:'), ''))
            .join(', ');

  String _metadataReviewNote(
    AppLocalizations l10n,
    OpenFoodFactsProductMetadata metadata,
  ) {
    if (!metadata.hasAllergenAndTraceTagArrays) {
      return l10n.manualFoodOnlineAllergenDataIncomplete;
    }
    if (!metadata.canConfirmNoListedAllergens) {
      return l10n.manualFoodOnlineAllergenDataUnknownTerms;
    }
    return l10n.manualFoodOnlineAllergenDataRequiresReview;
  }

  List<String> get _reportedPackageDetails {
    if ((widget._reviewedProductMetadata != null &&
            !_hasReceiptBackedRemoteSavePath) ||
        _hasDiscardedReviewedProductMetadata) {
      return const [];
    }
    final draft = widget.initialDraft;
    if (draft == null) return const [];
    final l10n = AppLocalizations.of(context)!;
    return [
      if (draft.servingSize != null)
        l10n.shoppingGuardServingSize(draft.servingSize!),
      if (draft.servingQuantity != null)
        l10n.manualFoodReportedServingQuantity(_format(draft.servingQuantity!)),
      if (draft.nutriScoreGrade != null)
        l10n.shoppingGuardNutriScore(draft.nutriScoreGrade!.toUpperCase()),
    ];
  }

  String _source(AppLocalizations l10n) {
    final source = widget.source?.trim();
    return source == null || source.isEmpty
        ? l10n.manualFoodSourceManualLabel
        : source;
  }

  String _sourceForCurrentProductIdentity(AppLocalizations l10n) {
    if (widget._reviewedProductMetadata == null) return _source(l10n);
    return _hasReceiptBackedRemoteSavePath &&
            _canKeepReviewedRemoteProvenance(widget._reviewedProductMetadata!)
        ? FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource
        : l10n.manualFoodSourceManualLabel;
  }

  DataConfidence get _confidence =>
      widget._reviewedProductMetadata != null &&
          !_hasReceiptBackedRemoteSavePath
      ? DataConfidence.manufacturer
      : widget.confidence ?? DataConfidence.manufacturer;

  String _confidenceLabel(AppLocalizations l10n) => switch (_confidence) {
    DataConfidence.manufacturer => l10n.manualFoodConfidenceManufacturer,
    DataConfidence.verified => l10n.manualFoodConfidenceVerified,
    DataConfidence.community => l10n.manualFoodConfidenceCommunity,
    DataConfidence.estimated => l10n.manualFoodConfidenceEstimated,
    DataConfidence.generic => l10n.manualFoodConfidenceGeneric,
  };

  TextFormField _numberField(
    AppLocalizations l10n,
    TextEditingController controller,
    String label,
    double maximum,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: l10n.manualFoodValuePer100(label)),
    onChanged: _invalidateReview,
    validator: (value) {
      final parsed = _parse(value);
      return parsed == null ||
              !parsed.isFinite ||
              parsed < 0 ||
              parsed > maximum
          ? l10n.manualFoodValueRequired(maximum.round())
          : null;
    },
  );

  String? _validateName(AppLocalizations l10n, String? value) {
    final normalized = value?.trim() ?? '';
    if (normalized.isEmpty) return l10n.manualFoodNameRequired;
    if (normalized.length > 200) return l10n.manualFoodNameTooLong;
    if (CatalogText.hasUnsafeText(normalized)) {
      return l10n.manualFoodNameUnsafeText;
    }
    return null;
  }

  double? _parse(String? value) {
    final normalized = (value ?? '').trim();
    if (!_decimalPattern.hasMatch(normalized)) return null;
    final parsed = double.tryParse(normalized.replaceAll(',', '.'));
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  bool get _hasServingInput =>
      _servingLabel.text.trim().isNotEmpty ||
      _servingQuantity.text.trim().isNotEmpty;

  FoodServingSourceMetadata? get _servingMetadata =>
      FoodServingSourceMetadata.tryCreate(
        label: _servingLabel.text,
        quantity: _parse(_servingQuantity.text),
      );

  FoodServingPreset? get _servingPreset => FoodServingPreset.tryCreate(
    label: _servingLabel.text,
    quantity: _parse(_servingQuantity.text),
  );

  String? _validateServingLabel(AppLocalizations l10n, String? value) {
    if (!_hasServingInput) return null;
    final label = (value ?? '').trim();
    if (label.isEmpty || _servingQuantity.text.trim().isEmpty) {
      return l10n.manualFoodServingBothRequired;
    }
    if (label.runes.length > FoodServingSourceMetadata.maximumLabelRunes ||
        CatalogText.hasUnsafeText(label)) {
      return l10n.manualFoodServingLabelInvalid;
    }
    return null;
  }

  String? _validateServingQuantity(AppLocalizations l10n, String? value) {
    if (!_hasServingInput) return null;
    if (_servingLabel.text.trim().isEmpty || (value ?? '').trim().isEmpty) {
      return l10n.manualFoodServingBothRequired;
    }
    if (_servingMetadata == null) {
      return l10n.manualFoodServingQuantityInvalid;
    }
    return !_canKeepUnchangedSourceServingMetadata && _servingPreset == null
        ? l10n.manualFoodServingQuantityInvalid
        : null;
  }

  String _format(double? value) => value == null ? '' : '$value';

  TextFormField _optionalNumberField(
    AppLocalizations l10n,
    TextEditingController controller,
    String label,
    double maximum,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: l10n.manualFoodValuePer100(label)),
    onChanged: _invalidateReview,
    validator: (value) {
      if (value == null || value.trim().isEmpty) return null;
      final parsed = _parse(value);
      return parsed == null ||
              !parsed.isFinite ||
              parsed < 0 ||
              parsed > maximum
          ? l10n.manualFoodOptionalValueInvalid(maximum.round())
          : null;
    },
  );

  String _micronutrientLabel(AppLocalizations l10n, NutrientType type) =>
      switch (type) {
        NutrientType.calcium => l10n.manualFoodMicronutrientCalcium,
        NutrientType.magnesium => l10n.manualFoodMicronutrientMagnesium,
        NutrientType.iron => l10n.manualFoodMicronutrientIron,
        NutrientType.potassium => l10n.manualFoodMicronutrientPotassium,
        NutrientType.zinc => l10n.manualFoodMicronutrientZinc,
        NutrientType.sodium => l10n.manualFoodMicronutrientSodium,
        NutrientType.vitaminC => l10n.manualFoodMicronutrientVitaminC,
        NutrientType.vitaminD => l10n.manualFoodMicronutrientVitaminD,
        NutrientType.vitaminB12 => l10n.manualFoodMicronutrientVitaminB12,
        NutrientType.folate => l10n.manualFoodMicronutrientFolate,
        NutrientType.omega3 => l10n.manualFoodMicronutrientOmega3,
      };

  void _invalidateReview(String _) {
    if (!_reviewedCurrentValues && widget._reviewedProductMetadata == null) {
      return;
    }
    setState(() {
      _reviewedCurrentValues = false;
      if (widget._reviewedProductMetadata != null) {
        // Remote nutrition is part of the candidate identity captured by the
        // confirmation action. An edit must become a local/manual save rather
        // than silently reusing the prior package review.
        _reviewedOnlineProductMetadata = false;
        _sourceNutritionEdited = true;
      }
    });
  }

  void _invalidateReviewedServingReview(String _) {
    setState(() {
      _reviewedCurrentValues = false;
      _reviewedOnlineProductMetadata = false;
      _servingEdited = true;
    });
  }

  void _invalidateProductIdentityReview(String _) {
    setState(() {
      _reviewedCurrentValues = false;
      _reviewedOnlineProductMetadata = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_canSave) return;
    final l10n = AppLocalizations.of(context)!;
    FocusScope.of(context).unfocus();
    final energy = _parse(_energy.text);
    final protein = _parse(_protein.text);
    final carbs = _parse(_carbs.text);
    final fat = _parse(_fat.text);
    final fiber = _parse(_fiber.text);
    if (energy == null ||
        protein == null ||
        carbs == null ||
        fat == null ||
        fiber == null) {
      return;
    }
    setState(() => _saving = true);
    final micronutrients = <NutrientType, double>{};
    for (final entry in _micronutrients.entries) {
      final amount = _parse(entry.value.text);
      if (amount != null) micronutrients[entry.key] = amount;
    }
    final reviewedProductMetadata =
        _reviewedProductMetadataForCurrentProductIdentity();
    final persistedProductMetadata =
        _reviewedOnlineProductMetadata && reviewedProductMetadata != null
        ? reviewedProductMetadata.afterExplicitPackageReview()
        : reviewedProductMetadata;
    final establishesReviewedAllergenAuthority =
        _reviewedOnlineProductMetadata &&
        reviewedProductMetadata != null &&
        persistedProductMetadata?.allergenDataAvailable == true;
    // A free-text match can help transcribe a label, but it never supplies a
    // durable product identity or reviewed package/allergen facts.
    final savesReceiptFreeRemoteDraft =
        widget._reviewedProductMetadata != null &&
        !_hasReceiptBackedRemoteSavePath;
    final servingMetadata = _canSaveServingMetadata &&
            (!savesReceiptFreeRemoteDraft || _servingEdited)
        ? _servingMetadata
        : null;
    final keepsInitialPackageMetadata =
        widget._reviewedProductMetadata == null ||
        reviewedProductMetadata != null;
    final food = Food(
      id: const Uuid().v7(),
      name: _name.text.trim(),
      barcode: savesReceiptFreeRemoteDraft || _barcode.text.trim().isEmpty
          ? null
          : _barcode.text.trim(),
      energyKcal: energy,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
      fiberG: fiber,
      confidence: _confidence,
      source: savesReceiptFreeRemoteDraft
          ? l10n.manualFoodSourceManualLabel
          : _sourceForCurrentProductIdentity(l10n),
      micronutrients: micronutrients,
      allergenTags: persistedProductMetadata?.allergenTags ?? const [],
      traceTags: persistedProductMetadata?.traceTags ?? const [],
      ingredientAnalysisTags:
          persistedProductMetadata?.ingredientAnalysisTags ?? const [],
      safetyCategories: persistedProductMetadata?.safetyCategories ?? const [],
      allergenDataAvailable:
          persistedProductMetadata?.allergenDataAvailable ?? false,
      allergenDataVersion: persistedProductMetadata?.allergenDataVersion ?? 0,
      allergenDataExplicitlyReviewed: establishesReviewedAllergenAuthority,
      allergenDataSourceArraysComplete:
          persistedProductMetadata?.hasAllergenAndTraceTagArrays ?? false,
      reviewedProductGtin: establishesReviewedAllergenAuthority
          ? _barcode.text.trim()
          : null,
      servingSize: servingMetadata?.label,
      servingQuantity: servingMetadata?.quantity,
      nutriScoreGrade: keepsInitialPackageMetadata
          ? widget.initialDraft?.nutriScoreGrade
          : null,
    );
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final savedFood = establishesReviewedAllergenAuthority &&
              widget._onConfirmedOpenFoodFactsSave != null
          ? await widget._onConfirmedOpenFoodFactsSave!(
              food,
              controller,
            )
          : await _saveConservativeFood(controller, food);
      if (mounted) Navigator.pop(context, savedFood);
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isDuplicateBarcodeError(error)
                  ? l10n.manualFoodDuplicateBarcode
                  : l10n.manualFoodSaveFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Food> _saveConservativeFood(
    CarePilotController controller,
    Food food,
  ) async {
    await controller.saveFood(food);
    return food;
  }

  bool _isDuplicateBarcodeError(Object error) =>
      error.toString().toLowerCase().contains('duplicate barcode');

  OpenFoodFactsProductMetadata?
  _reviewedProductMetadataForCurrentProductIdentity() {
    final metadata = widget._reviewedProductMetadata;
    if (!_hasReceiptBackedRemoteSavePath ||
        metadata == null ||
        !_canKeepReviewedRemoteProvenance(metadata)) {
      return null;
    }
    return metadata;
  }

  bool _canKeepReviewedRemoteProvenance(
    OpenFoodFactsProductMetadata metadata,
  ) =>
      _canKeepReviewedProductMetadata(metadata) &&
      _hasUnchangedReviewedServingMetadata;

  bool get _canSaveServingMetadata {
    final metadata = widget._reviewedProductMetadata;
    if (_servingMetadata == null) return false;
    if (_canKeepUnchangedSourceServingMetadata) return true;
    return _servingPreset != null &&
        (metadata == null ||
            _canKeepReviewedProductMetadata(metadata) ||
            _servingEdited);
  }

  bool get _canKeepUnchangedSourceServingMetadata {
    final metadata = widget._reviewedProductMetadata;
    return !_servingEdited &&
        _isExternalReview &&
        _hasUnchangedReviewedServingMetadata &&
        (metadata == null || _canKeepReviewedProductMetadata(metadata));
  }

  bool _canKeepReviewedProductMetadata(OpenFoodFactsProductMetadata metadata) {
    if (_sourceNutritionEdited ||
        !_hasOriginalReviewedProductIdentity ||
        !_isValidReviewedProductMetadata(metadata)) {
      return false;
    }
    // [empty] has no source-derived data to retain. Every parsed remote value
    // has a source GTIN and must match the reviewed product exactly.
    if (metadata.sourceGtin == null) return true;
    final originalBarcode = _originalReviewedProductGtin;
    return originalBarcode != null && metadata.isForGtin(originalBarcode);
  }

  bool get _hasUnchangedReviewedServingMetadata {
    final initial = FoodServingSourceMetadata.tryCreate(
      label: widget.initialDraft?.servingSize,
      quantity: widget.initialDraft?.servingQuantity,
    );
    final current = _servingMetadata;
    if (initial == null || current == null) return initial == current;
    return initial.label == current.label &&
        initial.quantity == current.quantity;
  }

  bool get _hasOriginalReviewedProductIdentity {
    final originalName = widget.initialDraft?.name?.trim();
    if (originalName == null ||
        originalName.isEmpty ||
        _name.text.trim() != originalName) {
      return false;
    }
    final originalBarcode = _originalReviewedProductGtin;
    return originalBarcode != null && _barcode.text.trim() == originalBarcode;
  }

  String? get _originalReviewedProductGtin {
    final barcode =
        (widget.initialBarcode ?? widget.initialDraft?.barcode ?? '').trim();
    return CatalogText.isValidGtin(barcode) ? barcode : null;
  }

  bool get _hasDiscardedReviewedProductMetadata {
    final metadata = widget._reviewedProductMetadata;
    return _hasReceiptBackedRemoteSavePath &&
        metadata != null &&
        !_canKeepReviewedRemoteProvenance(metadata);
  }

  bool _isValidReviewedProductMetadata(OpenFoodFactsProductMetadata metadata) {
    if (metadata.allergenDataVersion !=
        OpenFoodFactsProductMetadata.currentAllergenDataVersion) {
      return false;
    }
    return [
          metadata.allergenTags,
          metadata.traceTags,
          metadata.ingredientAnalysisTags,
        ].every(_hasValidReviewedProductTags) &&
        metadata.safetyCategories.every(_isValidReviewedSafetyCategory);
  }

  bool _hasValidReviewedProductTags(Iterable<String> tags) {
    if (tags.length > 100) return false;
    for (final tag in tags) {
      try {
        if (CatalogText.requireDisplayText(
              tag,
              field: 'reviewedProductTag',
              maximum: 120,
            ) !=
            tag) {
          return false;
        }
      } on ArgumentError {
        return false;
      }
    }
    return true;
  }

  bool _isValidReviewedSafetyCategory(String category) =>
      _reviewedSafetyCategories.contains(category);
}

const _reviewedSafetyCategories = <String>{
  'alcohol',
  'caffeine',
  'grapefruit',
  'vitamin-k-rich',
};
