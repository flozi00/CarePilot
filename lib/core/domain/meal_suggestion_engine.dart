import '../catalog/food_catalog_source.dart';
import 'food_safety_screening.dart';
import 'models.dart';

enum RecipeSuggestionLimitation {
  incompleteNutritionTotals,
  dietaryCompatibility,
}

enum RecipeSuggestionReasonKind { protein, fiber, pantry, savedRecipe }

class RecipeSuggestionReason {
  const RecipeSuggestionReason(this.kind, {this.value});

  final RecipeSuggestionReasonKind kind;
  final double? value;
}

class RecipeSuggestion {
  const RecipeSuggestion({
    required this.recipe,
    required this.score,
    required this.reasons,
    required this.pantryCoverage,
    required this.limitations,
  });

  final Recipe recipe;
  final double score;

  /// Presentation localizes this structured evidence for the current locale.
  final List<RecipeSuggestionReason> reasons;
  final double pantryCoverage;

  /// Semantic limitations are localized only at the presentation boundary.
  /// The ranking engine must not leak one language into another UI.
  final List<RecipeSuggestionLimitation> limitations;
}

class MealSuggestionEngine {
  const MealSuggestionEngine();

  List<RecipeSuggestion> rank({
    required UserProfile profile,
    required NutritionSummary nutrition,
    required List<Recipe> recipes,
    required List<PantryItem> pantry,
    required List<SafetyAssessment> safetyAssessments,
    NutritionDayType dayType = NutritionDayType.regular,
  }) {
    if (safetyAssessments.any(
      (assessment) =>
          assessment.severity == SafetySeverity.critical ||
          assessment.severity == SafetySeverity.major,
    )) {
      return const [];
    }
    final pantryByFood = {
      for (final item in pantry)
        if (!FoodCatalogSources.isRetiredBundledFood(item.food.source))
          item.food.id: item.grams,
    };
    final canRankNutritionally = !nutrition.hasIncompleteNutrientData;
    final proteinTarget = profile.proteinTargetFor(dayType);
    final energyTarget = profile.calorieTargetFor(dayType);
    final proteinGap = canRankNutritionally
        ? (proteinTarget - nutrition.proteinG).clamp(0.0, proteinTarget)
        : 0.0;
    final fiberGap = canRankNutritionally
        ? (profile.fiberTarget - nutrition.fiberG).clamp(
            0.0,
            profile.fiberTarget,
          )
        : 0.0;
    final result = <RecipeSuggestion>[];
    const foodSafety = FoodSafetyScreening();
    for (final recipe in recipes) {
      if (recipe.items.isEmpty ||
          recipe.servings <= 0 ||
          recipe.items.any(
            (item) => FoodCatalogSources.isRetiredBundledFood(item.food.source),
          )) {
        continue;
      }
      final hasUnresolvedFoodConstraint = recipe.items.any((item) {
        final verdict = foodSafety.assess(item.food, profile).verdict;
        return verdict == ShoppingVerdict.conflict ||
            verdict == ShoppingVerdict.unclear;
      });
      if (hasUnresolvedFoodConstraint) continue;
      var protein = 0.0;
      var fiber = 0.0;
      var energy = 0.0;
      var requiredGrams = 0.0;
      var availableGrams = 0.0;
      for (final item in recipe.items) {
        final perServingGrams = item.grams / recipe.servings;
        final scaled = item.food.scaled(perServingGrams);
        protein += scaled.proteinG;
        fiber += scaled.fiberG;
        energy += scaled.energyKcal;
        requiredGrams += perServingGrams;
        availableGrams += (pantryByFood[item.food.id] ?? 0).clamp(
          0,
          perServingGrams,
        );
      }
      final pantryCoverage = requiredGrams == 0
          ? 0.0
          : availableGrams / requiredGrams;
      var score = 0.0;
      if (proteinGap > 0) {
        score += protein.clamp(0, proteinGap) / proteinGap * 45;
      }
      if (fiberGap > 0) {
        score += fiber.clamp(0, fiberGap) / fiberGap * 45;
      }
      score += pantryCoverage * 20;
      score -= (recipe.prepMinutes / 20).clamp(0, 10);
      if (canRankNutritionally &&
          profile.caloriesVisible &&
          nutrition.energyKcal + energy > energyTarget * 1.2) {
        score -= 30;
      }
      final reasons = <RecipeSuggestionReason>[
        if (proteinGap > 0 && protein > 0)
          RecipeSuggestionReason(
            RecipeSuggestionReasonKind.protein,
            value: protein,
          ),
        if (fiberGap > 0 && fiber > 0)
          RecipeSuggestionReason(
            RecipeSuggestionReasonKind.fiber,
            value: fiber,
          ),
        if (pantryCoverage > 0)
          RecipeSuggestionReason(
            RecipeSuggestionReasonKind.pantry,
            value: pantryCoverage * 100,
          ),
      ];
      if (reasons.isEmpty) {
        reasons.add(
          const RecipeSuggestionReason(RecipeSuggestionReasonKind.savedRecipe),
        );
      }
      result.add(
        RecipeSuggestion(
          recipe: recipe,
          score: score,
          reasons: reasons,
          pantryCoverage: pantryCoverage,
          limitations: [
            if (!canRankNutritionally)
              RecipeSuggestionLimitation.incompleteNutritionTotals,
            RecipeSuggestionLimitation.dietaryCompatibility,
          ],
        ),
      );
    }
    result.sort((a, b) {
      final score = b.score.compareTo(a.score);
      return score != 0 ? score : a.recipe.name.compareTo(b.recipe.name);
    });
    return result.take(3).toList(growable: false);
  }
}
