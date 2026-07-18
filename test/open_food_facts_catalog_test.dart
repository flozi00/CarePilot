import 'dart:async';

import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts bounded, display-safe Open Food Facts data', () {
    final food = OpenFoodFactsCatalog.parseProduct(
      product: _product(),
      requestedBarcode: '4001234567890',
      id: 'food-1',
    );

    expect(food, isNotNull);
    expect(food!.name, 'Haferdrink');
    expect(food.allergenTags, const ['en:milk']);
    expect(food.traceTags, const ['en:soy']);
    expect(food.allergenDataAvailable, isFalse);
    expect(food.allergenDataVersion, 3);
  });

  test('rejects C1, bidi, and zero-width product names before display', () {
    for (final unsafeName in [
      'Hafer\u0085drink',
      'Hafer\u202edrink',
      'Hafer\u200bdrink',
    ]) {
      final food = OpenFoodFactsCatalog.parseProduct(
        product: _product(productNameDe: unsafeName),
        requestedBarcode: '4001234567890',
        id: 'food-2',
      );

      expect(food, isNull, reason: 'unsafe name must fail closed');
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

        final food = OpenFoodFactsCatalog.parseProduct(
          product: product,
          requestedBarcode: '4001234567890',
          id: 'food-3',
        );

        expect(
          food,
          isNull,
          reason: '$key must not be dropped into a more permissive result',
        );
      }
    }
  });

  test('requires an exact string product barcode from Open Food Facts', () {
    for (final code in <Object?>[null, 4001234567890, '4001234567891']) {
      final product = _product()..['code'] = code;

      expect(
        OpenFoodFactsCatalog.parseProduct(
          product: product,
          requestedBarcode: '4001234567890',
          id: 'food-4',
        ),
        isNull,
      );
    }
  });

  test('does not treat a missing allergen or trace array as complete data', () {
    for (final missingField in ['allergens_tags', 'traces_tags']) {
      final product = _product()..remove(missingField);

      final food = OpenFoodFactsCatalog.parseProduct(
        product: product,
        requestedBarcode: '4001234567890',
        id: 'food-$missingField',
      );

      expect(food, isNotNull);
      expect(
        food!.allergenDataAvailable,
        isFalse,
        reason: '$missingField is required for a green verdict',
      );
      expect(
        const FoodSafetyScreening().assess(food, _glutenFreeProfile).verdict,
        ShoppingVerdict.unclear,
        reason: '$missingField must fail closed',
      );
    }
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

Map<String, Object?> _product({String productNameDe = 'Haferdrink'}) => {
  'code': '4001234567890',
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

const _glutenFreeProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'Glutenfrei / Zöliakie',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);
