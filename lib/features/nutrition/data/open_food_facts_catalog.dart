import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../../core/domain/models.dart';
import '../../../core/storage/carepilot_repository.dart';

class OpenFoodFactsCatalog {
  OpenFoodFactsCatalog(this._repository, {http.Client? client, Uuid? uuid})
    : _client = client ?? http.Client(),
      _uuid = uuid ?? const Uuid();

  final CarePilotRepository _repository;
  final http.Client _client;
  final Uuid _uuid;

  static const _responseLimit = 1024 * 1024;
  static const _responseHeaderTimeout = Duration(seconds: 10);
  static const _responseIdleTimeout = Duration(seconds: 10);
  static const _responseTotalTimeout = Duration(seconds: 20);
  static const _totalTimeoutMessage =
      'Open Food Facts Antwort hat die maximale Gesamtdauer überschritten';

  Future<Food?> lookup(String barcode) async {
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) {
      throw const FormatException('Ungültiger Barcode');
    }
    final cached = await _repository.findFoodByBarcode(barcode);
    if (cached != null) return cached;
    final enabled =
        await _repository.getSetting('open_food_facts_enabled') == 'true';
    if (!enabled) return null;

    final uri = Uri.https(
      'world.openfoodfacts.org',
      '/api/v3/product/$barcode.json',
      {
        'fields':
            'code,product_name_de,product_name,nutriments,allergens_tags,ingredients_analysis_tags,traces_tags,categories_tags,serving_size,serving_quantity,nutriscore_grade',
      },
    );
    final abort = Completer<void>();
    final request =
        http.AbortableRequest('GET', uri, abortTrigger: abort.future)
          ..followRedirects = false
          ..headers['User-Agent'] = 'CarePilot/0.1 (local-first mobile app)';
    var totalDeadlineReached = false;
    final totalDeadline = Timer(_responseTotalTimeout, () {
      totalDeadlineReached = true;
      _completeAbort(abort);
    });
    try {
      final response = await _sendWithDeadline(request, abort);
      if (response.statusCode == 404) {
        _completeAbort(abort);
        return null;
      }
      if (response.statusCode != 200) {
        _completeAbort(abort);
        throw StateError(
          'Open Food Facts antwortete mit ${response.statusCode}',
        );
      }
      if ((response.contentLength ?? 0) > _responseLimit) {
        _completeAbort(abort);
        throw StateError('Open Food Facts Antwort ist zu groß');
      }
      final body = await readBoundedResponse(response.stream, abort: abort);
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('Ungültige Open Food Facts Antwort');
      }
      final document = decoded;
      final product = document['product'] as Map<String, Object?>?;
      if (product == null) return null;
      final food = parseProduct(
        product: product,
        requestedBarcode: barcode,
        id: _uuid.v7(),
      );
      if (food == null) return null;
      await _repository.saveFood(food);
      await _repository.audit('network', 'open_food_facts_lookup', {
        'barcode_length': barcode.length,
      });
      return food;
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

  Future<http.StreamedResponse> _sendWithDeadline(
    http.AbortableRequest request,
    Completer<void> abort,
  ) {
    final response = _client
        .send(request)
        .timeout(
          _responseHeaderTimeout,
          onTimeout: () {
            _completeAbort(abort);
            throw TimeoutException(
              'Open Food Facts hat zu lange nicht geantwortet',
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

  /// Bounded response reader shared by the network path and deterministic
  /// boundary tests. Every error cancels the upstream request and stream.
  static Future<Uint8List> readBoundedResponse(
    Stream<List<int>> stream, {
    required Completer<void> abort,
    Duration idleTimeout = _responseIdleTimeout,
    int maximumBytes = _responseLimit,
  }) {
    if (idleTimeout <= Duration.zero || maximumBytes < 1) {
      throw ArgumentError('Ungültige Antwortgrenzen');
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
              completeError(StateError('Open Food Facts Antwort ist zu groß'));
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

  /// Parses only bounded, display-safe product data. An unsafe tag rejects the
  /// complete response: silently dropping it could otherwise turn an unknown
  /// allergen state into a misleadingly permissive result.
  static Food? parseProduct({
    required Map<String, Object?> product,
    required String requestedBarcode,
    required String id,
  }) {
    final returnedCode = product['code'];
    if (returnedCode is! String || returnedCode != requestedBarcode) {
      return null;
    }
    final nutrients =
        product['nutriments'] as Map<String, Object?>? ?? const {};
    double nutrient(String key, double maximum) {
      final value = (nutrients[key] as num?)?.toDouble() ?? 0;
      if (!value.isFinite || value < 0 || value > maximum) {
        throw FormatException('Unplausibler Nährwert: $key');
      }
      return value;
    }

    String? name(String key) {
      final raw = product[key];
      if (raw == null) return null;
      if (raw is! String || _hasUnsafeExternalText(raw)) return null;
      final normalized = raw.trim();
      return normalized.isEmpty || normalized.length > 200 ? null : normalized;
    }

    final germanName = name('product_name_de');
    final genericName = name('product_name');
    if ((product['product_name_de'] != null && germanName == null) ||
        (product['product_name'] != null && genericName == null)) {
      return null;
    }
    final productName = germanName ?? genericName;
    if (productName == null) return null;

    List<String>? tags(String key) {
      final raw = product[key];
      if (raw == null) return const [];
      if (raw is! List || raw.length > 100) return null;
      final normalized = <String>{};
      for (final value in raw) {
        if (value is! String || _hasUnsafeExternalText(value)) return null;
        final tag = value.trim().toLowerCase();
        if (tag.isEmpty || tag.length > 120) return null;
        normalized.add(tag);
      }
      return normalized.toList(growable: false);
    }

    final allergenTags = tags('allergens_tags');
    final traceTags = tags('traces_tags');
    final ingredientTags = tags('ingredients_analysis_tags');
    final categoryTags = tags('categories_tags');
    if (allergenTags == null ||
        traceTags == null ||
        ingredientTags == null ||
        categoryTags == null) {
      return null;
    }

    String? boundedString(String key, int maximum) {
      final value = product[key];
      if (value is! String || _hasUnsafeExternalText(value)) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty || trimmed.length > maximum ? null : trimmed;
    }

    final servingQuantity = (product['serving_quantity'] as num?)?.toDouble();
    if (servingQuantity != null &&
        (!servingQuantity.isFinite ||
            servingQuantity <= 0 ||
            servingQuantity > 10000)) {
      throw const FormatException('Unplausible Portionsgröße');
    }
    final nutriScore = boundedString('nutriscore_grade', 1)?.toLowerCase();
    if (nutriScore != null && !RegExp(r'^[a-e]$').hasMatch(nutriScore)) {
      throw const FormatException('Ungültiger Nutri-Score');
    }
    return Food(
      id: id,
      name: productName,
      barcode: requestedBarcode,
      energyKcal: nutrient('energy-kcal_100g', 1000),
      proteinG: nutrient('proteins_100g', 100),
      carbsG: nutrient('carbohydrates_100g', 100),
      fatG: nutrient('fat_100g', 100),
      fiberG: nutrient('fiber_100g', 100),
      confidence: DataConfidence.community,
      source: 'Open Food Facts API v3',
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientTags,
      safetyCategories: _safetyCategories(categoryTags),
      allergenDataAvailable:
          product['allergens_tags'] is List && product['traces_tags'] is List,
      allergenDataVersion: 2,
      servingSize: boundedString('serving_size', 80),
      servingQuantity: servingQuantity,
      nutriScoreGrade: nutriScore,
    );
  }

  void close() => _client.close();
}

bool _hasUnsafeExternalText(String value) => value.runes.any(
  (codePoint) =>
      codePoint < 0x20 ||
      (codePoint >= 0x7f && codePoint <= 0x9f) ||
      codePoint == 0x061c ||
      (codePoint >= 0x200b && codePoint <= 0x200f) ||
      (codePoint >= 0x202a && codePoint <= 0x202e) ||
      (codePoint >= 0x2066 && codePoint <= 0x2069) ||
      codePoint == 0xfeff,
);

List<String> _safetyCategories(List<String> productCategories) {
  final categories = <String>{};
  for (final category in productCategories) {
    if (category.contains('alcohol')) categories.add('alcohol');
    if (category.contains('grapefruit')) categories.add('grapefruit');
    if (category.contains('caffeine') || category.contains('coffee')) {
      categories.add('caffeine');
    }
    if (category.contains('vitamin-k') || category.contains('vitamin_k')) {
      categories.add('vitamin-k-rich');
    }
  }
  return categories.toList(growable: false);
}
