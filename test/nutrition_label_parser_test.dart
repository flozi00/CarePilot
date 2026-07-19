import 'package:carepilot/features/nutrition/domain/nutrition_label_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = NutritionLabelParser();

  test('extracts editable German per-100 candidates without filling gaps', () {
    final result = parser.parse('''
      Beispiel Naturjoghurt
      Nährwerte je 100 g
      Energie 255 kJ / 61 kcal
      Fett 3,3 g
      Kohlenhydrate 4,7 g
      Eiweiß 3,5 g
    ''');

    expect(result.name, 'Beispiel Naturjoghurt');
    expect(result.energyKcal, 61);
    expect(result.fatG, 3.3);
    expect(result.carbsG, 4.7);
    expect(result.proteinG, 3.5);
    expect(result.fiberG, isNull);
    expect(result.recognizedNutrientCount, 4);
  });

  test('rejects implausible OCR nutrient values', () {
    final result = parser.parse('Protein 830 g\nEnergie 9000 kcal');

    expect(result.proteinG, isNull);
    expect(result.energyKcal, isNull);
  });

  test('extracts only explicitly labelled micronutrients', () {
    final result = parser.parse('''
      Calcium 120 mg
      Vitamin D 2,5 µg
      Magnesium nicht angegeben
    ''');

    expect(result.micronutrients['calcium'], 120);
    expect(result.micronutrients['vitaminD'], 2.5);
    expect(result.micronutrients, isNot(contains('magnesium')));
  });

  test('keeps an explicit serving label with its printed amount', () {
    final result = parser.parse('''
      Serving size: 1 slice (30 g)
      Energy 120 kcal
    ''');

    expect(result.servingSize, '1 slice (30 g)');
    expect(result.servingQuantity, 30);
  });
}
