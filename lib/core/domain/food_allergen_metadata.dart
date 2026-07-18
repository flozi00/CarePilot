/// Shared invariants for the limited "no listed allergens" food verdict.
///
/// A complete result still requires a reviewed product label. This vocabulary
/// only prevents an unknown taxonomy value from being treated as a supported
/// absence claim after data is restored or supplied through another code path.
final class FoodAllergenMetadata {
  FoodAllergenMetadata._();

  /// Version 3 requires the durable package-review acknowledgement below.
  static const currentVersion = 3;

  /// Stable local provenance for metadata a person reviewed against a package.
  /// This is intentionally not localized because it is persisted. Both barcode
  /// and text-search candidates pass through the same visible review form.
  static const reviewedOpenFoodFactsSource = 'Open Food Facts (user-reviewed)';

  /// Backwards-compatible name retained for existing callers.
  static const reviewedOpenFoodFactsTextSearchSource =
      reviewedOpenFoodFactsSource;

  static const _legacyReviewedOpenFoodFactsTextSearchSource =
      'Open Food Facts text search (user-reviewed)';

  static bool hasValidExplicitReviewMarker({
    required String source,
    required int version,
    required bool explicitlyReviewed,
  }) =>
      explicitlyReviewed &&
      version == currentVersion &&
      (source == reviewedOpenFoodFactsSource ||
          source == _legacyReviewedOpenFoodFactsTextSearchSource);

  static bool canReportNoListedAllergens({
    required String source,
    required int version,
    required bool explicitlyReviewed,
    required bool sourceArraysComplete,
    required Iterable<String> allergenTags,
    required Iterable<String> traceTags,
  }) =>
      hasValidExplicitReviewMarker(
        source: source,
        version: version,
        explicitlyReviewed: explicitlyReviewed,
      ) &&
      sourceArraysComplete &&
      hasOnlySupportedTerms(allergenTags, traceTags);

  static bool hasOnlySupportedTerms(
    Iterable<String> allergenTags,
    Iterable<String> traceTags,
  ) => allergenTags.followedBy(traceTags).every(_isSupportedTerm);

  static bool _isSupportedTerm(String tag) {
    final term = tag.replaceFirst(RegExp(r'^[a-z]{2}:'), '');
    return _supportedTerms.contains(term);
  }
}

/// EU FIC allergen groups plus the vocabulary understood by the local safety
/// screener. This is deliberately an allowlist for a green result, not a
/// classifier for arbitrary community-entered taxonomy values.
const _supportedTerms = <String>{
  'gluten',
  'wheat',
  'weizen',
  'barley',
  'gerste',
  'rye',
  'roggen',
  'spelt',
  'dinkel',
  'milk',
  'milch',
  'lait',
  'lactose',
  'laktose',
  'peanut',
  'peanuts',
  'erdnuss',
  'erdnusse',
  'tree-nut',
  'tree-nuts',
  'nut',
  'nuts',
  'nuss',
  'nuesse',
  'soya',
  'soy',
  'soybean',
  'soybeans',
  'soja',
  'egg',
  'eggs',
  'ei',
  'eier',
  'fish',
  'fisch',
  'crustacean',
  'crustaceans',
  'krebstier',
  'krebstiere',
  'mollusc',
  'molluscs',
  'mollusk',
  'mollusks',
  'sesame',
  'sesam',
  'celery',
  'sellerie',
  'mustard',
  'senf',
  'lupin',
  'lupine',
  'sulphites',
  'sulfites',
};
