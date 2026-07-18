/// Source markers for the bundled development food catalog.
///
/// A retired marker preserves the underlying food row for existing meal
/// references and snapshots without exposing it as a current catalog choice.
/// It is intentionally exact so custom and third-party records remain active.
abstract final class FoodCatalogSources {
  static const starter = 'CarePilot development starter catalog';
  static const retiredStarter = '$starter (retired)';

  static bool isRetiredStarter(String source) => source == retiredStarter;

  /// The original schema makes food barcodes globally unique. Only a
  /// retired bundled row may surrender that routing value to a current food;
  /// user-created and third-party records never do.
  static bool canReleaseBarcodeForCurrentReplacement(String source) =>
      isRetiredStarter(source);

  /// A future starter manifest can recover a barcode held by a retired starter
  /// row, but never displaces a current custom or third-party owner.
  static bool shouldOmitReintroducedStarterBarcode({
    required String starterFoodId,
    required String? existingBarcodeOwnerId,
    required String? existingBarcodeOwnerSource,
  }) =>
      existingBarcodeOwnerId != null &&
      existingBarcodeOwnerId != starterFoodId &&
      !isRetiredStarter(existingBarcodeOwnerSource ?? '');

  static String? barcodeForReintroducedStarter({
    required String starterFoodId,
    required String? requestedBarcode,
    required String? existingBarcodeOwnerId,
    required String? existingBarcodeOwnerSource,
  }) =>
      shouldOmitReintroducedStarterBarcode(
        starterFoodId: starterFoodId,
        existingBarcodeOwnerId: existingBarcodeOwnerId,
        existingBarcodeOwnerSource: existingBarcodeOwnerSource,
      )
      ? null
      : requestedBarcode;
}
