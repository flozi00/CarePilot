import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_list_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const oats = Food(
    id: 'oats',
    name: 'Haferflocken',
    energyKcal: 0,
    proteinG: 0,
    carbsG: 0,
    fatG: 0,
    fiberG: 0,
    confidence: DataConfidence.generic,
    source: 'test',
  );

  test(
    'subtracts pantry stock without producing negative shopping quantities',
    () {
      final result = const ShoppingListService().build(
        plan: const [
          PlannedRecipe(
            recipe: Recipe(
              id: 'porridge',
              name: 'Porridge',
              items: [MealItem(food: oats, grams: 200)],
              servings: 2,
              prepMinutes: 5,
            ),
            servings: 3,
          ),
        ],
        pantry: [
          PantryItem(
            id: 'pantry',
            food: oats,
            grams: 150,
            updatedAt: DateTime.utc(2026),
          ),
        ],
      );

      expect(result, hasLength(1));
      expect(result.single.requiredGrams, 300);
      expect(result.single.availableGrams, 150);
      expect(result.single.missingGrams, 150);
    },
  );
}
