/// Validation and normalization shared by local catalog storage and search.
///
/// This intentionally does not try to infer a food or substance identity. It
/// only makes comparable, safe search keys from already user-confirmed text.
class CatalogText {
  const CatalogText._();

  static const maximumIdentifierLength = 160;
  static const maximumSearchCharacters = 120;
  static const maximumSearchTokens = 12;
  static const _maximumNormalizationExpansion = 3;

  static final _searchWordRune = RegExp(r'^[\p{L}\p{N}\p{M}]$', unicode: true);
  static final _combiningMarkRune = RegExp(r'^\p{M}$', unicode: true);

  /// Reject controls that can hide, reorder, or spoof stored text.
  static bool hasUnsafeText(String value) => value.runes.any(
    (codePoint) =>
        codePoint < 0x20 ||
        (codePoint >= 0x7f && codePoint <= 0x9f) ||
        codePoint == 0x00ad ||
        codePoint == 0x034f ||
        codePoint == 0x061c ||
        codePoint == 0x180e ||
        (codePoint >= 0x200b && codePoint <= 0x200f) ||
        codePoint == 0x2028 ||
        codePoint == 0x2029 ||
        (codePoint >= 0x202a && codePoint <= 0x202e) ||
        (codePoint >= 0x2060 && codePoint <= 0x206f) ||
        codePoint == 0xfeff,
  );

  static String requireIdentifier(
    String value, {
    String field = 'identifier',
    int maximum = maximumIdentifierLength,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > maximum ||
        hasUnsafeText(trimmed) ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]*$').hasMatch(trimmed)) {
      throw ArgumentError.value(value, field, 'invalid identifier');
    }
    return trimmed;
  }

  static String requireDisplayText(
    String value, {
    required String field,
    required int maximum,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > maximum || hasUnsafeText(trimmed)) {
      throw ArgumentError.value(value, field, 'invalid text');
    }
    return trimmed;
  }

  static String? requireBarcode(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final normalized = value.trim();
    if (!RegExp(r'^\d{8,14}$').hasMatch(normalized)) {
      throw ArgumentError.value(value, 'barcode', 'invalid barcode');
    }
    return normalized;
  }

  /// Checks the GS1 check digit for GTIN-8, UPC-A, EAN-13, and GTIN-14.
  ///
  /// Local manual barcodes remain intentionally more permissive because some
  /// labels use non-GTIN internal codes. Remote product metadata, however,
  /// only receives a persistent package identity when this returns true.
  static bool isValidGtin(String value) {
    final code = value.trim();
    if (!RegExp(r'^\d{8}$|^\d{12,14}$').hasMatch(code)) return false;
    var weightedSum = 0;
    for (
      var index = code.length - 2, weight = 3;
      index >= 0;
      index--, weight = weight == 3 ? 1 : 3
    ) {
      weightedSum += int.parse(code[index]) * weight;
    }
    final expectedCheckDigit = (10 - weightedSum % 10) % 10;
    return int.parse(code[code.length - 1]) == expectedCheckDigit;
  }

  /// A bounded, punctuation-insensitive key for local SQL lookups.
  ///
  /// Latin accents are folded so `Müller` (including its decomposed Unicode
  /// form) can be found as `muller`. Letters, numbers, and marks from other
  /// scripts are retained as their own search identity; punctuation and
  /// separators collapse to spaces.
  static String normalizeSearchTerm(
    String value, {
    int maximumInput = maximumSearchCharacters,
  }) => _normalizeSearchTerm(
    value,
    maximumInput: maximumInput,
    maximumOutput: maximumSearchCharacters,
  );

  /// Returns bounded full-term variants suitable for the SQL term column.
  static Set<String> searchTermVariants(
    String value, {
    int maximumInput = maximumSearchCharacters,
  }) => _searchTermVariants(
    value,
    maximumInput: maximumInput,
    maximumOutput: maximumSearchCharacters,
  );

  /// Returns every usable token from a bounded display string. Individual
  /// tokens are capped to the SQL term length, but no later word is silently
  /// dropped just because the full normalized phrase reached that length.
  static Set<String> searchTokenVariants(
    String value, {
    int maximumInput = maximumSearchCharacters,
  }) {
    if (maximumInput < 1) return const {};
    final tokens = <String>{};
    for (final normalized in _searchTermVariants(
      value,
      maximumInput: maximumInput,
      maximumOutput: maximumInput * _maximumNormalizationExpansion,
    )) {
      for (final token in searchTokens(normalized)) {
        final bounded = _truncateSearchText(token, maximumSearchCharacters);
        if (bounded.isNotEmpty) tokens.add(bounded);
      }
    }
    return tokens;
  }

  static Set<String> _searchTermVariants(
    String value, {
    required int maximumInput,
    required int maximumOutput,
  }) {
    final direct = _normalizeSearchTerm(
      value,
      maximumInput: maximumInput,
      maximumOutput: maximumOutput,
    );
    if (direct.isEmpty) return const {};
    final alternatives = <String>{direct};
    final germanKeyboard = value
        .toLowerCase()
        .replaceAll('ae', 'ä')
        .replaceAll('oe', 'ö')
        .replaceAll('ue', 'ü');
    final foldedKeyboard = _normalizeSearchTerm(
      germanKeyboard,
      maximumInput: maximumInput,
      maximumOutput: maximumOutput,
    );
    if (foldedKeyboard.isNotEmpty) alternatives.add(foldedKeyboard);
    return alternatives;
  }

  static String _normalizeSearchTerm(
    String value, {
    required int maximumInput,
    required int maximumOutput,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        maximumInput < 1 ||
        maximumOutput < 1 ||
        trimmed.length > maximumInput ||
        hasUnsafeText(trimmed)) {
      return '';
    }
    final output = StringBuffer();
    var previousWasSpace = true;
    var previousWasLatinBase = false;
    for (final codePoint in trimmed.toLowerCase().runes) {
      final replacement = _latinFold[codePoint];
      if (replacement != null) {
        output.write(replacement);
        previousWasSpace = false;
        previousWasLatinBase = true;
      } else if (_combiningMarkRune.hasMatch(String.fromCharCode(codePoint)) &&
          previousWasLatinBase) {
        // The Latin fold table above handles precomposed accents. Dropping
        // their combining counterparts gives NFC/NFD input the same index key
        // while preserving marks used as part of non-Latin scripts.
        continue;
      } else if (_searchWordRune.hasMatch(String.fromCharCode(codePoint))) {
        output.write(String.fromCharCode(codePoint));
        previousWasSpace = false;
        previousWasLatinBase = _isLatinBase(codePoint);
      } else if (!previousWasSpace) {
        output.write(' ');
        previousWasSpace = true;
        previousWasLatinBase = false;
      } else {
        previousWasLatinBase = false;
      }
    }
    final normalized = output.toString().trim();
    return _truncateSearchText(normalized, maximumOutput);
  }

  static String _truncateSearchText(String value, int maximum) {
    if (value.length <= maximum) return value;
    final output = StringBuffer();
    var length = 0;
    for (final codePoint in value.runes) {
      final character = String.fromCharCode(codePoint);
      if (length + character.length > maximum) break;
      output.write(character);
      length += character.length;
    }
    return output.toString().trimRight();
  }

  /// Splits a normalized term without imposing the SQL query-plan limit.
  /// Callers that construct a query plan must reject more than
  /// [maximumSearchTokens] instead of ignoring a tail of meaningful words.
  static List<String> searchTokens(String normalized) => normalized
      .split(' ')
      .where((token) => token.isNotEmpty)
      .toList(growable: false);

  /// Escapes SQLite GLOB metacharacters before adding a prefix wildcard.
  ///
  /// Local terms are normalized to lowercase, so case-sensitive `GLOB` has the
  /// same matching semantics as the old lowercased `LIKE` query and can use
  /// the BINARY prefix indexes without connection-wide PRAGMA changes.
  static String globPrefixPattern(String normalized) =>
      '${escapeGlob(normalized)}*';

  static String escapeGlob(String value) {
    final output = StringBuffer();
    for (final codePoint in value.runes) {
      switch (codePoint) {
        case 0x2a: // *
          output.write('[*]');
          break;
        case 0x3f: // ?
          output.write('[?]');
          break;
        case 0x5b: // [
          output.write('[[]');
          break;
        case 0x5d: // ]
          output.write('[]]');
          break;
        default:
          output.write(String.fromCharCode(codePoint));
      }
    }
    return output.toString();
  }

  static bool _isLatinBase(int codePoint) =>
      (codePoint >= 0x0041 && codePoint <= 0x005a) ||
      (codePoint >= 0x0061 && codePoint <= 0x007a) ||
      (codePoint >= 0x00c0 && codePoint <= 0x024f) ||
      (codePoint >= 0x1e00 && codePoint <= 0x1eff);
}

const _latinFold = <int, String>{
  0x00df: 'ss',
  0x00e0: 'a',
  0x00e1: 'a',
  0x00e2: 'a',
  0x00e3: 'a',
  0x00e4: 'a',
  0x00e5: 'a',
  0x0101: 'a',
  0x0103: 'a',
  0x0105: 'a',
  0x00e6: 'ae',
  0x00e7: 'c',
  0x0107: 'c',
  0x010d: 'c',
  0x00e8: 'e',
  0x00e9: 'e',
  0x00ea: 'e',
  0x00eb: 'e',
  0x0113: 'e',
  0x0119: 'e',
  0x00ec: 'i',
  0x00ed: 'i',
  0x00ee: 'i',
  0x00ef: 'i',
  0x012b: 'i',
  0x0131: 'i',
  0x00f1: 'n',
  0x0144: 'n',
  0x00f2: 'o',
  0x00f3: 'o',
  0x00f4: 'o',
  0x00f5: 'o',
  0x00f6: 'o',
  0x00f8: 'o',
  0x014d: 'o',
  0x0153: 'oe',
  0x00f9: 'u',
  0x00fa: 'u',
  0x00fb: 'u',
  0x00fc: 'u',
  0x016b: 'u',
  0x00fd: 'y',
  0x00ff: 'y',
  0x017a: 'z',
  0x017e: 'z',
};
