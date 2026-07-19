part of '../data/open_food_facts_text_search.dart';

/// Builds the only path from a remote barcode result into the local catalog.
///
/// The candidate stays in memory until [ManualFoodDialog] has shown its
/// provenance, current-package confirmation, and source-metadata review.
/// Cancelling this dialog discards the candidate without creating a [Food].
ManualFoodDialog reviewedOpenFoodFactsBarcodeDialog(
  BuildContext context,
  OpenFoodFactsBarcodeCandidate candidate,
) {
  final l10n = AppLocalizations.of(context)!;
  return ManualFoodDialog.reviewedOpenFoodFacts(
    initialBarcode: candidate.barcode,
    initialDraft: candidate.toNutritionLabelDraft(),
    source: l10n.openFoodFactsTextSearchSource,
    confidence: DataConfidence.community,
    disclosure: [
      l10n.openFoodFactsTextSearchRegionDisclosure,
      l10n.openFoodFactsTextSearchUncertaintyNote,
      l10n.openFoodFactsTextSearchReviewMissingNutrients,
    ].join('\n\n'),
    productMetadata: candidate.productMetadata,
    onConfirmedOpenFoodFactsSave: _reviewedFoodSaveAction(
      candidate._reviewCandidateReceipt,
    ),
  );
}

/// Builds a conservative manual-entry form from a free-text search result.
///
/// Text search has no source-bound receipt, even after a person compares the
/// visible values with a package. It may prefill editable nutrition fields,
/// but saving it always follows the generic/manual path and cannot retain
/// Open Food Facts allergen or package authority.
ManualFoodDialog reviewedOpenFoodFactsTextSearchDialog({
  required OpenFoodFactsTextSearchCandidate candidate,
  required NutritionLabelDraft initialDraft,
  required String disclosure,
}) => ManualFoodDialog.reviewedOpenFoodFacts(
  initialBarcode: candidate.productCode,
  initialDraft: initialDraft,
  source: candidate.source,
  confidence: DataConfidence.community,
  disclosure: disclosure,
  productMetadata: candidate.productMetadata,
  onConfirmedOpenFoodFactsSave: null,
);

ReviewedOpenFoodFactsSaveAction? _reviewedFoodSaveAction(
  _OpenFoodFactsReviewCandidateReceipt? candidateReceipt,
) {
  if (candidateReceipt == null) return null;
  OpenFoodFactsReviewReceipt? pendingReceipt;
  return (food, controller) async {
    final receipt = pendingReceipt ?? candidateReceipt._confirmFor(food);
    if (receipt == null) {
      throw ArgumentError.value(
        food,
        'food',
        'does not match the reviewed Open Food Facts candidate',
      );
    }
    try {
      final saved = await controller.saveReviewedOpenFoodFactsFood(
        food,
        receipt,
      );
      pendingReceipt = null;
      return saved;
    } on Object {
      // The repository releases a failed storage reservation. Retain this
      // exact confirmed receipt so a transient write failure can be retried
      // without making the person redo the visible package review.
      pendingReceipt = receipt;
      rethrow;
    }
  };
}
