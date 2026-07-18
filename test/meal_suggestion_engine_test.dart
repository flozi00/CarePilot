import 'package:carepilot/core/domain/meal_suggestion_engine.dart';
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
    'allows an allergen-profiled recipe only with explicit compatible data',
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
        source: 'test',
        allergenDataAvailable: true,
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

      expect(result, hasLength(1));
    },
  );
}
