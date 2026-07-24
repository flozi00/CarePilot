import '../../../core/catalog/external_catalog_http.dart';
import '../domain/product_barcode.dart';

/// Controller-facing contract for one consent-gated RxNorm lookup.
///
/// The concrete HTTP requester is private to CarePilot's controller library,
/// so every production request receives the controller-issued gate. Tests can
/// inject an in-memory implementation without gaining a network requester.
abstract interface class RxNormIdentityTransport {
  Future<List<RxNormIdentityCandidate>> searchIdentity(
    String query, {
    bool includeApproximateCandidates = false,
    required ExternalCatalogRequestGate beforeRequest,
  });

  Future<List<RxNormIdentityCandidate>> searchApproximateIdentity(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  });

  /// Resolves only active RxNorm products whose NDC is embedded in [barcode].
  Future<List<RxNormProductBarcodeCandidate>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  });
}

/// Validates the public, display-safe subset of a RxNorm response.
///
/// It is deliberately network-free so callers can parse already received data
/// without gaining a way to send an external request.
class RxNormIdentityParser {
  RxNormIdentityParser._();

  // RxNav documents both result fields as arrays and can legitimately return
  // more candidates than CarePilot will inspect. Accept a modestly wider,
  // still bounded response, then validate and retain the existing working
  // sample. This prevents a normal broad match from failing while refusing an
  // abusive result set before it reaches any property requests or UI state.
  static const _maximumAcceptedSourceCandidates = 100;
  static const _maximumSampledSourceCandidates = 20;

  static List<String> parseExactOrNormalizedIds(Map<String, Object?> response) {
    final groupValue = response['idGroup'];
    if (groupValue == null) return const [];
    final group = ExternalCatalogJson.requiredObject(groupValue, 'idGroup');
    final idsValue = group['rxnormId'];
    if (idsValue == null) return const [];
    final ids = ExternalCatalogJson.requiredList(
      idsValue,
      'idGroup.rxnormId',
      maximumLength: _maximumAcceptedSourceCandidates,
    );
    final result = <String>[];
    final seen = <String>{};
    // The accepted source list is bounded. Do not let a duplicate prefix hide
    // later unique IDs by applying the working limit before deduplication.
    for (final value in ids) {
      if (result.length >= _maximumSampledSourceCandidates) break;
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

  static RxNormProductBarcodeCandidate? parseNdcStatus(
    Map<String, Object?> response, {
    required String expectedNdc11,
  }) {
    if (!RegExp(r'^\d{11}$').hasMatch(expectedNdc11)) {
      throw const FormatException('Expected NDC is invalid.');
    }
    final statusValue = response['ndcStatus'];
    if (statusValue == null) return null;
    final status = ExternalCatalogJson.requiredObject(statusValue, 'ndcStatus');
    final statusName = ExternalCatalogJson.requiredText(
      status['status'],
      'ndcStatus.status',
      maximumLength: 16,
    );
    if (!const {
      'ACTIVE',
      'OBSOLETE',
      'ALIEN',
      'UNKNOWN',
    }.contains(statusName)) {
      throw const FormatException('RxNorm returned an invalid NDC status.');
    }
    if (statusName != 'ACTIVE') return null;

    final ndc11 = ExternalCatalogJson.requiredText(
      status['ndc11'],
      'ndcStatus.ndc11',
      maximumLength: 11,
    );
    if (ndc11 != expectedNdc11 || !RegExp(r'^\d{11}$').hasMatch(ndc11)) {
      throw const FormatException('RxNorm returned a mismatched NDC.');
    }
    if (status['active'] != 'YES' ||
        status['rxnormNdc'] != 'YES' ||
        status['conceptStatus'] != 'ACTIVE') {
      return null;
    }
    final rxcui = ExternalCatalogJson.requiredText(
      status['rxcui'],
      'ndcStatus.rxcui',
      maximumLength: 12,
    );
    if (!ExternalCatalogText.numericIdentifier(rxcui)) {
      throw const FormatException('RxNorm returned an invalid RxCUI.');
    }
    return RxNormProductBarcodeCandidate(
      rxcui: rxcui,
      ndc11: ndc11,
      productName: ExternalCatalogJson.requiredText(
        status['conceptName'],
        'ndcStatus.conceptName',
        maximumLength: 160,
      ),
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
      maximumLength: _maximumAcceptedSourceCandidates,
    );
    final result = <RxNormIdentityCandidate>[];
    final seen = <String>{};
    // The accepted source list is bounded. Non-RxNorm rows and duplicates do
    // not consume the working limit for unique usable RxNorm candidates.
    for (final rawCandidate in rawCandidates) {
      if (result.length >= _maximumSampledSourceCandidates) break;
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

/// An active U.S. drug product matched through the package's NDC barcode.
///
/// The exact product identity is still a transcription aid. It never supplies
/// the person's dose, schedule, prescriber, or a safety conclusion.
class RxNormProductBarcodeCandidate {
  const RxNormProductBarcodeCandidate({
    required this.rxcui,
    required this.ndc11,
    required this.productName,
  });

  final String rxcui;
  final String ndc11;
  final String productName;

  bool get requiresManualReview => true;
}
