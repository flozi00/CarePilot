import '../../../core/domain/food_serving_preset.dart';

class NutritionLabelDraft {
  const NutritionLabelDraft({
    this.name,
    this.barcode,
    this.energyKcal,
    this.proteinG,
    this.carbsG,
    this.fatG,
    this.fiberG,
    this.servingSize,
    this.servingQuantity,
    this.nutriScoreGrade,
    this.micronutrients = const {},
  });

  final String? name;
  final String? barcode;
  final double? energyKcal;
  final double? proteinG;
  final double? carbsG;
  final double? fatG;
  final double? fiberG;
  final String? servingSize;
  final double? servingQuantity;
  final String? nutriScoreGrade;
  final Map<String, double> micronutrients;

  int get recognizedNutrientCount =>
      [energyKcal, proteinG, carbsG, fatG, fiberG].whereType<double>().length +
      micronutrients.length;
}

/// Extracts editable candidates from German or English nutrition-label OCR.
/// It deliberately does not infer missing values or save anything.
class NutritionLabelParser {
  const NutritionLabelParser();

  NutritionLabelDraft parse(String input) {
    final lines = input
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .take(200)
        .toList(growable: false);
    final normalized = lines.join('\n');
    final servingPreset = const FoodServingPresetParser().parse(normalized);
    final barcode = RegExp(
      r'(?<!\d)(\d{8,14})(?!\d)',
    ).firstMatch(normalized)?.group(1);
    final name = lines
        .where(
          (line) =>
              line.length >= 3 &&
              line.length <= 120 &&
              !RegExp(r'\d').hasMatch(line) &&
              !_labelWords.hasMatch(line),
        )
        .firstOrNull;
    final micronutrients = <String, double>{};
    void addMicronutrient(String name, List<String> patterns, double maximum) {
      final value = _read(normalized, patterns, maximum);
      if (value != null) micronutrients[name] = value;
    }

    addMicronutrient('calcium', [
      r'calcium[^\n]{0,30}?(\d{1,5}(?:[.,]\d+)?)\s*mg',
    ], 10000);
    addMicronutrient('magnesium', [
      r'magnesium[^\n]{0,30}?(\d{1,5}(?:[.,]\d+)?)\s*mg',
    ], 10000);
    addMicronutrient('iron', [
      r'(?:eisen|iron)[^\n]{0,30}?(\d{1,4}(?:[.,]\d+)?)\s*mg',
    ], 1000);
    addMicronutrient('vitaminC', [
      r'vitamin\s*c[^\n]{0,30}?(\d{1,5}(?:[.,]\d+)?)\s*mg',
    ], 10000);
    addMicronutrient('vitaminD', [
      r'vitamin\s*d[^\n]{0,30}?(\d{1,5}(?:[.,]\d+)?)\s*(?:µg|ug|mcg)',
    ], 10000);
    addMicronutrient('vitaminB12', [
      r'vitamin\s*b12[^\n]{0,30}?(\d{1,5}(?:[.,]\d+)?)\s*(?:µg|ug|mcg)',
    ], 10000);
    return NutritionLabelDraft(
      name: name,
      barcode: barcode,
      energyKcal: _read(normalized, [
        r'(?:energie|energy|brennwert)[^\n]{0,60}?(\d{1,4}(?:[.,]\d+)?)\s*kcal',
      ], 1000),
      proteinG: _read(normalized, [
        r'(?:eiwei(?:ß|ss)|protein)[^\n]{0,30}?(\d{1,3}(?:[.,]\d+)?)\s*g',
      ], 100),
      carbsG: _read(normalized, [
        r'(?:kohlenhydrate|carbohydrates?)[^\n]{0,40}?(\d{1,3}(?:[.,]\d+)?)\s*g',
      ], 100),
      fatG: _read(normalized, [
        r'(?:fett|fat)[^\n]{0,30}?(\d{1,3}(?:[.,]\d+)?)\s*g',
      ], 100),
      fiberG: _read(normalized, [
        r'(?:ballaststoffe|fibre|fiber)[^\n]{0,30}?(\d{1,3}(?:[.,]\d+)?)\s*g',
      ], 100),
      servingSize: servingPreset?.label,
      servingQuantity: servingPreset?.quantity,
      micronutrients: micronutrients,
    );
  }

  double? _read(String input, List<String> patterns, double maximum) {
    for (final pattern in patterns) {
      final match = RegExp(pattern, caseSensitive: false).firstMatch(input);
      final value = double.tryParse(
        (match?.group(1) ?? '').replaceAll(',', '.'),
      );
      if (value != null && value.isFinite && value >= 0 && value <= maximum) {
        return value;
      }
    }
    return null;
  }
}

final _labelWords = RegExp(
  r'energie|energy|brennwert|eiweiß|eiweiss|protein|kohlenhydrate|carbohydrate|fett|fat|ballaststoffe|fibre|fiber|nährwert|nutrition',
  caseSensitive: false,
);

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
