import '../../../core/catalog/external_catalog_http.dart';
import '../domain/product_barcode.dart';

/// Controller-facing contract for one consent-gated U.S. supplement-label
/// lookup.
///
/// The concrete HTTP requester is private to CarePilot's controller library,
/// so every production request receives the controller-issued gate. Tests can
/// inject an in-memory implementation without gaining a network requester.
abstract interface class DsldSupplementLabelTransport {
  /// Searches only the explicitly submitted product or supplement term.
  /// Detail retrieval remains a separate explicit action.
  Future<List<DsldLabelSearchCandidate>> searchLabels(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  });

  /// Retrieves only a label a person has explicitly selected.
  Future<DsldSupplementLabel?> lookupLabel(
    String labelId, {
    required ExternalCatalogRequestGate beforeRequest,
  });

  /// Returns only labels whose stored UPC/GTIN exactly matches [barcode].
  Future<List<DsldSupplementLabel>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  });
}

/// Validates the public, display-safe subset of a DSLD response.
///
/// It is deliberately network-free so feature code can parse already received
/// data without gaining a way to send an external request.
class DsldSupplementLabelParser {
  DsldSupplementLabelParser._();

  static const _maximumSearchHits = 12;
  static const _maximumReturnedSearchHits = 8;
  static const _maximumIngredientRows = 50;
  static const _maximumAmountsPerIngredient = 4;

  static List<DsldLabelSearchCandidate> parseSearchResults(
    Map<String, Object?> response,
  ) {
    final hits = ExternalCatalogJson.requiredList(
      response['hits'],
      'hits',
      maximumLength: _maximumSearchHits,
    );
    final result = <DsldLabelSearchCandidate>[];
    final seenIds = <String>{};
    for (final rawHit in hits) {
      if (result.length >= _maximumReturnedSearchHits) break;
      final hit = ExternalCatalogJson.requiredObject(rawHit, 'hits');
      final labelId = ExternalCatalogJson.requiredText(
        hit['_id'],
        'hits._id',
        maximumLength: 12,
      );
      if (!ExternalCatalogText.numericIdentifier(labelId)) {
        throw const FormatException('DSLD returned an invalid label ID.');
      }
      final source = ExternalCatalogJson.requiredObject(
        hit['_source'],
        'hits._source',
      );
      final productName = ExternalCatalogJson.requiredText(
        source['fullName'],
        'hits._source.fullName',
        maximumLength: 240,
      );
      final brandName = ExternalCatalogJson.optionalText(
        source['brandName'],
        'hits._source.brandName',
        maximumLength: 200,
      );
      if (seenIds.add(labelId)) {
        result.add(
          DsldLabelSearchCandidate(
            labelId: labelId,
            productName: productName,
            brandName: brandName,
          ),
        );
      }
    }
    return List.unmodifiable(result);
  }

  static DsldSupplementLabel parseLabel(
    Map<String, Object?> response, {
    required String expectedLabelId,
  }) {
    final returnedId = _requiredLabelId(response['id'], 'id');
    if (returnedId != int.parse(expectedLabelId)) {
      throw const FormatException('DSLD returned a mismatched label ID.');
    }
    final ingredientRowsValue = response['ingredientRows'];
    final ingredientRows = ingredientRowsValue == null
        ? const <Object?>[]
        : ExternalCatalogJson.requiredList(
            ingredientRowsValue,
            'ingredientRows',
            maximumLength: _maximumIngredientRows,
          );
    final ingredients = <DsldDeclaredIngredient>[];
    for (final rawRow in ingredientRows) {
      final row = ExternalCatalogJson.requiredObject(rawRow, 'ingredientRows');
      final nameValue = row['name'];
      if (nameValue == null) {
        if (row['quantity'] != null) {
          throw const FormatException('DSLD ingredient is missing its name.');
        }
        continue;
      }
      ingredients.add(
        DsldDeclaredIngredient(
          name: ExternalCatalogJson.requiredText(
            nameValue,
            'ingredientRows.name',
            maximumLength: 200,
          ),
          declaredPerServingAmounts: _parseDeclaredAmounts(row['quantity']),
        ),
      );
    }
    return DsldSupplementLabel(
      labelId: expectedLabelId,
      productName: ExternalCatalogJson.requiredText(
        response['fullName'],
        'fullName',
        maximumLength: 240,
      ),
      brandName: ExternalCatalogJson.optionalText(
        response['brandName'],
        'brandName',
        maximumLength: 200,
      ),
      marketStatus: _parseMarketStatus(response['offMarket']),
      entryDate: _parseEntryDate(response['entryDate']),
      barcode: normalizeBarcode(response['upcSku']),
      ingredients: List.unmodifiable(ingredients),
    );
  }

  static String? normalizeBarcode(Object? value) {
    final text = ExternalCatalogJson.optionalText(
      value,
      'upcSku',
      maximumLength: 80,
    );
    if (text == null) return null;
    final digits = text.replaceAll(RegExp(r'[\s-]'), '');
    return ProductBarcode.tryParse(digits)?.displayValue;
  }

  static List<DsldDeclaredAmount> _parseDeclaredAmounts(Object? value) {
    if (value == null) return const [];
    final quantities = ExternalCatalogJson.requiredList(
      value,
      'ingredientRows.quantity',
      maximumLength: _maximumAmountsPerIngredient,
    );
    final result = <DsldDeclaredAmount>[];
    for (final rawQuantity in quantities) {
      final quantity = ExternalCatalogJson.requiredObject(
        rawQuantity,
        'ingredientRows.quantity',
      );
      final amountValue = quantity['quantity'];
      if (amountValue is! num ||
          !amountValue.isFinite ||
          amountValue <= 0 ||
          amountValue > 1000000000) {
        throw const FormatException('DSLD declared amount is invalid.');
      }
      final unit = ExternalCatalogJson.requiredText(
        quantity['unit'],
        'ingredientRows.quantity.unit',
        maximumLength: 24,
      );
      if (!_isAllowedUnit(unit)) {
        throw const FormatException(
          'DSLD declared amount uses an invalid unit.',
        );
      }
      result.add(
        DsldDeclaredAmount(amount: amountValue.toDouble(), unit: unit),
      );
    }
    return List.unmodifiable(result);
  }

  static int _requiredLabelId(Object? value, String field) {
    if (value is! int || value < 1 || value.toString().length > 12) {
      throw FormatException('$field must be a positive DSLD label ID.');
    }
    return value;
  }

  static DsldMarketStatus _parseMarketStatus(Object? value) {
    if (value == null) return DsldMarketStatus.unknown;
    if (value is! int || (value != 0 && value != 1)) {
      throw const FormatException('DSLD market status is invalid.');
    }
    return value == 0 ? DsldMarketStatus.onMarket : DsldMarketStatus.offMarket;
  }

  static DateTime? _parseEntryDate(Object? value) {
    final text = ExternalCatalogJson.optionalText(
      value,
      'entryDate',
      maximumLength: 10,
    );
    if (text == null) return null;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      throw const FormatException('DSLD entry date is invalid.');
    }
    final year = int.parse(text.substring(0, 4));
    final month = int.parse(text.substring(5, 7));
    final day = int.parse(text.substring(8, 10));
    if (year < 1900 || year > 2100) {
      throw const FormatException('DSLD entry date is invalid.');
    }
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      throw const FormatException('DSLD entry date is invalid.');
    }
    return date;
  }

  static bool _isAllowedUnit(String value) =>
      _declaredUnits.contains(value.toLowerCase().replaceAll('μ', 'µ'));

  static const _declaredUnits = <String>{
    '%',
    'µg',
    'mcg',
    'mg',
    'g',
    'kg',
    'iu',
    'ml',
    'l',
    'kcal',
    'kj',
    'cfu',
    'million cfu',
    'billion cfu',
    'mg dfe',
    'mcg dfe',
    'µg dfe',
    'mcg rae',
    'µg rae',
    'mg ne',
    'mcg ate',
  };
}

/// A search result is intentionally limited to the label identity and the
/// product/brand text needed for an explicit user choice.
class DsldLabelSearchCandidate {
  const DsldLabelSearchCandidate({
    required this.labelId,
    required this.productName,
    required this.brandName,
  });

  static const sourceLabel =
      'NIH Dietary Supplement Label Database (U.S. labels)';
  static const sourceAttribution =
      'U.S. NIH Office of Dietary Supplements label data. It is not a current '
      'formulation, availability, quality, or endorsement check.';

  final String labelId;
  final String productName;
  final String? brandName;

  bool get requiresManualReview => true;
}

/// A conservative transcription of a selected U.S. supplement label.
class DsldSupplementLabel {
  const DsldSupplementLabel({
    required this.labelId,
    required this.productName,
    required this.brandName,
    required this.marketStatus,
    required this.entryDate,
    required this.ingredients,
    this.barcode,
  });

  static const sourceLabel = DsldLabelSearchCandidate.sourceLabel;
  static const sourceAttribution = DsldLabelSearchCandidate.sourceAttribution;

  final String labelId;
  final String productName;
  final String? brandName;
  final DsldMarketStatus marketStatus;
  final DateTime? entryDate;
  final List<DsldDeclaredIngredient> ingredients;
  final String? barcode;

  bool get requiresManualReview => true;
}

enum DsldMarketStatus { onMarket, offMarket, unknown }

class DsldDeclaredIngredient {
  const DsldDeclaredIngredient({
    required this.name,
    required this.declaredPerServingAmounts,
  });

  final String name;
  final List<DsldDeclaredAmount> declaredPerServingAmounts;
}

/// A raw amount from a label's ingredient row. It is not a recommended dose.
class DsldDeclaredAmount {
  const DsldDeclaredAmount({required this.amount, required this.unit});

  final double amount;
  final String unit;
}
