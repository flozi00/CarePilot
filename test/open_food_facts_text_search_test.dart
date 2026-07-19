import 'dart:async';
import 'dart:convert';

import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('canonicalizes ordinary German and English product punctuation', () {
    expect(
      OpenFoodFactsTextSearch.normalizeQuery(
        ' Dr. Schär – Hafer-Milch, 1.5% ',
      ),
      'Dr Schär Hafer Milch 1 5',
    );
    expect(
      OpenFoodFactsTextSearch.normalizeQuery("Ben & Jerry's Oat-Milk"),
      'Ben Jerry s Oat Milk',
    );
    expect(
      OpenFoodFactsTextSearch.normalizeQuery('Vitamin C + Zinc'),
      'Vitamin C Zinc',
    );
  });

  test('maps a brands taxonomy list into visible reviewable provenance', () {
    final product = _validProduct();
    final candidate = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [
          {
            'code': product['code'],
            'product_name': 'Kaiserbrötchen',
            'brands': const ['xx:Dr. Schär', 'Example Foods'],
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
    expect(candidate.brand, 'Dr. Schär, Example Foods');
    expect(candidate.allergenTags, const ['en:milk']);
    expect(candidate.safetyCategories, contains('caffeine'));
  });

  test('accepts a realistic raw brands_tags-style list', () {
    final hit = _validSearchHit()
      ..['brands'] = const ['nutella', 'Ferrero', 'Yum yum'];

    final candidate = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [hit],
      }),
    ).single;

    expect(candidate.brand, 'nutella, Ferrero, Yum yum');
  });

  test('accepts a bounded display-safe single brand string', () {
    final hit = _validSearchHit()..['brands'] = 'Example Foods';

    final candidate = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [hit],
      }),
    ).single;

    expect(candidate.brand, 'Example Foods');
  });

  test('selects a localized provider name in de, main, en order', () {
    final cases = <({Map<String, String> names, String expected})>[
      (
        names: const {
          'en': 'Oat drink',
          'main': 'Main oat drink',
          'de': 'Haferdrink',
        },
        expected: 'Haferdrink',
      ),
      (
        names: const {'en': 'Oat drink', 'main': 'Main oat drink'},
        expected: 'Main oat drink',
      ),
      (names: const {'en': 'Oat drink'}, expected: 'Oat drink'),
    ];

    for (final testCase in cases) {
      final hit = _validSearchHit()..['product_name'] = testCase.names;
      final candidate = OpenFoodFactsTextSearch.parseResponse(
        jsonEncode({
          'hits': [hit],
        }),
      ).single;

      expect(candidate.name, testCase.expected);
    }
  });

  test(
    'rejects unsafe, too short, and too long product queries',
    () {
      for (final query in [
        'x',
        'milk\u202e',
        'x'.padRight(81, 'x'),
        List<String>.filled(13, 'a').join(' '),
      ]) {
        expect(
          () => OpenFoodFactsTextSearch.normalizeQuery(query),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'rejects provider query syntax before it can broaden a search',
    () {
      for (final query in [
        '*:*',
        'milk?type=plain',
        'labels:organic',
        'nutrients.sugar_100g:[* TO 20]',
        '(oat OR milk)',
        '"dark chocolate"',
        r'oat\ milk',
        'oat && milk',
      ]) {
        expect(
          () => OpenFoodFactsTextSearch.normalizeQuery(query),
          throwsFormatException,
        );
      }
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
            _validProduct(productName: unsafeText),
          ),
          isNull,
          reason: 'U+${rune.toRadixString(16)} must be rejected in a candidate',
        );
      }
    },
  );

  test('accepts only Search-a-licious hits envelopes', () {
    expect(
      () => OpenFoodFactsTextSearch.parseResponse(
        jsonEncode({
          'products': [_validProduct()],
        }),
      ),
      throwsFormatException,
    );
    expect(
      () => OpenFoodFactsTextSearch.parseResponse('{"products":"invalid"}'),
      throwsFormatException,
    );
  });

  test('rejects unsafe and non-finite remote products', () {
    expect(
      OpenFoodFactsTextSearch.parseResponse(
        jsonEncode(_validResponse(productName: 'Hafer\u202edrink')),
      ),
      isEmpty,
    );
    final nonFinite = _validProduct()
      ..['nutriments'] = {'energy-kcal_100g': double.nan, 'proteins_100g': 1};
    expect(OpenFoodFactsTextSearch.parseProduct(nonFinite), isNull);
  });

  test('rejects malformed Search-a-licious hit field types', () {
    final valid = _validSearchHit();
    final malformedHits = [
      valid..['code'] = 4001234567891,
      _validSearchHit()..remove('product_name'),
      _validSearchHit()..['product_name'] = const {'fr': 'Boisson d’avoine'},
      _validSearchHit()..['product_name'] = const {'de': 1},
      _validSearchHit()..['nutriments'] = const [],
      _validSearchHit()..['brands'] = '',
      _validSearchHit()..['brands'] = 1,
      _validSearchHit()..['brands'] = 'Example\u202e Foods',
      _validSearchHit()..['brands'] = 'x'.padRight(161, 'x'),
      _validSearchHit()..['brands'] = const [],
      _validSearchHit()..['brands'] = const ['Example Foods', 1],
      _validSearchHit()
        ..['brands'] = List<String>.filled(21, 'Example Foods'),
      _validSearchHit()..['brands'] = const ['Example\u202e Foods'],
      _validSearchHit()..['nutriscore_grade'] = 1,
      _validSearchHit()..['serving_size'] = 250,
      _validSearchHit()..['serving_quantity'] = true,
    ];

    for (final hit in malformedHits) {
      expect(
        () => OpenFoodFactsTextSearch.parseResponse(
          jsonEncode({
            'hits': [hit],
          }),
        ),
        throwsFormatException,
      );
    }
    expect(
      () => OpenFoodFactsTextSearch.parseResponse(
        jsonEncode({
          'hits': const ['not-a-map'],
        }),
      ),
      throwsFormatException,
    );
    for (final field in const [
      'allergens',
      'traces_tags',
      'ingredients_analysis_tags',
      'categories',
    ]) {
      final malformed = _validSearchHit()..[field] = const ['en:milk', 1];
      expect(
        () => OpenFoodFactsTextSearch.parseResponse(
          jsonEncode({
            'hits': [malformed],
          }),
        ),
        throwsFormatException,
      );
    }
  });

  test('keeps valid results when a separate search hit is malformed', () {
    final malformed = _validSearchHit()..['nutriments'] = const [];

    final candidates = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [malformed, 'not-a-map', _validSearchHit()],
      }),
    );

    expect(candidates, hasLength(1));
    expect(candidates.single.name, 'Haferdrink');
  });

  test('rejects a nonempty response containing only malformed search hits', () {
    final malformed = _validSearchHit()..remove('product_name');

    expect(
      () => OpenFoodFactsTextSearch.parseResponse(
        jsonEncode({
          'hits': ['not-a-map', malformed],
        }),
      ),
      throwsFormatException,
    );
  });

  test('preserves a paired source serving from search hits for review', () {
    final hit = _validSearchHit()
      ..['serving_size'] = '1 bottle (250 ml)'
      ..['serving_quantity'] = '250';

    final candidate = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [hit],
      }),
    ).single;

    expect(candidate.servingSize, '1 bottle (250 ml)');
    expect(candidate.servingQuantity, 250);
  });

  test('drops partial or malformed source serving data from search hits', () {
    final malformedHits = [
      _validSearchHit()..['serving_size'] = '250 ml',
      _validSearchHit()..['serving_quantity'] = 250,
      _validSearchHit()
        ..['serving_size'] = '250 ml'
        ..['serving_quantity'] = '250 ml',
      _validSearchHit()
        ..['serving_size'] = '250\u00ad ml'
        ..['serving_quantity'] = 250,
      _validSearchHit()
        ..['serving_size'] = '250 ml'
        ..['serving_quantity'] = 5001,
    ];

    for (final hit in malformedHits) {
      expect(
        OpenFoodFactsTextSearch.parseResponse(
          jsonEncode({
            'hits': [hit],
          }),
        ),
        isEmpty,
      );
    }
  });

  test('rejects malformed grade values instead of silently stripping them', () {
    for (final grade in ['F', 'AB']) {
      final hit = _validSearchHit()..['nutriscore_grade'] = grade;

      expect(
        OpenFoodFactsTextSearch.parseResponse(
          jsonEncode({
            'hits': [hit],
          }),
        ),
        isEmpty,
      );
    }
  });

  test('keeps omitted search tag arrays fail closed', () {
    final hit = _validSearchHit()
      ..remove('allergens')
      ..remove('traces_tags');

    final metadata = OpenFoodFactsTextSearch.parseResponse(
      jsonEncode({
        'hits': [hit],
      }),
    ).single.productMetadata;

    expect(metadata.hasAllergenAndTraceTagArrays, isFalse);
    expect(metadata.allergenDataAvailable, isFalse);
  });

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

  test(
    'drops only semantically invalid hits from a mixed provider response',
    () {
      final malformed = _validSearchHit()..['categories'] = <String>[''];
      final candidates = OpenFoodFactsTextSearch.parseResponse(
        jsonEncode({
          'hits': [malformed, _validSearchHit()],
        }),
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.name, 'Haferdrink');
    },
  );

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
      'hits': List<Object?>.filled(
        OpenFoodFactsTextSearch.maximumResults + 1,
        _validSearchHit(),
      ),
    };

    expect(
      () => OpenFoodFactsTextSearch.parseResponse(jsonEncode(response)),
      throwsFormatException,
    );
  });
}

Map<String, Object?> _validResponse({String productName = 'Haferdrink'}) => {
  'hits': [_validSearchHit(productName: productName)],
};

Map<String, Object?> _validProduct({String productName = 'Haferdrink'}) => {
  'code': '4001234567891',
  'product_name': productName,
  'brands': 'Example Foods',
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

Map<String, Object?> _validSearchHit({String productName = 'Haferdrink'}) {
  final product = _validProduct(productName: productName);
  return {
    'code': product['code'],
    'product_name': product['product_name'],
    'brands': const ['Example Foods'],
    'nutriscore_grade': product['nutriscore_grade'],
    'allergens': product['allergens_tags'],
    'traces_tags': product['traces_tags'],
    'ingredients_analysis_tags': product['ingredients_analysis_tags'],
    'categories': product['categories_tags'],
    'nutriments': product['nutriments'],
  };
}
