import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'legacy fixture rows remain managed and retired without affecting users',
    () {
      expect(
        FoodCatalogSources.isCurrentStarter(FoodCatalogSources.starter),
        isTrue,
      );
      expect(
        FoodCatalogSources.isCurrentStarter(FoodCatalogSources.legacyStarter),
        isTrue,
      );
      expect(
        FoodCatalogSources.isRetiredStarter(FoodCatalogSources.retiredStarter),
        isTrue,
      );
      expect(
        FoodCatalogSources.isRetiredStarter(
          FoodCatalogSources.legacyRetiredStarter,
        ),
        isTrue,
      );
      expect(
        FoodCatalogSources.isManagedStarter(FoodCatalogSources.legacyStarter),
        isTrue,
      );
      expect(
        FoodCatalogSources.isManagedStarter(
          FoodCatalogSources.legacyRetiredStarter,
        ),
        isTrue,
      );
      expect(
        FoodCatalogSources.isCurrentBundledFood(FoodCatalogSources.bls4),
        isTrue,
      );
      expect(
        FoodCatalogSources.isRetiredBundledFood(
          FoodCatalogSources.retiredBls4,
        ),
        isTrue,
      );
      expect(
        FoodCatalogSources.isManagedBundledFood(FoodCatalogSources.bls4),
        isTrue,
      );
      expect(
        FoodCatalogSources.isManagedBundledFood(
          FoodCatalogSources.retiredBls4,
        ),
        isTrue,
      );
      expect(
        FoodCatalogSources.isManagedStarter(FoodCatalogSources.bls4),
        isFalse,
      );

      for (final source in const [
        'user-entered food',
        'Open Food Facts',
        'another local catalog',
      ]) {
        expect(FoodCatalogSources.isManagedStarter(source), isFalse);
        expect(FoodCatalogSources.isRetiredStarter(source), isFalse);
        expect(FoodCatalogSources.isManagedBundledFood(source), isFalse);
        expect(FoodCatalogSources.isRetiredBundledFood(source), isFalse);
        expect(
          FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(source),
          isFalse,
        );
      }
    },
  );

  test('only retired bundled rows may surrender a barcode', () {
    for (final source in [
      FoodCatalogSources.retiredStarter,
      FoodCatalogSources.legacyRetiredStarter,
      FoodCatalogSources.retiredBls4,
    ]) {
      expect(
        FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(source),
        isTrue,
      );
      expect(
        FoodCatalogSources.barcodeForReintroducedStarter(
          starterFoodId: 'usda-fndds-11111000',
          requestedBarcode: '4001234567890',
          existingBarcodeOwnerId: 'retired-food',
          existingBarcodeOwnerSource: source,
        ),
        '4001234567890',
      );
    }
  });
}
