import 'package:http/http.dart' as http;

import '../../../core/catalog/external_catalog_http.dart';

/// Explicit, non-persistent identity lookup for the U.S. RxNorm vocabulary.
///
/// Results are display-safe suggestions only. They do not resolve a CarePilot
/// safety identity and must never populate a dose, schedule, route, food
/// requirement, indication, or interaction rule without separate user review.
class RxNormIdentityLookup {
  RxNormIdentityLookup({
    http.Client? client,
    ExternalCatalogHttpReader? reader,
    this.wholeSearchTimeout = const Duration(seconds: 25),
    DateTime Function()? now,
  }) : assert(client == null || reader == null),
       _reader =
           reader ??
           ExternalCatalogHttpReader(
             permittedHosts: const {_host},
             userAgent: _userAgent,
             client: client,
           ),
       _now = now ?? DateTime.now {
    if (wholeSearchTimeout < _minimumWholeSearchTimeout ||
        wholeSearchTimeout > _maximumWholeSearchTimeout) {
      throw ArgumentError.value(
        wholeSearchTimeout,
        'wholeSearchTimeout',
        'RxNorm searches must have a 20 to 30 second whole-search limit.',
      );
    }
  }

  static const _host = 'rxnav.nlm.nih.gov';
  static const _userAgent = 'CarePilot/0.1 (local-first mobile app)';
  static const _maximumSourceCandidates = 20;
  static const _maximumReturnedCandidates = 5;
  static const _maximumPropertyLookups = 8;
  static const _minimumWholeSearchTimeout = Duration(seconds: 20);
  static const _maximumWholeSearchTimeout = Duration(seconds: 30);

  final ExternalCatalogHttpReader _reader;
  final DateTime Function() _now;

  /// Limits how long this action may start follow-up requests. An individual
  /// request remains protected by [ExternalCatalogHttpReader]'s own timeout.
  final Duration wholeSearchTimeout;

  /// Searches active RxNorm names exactly, then with RxNorm's documented
  /// normalized matching. Approximate matching is a separate, opt-in fallback
  /// because it is not an identity confirmation.
  Future<List<RxNormIdentityCandidate>> searchIdentity(
    String query, {
    bool includeApproximateCandidates = false,
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    final safeQuery = ExternalCatalogText.requiredSearchQuery(query);
    final deadline = _now().add(wholeSearchTimeout);
    bool canStartRequest() => _now().isBefore(deadline);
    if (!canStartRequest()) return const [];
    final exactResponse = await _reader.getJson(
      host: _host,
      path: '/REST/rxcui.json',
      queryParameters: {'name': safeQuery, 'allsrc': '0', 'search': '2'},
      beforeRequest: beforeRequest,
    );
    final exactIds = parseExactOrNormalizedIds(exactResponse!);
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
      final candidate = parseExactProperties(properties, expectedRxcui: rxcui);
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

  /// Searches only RxNorm's close-name endpoint. This is deliberately
  /// separate from [searchIdentity] so an explicitly selected misspelling
  /// fallback does not repeat exact or property requests.
  Future<List<RxNormIdentityCandidate>> searchApproximateIdentity(
    String query, {
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    final safeQuery = ExternalCatalogText.requiredSearchQuery(query);
    final deadline = _now().add(wholeSearchTimeout);
    if (!_now().isBefore(deadline)) return const [];
    return _searchApproximateCandidates(
      safeQuery,
      beforeRequest: beforeRequest,
    );
  }

  Future<List<RxNormIdentityCandidate>> _searchApproximateCandidates(
    String safeQuery, {
    ExternalCatalogRequestGate? beforeRequest,
  }) async {
    final approximateResponse = await _reader.getJson(
      host: _host,
      path: '/REST/approximateTerm.json',
      queryParameters: {'term': safeQuery, 'maxEntries': '5', 'option': '1'},
      beforeRequest: beforeRequest,
    );
    return List<RxNormIdentityCandidate>.unmodifiable(
      parseApproximateCandidates(
        approximateResponse!,
      ).take(_maximumReturnedCandidates),
    );
  }

  static List<String> parseExactOrNormalizedIds(Map<String, Object?> response) {
    final groupValue = response['idGroup'];
    if (groupValue == null) return const [];
    final group = ExternalCatalogJson.requiredObject(groupValue, 'idGroup');
    final idsValue = group['rxnormId'];
    if (idsValue == null) return const [];
    final ids = ExternalCatalogJson.requiredList(
      idsValue,
      'idGroup.rxnormId',
      maximumLength: _maximumSourceCandidates,
    );
    final result = <String>[];
    final seen = <String>{};
    for (final value in ids) {
      final rxcui = ExternalCatalogJson.requiredText(
        value,
        'idGroup.rxnormId',
        maximumLength: 12,
      );
      if (!ExternalCatalogText.numericIdentifier(rxcui)) {
        throw const FormatException('RxNorm returned an invalid RxCUI.');
      }
      if (seen.add(rxcui)) result.add(rxcui);
    }
    return List.unmodifiable(result);
  }

  static RxNormIdentityCandidate? parseExactProperties(
    Map<String, Object?> response, {
    required String expectedRxcui,
  }) {
    final propertiesValue = response['properties'];
    if (propertiesValue == null) return null;
    final properties = ExternalCatalogJson.requiredObject(
      propertiesValue,
      'properties',
    );
    final rxcui = ExternalCatalogJson.requiredText(
      properties['rxcui'],
      'properties.rxcui',
      maximumLength: 12,
    );
    if (rxcui != expectedRxcui ||
        !ExternalCatalogText.numericIdentifier(rxcui)) {
      throw const FormatException('RxNorm returned a mismatched RxCUI.');
    }
    return RxNormIdentityCandidate(
      rxcui: rxcui,
      displayName: ExternalCatalogJson.requiredText(
        properties['name'],
        'properties.name',
        maximumLength: 240,
      ),
      matchKind: RxNormMatchKind.exactOrNormalized,
    );
  }

  static List<RxNormIdentityCandidate> parseApproximateCandidates(
    Map<String, Object?> response,
  ) {
    final groupValue = response['approximateGroup'];
    if (groupValue == null) return const [];
    final group = ExternalCatalogJson.requiredObject(
      groupValue,
      'approximateGroup',
    );
    final candidatesValue = group['candidate'];
    if (candidatesValue == null) return const [];
    final rawCandidates = ExternalCatalogJson.requiredList(
      candidatesValue,
      'approximateGroup.candidate',
      maximumLength: _maximumSourceCandidates,
    );
    final result = <RxNormIdentityCandidate>[];
    final seen = <String>{};
    for (final rawCandidate in rawCandidates) {
      final candidate = ExternalCatalogJson.requiredObject(
        rawCandidate,
        'approximateGroup.candidate',
      );
      final source = ExternalCatalogJson.requiredText(
        candidate['source'],
        'approximateGroup.candidate.source',
        maximumLength: 24,
      );
      // Approximate results may include restricted or non-RxNorm vocabularies.
      // Do not surface them without a separate licensing and provenance review.
      if (source != 'RXNORM') continue;
      final rxcui = ExternalCatalogJson.requiredText(
        candidate['rxcui'],
        'approximateGroup.candidate.rxcui',
        maximumLength: 12,
      );
      if (!ExternalCatalogText.numericIdentifier(rxcui)) {
        throw const FormatException('RxNorm returned an invalid RxCUI.');
      }
      final displayName = ExternalCatalogJson.requiredText(
        candidate['name'],
        'approximateGroup.candidate.name',
        maximumLength: 240,
      );
      if (seen.add(rxcui)) {
        result.add(
          RxNormIdentityCandidate(
            rxcui: rxcui,
            displayName: displayName,
            matchKind: RxNormMatchKind.approximate,
          ),
        );
      }
    }
    return List.unmodifiable(result);
  }
}

enum RxNormMatchKind { exactOrNormalized, approximate }

/// A U.S.-source identity suggestion. It deliberately carries no clinical
/// interpretation or structured dosing data.
class RxNormIdentityCandidate {
  const RxNormIdentityCandidate({
    required this.rxcui,
    required this.displayName,
    required this.matchKind,
  });

  static const sourceLabel = 'RxNorm (U.S. National Library of Medicine)';
  static const sourceAttribution =
      'This product uses publicly available data from the U.S. National '
      'Library of Medicine (NLM), National Institutes of Health, Department '
      'of Health and Human Services; NLM is not responsible for the product '
      'and does not endorse or recommend this or any other product.';

  final String rxcui;
  final String displayName;
  final RxNormMatchKind matchKind;

  /// Even exact/normalized results need user confirmation before use.
  bool get requiresManualReview => true;
}
