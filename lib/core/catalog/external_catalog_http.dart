import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'catalog_text.dart';

/// Runs immediately before an external catalog request can leave the device.
///
/// Controllers use this to re-check the source-specific consent for every
/// request in a multi-step lookup, including follow-up detail requests.
typedef ExternalCatalogRequestGate = Future<void> Function();

/// Small, deliberately narrow JSON reader for public catalog APIs.
///
/// Callers must supply an allowlisted host at construction time. Requests use
/// `Uri.https`, never follow redirects, carry no authentication or cookies,
/// and are bounded independently for headers, idle reads, total duration, and
/// response size. It has no retry, cache, audit, or persistence behaviour.
class ExternalCatalogHttpReader {
  ExternalCatalogHttpReader({
    required Iterable<String> permittedHosts,
    required String userAgent,
    http.Client? client,
    this.headerTimeout = const Duration(seconds: 10),
    this.idleTimeout = const Duration(seconds: 10),
    this.totalTimeout = const Duration(seconds: 20),
    this.maximumBytes = 1024 * 1024,
  }) : _client = client ?? http.Client(),
       _permittedHosts = Set.unmodifiable(permittedHosts),
       _userAgent = userAgent {
    if (_permittedHosts.isEmpty ||
        _permittedHosts.any((host) => !_isValidHost(host))) {
      throw ArgumentError.value(
        permittedHosts,
        'permittedHosts',
        'At least one valid, lower-case host is required.',
      );
    }
    if (ExternalCatalogText.hasUnsafeText(_userAgent) ||
        _userAgent.isEmpty ||
        _userAgent.length > 160) {
      throw ArgumentError.value(userAgent, 'userAgent', 'Invalid user agent.');
    }
    if (headerTimeout <= Duration.zero ||
        idleTimeout <= Duration.zero ||
        totalTimeout <= Duration.zero ||
        maximumBytes < 1) {
      throw ArgumentError('Response limits must be positive.');
    }
  }

  final http.Client _client;
  final Set<String> _permittedHosts;
  final String _userAgent;
  final Duration headerTimeout;
  final Duration idleTimeout;
  final Duration totalTimeout;
  final int maximumBytes;

  /// Fetches one JSON object. A documented 404 may be represented as `null`
  /// when [allowNotFound] is true; every other non-2xx response is rejected.
  Future<Map<String, Object?>?> getJson({
    required String host,
    required String path,
    Map<String, String> queryParameters = const {},
    bool allowNotFound = false,
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    _validateRequest(host, path, queryParameters);
    final abort = Completer<void>();
    final totalDeadline = Completer<void>();
    final totalTimer = Timer(totalTimeout, () {
      if (!totalDeadline.isCompleted) totalDeadline.complete();
      _completeAbort(abort);
    });
    final request =
        http.AbortableRequest(
            'GET',
            Uri.https(host, path, queryParameters),
            abortTrigger: abort.future,
          )
          ..followRedirects = false
          ..headers.addAll({
            'Accept': 'application/json',
            'User-Agent': _userAgent,
          });

    try {
      if (beforeRequest != null) {
        await _awaitRequestGate(
          beforeRequest,
          totalDeadline: totalDeadline,
        );
      }
      if (totalDeadline.isCompleted) {
        throw TimeoutException(
          'Catalog API response exceeded the total limit.',
        );
      }
      final response = await _sendWithDeadlines(
        request,
        abort: abort,
        totalDeadline: totalDeadline,
      );
      if (response.isRedirect ||
          response.statusCode < 200 ||
          response.statusCode >= 300) {
        await _cancelResponse(
          response.stream,
          abort: abort,
          totalDeadline: totalDeadline,
        );
        if (allowNotFound && response.statusCode == 404) return null;
        throw StateError('Catalog API responded with ${response.statusCode}.');
      }
      if ((response.contentLength ?? 0) > maximumBytes) {
        await _cancelResponse(
          response.stream,
          abort: abort,
          totalDeadline: totalDeadline,
        );
        throw StateError('Catalog API response is too large.');
      }
      if (!_isJsonContentType(response.headers)) {
        await _cancelResponse(
          response.stream,
          abort: abort,
          totalDeadline: totalDeadline,
        );
        throw const FormatException('Catalog API did not return JSON.');
      }
      final body = await _readBoundedResponse(
        response.stream,
        abort: abort,
        totalDeadline: totalDeadline,
      );
      final decoded = jsonDecode(utf8.decode(body));
      return ExternalCatalogJson.requiredObject(decoded, 'response');
    } on http.RequestAbortedException {
      if (totalDeadline.isCompleted) {
        throw TimeoutException(
          'Catalog API response exceeded the total limit.',
        );
      }
      rethrow;
    } on Object {
      _completeAbort(abort);
      rethrow;
    } finally {
      totalTimer.cancel();
    }
  }

  /// Includes the final consent/revocation check in the same whole-request
  /// deadline as transport and body processing. A delayed gate must never
  /// leave an external lookup pending indefinitely or permit a late send.
  Future<void> _awaitRequestGate(
    ExternalCatalogRequestGate beforeRequest, {
    required Completer<void> totalDeadline,
  }) async {
    if (totalDeadline.isCompleted) {
      throw TimeoutException('Catalog API response exceeded the total limit.');
    }
    final gate = Future<void>.sync(beforeRequest);
    final deadline = totalDeadline.future.then<void>((_) {
      throw TimeoutException('Catalog API response exceeded the total limit.');
    });
    // Both futures remain observed after the other wins. A settings read can
    // fail after the total deadline, but that late failure must not surface as
    // an unhandled asynchronous error.
    unawaited(gate.catchError((_) {}));
    unawaited(deadline.catchError((_) {}));
    try {
      await Future.any<void>([gate, deadline]);
    } on Object {
      if (totalDeadline.isCompleted) {
        throw TimeoutException(
          'Catalog API response exceeded the total limit.',
        );
      }
      rethrow;
    }
    if (totalDeadline.isCompleted) {
      throw TimeoutException('Catalog API response exceeded the total limit.');
    }
  }

  Future<http.StreamedResponse> _sendWithDeadlines(
    http.AbortableRequest request, {
    required Completer<void> abort,
    required Completer<void> totalDeadline,
  }) {
    final response = _client
        .send(request)
        .timeout(
          headerTimeout,
          onTimeout: () {
            _completeAbort(abort);
            throw TimeoutException('Catalog API did not send headers in time.');
          },
        );
    return Future.any<http.StreamedResponse>([
      response,
      totalDeadline.future.then<http.StreamedResponse>((_) {
        throw TimeoutException(
          'Catalog API response exceeded the total limit.',
        );
      }),
    ]);
  }

  Future<Uint8List> _readBoundedResponse(
    Stream<List<int>> stream, {
    required Completer<void> abort,
    required Completer<void> totalDeadline,
  }) {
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
              completeError(StateError('Catalog API response is too large.'));
              return;
            }
            body.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (totalDeadline.isCompleted) {
              completeError(
                TimeoutException(
                  'Catalog API response exceeded the total limit.',
                ),
                stackTrace,
              );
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
      totalDeadline.future.then<void>((_) {
        completeError(
          TimeoutException('Catalog API response exceeded the total limit.'),
        );
      }),
    );
    return result.future;
  }

  void _validateRequest(
    String host,
    String path,
    Map<String, String> queryParameters,
  ) {
    if (!_permittedHosts.contains(host) || !_isValidHost(host)) {
      throw ArgumentError.value(host, 'host', 'Host is not permitted.');
    }
    if (!path.startsWith('/') ||
        path.contains('?') ||
        path.contains('#') ||
        path.contains('..') ||
        path.length > 240 ||
        ExternalCatalogText.hasUnsafeText(path)) {
      throw ArgumentError.value(path, 'path', 'Invalid request path.');
    }
    for (final entry in queryParameters.entries) {
      if (!RegExp(r'^[a-z][a-zA-Z0-9_]*$').hasMatch(entry.key) ||
          entry.value.length > 240 ||
          ExternalCatalogText.hasUnsafeText(entry.value)) {
        throw ArgumentError.value(
          queryParameters,
          'queryParameters',
          'Invalid query parameter.',
        );
      }
    }
  }

  static Future<void> _cancelResponse(
    Stream<List<int>> stream, {
    required Completer<void> abort,
    required Completer<void> totalDeadline,
  }) async {
    try {
      final subscription = stream.listen((_) {}, onError: (_, _) {});
      final cancellation = subscription.cancel();
      final deadline = totalDeadline.future.then<void>((_) {
        throw TimeoutException('Catalog API response exceeded the total limit.');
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
    final contentType = headers.entries
        .where((entry) => entry.key.toLowerCase() == 'content-type')
        .map((entry) => entry.value.toLowerCase())
        .firstOrNull;
    return contentType != null &&
        RegExp(
          r'^application/json(?:\s*;\s*[^;\r\n]+)*\s*$',
        ).hasMatch(contentType);
  }

  static bool _isValidHost(String host) => RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$',
  ).hasMatch(host);

  static void _completeAbort(Completer<void> abort) {
    if (!abort.isCompleted) abort.complete();
  }
}

/// Validation helpers for the small allowlisted portion of external JSON that
/// catalog clients turn into user-visible candidates.
class ExternalCatalogJson {
  const ExternalCatalogJson._();

  static Map<String, Object?> requiredObject(Object? value, String field) {
    if (value is! Map) {
      throw FormatException('$field must be a JSON object.');
    }
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw FormatException('$field contains a non-string key.');
      }
      result[entry.key as String] = entry.value;
    }
    return result;
  }

  static List<Object?> requiredList(
    Object? value,
    String field, {
    required int maximumLength,
  }) {
    if (value is! List || value.length > maximumLength) {
      throw FormatException('$field must be a bounded JSON array.');
    }
    return List<Object?>.unmodifiable(value);
  }

  static String requiredText(
    Object? value,
    String field, {
    int maximumLength = 200,
  }) {
    if (value is! String ||
        value.isEmpty ||
        value.length > maximumLength ||
        ExternalCatalogText.hasUnsafeText(value)) {
      throw FormatException('$field contains unsafe text.');
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > maximumLength) {
      throw FormatException('$field contains unsafe text.');
    }
    return trimmed;
  }

  static String? optionalText(
    Object? value,
    String field, {
    int maximumLength = 200,
  }) {
    if (value == null) return null;
    if (value is! String ||
        value.length > maximumLength ||
        ExternalCatalogText.hasUnsafeText(value)) {
      throw FormatException('$field contains unsafe text.');
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class ExternalCatalogText {
  const ExternalCatalogText._();

  static String requiredSearchQuery(String value) {
    if (hasUnsafeText(value)) {
      throw const FormatException('Search query is empty or unsafe.');
    }
    final normalized = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.length < 2 ||
        normalized.length > 120 ||
        RegExp(r'["\\*?:!&|<>~^`=\[\]{}]').hasMatch(normalized) ||
        !normalized.runes.any(_isSearchLetterOrDigit)) {
      throw const FormatException('Search query is empty or unsafe.');
    }
    return normalized;
  }

  /// Uses the same complete invisible/control-character policy as local
  /// catalog storage so remote text cannot bypass the local safety boundary.
  static bool hasUnsafeText(String value) => CatalogText.hasUnsafeText(value);

  static bool numericIdentifier(String value, {int maximumLength = 12}) =>
      maximumLength >= 1 &&
      RegExp('^[1-9][0-9]{0,${maximumLength - 1}}\$').hasMatch(value);

  static bool _isSearchLetterOrDigit(int rune) =>
      (rune >= 0x30 && rune <= 0x39) ||
      (rune >= 0x41 && rune <= 0x5a) ||
      (rune >= 0x61 && rune <= 0x7a) ||
      rune >= 0xc0;
}
