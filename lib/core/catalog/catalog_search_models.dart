import '../domain/models.dart';
import 'catalog_text.dart';

enum FoodSearchMatch { browse, token, prefix, exact }

/// The two intentionally separate ways a documented plan can offer a local
/// spelling aid. A personal product name is available only for supplements;
/// it never implies an ingredient mapping.
enum PersonalMedicationSearchKind {
  ingredient('ingredient'),
  supplementProduct('supplement_product');

  const PersonalMedicationSearchKind(this.storageValue);

  final String storageValue;
}

class FoodSearchResult {
  const FoodSearchResult({
    required this.food,
    required this.match,
    required this.isFavorite,
    required this.useCount,
    this.lastUsedAt,
    this.lastAmount,
  });

  final Food food;
  final FoodSearchMatch match;
  final bool isFavorite;
  final DateTime? lastUsedAt;
  final int useCount;
  final double? lastAmount;
}

/// A local, identity-only result. It is not a medication instruction or a
/// safety resolution; callers must keep dose, timing, and confirmation user
/// controlled.
class SubstanceSearchResult {
  const SubstanceSearchResult({
    required this.id,
    required this.canonicalName,
    required this.matchedAlias,
    required this.classFlags,
    this.atcCode,
    this.isCarePilotCurated = false,
    this.isBundledRxNormIdentity = false,
  });

  final String id;
  final String canonicalName;
  final String matchedAlias;
  final String? atcCode;
  final Set<String> classFlags;

  /// A source-provided hint that a row belongs to the small, reviewed
  /// CarePilot catalog. Consumers must independently verify the ID, canonical
  /// name, and alias against the immutable SubstanceCatalog before granting
  /// curation.
  final bool isCarePilotCurated;

  /// True only when the repository verified that this row came from the
  /// bundled RxNorm identity catalog. Do not infer this from an identifier:
  /// user or future sources may use the same textual prefix.
  final bool isBundledRxNormIdentity;

  /// A source-specific display hint only; it never carries clinical meaning
  /// into a saved medication.
  bool get isOfflineRxNormIdentity =>
      !isCarePilotCurated && isBundledRxNormIdentity;
}

class FoodBarcodeConflictException implements Exception {
  const FoodBarcodeConflictException({
    required this.barcode,
    required this.existingFood,
  });

  final String barcode;
  final Food existingFood;

  @override
  String toString() =>
      'Duplicate barcode: it already belongs to "${existingFood.name}". Reuse it or update that food explicitly.';
}

/// The bounded local matching contract used by the SQL repository query.
/// Every typed token must match a prefix of at least one indexed term.
class LocalCatalogSearchPlan {
  const LocalCatalogSearchPlan._({
    required this.normalized,
    required this.tokens,
    required this.hasTooManyTokens,
  });

  factory LocalCatalogSearchPlan.fromNormalized(String normalized) {
    final allTokens = CatalogText.searchTokens(normalized);
    final hasTooManyTokens = allTokens.length > CatalogText.maximumSearchTokens;
    return LocalCatalogSearchPlan._(
      normalized: normalized,
      tokens: hasTooManyTokens ? const [] : allTokens,
      hasTooManyTokens: hasTooManyTokens,
    );
  }

  final String normalized;
  final List<String> tokens;
  final bool hasTooManyTokens;

  List<String> get tokenPrefixPatterns =>
      tokens.map(CatalogText.globPrefixPattern).toList(growable: false);

  String get fullPrefixPattern => CatalogText.globPrefixPattern(normalized);

  /// Pure equivalent of the query's token-coverage `HAVING` condition.
  bool hasTokenCoverage(Iterable<String> indexedTerms) => tokens.every(
    (token) => indexedTerms.any((term) => term.startsWith(token)),
  );
}

class CatalogSearchRanking {
  const CatalogSearchRanking._();

  static int foodLimit(int limit) {
    if (limit < 1 || limit > 20) {
      throw ArgumentError.value(limit, 'limit', 'must be between 1 and 20');
    }
    return limit;
  }

  static int substanceLimit(int limit) {
    if (limit < 1 || limit > 12) {
      throw ArgumentError.value(limit, 'limit', 'must be between 1 and 12');
    }
    return limit;
  }

  /// Personal medication names are rendered directly in the entry dialog.
  /// Keep that result set deliberately small even when a device has a long
  /// documented history.
  static int personalMedicationNameLimit(int limit) {
    if (limit < 1 || limit > 6) {
      throw ArgumentError.value(limit, 'limit', 'must be between 1 and 6');
    }
    return limit;
  }

  /// Stable ranking keeps the same query predictable across app launches.
  static List<FoodSearchResult> rankFoods(
    Iterable<FoodSearchResult> values, {
    required int limit,
  }) {
    final byId = <String, FoodSearchResult>{};
    for (final value in values) {
      final existing = byId[value.food.id];
      if (existing == null || _compare(value, existing) < 0) {
        byId[value.food.id] = value;
      }
    }
    final result = byId.values.toList(growable: false)..sort(_compare);
    return result.take(foodLimit(limit)).toList(growable: false);
  }

  static int _compare(FoodSearchResult left, FoodSearchResult right) {
    final match = right.match.index.compareTo(left.match.index);
    if (match != 0) return match;
    final favorite = (right.isFavorite ? 1 : 0).compareTo(
      left.isFavorite ? 1 : 0,
    );
    if (favorite != 0) return favorite;
    final recent = _compareNullableDateDescending(
      left.lastUsedAt,
      right.lastUsedAt,
    );
    if (recent != 0) return recent;
    final useCount = right.useCount.compareTo(left.useCount);
    if (useCount != 0) return useCount;
    final name = CatalogText.normalizeSearchTerm(
      left.food.name,
    ).compareTo(CatalogText.normalizeSearchTerm(right.food.name));
    if (name != 0) return name;
    return left.food.id.compareTo(right.food.id);
  }

  static int _compareNullableDateDescending(DateTime? left, DateTime? right) {
    if (left == null && right == null) return 0;
    if (left == null) return 1;
    if (right == null) return -1;
    return right.compareTo(left);
  }
}
