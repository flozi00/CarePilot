import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'builds a private, relevance-ranked HTTPS request without credentials',
    () async {
      final client = _RecordingClient((_) => _jsonResponse(_validResponse()));
      final search = OpenFoodFactsTextSearch(client: client);

      final candidates = await search.searchExplicitly('Oat & milk?type=plain');

      final request = client.request! as http.Request;
      expect(request, isA<http.AbortableRequest>());
      expect(request.method, 'POST');
      expect(request.url.scheme, 'https');
      expect(request.url.host, 'search.openfoodfacts.org');
      expect(request.url.path, '/search');
      expect(request.url.queryParameters, isEmpty);
      expect(request.url.toString(), isNot(contains('Oat')));
      expect(jsonDecode(request.body), {
        'q': 'Oat & milk?type=plain',
        'page_size': 5,
        'fields': [
          'code',
          'product_name',
          'brands',
          'nutriments',
          'allergens',
          'ingredients_analysis_tags',
          'traces_tags',
          'categories',
          'nutriscore_grade',
        ],
        'langs': ['de', 'en', 'main'],
        'boost_phrase': true,
      });
      expect(request.followRedirects, isFalse);
      expect(request.headers['User-Agent'], contains('CarePilot/'));
      expect(request.headers['Accept'], 'application/json');
      expect(request.headers['Content-Type'], 'application/json');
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
      expect(candidates.single.productMetadata.sourceGtin, '4001234567891');
      expect(candidates.single.allergenTags, const ['en:milk']);
      expect(candidates.single.traceTags, const ['en:soy']);
      expect(candidates.single.ingredientAnalysisTags, const ['en:vegan']);
      expect(candidates.single.safetyCategories, const [
        'alcohol',
        'grapefruit',
        'caffeine',
        'vitamin-k-rich',
      ]);
      expect(candidates.single.allergenDataAvailable, isFalse);
      expect(
        candidates.single.productMetadata.hasAllergenAndTraceTagArrays,
        isTrue,
      );
      expect(
        candidates.single.productMetadata.canConfirmNoListedAllergens,
        isTrue,
      );
      expect(candidates.single.allergenDataVersion, 4);
      expect(candidates.single.requiresExplicitConfirmation, isTrue);
      expect(
        candidates.single.lookupRationale,
        contains('not suitable for type-ahead'),
      );
    },
  );

  test(
    'sends German brand-and-product queries as phrase-boosted searches',
    () async {
      for (final query in [
        'dr schaer kaisersemmeln',
        'schaer körner brötchen',
        'schaer ciabatta',
      ]) {
        final client = _RecordingClient((_) => _jsonResponse(_validResponse()));

        await OpenFoodFactsTextSearch(client: client).searchExplicitly(query);

        final body =
            jsonDecode((client.request! as http.Request).body)
                as Map<String, Object?>;
        expect(body['q'], query);
        expect(body['langs'], ['de', 'en', 'main']);
        expect(body['boost_phrase'], isTrue);
      }
    },
  );

  test('maps a localized search hit into a reviewable product candidate', () {
    final product = _validProduct();
    final candidate = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [
          {
            'code': product['code'],
            'product_name': const {
              'de': 'Kaiserbrötchen',
              'main': 'Kaiser roll',
            },
            'brands': const ['xx:Dr. Schär'],
            'nutriments': product['nutriments'],
            'allergens': product['allergens_tags'],
            'traces_tags': product['traces_tags'],
            'ingredients_analysis_tags': product['ingredients_analysis_tags'],
            'categories': product['categories_tags'],
            'nutriscore_grade': product['nutriscore_grade'],
          },
        ],
      }),
    ).single;

    expect(candidate.name, 'Kaiserbrötchen');
    expect(candidate.brand, 'Dr. Schär');
    expect(candidate.allergenTags, const ['en:milk']);
    expect(candidate.safetyCategories, contains('caffeine'));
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

  test('requires a real GTIN for every parsed remote candidate', () {
    for (final code in [
      '123',
      '12345678',
      '4001234567890',
      '400123456789012',
    ]) {
      expect(
        OpenFoodFactsTextSearch.parseProduct(_validProduct()..['code'] = code),
        isNull,
        reason: '$code must not become a reviewable remote candidate',
      );
    }

    expect(OpenFoodFactsTextSearch.parseProduct(_validProduct()), isNotNull);
  });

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
        0x0a,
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
      () => OpenFoodFactsTextSearch.parseResponse('{"products":"invalid"}'),
      throwsFormatException,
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
        _validProduct()..remove('serving_size'),
        _validProduct()..remove('serving_quantity'),
        _validProduct()
          ..['serving_size'] = '1 slice'
          ..['serving_quantity'] = 5001,
        _validProduct()..['nutriscore_grade'] = 'F',
        _validProduct()..['nutriscore_grade'] = 'AB',
      ];

      for (final product in malformedProducts) {
        expect(OpenFoodFactsTextSearch.parseProduct(product), isNull);
      }
    },
  );

  test('rejects malformed product-safety metadata rather than dropping it', () {
    const tagFields = [
      'allergens_tags',
      'traces_tags',
      'ingredients_analysis_tags',
      'categories_tags',
    ];
    final malformedValues = <Object?>[
      'en:milk',
      <Object?>[''],
      <Object?>['en:mi\u202elk'],
      <Object?>[7],
      List<String>.filled(101, 'en:milk'),
      <String>['x'.padRight(121, 'x')],
    ];

    for (final key in tagFields) {
      for (final value in malformedValues) {
        final product = _validProduct()..[key] = value;
        expect(
          OpenFoodFactsTextSearch.parseProduct(product),
          isNull,
          reason: '$key must fail closed',
        );
      }
    }
  });

  test(
    'rejects source tags that could overflow an immutable meal snapshot',
    () {
      final product = _validProduct()
        ..['allergens_tags'] = List<String>.generate(
          100,
          (index) =>
              'en:${index.toString().padLeft(3, '0')}'.padRight(120, 'a'),
        );

      expect(OpenFoodFactsTextSearch.parseProduct(product), isNull);
    },
  );

  test('keeps partial source tags but marks allergen data unavailable', () {
    for (final missingField in ['allergens_tags', 'traces_tags']) {
      final product = _validProduct()..remove(missingField);

      final candidate = OpenFoodFactsTextSearch.parseProduct(product);

      expect(candidate, isNotNull);
      expect(candidate!.allergenDataAvailable, isFalse);
      expect(candidate.allergenDataVersion, 4);
      expect(candidate.ingredientAnalysisTags, const ['en:vegan']);
      expect(candidate.safetyCategories, contains('caffeine'));
    }
  });

  test('drops only malformed products from a mixed provider response', () {
    final malformed = _validProduct()..['categories_tags'] = <String>[''];
    final candidates = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'products': [malformed, _validProduct()],
      }),
    );

    expect(candidates, hasLength(1));
    expect(candidates.single.name, 'Haferdrink');
  });

  test('maps only exact vetted provider categories to safety categories', () {
    final candidate = OpenFoodFactsTextSearch.parseProduct(
      _validProduct()..['categories_tags'] = <String>['en:unknown'],
    );

    expect(candidate, isNotNull);
    expect(candidate!.safetyCategories, isEmpty);

    final ambiguous = OpenFoodFactsTextSearch.parseProduct(
      _validProduct()
        ..['categories_tags'] = <String>[
          'en:non-alcoholic-beverages',
          'en:coffee',
        ],
    );
    expect(ambiguous, isNotNull);
    expect(ambiguous!.safetyCategories, isEmpty);
  });

  test('freezes source-derived product metadata', () {
    final candidate = OpenFoodFactsTextSearch.parseProduct(_validProduct());

    expect(candidate, isNotNull);
    expect(
      () => candidate!.productMetadata.allergenTags.add('en:gluten'),
      throwsUnsupportedError,
    );
  });

  test(
    'requires an explicit package review before metadata can be complete',
    () {
      final metadata = OpenFoodFactsTextSearch.parseProduct(
        _validProduct(),
      )!.productMetadata;

      expect(metadata.allergenDataAvailable, isFalse);
      expect(
        metadata.afterExplicitPackageReview().allergenDataAvailable,
        isTrue,
      );

      final unknownTerms = OpenFoodFactsTextSearch.parseProduct(
        _validProduct()..['allergens_tags'] = <String>['en:unmapped-allergen'],
      )!.productMetadata;
      expect(unknownTerms.canConfirmNoListedAllergens, isFalse);
      expect(
        unknownTerms.afterExplicitPackageReview().allergenDataAvailable,
        isFalse,
      );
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
      () => OpenFoodFactsTextSearch.parseResponse(jsonEncode(response)),
      throwsFormatException,
    );
  });
}

Map<String, Object?> _validResponse({String productNameDe = 'Haferdrink'}) => {
  'products': [_validProduct(productNameDe: productNameDe)],
};

Map<String, Object?> _validProduct({String productNameDe = 'Haferdrink'}) => {
  'code': '4001234567891',
  'product_name_de': productNameDe,
  'product_name': 'Oat drink',
  'brands': 'Example Foods',
  'serving_size': '250 ml',
  'serving_quantity': 250,
  'nutriscore_grade': 'B',
  'allergens_tags': <String>['en:milk'],
  'traces_tags': <String>['en:soy'],
  'ingredients_analysis_tags': <String>['en:vegan'],
  'categories_tags': <String>[
    'en:alcoholic-beverages',
    'en:grapefruits',
    'en:caffeinated-beverages',
    'en:vitamin-k-rich-foods',
  ],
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
