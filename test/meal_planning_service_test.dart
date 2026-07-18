import 'package:carepilot/core/domain/meal_planning_service.dart';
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
  const proteinFood = Food(
    id: 'beans',
    name: 'Bohnen',
    energyKcal: 120,
    proteinG: 10,
    carbsG: 15,
    fatG: 1,
    fiberG: 8,
    confidence: DataConfidence.verified,
    source: 'test',
  );
  const grainFood = Food(
    id: 'grain',
    name: 'Hafer',
    energyKcal: 350,
    proteinG: 8,
    carbsG: 60,
    fatG: 6,
    fiberG: 10,
    confidence: DataConfidence.verified,
    source: 'test',
  );
  const recipes = [
    Recipe(
      id: 'beans',
      name: 'Bohnenpfanne',
      items: [MealItem(food: proteinFood, grams: 240)],
      servings: 2,
      prepMinutes: 15,
    ),
    Recipe(
      id: 'oats',
      name: 'Haferbrei',
      items: [MealItem(food: grainFood, grams: 160)],
      servings: 2,
      prepMinutes: 5,
    ),
  ];

  const service = MealPlanningService();

  test('builds a deterministic seven-day draft from usable suggestions', () {
    final plan = service.build(
      profile: profile,
      nutrition: const NutritionSummary(),
      recipes: recipes,
      pantry: const [],
      safetyAssessments: const [],
      startDate: DateTime(2026, 7, 18, 23, 59),
    );

    expect(plan.days, hasLength(7));
    expect(plan.days.first.date, DateTime(2026, 7, 18));
    expect(plan.days.last.date, DateTime(2026, 7, 24));
    expect(
      plan.days[0].suggestion.recipe.id,
      plan.days[2].suggestion.recipe.id,
    );
    expect(
      plan.days[1].suggestion.recipe.id,
      plan.days[3].suggestion.recipe.id,
    );
    expect(plan.days.map((day) => day.suggestion.recipe.id).toSet(), {
      'beans',
      'oats',
    });
  });

  test('fails closed when an important safety assessment is active', () {
    final plan = service.build(
      profile: profile,
      nutrition: const NutritionSummary(),
      recipes: recipes,
      pantry: const [],
      safetyAssessments: const [
        SafetyAssessment(
          severity: SafetySeverity.major,
          title: 'Prüfung nötig',
          problem: 'Test',
          action: 'Abklären',
          evidenceQuality: 'test',
          source: 'test',
          reviewedAt: null,
          ruleId: 'test',
        ),
      ],
      startDate: DateTime(2026, 7, 18),
    );

    expect(plan, isA<MealPlan>());
    expect(plan.isEmpty, isTrue);
  });

  test('does not include malformed recipes even if callers supply one', () {
    const malformed = Recipe(
      id: 'malformed',
      name: ' ',
      items: [MealItem(food: proteinFood, grams: 100)],
      servings: 1,
      prepMinutes: 5,
    );

    final plan = service.build(
      profile: profile,
      nutrition: const NutritionSummary(),
      recipes: const [malformed],
      pantry: const [],
      safetyAssessments: const [],
      startDate: DateTime(2026, 7, 18),
    );

    expect(plan.isEmpty, isTrue);
  });

  test('returns an empty plan when no recipes are supplied', () {
    final plan = service.build(
      profile: profile,
      nutrition: const NutritionSummary(),
      recipes: const [],
      pantry: const [],
      safetyAssessments: const [],
      startDate: DateTime(2026, 7, 18),
    );

    expect(plan.isEmpty, isTrue);
  });

  test('rejects unsupported planning ranges', () {
    expect(
      () => service.build(
        profile: profile,
        nutrition: const NutritionSummary(),
        recipes: recipes,
        pantry: const [],
        safetyAssessments: const [],
        startDate: DateTime(2026, 7, 18),
        numberOfDays: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => service.build(
        profile: profile,
        nutrition: const NutritionSummary(),
        recipes: recipes,
        pantry: const [],
        safetyAssessments: const [],
        startDate: DateTime(2026, 7, 18),
        numberOfDays: 8,
      ),
      throwsArgumentError,
    );
  });
}
