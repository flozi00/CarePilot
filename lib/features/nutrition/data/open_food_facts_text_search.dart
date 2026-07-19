import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/catalog/catalog_text.dart';
import '../../../core/catalog/external_catalog_http.dart';
import '../../../core/domain/food_allergen_metadata.dart';
import '../../../core/domain/food_serving_preset.dart';
import '../../../core/domain/models.dart';
import '../../../core/storage/carepilot_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/nutrition_label_parser.dart';
import 'open_food_facts_product_metadata.dart';
import '../presentation/manual_food_dialog.dart';

part 'open_food_facts_catalog.dart';
part '../presentation/reviewed_open_food_facts_dialog.dart';

/// An ephemeral, non-serializable capability for one Open Food Facts
/// candidate that has not yet passed the visible package-review confirmation.
///
/// The private constructor is reachable only by the live response parsers in
/// this library. Public candidate constructors and static parsing helpers
/// deliberately carry no receipt, so a caller cannot turn a hand-built
/// [Food] (or a parsed backup/map) into a reviewed save. The manual review
/// dialog can convert it to [OpenFoodFactsReviewReceipt] only after its two
/// explicit confirmation controls and unchanged-identity checks succeed.
final class _OpenFoodFactsReviewCandidateReceipt {
  _OpenFoodFactsReviewCandidateReceipt._({
    required String candidateFingerprint,
  }) : _candidateFingerprint = candidateFingerprint;

  final String _candidateFingerprint;
  var _confirmationIssued = false;

  /// Produces the repository-accepted receipt for this exact reviewed food.
  /// The dialog invokes this only after the person confirms both the current
  /// package and visible source metadata. A mismatch remains conservative and
  /// does not consume the candidate, so correcting an edited field can still
  /// be reviewed in the same dialog.
  OpenFoodFactsReviewReceipt? _confirmFor(Food food) {
    if (_confirmationIssued ||
        _candidateFingerprint != _foodFingerprint(food)) {
      return null;
    }
    _confirmationIssued = true;
    return OpenFoodFactsReviewReceipt._(
      candidateFingerprint: _candidateFingerprint,
      nonce: OpenFoodFactsReviewReceipt._newNonce(),
    );
  }

  static _OpenFoodFactsReviewCandidateReceipt _forCandidate({
    required String name,
    required String barcode,
    required double energyKcal,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required double fiberG,
    required List<String> allergenTags,
    required List<String> traceTags,
    required List<String> ingredientAnalysisTags,
    required List<String> safetyCategories,
    required bool sourceArraysComplete,
    required String? servingSize,
    required double? servingQuantity,
    required String? nutriScoreGrade,
  }) => _OpenFoodFactsReviewCandidateReceipt._(
    candidateFingerprint: _reviewFingerprint(
      name: name,
      barcode: barcode,
      energyKcal: energyKcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      fiberG: fiberG,
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientAnalysisTags,
      safetyCategories: safetyCategories,
      confidence: DataConfidence.community,
      source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
      allergenDataAvailable: true,
      allergenDataVersion: FoodAllergenMetadata.currentVersion,
      allergenDataExplicitlyReviewed: true,
      sourceArraysComplete: sourceArraysComplete,
      reviewedProductGtin: barcode,
      servingSize: servingSize,
      servingQuantity: servingQuantity,
      nutriScoreGrade: nutriScoreGrade,
    ),
  );

  static String _reviewFingerprint({
    required String name,
    required String barcode,
    required double energyKcal,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required double fiberG,
    required Iterable<String> allergenTags,
    required Iterable<String> traceTags,
    required Iterable<String> ingredientAnalysisTags,
    required Iterable<String> safetyCategories,
    required DataConfidence confidence,
    required String source,
    required bool allergenDataAvailable,
    required int allergenDataVersion,
    required bool allergenDataExplicitlyReviewed,
    required bool sourceArraysComplete,
    required String? reviewedProductGtin,
    required String? servingSize,
    required double? servingQuantity,
    required String? nutriScoreGrade,
  }) => jsonEncode({
    'name': name,
    'barcode': barcode,
    'energyKcal': _number(energyKcal),
    'proteinG': _number(proteinG),
    'carbsG': _number(carbsG),
    'fatG': _number(fatG),
    'fiberG': _number(fiberG),
    'confidence': confidence.name,
    'source': source,
    'allergenTags': _sorted(allergenTags),
    'traceTags': _sorted(traceTags),
    'ingredientAnalysisTags': _sorted(ingredientAnalysisTags),
    'safetyCategories': _sorted(safetyCategories),
    'allergenDataAvailable': allergenDataAvailable,
    'allergenDataVersion': allergenDataVersion,
    'allergenDataExplicitlyReviewed': allergenDataExplicitlyReviewed,
    'allergenDataSourceArraysComplete': sourceArraysComplete,
    'reviewedProductGtin': reviewedProductGtin,
    'servingSize': servingSize,
    'servingQuantity': servingQuantity == null
        ? null
        : _number(servingQuantity),
    'nutriScoreGrade': nutriScoreGrade,
  });

  static String _foodFingerprint(Food food) => _reviewFingerprint(
    name: food.name,
    barcode: food.barcode ?? '',
    energyKcal: food.energyKcal,
    proteinG: food.proteinG,
    carbsG: food.carbsG,
    fatG: food.fatG,
    fiberG: food.fiberG,
    allergenTags: food.allergenTags,
    traceTags: food.traceTags,
    ingredientAnalysisTags: food.ingredientAnalysisTags,
    safetyCategories: food.safetyCategories,
    confidence: food.confidence,
    source: food.source,
    allergenDataAvailable: food.allergenDataAvailable,
    allergenDataVersion: food.allergenDataVersion,
    allergenDataExplicitlyReviewed: food.allergenDataExplicitlyReviewed,
    sourceArraysComplete: food.allergenDataSourceArraysComplete,
    reviewedProductGtin: food.reviewedProductGtin,
    servingSize: food.servingSize,
    servingQuantity: food.servingQuantity,
    nutriScoreGrade: food.nutriScoreGrade,
  );

  static List<String> _sorted(Iterable<String> values) {
    final normalized = values.toSet().toList()..sort();
    return normalized;
  }

  static String _number(double value) => value == 0 ? '0' : value.toString();
}

/// The one-shot capability accepted by the controller and repository. It has
/// no public constructor, JSON form, or conversion from [Food] fields.
final class OpenFoodFactsReviewReceipt {
  OpenFoodFactsReviewReceipt._({
    required String candidateFingerprint,
    required String nonce,
  }) : _candidateFingerprint = candidateFingerprint,
       _nonce = nonce;

  final String _candidateFingerprint;
  final String _nonce;
  var _reserved = false;
  var _consumed = false;

  /// Reserves this capability for the exact reviewed food. The repository
  /// commits the reservation only after its write succeeds, so a transient
  /// storage failure can be retried without widening the authority boundary.
  bool reserveFor(Food food) {
    if (_reserved || _consumed || _nonce.isEmpty ||
        _candidateFingerprint !=
            _OpenFoodFactsReviewCandidateReceipt._foodFingerprint(food)) {
      return false;
    }
    _reserved = true;
    return true;
  }

  /// Lets the repository-owned sidecar write verify that the same receipt is
  /// still reserved for this unchanged food. It exposes no candidate data and
  /// cannot issue or reset a receipt.
  bool isReservedFor(Food food) =>
      _reserved &&
      !_consumed &&
      _nonce.isNotEmpty &&
      _candidateFingerprint ==
          _OpenFoodFactsReviewCandidateReceipt._foodFingerprint(food);

  void commitReservation() {
    if (!_reserved) {
      throw StateError('Open Food Facts review receipt was not reserved');
    }
    _reserved = false;
    _consumed = true;
  }

  void releaseReservation() {
    if (_reserved && !_consumed) _reserved = false;
  }

  static String _newNonce() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

/// A transient product candidate from an explicit Open Food Facts text search.
///
/// This type deliberately is not a [Food] record. Its values can prefill an
/// editable local entry, but it has no reviewed-save capability and never
/// establishes package, allergen, or dietary-safety authority.
class OpenFoodFactsTextSearchCandidate {
  const OpenFoodFactsTextSearchCandidate({
    required this.productCode,
    required this.name,
    required this.nutritionPer100g,
    this.brand,
    this.servingSize,
    this.servingQuantity,
    this.nutriScoreGrade,
    this.source = sourceDisclosure,
    this.regionDisclosure = defaultRegionDisclosure,
    this.uncertaintyNote = defaultUncertaintyNote,
    this.lookupRationale = searchEndpointRationale,
    this.requiresExplicitConfirmation = true,
    this.productMetadata = const OpenFoodFactsProductMetadata.empty(),
  });

  /// The provider shown alongside every result.
  static const sourceDisclosure = 'Open Food Facts (community-contributed)';

  /// The provider is global, so a product's label can differ by market.
  static const defaultRegionDisclosure =
      'Open Food Facts is a global community database; product labels and '
      'availability can vary by country or region.';

  /// A data-quality disclosure, not food-safety advice.
  static const defaultUncertaintyNote =
      'Community-contributed values can be incomplete or outdated. Verify the '
      'current package label before saving.';

  /// Why this client is intentionally submit-only instead of type-ahead.
  static const searchEndpointRationale =
      'This uses the Open Food Facts Search-a-licious endpoint only after a '
      'deliberate user action. Search terms are sent in a POST body, and this '
      'rate-limited endpoint is not suitable for type-ahead search.';

  @Deprecated('Use searchEndpointRationale instead.')
  static const legacyEndpointRationale = searchEndpointRationale;

  final String productCode;
  final String name;
  final String? brand;

  /// Untrusted source context. It must not be retained as reviewed authority.
  final String? servingSize;
  final double? servingQuantity;
  final String? nutriScoreGrade;
  final OpenFoodFactsPer100gNutrition nutritionPer100g;
  final OpenFoodFactsProductMetadata productMetadata;

  /// Convenience accessors mirror [Food]'s persisted metadata fields.
  List<String> get allergenTags => productMetadata.allergenTags;
  List<String> get traceTags => productMetadata.traceTags;
  List<String> get ingredientAnalysisTags =>
      productMetadata.ingredientAnalysisTags;
  List<String> get safetyCategories => productMetadata.safetyCategories;
  bool get allergenDataAvailable => productMetadata.allergenDataAvailable;
  int get allergenDataVersion => productMetadata.allergenDataVersion;

  final String source;
  final String regionDisclosure;
  final String uncertaintyNote;
  final String lookupRationale;
  final bool requiresExplicitConfirmation;
}

/// Nutrients reported by the remote source for 100 g only.
///
/// A null value means the provider did not supply that nutrient. It never means
/// zero and callers must not infer missing values.
class OpenFoodFactsPer100gNutrition {
  const OpenFoodFactsPer100gNutrition({
    this.energyKcal,
    this.proteinG,
    this.carbsG,
    this.fatG,
    this.fiberG,
  });

  final double? energyKcal;
  final double? proteinG;
  final double? carbsG;
  final double? fatG;
  final double? fiberG;

  bool get hasReportedValue => [
    energyKcal,
    proteinG,
    carbsG,
    fatG,
    fiberG,
  ].any((value) => value != null);
}

/// Controller-facing contract for one consent-gated Open Food Facts lookup.
///
/// The concrete HTTP requester is private to CarePilot's controller library,
/// so every production request receives the controller-issued request gate.
/// Tests can inject an in-memory implementation without gaining a network
/// requester.
abstract interface class OpenFoodFactsTextSearchTransport {
  Future<List<OpenFoodFactsTextSearchCandidate>> searchExplicitly(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  });
}

/// Private parser implementation shared by public parser utilities and the
/// controller-only transport. It never sends a request.
class _OpenFoodFactsTextSearchParser {
  _OpenFoodFactsTextSearchParser._();

  static const maximumResults = 5;

  static const _defaultResponseLimit = 512 * 1024;
  static const _defaultIdleTimeout = Duration(seconds: 10);
  static const _totalTimeoutMessage =
      'Open Food Facts text search exceeded its total time limit';
  static const _maximumQueryTerms = CatalogText.maximumSearchTokens;
  static final _queryWordRune = RegExp(
    r'^[\p{L}\p{N}\p{M}]$',
    unicode: true,
  );
  static final _queryLetterOrDigitRune = RegExp(
    r'^[\p{L}\p{N}]$',
    unicode: true,
  );
  static final _providerQuerySyntax = RegExp(
    r'["\\*?:!|<>\[\]{}()^~`=]',
  );
  static final _providerBooleanSyntax = RegExp(r'&&');
  /// Canonicalizes one short product phrase before it crosses the network.
  ///
  /// Search-a-licious accepts Lucene query syntax. User text therefore never
  /// retains query punctuation: only letters, numbers, and combining marks
  /// survive, while ordinary separators (for example `-`, `&`, `,`, and `.`)
  /// become one space. Explicit provider syntax is rejected instead of being
  /// silently repurposed as a product search. The private controller
  /// transport quotes only remaining logical keywords, so they remain literal
  /// product text without changing a multi-word product search into an exact
  /// phrase.
  static String normalizeQuery(String query) {
    if (CatalogText.hasUnsafeText(query)) {
      throw const FormatException('The search query contains unsafe text');
    }
    final trimmed = query.trim();
    final length = trimmed.runes.length;
    if (length < 2 || length > 80) {
      throw const FormatException(
        'The search query must contain 2-80 characters',
      );
    }
    if (_providerQuerySyntax.hasMatch(trimmed) ||
        _providerBooleanSyntax.hasMatch(trimmed)) {
      throw const FormatException(
        'The search query contains unsupported search syntax',
      );
    }

    final canonical = StringBuffer();
    var needsSeparator = false;
    var hasLetterOrDigit = false;
    for (final codePoint in trimmed.runes) {
      final character = String.fromCharCode(codePoint);
      if (_queryWordRune.hasMatch(character)) {
        if (needsSeparator && canonical.isNotEmpty) canonical.write(' ');
        canonical.write(character);
        needsSeparator = false;
        hasLetterOrDigit =
            hasLetterOrDigit || _queryLetterOrDigitRune.hasMatch(character);
      } else if (canonical.isNotEmpty) {
        needsSeparator = true;
      }
    }
    final normalized = canonical.toString();
    final terms = normalized.split(' ');
    if (!hasLetterOrDigit ||
        normalized.runes.length < 2 ||
        terms.length > _maximumQueryTerms) {
      throw const FormatException(
        'The search query must contain a short product phrase',
      );
    }
    return normalized;
  }

  /// Parses the provider's constrained JSON envelope into untrusted candidates.
  ///
  /// Invalid JSON and envelopes are reported distinctly so callers cannot
  /// mistake provider-contract drift for an ordinary empty search. A malformed
  /// individual hit is skipped when another hit has the documented structure;
  /// a nonempty response containing only malformed hits is still rejected.
  /// Values with invalid contents cannot become a reviewable candidate.
  static List<OpenFoodFactsTextSearchCandidate> parseResponse(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const FormatException('Invalid Open Food Facts response JSON');
    }
    final envelope = _stringObjectMap(decoded);
    if (envelope == null) {
      throw const FormatException('Invalid Open Food Facts response envelope');
    }
    final hits = envelope['hits'];
    if (hits is! List || hits.length > maximumResults) {
      throw const FormatException('Invalid Open Food Facts response results');
    }

    final candidates = <OpenFoodFactsTextSearchCandidate>[];
    var hasStructurallyValidHit = false;
    for (final rawHit in hits) {
      final hit = _stringObjectMap(rawHit);
      if (hit == null) {
        continue;
      }
      Map<String, Object?> product;
      try {
        product = _productFromSearchHit(hit);
      } on FormatException {
        continue;
      }
      hasStructurallyValidHit = true;
      final candidate = parseProduct(product);
      if (candidate != null) candidates.add(candidate);
    }
    if (hits.isNotEmpty && !hasStructurallyValidHit) {
      throw const FormatException('Invalid Open Food Facts search result');
    }
    return List.unmodifiable(candidates);
  }

  /// Parses the fixed allowlist: product identity, nutrition, bounded
  /// source-derived safety metadata, and a paired source serving.
  /// Nothing from the remote product beyond that allowlist is exposed.
  static OpenFoodFactsTextSearchCandidate? parseProduct(
    Map<String, Object?> product,
  ) {
    final gtin = _requiredGtin(product['code']);
    if (gtin == null) return null;

    final name = _optionalText(product['product_name'], maximum: 200);
    if (product['product_name'] != null && name == null) {
      return null;
    }
    if (name == null) return null;

    final brand = _optionalText(product['brands'], maximum: 160);
    if (product['brands'] != null && brand == null) return null;
    final nutriScoreGrade = _optionalNutriScoreGrade(
      product['nutriscore_grade'],
    );
    if (product['nutriscore_grade'] != null && nutriScoreGrade == null) {
      return null;
    }
    final servingSize = _optionalText(product['serving_size'], maximum: 80);
    if (product['serving_size'] != null && servingSize == null) return null;
    final servingQuantity = _optionalServingQuantity(
      product['serving_quantity'],
    );
    if (product['serving_quantity'] != null && servingQuantity == null) {
      return null;
    }
    final servingMetadata = FoodServingSourceMetadata.tryCreate(
      label: servingSize,
      quantity: servingQuantity,
    );
    if ((servingSize != null || servingQuantity != null) &&
        servingMetadata == null) {
      return null;
    }

    final productMetadata = OpenFoodFactsProductMetadata.parse(
      product,
      sourceGtin: gtin,
    );
    if (productMetadata == null) return null;

    final nutrients = _stringObjectMap(product['nutriments']);
    if (nutrients == null) return null;
    final energyKcal = _optionalNutrient(
      nutrients,
      'energy-kcal_100g',
      maximum: 1000,
    );
    final proteinG = _optionalNutrient(
      nutrients,
      'proteins_100g',
      maximum: 100,
    );
    final carbsG = _optionalNutrient(
      nutrients,
      'carbohydrates_100g',
      maximum: 100,
    );
    final fatG = _optionalNutrient(nutrients, 'fat_100g', maximum: 100);
    final fiberG = _optionalNutrient(nutrients, 'fiber_100g', maximum: 100);
    if ((nutrients.containsKey('energy-kcal_100g') && energyKcal == null) ||
        (nutrients.containsKey('proteins_100g') && proteinG == null) ||
        (nutrients.containsKey('carbohydrates_100g') && carbsG == null) ||
        (nutrients.containsKey('fat_100g') && fatG == null) ||
        (nutrients.containsKey('fiber_100g') && fiberG == null)) {
      return null;
    }
    final nutrition = OpenFoodFactsPer100gNutrition(
      energyKcal: energyKcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      fiberG: fiberG,
    );
    if (!nutrition.hasReportedValue) return null;

    return OpenFoodFactsTextSearchCandidate(
      productCode: gtin,
      name: name,
      brand: brand,
      servingSize: servingMetadata?.label,
      servingQuantity: servingMetadata?.quantity,
      nutriScoreGrade: nutriScoreGrade,
      nutritionPer100g: nutrition,
      productMetadata: productMetadata,
    );
  }

  /// Reads a streaming response under strict size and idle-time limits.
  ///
  /// The public helper makes cancellation behavior directly testable. Search
  /// always supplies its non-relaxable production cap.
  static Future<Uint8List> readBoundedResponse(
    Stream<List<int>> stream, {
    required Completer<void> abort,
    Duration idleTimeout = _defaultIdleTimeout,
    int maximumBytes = _defaultResponseLimit,
  }) {
    if (idleTimeout <= Duration.zero || maximumBytes < 1) {
      throw ArgumentError('Invalid response limits');
    }
    final body = BytesBuilder(copy: false);
    final result = Completer<Uint8List>();
    StreamSubscription<List<int>>? subscription;
    var completed = false;

    void cancelSubscription() {
      final current = subscription;
      if (current != null) unawaited(current.cancel());
    }

    void completeError(Object error, [StackTrace? stackTrace]) {
      if (completed) return;
      completed = true;
      _completeAbort(abort);
      cancelSubscription();
      if (stackTrace == null) {
        result.completeError(error);
      } else {
        result.completeError(error, stackTrace);
      }
    }

    subscription = stream
        .timeout(idleTimeout)
        .listen(
          (chunk) {
            if (completed) return;
            if (body.length + chunk.length > maximumBytes) {
              completeError(
                StateError('Open Food Facts text search response is too large'),
              );
              return;
            }
            body.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (abort.isCompleted && error is http.RequestAbortedException) {
              completeError(TimeoutException(_totalTimeoutMessage), stackTrace);
              return;
            }
            completeError(error, stackTrace);
          },
          onDone: () {
            if (completed) return;
            completed = true;
            result.complete(body.takeBytes());
          },
          cancelOnError: true,
        );
    unawaited(
      abort.future.then<void>((_) {
        completeError(TimeoutException(_totalTimeoutMessage));
      }),
    );
    return result.future;
  }

  static void _completeAbort(Completer<void> abort) {
    if (!abort.isCompleted) abort.complete();
  }
}

/// Public parser and model utilities for Open Food Facts text-search data.
///
/// This facade deliberately has no public constructor or network method.
/// It can normalize a product phrase and parse an already received response,
/// but neither operation initiates an external request or issues a reviewed
/// candidate receipt. The controller owns the sole production transport.
class OpenFoodFactsTextSearch {
  OpenFoodFactsTextSearch._();

  static const maximumResults = 5;

  static String normalizeQuery(String query) =>
      _OpenFoodFactsTextSearchParser.normalizeQuery(query);

  static List<OpenFoodFactsTextSearchCandidate> parseResponse(String body) =>
      _OpenFoodFactsTextSearchParser.parseResponse(body);

  static OpenFoodFactsTextSearchCandidate? parseProduct(
    Map<String, Object?> product,
  ) => _OpenFoodFactsTextSearchParser.parseProduct(product);

  static Future<Uint8List> readBoundedResponse(
    Stream<List<int>> stream, {
    required Completer<void> abort,
    Duration idleTimeout = const Duration(seconds: 10),
    int maximumBytes = 512 * 1024,
  }) => _OpenFoodFactsTextSearchParser.readBoundedResponse(
    stream,
    abort: abort,
    idleTimeout: idleTimeout,
    maximumBytes: maximumBytes,
  );
}

/// Converts the documented search fields into the fixed product allowlist
/// consumed by [OpenFoodFactsTextSearch.parseProduct].
///
/// The public search contract guarantees a `hits` list but does not describe
/// localization or taxonomy response variants. This intentionally accepts
/// only a minimal raw product-like shape for the exact fields requested above:
/// scalar or localized identity/display values, a bounded brands display
/// string or taxonomy array, a string-keyed nutrient map, and string tag
/// arrays, plus one paired serving label and amount. It does not guess at
/// alternate shapes or import unrequested fields.
Map<String, Object?> _productFromSearchHit(Map<String, Object?> hit) {
  final product = <String, Object?>{
    'code': _requiredSearchString(hit, 'code'),
    'product_name': _requiredSearchProductName(hit),
    'nutriments': _requiredSearchMap(hit, 'nutriments'),
  };
  final brand = _optionalSearchBrandText(hit);
  if (brand != null) product['brands'] = brand;
  final nutriScoreGrade = _optionalSearchString(hit, 'nutriscore_grade');
  if (nutriScoreGrade != null) {
    product['nutriscore_grade'] = nutriScoreGrade;
  }
  if (hit['serving_size'] case final Object servingSize) {
    product['serving_size'] = _requiredSearchStringValue(
      servingSize,
      'serving_size',
    );
  }
  if (hit['serving_quantity'] case final Object servingQuantity) {
    if (servingQuantity is! num && servingQuantity is! String) {
      _invalidSearchField('serving_quantity');
    }
    product['serving_quantity'] = servingQuantity;
  }

  for (final entry in _searchTagFieldMappings.entries) {
    final tags = _optionalSearchTags(hit, entry.key);
    if (tags != null) product[entry.value] = tags;
  }
  return product;
}

const _searchTagFieldMappings = <String, String>{
  'allergens': 'allergens_tags',
  'traces_tags': 'traces_tags',
  'ingredients_analysis_tags': 'ingredients_analysis_tags',
  'categories': 'categories_tags',
};

const _maximumSearchBrandTags = 20;

final _searchTaxonomyLanguagePrefix = RegExp(
  r'^[a-z]{2}:',
  caseSensitive: false,
);

String _requiredSearchString(Map<String, Object?> hit, String field) {
  final value = hit[field];
  return _requiredSearchStringValue(value, field);
}

String _requiredSearchStringValue(Object? value, String field) {
  if (value is! String) _invalidSearchField(field);
  return value;
}

/// Search-a-licious can return the requested product name directly or as a
/// language-keyed map. Keep the display choice predictable and never fall back
/// to a non-preferred or malformed value.
String _requiredSearchProductName(Map<String, Object?> hit) {
  final rawName = hit['product_name'];
  if (rawName is String) return rawName;

  final localizedNames = _stringObjectMap(rawName);
  if (localizedNames == null) _invalidSearchField('product_name');
  for (final language in const ['de', 'main', 'en']) {
    final name = _optionalText(localizedNames[language], maximum: 200);
    if (name != null) return name;
  }
  _invalidSearchField('product_name');
}

String? _optionalSearchString(Map<String, Object?> hit, String field) {
  if (!hit.containsKey(field)) return null;
  final value = hit[field];
  if (value is! String) _invalidSearchField(field);
  return value;
}

/// Converts the raw `brands_tags` taxonomy projected by Search-a-licious into
/// display-only provenance. Brand names never contribute to a nutrition or
/// safety decision.
String? _optionalSearchBrandText(Map<String, Object?> hit) {
  if (!hit.containsKey('brands')) return null;
  final rawBrands = hit['brands'];
  if (rawBrands is String) {
    final brand = _optionalText(rawBrands, maximum: 160);
    if (brand == null) _invalidSearchField('brands');
    return brand;
  }
  if (rawBrands is! List ||
      rawBrands.isEmpty ||
      rawBrands.length > _maximumSearchBrandTags) {
    _invalidSearchField('brands');
  }

  final visibleBrands = <String>[];
  final seenBrands = <String>{};
  for (final rawBrand in rawBrands) {
    final brand = _optionalText(rawBrand, maximum: 160);
    if (brand == null) _invalidSearchField('brands');
    final visibleBrand = brand.replaceFirst(_searchTaxonomyLanguagePrefix, '');
    if (visibleBrand.isEmpty || !seenBrands.add(visibleBrand)) continue;
    visibleBrands.add(visibleBrand);
  }
  if (visibleBrands.isEmpty) _invalidSearchField('brands');

  final displayText = visibleBrands.join(', ');
  if (displayText.runes.length > 160) _invalidSearchField('brands');
  return displayText;
}

Map<String, Object?> _requiredSearchMap(
  Map<String, Object?> hit,
  String field,
) {
  final value = _stringObjectMap(hit[field]);
  if (value == null) _invalidSearchField(field);
  return value;
}

List<String>? _optionalSearchTags(Map<String, Object?> hit, String field) {
  if (!hit.containsKey(field)) return null;
  final value = hit[field];
  if (value is! List) _invalidSearchField(field);
  final tags = <String>[];
  for (final tag in value) {
    if (tag is! String) _invalidSearchField(field);
    tags.add(tag);
  }
  return tags;
}

Never _invalidSearchField(String field) =>
    throw FormatException(
      'Invalid Open Food Facts search result field: $field',
    );

Map<String, Object?>? _stringObjectMap(Object? raw) {
  if (raw is! Map) return null;
  final result = <String, Object?>{};
  for (final entry in raw.entries) {
    if (entry.key is! String) return null;
    result[entry.key as String] = entry.value;
  }
  return result;
}

/// Accepts only a GS1-valid GTIN so a remote result remains bound to a real
/// package identifier throughout the local review and save flow.
String? _requiredGtin(Object? raw) {
  if (raw is! String || CatalogText.hasUnsafeText(raw)) return null;
  final gtin = raw.trim();
  return CatalogText.isValidGtin(gtin) ? gtin : null;
}

String? _optionalText(Object? raw, {required int maximum}) {
  if (raw == null) return null;
  if (raw is! String || CatalogText.hasUnsafeText(raw)) return null;
  final text = raw.trim();
  return text.isEmpty || text.runes.length > maximum ? null : text;
}

double? _optionalNutrient(
  Map<String, Object?> nutrients,
  String key, {
  required double maximum,
}) {
  final raw = nutrients[key];
  if (raw is! num) return null;
  final value = raw.toDouble();
  if (!value.isFinite || value < 0 || value > maximum) return null;
  return value;
}

/// Search-a-licious projects a numeric amount as a JSON number, while the
/// documented product schema also permits its normalized value as a string.
/// Accept only a plain, non-localized decimal string so that the serving label
/// remains the sole human-readable source wording and no quantity is guessed.
double? _optionalServingQuantity(Object? raw) {
  final value = switch (raw) {
    num value => value.toDouble(),
    String value when RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value) =>
      double.tryParse(value),
    _ => null,
  };
  if (value == null ||
      !value.isFinite ||
      value <= 0 ||
      value > FoodServingSourceMetadata.maximumQuantity) {
    return null;
  }
  return value;
}

String? _optionalNutriScoreGrade(Object? raw) {
  final grade = _optionalText(raw, maximum: 1)?.toLowerCase();
  return grade != null && RegExp(r'^[a-e]$').hasMatch(grade) ? grade : null;
}
