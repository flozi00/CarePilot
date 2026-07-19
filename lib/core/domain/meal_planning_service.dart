import 'food_safety_screening.dart';
import '../catalog/food_catalog_source.dart';
import 'meal_suggestion_engine.dart';
import 'models.dart';

/// A deliberately small, local planning aid. It creates one optional recipe
/// suggestion per day and never records meals or changes pantry quantities.
class MealPlanningService {
  const MealPlanningService({
    this._suggestionEngine = const MealSuggestionEngine(),
  });

  final MealSuggestionEngine _suggestionEngine;

  MealPlan build({
    required UserProfile profile,
    required NutritionSummary nutrition,
    required List<Recipe> recipes,
    required List<PantryItem> pantry,
    required List<SafetyAssessment> safetyAssessments,
    required DateTime startDate,
    NutritionDayType dayType = NutritionDayType.regular,
    int numberOfDays = 7,
  }) {
    if (numberOfDays < 1 || numberOfDays > 7) {
      throw ArgumentError.value(
        numberOfDays,
        'numberOfDays',
        'must be between 1 and 7',
      );
    }

    final suggestions = _suggestionEngine
        .rank(
          profile: profile,
          nutrition: nutrition,
          recipes: recipes,
          pantry: pantry,
          safetyAssessments: safetyAssessments,
          dayType: dayType,
        )
        .where((suggestion) => _isUsable(suggestion.recipe, profile))
        .fold(<String, RecipeSuggestion>{}, (unique, suggestion) {
          unique.putIfAbsent(suggestion.recipe.id, () => suggestion);
          return unique;
        })
        .values
        .toList(growable: false);
    if (suggestions.isEmpty) return const MealPlan(days: []);

    final firstDay = DateTime(startDate.year, startDate.month, startDate.day);
    return MealPlan(
      days: List.generate(
        numberOfDays,
        (index) => PlannedMealDay(
          date: firstDay.add(Duration(days: index)),
          suggestion: suggestions[index % suggestions.length],
        ),
      ),
    );
  }

  bool _isUsable(Recipe recipe, UserProfile profile) {
    if (recipe.id.trim().isEmpty ||
        recipe.name.trim().isEmpty ||
        recipe.items.isEmpty ||
        recipe.servings <= 0 ||
        recipe.servings > 100 ||
        recipe.prepMinutes < 0 ||
        recipe.prepMinutes > 1440) {
      return false;
    }
    const foodSafety = FoodSafetyScreening();
    return recipe.items.every((item) {
      final food = item.food;
      final nutrition = [
        food.energyKcal,
        food.proteinG,
        food.carbsG,
        food.fatG,
        food.fiberG,
      ];
      if (!item.grams.isFinite ||
          item.grams <= 0 ||
          item.grams > 20000 ||
          FoodCatalogSources.isRetiredBundledFood(food.source) ||
          food.id.trim().isEmpty ||
          food.name.trim().isEmpty ||
          nutrition.any((value) => !value.isFinite || value < 0)) {
        return false;
      }
      final verdict = foodSafety.assess(item.food, profile).verdict;
      return verdict != ShoppingVerdict.conflict &&
          verdict != ShoppingVerdict.unclear;
    });
  }
}

class MealPlan {
  const MealPlan({required this.days});

  final List<PlannedMealDay> days;

  bool get isEmpty => days.isEmpty;
}

class PlannedMealDay {
  const PlannedMealDay({required this.date, required this.suggestion});

  final DateTime date;
  final RecipeSuggestion suggestion;
}
