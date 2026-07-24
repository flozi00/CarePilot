import '../catalog/catalog_text.dart';

/// A serving label and numeric amount copied from one product source.
///
/// The label stays verbatim (apart from surrounding whitespace) so callers can
/// show what the package actually says. This is metadata only: it cannot by
/// itself be used to scale a grams-based meal record.
final class FoodServingSourceMetadata {
  const FoodServingSourceMetadata._({
    required this.label,
    required this.quantity,
  });

  static const maximumLabelRunes = 80;
  static const maximumQuantity = 5000.0;

  final String label;
  final double quantity;

  /// Returns bounded source metadata only when both source fields are present
  /// and plausible. A label-only or number-only value cannot become a
  /// shortcut.
  static FoodServingSourceMetadata? tryCreate({
    required String? label,
    required double? quantity,
  }) {
    if (label == null || quantity == null) return null;
    final normalizedLabel = label.trim();
    if (normalizedLabel.isEmpty ||
        normalizedLabel.runes.length > maximumLabelRunes ||
        CatalogText.hasUnsafeText(normalizedLabel) ||
        !quantity.isFinite ||
        quantity <= 0 ||
        quantity > maximumQuantity) {
      return null;
    }
    return FoodServingSourceMetadata._(
      label: normalizedLabel,
      quantity: quantity,
    );
  }
}

/// A source-backed serving shortcut that can safely scale a grams-based meal.
///
/// It requires exactly one explicit gram amount in the source label, matching
/// the source's numeric amount. Millilitre servings and generic household
/// labels remain metadata, never an implicit grams conversion.
final class FoodServingPreset {
  const FoodServingPreset._({required this.label, required this.quantity});

  final String label;
  final double quantity;

  static FoodServingPreset? tryCreate({
    required String? label,
    required double? quantity,
  }) {
    final metadata = FoodServingSourceMetadata.tryCreate(
      label: label,
      quantity: quantity,
    );
    if (metadata == null) return null;
    final servingLabel = _servingLabelContent(metadata.label);
    final quantities = _metricQuantity
        .allMatches(servingLabel)
        .map((match) => _parseQuantity(match.group(1)))
        .whereType<double>()
        .toList(growable: false);
    if (quantities.length != 1 ||
        !_isGramQuantity(servingLabel) ||
        !_hasRecognizableServingContext(servingLabel) ||
        !_sameQuantity(quantities.single, metadata.quantity)) {
      return null;
    }
    return FoodServingPreset._(
      label: metadata.label,
      quantity: metadata.quantity,
    );
  }
}

/// Extracts one explicit serving amount from German or English label text.
///
/// Only labelled serving lines with exactly one printed gram amount qualify.
/// In particular, millilitres, `1 slice`, and `1 cup` never receive an
/// invented conversion to grams.
final class FoodServingPresetParser {
  const FoodServingPresetParser();

  FoodServingPreset? parse(String input) {
    final presets = <FoodServingPreset>[];
    for (final line
        in input
            .replaceAll('\r', '\n')
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .take(200)) {
      final match = _servingPrefix.firstMatch(line.toLowerCase());
      if (match == null) continue;
      final normalizedLabel = match.group(1);
      if (normalizedLabel == null) continue;
      final label = line.substring(line.length - normalizedLabel.length).trim();
      if (label.isEmpty) continue;
      final quantities = _metricQuantity
          .allMatches(label)
          .map((match) => _parseQuantity(match.group(1)))
          .whereType<double>()
          .toList(growable: false);
      if (quantities.length != 1 || !_isGramQuantity(label)) continue;
      final preset = FoodServingPreset.tryCreate(
        label: label,
        quantity: quantities.single,
      );
      if (preset != null) presets.add(preset);
    }
    return presets.length == 1 ? presets.single : null;
  }
}

final _metricQuantity = RegExp(
  r'(?<![\p{L}\p{N}.,+\-])([-+]?\d+(?:[.,eE]\d*)*)\s*(?:g|gram(?:s)?|gramm(?:e|en)?|ml|milliliter(?:s)?|millilitre(?:s)?)\b',
  caseSensitive: false,
  unicode: true,
);

final _gramQuantity = RegExp(
  r'(?<![\p{L}\p{N}.,+\-])([-+]?\d+(?:[.,eE]\d*)*)\s*(?:g|gram(?:s)?|gramm(?:e|en)?)\b',
  caseSensitive: false,
  unicode: true,
);

bool _isGramQuantity(String label) => _gramQuantity.hasMatch(label);

String _servingLabelContent(String label) {
  final match = _servingPrefix.firstMatch(label.toLowerCase());
  final normalizedContent = match?.group(1);
  return normalizedContent == null
      ? label
      : label.substring(label.length - normalizedContent.length).trim();
}

/// A shortcut must be an explicit gram serving rather than a nutrition fact.
/// The accepted forms are deliberately narrow: a bare amount, a quantity per
/// serving/portion, or a named household measure with its printed gram value.
/// Anything else remains readable source metadata but cannot change a meal.
bool _hasRecognizableServingContext(String label) =>
    _bareGramServing.hasMatch(label) ||
    _perServingQuantity.hasMatch(label) ||
    _householdMeasureServing.hasMatch(label);

final _bareGramServing = RegExp(
  r'^\s*\d{1,4}(?:[.,]\d+)?\s*(?:g|gram(?:s)?|gramm(?:e|en)?)\s*$',
  caseSensitive: false,
  unicode: true,
);

final _servingPrefix = RegExp(
  r'^\s*(?:serving(?:\s+(?:size|portion))?|(?:per\s+)?serving|portion(?:\s+size)?|portionsgröße|portionsgroesse|portionsangabe|(?:je\s+)?portion)\b\s*(?::|-|–)?\s*(.+?)\s*$',
  unicode: true,
);

final _perServingQuantity = RegExp(
  r'^\s*\d{1,4}(?:[.,]\d+)?\s*(?:g|gram(?:s)?|gramm(?:e|en)?)\s*(?:(?:/\s*(?:1\s+)?|\s+(?:per|pro|je)\s+)(?:serving|portion))\s*$',
  caseSensitive: false,
  unicode: true,
);

final _householdMeasureServing = RegExp(
  r'^\s*\d{1,4}(?:[.,]\d+)?\s+(?:(?:\p{L}+(?:[-\s]\p{L}+)?\s+){0,3})(?:bar|bars|becher|beutel|biscuit|biscuits|bottle|bottles|can|cans|capsule|capsules|cracker|crackers|cup|cups|dose|dosen|esslöffel|essloeffel|flasche|flaschen|kapsel|kapseln|keks|kekse|packung|packungen|packet|packets|piece|pieces|portion|portionen|portions|riegel|sachet|sachets|scheibe|scheiben|scoop|scoops|serving|servings|slice|slices|stueck|stück|tablette|tabletten|tablespoon|tablespoons|tasse|tassen|teaspoon|teaspoons|teelöffel|teeloeffel)(?:\s*\(\s*\d{1,4}(?:[.,]\d+)?\s*(?:g|gram(?:s)?|gramm(?:e|en)?)\s*\)|\s*[:=–-]\s*\d{1,4}(?:[.,]\d+)?\s*(?:g|gram(?:s)?|gramm(?:e|en)?)|\s+\d{1,4}(?:[.,]\d+)?\s*(?:g|gram(?:s)?|gramm(?:e|en)?))\s*$',
  caseSensitive: false,
  unicode: true,
);

double? _parseQuantity(String? value) {
  final rawQuantity = value ?? '';
  if (!_isUnambiguousDecimal(rawQuantity)) return null;
  final quantity = double.tryParse(rawQuantity.replaceAll(',', '.'));
  return quantity != null && quantity.isFinite ? quantity : null;
}

bool _isUnambiguousDecimal(String value) =>
    RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(value) &&
    !RegExp(r'^\d{1,4}[.,]\d{3}$').hasMatch(value);

bool _sameQuantity(double left, double right) =>
    (left - right).abs() < 0.000001;
