import '../catalog/food_catalog_source.dart';
import 'models.dart';

class PlannedRecipe {
  const PlannedRecipe({required this.recipe, this.servings = 1});

  final Recipe recipe;
  final double servings;
}

class ShoppingListItem {
  const ShoppingListItem({
    required this.food,
    required this.requiredGrams,
    required this.availableGrams,
  });

  final Food food;
  final double requiredGrams;
  final double availableGrams;

  double get missingGrams =>
      (requiredGrams - availableGrams).clamp(0, double.infinity).toDouble();
}

class ShoppingListService {
  const ShoppingListService();

  List<ShoppingListItem> build({
    required List<PlannedRecipe> plan,
    required List<PantryItem> pantry,
  }) {
    final required = <String, ({Food food, double grams})>{};
    for (final planned in plan) {
      if (!planned.servings.isFinite || planned.servings <= 0) continue;
      final recipe = planned.recipe;
      if (recipe.servings <= 0 ||
          recipe.items.isEmpty ||
          recipe.items.any(
            (item) =>
                FoodCatalogSources.isRetiredBundledFood(item.food.source),
          )) {
        continue;
      }
      final factor = planned.servings / recipe.servings;
      for (final item in recipe.items) {
        if (!item.grams.isFinite || item.grams <= 0) continue;
        final prior = required[item.food.id];
        required[item.food.id] = (
          food: item.food,
          grams: (prior?.grams ?? 0) + item.grams * factor,
        );
      }
    }
    final available = <String, double>{};
    for (final item in pantry) {
      if (FoodCatalogSources.isRetiredBundledFood(item.food.source)) continue;
      available.update(
        item.food.id,
        (grams) => (grams + item.grams).clamp(0, double.infinity).toDouble(),
        ifAbsent: () => item.grams.clamp(0, double.infinity).toDouble(),
      );
    }
    final result =
        required.values
            .map(
              (item) => ShoppingListItem(
                food: item.food,
                requiredGrams: item.grams,
                availableGrams: available[item.food.id] ?? 0,
              ),
            )
            .where((item) => item.missingGrams > 0.01)
            .toList(growable: false)
          ..sort((a, b) => a.food.name.compareTo(b.food.name));
    return result;
  }
}
