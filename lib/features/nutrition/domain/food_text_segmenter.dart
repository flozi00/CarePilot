/// One explicit food-list part from a quick meal description.
///
/// The text remains local and is deliberately kept verbatim (apart from edge
/// whitespace) so a caller can both show the part back to the person and pass
/// only that part to a local resolver.
class FoodTextSegment {
  const FoodTextSegment({required this.index, required this.text});

  final int index;
  final String text;
}

/// The bounded result of splitting quick food-list text.
class FoodTextSegmentation {
  const FoodTextSegmentation({
    required this.segments,
    required this.exceedsMaximum,
  });

  final List<FoodTextSegment> segments;
  final bool exceedsMaximum;
}

/// Splits only clear list separators used in a food diary entry.
///
/// It intentionally does not treat words such as `and` or `und`, slashes,
/// dashes, or product-name punctuation as separators. A comma, semicolon, or
/// newline that merely separates a metric amount from its food stays in the
/// same segment, preserving the parser's existing `75 g, bread` grammar.
class FoodTextSegmenter {
  const FoodTextSegmenter();

  static const maximumSegments = 12;

  FoodTextSegmentation split(
    String input, {
    int maximum = maximumSegments,
  }) {
    if (maximum < 1) {
      throw ArgumentError.value(
        maximum,
        'maximum',
        'must be at least one',
      );
    }
    final segments = <FoodTextSegment>[];
    var segmentStart = 0;

    for (var index = 0; index < input.length; index++) {
      final codeUnit = input.codeUnitAt(index);
      if (!_isListSeparator(codeUnit) || _isDecimalComma(input, index)) {
        continue;
      }

      final before = input.substring(segmentStart, index);
      final after = input.substring(index + 1);
      if (_keepsAmountWithFood(before, after)) continue;

      _appendSegment(segments, before);
      if (segments.length > maximum) {
        return const FoodTextSegmentation(
          segments: [],
          exceedsMaximum: true,
        );
      }
      segmentStart = index + 1;
    }
    _appendSegment(segments, input.substring(segmentStart));
    if (segments.length > maximum) {
      return const FoodTextSegmentation(segments: [], exceedsMaximum: true);
    }
    return FoodTextSegmentation(
      segments: List.unmodifiable(segments),
      exceedsMaximum: false,
    );
  }

  bool _isListSeparator(int codeUnit) =>
      codeUnit == _comma ||
      codeUnit == _semicolon ||
      codeUnit == _lineFeed ||
      codeUnit == _carriageReturn;

  bool _isDecimalComma(String input, int index) =>
      input.codeUnitAt(index) == _comma &&
      index > 0 &&
      index + 1 < input.length &&
      _isAsciiDigit(input.codeUnitAt(index - 1)) &&
      _isAsciiDigit(input.codeUnitAt(index + 1));

  bool _keepsAmountWithFood(String before, String after) =>
      _trailingMetricAmount.hasMatch(before) &&
      _leadingFoodText.hasMatch(after);

  void _appendSegment(List<FoodTextSegment> segments, String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    segments.add(FoodTextSegment(index: segments.length, text: text));
  }
}

bool _isAsciiDigit(int codeUnit) => codeUnit >= _zero && codeUnit <= _nine;

const _zero = 48;
const _nine = 57;
const _comma = 44;
const _semicolon = 59;
const _lineFeed = 10;
const _carriageReturn = 13;

final _trailingMetricAmount = RegExp(
  r'(?:^|[^\p{L}\p{N}\p{M}])[-+]?\d+(?:[.,eE]\d*)*\s*'
  r'(?:millilit(?:er|re)s?|ml|gramm(?:e|en)?|grams?|g)\s*$',
  caseSensitive: false,
  unicode: true,
);

final _leadingFoodText = RegExp(r'^\s*[\p{L}\p{M}]', unicode: true);
