import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/catalog/catalog_text.dart';
import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bread = Food(
    id: 'wholegrain-bread',
    name: 'Vollkornbrot',
    energyKcal: 247,
    proteinG: 8.5,
    carbsG: 41,
    fatG: 3.3,
    fiberG: 7,
    confidence: DataConfidence.generic,
    source: 'fixture',
  );
  const oats = Food(
    id: 'oats',
    name: 'Haferflocken',
    energyKcal: 372,
    proteinG: 13.5,
    carbsG: 58.7,
    fatG: 7,
    fiberG: 10,
    confidence: DataConfidence.generic,
    source: 'fixture',
  );

  test('normalizes German spelling and rejects hidden text controls', () {
    expect(CatalogText.normalizeSearchTerm(' MÜLLER-Milch '), 'muller milch');
    expect(
      CatalogText.normalizeSearchTerm(' Mu\u0308ller-Milch '),
      'muller milch',
    );
    expect(CatalogText.normalizeSearchTerm(' 绿茶 '), '绿茶');
    expect(CatalogText.normalizeSearchTerm('БОРЩ'), 'борщ');
    expect(
      CatalogText.searchTermVariants('Mueller Milch'),
      contains('muller milch'),
    );
    expect(CatalogText.normalizeSearchTerm('Hafer\u202eMilch'), isEmpty);
    expect(CatalogText.normalizeSearchTerm('Hafer\u2061Milch'), isEmpty);
    expect(CatalogText.normalizeSearchTerm('Hafer\u00adMilch'), isEmpty);
    expect(
      () => CatalogText.requireDisplayText(
        'Hafer\u0085Milch',
        field: 'name',
        maximum: 200,
      ),
      throwsArgumentError,
    );
    expect(
      CatalogText.normalizeSearchTerm('ß' * 120, maximumInput: 200).length,
      120,
    );
  });

  test('retains all indexable food words and rejects an overlong query plan', () {
    const sevenWords = 'one two three four five six seventh';
    const thirteenWords =
        'one two three four five six seven eight nine ten eleven twelve thirteen';

    expect(
      CatalogText.searchTokenVariants(sevenWords, maximumInput: 200),
      contains('seventh'),
    );
    final sevenWordPlan = LocalCatalogSearchPlan.fromNormalized(sevenWords);
    expect(sevenWordPlan.tokens, hasLength(7));
    expect(sevenWordPlan.hasTooManyTokens, isFalse);

    final longName = '${List.filled(20, 'grain').join(' ')} meaningful';
    expect(
      CatalogText.searchTokenVariants(longName, maximumInput: 200),
      contains('meaningful'),
    );

    final thirteenWordPlan = LocalCatalogSearchPlan.fromNormalized(
      thirteenWords,
    );
    expect(thirteenWordPlan.hasTooManyTokens, isTrue);
    expect(thirteenWordPlan.tokens, isEmpty);
  });

  test('keeps non-Latin runes intact when truncating a stored search term', () {
    final normalized = CatalogText.normalizeSearchTerm(
      '𐐀' * 61,
      maximumInput: 200,
    );

    expect(normalized.runes, hasLength(60));
    expect(
      normalized.length,
      lessThanOrEqualTo(CatalogText.maximumSearchCharacters),
    );
  });

  test('search plan requires coverage for every typed token', () {
    final plan = LocalCatalogSearchPlan.fromNormalized('whole bread');

    expect(plan.tokens, const ['whole', 'bread']);
    expect(plan.hasTokenCoverage(const ['whole', 'bread']), isTrue);
    expect(plan.hasTokenCoverage(const ['whole']), isFalse);
    expect(plan.fullPrefixPattern, 'whole bread*');
  });

  test('GLOB patterns escape wildcard input before use', () {
    expect(CatalogText.escapeGlob('*'), '[*]');
    expect(CatalogText.escapeGlob('?'), '[?]');
    expect(CatalogText.escapeGlob('['), '[[]');
    expect(CatalogText.escapeGlob(']'), '[]]');
    expect(CatalogText.globPrefixPattern('oat'), 'oat*');
  });

  test('ranking is deterministic and respects match before preferences', () {
    final ranked = CatalogSearchRanking.rankFoods([
      FoodSearchResult(
        food: bread,
        match: FoodSearchMatch.prefix,
        isFavorite: true,
        useCount: 100,
        lastUsedAt: DateTime.utc(2026, 7, 18),
      ),
      FoodSearchResult(
        food: oats,
        match: FoodSearchMatch.exact,
        isFavorite: false,
        useCount: 0,
      ),
    ], limit: 20);

    expect(ranked.map((result) => result.food.id), [
      'oats',
      'wholegrain-bread',
    ]);
  });

  test('ranking uses favorite, recency, and frequency for equal matches', () {
    final ranked = CatalogSearchRanking.rankFoods([
      FoodSearchResult(
        food: bread,
        match: FoodSearchMatch.token,
        isFavorite: false,
        useCount: 8,
        lastUsedAt: DateTime.utc(2026, 7, 17),
      ),
      FoodSearchResult(
        food: oats,
        match: FoodSearchMatch.token,
        isFavorite: true,
        useCount: 1,
        lastUsedAt: DateTime.utc(2026, 7, 1),
      ),
    ], limit: 20);

    expect(ranked.first.food.id, 'oats');
    expect(ranked.last.food.id, 'wholegrain-bread');
  });

  test('deduplicates bundled foods by name and prefers German BLS data', () {
    const usda = Food(
      id: 'usda-fndds-12345678',
      name: 'Vollkornbrot',
      energyKcal: 247,
      proteinG: 8.5,
      carbsG: 41,
      fatG: 3.3,
      fiberG: 7,
      confidence: DataConfidence.generic,
      source: FoodCatalogSources.starter,
    );
    const bls = Food(
      id: 'bls4-b101000',
      name: 'Vollkornbrot',
      energyKcal: 210,
      proteinG: 7.16,
      carbsG: 38,
      fatG: 1.01,
      fiberG: 10.04,
      confidence: DataConfidence.generic,
      source: FoodCatalogSources.bls4,
    );

    final ranked = CatalogSearchRanking.rankFoods([
      const FoodSearchResult(
        food: usda,
        match: FoodSearchMatch.exact,
        isFavorite: false,
        useCount: 0,
      ),
      const FoodSearchResult(
        food: bls,
        match: FoodSearchMatch.exact,
        isFavorite: false,
        useCount: 0,
      ),
    ], limit: 20);

    expect(ranked.map((result) => result.food.id), ['bls4-b101000']);
  });

  test('limits and duplicate barcode errors are explicit', () {
    expect(() => CatalogSearchRanking.foodLimit(21), throwsArgumentError);
    expect(() => CatalogSearchRanking.substanceLimit(13), throwsArgumentError);
    expect(CatalogText.requireBarcode('   '), isNull);
    expect(
      () => CatalogText.requireBarcode('not-a-barcode'),
      throwsArgumentError,
    );
    expect(
      FoodBarcodeConflictException(
        barcode: '4001234567890',
        existingFood: oats,
      ).toString(),
      contains('Duplicate barcode'),
    );
  });

  test(
    'validates GTIN check digits before binding remote package metadata',
    () {
      for (final code in [
        '96385074', // GTIN-8
        '036000291452', // UPC-A / GTIN-12
        '4006381333931', // EAN-13
        '04006381333931', // GTIN-14
      ]) {
        expect(CatalogText.isValidGtin(code), isTrue, reason: code);
      }
      for (final code in [
        '96385075',
        '036000291453',
        '4006381333930',
        '12345678',
      ]) {
        expect(CatalogText.isValidGtin(code), isFalse, reason: code);
      }
    },
  );

  test(
    'retired bundled sources stay isolated from active and custom foods',
    () {
      expect(
        FoodCatalogSources.isRetiredBundledFood(FoodCatalogSources.starter),
        isFalse,
      );
      expect(
        FoodCatalogSources.isRetiredBundledFood(
          FoodCatalogSources.retiredStarter,
        ),
        isTrue,
      );
      expect(
        FoodCatalogSources.isRetiredBundledFood(FoodCatalogSources.bls4),
        isFalse,
      );
      expect(
        FoodCatalogSources.isRetiredBundledFood(FoodCatalogSources.retiredBls4),
        isTrue,
      );
      expect(
        FoodCatalogSources.isRetiredBundledFood('user-entered food'),
        isFalse,
      );
    },
  );

  test('only retired bundled rows can release a barcode to a replacement', () {
    expect(
      FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(
        FoodCatalogSources.retiredStarter,
      ),
      isTrue,
    );
    expect(
      FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(
        FoodCatalogSources.retiredBls4,
      ),
      isTrue,
    );
    expect(
      FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(
        FoodCatalogSources.starter,
      ),
      isFalse,
    );
    expect(
      FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(
        FoodCatalogSources.bls4,
      ),
      isFalse,
    );
    expect(
      FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(
        'user-entered food',
      ),
      isFalse,
    );
  });

  test('future starter reintroduction preserves a current barcode owner', () {
    expect(
      FoodCatalogSources.barcodeForReintroducedStarter(
        starterFoodId: 'starter-a',
        requestedBarcode: '4001234567890',
        existingBarcodeOwnerId: 'custom-b',
        existingBarcodeOwnerSource: 'user-entered food',
      ),
      isNull,
    );
    expect(
      FoodCatalogSources.barcodeForReintroducedStarter(
        starterFoodId: 'starter-a',
        requestedBarcode: '4001234567890',
        existingBarcodeOwnerId: 'starter-a',
        existingBarcodeOwnerSource: FoodCatalogSources.starter,
      ),
      '4001234567890',
    );
    expect(
      FoodCatalogSources.barcodeForReintroducedStarter(
        starterFoodId: 'starter-a',
        requestedBarcode: '4001234567890',
        existingBarcodeOwnerId: null,
        existingBarcodeOwnerSource: null,
      ),
      '4001234567890',
    );
    expect(
      FoodCatalogSources.barcodeForReintroducedStarter(
        starterFoodId: 'starter-a',
        requestedBarcode: '4001234567890',
        existingBarcodeOwnerId: 'retired-b',
        existingBarcodeOwnerSource: FoodCatalogSources.retiredStarter,
      ),
      '4001234567890',
    );
    expect(
      FoodCatalogSources.barcodeForReintroducedStarter(
        starterFoodId: 'starter-a',
        requestedBarcode: '4001234567890',
        existingBarcodeOwnerId: 'bls-current',
        existingBarcodeOwnerSource: FoodCatalogSources.bls4,
      ),
      isNull,
    );
    expect(
      FoodCatalogSources.barcodeForReintroducedStarter(
        starterFoodId: 'starter-a',
        requestedBarcode: '4001234567890',
        existingBarcodeOwnerId: 'bls-retired',
        existingBarcodeOwnerSource: FoodCatalogSources.retiredBls4,
      ),
      '4001234567890',
    );
  });
}
