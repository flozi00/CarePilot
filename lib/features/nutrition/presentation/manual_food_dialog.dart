import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/nutrition_label_parser.dart';

class ManualFoodDialog extends ConsumerStatefulWidget {
  const ManualFoodDialog({
    this.initialBarcode,
    this.initialDraft,
    this.source,
    this.confidence,
    this.disclosure,
    super.key,
  });

  final String? initialBarcode;
  final NutritionLabelDraft? initialDraft;

  /// Source persisted for a reviewed non-label suggestion. Omit it for the
  /// normal manual-label flow.
  final String? source;

  /// Confidence persisted with [source]. It defaults to a manufacturer label.
  final DataConfidence? confidence;

  /// Provenance and limitations shown before saving a non-label suggestion.
  final String? disclosure;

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
  late final Map<NutrientType, TextEditingController> _micronutrients;
  var _reviewedCurrentValues = false;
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
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _name,
                      maxLength: 200,
                      decoration: InputDecoration(
                        labelText: l10n.manualFoodProductName,
                        helperText: l10n.manualFoodNameHelper,
                      ),
                      onChanged: _invalidateReview,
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
                      onChanged: _invalidateReview,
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
            onPressed: _saving || !_reviewedCurrentValues ? null : _save,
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

  List<String> get _reportedPackageDetails {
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

  DataConfidence get _confidence =>
      widget.confidence ?? DataConfidence.manufacturer;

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
    if (_reviewedCurrentValues) {
      setState(() => _reviewedCurrentValues = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_reviewedCurrentValues) return;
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
    final food = Food(
      id: const Uuid().v7(),
      name: _name.text.trim(),
      barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
      energyKcal: energy,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
      fiberG: fiber,
      confidence: _confidence,
      source: _source(l10n),
      micronutrients: micronutrients,
      servingSize: widget.initialDraft?.servingSize,
      servingQuantity: widget.initialDraft?.servingQuantity,
      nutriScoreGrade: widget.initialDraft?.nutriScoreGrade,
    );
    try {
      await ref.read(carePilotControllerProvider.notifier).saveFood(food);
      if (mounted) Navigator.pop(context, food);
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

  bool _isDuplicateBarcodeError(Object error) =>
      error.toString().toLowerCase().contains('duplicate barcode');
}
