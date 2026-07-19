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
      'This uses the Open Food Facts Search-a-licious endpoint only after a '
      'deliberate user action. Search terms are sent in a POST body, and this '
      'rate-limited endpoint is not suitable for type-ahead search.';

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

/// Explicit, bounded lookup against Open Food Facts Search-a-licious.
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
    'serving_size',
    'serving_quantity',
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
      if (beforeRequest != null) {
        if (abort.isCompleted) {
          throw TimeoutException(_totalTimeoutMessage);
        }
        final gate = Future<void>.sync(beforeRequest);
        final deadline = abort.future.then<void>((_) {
          throw TimeoutException(_totalTimeoutMessage);
        });
        // Both futures stay observed after the other wins the race. In
        // particular, a stalled consent/storage read may fail after the total
        // deadline, but it must not become an unhandled asynchronous error.
        unawaited(gate.catchError((_) {}));
        unawaited(deadline.catchError((_) {}));
        await Future.any<void>([gate, deadline]);
      }
      if (abort.isCompleted) {
        throw TimeoutException(_totalTimeoutMessage);
      }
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
      final cancellation = subscription.cancel();
      final deadline = abort.future.then<void>((_) {
        throw TimeoutException(_totalTimeoutMessage);
      });
      // Both futures stay observed after the other wins the race. A delayed
      // platform cleanup must not become an unhandled asynchronous error.
      unawaited(cancellation.catchError((_) {}));
      unawaited(deadline.catchError((_) {}));
      await Future.any<void>([cancellation, deadline]);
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
