import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/domain/food_text_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bread = Food(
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

  test('requires confirmation for written portions without a source serving', () {
    for (final input in [
      'Zwei Scheiben Vollkornbrot mit Käse',
      'Fünf Scheiben Vollkornbrot',
      'A slice of Vollkornbrot',
      'Sechs Scheiben Vollkornbrot',
      'Couple slices of Vollkornbrot',
    ]) {
      final result = const FoodTextParser().parse(input, const [bread]);

      expect(result, hasLength(1), reason: input);
      expect(result.single.grams, 0, reason: input);
      expect(result.single.confidence, lessThan(1), reason: input);
      expect(
        result.single.requiresAmountConfirmation,
        isTrue,
        reason: input,
      );
    }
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

  test('requires confirmation for leading-decimal and fraction amounts', () {
    for (final input in [
      '.5 g Whole-grain bread',
      ',5 g Vollkornbrot',
      '½ g Vollkornbrot',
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

  test('accepts two-rune confirmed aliases without matching longer words', () {
    const egg = Food(
      id: 'egg',
      name: 'Neutral protein food',
      energyKcal: 150,
      proteinG: 12,
      carbsG: 1,
      fatG: 10,
      fiberG: 0,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    const aliasesByFoodId = <String, List<String>>{
      'egg': ['Ei'],
    };

    final exact = const FoodTextParser().parse(
      '50 g Ei',
      const [egg],
      aliasesByFoodId: aliasesByFoodId,
    );
    expect(exact, hasLength(1));
    expect(exact.single.food, egg);
    expect(exact.single.grams, 50);
    expect(exact.single.requiresAmountConfirmation, isFalse);

    final embedded = const FoodTextParser().parse(
      '50 g Eier',
      const [egg],
      aliasesByFoodId: aliasesByFoodId,
    );
    expect(embedded, isEmpty);
  });

  test('only infers a count from a matching source-backed serving', () {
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
      servingSize: '1 Portion (150 g)',
      servingQuantity: 150,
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

    final mismatchedMeasure = const FoodTextParser().parse(
      'Zwei Scheiben Joghurt',
      const [yogurt],
    );
    expect(mismatchedMeasure.single.grams, 0);
    expect(mismatchedMeasure.single.requiresAmountConfirmation, isTrue);
  });

  test('uses a validated serving only when free text states no amount', () {
    const sourceBread = Food(
      id: 'source-bread',
      name: 'Source bread',
      energyKcal: 250,
      proteinG: 9,
      carbsG: 40,
      fatG: 4,
      fiberG: 7,
      confidence: DataConfidence.generic,
      source: 'fixture',
      servingSize: '1 slice (30 g)',
      servingQuantity: 30,
    );
    const millilitreServing = Food(
      id: 'oat-drink',
      name: 'Oat drink',
      energyKcal: 45,
      proteinG: 1,
      carbsG: 6,
      fatG: 1,
      fiberG: 0,
      confidence: DataConfidence.generic,
      source: 'fixture',
      servingSize: '250 ml',
      servingQuantity: 250,
    );
    const nutritionFactLabel = Food(
      id: 'nutrition-fact-label',
      name: 'Fact bread',
      energyKcal: 250,
      proteinG: 9,
      carbsG: 40,
      fatG: 4,
      fiberG: 7,
      confidence: DataConfidence.generic,
      source: 'fixture',
      servingSize: 'Protein 30 g',
      servingQuantity: 30,
    );

    final amountFree = const FoodTextParser().parse(
      'Source bread',
      const [sourceBread],
    ).single;
    expect(amountFree.grams, 30);
    expect(amountFree.sourceServingLabel, '1 slice (30 g)');
    expect(amountFree.requiresAmountConfirmation, isFalse);

    final explicit = const FoodTextParser().parse(
      '75 g Source bread',
      const [sourceBread],
    ).single;
    expect(explicit.grams, 75);
    expect(explicit.sourceServingLabel, isNull);

    final counted = const FoodTextParser().parse(
      'Two slices of Source bread',
      const [sourceBread],
    ).single;
    expect(counted.grams, 60);
    expect(counted.sourceServingLabel, isNull);

    for (final food in [millilitreServing, nutritionFactLabel]) {
      final fallback = const FoodTextParser().parse(food.name, [food]).single;
      expect(fallback.grams, 100, reason: food.id);
      expect(fallback.sourceServingLabel, isNull, reason: food.id);
      expect(fallback.requiresAmountConfirmation, isFalse, reason: food.id);
    }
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
      servingSize: '1 slice (30 g)',
      servingQuantity: 30,
    );

    final result = const FoodTextParser().parse(
      'Two slices of whole-grain bread',
      const [englishBread],
    );

    expect(result, hasLength(1));
    expect(result.single.food, same(englishBread));
    expect(result.single.grams, 60);
    expect(result.single.requiresAmountConfirmation, isFalse);

    final singular = const FoodTextParser().parse(
      'A slice of whole-grain bread',
      const [englishBread],
    );
    expect(singular.single.grams, 30);
    expect(singular.single.requiresAmountConfirmation, isFalse);

    final writtenOne = const FoodTextParser().parse(
      'One slice of whole-grain bread',
      const [englishBread],
    );
    expect(writtenOne.single.grams, 30);
    expect(writtenOne.single.requiresAmountConfirmation, isFalse);

    for (final input in [
      'Five slices of whole-grain bread',
      'Fünf Scheiben Vollkornbrot',
    ]) {
      final sourceBacked = const FoodTextParser().parse(
        input,
        const [englishBread],
      );
      expect(sourceBacked.single.grams, 150, reason: input);
      expect(sourceBacked.single.requiresAmountConfirmation, isFalse);
    }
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

  test('keeps plural whole-egg aliases confirmation-only', () {
    const rawEgg = Food(
      id: 'usda-fndds-31101010',
      name: 'Ei, ganz, roh',
      englishDisplayName: 'Egg, whole, raw',
      energyKcal: 143,
      proteinG: 12.4,
      carbsG: 0.96,
      fatG: 9.96,
      fiberG: 0,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    const cookedEgg = Food(
      id: 'usda-fndds-31103010',
      name: 'Ei, ganz, gekocht oder pochiert',
      englishDisplayName: 'Egg, whole, boiled or poached',
      energyKcal: 143,
      proteinG: 12.4,
      carbsG: 0.96,
      fatG: 9.96,
      fiberG: 0,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    const eggContainingSalad = Food(
      id: 'egg-containing-salad',
      name: 'Eier-Salat',
      englishDisplayName: 'Salad with eggs',
      energyKcal: 120,
      proteinG: 5,
      carbsG: 10,
      fatG: 7,
      fiberG: 3,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    const aliases = <String, Iterable<String>>{
      'usda-fndds-31101010': ['Eier', 'eggs'],
      'usda-fndds-31103010': ['Eier', 'eggs'],
    };

    for (final input in const ['2 Eier', '2 eggs']) {
      final result = const FoodTextParser().parse(
        input,
        const [rawEgg, cookedEgg, eggContainingSalad],
        aliasesByFoodId: aliases,
      );

      expect(
        result.map((candidate) => candidate.food.id),
        unorderedEquals(const [
          'usda-fndds-31101010',
          'usda-fndds-31103010',
        ]),
        reason: input,
      );
      expect(result.map((candidate) => candidate.grams), everyElement(0));
      expect(
        result.map((candidate) => candidate.requiresAmountConfirmation),
        everyElement(isTrue),
        reason: input,
      );
    }

    final ambiguousExplicitAmount = const FoodTextParser().parse(
      '100 g eggs',
      const [rawEgg, eggContainingSalad],
      aliasesByFoodId: const {
        'usda-fndds-31101010': ['eggs'],
      },
    );
    expect(
      ambiguousExplicitAmount.map((candidate) => candidate.food.id),
      orderedEquals(const ['usda-fndds-31101010']),
    );
    expect(ambiguousExplicitAmount.single.grams, 0);
    expect(ambiguousExplicitAmount.single.requiresAmountConfirmation, isTrue);

    for (final input in const [
      '100 g Eier-Salat',
      '100 g Eier/Salat',
      '100 g eggs_salad',
    ]) {
      final compoundFood = const FoodTextParser().parse(
        input,
        const [rawEgg, cookedEgg, eggContainingSalad],
        aliasesByFoodId: aliases,
      );
      expect(
        compoundFood.map((candidate) => candidate.food.id),
        orderedEquals(const ['egg-containing-salad']),
        reason: input,
      );
      expect(compoundFood.single.grams, 100, reason: input);
      expect(
        compoundFood.single.requiresAmountConfirmation,
        isFalse,
        reason: input,
      );
    }
  });
}
