import 'dart:convert';
import 'dart:io';

import 'package:carepilot/core/catalog/bundled_bls_food_catalog.dart';
import 'package:carepilot/core/catalog/catalog_content_revision.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/catalog/catalog_text.dart';
import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BundledBlsFoodCatalog readCatalog() => BundledBlsFoodCatalog.parse(
    File(BundledBlsFoodCatalog.assetPath).readAsStringSync(),
  );

  test('bundled BLS 4.0 catalog has strict provenance and German coverage', () {
    final catalog = readCatalog();

    expect(catalog.manifest.id, BundledBlsFoodCatalog.manifestId);
    expect(catalog.manifest.version, BundledBlsFoodCatalog.manifestVersion);
    expect(catalog.manifest.sourceName, BundledBlsFoodCatalog.sourceName);
    expect(catalog.manifest.sourceRelease, BundledBlsFoodCatalog.sourceRelease);
    expect(catalog.manifest.license, BundledBlsFoodCatalog.license);
    expect(
      catalog.manifest.sourceWorkbookSha256,
      BundledBlsFoodCatalog.sourceWorkbookSha256,
    );
    expect(
      catalog.manifest.generatorInputSha256,
      BundledBlsFoodCatalog.generatorInputSha256,
    );
    expect(catalog.entries, hasLength(catalog.manifest.foodCount));
    expect(catalog.entries, hasLength(7025));

    final ids = <String>{};
    final codes = <String>{};
    for (final entry in catalog.entries) {
      expect(ids.add(entry.food.id), isTrue);
      expect(codes.add(entry.blsCode), isTrue);
      expect(entry.food.id, 'bls4-${entry.blsCode.toLowerCase()}');
      expect(entry.food.source, FoodCatalogSources.bls4);
      expect(entry.food.englishDisplayName, entry.nameEn);
      expect(entry.food.barcode, isNull);
      expect(entry.food.allergenDataAvailable, isFalse);
      expect(entry.food.allergenTags, isEmpty);
      expect(entry.food.traceTags, isEmpty);
      expect(entry.food.ingredientAnalysisTags, isEmpty);
      expect(entry.food.safetyCategories, isEmpty);
      expect(entry.food.energyKcal, inInclusiveRange(0, 1000));
      expect(entry.food.proteinG, inInclusiveRange(0, 100));
      expect(entry.food.carbsG, inInclusiveRange(0, 100));
      expect(entry.food.fatG, inInclusiveRange(0, 100));
      expect(entry.food.fiberG, inInclusiveRange(0, 100));
    }
  });

  test('German and English BLS names are searchable offline', () {
    final catalog = readCatalog();
    final quark = catalog.entries.singleWhere(
      (entry) => entry.blsCode == 'M713100',
    );
    final oatDrink = catalog.entries.singleWhere(
      (entry) => entry.blsCode == 'C660000',
    );

    expect(_planMatches('Magerquark', quark), isTrue);
    expect(_planMatches('oat drink unsweetened', oatDrink), isTrue);
    expect(quark.food.proteinG, 11.85);
    expect(quark.food.micronutrients[NutrientType.calcium], 132);
  });

  test('parser rejects changed provenance and stale content revisions', () {
    final wrongLicense = _assetJson();
    final source = (wrongLicense['manifest'] as Map)['source'] as Map;
    source['license'] = 'another license';
    expect(
      () => BundledBlsFoodCatalog.parse(jsonEncode(wrongLicense)),
      throwsFormatException,
    );

    final alteredFood = _assetJson();
    final nutrients =
        ((alteredFood['foods'] as List).first as Map)['per100'] as Map;
    nutrients['energyKcal'] = (nutrients['energyKcal'] as num) + 1;
    expect(
      () => BundledBlsFoodCatalog.parse(jsonEncode(alteredFood)),
      throwsFormatException,
    );

    final duplicateCode = _assetJson();
    final foods = duplicateCode['foods'] as List;
    final first = foods.first as Map;
    final second = foods[1] as Map;
    second['id'] = first['id'];
    second['blsCode'] = first['blsCode'];
    _refreshContentRevision(duplicateCode);
    expect(
      () => BundledBlsFoodCatalog.parse(jsonEncode(duplicateCode)),
      throwsFormatException,
    );
  });
}

bool _planMatches(String query, BundledBlsFoodCatalogEntry entry) {
  final normalized = CatalogText.normalizeSearchTerm(query);
  final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
  final indexedTerms = <String>{
    for (final text in [entry.food.name, ...entry.searchAliases])
      ...CatalogText.searchTermVariants(text, maximumInput: 200),
    for (final text in [entry.food.name, ...entry.searchAliases])
      ...CatalogText.searchTokenVariants(text, maximumInput: 200),
  };
  return plan.hasTokenCoverage(indexedTerms);
}

Map<String, Object?> _assetJson() => Map<String, Object?>.from(
  jsonDecode(File(BundledBlsFoodCatalog.assetPath).readAsStringSync()) as Map,
);

void _refreshContentRevision(Map<String, Object?> catalog) {
  final foods = catalog['foods'] as List;
  (catalog['manifest'] as Map)['contentRevision'] = catalogContentRevision(
    foods,
  );
}
