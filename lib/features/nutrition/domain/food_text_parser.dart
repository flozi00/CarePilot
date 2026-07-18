import '../../../core/domain/models.dart';

class ParsedFoodCandidate {
  const ParsedFoodCandidate({
    required this.food,
    required this.grams,
    required this.confidence,
    required this.sourceText,
  });

  final Food food;
  final double grams;
  final double confidence;
  final String sourceText;
}

class FoodTextParser {
  const FoodTextParser();

  List<ParsedFoodCandidate> parse(String input, List<Food> catalog) {
    final normalized = input.toLowerCase().replaceAll(',', '.');
    final amountMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*(g|gramm|ml)',
    ).firstMatch(normalized);
    final amount = double.tryParse(amountMatch?.group(1) ?? '');
    final numberWords = <String, double>{
      'ein ': 1,
      'eine ': 1,
      'zwei ': 2,
      'drei ': 3,
      'vier ': 4,
      'one ': 1,
      'two ': 2,
      'three ': 3,
      'four ': 4,
    };
    final count = numberWords.entries
        .where((entry) => normalized.contains(entry.key))
        .map((entry) => entry.value)
        .firstOrNull;

    final candidates = <ParsedFoodCandidate>[];
    for (final food in catalog) {
      final tokens = [food.name, food.englishDisplayName]
          .whereType<String>()
          .expand(
            (name) => name
                .toLowerCase()
                .split(RegExp(r'[\s,\-]+'))
                .where((token) => token.length > 3),
          )
          .toSet();
      if (!tokens.any(normalized.contains)) continue;
      final grams = amount ?? (count != null ? count * _portion(food) : 100);
      candidates.add(
        ParsedFoodCandidate(
          food: food,
          grams: grams,
          confidence: amount != null ? 0.85 : 0.6,
          sourceText: input,
        ),
      );
    }
    return candidates;
  }

  double _portion(Food food) {
    final names = [
      food.name,
      food.englishDisplayName,
    ].whereType<String>().join(' ').toLowerCase();
    if (names.contains('brot') || names.contains('bread')) return 50;
    if (names.contains('joghurt') || names.contains('yogurt')) return 150;
    return 100;
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
