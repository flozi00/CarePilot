import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('copy batch persists the current foods that were reviewed', () {
    final staleFood = _food(name: 'Old label', allergens: const ['en:gluten']);
    final currentFood = _food(name: 'Updated label');
    final writes = <MealWrite>[
      (
        items: [MealItem(food: staleFood, grams: 120)],
        eatenAt: DateTime.utc(2026, 7, 18, 8),
        label: 'Breakfast',
        slot: MealSlot.breakfast,
      ),
      (
        items: [MealItem(food: staleFood, grams: 40)],
        eatenAt: DateTime.utc(2026, 7, 18, 12),
        label: 'Lunch',
        slot: MealSlot.lunch,
      ),
    ];

    final rebuilt = rebuildCopiedMealWritesWithCurrentItems(writes, [
      MealItem(food: currentFood, grams: 120),
      MealItem(food: currentFood, grams: 40),
    ]);

    expect(rebuilt, hasLength(2));
    expect(rebuilt[0].items.single.food.name, 'Updated label');
    expect(rebuilt[1].items.single.food.name, 'Updated label');
    expect(rebuilt[0].items.single.grams, 120);
    expect(rebuilt[1].items.single.grams, 40);
    expect(writes[0].items.single.food.name, 'Old label');
  });

  test('copy batch refuses an item-count mismatch before persistence', () {
    final writes = <MealWrite>[
      (
        items: [MealItem(food: _food(), grams: 100)],
        eatenAt: DateTime.utc(2026, 7, 18),
        label: null,
        slot: null,
      ),
    ];

    expect(
      () => rebuildCopiedMealWritesWithCurrentItems(writes, const []),
      throwsStateError,
    );
  });
}

Food _food({String name = 'Food', List<String> allergens = const []}) => Food(
  id: 'food-1',
  name: name,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: 'test',
  allergenTags: allergens,
  allergenDataAvailable: true,
);
