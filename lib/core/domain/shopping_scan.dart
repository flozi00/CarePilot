import 'dart:convert';

import 'food_safety_screening.dart';

/// Where the stored Shopping Guard verdict came from.
///
/// Product-data scans must never contain label text. Label text is only kept
/// after a separate, explicit label-review save action.
enum ShoppingScanBasis { productData, labelText }

/// A bounded, local record of one explicitly saved Shopping Guard review.
///
/// This is a historical snapshot. It must be shown as the verdict that was
/// displayed at [scannedAt], not recomputed into a different verdict later.
class ShoppingScan {
  ShoppingScan({
    required String id,
    required this.verdict,
    required this.basis,
    required this.scannedAt,
    String? barcode,
    String? productId,
    String? productName,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
  }) : id = _requiredIdentifier(id),
       barcode = _barcode(barcode),
       productId = _optionalText(productId, maximum: 160),
       productName = _optionalText(productName, maximum: 200),
       matchedTerms = _matchedTerms(matchedTerms),
       capturedLabelText = _labelText(capturedLabelText) {
    if (scannedAt.year < 2000 || scannedAt.year > 2100) {
      throw ArgumentError.value(scannedAt, 'scannedAt', 'must be 2000–2100');
    }
    if (basis == ShoppingScanBasis.productData &&
        this.capturedLabelText != null) {
      throw ArgumentError.value(
        capturedLabelText,
        'capturedLabelText',
        'may only be stored for an explicit label-text review',
      );
    }
    if (basis == ShoppingScanBasis.labelText &&
        this.capturedLabelText == null) {
      throw ArgumentError.value(
        capturedLabelText,
        'capturedLabelText',
        'is required for a label-text review',
      );
    }
    if (this.barcode == null &&
        this.productId == null &&
        this.productName == null &&
        this.capturedLabelText == null) {
      throw ArgumentError(
        'A scan needs a barcode, product identity, or explicitly saved label text',
      );
    }
  }

  static const maximumHistoryEntries = 200;
  static const maximumMatchedTerms = 20;
  static const maximumLabelCharacters = 4000;

  static String validateId(String value) => _requiredIdentifier(value);

  static String validateCapturedLabelText(String value) {
    final normalized = _labelText(value);
    if (normalized == null) {
      throw ArgumentError.value(
        value,
        'capturedLabelText',
        'must be 1–4000 characters',
      );
    }
    return normalized;
  }

  final String id;
  final ShoppingVerdict verdict;
  final ShoppingScanBasis basis;
  final DateTime scannedAt;
  final String? barcode;
  final String? productId;
  final String? productName;
  final List<String> matchedTerms;
  final String? capturedLabelText;

  Map<String, Object?> toStorageMap() => {
    'id': id,
    'barcode': barcode,
    'product_id': productId,
    'product_name': productName,
    'verdict': verdict.name,
    'basis': basis.name,
    'matched_terms_json': jsonEncode(matchedTerms),
    'label_text': capturedLabelText,
    'scanned_at': scannedAt.toUtc().toIso8601String(),
  };

  /// Parses the database/backup representation without trusting its contents.
  factory ShoppingScan.fromStorageMap(Map<String, Object?> map) {
    try {
      final id = map['id'];
      final verdict = _shoppingVerdict(map['verdict']);
      final basis = _shoppingScanBasis(map['basis']);
      final scannedAt = _timestamp(map['scanned_at']);
      if (id is! String ||
          verdict == null ||
          basis == null ||
          scannedAt == null) {
        throw const FormatException(
          'Ungültiger Shopping-Guard-Verlaufseintrag',
        );
      }
      return ShoppingScan(
        id: id,
        verdict: verdict,
        basis: basis,
        scannedAt: scannedAt,
        barcode: map['barcode'] as String?,
        productId: map['product_id'] as String?,
        productName: map['product_name'] as String?,
        matchedTerms: _storageMatchedTerms(map['matched_terms_json']),
        capturedLabelText: map['label_text'] as String?,
      );
    } on FormatException {
      rethrow;
    } on ArgumentError {
      throw const FormatException('Ungültiger Shopping-Guard-Verlaufseintrag');
    } on TypeError {
      throw const FormatException('Ungültiger Shopping-Guard-Verlaufseintrag');
    }
  }

  static ShoppingScan? tryFromStorageMap(Map<String, Object?> map) {
    try {
      return ShoppingScan.fromStorageMap(map);
    } on FormatException {
      return null;
    }
  }
}

/// Keeps the complete bounded history visible before destructive actions are
/// offered in the interface.
class ShoppingScanHistory {
  const ShoppingScanHistory._();

  static List<ShoppingScan> newestFirst(Iterable<ShoppingScan> values) {
    final scans = values.toList()
      ..sort((left, right) {
        final time = right.scannedAt.compareTo(left.scannedAt);
        return time == 0 ? right.id.compareTo(left.id) : time;
      });
    return List.unmodifiable(scans.take(ShoppingScan.maximumHistoryEntries));
  }
}

String _requiredIdentifier(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty ||
      normalized.length > 160 ||
      _hasControl(normalized)) {
    throw ArgumentError.value(value, 'id', 'must be a bounded identifier');
  }
  return normalized;
}

String? _barcode(String? value) {
  final normalized = _optionalText(value, maximum: 64);
  if (normalized == null) return null;
  if (!RegExp(r'^[0-9A-Za-z._:-]+$').hasMatch(normalized)) {
    throw ArgumentError.value(
      value,
      'barcode',
      'contains unsupported characters',
    );
  }
  return normalized;
}

String? _optionalText(String? value, {required int maximum}) {
  if (value == null) return null;
  final normalized = value.trim();
  if (normalized.isEmpty) return null;
  if (normalized.length > maximum || _hasControl(normalized)) {
    throw ArgumentError.value(value, 'text', 'must be bounded plain text');
  }
  return normalized;
}

String? _labelText(String? value) {
  if (value == null) return null;
  final normalized = value
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .trim();
  if (normalized.isEmpty ||
      normalized.length > ShoppingScan.maximumLabelCharacters) {
    throw ArgumentError.value(
      value,
      'capturedLabelText',
      'must be 1–4000 characters',
    );
  }
  if (_hasUnsafeLabelControl(normalized)) {
    throw ArgumentError.value(
      value,
      'capturedLabelText',
      'contains an invalid character',
    );
  }
  return normalized;
}

List<String> _matchedTerms(Iterable<String> values) {
  final terms = <String>{};
  for (final value in values) {
    final normalized = value.trim();
    if (normalized.isEmpty ||
        normalized.length > 100 ||
        _hasControl(normalized)) {
      throw ArgumentError.value(value, 'matchedTerms', 'must be bounded terms');
    }
    terms.add(normalized);
  }
  if (terms.length > ShoppingScan.maximumMatchedTerms) {
    throw ArgumentError.value(
      values,
      'matchedTerms',
      'contains too many terms',
    );
  }
  return List.unmodifiable(terms.toList()..sort());
}

List<String> _storageMatchedTerms(Object? value) {
  if (value is! String || value.length > 4096) {
    throw const FormatException('Ungültige Treffer im Shopping-Guard-Verlauf');
  }
  final decoded = jsonDecode(value);
  if (decoded is! List || decoded.any((item) => item is! String)) {
    throw const FormatException('Ungültige Treffer im Shopping-Guard-Verlauf');
  }
  return decoded.cast<String>();
}

ShoppingVerdict? _shoppingVerdict(Object? value) {
  if (value is! String) return null;
  for (final candidate in ShoppingVerdict.values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

ShoppingScanBasis? _shoppingScanBasis(Object? value) {
  if (value is! String) return null;
  for (final candidate in ShoppingScanBasis.values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

DateTime? _timestamp(Object? value) {
  if (value is! String || value.length > 64) return null;
  return DateTime.tryParse(value);
}

bool _hasControl(String value) => value.runes.any(_isUnsafeControl);

bool _hasUnsafeLabelControl(String value) => value.runes.any(
  (codePoint) =>
      (_isUnsafeControl(codePoint) && codePoint != 0x09 && codePoint != 0x0a),
);

bool _isUnsafeControl(int codePoint) =>
    codePoint < 0x20 ||
    (codePoint >= 0x7f && codePoint <= 0x9f) ||
    codePoint == 0x061c ||
    (codePoint >= 0x200b && codePoint <= 0x200f) ||
    (codePoint >= 0x202a && codePoint <= 0x202e) ||
    (codePoint >= 0x2066 && codePoint <= 0x2069) ||
    codePoint == 0xfeff;
