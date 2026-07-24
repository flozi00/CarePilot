import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/models.dart';

class ParsedFoodCandidate {
  const ParsedFoodCandidate({
    required this.food,
    required this.grams,
    required this.confidence,
    required this.sourceText,
    this.requiresAmountConfirmation = false,
    this.sourceServingLabel,
  });

  final Food food;

  /// The editable grams value. It is zero only when
  /// [requiresAmountConfirmation] is true, which makes it invalid for saving
  /// until the person supplies a value in the meal form.
  final double grams;
  final double confidence;
  final String sourceText;
  final bool requiresAmountConfirmation;

  /// The validated package-serving label that supplied [grams] when the
  /// description named a food without stating an amount. It is null for an
  /// explicit amount, a source-backed written count, the generic fallback,
  /// and every amount that still needs confirmation.
  final String? sourceServingLabel;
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
    final hasUnsupportedWrittenHouseholdQuantity =
        _hasUnsupportedWrittenHouseholdQuantity(normalized);
    final hasUnsupportedMetricSyntax = _unsupportedMetricSyntax.hasMatch(
      normalized,
    );

    final matchingFoods = <Food>[];
    final confirmedAliasMatches = <Food>[];
    final seenFoodIds = <String>{};
    for (final food in catalog) {
      final aliases = aliasesByFoodId[food.id];
      final hasConfirmedAliasMatch = _hasConfirmedAliasMatch(
        normalized,
        aliases,
      );
      final hasFoodNameMatch = _foodTokens(
        food,
      ).any((token) => _foodTokenMatches(normalized, token).isNotEmpty);
      if (!hasFoodNameMatch && !hasConfirmedAliasMatch) {
        continue;
      }
      if (!seenFoodIds.add(food.id)) continue;
      matchingFoods.add(food);
      if (hasConfirmedAliasMatch) {
        confirmedAliasMatches.add(food);
      }
    }
    final matchedFoods = confirmedAliasMatches.isEmpty
        ? matchingFoods
        : confirmedAliasMatches;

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
    final sourceBackedCountGrams =
        matchingFoods.length == 1 &&
            metricAmounts.isEmpty &&
            countAmounts.length == 1
        ? _sourceBackedGramsForCount(
            normalized,
            countAmounts.single,
            matchingFoods.single,
            aliasesByFoodId[matchingFoods.single.id],
          )
        : null;
    final hasUnresolvedCount =
        metricAmounts.isEmpty &&
        countAmounts.isNotEmpty &&
        sourceBackedCountGrams == null;
    final requiresAmountConfirmation =
        hasUnresolvedMetricAmount ||
        hasUnresolvedCount ||
        hasUnsupportedExplicitQuantity ||
        hasUnsupportedWrittenHouseholdQuantity ||
        hasUnsupportedMetricSyntax;

    return [
      for (final food in matchedFoods)
        _candidateForFood(
          food,
          sourceText: input,
          explicitGrams: explicitGrams,
          sourceBackedCountGrams: sourceBackedCountGrams,
          requiresAmountConfirmation: requiresAmountConfirmation,
        ),
    ];
  }

  ParsedFoodCandidate _candidateForFood(
    Food food, {
    required String sourceText,
    required double? explicitGrams,
    required double? sourceBackedCountGrams,
    required bool requiresAmountConfirmation,
  }) {
    // A package serving can improve the otherwise arbitrary 100 g draft only
    // when the description did not claim an amount. The Food getter accepts
    // exclusively source labels with one explicit, matching gram value; it
    // never converts ml or a generic household unit into grams.
    final sourceServing =
        !requiresAmountConfirmation &&
            explicitGrams == null &&
            sourceBackedCountGrams == null
        ? food.servingPreset
        : null;
    return ParsedFoodCandidate(
      food: food,
      grams: requiresAmountConfirmation
          ? 0
          : explicitGrams ??
                sourceBackedCountGrams ??
                sourceServing?.quantity ??
                100,
      confidence: explicitGrams == null ? 0.6 : 0.85,
      sourceText: sourceText,
      requiresAmountConfirmation: requiresAmountConfirmation,
      sourceServingLabel: sourceServing?.label,
    );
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
    for (final match in _foodMatches(input, food, aliases)) {
      final start = match.start;
      final end = match.end;
      if (_isPermittedAmountGap(input, amount.end, start) ||
          _isPermittedAmountGap(input, end, amount.start)) {
        return true;
      }
    }
    return false;
  }

  bool _isNutritionFactAmount(String input, _MetricAmount amount) =>
      _nutritionTermBeforeAmount.hasMatch(input.substring(0, amount.start)) ||
      _nutritionTermAfterAmount.hasMatch(input.substring(amount.end));

  /// Converts a written household count only when both sides identify the same
  /// measure and the selected food carries that measure's validated gram
  /// serving. A food name is never a reliable source of a slice, piece, or
  /// portion weight.
  double? _sourceBackedGramsForCount(
    String input,
    _NumberWordAmount count,
    Food food,
    Iterable<String>? aliases,
  ) {
    final preset = food.servingPreset;
    if (preset == null) return null;
    final sourceMeasure = _singleSourceServingMeasure(preset.label);
    if (sourceMeasure == null) return null;
    final grams = count.quantity * preset.quantity;
    if (!grams.isFinite || grams <= 0 || grams > _maximumMealGrams) {
      return null;
    }
    for (final match in _foodMatches(input, food, aliases)) {
      final inputMeasure = _countMeasureInGap(input, count.end, match.start);
      if (inputMeasure == sourceMeasure) return grams;
    }
    return null;
  }

  bool _isPermittedAmountGap(String input, int start, int end) {
    if (start > end) return false;
    final gap = input.substring(start, end);
    return RegExp(r'^\s*(?:(?:of|von)\s*)?[,:;()\-–—]*\s*$').hasMatch(gap);
  }

  _HouseholdServingMeasure? _countMeasureInGap(
    String input,
    int start,
    int end,
  ) {
    if (start > end) return null;
    final gap = input.substring(start, end);
    final match = _countMeasureGap.firstMatch(gap);
    return match == null ? null : _householdServingMeasure(match.group(1));
  }

  Set<String> _foodTokens(Food food) =>
      [food.name, if (food.englishDisplayName != null) food.englishDisplayName!]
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

  /// Callers supply [aliases] only from exact on-device index matches. Keep
  /// an alias as a complete phrase: a joiner such as a hyphen, slash, or
  /// underscore connects a compound food name, so `Eier` must not match it.
  bool _hasConfirmedAliasMatch(String input, Iterable<String>? aliases) {
    return _confirmedAliasMatches(input, aliases).isNotEmpty;
  }

  Iterable<RegExpMatch> _foodMatches(
    String input,
    Food food,
    Iterable<String>? aliases,
  ) sync* {
    for (final token in _foodTokens(food)) {
      yield* _foodTokenMatches(input, token);
    }
    yield* _confirmedAliasMatches(input, aliases);
  }

  Iterable<RegExpMatch> _confirmedAliasMatches(
    String input,
    Iterable<String>? aliases,
  ) sync* {
    if (aliases == null) return;
    for (final alias in aliases.take(_maximumAliasesPerFood)) {
      final phrase = alias.trim();
      if (phrase.runes.length < _minimumAliasRunes ||
          phrase.runes.length > CatalogText.maximumSearchCharacters ||
          CatalogText.hasUnsafeText(phrase)) {
        continue;
      }
      final expression = RegExp(
        '(?<![\\p{L}\\p{N}\\p{M}\\-–—_/])'
        '${RegExp.escape(phrase)}'
        '(?![\\p{L}\\p{N}\\p{M}\\-–—_/])',
        caseSensitive: false,
        unicode: true,
      );
      yield* expression.allMatches(input);
    }
  }

  Iterable<RegExpMatch> _foodTokenMatches(String input, String token) => RegExp(
    '(?<![\\p{L}\\p{N}\\p{M}])${RegExp.escape(token)}(?![\\p{L}\\p{N}\\p{M}])',
    caseSensitive: false,
    unicode: true,
  ).allMatches(input);
}

const _maximumAliasesPerFood = 8;
const _minimumAliasRunes = 2;
const _maximumMealGrams = 5000.0;

enum _HouseholdServingMeasure { slice, piece, portion }

_HouseholdServingMeasure? _householdServingMeasure(String? token) =>
    switch (token?.toLowerCase()) {
      'slice' ||
      'slices' ||
      'scheibe' ||
      'scheiben' => _HouseholdServingMeasure.slice,
      'piece' ||
      'pieces' ||
      'stück' ||
      'stueck' => _HouseholdServingMeasure.piece,
      'portion' ||
      'portionen' ||
      'serving' ||
      'servings' => _HouseholdServingMeasure.portion,
      _ => null,
    };

_HouseholdServingMeasure? _singleSourceServingMeasure(String label) {
  final measures = _sourceSingleServingMeasure
      .allMatches(label)
      .map((match) => _householdServingMeasure(match.group(1)))
      .whereType<_HouseholdServingMeasure>()
      .toSet();
  return measures.length == 1 ? measures.single : null;
}

final _metricAmount = RegExp(
  r'(?<![\p{L}\p{N}.,+\-])([-+]?\d+(?:[.,eE]\d*)*)\s*(millilit(?:er|re)s?|ml|gramm(?:e|en)?|grams?|g)\b',
  caseSensitive: false,
  unicode: true,
);

/// Leading-decimal and fraction notation is intentionally not normalized. It
/// must be confirmed instead of silently becoming the generic 100 g fallback.
final _unsupportedMetricSyntax = RegExp(
  r'(?<![\p{L}\p{N}\p{M}.,+\-])[+\-]?(?:[.,]\d+|[¼½¾⅓⅔⅛⅜⅝⅞])\s*(?:millilit(?:er|re)s?|ml|gramm(?:e|en)?|grams?|g)\b',
  caseSensitive: false,
  unicode: true,
);

final _numberWordAmount = RegExp(
  r'(?<![\p{L}\p{N}\p{M}])(a|an|ein|eine|eins|zwei|drei|vier|fünf|fuenf|one|two|three|four|five)(?![\p{L}\p{N}\p{M}])',
  caseSensitive: false,
  unicode: true,
);

final _countMeasureGap = RegExp(
  r'^\s*(slice|slices|scheibe|scheiben|piece|pieces|stück|stueck|portion|portionen|serving|servings)\s+(?:(?:of|von)\s+)?$',
  caseSensitive: false,
  unicode: true,
);

final _sourceSingleServingMeasure = RegExp(
  r'(?<![\p{L}\p{N}\p{M}])1(?:[.,]0+)?\s*(slice|slices|scheibe|scheiben|piece|pieces|stück|stueck|portion|portionen|serving|servings)(?![\p{L}\p{N}\p{M}])',
  caseSensitive: false,
  unicode: true,
);

/// An unfamiliar word immediately before a household measure is an explicit
/// quantity request, not a safe reason to use the generic 100 g fallback.
bool _hasUnsupportedWrittenHouseholdQuantity(String input) =>
    _writtenHouseholdMeasure.allMatches(input).any((match) {
      final countWord = match.group(1)?.toLowerCase();
      return countWord == null || !_numberWordQuantities.containsKey(countWord);
    });

final _writtenHouseholdMeasure = RegExp(
  r'(?<![\p{L}\p{N}\p{M}])([\p{L}\p{M}]+)\s+(?:slice|slices|scheibe|scheiben|piece|pieces|stück|stueck|portion|portionen|serving|servings)(?![\p{L}\p{N}\p{M}])',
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
  final hasNumericCountOutsideMetric = _numericQuantity
      .allMatches(input)
      .any(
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
  'a': 1,
  'an': 1,
  'ein': 1,
  'eine': 1,
  'eins': 1,
  'zwei': 2,
  'drei': 3,
  'vier': 4,
  'fünf': 5,
  'fuenf': 5,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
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
  const _NumberWordAmount({required this.end, required this.quantity});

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
    quantity:
        quantity != null &&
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
