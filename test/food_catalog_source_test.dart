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

      for (final source in const [
        'user-entered food',
        'Open Food Facts',
        'another local catalog',
      ]) {
        expect(FoodCatalogSources.isManagedStarter(source), isFalse);
        expect(FoodCatalogSources.isRetiredStarter(source), isFalse);
        expect(
          FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(source),
          isFalse,
        );
      }
    },
  );

  test('both retired starter generations may surrender a barcode', () {
    for (final source in [
      FoodCatalogSources.retiredStarter,
      FoodCatalogSources.legacyRetiredStarter,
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
