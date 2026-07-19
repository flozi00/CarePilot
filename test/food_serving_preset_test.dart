import 'package:carepilot/core/domain/food_serving_preset.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = FoodServingPresetParser();

  test('extracts one explicit English serving label and quantity', () {
    final preset = parser.parse('''
      Nutrition facts
      Serving size: 1 slice (30 g)
      Energy 120 kcal
    ''');

    expect(preset?.label, '1 slice (30 g)');
    expect(preset?.quantity, 30);
  });

  test('extracts one explicit German serving label and quantity', () {
    final preset = parser.parse('''
      Nährwertangaben
      Portionsgröße: 1 Scheibe (30 g)
      Energie 42 kcal
    ''');

    expect(preset?.label, '1 Scheibe (30 g)');
    expect(preset?.quantity, 30);
  });

  test(
    'does not invent household or millilitre conversions from free text',
    () {
      expect(parser.parse('I ate 1 slice of bread'), isNull);
      expect(parser.parse('Serving size: 1 slice'), isNull);
      expect(parser.parse('Portionsgröße: 1 Tasse'), isNull);
      expect(parser.parse('Serving size: 250 ml'), isNull);
    },
  );

  test('rejects ambiguous, malformed, and implausible label quantities', () {
    expect(parser.parse('Serving size: 30 g / 250 ml'), isNull);
    expect(parser.parse('Serving size: 30 g\nPortionsgröße: 30 g'), isNull);
    expect(parser.parse('Serving size: 0 g'), isNull);
    expect(parser.parse('Serving size: 5001 g'), isNull);
    expect(parser.parse('Serving size: 1,000 g'), isNull);
    expect(parser.parse('Serving size: 1.000 g'), isNull);
    expect(parser.parse('Serving size: 1,234.5 g'), isNull);
    expect(parser.parse('Serving size: 1.234,5 g'), isNull);
  });

  test('keeps source metadata separate from a grams-based preset', () {
    expect(
      FoodServingSourceMetadata.tryCreate(label: '1 slice', quantity: 30),
      isNotNull,
    );
    expect(
      FoodServingSourceMetadata.tryCreate(label: '250 ml', quantity: 250),
      isNotNull,
    );
    expect(FoodServingPreset.tryCreate(label: '1 slice', quantity: 30), isNull);
    expect(FoodServingPreset.tryCreate(label: '250 ml', quantity: 250), isNull);
    expect(
      FoodServingPreset.tryCreate(label: '1 slice (30 g)', quantity: 30),
      isNotNull,
    );
    expect(
      FoodServingPreset.tryCreate(label: '1 slice (30 g)', quantity: 31),
      isNull,
    );
  });

  test('does not treat nutrient lines as serving presets', () {
    for (final label in [
      'Protein 30 g',
      'Eiweiß 30 g',
      'Fett 30 g',
      '30 g protein',
      'Per serving: Protein 30 g',
      'Serving: Fett 30 g',
      '1 serving contains 30 g protein',
      '1 Portion enthält 30 g Eiweiß',
      '1 Portion enthält 30 g gesättigte Fettsäuren',
      'Serving: 30 g saturates',
    ]) {
      expect(
        FoodServingPreset.tryCreate(label: label, quantity: 30),
        isNull,
        reason: '$label is nutrition data, not a serving label',
      );
    }
  });

  test('does not treat per-100 g nutrition bases as serving presets', () {
    for (final label in [
      'Nutrition per 100 g',
      'Nutritional values per 100 g',
      'Nährwerte pro 100 g',
      'Nährwerte je 100 g',
    ]) {
      expect(
        FoodServingPreset.tryCreate(label: label, quantity: 100),
        isNull,
        reason: '$label is a nutrition basis, not a serving label',
      );
    }
  });

  test('keeps explicit gram amounts per serving as presets', () {
    for (final source in [
      'Serving size: 30 g / serving',
      'Serving size: 30 g per serving',
      'Serving size: 30 g / 1 serving',
      'Portionsgröße: 30 g / Portion',
      'Portionsgröße: 30 g pro Portion',
    ]) {
      final preset = parser.parse(source);

      expect(preset?.quantity, 30, reason: source);
    }
  });

  test('keeps a product-named household measure with printed grams', () {
    expect(
      FoodServingPreset.tryCreate(
        label: 'Serving size: 1 Protein Bar (30 g)',
        quantity: 30,
      ),
      isNotNull,
    );
  });

  test('retains millilitre source metadata without a grams-based preset', () {
    const food = Food(
      id: 'drink',
      name: 'Oat drink',
      energyKcal: 42,
      proteinG: 1,
      carbsG: 7,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.manufacturer,
      source: 'manufacturer label',
      servingSize: '250 ml',
      servingQuantity: 250,
    );

    final restored = Food.fromMap(food.toMap());

    expect(restored.servingSize, '250 ml');
    expect(restored.servingQuantity, 250);
    expect(restored.servingPreset, isNull);
  });
}
