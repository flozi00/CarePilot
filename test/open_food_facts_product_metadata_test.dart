import 'package:carepilot/features/nutrition/data/open_food_facts_product_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

const _sourceGtin = '4006381333931';

void main() {
  test('binds parsed metadata to its exact canonical source GTIN', () {
    final metadata = OpenFoodFactsProductMetadata.parse(
      _product(),
      sourceGtin: _sourceGtin,
    );

    expect(metadata, isNotNull);
    expect(metadata!.sourceGtin, _sourceGtin);
    expect(metadata.isForGtin(_sourceGtin), isTrue);
    expect(metadata.isForGtin('4001234567891'), isFalse);
    expect(metadata.afterExplicitPackageReview().sourceGtin, _sourceGtin);
  });

  test('rejects a missing, mismatched, or non-canonical source GTIN', () {
    for (final sourceGtin in [
      '4001234567891',
      ' 4006381333931',
      '4006381333932',
    ]) {
      expect(
        OpenFoodFactsProductMetadata.parse(_product(), sourceGtin: sourceGtin),
        isNull,
        reason: '$sourceGtin must not become a bound metadata value',
      );
    }

    final missingCode = _product()..remove('code');
    expect(
      OpenFoodFactsProductMetadata.parse(missingCode, sourceGtin: _sourceGtin),
      isNull,
    );
  });
}

Map<String, Object?> _product() => {
  'code': _sourceGtin,
  'allergens_tags': <String>['en:milk'],
  'traces_tags': <String>['en:soy'],
  'ingredients_analysis_tags': <String>['en:vegan'],
  'categories_tags': <String>['en:plant-based-foods'],
};
