import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test('builds an injected, bounded HTTPS request without credentials', () async {
    final client = _RecordingClient((_) => _jsonResponse(_validResponse()));
    final search = OpenFoodFactsTextSearch(client: client);

    final candidates = await search.searchExplicitly('Oat & milk?type=plain');

    final request = client.request!;
    expect(request, isA<http.AbortableRequest>());
    expect(request.url.scheme, 'https');
    expect(request.url.host, 'world.openfoodfacts.org');
    expect(request.url.path, '/cgi/search.pl');
    expect(
      request.url.queryParameters['search_terms'],
      'Oat & milk?type=plain',
    );
    expect(request.url.queryParameters['page_size'], '5');
    expect(
      request.url.queryParameters['fields'],
      'code,product_name_de,product_name,brands,nutriments,serving_size,serving_quantity,nutriscore_grade',
    );
    expect(
      request.url.queryParameters['fields'],
      isNot(contains('allergens_tags')),
    );
    expect(request.followRedirects, isFalse);
    expect(request.headers['User-Agent'], contains('CarePilot/'));
    expect(request.headers['Accept'], 'application/json');
    expect(
      request.headers.keys.map((header) => header.toLowerCase()),
      isNot(contains('authorization')),
    );
    expect(
      request.headers.keys.map((header) => header.toLowerCase()),
      isNot(contains('cookie')),
    );
    expect(candidates, hasLength(1));
    expect(candidates.single.name, 'Haferdrink');
    expect(candidates.single.brand, 'Example Foods');
    expect(candidates.single.servingSize, '250 ml');
    expect(candidates.single.servingQuantity, 250);
    expect(candidates.single.nutriScoreGrade, 'b');
    expect(candidates.single.nutritionPer100g.energyKcal, 42);
    expect(candidates.single.requiresExplicitConfirmation, isTrue);
    expect(
      candidates.single.lookupRationale,
      contains('not suitable for type-ahead'),
    );
  });

  test(
    'rejects unsafe, too short, and too long queries before the network',
    () async {
      final client = _RecordingClient((_) => _jsonResponse(_validResponse()));
      final search = OpenFoodFactsTextSearch(client: client);

      for (final query in ['x', 'milk\u202e', 'x'.padRight(81, 'x')]) {
        await expectLater(
          search.searchExplicitly(query),
          throwsFormatException,
        );
      }
      expect(client.request, isNull);
    },
  );

  test('runs a request gate before opening the network request', () async {
    final client = _RecordingClient((_) => _jsonResponse(_validResponse()));
    final search = OpenFoodFactsTextSearch(client: client);
    var gateCalls = 0;

    await expectLater(
      search.searchExplicitly(
        'oat',
        beforeRequest: () async {
          gateCalls++;
          throw StateError('Consent was revoked.');
        },
      ),
      throwsStateError,
    );

    expect(gateCalls, 1);
    expect(client.request, isNull);
  });

  test(
    'rejects every invisible character blocked by local catalog storage',
    () {
      final invisibleRunes = [
        0x01,
        0x85,
        0x00ad,
        0x034f,
        0x061c,
        0x180e,
        ...List<int>.generate(5, (offset) => 0x200b + offset),
        0x2028,
        0x2029,
        ...List<int>.generate(5, (offset) => 0x202a + offset),
        ...List<int>.generate(16, (offset) => 0x2060 + offset),
        0xfeff,
      ];

      for (final rune in invisibleRunes) {
        final unsafeText = 'oa${String.fromCharCode(rune)}t';
        expect(
          () => OpenFoodFactsTextSearch.normalizeQuery(unsafeText),
          throwsFormatException,
          reason: 'U+${rune.toRadixString(16)} must be rejected in a query',
        );
        expect(
          OpenFoodFactsTextSearch.parseProduct(
            _validProduct(productNameDe: unsafeText),
          ),
          isNull,
          reason: 'U+${rune.toRadixString(16)} must be rejected in a candidate',
        );
      }
    },
  );

  test('rejects malformed, unsafe, and non-finite remote products', () {
    expect(
      OpenFoodFactsTextSearch.parseResponse('{"products":"invalid"}'),
      isEmpty,
    );
    expect(
      OpenFoodFactsTextSearch.parseResponse(
        jsonEncode(_validResponse(productNameDe: 'Hafer\u202edrink')),
      ),
      isEmpty,
    );
    final nonFinite = _validProduct()
      ..['nutriments'] = {'energy-kcal_100g': double.nan, 'proteins_100g': 1};
    expect(OpenFoodFactsTextSearch.parseProduct(nonFinite), isNull);
  });

  test(
    'rejects malformed package metadata instead of silently stripping it',
    () {
      final malformedProducts = [
        _validProduct()..['serving_size'] = '250\u00ad ml',
        _validProduct()..['serving_quantity'] = 0,
        _validProduct()..['serving_quantity'] = '250',
        _validProduct()..['nutriscore_grade'] = 'F',
        _validProduct()..['nutriscore_grade'] = 'AB',
      ];

      for (final product in malformedProducts) {
        expect(OpenFoodFactsTextSearch.parseProduct(product), isNull);
      }
    },
  );

  test('caps an oversized streamed response and aborts the request', () async {
    final client = _RecordingClient(
      (_) => http.StreamedResponse(
        Stream.value(Uint8List(512 * 1024 + 1)),
        200,
        headers: const {'content-type': 'application/json'},
      ),
    );
    final search = OpenFoodFactsTextSearch(client: client);

    await expectLater(search.searchExplicitly('oat'), throwsStateError);
    expect(client.request, isA<http.AbortableRequest>());
  });

  test(
    'cancels early response streams for not-found and error statuses',
    () async {
      for (final statusCode in [404, 503]) {
        final cancelled = Completer<void>();
        final controller = StreamController<List<int>>(
          onCancel: () {
            if (!cancelled.isCompleted) cancelled.complete();
          },
        );
        final client = _RecordingClient(
          (_) => http.StreamedResponse(controller.stream, statusCode),
        );
        final search = OpenFoodFactsTextSearch(client: client);

        if (statusCode == 404) {
          expect(await search.searchExplicitly('oat'), isEmpty);
        } else {
          await expectLater(search.searchExplicitly('oat'), throwsStateError);
        }
        await cancelled.future.timeout(const Duration(seconds: 1));
        await controller.close();
      }
    },
  );

  test(
    'cancels an early response stream when content length is too large',
    () async {
      final cancelled = Completer<void>();
      final controller = StreamController<List<int>>(
        onCancel: () {
          if (!cancelled.isCompleted) cancelled.complete();
        },
      );
      final client = _RecordingClient(
        (_) => http.StreamedResponse(
          controller.stream,
          200,
          contentLength: 512 * 1024 + 1,
        ),
      );
      final search = OpenFoodFactsTextSearch(client: client);

      await expectLater(search.searchExplicitly('oat'), throwsStateError);
      await cancelled.future.timeout(const Duration(seconds: 1));
      await controller.close();
    },
  );

  test('cancels a non-JSON response stream before decoding', () async {
    final cancelled = Completer<void>();
    final controller = StreamController<List<int>>(
      onCancel: () {
        if (!cancelled.isCompleted) cancelled.complete();
      },
    );
    final client = _RecordingClient(
      (_) => http.StreamedResponse(
        controller.stream,
        200,
        headers: const {'content-type': 'text/html; charset=utf-8'},
      ),
    );
    final search = OpenFoodFactsTextSearch(client: client);

    await expectLater(search.searchExplicitly('oat'), throwsFormatException);
    await cancelled.future.timeout(const Duration(seconds: 1));
    await controller.close();
  });

  test('cancels an idle response when its total deadline aborts', () async {
    final cancelled = Completer<void>();
    final controller = StreamController<List<int>>(
      onCancel: () {
        if (!cancelled.isCompleted) cancelled.complete();
      },
    );
    final abort = Completer<void>();
    final result = OpenFoodFactsTextSearch.readBoundedResponse(
      controller.stream,
      abort: abort,
      idleTimeout: const Duration(seconds: 1),
    );

    abort.complete();

    await expectLater(result, throwsA(isA<TimeoutException>()));
    await cancelled.future.timeout(const Duration(seconds: 1));
    await controller.close();
  });

  test('rejects envelopes exceeding the requested page size', () {
    final response = {
      'products': List<Object?>.filled(
        OpenFoodFactsTextSearch.maximumResults + 1,
        _validProduct(),
      ),
    };

    expect(
      OpenFoodFactsTextSearch.parseResponse(jsonEncode(response)),
      isEmpty,
    );
  });
}

Map<String, Object?> _validResponse({String productNameDe = 'Haferdrink'}) => {
  'products': [_validProduct(productNameDe: productNameDe)],
};

Map<String, Object?> _validProduct({String productNameDe = 'Haferdrink'}) => {
  'code': '4001234567890',
  'product_name_de': productNameDe,
  'product_name': 'Oat drink',
  'brands': 'Example Foods',
  'serving_size': '250 ml',
  'serving_quantity': 250,
  'nutriscore_grade': 'B',
  'nutriments': {
    'energy-kcal_100g': 42,
    'proteins_100g': 1,
    'carbohydrates_100g': 7,
    'fat_100g': 1,
    'fiber_100g': 1,
  },
};

class _RecordingClient extends http.BaseClient {
  _RecordingClient(this._handler);

  final http.StreamedResponse Function(http.BaseRequest request) _handler;
  http.BaseRequest? request;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    this.request = request;
    return _handler(request);
  }
}

http.StreamedResponse _jsonResponse(Object body) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream.value(bytes),
    200,
    contentLength: bytes.length,
    headers: const {'content-type': 'application/json'},
  );
}
