import 'dart:async';
import 'dart:convert';

import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _validGtin = '4006381333931';

void main() {
  test('accepts bounded, display-safe Open Food Facts review candidates', () {
    final candidate = OpenFoodFactsCatalog.parseCandidate(
      product: _product(),
      requestedBarcode: _validGtin,
    );

    expect(candidate, isNotNull);
    expect(candidate!.name, 'Haferdrink');
    expect(candidate.barcode, _validGtin);
    expect(candidate.productMetadata.sourceGtin, _validGtin);
    expect(candidate.productMetadata.isForGtin(_validGtin), isTrue);
    expect(candidate.productMetadata.isForGtin('4001234567891'), isFalse);
    expect(candidate.productMetadata.allergenTags, const ['en:milk']);
    expect(candidate.productMetadata.traceTags, const ['en:soy']);
    expect(candidate.productMetadata.allergenDataAvailable, isFalse);
    expect(candidate.productMetadata.allergenDataVersion, 4);
    expect(candidate.toNutritionLabelDraft().name, 'Haferdrink');
  });

  test('keeps paired source-labelled serving data for review', () {
    final product = _product()
      ..['serving_size'] = '1 slice'
      ..['serving_quantity'] = 30;

    final candidate = OpenFoodFactsCatalog.parseCandidate(
      product: product,
      requestedBarcode: _validGtin,
    );

    expect(candidate?.servingSize, '1 slice');
    expect(candidate?.servingQuantity, 30);
  });

  test('rejects C1, bidi, and zero-width product names before display', () {
    for (final unsafeName in [
      'Hafer\u0085drink',
      'Hafer\u202edrink',
      'Hafer\u200bdrink',
    ]) {
      final candidate = OpenFoodFactsCatalog.parseCandidate(
        product: _product(productNameDe: unsafeName),
        requestedBarcode: _validGtin,
      );

      expect(candidate, isNull, reason: 'unsafe name must fail closed');
    }
  });

  test('rejects unsafe tags instead of silently weakening food safety', () {
    final unsafeTagLists = [
      <String>['en:mi\u202elk'],
      <String>['en:so\u0085y'],
      <String>['en:glut\u200ben'],
      <String>['en:mi\u00adlk'],
    ];
    for (final tags in unsafeTagLists) {
      for (final key in [
        'allergens_tags',
        'traces_tags',
        'ingredients_analysis_tags',
        'categories_tags',
      ]) {
        final product = _product();
        product[key] = tags;

        final candidate = OpenFoodFactsCatalog.parseCandidate(
          product: product,
          requestedBarcode: _validGtin,
        );

        expect(
          candidate,
          isNull,
          reason: '$key must not be dropped into a more permissive result',
        );
      }
    }
  });

  test('requires an exact string product barcode from Open Food Facts', () {
    for (final code in <Object?>[null, 4006381333931, '4006381333932']) {
      final product = _product()..['code'] = code;

      expect(
        OpenFoodFactsCatalog.parseCandidate(
          product: product,
          requestedBarcode: _validGtin,
        ),
        isNull,
      );
    }
  });

  test(
    'rejects an invalid requested GTIN even when the product code matches',
    () {
      for (final barcode in ['1234567', '4006381333932']) {
        expect(
          OpenFoodFactsCatalog.parseCandidate(
            product: _product(barcode: barcode),
            requestedBarcode: barcode,
          ),
          isNull,
          reason: '$barcode must not bind remote data to an invalid GTIN',
        );
      }
    },
  );

  test(
    'rejects missing or malformed required nutrition instead of inferring zero',
    () {
      const maximumByKey = <String, double>{
        'energy-kcal_100g': 1000,
        'proteins_100g': 100,
        'carbohydrates_100g': 100,
        'fat_100g': 100,
        'fiber_100g': 100,
      };

      for (final entry in maximumByKey.entries) {
        final missing = _product();
        final missingNutrients = Map<String, Object?>.from(
          missing['nutriments']! as Map<String, Object?>,
        )..remove(entry.key);
        missing['nutriments'] = missingNutrients;
        expect(
          OpenFoodFactsCatalog.parseCandidate(
            product: missing,
            requestedBarcode: _validGtin,
          ),
          isNull,
          reason: '${entry.key} is required',
        );

        for (final value in <Object?>[
          '0',
          double.nan,
          double.infinity,
          -0.1,
          entry.value + 0.1,
        ]) {
          final malformed = _product();
          final nutrients = Map<String, Object?>.from(
            malformed['nutriments']! as Map<String, Object?>,
          )..[entry.key] = value;
          malformed['nutriments'] = nutrients;

          expect(
            OpenFoodFactsCatalog.parseCandidate(
              product: malformed,
              requestedBarcode: _validGtin,
            ),
            isNull,
            reason: '${entry.key} value $value must fail closed',
          );
        }
      }

      final missingNutrients = _product()..remove('nutriments');
      expect(
        OpenFoodFactsCatalog.parseCandidate(
          product: missingNutrients,
          requestedBarcode: _validGtin,
        ),
        isNull,
      );
    },
  );

  test('rejects malformed non-null optional package fields', () {
    final malformedProducts = [
      _product()..['serving_size'] = '',
      _product()..['serving_size'] = '250\u00ad ml',
      _product()..['serving_size'] = 250,
      _product()..['serving_quantity'] = 0,
      _product()..['serving_quantity'] = double.nan,
      _product()..['serving_quantity'] = double.infinity,
      _product()..['serving_quantity'] = 10001,
      _product()..['serving_quantity'] = '250',
      _product()..['serving_size'] = '1 slice',
      _product()..['serving_quantity'] = 30,
      _product()
        ..['serving_size'] = '1 slice'
        ..['serving_quantity'] = 5001,
      _product()..['nutriscore_grade'] = '',
      _product()..['nutriscore_grade'] = 'F',
      _product()..['nutriscore_grade'] = 'AB',
      _product()..['nutriscore_grade'] = 7,
    ];

    for (final product in malformedProducts) {
      expect(
        OpenFoodFactsCatalog.parseCandidate(
          product: product,
          requestedBarcode: _validGtin,
        ),
        isNull,
      );
    }
  });

  test('does not treat a missing allergen or trace array as complete data', () {
    for (final missingField in ['allergens_tags', 'traces_tags']) {
      final product = _product()..remove(missingField);

      final candidate = OpenFoodFactsCatalog.parseCandidate(
        product: product,
        requestedBarcode: _validGtin,
      );

      expect(candidate, isNotNull);
      expect(
        candidate!.productMetadata.allergenDataAvailable,
        isFalse,
        reason: '$missingField is required for a green verdict',
      );
      expect(
        candidate.productMetadata.hasAllergenAndTraceTagArrays,
        isFalse,
        reason: '$missingField must fail closed',
      );
    }
  });

  test(
    'returns remote barcode data only as a transient review candidate',
    () async {
      const barcode = _validGtin;
      final repository = _BarcodeCatalogRepository(enabled: true);
      final catalog = OpenFoodFactsCatalog(
        repository,
        client: _RecordingClient(
          (_) => _jsonResponse({'product': _product(barcode: barcode)}),
        ),
      );

      final lookup = await catalog.lookup(barcode);

      expect(lookup, isA<OpenFoodFactsBarcodeLookup>());
      final candidate = (lookup! as OpenFoodFactsBarcodeLookup).candidate;
      expect(candidate.name, 'Haferdrink');
      expect(candidate.barcode, barcode);
      expect(repository.savedFoods, isEmpty);
      expect(repository.audits, hasLength(1));
      final audit = repository.audits.single;
      expect(audit.$1, 'external_catalog');
      expect(audit.$2, 'lookup_completed');
      expect(audit.$3, {
        'provider': 'open_food_facts_barcode',
        'action': 'lookup_barcode',
        'result_count': 1,
      });
    },
  );

  test('does not send a checksum-invalid barcode to Open Food Facts', () async {
    final client = _RecordingClient(
      (_) => fail('A checksum-invalid barcode must not reach the network.'),
    );
    final catalog = OpenFoodFactsCatalog(
      _BarcodeCatalogRepository(enabled: true),
      client: client,
    );

    final lookup = await catalog.lookup('4001234567890');

    expect(lookup, isNull);
    expect(client.requests, isEmpty);
  });

  test('keeps a locally stored non-GTIN barcode available offline', () async {
    const local = Food(
      id: 'local-non-gtin',
      name: 'Local product',
      energyKcal: 100,
      proteinG: 1,
      carbsG: 10,
      fatG: 2,
      fiberG: 3,
      confidence: DataConfidence.manufacturer,
      source: 'manual',
      barcode: '4001234567890',
    );
    final client = _RecordingClient(
      (_) => fail('A local barcode must not reach the network.'),
    );
    final catalog = OpenFoodFactsCatalog(
      _BarcodeCatalogRepository(enabled: false, cachedFood: local),
      client: client,
    );

    final lookup = await catalog.lookup(local.barcode!);

    expect(lookup, isA<LocalBarcodeFoodLookup>());
    expect((lookup! as LocalBarcodeFoodLookup).food, same(local));
    expect(client.requests, isEmpty);
  });

  test('cancels rejected barcode response streams before returning', () async {
    for (final statusCode in [404, 503]) {
      final cancelled = Completer<void>();
      final controller = StreamController<List<int>>(
        onCancel: () {
          if (!cancelled.isCompleted) cancelled.complete();
        },
      );
      final catalog = OpenFoodFactsCatalog(
        _BarcodeCatalogRepository(enabled: true),
        client: _RecordingClient(
          (_) => http.StreamedResponse(controller.stream, statusCode),
        ),
      );

      if (statusCode == 404) {
        expect(await catalog.lookup(_validGtin), isNull);
      } else {
        await expectLater(catalog.lookup(_validGtin), throwsStateError);
      }
      await cancelled.future.timeout(const Duration(seconds: 1));
      await controller.close();
    }
  });

  test('cancels an oversized declared barcode response stream', () async {
    final cancelled = Completer<void>();
    final controller = StreamController<List<int>>(
      onCancel: () {
        if (!cancelled.isCompleted) cancelled.complete();
      },
    );
    final catalog = OpenFoodFactsCatalog(
      _BarcodeCatalogRepository(enabled: true),
      client: _RecordingClient(
        (_) => http.StreamedResponse(
          controller.stream,
          200,
          contentLength: 1024 * 1024 + 1,
        ),
      ),
    );

    await expectLater(catalog.lookup(_validGtin), throwsStateError);
    await cancelled.future.timeout(const Duration(seconds: 1));
    await controller.close();
  });

  test('a total-deadline abort cancels a slow response subscription', () async {
    final cancelled = Completer<void>();
    final controller = StreamController<List<int>>(
      onCancel: () {
        if (!cancelled.isCompleted) cancelled.complete();
      },
    );
    final abort = Completer<void>();
    final read = OpenFoodFactsCatalog.readBoundedResponse(
      controller.stream,
      abort: abort,
      idleTimeout: const Duration(seconds: 1),
    );

    controller.add([1]);
    abort.complete();

    await expectLater(read, throwsA(isA<TimeoutException>()));
    await cancelled.future.timeout(const Duration(seconds: 1));
    await controller.close();
  });

  test('an oversized response aborts and cancels its subscription', () async {
    final cancelled = Completer<void>();
    final controller = StreamController<List<int>>(
      onCancel: () {
        if (!cancelled.isCompleted) {
          cancelled.complete();
        }
      },
    );
    final abort = Completer<void>();

    final read = OpenFoodFactsCatalog.readBoundedResponse(
      controller.stream,
      abort: abort,
      maximumBytes: 1,
    );
    controller.add(<int>[1, 2]);

    await expectLater(read, throwsA(isA<StateError>()));
    expect(abort.isCompleted, isTrue);
    await cancelled.future.timeout(const Duration(seconds: 1));
    await controller.close();
  });
}

Map<String, Object?> _product({
  String productNameDe = 'Haferdrink',
  String barcode = _validGtin,
}) => {
  'code': barcode,
  'product_name_de': productNameDe,
  'product_name': 'Oat drink',
  'nutriments': {
    'energy-kcal_100g': 42,
    'proteins_100g': 1,
    'carbohydrates_100g': 7,
    'fat_100g': 1,
    'fiber_100g': 1,
  },
  'allergens_tags': <String>['en:milk'],
  'traces_tags': <String>['en:soy'],
  'ingredients_analysis_tags': <String>['en:vegan'],
  'categories_tags': <String>['en:plant-based-foods'],
};

class _BarcodeCatalogRepository extends CarePilotRepository {
  _BarcodeCatalogRepository({required this.enabled, this.cachedFood})
    : super(CarePilotDatabase());

  final bool enabled;
  final Food? cachedFood;
  final savedFoods = <Food>[];
  final audits = <(String, String, Map<String, Object?>)>[];

  @override
  Future<Food?> findFoodByBarcode(String barcode) async => cachedFood;

  @override
  Future<String?> getSetting(String key) async =>
      key == 'open_food_facts_enabled' && enabled ? 'true' : null;

  @override
  Future<void> saveFood(Food food) async {
    savedFoods.add(food);
  }

  @override
  Future<void> audit(
    String category,
    String action, [
    Map<String, Object?> metadata = const {},
  ]) async {
    audits.add((category, action, Map.of(metadata)));
  }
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
    headers: const {'content-type': 'application/json'},
  );
}
