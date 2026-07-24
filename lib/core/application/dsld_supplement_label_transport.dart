part of 'carepilot_controller.dart';

/// The only production NIH Dietary Supplement Label Database requester.
///
/// This private controller-library implementation cannot be constructed by UI
/// or feature code that might skip consent, revocation, cooldown, or audit
/// handling. Every request must carry the controller-issued gate.
class _DsldSupplementLabelTransport implements DsldSupplementLabelTransport {
  _DsldSupplementLabelTransport()
    : _reader = ExternalCatalogHttpReader(
        permittedHosts: const {_host},
        userAgent: _userAgent,
      );

  static const _host = 'api.ods.od.nih.gov';
  static const _userAgent = 'CarePilot/0.1 (local-first mobile app)';
  static const _wholeBarcodeLookupTimeout = Duration(seconds: 25);

  final ExternalCatalogHttpReader _reader;

  @override
  Future<List<DsldLabelSearchCandidate>> searchLabels(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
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
    return DsldSupplementLabelParser.parseSearchResults(response!);
  }

  @override
  Future<DsldSupplementLabel?> lookupLabel(
    String labelId, {
    required ExternalCatalogRequestGate beforeRequest,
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
    return DsldSupplementLabelParser.parseLabel(
      response,
      expectedLabelId: labelId,
    );
  }

  @override
  Future<List<DsldSupplementLabel>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final expectedBarcode = barcode.displayValue;
    final response = await _reader.getJson(
      host: _host,
      path: '/dsld/v9/search-filter',
      queryParameters: {
        // This value is constructed only from a validated GTIN. Quoting the
        // provider's printed UPC grouping prevents individual digit tokens
        // from returning unrelated label text.
        'q': '"${_formatBarcodeForSearch(expectedBarcode)}"',
        'size': '8',
        'from': '0',
        'status': '2',
        'sort_by': '_score',
      },
      beforeRequest: beforeRequest,
    );
    final candidates = DsldSupplementLabelParser.parseSearchResults(response!);
    final deadline = DateTime.now().add(_wholeBarcodeLookupTimeout);
    final result = <DsldSupplementLabel>[];
    for (final candidate in candidates) {
      if (!DateTime.now().isBefore(deadline)) break;
      final label = await lookupLabel(
        candidate.labelId,
        beforeRequest: beforeRequest,
      );
      if (label?.barcode == expectedBarcode) result.add(label!);
    }
    return List.unmodifiable(result);
  }

  static String _formatBarcodeForSearch(String value) => switch (value.length) {
    8 => '${value.substring(0, 4)} ${value.substring(4)}',
    12 =>
      '${value[0]} ${value.substring(1, 6)} '
          '${value.substring(6, 11)} ${value[11]}',
    13 => '${value[0]} ${value.substring(1, 7)} ${value.substring(7)}',
    _ => value,
  };
}
