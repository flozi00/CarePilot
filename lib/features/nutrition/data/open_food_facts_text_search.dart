import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/catalog/catalog_text.dart';
import '../../../core/catalog/external_catalog_http.dart';
import '../../../core/domain/food_allergen_metadata.dart';
import '../../../core/domain/food_serving_preset.dart';
import 'open_food_facts_product_metadata.dart';

/// A transient product candidate from an explicit Open Food Facts text search.
///
/// This type deliberately is not a [Food] record: callers must let the person
/// review and explicitly save a candidate before it becomes part of their local
/// food catalog. Its source-derived product metadata is not a medical or
/// dietary-safety conclusion.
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

  /// Stable local provenance for a suggestion a person reviewed and saved.
  /// This is deliberately not localized so migrations can identify the source.
  static const reviewedFoodSource =
      FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource;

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
      'This uses Open Food Facts\' explicit product-search endpoint only after '
      'a deliberate user action. The endpoint is rate-limited and is not '
      'suitable for type-ahead search.';

  @Deprecated('Use searchEndpointRationale instead.')
  static const legacyEndpointRationale = searchEndpointRationale;

  final String productCode;
  final String name;
  final String? brand;

  /// Optional package metadata that is displayed for review before a local save.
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

/// Explicit, bounded lookup against Open Food Facts' product-search API.
///
/// Call [searchExplicitly] only after a person deliberately requests a remote
/// search. The endpoint is rate-limited and unsuitable for a keystroke-driven
/// type-ahead UI. This client neither persists results nor creates [Food]
/// records; it returns at most [maximumResults] reviewable candidates.
class OpenFoodFactsTextSearch {
  OpenFoodFactsTextSearch({
    http.Client? client,
    Duration headerTimeout = _defaultHeaderTimeout,
    Duration idleTimeout = _defaultIdleTimeout,
    Duration totalTimeout = _defaultTotalTimeout,
    int maximumResponseBytes = _defaultResponseLimit,
  }) : _client = client ?? http.Client(),
       _headerTimeout = _tightenDuration(
         headerTimeout,
         _defaultHeaderTimeout,
         'headerTimeout',
       ),
       _idleTimeout = _tightenDuration(
         idleTimeout,
         _defaultIdleTimeout,
         'idleTimeout',
       ),
       _totalTimeout = _tightenDuration(
         totalTimeout,
         _defaultTotalTimeout,
         'totalTimeout',
       ),
       _maximumResponseBytes = _tightenLimit(
         maximumResponseBytes,
         _defaultResponseLimit,
         'maximumResponseBytes',
       ) {
    if (_totalTimeout < _headerTimeout || _totalTimeout < _idleTimeout) {
      throw ArgumentError.value(
        totalTimeout,
        'totalTimeout',
        'must not be shorter than headerTimeout or idleTimeout',
      );
    }
  }

  static const maximumResults = 5;

  static const _host = 'search.openfoodfacts.org';
  static const _searchPath = '/search';
  static const _responseFields = [
    'code',
    'product_name',
    'brands',
    'nutriments',
    'allergens',
    'ingredients_analysis_tags',
    'traces_tags',
    'categories',
    'nutriscore_grade',
  ];
  static const _userAgent = 'CarePilot/0.1 (local-first mobile app)';
  static const _defaultResponseLimit = 512 * 1024;
  static const _defaultHeaderTimeout = Duration(seconds: 10);
  static const _defaultIdleTimeout = Duration(seconds: 10);
  static const _defaultTotalTimeout = Duration(seconds: 20);
  static const _totalTimeoutMessage =
      'Open Food Facts text search exceeded its total time limit';

  final http.Client _client;
  final Duration _headerTimeout;
  final Duration _idleTimeout;
  final Duration _totalTimeout;
  final int _maximumResponseBytes;

  /// Returns non-persisted candidates for one deliberate remote lookup.
  ///
  /// [query] must contain 2-80 display-safe characters. This method has no
  /// retry behavior by design; callers can offer an explicit retry control.
  Future<List<OpenFoodFactsTextSearchCandidate>> searchExplicitly(
    String query, {
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    final normalizedQuery = normalizeQuery(query);
    final uri = Uri.https(_host, _searchPath);
    final abort = Completer<void>();
    var totalDeadlineReached = false;
    final totalDeadline = Timer(_totalTimeout, () {
      totalDeadlineReached = true;
      _completeAbort(abort);
    });
    final request =
        http.AbortableRequest('POST', uri, abortTrigger: abort.future)
          ..followRedirects = false
          ..headers.clear()
          ..headers.addAll(const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'User-Agent': _userAgent,
          })
          ..body = jsonEncode({
            'q': normalizedQuery,
            'page_size': maximumResults,
            'fields': _responseFields,
            'langs': const ['de', 'en', 'main'],
            'boost_phrase': true,
          });

    try {
      if (beforeRequest != null) await beforeRequest();
      final response = await _sendWithDeadline(request, abort);
      if (response.statusCode == 404) {
        await _cancelRejectedResponse(response, abort);
        return const [];
      }
      if (response.statusCode != 200) {
        await _cancelRejectedResponse(response, abort);
        throw StateError(
          'Open Food Facts text search returned ${response.statusCode}',
        );
      }
      if ((response.contentLength ?? 0) > _maximumResponseBytes) {
        await _cancelRejectedResponse(response, abort);
        throw StateError('Open Food Facts text search response is too large');
      }
      if (!_isJsonContentType(response.headers)) {
        await _cancelRejectedResponse(response, abort);
        throw const FormatException(
          'Open Food Facts text search did not return JSON',
        );
      }
      final body = await readBoundedResponse(
        response.stream,
        abort: abort,
        idleTimeout: _idleTimeout,
        maximumBytes: _maximumResponseBytes,
      );
      return parseResponse(utf8.decode(body, allowMalformed: false));
    } on http.RequestAbortedException {
      if (totalDeadlineReached) {
        throw TimeoutException(_totalTimeoutMessage);
      }
      rethrow;
    } on Object {
      _completeAbort(abort);
      rethrow;
    } finally {
      totalDeadline.cancel();
    }
  }

  /// Validates and trims a query without changing its meaningful characters.
  static String normalizeQuery(String query) {
    if (CatalogText.hasUnsafeText(query)) {
      throw const FormatException('The search query contains unsafe text');
    }
    final normalized = query.trim();
    final length = normalized.runes.length;
    if (length < 2 || length > 80) {
      throw const FormatException(
        'The search query must contain 2-80 characters',
      );
    }
    return normalized;
  }

  /// Parses the provider's constrained JSON envelope into review-only data.
  ///
  /// Invalid JSON and unexpected envelopes are reported distinctly so callers
  /// cannot mistake provider corruption for an ordinary empty search. A single
  /// malformed product does not make another, independently valid product
  /// appear unsafe.
  static List<OpenFoodFactsTextSearchCandidate> parseResponse(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const FormatException('Invalid Open Food Facts response JSON');
    }
    if (decoded is! Map) {
      throw const FormatException('Invalid Open Food Facts response envelope');
    }
    final hits = decoded['hits'];
    final legacyProducts = decoded['products'];
    final isSearchHitResponse = hits != null;
    final values = isSearchHitResponse ? hits : legacyProducts;
    if (values is! List || values.length > maximumResults) {
      throw const FormatException('Invalid Open Food Facts response results');
    }

    final candidates = <OpenFoodFactsTextSearchCandidate>[];
    for (final rawValue in values) {
      final value = _stringObjectMap(rawValue);
      if (value == null) continue;
      final product = isSearchHitResponse
          ? _productFromSearchHit(value)
          : value;
      if (product == null) continue;
      final candidate = parseProduct(product);
      if (candidate != null) candidates.add(candidate);
    }
    return List.unmodifiable(candidates);
  }

  /// Parses the fixed allowlist: product identity, nutrition, and bounded
  /// source-derived safety metadata.
  /// Nothing from the remote product beyond that allowlist is exposed.
  static OpenFoodFactsTextSearchCandidate? parseProduct(
    Map<String, Object?> product,
  ) {
    final gtin = _requiredGtin(product['code']);
    if (gtin == null) return null;

    final germanName = _optionalText(product['product_name_de'], maximum: 200);
    final genericName = _optionalText(product['product_name'], maximum: 200);
    if ((product['product_name_de'] != null && germanName == null) ||
        (product['product_name'] != null && genericName == null)) {
      return null;
    }
    final name = germanName ?? genericName;
    if (name == null) return null;

    final brand = _optionalText(product['brands'], maximum: 160);
    if (product['brands'] != null && brand == null) return null;

    final servingSize = _optionalText(product['serving_size'], maximum: 80);
    if (product['serving_size'] != null &&
        (servingSize == null || servingSize.runes.length > 80)) {
      return null;
    }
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
    final nutriScoreGrade = _optionalNutriScoreGrade(
      product['nutriscore_grade'],
    );
    if (product['nutriscore_grade'] != null && nutriScoreGrade == null) {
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

  Future<http.StreamedResponse> _sendWithDeadline(
    http.AbortableRequest request,
    Completer<void> abort,
  ) {
    final response = _client
        .send(request)
        .timeout(
          _headerTimeout,
          onTimeout: () {
            _completeAbort(abort);
            throw TimeoutException(
              'Open Food Facts text search did not respond in time',
            );
          },
        );
    return Future.any<http.StreamedResponse>([
      response,
      abort.future.then<http.StreamedResponse>((_) {
        throw TimeoutException(_totalTimeoutMessage);
      }),
    ]);
  }

  /// Cancels a response body that was rejected before normal stream reading.
  ///
  /// A [StreamedResponse] has already opened its transport at this point. The
  /// explicit subscription ensures that status and content-length rejections do
  /// not leave that transport alive while the request abort is propagated.
  static Future<void> _cancelRejectedResponse(
    http.StreamedResponse response,
    Completer<void> abort,
  ) async {
    try {
      final subscription = response.stream.listen((_) {}, onError: (_, _) {});
      await subscription.cancel();
    } finally {
      _completeAbort(abort);
    }
  }

  static bool _isJsonContentType(Map<String, String> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() != 'content-type') continue;
      final mediaType = entry.value.split(';').first.trim().toLowerCase();
      return mediaType == 'application/json';
    }
    return false;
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

  static Duration _tightenDuration(
    Duration value,
    Duration maximum,
    String name,
  ) {
    if (value <= Duration.zero || value > maximum) {
      throw ArgumentError.value(
        value,
        name,
        'must be positive and at most $maximum',
      );
    }
    return value;
  }

  static int _tightenLimit(int value, int maximum, String name) {
    if (value < 1 || value > maximum) {
      throw ArgumentError.value(value, name, 'must be 1-$maximum');
    }
    return value;
  }

  static void _completeAbort(Completer<void> abort) {
    if (!abort.isCompleted) abort.complete();
  }
}

/// Converts the search index's compact response into the fixed product
/// allowlist consumed by [OpenFoodFactsTextSearch.parseProduct].
Map<String, Object?>? _productFromSearchHit(Map<String, Object?> hit) {
  final name = _localizedSearchText(hit['product_name']);
  if (name == null) return null;
  final brand = _searchBrandText(hit['brands']);
  if (hit['brands'] != null && brand == null) return null;
  return {
    'code': hit['code'],
    // The index returns its display field by language rather than exposing
    // Open Food Facts' product_name_de field separately.
    'product_name_de': name,
    'product_name': name,
    'brands': ?brand,
    'nutriments': hit['nutriments'],
    if (hit.containsKey('allergens')) 'allergens_tags': hit['allergens'],
    if (hit.containsKey('traces_tags')) 'traces_tags': hit['traces_tags'],
    if (hit.containsKey('ingredients_analysis_tags'))
      'ingredients_analysis_tags': hit['ingredients_analysis_tags'],
    if (hit.containsKey('categories')) 'categories_tags': hit['categories'],
    if (hit.containsKey('nutriscore_grade'))
      'nutriscore_grade': hit['nutriscore_grade'],
  };
}

String? _localizedSearchText(Object? raw) {
  if (raw is String) return raw;
  final values = _stringObjectMap(raw);
  if (values == null) return null;
  for (final language in const ['de', 'main', 'en']) {
    final value = values[language];
    if (value is String && value.trim().isNotEmpty) return value;
  }
  return null;
}

String? _searchBrandText(Object? raw) {
  if (raw == null || raw is String) return raw as String?;
  if (raw is! List || raw.isEmpty || raw.length > 20) return null;
  final brands = <String>[];
  for (final value in raw) {
    if (value is! String || CatalogText.hasUnsafeText(value)) return null;
    final tag = value.trim();
    if (tag.isEmpty || tag.runes.length > 160) return null;
    final separator = tag.indexOf(':');
    brands.add(separator < 0 ? tag : tag.substring(separator + 1));
  }
  return brands.join(', ');
}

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

double? _optionalServingQuantity(Object? raw) {
  if (raw == null) return null;
  if (raw is! num) return null;
  final value = raw.toDouble();
  if (!value.isFinite || value <= 0 || value > 10000) return null;
  return value;
}

String? _optionalNutriScoreGrade(Object? raw) {
  final grade = _optionalText(raw, maximum: 1)?.toLowerCase();
  return grade != null && RegExp(r'^[a-e]$').hasMatch(grade) ? grade : null;
}
