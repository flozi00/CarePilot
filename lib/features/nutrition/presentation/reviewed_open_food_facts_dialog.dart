import 'package:flutter/material.dart';

import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';
import '../data/open_food_facts_catalog.dart';
import 'manual_food_dialog.dart';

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
  );
}
