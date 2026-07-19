import '../catalog/catalog_text.dart';
import 'medication_entry_validation.dart';
import 'substance_catalog.dart';

/// Small on-device label-strength templates for common entries.
///
/// A template captures only a product label's stated strength and dosage form.
/// It is deliberately not a prescription, dose, schedule, food, or safety
/// recommendation. Every ingredient must resolve through the immutable local
/// [SubstanceCatalog] before a template is available to the UI.
class MedicationPresetCatalog {
  const MedicationPresetCatalog._();

  static final _identifierPattern = RegExp(r'^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$');

  /// Units the current medication-entry UI can safely write without asking a
  /// person to choose a free-text unit. Keeping templates on this list means a
  /// selected template can never create an unsaveable ingredient row.
  static const entryUnits = <String>[
    'mg',
    'g',
    'kg',
    'µg',
    'ng',
    'mL',
    'L',
    'IU',
    'U',
    'mmol',
    'mEq',
    '%',
    'tablet',
    'capsule',
    'drop',
    'puff',
    'spray',
    'patch',
    'sachet',
    'dose',
  ];

  static const _definitions = <MedicationPresetDefinition>[
    MedicationPresetDefinition(
      id: 'sertraline-50-mg-tablet',
      label: 'Sertraline 50 mg tablet',
      productName: 'Sertraline 50 mg',
      dosageForm: 'tablet',
      isSupplement: false,
      ingredients: [
        MedicationPresetIngredient(
          substanceId: 'sertraline',
          alias: 'sertraline',
          amount: 50,
          unit: 'mg',
        ),
      ],
    ),
    MedicationPresetDefinition(
      id: 'magnesium-300-mg-capsule',
      label: 'Magnesium 300 mg capsule',
      productName: 'Magnesium 300 mg',
      dosageForm: 'capsule',
      isSupplement: true,
      ingredients: [
        MedicationPresetIngredient(
          substanceId: 'magnesium',
          alias: 'magnesium',
          amount: 300,
          unit: 'mg',
        ),
      ],
    ),
  ];

  /// Validated templates exposed to the entry UI.
  ///
  /// Invalid or duplicate definitions are omitted rather than guessed at.
  static final presets = _validatedDefinitions(_definitions);

  /// Resolves an exact preset identifier after re-validating the definition.
  ///
  /// There is intentionally no fuzzy matching for preset IDs or aliases.
  static MedicationPresetDefinition? resolve(String id) {
    if (!_isValidId(id)) return null;
    for (final preset in presets) {
      if (preset.id == id && isValid(preset)) return preset;
    }
    return null;
  }

  /// Returns an exact, curated ingredient identity for [ingredient].
  ///
  /// Callers must use this result instead of trusting catalog-like metadata
  /// stored on a template definition.
  static SubstanceDefinition? resolveIngredient(
    MedicationPresetIngredient ingredient,
  ) {
    if (!_isValidIngredient(ingredient)) return null;
    final resolved = SubstanceCatalog.resolve(ingredient.alias);
    if (resolved == null || resolved.id != ingredient.substanceId) {
      return null;
    }
    final normalizedAlias = SubstanceCatalog.normalizeLoose(ingredient.alias);
    return resolved.normalizedAliases.contains(normalizedAlias)
        ? resolved
        : null;
  }

  /// Validates a single definition independently of the bundled list.
  ///
  /// This is public to make the catalog's fail-closed contract testable when
  /// new static templates are added.
  static bool isValid(MedicationPresetDefinition preset) {
    if (!_isValidId(preset.id) ||
        !_isValidDisplayText(
          preset.label,
          maximumLength: MedicationEntryValidator.maximumNameLength,
        ) ||
        !_isValidDisplayText(
          preset.productName,
          maximumLength: MedicationEntryValidator.maximumNameLength,
        ) ||
        !_isValidDisplayText(
          preset.dosageForm,
          maximumLength: MedicationEntryValidator.maximumDosageFormLength,
        ) ||
        preset.ingredients.isEmpty ||
        preset.ingredients.length >
            MedicationEntryValidator.maximumIngredients) {
      return false;
    }

    final substanceIds = <String>{};
    for (final ingredient in preset.ingredients) {
      final resolved = resolveIngredient(ingredient);
      if (resolved == null || !substanceIds.add(resolved.id)) return false;
    }
    return true;
  }

  static List<MedicationPresetDefinition> _validatedDefinitions(
    Iterable<MedicationPresetDefinition> definitions,
  ) {
    final candidates = List<MedicationPresetDefinition>.unmodifiable(
      definitions,
    );
    final duplicateIds = <String>{};
    final seenIds = <String>{};
    for (final preset in candidates) {
      if (!seenIds.add(preset.id)) duplicateIds.add(preset.id);
    }
    return List<MedicationPresetDefinition>.unmodifiable([
      for (final preset in candidates)
        if (!duplicateIds.contains(preset.id) && isValid(preset)) preset,
    ]);
  }

  static bool _isValidIngredient(MedicationPresetIngredient ingredient) =>
      _isValidId(ingredient.substanceId) &&
      _isValidDisplayText(
        ingredient.alias,
        maximumLength: MedicationEntryValidator.maximumIngredientNameLength,
      ) &&
      ingredient.amount.isFinite &&
      ingredient.amount > 0 &&
      ingredient.amount <= MedicationEntryValidator.maximumAmount &&
      entryUnits.contains(ingredient.unit);

  static bool _isValidId(String value) =>
      value == value.trim() &&
      value.length <= 64 &&
      _identifierPattern.hasMatch(value);

  static bool _isValidDisplayText(String value, {required int maximumLength}) =>
      value == value.trim() &&
      value.isNotEmpty &&
      value.length <= maximumLength &&
      !CatalogText.hasUnsafeText(value);
}

class MedicationPresetDefinition {
  const MedicationPresetDefinition({
    required this.id,
    required this.label,
    required this.productName,
    required this.dosageForm,
    required this.isSupplement,
    required this.ingredients,
  });

  final String id;
  final String label;
  final String productName;
  final String dosageForm;
  final bool isSupplement;
  final List<MedicationPresetIngredient> ingredients;
}

class MedicationPresetIngredient {
  const MedicationPresetIngredient({
    required this.substanceId,
    required this.alias,
    required this.amount,
    required this.unit,
  });

  /// The expected immutable [SubstanceCatalog] entry ID.
  final String substanceId;

  /// A known exact alias of [substanceId], displayed as the ingredient name.
  final String alias;
  final double amount;
  final String unit;
}
