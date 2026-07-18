import 'package:http/http.dart' as http;

import '../../../core/catalog/external_catalog_http.dart';

/// Explicit, non-persistent lookup for U.S. Dietary Supplement Label Database
/// records. Search and label-detail retrieval are intentionally separate so a
/// caller can show the source and ask before requesting a selected label.
class DsldSupplementLabelLookup {
  DsldSupplementLabelLookup({
    http.Client? client,
    ExternalCatalogHttpReader? reader,
  }) : assert(client == null || reader == null),
       _reader =
           reader ??
           ExternalCatalogHttpReader(
             permittedHosts: const {_host},
             userAgent: _userAgent,
             client: client,
           );

  static const _host = 'api.ods.od.nih.gov';
  static const _userAgent = 'CarePilot/0.1 (local-first mobile app)';
  static const _maximumSearchHits = 12;
  static const _maximumReturnedSearchHits = 8;
  static const _maximumIngredientRows = 50;
  static const _maximumAmountsPerIngredient = 4;

  final ExternalCatalogHttpReader _reader;

  /// Sends [query] to DSLD only when a caller explicitly invokes this method.
  /// It returns display-safe search choices and never requests label details.
  Future<List<DsldLabelSearchCandidate>> searchLabels(
    String query, {
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    final safeQuery = ExternalCatalogText.requiredSearchQuery(query);
    final response = await _reader.getJson(
      host: _host,
      path: '/dsld/v9/search-filter',
      queryParameters: {
        'q': safeQuery,
        'size': '8',
        'from': '0',
        'status': '1',
        'sort_by': '_score',
      },
      beforeRequest: beforeRequest,
    );
    return parseSearchResults(response!);
  }

  /// Retrieves the selected label only. The result is a label transcription,
  /// not an intake plan, identity mapping, or safety evaluation.
  Future<DsldSupplementLabel?> lookupLabel(
    String labelId, {
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    if (!ExternalCatalogText.numericIdentifier(labelId)) {
      throw const FormatException('Invalid DSLD label ID.');
    }
    final response = await _reader.getJson(
      host: _host,
      path: '/dsld/v9/label/$labelId',
      allowNotFound: true,
      beforeRequest: beforeRequest,
    );
    if (response == null) return null;
    return parseLabel(response, expectedLabelId: labelId);
  }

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
      ingredients: List.unmodifiable(ingredients),
    );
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
  });

  static const sourceLabel = DsldLabelSearchCandidate.sourceLabel;
  static const sourceAttribution = DsldLabelSearchCandidate.sourceAttribution;

  final String labelId;
  final String productName;
  final String? brandName;
  final DsldMarketStatus marketStatus;
  final DateTime? entryDate;
  final List<DsldDeclaredIngredient> ingredients;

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
