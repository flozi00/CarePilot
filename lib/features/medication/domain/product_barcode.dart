/// A validated GTIN read from a retail or GS1 product barcode.
///
/// The value is stored as GTIN-14 so UPC-A, EAN-13, and GS1 DataMatrix scans
/// share one representation. The check digit is always verified before a
/// barcode can reach an external product lookup.
class ProductBarcode {
  const ProductBarcode._(this.gtin);

  final String gtin;

  /// Parses a scanner value without accepting arbitrary QR-code or free text.
  ///
  /// GS1 DataMatrix and GS1-128 readers commonly return a symbology identifier
  /// followed by application identifier 01 and a 14-digit GTIN. Parenthesized
  /// human-readable AI text is accepted as well for deterministic tests and
  /// future manual scanner adapters.
  static ProductBarcode? tryParse(String? rawValue, {bool isUpcE = false}) {
    if (rawValue == null) return null;
    var value = rawValue.trim();
    if (value.length >= 3 && value.startsWith(']')) {
      value = value.substring(3);
    }

    final parenthesizedGtin = RegExp(r'^\(01\)(\d{14})').firstMatch(value);
    final gs1Gtin =
        parenthesizedGtin?.group(1) ??
        RegExp(r'^01(\d{14})').firstMatch(value)?.group(1);
    if (gs1Gtin != null) return _fromGtin(gs1Gtin);

    if (!RegExp(r'^\d+$').hasMatch(value)) return null;
    if (isUpcE) {
      value = _expandUpcE(value) ?? '';
    }
    final gtin = switch (value.length) {
      8 => '000000$value',
      12 => '00$value',
      13 => '0$value',
      14 => value,
      _ => null,
    };
    return gtin == null ? null : _fromGtin(gtin);
  }

  static ProductBarcode? _fromGtin(String gtin) {
    if (!_hasValidCheckDigit(gtin)) return null;
    return ProductBarcode._(gtin);
  }

  /// The shortest standard GTIN representation for display and DSLD matching.
  String get displayValue {
    if (gtin.startsWith('000000')) return gtin.substring(6);
    if (gtin.startsWith('00')) return gtin.substring(2);
    if (gtin.startsWith('0')) return gtin.substring(1);
    return gtin;
  }

  /// Possible CMS 11-digit NDCs embedded in a U.S. pharmaceutical GTIN.
  ///
  /// A current 10-digit FDA NDC has three legal segment layouts. GTIN does not
  /// retain those separators, so the transport checks all three normalized
  /// candidates and only exposes active RxNorm matches.
  List<String> get ndc11Candidates {
    if (gtin.substring(1, 3) != '03') return const [];
    final ndc10 = gtin.substring(3, 13);
    return List.unmodifiable({
      '0${ndc10.substring(0, 4)}${ndc10.substring(4, 8)}'
          '${ndc10.substring(8)}',
      '${ndc10.substring(0, 5)}0${ndc10.substring(5, 8)}'
          '${ndc10.substring(8)}',
      '${ndc10.substring(0, 5)}${ndc10.substring(5, 9)}'
          '0${ndc10.substring(9)}',
    });
  }

  static bool _hasValidCheckDigit(String value) {
    if (value.length != 14 || !RegExp(r'^\d{14}$').hasMatch(value)) {
      return false;
    }
    var sum = 0;
    var weight = 3;
    for (var index = value.length - 2; index >= 0; index--) {
      sum += int.parse(value[index]) * weight;
      weight = weight == 3 ? 1 : 3;
    }
    return (10 - (sum % 10)) % 10 == int.parse(value[value.length - 1]);
  }

  static String? _expandUpcE(String value) {
    if (!RegExp(r'^[01]\d{7}$').hasMatch(value)) return null;
    final numberSystem = value[0];
    final payload = value.substring(1, 7);
    final checkDigit = value[7];
    final last = payload[5];
    final upcA = switch (last) {
      '0' || '1' || '2' =>
        '$numberSystem${payload.substring(0, 2)}$last'
            '0000${payload.substring(2, 5)}$checkDigit',
      '3' =>
        '$numberSystem${payload.substring(0, 3)}'
            '00000${payload.substring(3, 5)}$checkDigit',
      '4' =>
        '$numberSystem${payload.substring(0, 4)}'
            '00000${payload[4]}$checkDigit',
      _ =>
        '$numberSystem${payload.substring(0, 5)}'
            '0000$last$checkDigit',
    };
    return _hasValidCheckDigit('00$upcA') ? upcA : null;
  }
}
