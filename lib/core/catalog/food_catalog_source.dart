/// Source markers for the bundled generic food catalog.
///
/// A retired marker preserves the underlying food row for existing meal
/// references and snapshots without exposing it as a current catalog choice.
/// It is intentionally exact so custom and third-party records remain active.
abstract final class FoodCatalogSources {
  /// The six-row development fixture shipped before the USDA bundle.
  static const legacyStarter = 'CarePilot development starter catalog';

  /// The locally bundled survey-food catalog derived from USDA FNDDS 2021–2023.
  static const starter = 'CarePilot USDA FNDDS generic catalog';

  /// Kept readable for backups created by an intermediate FNDDS migration.
  /// New FNDDS migrations use [retiredStarter] so legacy fixture rows remain
  /// hidden without conflating them with another bundled source.
  static const legacyRetiredStarter = '$legacyStarter (retired)';
  static const retiredStarter = '$starter (retired)';

  /// Reserved stable source marker for the future offline BLS 4.0 catalog.
  /// The release and content revision belong in that catalog's manifest, not
  /// in this marker: backups need one durable value to recognize retired rows.
  static const bls4 =
      'Max Rubner-Institut — Bundeslebensmittelschlüssel (BLS) 4.0';
  static const retiredBls4 = '$bls4 (retired)';

  static const currentBundledFoodSources = <String>[
    starter,
    legacyStarter,
    bls4,
  ];
  static const retiredBundledFoodSources = <String>[
    retiredStarter,
    legacyRetiredStarter,
    retiredBls4,
  ];

  static bool isCurrentStarter(String source) =>
      source == starter || source == legacyStarter;

  static bool isRetiredStarter(String source) =>
      source == retiredStarter || source == legacyRetiredStarter;

  static bool isManagedStarter(String source) =>
      isCurrentStarter(source) || isRetiredStarter(source);

  /// True for any current offline generic-food catalog, regardless of source.
  /// Keep source-specific reconciliation separate so one catalog cannot update
  /// another catalog's rows merely because both are bundled.
  static bool isCurrentBundledFood(String source) =>
      currentBundledFoodSources.contains(source);

  /// Retired bundled rows remain addressable for historical snapshots but are
  /// never valid choices for new food entry, planning, or search.
  static bool isRetiredBundledFood(String source) =>
      retiredBundledFoodSources.contains(source);

  static bool isManagedBundledFood(String source) =>
      isCurrentBundledFood(source) || isRetiredBundledFood(source);

  /// Keeps durable pre-rebrand storage markers compatible while ensuring they
  /// are never exposed as current product branding.
  static String publicLabel(String source) => switch (source) {
    legacyStarter => 'Capi development starter catalog',
    starter => 'Capi USDA FNDDS generic catalog',
    legacyRetiredStarter => 'Capi development starter catalog (retired)',
    retiredStarter => 'Capi USDA FNDDS generic catalog (retired)',
    _ => source,
  };

  /// The original schema makes food barcodes globally unique. Only a
  /// retired bundled row may surrender that routing value to a current food;
  /// user-created and third-party records never do.
  static bool canReleaseBarcodeForCurrentReplacement(String source) =>
      isRetiredBundledFood(source);

  /// A future starter manifest can recover a barcode held by a retired starter
  /// row, but never displaces a current custom or third-party owner.
  static bool shouldOmitReintroducedStarterBarcode({
    required String starterFoodId,
    required String? existingBarcodeOwnerId,
    required String? existingBarcodeOwnerSource,
  }) =>
      existingBarcodeOwnerId != null &&
      existingBarcodeOwnerId != starterFoodId &&
      !isRetiredBundledFood(existingBarcodeOwnerSource ?? '');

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
