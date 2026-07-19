import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/food_allergen_metadata.dart';

/// Bounded, source-derived metadata attached to an Open Food Facts product.
///
/// This value does not make a dietary-safety conclusion. In particular,
/// [allergenDataAvailable] only becomes true after an explicit package review
/// establishes that the supported tag vocabulary is complete enough for the
/// limited no-listed-allergens statement.
final class OpenFoodFactsProductMetadata {
  OpenFoodFactsProductMetadata._({
    required this.sourceGtin,
    required this.allergenTags,
    required this.traceTags,
    required this.ingredientAnalysisTags,
    required this.safetyCategories,
    required this.hasAllergenAndTraceTagArrays,
    required this.canConfirmNoListedAllergens,
    required this.allergenDataAvailable,
  }) : allergenDataVersion = currentAllergenDataVersion;

  /// A const fail-closed value for candidates without remote product metadata.
  const OpenFoodFactsProductMetadata.empty()
    : sourceGtin = null,
      allergenTags = const [],
      traceTags = const [],
      ingredientAnalysisTags = const [],
      safetyCategories = const [],
      hasAllergenAndTraceTagArrays = false,
      canConfirmNoListedAllergens = false,
      allergenDataAvailable = false,
      allergenDataVersion = currentAllergenDataVersion;

  /// The parser semantics used for Open Food Facts allergen metadata.
  static const currentAllergenDataVersion = FoodAllergenMetadata.currentVersion;

  /// Canonical GTIN for the remote product that supplied this metadata.
  ///
  /// This is null only for [empty], which intentionally carries no remote
  /// metadata. Callers must compare it with the reviewed product before
  /// preserving source-derived details.
  final String? sourceGtin;

  final List<String> allergenTags;
  final List<String> traceTags;
  final List<String> ingredientAnalysisTags;
  final List<String> safetyCategories;

  /// Both source arrays were supplied. This alone is not a complete-label
  /// claim: text-search data remains yellow until it is explicitly reviewed.
  final bool hasAllergenAndTraceTagArrays;

  /// Every supplied allergen and trace term is in the local allowlist, so an
  /// explicit package review can safely enable a green result. Unknown terms
  /// remain yellow instead of being silently ignored.
  final bool canConfirmNoListedAllergens;

  /// True only when an explicit package review establishes enough known
  /// metadata for the limited no-listed-allergens statement.
  final bool allergenDataAvailable;
  final int allergenDataVersion;

  /// Strictly parses the tag allowlist shared by barcode and text searches.
  ///
  /// A missing tag array is represented by an empty list. A supplied array
  /// must be bounded and entirely display-safe; otherwise the whole product is
  /// rejected so malformed remote data cannot look safer by being dropped.
  /// Text search intentionally leaves [allergenDataAvailable] false until the
  /// person reviews the visible source details in the local form.
  static OpenFoodFactsProductMetadata? parse(
    Map<String, Object?> product, {
    required String sourceGtin,
  }) {
    if (!_isCanonicalGtin(sourceGtin) || product['code'] != sourceGtin) {
      return null;
    }
    final allergenTags = _parseTags(product['allergens_tags']);
    final traceTags = _parseTags(product['traces_tags']);
    final ingredientAnalysisTags = _parseTags(
      product['ingredients_analysis_tags'],
    );
    final categoryTags = _parseTags(product['categories_tags']);
    if (allergenTags == null ||
        traceTags == null ||
        ingredientAnalysisTags == null ||
        categoryTags == null) {
      return null;
    }
    if ([
          ...allergenTags,
          ...traceTags,
          ...ingredientAnalysisTags,
          ...categoryTags,
        ].fold<int>(0, (count, tag) => count + tag.length) >
        _maximumSourceTagCharacters) {
      return null;
    }
    final hasAllergenAndTraceTagArrays =
        product['allergens_tags'] is List && product['traces_tags'] is List;
    final canConfirmNoListedAllergens =
        hasAllergenAndTraceTagArrays &&
        FoodAllergenMetadata.hasOnlySupportedTerms(allergenTags, traceTags);
    return OpenFoodFactsProductMetadata._(
      sourceGtin: sourceGtin,
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientAnalysisTags,
      safetyCategories: _safetyCategories(categoryTags),
      hasAllergenAndTraceTagArrays: hasAllergenAndTraceTagArrays,
      canConfirmNoListedAllergens: canConfirmNoListedAllergens,
      allergenDataAvailable: false,
    );
  }

  /// Returns source metadata after a person explicitly compared the visible
  /// details against the current package. Unknown terms can never be promoted
  /// to a green result by this action.
  OpenFoodFactsProductMetadata afterExplicitPackageReview() {
    if (!canConfirmNoListedAllergens || allergenDataAvailable) return this;
    return OpenFoodFactsProductMetadata._(
      sourceGtin: sourceGtin,
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientAnalysisTags,
      safetyCategories: safetyCategories,
      hasAllergenAndTraceTagArrays: hasAllergenAndTraceTagArrays,
      canConfirmNoListedAllergens: canConfirmNoListedAllergens,
      allergenDataAvailable: true,
    );
  }

  /// Whether this remote metadata is bound to exactly [gtin].
  ///
  /// Both values must already be canonical, so whitespace or a different
  /// product code cannot become an implicit match.
  bool isForGtin(String gtin) =>
      sourceGtin == gtin &&
      _isCanonicalGtin(sourceGtin) &&
      _isCanonicalGtin(gtin);

  static bool _isCanonicalGtin(String? value) =>
      value != null && value == value.trim() && CatalogText.isValidGtin(value);

  static List<String>? _parseTags(Object? raw) {
    if (raw == null) return const [];
    if (raw is! List || raw.length > 100) return null;
    final normalized = <String>{};
    for (final value in raw) {
      if (value is! String || CatalogText.hasUnsafeText(value)) return null;
      final tag = value.trim().toLowerCase();
      if (tag.isEmpty || tag.runes.length > 120) return null;
      normalized.add(tag);
    }
    return List.unmodifiable(normalized);
  }

  static List<String> _safetyCategories(List<String> productCategories) {
    const categoryMap = <String, String>{
      'en:alcoholic-beverages': 'alcohol',
      'en:grapefruit': 'grapefruit',
      'en:grapefruits': 'grapefruit',
      'en:caffeinated-beverages': 'caffeine',
      'en:vitamin-k-rich-foods': 'vitamin-k-rich',
    };
    final categories = <String>{};
    for (final category in productCategories) {
      final mapped = categoryMap[category];
      if (mapped != null) categories.add(mapped);
    }
    return List.unmodifiable(categories);
  }
}

/// Leaves sufficient headroom for JSON escaping in immutable meal snapshots.
const _maximumSourceTagCharacters = 8 * 1024;
