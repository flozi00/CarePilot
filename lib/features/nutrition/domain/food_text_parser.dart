import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/models.dart';

class ParsedFoodCandidate {
  const ParsedFoodCandidate({
    required this.food,
    required this.grams,
    required this.confidence,
    required this.sourceText,
    this.requiresAmountConfirmation = false,
  });

  final Food food;

  /// The editable grams value. It is zero only when
  /// [requiresAmountConfirmation] is true, which makes it invalid for saving
  /// until the person supplies a value in the meal form.
  final double grams;
  final double confidence;
  final String sourceText;
  final bool requiresAmountConfirmation;
}

class FoodTextParser {
  const FoodTextParser();

  List<ParsedFoodCandidate> parse(
    String input,
    List<Food> catalog, {
    Map<String, Iterable<String>> aliasesByFoodId = const {},
  }) {
    final normalized = input.toLowerCase();
    final metricAmounts = _metricAmount
        .allMatches(normalized)
        .map(_parseMetricAmount)
        .toList(growable: false);
    final countAmounts = _numberWordAmount
        .allMatches(normalized)
        .map(_parseNumberWordAmount)
        .toList(growable: false);
    final hasUnsupportedExplicitQuantity = _hasUnsupportedExplicitQuantity(
      normalized,
      metricAmounts,
    );

    final matchingFoods = <Food>[];
    final seenFoodIds = <String>{};
    for (final food in catalog) {
      final tokens = _foodTokens(food, aliasesByFoodId[food.id]);
      if (!tokens.any(
        (token) => _foodTokenMatches(normalized, token).isNotEmpty,
      )) {
        continue;
      }
      if (seenFoodIds.add(food.id)) matchingFoods.add(food);
    }

    // A meal entry is grams-based. Only transfer an explicitly stated amount
    // when there is exactly one matched food and one valid gram value. In
    // particular, never turn millilitres into grams or apply the first amount
    // in a multi-food sentence to every candidate. The food may still be
    // suggested, but its amount remains explicitly unresolved.
    final canApplyExplicitGrams =
        matchingFoods.length == 1 &&
        metricAmounts.length == 1 &&
        metricAmounts.single.isGram &&
        metricAmounts.single.quantity != null &&
        !_isNutritionFactAmount(normalized, metricAmounts.single) &&
        _isAmountBoundToFood(
          normalized,
          metricAmounts.single,
          matchingFoods.single,
          aliasesByFoodId[matchingFoods.single.id],
        );
    final explicitGrams = canApplyExplicitGrams
        ? metricAmounts.single.quantity
        : null;
    final hasUnresolvedMetricAmount =
        metricAmounts.isNotEmpty && !canApplyExplicitGrams;
    final canApplyCount =
        matchingFoods.length == 1 &&
        metricAmounts.isEmpty &&
        countAmounts.length == 1 &&
        _isCountBoundToFood(
          normalized,
          countAmounts.single,
          matchingFoods.single,
          aliasesByFoodId[matchingFoods.single.id],
        );
    final inferredCount = canApplyCount ? countAmounts.single.quantity : null;
    final hasUnresolvedCount =
        metricAmounts.isEmpty && countAmounts.isNotEmpty && !canApplyCount;
    final requiresAmountConfirmation =
        hasUnresolvedMetricAmount ||
        hasUnresolvedCount ||
        hasUnsupportedExplicitQuantity;

    return [
      for (final food in matchingFoods)
        ParsedFoodCandidate(
          food: food,
          grams: requiresAmountConfirmation
              ? 0
              : explicitGrams ??
                    (inferredCount == null
                        ? 100
                        : inferredCount * _portion(food)),
          confidence: explicitGrams == null ? 0.6 : 0.85,
          sourceText: input,
          requiresAmountConfirmation: requiresAmountConfirmation,
        ),
    ];
  }

  /// Requires the recognized food to sit directly beside the amount. This is
  /// intentionally conservative: text such as `100 g oats and bread` must
  /// not assign the oats amount to a locally known bread candidate, and a
  /// nutrition fact like `bread: protein 10 g` is not a meal amount.
  bool _isAmountBoundToFood(
    String input,
    _MetricAmount amount,
    Food food,
    Iterable<String>? aliases,
  ) {
    for (final token in _foodTokens(food, aliases)) {
      for (final match in _foodTokenMatches(input, token)) {
        final start = match.start;
        final end = match.end;
        if (_isPermittedAmountGap(input, amount.end, start) ||
            _isPermittedAmountGap(input, end, amount.start)) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isNutritionFactAmount(String input, _MetricAmount amount) =>
      _nutritionTermBeforeAmount.hasMatch(input.substring(0, amount.start)) ||
      _nutritionTermAfterAmount.hasMatch(input.substring(amount.end));

  bool _isCountBoundToFood(
    String input,
    _NumberWordAmount count,
    Food food,
    Iterable<String>? aliases,
  ) {
    for (final token in _foodTokens(food, aliases)) {
      for (final match in _foodTokenMatches(input, token)) {
        if (_isPermittedCountGap(input, count.end, match.start)) return true;
      }
    }
    return false;
  }

  bool _isPermittedAmountGap(String input, int start, int end) {
    if (start > end) return false;
    final gap = input.substring(start, end);
    return RegExp(r'^\s*(?:(?:of|von)\s*)?[,:;()\-–—]*\s*$').hasMatch(gap);
  }

  bool _isPermittedCountGap(String input, int start, int end) {
    if (start > end) return false;
    final gap = input.substring(start, end);
    return RegExp(
      r'^\s*(?:(?:slice|slices|scheibe|scheiben|piece|pieces|stück|stueck|portion|portionen|serving|servings)\s+)?(?:(?:of|von)\s+)?$',
      caseSensitive: false,
      unicode: true,
    ).hasMatch(gap);
  }

  Set<String> _foodTokens(Food food, Iterable<String>? aliases) => [
        food.name,
        if (food.englishDisplayName != null) food.englishDisplayName!,
        ...?aliases?.take(_maximumAliasesPerFood),
      ]
      .where(
        (name) =>
            name.trim().isNotEmpty &&
            name.runes.length <= CatalogText.maximumSearchCharacters &&
            !CatalogText.hasUnsafeText(name),
      )
      .expand(
        (name) => name
            .toLowerCase()
            .split(RegExp(r'[\s,\-]+'))
            .where((token) => token.length > 3),
      )
      .toSet();

  Iterable<RegExpMatch> _foodTokenMatches(String input, String token) =>
      RegExp(
        '(?<![\\p{L}\\p{N}\\p{M}])${RegExp.escape(token)}(?![\\p{L}\\p{N}\\p{M}])',
        caseSensitive: false,
        unicode: true,
      ).allMatches(input);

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

const _maximumAliasesPerFood = 8;

final _metricAmount = RegExp(
  r'(?<![\p{L}\p{N}.,+\-])([-+]?\d+(?:[.,eE]\d*)*)\s*(millilit(?:er|re)s?|ml|gramm(?:e|en)?|grams?|g)\b',
  caseSensitive: false,
  unicode: true,
);

final _numberWordAmount = RegExp(
  r'(?<![\p{L}\p{N}\p{M}])(ein|eine|eins|zwei|drei|vier|one|two|three|four)(?![\p{L}\p{N}\p{M}])',
  caseSensitive: false,
  unicode: true,
);

/// Numbers without a supported gram/millilitre measurement are not safe to
/// turn into the generic 100 g fallback. This catches numeric counts such as
/// `2 apples`, plus attached units such as `1kg` or `2cups`. A recognized
/// gram/millilitre amount is deliberately excluded here and continues through
/// the existing, stricter binding logic above.
bool _hasUnsupportedExplicitQuantity(
  String input,
  Iterable<_MetricAmount> metricAmounts,
) {
  final metrics = metricAmounts.toList(growable: false);
  final hasNumericCountOutsideMetric = _numericQuantity.allMatches(input).any(
    (match) => !metrics.any(
      (metric) => match.start >= metric.start && match.end <= metric.end,
    ),
  );
  return hasNumericCountOutsideMetric ||
      _attachedUnsupportedUnitQuantity.hasMatch(input);
}

final _numericQuantity = RegExp(
  r'(?<![\p{L}\p{N}\p{M}.,+\-])[-+]?\d+(?:[.,eE]\d*)*(?![\p{L}\p{N}\p{M}])',
  caseSensitive: false,
  unicode: true,
);

final _attachedUnsupportedUnitQuantity = RegExp(
  r'(?<![\p{L}\p{N}\p{M}.,+\-])[-+]?\d+(?:[.,eE]\d*)*\s*(?:kg|kilograms?|kilogramm(?:e|en)?|l|lit(?:er|re)s?|cl|dl|oz|ounces?|lb|lbs|pounds?|cups?|tassen?|gl(?:as|äser|aeser)|slices?|scheiben?|pieces?|stück(?:e)?|stueck(?:e)?|portions?|servings?|bottles?|flaschen?|cans?|dosen?|packs?|packungen?|packets?|becher|scoops?|tablespoons?|teaspoons?|tbsp|tsp|el|tl|mg|milligrams?|milligramm(?:e|en)?|µg|ug|micrograms?|kcal|cal)(?![\p{L}\p{N}\p{M}])',
  caseSensitive: false,
  unicode: true,
);

const _numberWordQuantities = <String, double>{
  'ein': 1,
  'eine': 1,
  'eins': 1,
  'zwei': 2,
  'drei': 3,
  'vier': 4,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
};

const _nutritionTermPattern =
    r'(?:protein\p{L}*|eiwei(?:ß|ss)\p{L}*|fat\p{L}*|fett\p{L}*|carb\p{L}*|kohlenhydrat\p{L}*|sugar\p{L}*|zucker\p{L}*|fibre?\p{L}*|ballaststoff\p{L}*|energy\p{L}*|energie\p{L}*|brennwert\p{L}*|salt\p{L}*|salz\p{L}*|sodium\p{L}*|natrium\p{L}*|vitamin\p{L}*|cholesterin\p{L}*|cholesterol\p{L}*|saturat\p{L}*|gesättigt\p{L}*)';

final _nutritionTermAfterAmount = RegExp(
  r'^\s*' + _nutritionTermPattern + r'(?=[^\p{L}]|$)',
  caseSensitive: false,
  unicode: true,
);

final _nutritionTermBeforeAmount = RegExp(
  r'(?:^|[^\p{L}])' + _nutritionTermPattern + r'\s*$',
  caseSensitive: false,
  unicode: true,
);

final class _MetricAmount {
  const _MetricAmount({
    required this.start,
    required this.end,
    required this.isGram,
    required this.quantity,
  });

  final int start;
  final int end;
  final bool isGram;
  final double? quantity;
}

final class _NumberWordAmount {
  const _NumberWordAmount({
    required this.end,
    required this.quantity,
  });

  final int end;
  final double quantity;
}

_MetricAmount _parseMetricAmount(RegExpMatch match) {
  final unit = match.group(2)?.toLowerCase() ?? '';
  final rawQuantity = match.group(1) ?? '';
  final quantity = _isUnambiguousDecimal(rawQuantity)
      ? double.tryParse(rawQuantity.replaceAll(',', '.'))
      : null;
  return _MetricAmount(
    start: match.start,
    end: match.end,
    isGram: unit == 'g' || unit.startsWith('gram'),
    quantity: quantity != null &&
            quantity.isFinite &&
            quantity > 0 &&
            quantity <= 5000
        ? quantity
        : null,
  );
}

_NumberWordAmount _parseNumberWordAmount(RegExpMatch match) =>
    _NumberWordAmount(
      end: match.end,
      quantity: _numberWordQuantities[match.group(1)!.toLowerCase()]!,
    );

bool _isUnambiguousDecimal(String value) =>
    RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(value) &&
    !RegExp(r'^\d{1,4}[.,]\d{3}$').hasMatch(value);
