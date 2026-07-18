import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const profile = UserProfile(
    id: 'profile',
    goal: 'wellbeing',
    diet: 'Glutenfrei',
    activityLevel: 'moderate',
    caloriesVisible: false,
    completed: true,
  );

  Food food({
    List<String> allergens = const [],
    List<String> traces = const [],
    bool dataAvailable = true,
  }) => Food(
    id: 'food',
    name: 'Test food',
    energyKcal: 100,
    proteinG: 1,
    carbsG: 1,
    fatG: 1,
    fiberG: 1,
    confidence: DataConfidence.manufacturer,
    source: 'test',
    allergenTags: allergens,
    traceTags: traces,
    allergenDataAvailable: dataAvailable,
  );

  test('returns a conflict for a relevant declared allergen', () {
    final result = const FoodSafetyScreening().assess(
      food(allergens: const ['en:gluten']),
      profile,
    );

    expect(result.verdict, ShoppingVerdict.conflict);
    expect(result.matchedProfiles, contains('gluten'));
  });

  test('returns unclear when allergen metadata is unavailable', () {
    final result = const FoodSafetyScreening().assess(
      food(dataAvailable: false),
      profile,
    );

    expect(result.verdict, ShoppingVerdict.unclear);
  });

  test(
    'only reports no listed allergens when data is explicitly available',
    () {
      final result = const FoodSafetyScreening().assess(food(), profile);

      expect(result.verdict, ShoppingVerdict.noListedAllergens);
    },
  );

  test(
    'OCR label screening escalates a trace warning but never clears a label',
    () {
      final screening = const FoodSafetyScreening();
      final trace = screening.assessLabelText(
        'Kann Spuren von Erdnuss enthalten.',
        const UserProfile(
          id: 'peanut',
          goal: 'wellbeing',
          diet: 'mixed',
          activityLevel: 'moderate',
          caloriesVisible: false,
          completed: true,
          allergies: ['Erdnuss'],
        ),
      );
      final noMatch = screening.assessLabelText(
        'Zutaten: Wasser, Salz',
        profile,
      );

      expect(trace.verdict, ShoppingVerdict.conflict);
      expect(trace.isTraceMatch, isTrue);
      expect(noMatch.verdict, ShoppingVerdict.unclear);
    },
  );
}
