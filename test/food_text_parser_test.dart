import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/domain/food_text_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bread = Food(
    id: 'bread',
    name: 'Vollkornbrot',
    energyKcal: 250,
    proteinG: 9,
    carbsG: 40,
    fatG: 4,
    fiberG: 7,
    confidence: DataConfidence.generic,
    source: 'fixture',
  );

  test('recognizes a German portion but leaves it as candidate', () {
    final result = const FoodTextParser().parse(
      'Zwei Scheiben Vollkornbrot mit Käse',
      const [bread],
    );
    expect(result, hasLength(1));
    expect(result.single.grams, 100);
    expect(result.single.confidence, lessThan(1));
  });

  test('explicit gram amount has higher confidence', () {
    final result = const FoodTextParser().parse('75 g Vollkornbrot', const [
      bread,
    ]);
    expect(result.single.grams, 75);
    expect(result.single.confidence, greaterThan(0.8));
  });

  test('matches an English display name in free text', () {
    const englishBread = Food(
      id: 'bread',
      name: 'Vollkornbrot',
      englishDisplayName: 'Whole-grain bread',
      energyKcal: 250,
      proteinG: 9,
      carbsG: 40,
      fatG: 4,
      fiberG: 7,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );

    final result = const FoodTextParser().parse(
      'Two slices of whole-grain bread',
      const [englishBread],
    );

    expect(result, hasLength(1));
    expect(result.single.food, same(englishBread));
    expect(result.single.grams, 100);
  });
}
