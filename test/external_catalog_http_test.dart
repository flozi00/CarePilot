import 'dart:async';
import 'dart:convert';

import 'package:carepilot/core/catalog/external_catalog_http.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'uses an allowlisted HTTPS JSON request without credentials or cookies',
    () async {
      final client = _RecordingClient((_) => _jsonResponse({'value': 'safe'}));
      final reader = ExternalCatalogHttpReader(
        permittedHosts: const {'catalog.example.test'},
        userAgent: 'CarePilot test',
        client: client,
      );

      final response = await reader.getJson(
        host: 'catalog.example.test',
        path: '/v1/search',
        queryParameters: const {'q': 'magnesium'},
      );

      expect(response, {'value': 'safe'});
      final request = client.requests.single;
      expect(request, isA<http.AbortableRequest>());
      expect(
        request.url,
        Uri.https('catalog.example.test', '/v1/search', {'q': 'magnesium'}),
      );
      expect(request.followRedirects, isFalse);
      expect(request.headers['Accept'], 'application/json');
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(request.headers.containsKey('Cookie'), isFalse);
    },
  );

  test('rejects an unpermitted host before it sends a request', () async {
    final client = _RecordingClient((_) => _jsonResponse({}));
    final reader = ExternalCatalogHttpReader(
      permittedHosts: const {'catalog.example.test'},
      userAgent: 'CarePilot test',
      client: client,
    );

    await expectLater(
      reader.getJson(host: 'other.example.test', path: '/v1/search'),
      throwsArgumentError,
    );
    expect(client.requests, isEmpty);
  });

  test('runs a request gate before sending', () async {
    final client = _RecordingClient((_) => _jsonResponse({'value': 'safe'}));
    final reader = ExternalCatalogHttpReader(
      permittedHosts: const {'catalog.example.test'},
      userAgent: 'CarePilot test',
      client: client,
    );
    var gateCalls = 0;

    await expectLater(
      reader.getJson(
        host: 'catalog.example.test',
        path: '/v1/search',
        beforeRequest: () async {
          gateCalls++;
          throw StateError('Consent was revoked.');
        },
      ),
      throwsStateError,
    );

    expect(gateCalls, 1);
    expect(client.requests, isEmpty);
  });

  test(
    'includes a hung request gate in the total deadline and never sends late',
    () async {
      final gate = Completer<void>();
      final client = _RecordingClient((_) => _jsonResponse({'value': 'safe'}));
      final reader = ExternalCatalogHttpReader(
        permittedHosts: const {'catalog.example.test'},
        userAgent: 'CarePilot test',
        headerTimeout: const Duration(milliseconds: 100),
        idleTimeout: const Duration(milliseconds: 100),
        totalTimeout: const Duration(milliseconds: 25),
        client: client,
      );

      final response = reader.getJson(
        host: 'catalog.example.test',
        path: '/v1/search',
        beforeRequest: () => gate.future,
      );
      Timer(const Duration(milliseconds: 50), gate.complete);

      await expectLater(response, throwsA(isA<TimeoutException>()));
      await Future<void>.delayed(const Duration(milliseconds: 75));
      expect(client.requests, isEmpty);
    },
  );

  test(
    'observes a request-gate failure that arrives after the deadline',
    () async {
      final gate = Completer<void>();
      final client = _RecordingClient((_) => _jsonResponse({'value': 'safe'}));
      final reader = ExternalCatalogHttpReader(
        permittedHosts: const {'catalog.example.test'},
        userAgent: 'CarePilot test',
        headerTimeout: const Duration(milliseconds: 100),
        idleTimeout: const Duration(milliseconds: 100),
        totalTimeout: const Duration(milliseconds: 25),
        client: client,
      );

      final response = reader.getJson(
        host: 'catalog.example.test',
        path: '/v1/search',
        beforeRequest: () => gate.future,
      );
      Timer(
        const Duration(milliseconds: 50),
        () => gate.completeError(StateError('late consent failure')),
      );

      await expectLater(response, throwsA(isA<TimeoutException>()));
      await Future<void>.delayed(const Duration(milliseconds: 75));
      expect(client.requests, isEmpty);
    },
  );

  test(
    'rejects non-JSON and oversized responses and cancels the stream',
    () async {
      for (final contentType in ['text/plain', 'application/jsonp']) {
        final nonJson = ExternalCatalogHttpReader(
          permittedHosts: const {'catalog.example.test'},
          userAgent: 'CarePilot test',
          client: _RecordingClient(
            (_) => http.StreamedResponse(
              Stream.value(utf8.encode('{}')),
              200,
              headers: {'content-type': contentType},
            ),
          ),
        );
        await expectLater(
          nonJson.getJson(host: 'catalog.example.test', path: '/v1/search'),
          throwsFormatException,
        );
      }

      final cancelled = Completer<void>();
      late final StreamController<List<int>> controller;
      controller = StreamController<List<int>>(
        onListen: () => controller.add(const [1, 2]),
        onCancel: () {
          if (!cancelled.isCompleted) cancelled.complete();
        },
      );
      final oversized = ExternalCatalogHttpReader(
        permittedHosts: const {'catalog.example.test'},
        userAgent: 'CarePilot test',
        maximumBytes: 1,
        client: _RecordingClient(
          (_) => http.StreamedResponse(
            controller.stream,
            200,
            headers: const {'content-type': 'application/json'},
          ),
        ),
      );
      await expectLater(
        oversized.getJson(host: 'catalog.example.test', path: '/v1/search'),
        throwsStateError,
      );
      await cancelled.future.timeout(const Duration(seconds: 1));
      await controller.close();
    },
  );

  test('times out if rejected response cleanup stalls', () async {
    final cancellationStarted = Completer<void>();
    final finishCancellation = Completer<void>();
    final controller = StreamController<List<int>>(
      onCancel: () {
        if (!cancellationStarted.isCompleted) {
          cancellationStarted.complete();
        }
        return finishCancellation.future;
      },
    );
    final reader = ExternalCatalogHttpReader(
      permittedHosts: const {'catalog.example.test'},
      userAgent: 'CarePilot test',
      headerTimeout: const Duration(milliseconds: 100),
      idleTimeout: const Duration(milliseconds: 100),
      totalTimeout: const Duration(milliseconds: 100),
      client: _RecordingClient(
        (_) => http.StreamedResponse(controller.stream, 503),
      ),
    );

    final response = reader.getJson(
      host: 'catalog.example.test',
      path: '/v1/search',
    );
    await cancellationStarted.future.timeout(const Duration(seconds: 1));

    await expectLater(response, throwsA(isA<TimeoutException>()));
    finishCancellation.complete();
    await controller.close();
  });

  testWidgets('cancels a slow response at the total deadline', (tester) async {
    final client = _TrickleClient();
    final reader = ExternalCatalogHttpReader(
      permittedHosts: const {'catalog.example.test'},
      userAgent: 'CarePilot test',
      totalTimeout: const Duration(seconds: 1),
      idleTimeout: const Duration(seconds: 2),
      client: client,
    );

    final response = reader.getJson(
      host: 'catalog.example.test',
      path: '/v1/search',
    );
    try {
      final expectation = expectLater(
        response,
        throwsA(isA<TimeoutException>()),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await expectation;

      expect(client.receivedAbortableRequest, isTrue);
      expect(client.streamCancelled, isTrue);
    } finally {
      client.close();
    }
  });

  test('enforces the header deadline', () async {
    final hangingClient = _HangingClient();
    final headerReader = ExternalCatalogHttpReader(
      permittedHosts: const {'catalog.example.test'},
      userAgent: 'CarePilot test',
      headerTimeout: const Duration(milliseconds: 25),
      totalTimeout: const Duration(seconds: 1),
      client: hangingClient,
    );
    final headerResponse = headerReader.getJson(
      host: 'catalog.example.test',
      path: '/v1/search',
    );
    await expectLater(headerResponse, throwsA(isA<TimeoutException>()));
    expect(hangingClient.receivedAbortableRequest, isTrue);
  });

  test('enforces the idle deadline and cancels the response stream', () async {
    final idleClient = _IdleClient();
    final idleReader = ExternalCatalogHttpReader(
      permittedHosts: const {'catalog.example.test'},
      userAgent: 'CarePilot test',
      idleTimeout: const Duration(milliseconds: 25),
      totalTimeout: const Duration(seconds: 1),
      client: idleClient,
    );
    final idleResponse = idleReader.getJson(
      host: 'catalog.example.test',
      path: '/v1/search',
    );
    try {
      await expectLater(idleResponse, throwsA(isA<TimeoutException>()));
      expect(idleClient.streamCancelled, isTrue);
    } finally {
      idleClient.close();
    }
  });

  test('rejects unsafe or query-language search text locally', () {
    for (final unsafe in [
      'a\u202eb',
      '\nmagnesium',
      'magnesium*',
      '"vitamin d"',
    ]) {
      expect(
        () => ExternalCatalogText.requiredSearchQuery(unsafe),
        throwsFormatException,
      );
    }
  });

  test(
    'rejects every invisible character blocked by local catalog storage',
    () {
      for (final rune in [
        0x00ad,
        0x034f,
        0x061c,
        0x180e,
        0x200b,
        0x200f,
        0x2028,
        0x2029,
        0x202a,
        0x202e,
        0x2060,
        0x2065,
        0x2066,
        0x206f,
        0xfeff,
      ]) {
        final text = 'safe${String.fromCharCode(rune)}text';
        expect(ExternalCatalogText.hasUnsafeText(text), isTrue);
        expect(
          () => ExternalCatalogJson.requiredText(text, 'remote.name'),
          throwsFormatException,
        );
      }
    },
  );
}

class _RecordingClient extends http.BaseClient {
  _RecordingClient(this._handler);

  final http.StreamedResponse Function(http.BaseRequest request) _handler;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return _handler(request);
  }
}

http.StreamedResponse _jsonResponse(Object body) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream.value(bytes),
    200,
    contentLength: bytes.length,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

class _TrickleClient extends http.BaseClient {
  var receivedAbortableRequest = false;
  var streamCancelled = false;
  Timer? _timer;
  StreamController<List<int>>? _controller;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    receivedAbortableRequest = request is http.AbortableRequest;
    final controller = StreamController<List<int>>();
    _controller = controller;
    controller.onListen = () {
      _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!controller.isClosed) controller.add(const [0x20]);
      });
    };
    controller.onCancel = () {
      streamCancelled = true;
      _timer?.cancel();
    };
    return http.StreamedResponse(
      controller.stream,
      200,
      headers: const {'content-type': 'application/json'},
    );
  }

  @override
  void close() {
    _timer?.cancel();
    _controller?.close();
  }
}

class _HangingClient extends http.BaseClient {
  var receivedAbortableRequest = false;
  final _response = Completer<http.StreamedResponse>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    receivedAbortableRequest = request is http.AbortableRequest;
    if (request case http.AbortableRequest(:final abortTrigger?)) {
      unawaited(
        abortTrigger.then<void>((_) {
          if (!_response.isCompleted) {
            _response.completeError(http.RequestAbortedException(request.url));
          }
        }),
      );
    }
    return _response.future;
  }
}

class _IdleClient extends http.BaseClient {
  var streamCancelled = false;
  StreamController<List<int>>? _controller;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final controller = StreamController<List<int>>();
    _controller = controller;
    controller.onListen = () => controller.add(const [0x7b]);
    controller.onCancel = () => streamCancelled = true;
    return http.StreamedResponse(
      controller.stream,
      200,
      headers: const {'content-type': 'application/json'},
    );
  }

  @override
  void close() {
    _controller?.close();
  }
}
