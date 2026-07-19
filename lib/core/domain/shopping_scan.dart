import 'dart:convert';

import 'package:cryptography/dart.dart';

import '../catalog/catalog_text.dart';
import 'food_safety_screening.dart';
import 'food_safety_vocabulary.dart';
import 'label_completeness.dart';
import 'models.dart';
import 'shopping_guard_verdict_combiner.dart';
import '../../features/nutrition/domain/live_label_ocr_consensus.dart';
import '../../features/nutrition/domain/shopping_guard_same_package_attestation.dart';

/// Where the stored Shopping Guard verdict came from.
///
/// Product-data scans must never contain label text. Label text is retained
/// only after an explicit label-review save action, either on its own or in a
/// repository-owned cross-check with the current catalog product.
enum ShoppingScanBasis { productData, labelText, crossCheckedProductAndLabel }

/// The capture provenance required for a stored label-text all-clear.
///
/// This is deliberately not a general assertion a caller can attach to an
/// arbitrary label. Only [ShoppingScan.reviewedLiveLabelText] can create a
/// scan with this value after it has re-screened a live, text-bound proof.
enum ShoppingScanLabelProvenance { liveOcrProof }

/// The review provenance required for a stored product-data all-clear.
///
/// A current catalog product and profile must be read in the same repository
/// transaction before a product-data green result can carry this marker.
enum ShoppingScanProductProvenance { currentCatalogReview }

/// The repository-owned review marker for a combined product and live-label
/// result. It is never portable authority: backup import strips it and
/// requires a fresh review before a combined all-clear can return.
enum ShoppingScanCombinedProvenance { transactionallyReScreened }

/// The explicit person-confirmed relationship between a captured label and
/// the product barcode in a combined Shopping Guard review.
///
/// This records capture context and a user's confirmation only. It is not
/// cryptographic or physical proof that the camera saw that package.
enum ShoppingScanCombinedCaptureBinding { userAttestedSamePackage }

/// Bounded source-specific evidence retained with a combined review.
///
/// The displayed [ShoppingScan.matchedTerms] remains the union for existing
/// history UI, while this record preserves whether each term came from the
/// current product metadata or the exact live label. Each source keeps a
/// deterministic explanatory sample rather than every alias that contributed
/// to its already-derived verdict. It deliberately keeps no raw profile data
/// and is only created by a trusted combined review factory.
final class ShoppingScanCombinedEvidence {
  ShoppingScanCombinedEvidence._({
    required this.productVerdict,
    required this.labelVerdict,
    required Iterable<String> productMatchedTerms,
    required Iterable<String> labelMatchedTerms,
    required Iterable<LabelCompletenessReason> labelIncompletenessReasons,
  }) : productMatchedTerms = _combinedEvidenceTerms(productMatchedTerms),
       labelMatchedTerms = _combinedEvidenceTerms(labelMatchedTerms),
       labelIncompletenessReasons = _combinedEvidenceReasons(
         labelIncompletenessReasons,
       ) {
    if (productVerdict == ShoppingVerdict.noListedAllergens &&
        this.productMatchedTerms.isNotEmpty) {
      throw ArgumentError(
        'A product all-clear cannot retain product match evidence',
      );
    }
    if (labelVerdict == ShoppingVerdict.noListedAllergens &&
        (this.labelMatchedTerms.isNotEmpty ||
            this.labelIncompletenessReasons.isNotEmpty)) {
      throw ArgumentError(
        'A label all-clear cannot retain label match or uncertainty evidence',
      );
    }
  }

  /// Creates the history evidence from the two independently screened inputs.
  factory ShoppingScanCombinedEvidence.fromCombination(
    ShoppingGuardVerdictCombination combination,
  ) {
    final product = combination.barcodeProductSource;
    final label = combination.labelSource;
    if (product == null || label == null) {
      throw ArgumentError(
        'A combined review requires both product and label assessments',
      );
    }
    return ShoppingScanCombinedEvidence._(
      productVerdict: product.verdict,
      labelVerdict: label.verdict,
      productMatchedTerms: product.matchedTerms,
      labelMatchedTerms: label.matchedTerms,
      labelIncompletenessReasons: label.incompletenessReasons,
    );
  }

  /// Restores the first-class, bounded source fields used by SQLite guards.
  factory ShoppingScanCombinedEvidence.fromStorageFields({
    required Object? productVerdictValue,
    required Object? labelVerdictValue,
    required Object? productTermsValue,
    required Object? labelTermsValue,
    required Object? labelIncompletenessReasonsValue,
  }) {
    final productVerdict = _shoppingVerdict(productVerdictValue);
    final labelVerdict = _shoppingVerdict(labelVerdictValue);
    final productTerms = _storageCombinedEvidenceTerms(productTermsValue);
    final labelTerms = _storageCombinedEvidenceTerms(labelTermsValue);
    final reasons = _storageCombinedEvidenceReasons(
      labelIncompletenessReasonsValue,
    );
    if (productVerdict == null || labelVerdict == null) {
      throw const FormatException('Ungültige kombinierte Prüfevidenz');
    }
    try {
      return ShoppingScanCombinedEvidence._(
        productVerdict: productVerdict,
        labelVerdict: labelVerdict,
        productMatchedTerms: productTerms,
        labelMatchedTerms: labelTerms,
        labelIncompletenessReasons: reasons,
      );
    } on ArgumentError {
      throw const FormatException('Ungültige kombinierte Prüfevidenz');
    }
  }

  final ShoppingVerdict productVerdict;
  final ShoppingVerdict labelVerdict;
  final List<String> productMatchedTerms;
  final List<String> labelMatchedTerms;
  final List<LabelCompletenessReason> labelIncompletenessReasons;

  /// Persisted combined reviews always fail closed on any source disagreement.
  ShoppingVerdict get persistedVerdict => productVerdict == labelVerdict
      ? productVerdict
      : ShoppingVerdict.unclear;

  bool get hasCrossCheckedAllClear =>
      productVerdict == ShoppingVerdict.noListedAllergens &&
      labelVerdict == ShoppingVerdict.noListedAllergens;

  List<String> get matchedTerms => _matchedTerms([
    ...productMatchedTerms,
    ...labelMatchedTerms,
  ]);

  Map<String, Object?> toStorageFields() => {
    'combined_product_verdict': productVerdict.name,
    'combined_label_verdict': labelVerdict.name,
    'combined_product_terms_json': jsonEncode(productMatchedTerms),
    'combined_label_terms_json': jsonEncode(labelMatchedTerms),
    'combined_label_incompleteness_json': jsonEncode(
      labelIncompletenessReasons
          .map((reason) => reason.name)
          .toList(growable: false),
    ),
  };
}

/// A bounded, local record of one explicitly saved Shopping Guard review.
///
/// This is a historical snapshot. It must be shown as the verdict that was
/// displayed at [scannedAt], not recomputed into a different verdict later.
final class ShoppingScan {
  ShoppingScan({
    required String id,
    required ShoppingVerdict verdict,
    required ShoppingScanBasis basis,
    required DateTime scannedAt,
    String? barcode,
    String? productId,
    String? productName,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
  }) : this._validated(
         id: id,
         verdict: verdict,
         basis: basis,
         scannedAt: scannedAt,
         barcode: barcode,
         productId: productId,
         productName: productName,
         matchedTerms: matchedTerms,
         capturedLabelText: capturedLabelText,
         hasUnsupportedEatingProfile: false,
         labelProvenance: null,
         labelProofFingerprint: null,
         labelProfileFingerprint: null,
         labelMatcherVersion: null,
         allowVerifiedLiveLabelAllClear: false,
         productProvenance: null,
         productReviewFingerprint: null,
         productProfileFingerprint: null,
         productMatcherVersion: null,
         allowVerifiedCurrentProductAllClear: false,
         combinedEvidence: null,
         combinedProvenance: null,
         combinedCaptureBinding: null,
         combinedCaptureAttestationFingerprint: null,
         combinedReviewFingerprint: null,
         allowVerifiedCombinedAllClear: false,
       );

  /// Re-screens exactly the visible label text against [profile] and a live
  /// proof before creating a record that can retain an all-clear.
  ///
  /// A caller cannot supply a verdict or matched terms. The proof is accepted
  /// only while it is fresh and bound to the exact unedited text. A missing,
  /// stale, or mismatching proof simply produces the normal fail-closed yellow
  /// result. Green label records intentionally omit [barcode] until barcode
  /// identity and label text are cross-checked in one review flow.
  factory ShoppingScan.reviewedLiveLabelText({
    required String id,
    required DateTime scannedAt,
    required String capturedLabelText,
    required UserProfile? profile,
    LiveLabelOcrProof? liveOcrProof,
    String? barcode,
  }) {
    final text = validateCapturedLabelText(capturedLabelText);
    final currentProof = _currentProofFor(
      liveOcrProof,
      scannedAt: scannedAt,
    );
    final proof = currentProof?.matchesText(text) == true
        ? currentProof
        : null;
    final assessment = profile == null
        ? LabelSafetyAssessment(
            verdict: ShoppingVerdict.notConfigured,
            matchedProfiles: const {},
            matchedTerms: const {},
          )
        : const FoodSafetyScreening().assessLabelText(
            text,
            profile,
            liveOcrProof: proof,
          );
    final isAllClear = assessment.verdict == ShoppingVerdict.noListedAllergens;
    if (isAllClear && proof == null) {
      throw StateError('A label all-clear requires a current live OCR proof');
    }
    return ShoppingScan._validated(
      id: id,
      verdict: assessment.verdict,
      basis: ShoppingScanBasis.labelText,
      scannedAt: scannedAt,
      barcode: isAllClear ? null : barcode,
      matchedTerms: assessment.matchedTerms,
      capturedLabelText: text,
      hasUnsupportedEatingProfile: assessment.hasUnsupportedEatingProfile,
      labelProvenance: isAllClear
          ? ShoppingScanLabelProvenance.liveOcrProof
          : null,
      labelProofFingerprint: isAllClear
          ? proof!.persistenceFingerprint
          : null,
      labelProfileFingerprint: isAllClear
          ? _profileFingerprint(profile!)
          : null,
      labelMatcherVersion: isAllClear ? liveLabelMatcherVersion : null,
      allowVerifiedLiveLabelAllClear: true,
      productProvenance: null,
      productReviewFingerprint: null,
      productProfileFingerprint: null,
      productMatcherVersion: null,
      allowVerifiedCurrentProductAllClear: false,
      combinedEvidence: null,
      combinedProvenance: null,
      combinedCaptureBinding: null,
      combinedCaptureAttestationFingerprint: null,
      combinedReviewFingerprint: null,
      allowVerifiedCombinedAllClear: false,
    );
  }

  /// Re-screens a currently resolved product against [profile].
  ///
  /// The repository supplies the current catalog record, its opaque local
  /// review authority, and profile inside its write transaction. This factory
  /// deliberately has no caller-supplied verdict or matched terms.
  factory ShoppingScan.reviewedProductData({
    required String id,
    required DateTime scannedAt,
    required Food product,
    required UserProfile? profile,
    required String barcode,
  }) {
    final normalizedBarcode = _barcode(barcode);
    if (normalizedBarcode == null) {
      throw ArgumentError.value(
        barcode,
        'barcode',
        'a reviewed product requires a barcode',
      );
    }
    final productBarcode = _barcode(product.barcode);
    if (productBarcode != normalizedBarcode) {
      throw ArgumentError.value(
        barcode,
        'barcode',
        'must match the reviewed product barcode',
      );
    }
    final assessment = profile == null
        ? const ShoppingAssessment(
            verdict: ShoppingVerdict.notConfigured,
            matchedProfiles: <String>{},
            matchedTags: <String>{},
          )
        : const FoodSafetyScreening().assess(product, profile);
    final isAllClear = assessment.verdict == ShoppingVerdict.noListedAllergens;
    if (isAllClear && profile == null) {
      throw StateError('A product all-clear requires a current profile');
    }
    return ShoppingScan._validated(
      id: id,
      verdict: assessment.verdict,
      basis: ShoppingScanBasis.productData,
      scannedAt: scannedAt,
      barcode: normalizedBarcode,
      productId: product.id,
      productName: product.name,
      matchedTerms: assessment.matchedTags,
      hasUnsupportedEatingProfile: assessment.hasUnsupportedEatingProfile,
      labelProvenance: null,
      labelProofFingerprint: null,
      labelProfileFingerprint: null,
      labelMatcherVersion: null,
      allowVerifiedLiveLabelAllClear: false,
      productProvenance: isAllClear
          ? ShoppingScanProductProvenance.currentCatalogReview
          : null,
      productReviewFingerprint: isAllClear
          ? _productReviewFingerprint(product, normalizedBarcode)
          : null,
      productProfileFingerprint: isAllClear
          ? _profileFingerprint(profile!)
          : null,
      productMatcherVersion: isAllClear ? productReviewMatcherVersion : null,
      allowVerifiedCurrentProductAllClear: true,
      combinedEvidence: null,
      combinedProvenance: null,
      combinedCaptureBinding: null,
      combinedCaptureAttestationFingerprint: null,
      combinedReviewFingerprint: null,
      allowVerifiedCombinedAllClear: false,
    );
  }

  /// Re-screens a current catalog product and the exact live label text in
  /// one repository transaction.
  ///
  /// Both inputs are screened independently before [ShoppingGuardVerdictCombiner]
  /// is consulted. The product can clear only if the repository already
  /// attached its opaque local review authority, and the label can clear only
  /// when its live proof has matching barcode capture context and the person
  /// confirms that it is the same package through the scanner-issued
  /// [samePackageAttestation]. The barcode context is not physical package
  /// identity evidence by itself. Persisted combined history is deliberately stricter than a
  /// one-source result: any source disagreement becomes yellow, including a
  /// red product result paired with a green label result. Green is possible
  /// only after both sources independently return an all-clear.
  factory ShoppingScan.reviewedCrossCheckedProductAndLabel({
    required String id,
    required DateTime scannedAt,
    required Food product,
    required UserProfile? profile,
    required String barcode,
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    ShoppingGuardSamePackageAttestation? samePackageAttestation,
  }) {
    final normalizedBarcode = _requiredCrossCheckedBarcode(
      barcode,
      field: 'barcode',
    );
    final productBarcode = _requiredCrossCheckedBarcode(
      product.barcode,
      field: 'product.barcode',
    );
    if (productBarcode != normalizedBarcode) {
      throw ArgumentError.value(
        barcode,
        'barcode',
        'must match the reviewed product barcode',
      );
    }
    final text = validateCapturedLabelText(capturedLabelText);
    final currentProof = _currentProofFor(liveOcrProof, scannedAt: scannedAt);
    final proof = currentProof != null &&
            currentProof.matchesText(text) &&
            currentProof.matchesCaptureContextBarcode(normalizedBarcode)
        ? currentProof
        : null;
    final captureAttestation = samePackageAttestation;
    final hasSamePackageAttestation =
        proof != null &&
        captureAttestation?.confirms(
              proof: proof,
              barcode: normalizedBarcode,
              labelText: text,
            ) ==
            true;
    final productAssessment = profile == null
        ? const ShoppingAssessment(
            verdict: ShoppingVerdict.notConfigured,
            matchedProfiles: <String>{},
            matchedTags: <String>{},
          )
        : const FoodSafetyScreening().assess(product, profile);
    final screenedLabelAssessment = profile == null
        ? LabelSafetyAssessment(
            verdict: ShoppingVerdict.notConfigured,
            matchedProfiles: const {},
            matchedTerms: const {},
          )
        : const FoodSafetyScreening().assessLabelText(
            text,
            profile,
            liveOcrProof: proof,
          );
    final labelAssessment =
        !hasSamePackageAttestation &&
            screenedLabelAssessment.verdict ==
                ShoppingVerdict.noListedAllergens
        ? _labelAssessmentWithoutSamePackageAttestation(
            screenedLabelAssessment,
          )
        : screenedLabelAssessment;
    final combination = const ShoppingGuardVerdictCombiner().combine(
      barcodeProduct: productAssessment,
      label: labelAssessment,
    );
    final evidence = ShoppingScanCombinedEvidence.fromCombination(combination);
    final verdict = combination.hasVerdictDisagreement
        ? ShoppingVerdict.unclear
        : combination.verdict;
    if (verdict != evidence.persistedVerdict) {
      throw StateError('Combined Shopping Guard evidence is inconsistent');
    }
    final productIsAllClear =
        evidence.productVerdict == ShoppingVerdict.noListedAllergens;
    final labelIsAllClear =
        evidence.labelVerdict == ShoppingVerdict.noListedAllergens;
    if (labelIsAllClear && proof == null) {
      throw StateError('A label all-clear requires a current live OCR proof');
    }
    final combinedCaptureBinding = labelIsAllClear
        ? ShoppingScanCombinedCaptureBinding.userAttestedSamePackage
        : null;
    final combinedCaptureAttestationFingerprint = labelIsAllClear
        ? captureAttestation?.persistenceFingerprint
        : null;
    if (productIsAllClear && profile == null) {
      throw StateError('A product all-clear requires a current profile');
    }
    return ShoppingScan._validated(
      id: id,
      verdict: verdict,
      basis: ShoppingScanBasis.crossCheckedProductAndLabel,
      scannedAt: scannedAt,
      barcode: normalizedBarcode,
      productId: product.id,
      productName: product.name,
      matchedTerms: evidence.matchedTerms,
      capturedLabelText: text,
      hasUnsupportedEatingProfile: combination.hasUnsupportedEatingProfile,
      labelProvenance: labelIsAllClear
          ? ShoppingScanLabelProvenance.liveOcrProof
          : null,
      labelProofFingerprint: labelIsAllClear
          ? proof!.persistenceFingerprint
          : null,
      labelProfileFingerprint: labelIsAllClear
          ? _profileFingerprint(profile!)
          : null,
      labelMatcherVersion: labelIsAllClear ? liveLabelMatcherVersion : null,
      allowVerifiedLiveLabelAllClear: true,
      productProvenance: productIsAllClear
          ? ShoppingScanProductProvenance.currentCatalogReview
          : null,
      productReviewFingerprint: productIsAllClear
          ? _productReviewFingerprint(product, normalizedBarcode)
          : null,
      productProfileFingerprint: productIsAllClear
          ? _profileFingerprint(profile!)
          : null,
      productMatcherVersion:
          productIsAllClear ? productReviewMatcherVersion : null,
      allowVerifiedCurrentProductAllClear: true,
      combinedEvidence: evidence,
      combinedProvenance:
          ShoppingScanCombinedProvenance.transactionallyReScreened,
      combinedCaptureBinding: combinedCaptureBinding,
      combinedCaptureAttestationFingerprint:
          combinedCaptureAttestationFingerprint,
      combinedReviewFingerprint: _combinedReviewFingerprint(
        product: product,
        barcode: normalizedBarcode,
        labelText: text,
        profile: profile,
        liveOcrProof: proof,
        evidence: evidence,
        captureBinding: combinedCaptureBinding,
        captureAttestationFingerprint: combinedCaptureAttestationFingerprint,
      ),
      allowVerifiedCombinedAllClear: true,
    );
  }

  ShoppingScan._validated({
    required String id,
    required this.verdict,
    required this.basis,
    required this.scannedAt,
    String? barcode,
    String? productId,
    String? productName,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
    required this.hasUnsupportedEatingProfile,
    required this.labelProvenance,
    required String? labelProofFingerprint,
    required String? labelProfileFingerprint,
    required this.labelMatcherVersion,
    required bool allowVerifiedLiveLabelAllClear,
    required this.productProvenance,
    required String? productReviewFingerprint,
    required String? productProfileFingerprint,
    required this.productMatcherVersion,
    required bool allowVerifiedCurrentProductAllClear,
    required this.combinedEvidence,
    required this.combinedProvenance,
    required this.combinedCaptureBinding,
    required String? combinedCaptureAttestationFingerprint,
    required String? combinedReviewFingerprint,
    required bool allowVerifiedCombinedAllClear,
  }) : id = _requiredIdentifier(id),
       barcode = _barcode(barcode),
       productId = _optionalText(productId, maximum: 160),
       productName = _optionalText(productName, maximum: 200),
       matchedTerms = _matchedTerms(matchedTerms),
       capturedLabelText = _labelText(capturedLabelText),
       labelProofFingerprint = _sha256FingerprintValue(
         labelProofFingerprint,
         field: 'labelProofFingerprint',
       ),
       labelProfileFingerprint = _sha256FingerprintValue(
         labelProfileFingerprint,
         field: 'labelProfileFingerprint',
       ),
       productReviewFingerprint = _sha256FingerprintValue(
         productReviewFingerprint,
         field: 'productReviewFingerprint',
       ),
       productProfileFingerprint = _sha256FingerprintValue(
         productProfileFingerprint,
         field: 'productProfileFingerprint',
       ),
       combinedReviewFingerprint = _sha256FingerprintValue(
         combinedReviewFingerprint,
         field: 'combinedReviewFingerprint',
       ),
       combinedCaptureAttestationFingerprint = _sha256FingerprintValue(
         combinedCaptureAttestationFingerprint,
         field: 'combinedCaptureAttestationFingerprint',
       ) {
    if (scannedAt.year < 2000 || scannedAt.year > 2100) {
      throw ArgumentError.value(scannedAt, 'scannedAt', 'must be 2000–2100');
    }
    final labelMatcher = labelMatcherVersion;
    final productMatcher = productMatcherVersion;
    final isCombined =
        basis == ShoppingScanBasis.crossCheckedProductAndLabel;
    if (hasUnsupportedEatingProfile &&
        verdict != ShoppingVerdict.unclear &&
        verdict != ShoppingVerdict.conflict) {
      throw ArgumentError(
        'An unsupported eating profile must retain an unresolved verdict',
      );
    }
    if (basis == ShoppingScanBasis.productData &&
        this.capturedLabelText != null) {
      throw ArgumentError.value(
        capturedLabelText,
        'capturedLabelText',
        'may only be stored for an explicit label-text review',
      );
    }
    if ((basis == ShoppingScanBasis.labelText || isCombined) &&
        this.capturedLabelText == null) {
      throw ArgumentError.value(
        capturedLabelText,
        'capturedLabelText',
        'is required for a label-containing review',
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
    if (!isCombined &&
        (combinedEvidence != null ||
            combinedProvenance != null ||
            combinedCaptureBinding != null ||
            this.combinedCaptureAttestationFingerprint != null ||
            combinedReviewFingerprint != null)) {
      throw ArgumentError(
        'Combined review evidence is only valid for a cross-checked review',
      );
    }
    if (isCombined) {
      final evidence = combinedEvidence;
      if (evidence == null ||
          this.barcode == null ||
          this.productId == null ||
          this.productName == null ||
          verdict != evidence.persistedVerdict ||
          !_sameStrings(this.matchedTerms, evidence.matchedTerms)) {
        throw ArgumentError(
          'A cross-checked review requires consistent source evidence',
        );
      }
      if ((combinedProvenance == null) !=
          (combinedReviewFingerprint == null)) {
        throw ArgumentError(
          'Combined review provenance must include its fingerprint together',
        );
      }
      if (combinedProvenance != null &&
          combinedProvenance !=
              ShoppingScanCombinedProvenance.transactionallyReScreened) {
        throw ArgumentError('Unknown combined review provenance');
      }
      final hasCombinedAllClearSource =
          evidence.productVerdict == ShoppingVerdict.noListedAllergens ||
          evidence.labelVerdict == ShoppingVerdict.noListedAllergens;
      if (evidence.labelVerdict == ShoppingVerdict.noListedAllergens) {
        if (combinedCaptureBinding !=
                ShoppingScanCombinedCaptureBinding.userAttestedSamePackage ||
            this.combinedCaptureAttestationFingerprint == null) {
          throw ArgumentError(
            'A combined label all-clear requires same-package attestation',
          );
        }
      } else if (combinedCaptureBinding != null ||
          this.combinedCaptureAttestationFingerprint != null) {
        throw ArgumentError(
          'Capture binding is only valid for a combined label all-clear',
        );
      }
      if (hasCombinedAllClearSource &&
          (combinedProvenance !=
                  ShoppingScanCombinedProvenance.transactionallyReScreened ||
              combinedReviewFingerprint == null)) {
        throw ArgumentError(
          'A combined source all-clear requires a transactionally re-screened review',
        );
      }
      if (verdict == ShoppingVerdict.noListedAllergens &&
          (!allowVerifiedCombinedAllClear ||
              !evidence.hasCrossCheckedAllClear ||
              combinedProvenance !=
                  ShoppingScanCombinedProvenance.transactionallyReScreened ||
              combinedCaptureBinding !=
                  ShoppingScanCombinedCaptureBinding.userAttestedSamePackage ||
              this.combinedCaptureAttestationFingerprint == null ||
              combinedReviewFingerprint == null ||
              this.matchedTerms.isNotEmpty)) {
        throw ArgumentError(
          'A combined all-clear requires a transactionally re-screened review',
        );
      }
    }
    if (basis == ShoppingScanBasis.labelText &&
        verdict == ShoppingVerdict.noListedAllergens &&
        this.matchedTerms.isNotEmpty) {
      throw ArgumentError.value(
        matchedTerms,
        'matchedTerms',
        'an all-clear cannot contain profile-relevant matches',
      );
    }
    final hasLabelAllClearSource =
        (basis == ShoppingScanBasis.labelText &&
            verdict == ShoppingVerdict.noListedAllergens) ||
        (isCombined &&
            combinedEvidence!.labelVerdict ==
                ShoppingVerdict.noListedAllergens);
    if (hasLabelAllClearSource) {
      if (!allowVerifiedLiveLabelAllClear ||
          labelProvenance != ShoppingScanLabelProvenance.liveOcrProof ||
          this.labelProofFingerprint == null ||
          this.labelProfileFingerprint == null ||
          labelMatcher == null ||
          labelMatcher < 1 ||
          labelMatcher > 999) {
        throw ArgumentError(
          'A label-text all-clear requires verified live OCR provenance',
        );
      }
    } else if (labelProvenance != null ||
        this.labelProofFingerprint != null ||
        this.labelProfileFingerprint != null ||
        labelMatcherVersion != null) {
      throw ArgumentError(
        'Live OCR provenance is only valid for a label-text all-clear',
      );
    }
    final hasProductAllClearSource =
        (basis == ShoppingScanBasis.productData &&
            verdict == ShoppingVerdict.noListedAllergens) ||
        (isCombined &&
            combinedEvidence!.productVerdict ==
                ShoppingVerdict.noListedAllergens);
    if (hasProductAllClearSource) {
      if (!allowVerifiedCurrentProductAllClear ||
          productProvenance !=
              ShoppingScanProductProvenance.currentCatalogReview ||
          this.productReviewFingerprint == null ||
          this.productProfileFingerprint == null ||
          productMatcher == null ||
          productMatcher < 1 ||
          productMatcher > 999 ||
          this.barcode == null ||
          this.productId == null ||
          this.productName == null ||
          (basis == ShoppingScanBasis.productData &&
              this.matchedTerms.isNotEmpty)) {
        throw ArgumentError(
          'A product all-clear requires a current catalog review',
        );
      }
    } else if (productProvenance != null ||
        this.productReviewFingerprint != null ||
        this.productProfileFingerprint != null ||
        productMatcherVersion != null) {
      throw ArgumentError(
        'Product review provenance is only valid for a product-data all-clear',
      );
    }
  }

  static const maximumHistoryEntries = 200;
  static const maximumMatchedTerms = 20;
  static const maximumCombinedTermsPerSource = 10;
  static const maximumCombinedEvidenceTermsCharacters = 2048;
  static const maximumLabelCharacters = 4000;
  static const maximumLiveProofAge = Duration(minutes: 10);

  /// Bump whenever the deterministic label matcher changes its decision
  /// semantics. This lets history make clear which local rule generation was
  /// used without storing a profile or ingredient list twice.
  static const liveLabelMatcherVersion = FoodSafetyVocabulary.currentVersion;

  /// Bump whenever structured product-data matching semantics change.
  static const productReviewMatcherVersion =
      FoodSafetyScreening.productDataMatcherVersion;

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

  /// Whether the eating profile selected at review time was outside the
  /// local Shopping Guard vocabulary. This snapshot stores no profile text;
  /// it only preserves why an otherwise yellow historical result was
  /// unresolved after the profile later changes.
  final bool hasUnsupportedEatingProfile;
  final ShoppingScanLabelProvenance? labelProvenance;

  /// Opaque, live-session-bound audit value. It is never sufficient to create
  /// a new green record: backups and raw model/repository saves are downgraded
  /// before they can use it.
  final String? labelProofFingerprint;

  /// Non-identifying SHA-256 fingerprint of the profile inputs that affected
  /// the original label verdict. It is historical context, not a key and is
  /// never used to recompute an already saved verdict.
  final String? labelProfileFingerprint;

  final int? labelMatcherVersion;

  final ShoppingScanProductProvenance? productProvenance;

  /// SHA-256 fingerprint of the current product facts used by the review.
  /// It is historical audit context only; backup import requires a fresh
  /// review rather than treating this value as portable authority.
  final String? productReviewFingerprint;

  /// Non-identifying fingerprint of the profile inputs used by the review.
  final String? productProfileFingerprint;

  final int? productMatcherVersion;

  /// Source-specific evidence for [ShoppingScanBasis.crossCheckedProductAndLabel].
  final ShoppingScanCombinedEvidence? combinedEvidence;

  final ShoppingScanCombinedProvenance? combinedProvenance;

  /// Stored only when a combined label source is green. It records that the
  /// barcode-bound live capture was explicitly confirmed by the person as the
  /// same package; it does not independently verify package identity.
  final ShoppingScanCombinedCaptureBinding? combinedCaptureBinding;

  /// SHA-256 audit fingerprint of the proof-, barcode-, and text-bound
  /// confirmation capability. It is only retained with a green combined label
  /// source and cannot be used to recreate that live capability.
  final String? combinedCaptureAttestationFingerprint;

  /// SHA-256 audit fingerprint binding the exact label, current product facts,
  /// current profile context, capture-binding attestation, source evidence,
  /// and matcher versions.
  final String? combinedReviewFingerprint;

  bool get hasVerifiedLiveLabelProvenance =>
      ((basis == ShoppingScanBasis.labelText &&
              verdict == ShoppingVerdict.noListedAllergens) ||
          (basis == ShoppingScanBasis.crossCheckedProductAndLabel &&
              combinedEvidence?.labelVerdict ==
                  ShoppingVerdict.noListedAllergens)) &&
      labelProvenance == ShoppingScanLabelProvenance.liveOcrProof &&
      labelProofFingerprint != null &&
      labelProfileFingerprint != null &&
      labelMatcherVersion != null &&
      (basis != ShoppingScanBasis.crossCheckedProductAndLabel ||
          combinedCaptureBinding ==
              ShoppingScanCombinedCaptureBinding.userAttestedSamePackage &&
          combinedCaptureAttestationFingerprint != null);

  bool get hasVerifiedCurrentProductProvenance =>
      ((basis == ShoppingScanBasis.productData &&
              verdict == ShoppingVerdict.noListedAllergens) ||
          (basis == ShoppingScanBasis.crossCheckedProductAndLabel &&
              combinedEvidence?.productVerdict ==
                  ShoppingVerdict.noListedAllergens)) &&
      productProvenance == ShoppingScanProductProvenance.currentCatalogReview &&
      productReviewFingerprint != null &&
      productProfileFingerprint != null &&
      productMatcherVersion != null;

  bool get hasVerifiedCrossCheckedProvenance =>
      basis == ShoppingScanBasis.crossCheckedProductAndLabel &&
      verdict == ShoppingVerdict.noListedAllergens &&
      combinedEvidence?.hasCrossCheckedAllClear == true &&
      combinedProvenance ==
          ShoppingScanCombinedProvenance.transactionallyReScreened &&
      combinedCaptureBinding ==
          ShoppingScanCombinedCaptureBinding.userAttestedSamePackage &&
      combinedCaptureAttestationFingerprint != null &&
      combinedReviewFingerprint != null &&
      hasVerifiedLiveLabelProvenance &&
      hasVerifiedCurrentProductProvenance;

  Map<String, Object?> toStorageMap() => {
    'id': id,
    'barcode': barcode,
    'product_id': productId,
    'product_name': productName,
    'verdict': verdict.name,
    'basis': basis.name,
    'matched_terms_json': jsonEncode(matchedTerms),
    'label_text': capturedLabelText,
    'unsupported_eating_profile': hasUnsupportedEatingProfile ? 1 : 0,
    'label_provenance': labelProvenance?.name,
    'label_proof_fingerprint': labelProofFingerprint,
    'label_profile_fingerprint': labelProfileFingerprint,
    'label_matcher_version': labelMatcherVersion,
    'product_provenance': productProvenance?.name,
    'product_review_fingerprint': productReviewFingerprint,
    'product_profile_fingerprint': productProfileFingerprint,
    'product_matcher_version': productMatcherVersion,
    if (combinedEvidence != null) ...combinedEvidence!.toStorageFields(),
    'combined_provenance': combinedProvenance?.name,
    'combined_capture_binding': combinedCaptureBinding?.name,
    'combined_capture_attestation_fingerprint':
        combinedCaptureAttestationFingerprint,
    'combined_review_fingerprint': combinedReviewFingerprint,
    'scanned_at': scannedAt.toUtc().toIso8601String(),
  };

  /// Parses the database/backup representation without trusting its contents.
  factory ShoppingScan.fromStorageMap(Map<String, Object?> map) {
    try {
      final id = map['id'];
      final verdict = _shoppingVerdict(map['verdict']);
      final basis = _shoppingScanBasis(map['basis']);
      final scannedAt = _timestamp(map['scanned_at']);
      final hasUnsupportedEatingProfile = _storageUnsupportedEatingProfile(
        map,
      );
      final rawProvenance = map['label_provenance'];
      final provenance = _shoppingScanLabelProvenance(rawProvenance);
      final rawProductProvenance = map['product_provenance'];
      final productProvenance = _shoppingScanProductProvenance(
        rawProductProvenance,
      );
      final rawCombinedProvenance = map['combined_provenance'];
      final combinedProvenance = _shoppingScanCombinedProvenance(
        rawCombinedProvenance,
      );
      final rawCombinedCaptureBinding = map['combined_capture_binding'];
      final combinedCaptureBinding = _shoppingScanCombinedCaptureBinding(
        rawCombinedCaptureBinding,
      );
      final combinedEvidenceValues = [
        map['combined_product_verdict'],
        map['combined_label_verdict'],
        map['combined_product_terms_json'],
        map['combined_label_terms_json'],
        map['combined_label_incompleteness_json'],
      ];
      final hasCombinedEvidence = combinedEvidenceValues.any(
        (value) => value != null,
      );
      final combinedEvidence = hasCombinedEvidence
          ? ShoppingScanCombinedEvidence.fromStorageFields(
              productVerdictValue: map['combined_product_verdict'],
              labelVerdictValue: map['combined_label_verdict'],
              productTermsValue: map['combined_product_terms_json'],
              labelTermsValue: map['combined_label_terms_json'],
              labelIncompletenessReasonsValue:
                  map['combined_label_incompleteness_json'],
            )
          : null;
      if (id is! String ||
          verdict == null ||
          basis == null ||
          scannedAt == null ||
          (rawProvenance != null && provenance == null) ||
          (rawProductProvenance != null && productProvenance == null) ||
          (rawCombinedProvenance != null && combinedProvenance == null) ||
          (rawCombinedCaptureBinding != null &&
              combinedCaptureBinding == null)) {
        throw const FormatException(
          'Ungültiger Shopping-Guard-Verlaufseintrag',
        );
      }
      return ShoppingScan._validated(
        id: id,
        verdict: verdict,
        basis: basis,
        scannedAt: scannedAt,
        barcode: map['barcode'] as String?,
        productId: map['product_id'] as String?,
        productName: map['product_name'] as String?,
        matchedTerms: _storageMatchedTerms(map['matched_terms_json']),
        capturedLabelText: map['label_text'] as String?,
        hasUnsupportedEatingProfile: hasUnsupportedEatingProfile,
        labelProvenance: provenance,
        labelProofFingerprint: map['label_proof_fingerprint'] as String?,
        labelProfileFingerprint: map['label_profile_fingerprint'] as String?,
        labelMatcherVersion: map['label_matcher_version'] as int?,
        allowVerifiedLiveLabelAllClear: true,
        productProvenance: productProvenance,
        productReviewFingerprint:
            map['product_review_fingerprint'] as String?,
        productProfileFingerprint:
            map['product_profile_fingerprint'] as String?,
        productMatcherVersion: map['product_matcher_version'] as int?,
        allowVerifiedCurrentProductAllClear: true,
        combinedEvidence: combinedEvidence,
        combinedProvenance: combinedProvenance,
        combinedCaptureBinding: combinedCaptureBinding,
        combinedCaptureAttestationFingerprint:
            map['combined_capture_attestation_fingerprint'] as String?,
        combinedReviewFingerprint:
            map['combined_review_fingerprint'] as String?,
        allowVerifiedCombinedAllClear: true,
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

LiveLabelOcrProof? _currentProofFor(
  LiveLabelOcrProof? proof, {
  required DateTime scannedAt,
}) {
  if (proof == null) return null;
  final capturedAt = proof.capturedAt.toUtc();
  final reviewTime = scannedAt.toUtc();
  if (capturedAt.isAfter(reviewTime) ||
      reviewTime.difference(capturedAt) > ShoppingScan.maximumLiveProofAge) {
    return null;
  }
  return proof;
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

/// Pre-v25 rows did not preserve this explanatory snapshot. Their original
/// yellow result remains usable, but history must not invent a reason for it.
bool _storageUnsupportedEatingProfile(Map<String, Object?> map) {
  const field = 'unsupported_eating_profile';
  if (!map.containsKey(field)) return false;
  final value = map[field];
  if (value is int && (value == 0 || value == 1)) return value == 1;
  throw const FormatException(
    'Ungültiges Ernährungsprofil im Shopping-Guard-Verlauf',
  );
}

List<String> _combinedEvidenceTerms(Iterable<String> values) {
  final terms = <String>{};
  for (final value in values) {
    final normalized = value.trim();
    if (normalized.isEmpty ||
        normalized.length > 100 ||
        _hasControl(normalized)) {
      throw ArgumentError.value(
        value,
        'combinedEvidenceTerms',
        'must be bounded terms',
      );
    }
    terms.add(normalized);
  }
  final ordered = terms.toList()..sort();
  return List.unmodifiable(
    ordered.take(ShoppingScan.maximumCombinedTermsPerSource).toList(),
  );
}

List<String> _storageCombinedEvidenceTerms(Object? value) {
  if (value is! String ||
      value.length > ShoppingScan.maximumCombinedEvidenceTermsCharacters) {
    throw const FormatException('Ungültige kombinierte Prüfevidenz');
  }
  final decoded = jsonDecode(value);
  if (decoded is! List || decoded.any((item) => item is! String)) {
    throw const FormatException('Ungültige kombinierte Prüfevidenz');
  }
  try {
    final stored = decoded.cast<String>();
    final normalized = _combinedEvidenceTerms(stored);
    if (!_sameStrings(stored, normalized)) {
      throw const FormatException('Ungültige kombinierte Prüfevidenz');
    }
    return normalized;
  } on ArgumentError {
    throw const FormatException('Ungültige kombinierte Prüfevidenz');
  }
}

List<LabelCompletenessReason> _combinedEvidenceReasons(
  Iterable<LabelCompletenessReason> values,
) {
  final reasons = values.toSet().toList()
    ..sort((left, right) => left.index.compareTo(right.index));
  if (reasons.length > LabelCompletenessReason.values.length) {
    throw ArgumentError.value(
      values,
      'labelIncompletenessReasons',
      'contains too many reasons',
    );
  }
  return List.unmodifiable(reasons);
}

List<LabelCompletenessReason> _storageCombinedEvidenceReasons(Object? value) {
  if (value is! String || value.length > 1024) {
    throw const FormatException('Ungültige kombinierte Prüfevidenz');
  }
  final decoded = jsonDecode(value);
  if (decoded is! List || decoded.any((item) => item is! String)) {
    throw const FormatException('Ungültige kombinierte Prüfevidenz');
  }
  final stored = decoded.cast<String>();
  final reasons = <LabelCompletenessReason>[];
  for (final name in stored) {
    LabelCompletenessReason? reason;
    for (final candidate in LabelCompletenessReason.values) {
      if (candidate.name == name) {
        reason = candidate;
        break;
      }
    }
    if (reason == null) {
      throw const FormatException('Ungültige kombinierte Prüfevidenz');
    }
    reasons.add(reason);
  }
  final normalized = _combinedEvidenceReasons(reasons);
  if (!_sameStrings(
    stored,
    normalized.map((reason) => reason.name).toList(growable: false),
  )) {
    throw const FormatException('Ungültige kombinierte Prüfevidenz');
  }
  return normalized;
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

ShoppingScanLabelProvenance? _shoppingScanLabelProvenance(Object? value) {
  if (value is! String) return null;
  for (final candidate in ShoppingScanLabelProvenance.values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

ShoppingScanProductProvenance? _shoppingScanProductProvenance(Object? value) {
  if (value is! String) return null;
  for (final candidate in ShoppingScanProductProvenance.values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

ShoppingScanCombinedProvenance? _shoppingScanCombinedProvenance(
  Object? value,
) {
  if (value is! String) return null;
  for (final candidate in ShoppingScanCombinedProvenance.values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

ShoppingScanCombinedCaptureBinding? _shoppingScanCombinedCaptureBinding(
  Object? value,
) {
  if (value is! String) return null;
  for (final candidate in ShoppingScanCombinedCaptureBinding.values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

String? _sha256FingerprintValue(String? value, {required String field}) {
  if (value == null) return null;
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(value)) {
    throw ArgumentError.value(
      value,
      field,
      'must be a SHA-256 hex fingerprint',
    );
  }
  return value;
}

String _profileFingerprint(UserProfile profile) => _sha256Fingerprint({
  'diet': profile.diet,
  'allergies': profile.allergies.toList()..sort(),
  'safetyFlags': profile.safetyFlags.toList()..sort(),
});

String _productReviewFingerprint(Food product, String barcode) =>
    _sha256Fingerprint({
      'id': product.id,
      'barcode': barcode,
      'source': product.source,
      'allergenTags': product.allergenTags.toList()..sort(),
      'traceTags': product.traceTags.toList()..sort(),
      'allergenDataAvailable': product.allergenDataAvailable,
      'allergenDataVersion': product.allergenDataVersion,
      'allergenDataExplicitlyReviewed': product.allergenDataExplicitlyReviewed,
      'allergenDataSourceArraysComplete':
          product.allergenDataSourceArraysComplete,
      'reviewedProductGtin': product.reviewedProductGtin,
    });

String _combinedReviewFingerprint({
  required Food product,
  required String barcode,
  required String labelText,
  required UserProfile? profile,
  required LiveLabelOcrProof? liveOcrProof,
  required ShoppingScanCombinedEvidence evidence,
  required ShoppingScanCombinedCaptureBinding? captureBinding,
  required String? captureAttestationFingerprint,
}) => _sha256Fingerprint({
  'productReviewFingerprint': _productReviewFingerprint(product, barcode),
  'profileFingerprint': profile == null ? null : _profileFingerprint(profile),
  'labelTextFingerprint': _sha256Fingerprint({'labelText': labelText}),
  'liveLabelProofFingerprint': liveOcrProof?.persistenceFingerprint,
  'captureBinding': captureBinding?.name,
  'captureAttestationFingerprint': captureAttestationFingerprint,
  'labelMatcherVersion': ShoppingScan.liveLabelMatcherVersion,
  'productMatcherVersion': ShoppingScan.productReviewMatcherVersion,
  ...evidence.toStorageFields(),
});

String _requiredCrossCheckedBarcode(String? value, {required String field}) {
  try {
    final normalized = CatalogText.requireBarcode(value);
    if (normalized != null) return normalized;
  } on ArgumentError {
    // Normalize both proof context and cross-check identity through the
    // catalog barcode contract. Do not turn malformed capture context into an
    // unbound label proof.
  }
  throw ArgumentError.value(value, field, 'must be a valid package barcode');
}

LabelSafetyAssessment _labelAssessmentWithoutSamePackageAttestation(
  LabelSafetyAssessment assessment,
) => LabelSafetyAssessment(
  verdict: ShoppingVerdict.unclear,
  matchedProfiles: assessment.matchedProfiles,
  matchedTerms: assessment.matchedTerms,
  hasUnsupportedEatingProfile: assessment.hasUnsupportedEatingProfile,
  incompletenessReasons: {
    ...assessment.incompletenessReasons,
    LabelCompletenessReason.samePackageNotConfirmed,
  },
);

String _sha256Fingerprint(Map<String, Object?> payload) => const DartSha256()
    .hashSync(
      utf8.encode(jsonEncode(payload)),
    )
    .bytes
    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
    .join();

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

bool _sameStrings(List<String> first, List<String> second) {
  if (first.length != second.length) return false;
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) return false;
  }
  return true;
}
