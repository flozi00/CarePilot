import 'food_safety_screening.dart';
import 'label_completeness.dart';

/// The independent sources that can contribute to one Shopping Guard result.
///
/// The order is stable so a future interface can explain product data before
/// the optional label review.
enum ShoppingGuardVerdictBasis { barcodeProduct, label }

/// An immutable snapshot of one Shopping Guard source.
///
/// Terms and profiles remain source-specific so a future explanation never
/// loses whether information came from barcode product data or label text.
final class ShoppingGuardVerdictSource {
  ShoppingGuardVerdictSource._({
    required this.basis,
    required this.verdict,
    required Iterable<String> matchedProfiles,
    required Iterable<String> matchedTerms,
    Iterable<LabelCompletenessReason> incompletenessReasons = const [],
    this.hasUnsupportedEatingProfile = false,
  }) : matchedProfiles = _orderedTextSet(matchedProfiles),
       matchedTerms = _orderedTextSet(matchedTerms),
       incompletenessReasons = _orderedReasonSet(incompletenessReasons);

  final ShoppingGuardVerdictBasis basis;
  final ShoppingVerdict verdict;
  final Set<String> matchedProfiles;
  final Set<String> matchedTerms;

  /// The selected eating profile cannot be screened by this source. The
  /// source verdict remains conservative; this flag keeps the UI explanation
  /// intact when product and label assessments are combined.
  final bool hasUnsupportedEatingProfile;

  /// Present only for a label source that could not support an all-clear.
  final Set<LabelCompletenessReason> incompletenessReasons;
}

/// The conservative result of optional barcode-product and label checks.
///
/// This class retains immutable source snapshots for a future interface. It
/// does not create evidence: when both sources are supplied, a no-listed-
/// allergens result is retained only if both source assessments already
/// passed their own evidence checks and agree on that result. Any two-source
/// disagreement is unclear; a lone source is retained unchanged.
final class ShoppingGuardVerdictCombination {
  ShoppingGuardVerdictCombination._({
    required this.verdict,
    required this.barcodeProductSource,
    required this.labelSource,
  }) : sources = List.unmodifiable([
         if (barcodeProductSource != null) barcodeProductSource,
         if (labelSource != null) labelSource,
       ]),
       matchedProfiles = _orderedTextSet([
         if (barcodeProductSource != null)
           ...barcodeProductSource.matchedProfiles,
         if (labelSource != null) ...labelSource.matchedProfiles,
       ]),
       matchedTerms = _orderedTextSet([
         if (barcodeProductSource != null)
           ...barcodeProductSource.matchedTerms,
         if (labelSource != null) ...labelSource.matchedTerms,
       ]),
       labelIncompletenessReasons = _orderedReasonSet(
         labelSource?.incompletenessReasons ??
             const <LabelCompletenessReason>[],
       );

  final ShoppingVerdict verdict;

  final ShoppingGuardVerdictSource? barcodeProductSource;
  final ShoppingGuardVerdictSource? labelSource;

  /// Source snapshots in stable basis order.
  final List<ShoppingGuardVerdictSource> sources;

  /// Deduplicated source profiles. Use [sources] when their basis matters.
  final Set<String> matchedProfiles;

  /// Deduplicated source terms. Use [sources] when their basis matters.
  final Set<String> matchedTerms;

  /// Label uncertainty retained for a future yellow-result explanation.
  final Set<LabelCompletenessReason> labelIncompletenessReasons;

  bool get hasBothBases =>
      barcodeProductSource != null && labelSource != null;

  bool get hasVerdictDisagreement =>
      hasBothBases &&
      barcodeProductSource!.verdict != labelSource!.verdict;

  bool get hasUnsupportedEatingProfile => sources.any(
    (source) => source.hasUnsupportedEatingProfile,
  );

  /// A barcode/label red-versus-green disagreement retained as yellow.
  bool get hasContradictoryEvidence {
    if (!hasBothBases) return false;
    final barcodeVerdict = barcodeProductSource!.verdict;
    final labelVerdict = labelSource!.verdict;
    return (barcodeVerdict == ShoppingVerdict.conflict &&
            labelVerdict == ShoppingVerdict.noListedAllergens) ||
        (barcodeVerdict == ShoppingVerdict.noListedAllergens &&
            labelVerdict == ShoppingVerdict.conflict);
  }

  /// True only for a two-source all-clear.
  bool get hasCrossCheckedAllClear =>
      hasBothBases && verdict == ShoppingVerdict.noListedAllergens;
}

/// Combines independently produced Shopping Guard assessments.
///
/// A single source is returned unchanged. When both sources are present, a
/// result is retained only when the sources agree. Every disagreement is
/// unclear, so a conflict paired with unresolved, unconfigured, or green data
/// cannot be presented as definitive. Source terms remain available for a
/// later explanation.
class ShoppingGuardVerdictCombiner {
  const ShoppingGuardVerdictCombiner();

  ShoppingGuardVerdictCombination combine({
    ShoppingAssessment? barcodeProduct,
    LabelSafetyAssessment? label,
  }) {
    final barcodeSource = barcodeProduct == null
        ? null
        : ShoppingGuardVerdictSource._(
            basis: ShoppingGuardVerdictBasis.barcodeProduct,
            verdict: barcodeProduct.verdict,
            matchedProfiles: barcodeProduct.matchedProfiles,
            matchedTerms: barcodeProduct.matchedTags,
            hasUnsupportedEatingProfile:
                barcodeProduct.hasUnsupportedEatingProfile,
          );
    final labelSource = label == null
        ? null
        : ShoppingGuardVerdictSource._(
            basis: ShoppingGuardVerdictBasis.label,
            verdict: label.verdict,
            matchedProfiles: label.matchedProfiles,
            matchedTerms: label.matchedTerms,
            incompletenessReasons: label.incompletenessReasons,
            hasUnsupportedEatingProfile: label.hasUnsupportedEatingProfile,
          );
    final combinedVerdict = _combineVerdicts(
      barcodeSource?.verdict,
      labelSource?.verdict,
    );
    final hasUnsupportedEatingProfile =
        barcodeSource?.hasUnsupportedEatingProfile == true ||
        labelSource?.hasUnsupportedEatingProfile == true;
    return ShoppingGuardVerdictCombination._(
      // Preserve a concrete allergen conflict, but never let an unsupported
      // eating profile turn into an all-clear or an unconfigured result when
      // sources are combined.
      verdict: hasUnsupportedEatingProfile &&
              combinedVerdict != ShoppingVerdict.conflict
          ? ShoppingVerdict.unclear
          : combinedVerdict,
      barcodeProductSource: barcodeSource,
      labelSource: labelSource,
    );
  }

  ShoppingVerdict _combineVerdicts(
    ShoppingVerdict? barcodeVerdict,
    ShoppingVerdict? labelVerdict,
  ) {
    if (barcodeVerdict == null && labelVerdict == null) {
      return ShoppingVerdict.unclear;
    }
    if (barcodeVerdict == null) return labelVerdict!;
    if (labelVerdict == null) return barcodeVerdict;
    if (barcodeVerdict == labelVerdict) return barcodeVerdict;
    return ShoppingVerdict.unclear;
  }
}

Set<String> _orderedTextSet(Iterable<String> values) {
  final ordered = values.toSet().toList()..sort();
  return Set.unmodifiable(ordered);
}

Set<LabelCompletenessReason> _orderedReasonSet(
  Iterable<LabelCompletenessReason> values,
) {
  final ordered = values.toSet().toList()
    ..sort((first, second) => first.index.compareTo(second.index));
  return Set.unmodifiable(ordered);
}
