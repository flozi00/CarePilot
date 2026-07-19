part of 'open_food_facts_text_search.dart';

/// The outcome of a barcode lookup.
///
/// A local food is already part of the user's catalog and can be used as-is.
/// A remote Open Food Facts result is deliberately represented as a separate
/// transient candidate so presentation code must send it through a visible
/// review before it can become a local [Food].
sealed class BarcodeFoodLookup {
  const BarcodeFoodLookup();
}

final class LocalBarcodeFoodLookup extends BarcodeFoodLookup {
  const LocalBarcodeFoodLookup(this.food);

  final Food food;
}

final class OpenFoodFactsBarcodeLookup extends BarcodeFoodLookup {
  const OpenFoodFactsBarcodeLookup(this.candidate);

  final OpenFoodFactsBarcodeCandidate candidate;
}

/// A bounded, transient result from an explicit Open Food Facts barcode read.
///
/// This value is intentionally not a [Food] record. It contains only the
/// provider fields that can be shown in the local review form, and it cannot
/// be persisted until that form has been confirmed by the person using it.
final class OpenFoodFactsBarcodeCandidate {
  const OpenFoodFactsBarcodeCandidate({
    required this.barcode,
    required this.name,
    required this.energyKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.productMetadata,
    this.servingSize,
    this.servingQuantity,
    this.nutriScoreGrade,
  }) : _reviewCandidateReceipt = null;

  const OpenFoodFactsBarcodeCandidate._live({
    required this.barcode,
    required this.name,
    required this.energyKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.productMetadata,
    required _OpenFoodFactsReviewCandidateReceipt reviewCandidateReceipt,
    this.servingSize,
    this.servingQuantity,
    this.nutriScoreGrade,
  }) : _reviewCandidateReceipt = reviewCandidateReceipt;

  final String barcode;
  final String name;
  final double energyKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final String? servingSize;
  final double? servingQuantity;
  final String? nutriScoreGrade;
  final OpenFoodFactsProductMetadata productMetadata;

  final _OpenFoodFactsReviewCandidateReceipt? _reviewCandidateReceipt;

  /// Converts only the reviewable nutrition fields for the local review form.
  /// Product metadata remains a separate value so the form can require an
  /// explicit review before retaining it.
  NutritionLabelDraft toNutritionLabelDraft() => NutritionLabelDraft(
    name: name,
    barcode: barcode,
    energyKcal: energyKcal,
    proteinG: proteinG,
    carbsG: carbsG,
    fatG: fatG,
    fiberG: fiberG,
    servingSize: servingSize,
    servingQuantity: servingQuantity,
    nutriScoreGrade: nutriScoreGrade,
  );
}

class OpenFoodFactsCatalog {
  OpenFoodFactsCatalog(this._repository, {http.Client? client})
    : _client = client ?? http.Client();

  final CarePilotRepository _repository;
  final http.Client _client;

  static const _responseLimit = 1024 * 1024;
  static const _responseHeaderTimeout = Duration(seconds: 10);
  static const _responseIdleTimeout = Duration(seconds: 10);
  static const _responseTotalTimeout = Duration(seconds: 20);
  static const _totalTimeoutMessage =
      'Open Food Facts Antwort hat die maximale Gesamtdauer überschritten';

  /// Resolves a local barcode or makes one gated remote request.
  ///
  /// [beforeRequest] is required so production callers cannot accidentally
  /// bypass the controller's current-consent check immediately before HTTP.
  Future<BarcodeFoodLookup?> lookup(
    String barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) {
      throw const FormatException('Ungültiger Barcode');
    }
    final cached = await _repository.findFoodByBarcode(barcode);
    if (cached != null) return LocalBarcodeFoodLookup(cached);
    // A manually stored numeric barcode may not be a GS1 identity, but only a
    // verified GTIN can cross the remote lookup boundary.
    if (!CatalogText.isValidGtin(barcode)) return null;
    final abort = Completer<void>();
    var totalDeadlineReached = false;
    final totalDeadline = Timer(_responseTotalTimeout, () {
      totalDeadlineReached = true;
      _completeAbort(abort);
    });
    try {
      if (!await _isRemoteLookupEnabled(abort)) {
        // A controller may have observed consent just before it was revoked.
        // Run its current gate even when the catalog's own setting check now
        // says disabled, so that stale consent becomes an explicit block
        // rather than a misleading successful no-result.
        await _awaitRequestGate(beforeRequest, abort);
        return null;
      }
      final uri = Uri.https(
        'world.openfoodfacts.org',
        '/api/v3/product/$barcode.json',
        {
          'fields':
              'code,product_name_de,product_name,nutriments,allergens_tags,ingredients_analysis_tags,traces_tags,categories_tags,serving_size,serving_quantity,nutriscore_grade',
        },
      );
      final request =
          http.AbortableRequest('GET', uri, abortTrigger: abort.future)
            ..followRedirects = false
            ..headers['User-Agent'] =
                'CarePilot/0.1 (local-first mobile app)';
      final response = await _sendWithDeadline(
        request,
        abort,
        beforeRequest: beforeRequest,
      );
      if (response.statusCode == 404) {
        await _cancelRejectedResponse(response, abort);
        return null;
      }
      if (response.statusCode != 200) {
        await _cancelRejectedResponse(response, abort);
        throw StateError(
          'Open Food Facts antwortete mit ${response.statusCode}',
        );
      }
      if ((response.contentLength ?? 0) > _responseLimit) {
        await _cancelRejectedResponse(response, abort);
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
      final candidate = _parseCandidate(
        product: product,
        requestedBarcode: barcode,
        issueReviewReceipt: true,
      );
      if (candidate == null) return null;
      return OpenFoodFactsBarcodeLookup(candidate);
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

  /// Keep a bounded device-local consent check inside the requester as a
  /// defense in depth. The required controller gate rechecks it immediately
  /// before a request can leave the device.
  Future<bool> _isRemoteLookupEnabled(Completer<void> abort) async {
    if (abort.isCompleted) throw TimeoutException(_totalTimeoutMessage);
    final setting = Future<String?>.sync(
      () => _repository.getSetting('open_food_facts_enabled'),
    );
    final deadline = abort.future.then<String?>((_) {
      throw TimeoutException(_totalTimeoutMessage);
    });
    // Both futures remain observed after the other wins. A delayed storage
    // error must not become unhandled after the lookup deadline has closed.
    unawaited(setting.catchError((_) => null));
    unawaited(deadline.catchError((_) => null));
    try {
      final enabled = await Future.any<String?>([setting, deadline]);
      if (abort.isCompleted) throw TimeoutException(_totalTimeoutMessage);
      return enabled == 'true';
    } on Object {
      if (abort.isCompleted) throw TimeoutException(_totalTimeoutMessage);
      rethrow;
    }
  }

  Future<http.StreamedResponse> _sendWithDeadline(
    http.AbortableRequest request,
    Completer<void> abort, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    await _awaitRequestGate(beforeRequest, abort);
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

  Future<void> _awaitRequestGate(
    ExternalCatalogRequestGate beforeRequest,
    Completer<void> abort,
  ) async {
    if (abort.isCompleted) {
      throw TimeoutException(_totalTimeoutMessage);
    }
    final gate = Future<void>.sync(beforeRequest);
    final deadline = abort.future.then<void>((_) {
      throw TimeoutException(_totalTimeoutMessage);
    });
    // Both futures remain observed after the other wins. A delayed consent
    // read can fail after the barcode deadline, but it must not become an
    // unhandled asynchronous error or trigger a late network send.
    unawaited(gate.catchError((_) {}));
    unawaited(deadline.catchError((_) {}));
    try {
      await Future.any<void>([gate, deadline]);
    } on Object {
      if (abort.isCompleted) {
        throw TimeoutException(_totalTimeoutMessage);
      }
      rethrow;
    }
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

  /// Releases a body rejected before normal response reading begins.
  ///
  /// `StreamedResponse` has already opened its transport, so completing the
  /// request abort alone is not enough to release 404, error, and declared
  /// oversized response streams.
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

  /// Parses only bounded, display-safe product data. An unsafe tag rejects the
  /// complete response: silently dropping it could otherwise turn an unknown
  /// allergen state into a misleadingly permissive result.
  static OpenFoodFactsBarcodeCandidate? parseCandidate({
    required Map<String, Object?> product,
    required String requestedBarcode,
  }) => _parseCandidate(
    product: product,
    requestedBarcode: requestedBarcode,
    issueReviewReceipt: false,
  );

  static OpenFoodFactsBarcodeCandidate? _parseCandidate({
    required Map<String, Object?> product,
    required String requestedBarcode,
    required bool issueReviewReceipt,
  }) {
    // [CatalogText.isValidGtin] deliberately trims user input so it can be
    // reused at entry boundaries. A remote response must instead be bound to
    // the exact canonical barcode that was requested; accepting whitespace
    // here would let a non-canonical identity reach the review flow.
    if (!_isCanonicalGtin(requestedBarcode)) return null;
    final returnedCode = product['code'];
    if (returnedCode is! String ||
        !_isCanonicalGtin(returnedCode) ||
        returnedCode != requestedBarcode) {
      return null;
    }
    final nutrients = product['nutriments'];
    if (nutrients is! Map<String, Object?>) return null;
    final energyKcal = _requiredNutrient(
      nutrients,
      'energy-kcal_100g',
      maximum: 1000,
    );
    final proteinG = _requiredNutrient(
      nutrients,
      'proteins_100g',
      maximum: 100,
    );
    final carbsG = _requiredNutrient(
      nutrients,
      'carbohydrates_100g',
      maximum: 100,
    );
    final fatG = _requiredNutrient(nutrients, 'fat_100g', maximum: 100);
    final fiberG = _requiredNutrient(nutrients, 'fiber_100g', maximum: 100);
    if (energyKcal == null ||
        proteinG == null ||
        carbsG == null ||
        fatG == null ||
        fiberG == null) {
      return null;
    }

    String? name(String key) {
      final raw = product[key];
      if (raw == null) return null;
      if (raw is! String || CatalogText.hasUnsafeText(raw)) return null;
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

    final metadata = OpenFoodFactsProductMetadata.parse(
      product,
      sourceGtin: requestedBarcode,
    );
    if (metadata == null) return null;

    String? boundedString(String key, int maximum) {
      final value = product[key];
      if (value is! String || CatalogText.hasUnsafeText(value)) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty || trimmed.length > maximum ? null : trimmed;
    }

    final servingSize = boundedString('serving_size', 80);
    if (product['serving_size'] != null && servingSize == null) return null;
    final servingQuantity = _barcodeOptionalServingQuantity(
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
    final nutriScore = boundedString('nutriscore_grade', 1)?.toLowerCase();
    if (product['nutriscore_grade'] != null &&
        (nutriScore == null || !RegExp(r'^[a-e]$').hasMatch(nutriScore))) {
      return null;
    }
    final reviewCandidateReceipt = issueReviewReceipt
        ? _OpenFoodFactsReviewCandidateReceipt._forCandidate(
            name: productName,
            barcode: requestedBarcode,
            energyKcal: energyKcal,
            proteinG: proteinG,
            carbsG: carbsG,
            fatG: fatG,
            fiberG: fiberG,
            allergenTags: metadata.allergenTags,
            traceTags: metadata.traceTags,
            ingredientAnalysisTags: metadata.ingredientAnalysisTags,
            safetyCategories: metadata.safetyCategories,
            sourceArraysComplete: metadata.hasAllergenAndTraceTagArrays,
            servingSize: servingMetadata?.label,
            servingQuantity: servingMetadata?.quantity,
            nutriScoreGrade: nutriScore,
          )
        : null;
    return reviewCandidateReceipt == null
        ? OpenFoodFactsBarcodeCandidate(
            barcode: requestedBarcode,
            name: productName,
            energyKcal: energyKcal,
            proteinG: proteinG,
            carbsG: carbsG,
            fatG: fatG,
            fiberG: fiberG,
            productMetadata: metadata,
            servingSize: servingMetadata?.label,
            servingQuantity: servingMetadata?.quantity,
            nutriScoreGrade: nutriScore,
          )
        : OpenFoodFactsBarcodeCandidate._live(
            barcode: requestedBarcode,
            name: productName,
            energyKcal: energyKcal,
            proteinG: proteinG,
            carbsG: carbsG,
            fatG: fatG,
            fiberG: fiberG,
            productMetadata: metadata,
            reviewCandidateReceipt: reviewCandidateReceipt,
            servingSize: servingMetadata?.label,
            servingQuantity: servingMetadata?.quantity,
            nutriScoreGrade: nutriScore,
          );
  }

  void close() => _client.close();

  static bool _isCanonicalGtin(String value) =>
      value == value.trim() && CatalogText.isValidGtin(value);
}

double? _requiredNutrient(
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

double? _barcodeOptionalServingQuantity(Object? raw) {
  if (raw is! num) return null;
  final value = raw.toDouble();
  if (!value.isFinite || value <= 0 || value > 10000) return null;
  return value;
}
