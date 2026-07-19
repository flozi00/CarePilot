import 'package:carepilot/core/domain/meal_suggestion_engine.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const profile = UserProfile(
    id: 'profile',
    goal: 'Wohlbefinden',
    diet: 'Mischkost',
    activityLevel: 'moderat',
    caloriesVisible: false,
    completed: true,
  );
  const lentils = Food(
    id: 'lentils',
    name: 'Linsen',
    energyKcal: 116,
    proteinG: 9,
    carbsG: 20,
    fatG: 0.4,
    fiberG: 8,
    confidence: DataConfidence.generic,
    source: 'test',
  );
  const water = Food(
    id: 'water',
    name: 'Wasser',
    energyKcal: 0,
    proteinG: 0,
    carbsG: 0,
    fatG: 0,
    fiberG: 0,
    confidence: DataConfidence.generic,
    source: 'test',
  );

  test('ranks nutrient coverage before a nutritionally empty recipe', () {
    final result = const MealSuggestionEngine().rank(
      profile: profile,
      nutrition: const NutritionSummary(proteinG: 10, fiberG: 3),
      recipes: const [
        Recipe(
          id: 'water',
          name: 'Wasser',
          items: [MealItem(food: water, grams: 300)],
          servings: 1,
          prepMinutes: 0,
        ),
        Recipe(
          id: 'lentils',
          name: 'Linsengericht',
          items: [MealItem(food: lentils, grams: 250)],
          servings: 1,
          prepMinutes: 20,
        ),
      ],
      pantry: const [],
      safetyAssessments: const [],
    );

    expect(result.first.recipe.id, 'lentils');
  });

  test(
    'uses only pantry and preparation suitability for incomplete nutrition totals',
    () {
      const calorieProfile = UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden',
        diet: 'Mischkost',
        activityLevel: 'moderat',
        caloriesVisible: true,
        completed: true,
      );
      const nutrientDenseFood = Food(
        id: 'nutrient-dense',
        name: 'Nährstoffmahlzeit',
        energyKcal: 1000,
        proteinG: 100,
        carbsG: 0,
        fatG: 0,
        fiberG: 100,
        confidence: DataConfidence.generic,
        source: 'test',
      );
      const pantryRecipe = Recipe(
        id: 'pantry-water',
        name: 'Vorratswasser',
        items: [MealItem(food: water, grams: 300)],
        servings: 1,
        prepMinutes: 0,
      );
      const nutrientRecipe = Recipe(
        id: 'nutrient-dense',
        name: 'Nährstoffmahlzeit',
        items: [MealItem(food: nutrientDenseFood, grams: 100)],
        servings: 1,
        prepMinutes: 20,
      );
      final pantry = PantryItem(
        id: 'water',
        food: water,
        grams: 300,
        updatedAt: DateTime.utc(2026, 7, 19),
      );

      final result = const MealSuggestionEngine().rank(
        profile: calorieProfile,
        nutrition: const NutritionSummary(
          energyKcal: 2500,
          quickNutritionEntryCount: 1,
        ),
        recipes: const [pantryRecipe, nutrientRecipe],
        pantry: [pantry],
        safetyAssessments: const [],
      );

      expect(
        result.map((suggestion) => suggestion.recipe.id),
        orderedEquals(['pantry-water', 'nutrient-dense']),
      );
      expect(result[0].score, 20.0);
      expect(result[1].score, -1.0);
      expect(
        result[1].reasons.single.kind,
        RecipeSuggestionReasonKind.savedRecipe,
      );
      for (final suggestion in result) {
        expect(
          suggestion.limitations.first,
          RecipeSuggestionLimitation.incompleteNutritionTotals,
        );
      }
    },
  );

  test('uses the selected daily energy target when ranking recipes', () {
    const profileWithVariants = UserProfile(
      id: 'profile',
      goal: 'Wohlbefinden',
      diet: 'Mischkost',
      activityLevel: 'moderat',
      caloriesVisible: true,
      completed: true,
      calorieTarget: 3000,
      trainingCalorieTarget: 1200,
    );
    const highEnergyFood = Food(
      id: 'high-energy',
      name: 'Energieriegel',
      energyKcal: 1000,
      proteinG: 0,
      carbsG: 0,
      fatG: 0,
      fiberG: 0,
      confidence: DataConfidence.verified,
      source: 'test',
    );
    const recipe = Recipe(
      id: 'high-energy-recipe',
      name: 'Energieriegel',
      items: [MealItem(food: highEnergyFood, grams: 200)],
      servings: 1,
      prepMinutes: 0,
    );

    final regular = const MealSuggestionEngine().rank(
      profile: profileWithVariants,
      nutrition: const NutritionSummary(),
      recipes: const [recipe],
      pantry: const [],
      safetyAssessments: const [],
    );
    final training = const MealSuggestionEngine().rank(
      profile: profileWithVariants,
      nutrition: const NutritionSummary(),
      recipes: const [recipe],
      pantry: const [],
      safetyAssessments: const [],
      dayType: NutritionDayType.training,
    );

    expect(training.single.score, lessThan(regular.single.score));
  });

  test('fails closed when allergies cannot be structurally verified', () {
    const allergyProfile = UserProfile(
      id: 'profile',
      goal: 'Wohlbefinden',
      diet: 'Mischkost',
      activityLevel: 'moderat',
      caloriesVisible: false,
      completed: true,
      allergies: ['Erdnuss'],
    );
    final result = const MealSuggestionEngine().rank(
      profile: allergyProfile,
      nutrition: const NutritionSummary(),
      recipes: const [
        Recipe(
          id: 'lentils',
          name: 'Linsengericht',
          items: [MealItem(food: lentils, grams: 250)],
          servings: 1,
          prepMinutes: 20,
        ),
      ],
      pantry: const [],
      safetyAssessments: const [],
    );

    expect(result, isEmpty);
  });

  test(
    'keeps a public compatible-data tuple fail-closed without local authority',
    () {
      const allergyProfile = UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden',
        diet: 'Mischkost',
        activityLevel: 'moderat',
        caloriesVisible: false,
        completed: true,
        allergies: ['Erdnuss'],
      );
      const compatibleFood = Food(
        id: 'lentils-compatible',
        name: 'Linsen',
        energyKcal: 116,
        proteinG: 9,
        carbsG: 20,
        fatG: 0.4,
        fiberG: 8,
        confidence: DataConfidence.generic,
        source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
        barcode: '4001234567891',
        allergenDataAvailable: true,
        allergenDataVersion: FoodAllergenMetadata.currentVersion,
        allergenDataExplicitlyReviewed: true,
        allergenDataSourceArraysComplete: true,
        reviewedProductGtin: '4001234567891',
      );

      final result = const MealSuggestionEngine().rank(
        profile: allergyProfile,
        nutrition: const NutritionSummary(),
        recipes: const [
          Recipe(
            id: 'lentils',
            name: 'Linsengericht',
            items: [MealItem(food: compatibleFood, grams: 250)],
            servings: 1,
            prepMinutes: 20,
          ),
        ],
        pantry: const [],
        safetyAssessments: const [],
      );

      expect(result, isEmpty);
    },
  );
}
