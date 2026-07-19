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
    expect(result.single.requiresAmountConfirmation, isFalse);
  });

  test('leaves metric amounts unresolved when they cannot be safely bound', () {
    const oats = Food(
      id: 'oats',
      name: 'Haferflocken',
      energyKcal: 370,
      proteinG: 12,
      carbsG: 60,
      fatG: 7,
      fiberG: 10,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    const banana = Food(
      id: 'banana',
      name: 'Banane',
      energyKcal: 90,
      proteinG: 1,
      carbsG: 20,
      fatG: 0,
      fiberG: 2,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    const milk = Food(
      id: 'milk',
      name: 'Milch',
      energyKcal: 50,
      proteinG: 3,
      carbsG: 5,
      fatG: 2,
      fiberG: 0,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );

    final ambiguous = const FoodTextParser().parse(
      '100 g Haferflocken und 200 g Banane',
      const [oats, banana],
    );
    expect(
      ambiguous.map((candidate) => candidate.food),
      orderedEquals([oats, banana]),
    );
    expect(ambiguous.map((candidate) => candidate.grams), everyElement(0));
    expect(
      ambiguous.map((candidate) => candidate.requiresAmountConfirmation),
      everyElement(isTrue),
    );

    final millilitres = const FoodTextParser().parse(
      '250 ml Milch',
      const [milk],
    );
    expect(millilitres.single.food, milk);
    expect(millilitres.single.grams, 0);
    expect(millilitres.single.requiresAmountConfirmation, isTrue);
  });

  test('requires confirmation for unsupported explicit quantities', () {
    for (final input in [
      '2 Vollkornbrot',
      '1kg Vollkornbrot',
      '2 L Vollkornbrot',
      '1cup Vollkornbrot',
    ]) {
      final result = const FoodTextParser().parse(input, const [bread]);

      expect(result, hasLength(1), reason: input);
      expect(result.single.grams, 0, reason: input);
      expect(result.single.requiresAmountConfirmation, isTrue, reason: input);
    }
  });

  test('does not borrow or normalize unsafe metric amounts', () {
    for (final input in [
      '100 g Haferflocken und Vollkornbrot',
      'Vollkornbrot: Protein 10 g',
      'Vollkornbrot: 10 g Protein',
      'Protein 10 g Vollkornbrot',
      '1,000 g Vollkornbrot',
      '-100 g Vollkornbrot',
      '1,234.5 g Vollkornbrot',
      '1.234,5 g Vollkornbrot',
    ]) {
      final result = const FoodTextParser().parse(input, const [bread]);

      expect(result, hasLength(1), reason: input);
      expect(result.single.grams, 0, reason: input);
      expect(result.single.requiresAmountConfirmation, isTrue, reason: input);
    }
  });

  test('does not match a catalog food inside another food name', () {
    const plainBread = Food(
      id: 'plain-bread',
      name: 'Bread',
      energyKcal: 250,
      proteinG: 9,
      carbsG: 40,
      fatG: 4,
      fiberG: 7,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );

    final result = const FoodTextParser().parse(
      '100 g gingerbread',
      const [plainBread],
    );

    expect(result, isEmpty);
  });

  test('only infers a count when it is bound to the matched food', () {
    const yogurt = Food(
      id: 'yogurt',
      name: 'Joghurt',
      energyKcal: 60,
      proteinG: 4,
      carbsG: 6,
      fatG: 2,
      fiberG: 0,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );

    final unrelatedCount = const FoodTextParser().parse(
      'Two apples and Joghurt',
      const [yogurt],
    );
    expect(unrelatedCount.single.grams, 0);
    expect(unrelatedCount.single.requiresAmountConfirmation, isTrue);

    final boundCount = const FoodTextParser().parse(
      'Zwei Portionen Joghurt',
      const [yogurt],
    );
    expect(boundCount.single.grams, 300);
    expect(boundCount.single.requiresAmountConfirmation, isFalse);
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

  test('matches a confirmed local catalog alias in free text', () {
    const breadRoll = Food(
      id: 'bread-roll',
      name: 'Bread roll',
      energyKcal: 270,
      proteinG: 9,
      carbsG: 50,
      fatG: 3,
      fiberG: 4,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );

    final result = const FoodTextParser().parse(
      '75 g Semmel',
      const [breadRoll],
      aliasesByFoodId: const {
        'bread-roll': ['Semmel'],
      },
    );

    expect(result, hasLength(1));
    expect(result.single.food, same(breadRoll));
    expect(result.single.grams, 75);
    expect(result.single.requiresAmountConfirmation, isFalse);
  });
}
