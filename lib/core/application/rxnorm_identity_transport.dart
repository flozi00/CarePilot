part of 'carepilot_controller.dart';

/// The only production RxNorm requester.
///
/// This private controller-library implementation cannot be constructed by UI
/// or feature code that might skip consent, revocation, cooldown, or audit
/// handling. All requests must carry the controller-issued gate.
class _RxNormIdentityTransport implements RxNormIdentityTransport {
  _RxNormIdentityTransport()
    : _reader = ExternalCatalogHttpReader(
        permittedHosts: const {_host},
        userAgent: _userAgent,
      );

  static const _host = 'rxnav.nlm.nih.gov';
  static const _userAgent = 'CarePilot/0.1 (local-first mobile app)';
  static const _wholeSearchTimeout = Duration(seconds: 25);
  static const _maximumReturnedCandidates = 5;
  static const _maximumPropertyLookups = 8;
  static const _maximumBarcodeCandidates = 3;

  final ExternalCatalogHttpReader _reader;

  @override
  Future<List<RxNormIdentityCandidate>> searchIdentity(
    String query, {
    bool includeApproximateCandidates = false,
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final safeQuery = ExternalCatalogText.requiredSearchQuery(query);
    final deadline = DateTime.now().add(_wholeSearchTimeout);
    bool canStartRequest() => DateTime.now().isBefore(deadline);
    if (!canStartRequest()) return const [];
    final exactResponse = await _reader.getJson(
      host: _host,
      path: '/REST/rxcui.json',
      queryParameters: {'name': safeQuery, 'allsrc': '0', 'search': '2'},
      beforeRequest: beforeRequest,
    );
    final exactIds = RxNormIdentityParser.parseExactOrNormalizedIds(
      exactResponse!,
    );
    final result = <RxNormIdentityCandidate>[];
    final seenIds = <String>{};
    for (final rxcui in exactIds.take(_maximumPropertyLookups)) {
      if (result.length >= _maximumReturnedCandidates || !canStartRequest()) {
        break;
      }
      final properties = await _reader.getJson(
        host: _host,
        path: '/REST/rxcui/$rxcui/properties.json',
        allowNotFound: true,
        beforeRequest: beforeRequest,
      );
      if (properties == null) continue;
      final candidate = RxNormIdentityParser.parseExactProperties(
        properties,
        expectedRxcui: rxcui,
      );
      if (candidate != null && seenIds.add(candidate.rxcui)) {
        result.add(candidate);
      }
    }
    if (!includeApproximateCandidates ||
        result.length >= _maximumReturnedCandidates ||
        !canStartRequest()) {
      return List.unmodifiable(result);
    }

    final approximateCandidates = await _searchApproximateCandidates(
      safeQuery,
      beforeRequest: beforeRequest,
    );
    for (final candidate in approximateCandidates) {
      if (result.length >= _maximumReturnedCandidates) break;
      if (seenIds.add(candidate.rxcui)) result.add(candidate);
    }
    return List.unmodifiable(result);
  }

  @override
  Future<List<RxNormIdentityCandidate>> searchApproximateIdentity(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final safeQuery = ExternalCatalogText.requiredSearchQuery(query);
    return _searchApproximateCandidates(
      safeQuery,
      beforeRequest: beforeRequest,
    );
  }

  @override
  Future<List<RxNormProductBarcodeCandidate>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final ndcs = barcode.ndc11Candidates;
    if (ndcs.isEmpty) return const [];
    final result = <RxNormProductBarcodeCandidate>[];
    final seenRxcuis = <String>{};
    for (final ndc11 in ndcs) {
      final response = await _reader.getJson(
        host: _host,
        path: '/REST/ndcstatus.json',
        queryParameters: {'ndc': ndc11, 'history': '1', 'altpkg': '0'},
        beforeRequest: beforeRequest,
      );
      final candidate = RxNormIdentityParser.parseNdcStatus(
        response!,
        expectedNdc11: ndc11,
      );
      if (candidate != null && seenRxcuis.add(candidate.rxcui)) {
        result.add(candidate);
        if (result.length >= _maximumBarcodeCandidates) break;
      }
    }
    return List.unmodifiable(result);
  }

  Future<List<RxNormIdentityCandidate>> _searchApproximateCandidates(
    String safeQuery, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final approximateResponse = await _reader.getJson(
      host: _host,
      path: '/REST/approximateTerm.json',
      queryParameters: {'term': safeQuery, 'maxEntries': '5', 'option': '1'},
      beforeRequest: beforeRequest,
    );
    return List<RxNormIdentityCandidate>.unmodifiable(
      RxNormIdentityParser.parseApproximateCandidates(
        approximateResponse!,
      ).take(_maximumReturnedCandidates),
    );
  }
}
