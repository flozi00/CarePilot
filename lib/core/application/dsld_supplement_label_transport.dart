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
}
