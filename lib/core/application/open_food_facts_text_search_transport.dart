part of 'carepilot_controller.dart';

/// The only production Open Food Facts text requester.
///
/// This private controller-library implementation cannot be constructed by UI
/// or feature code that might skip consent, revocation, cooldown, or audit
/// handling. It returns parser-only candidates: a free-text response never
/// carries an all-clear receipt or creates a reviewed authority path.
class _OpenFoodFactsTextSearchTransport
    implements OpenFoodFactsTextSearchTransport {
  _OpenFoodFactsTextSearchTransport({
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
  static const _providerLogicalOperators = <String>{'AND', 'OR', 'NOT'};

  final http.Client _client;
  final Duration _headerTimeout;
  final Duration _idleTimeout;
  final Duration _totalTimeout;
  final int _maximumResponseBytes;

  @override
  Future<List<OpenFoodFactsTextSearchCandidate>> searchExplicitly(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final normalizedQuery = OpenFoodFactsTextSearch.normalizeQuery(query);
    final providerQuery =
        '${_literalProviderQuery(normalizedQuery)} '
        'countries_tags:"en:germany"';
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
            'q': providerQuery,
            'page_size': OpenFoodFactsTextSearch.maximumResults,
            'fields': _responseFields,
            'langs': const ['de', 'en', 'main'],
            'boost_phrase': true,
          });

    try {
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
      final body = await OpenFoodFactsTextSearch.readBoundedResponse(
        response.stream,
        abort: abort,
        idleTimeout: _idleTimeout,
        maximumBytes: _maximumResponseBytes,
      );
      // Free-text results are intentionally parsed through the public,
      // receipt-free parser. A remote term can prefill an editable local food,
      // but cannot establish reviewed allergen authority by itself.
      return OpenFoodFactsTextSearch.parseResponse(
        utf8.decode(body, allowMalformed: false),
      );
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

  static String _literalProviderQuery(String normalizedQuery) => normalizedQuery
      .split(' ')
      .map(
        (term) => _providerLogicalOperators.contains(term.toUpperCase())
            ? '"$term"'
            : term,
      )
      .join(' ');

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
