import 'dart:convert';
import 'dart:io';

import 'package:carepilot/core/catalog/bundled_food_catalog.dart';
import 'package:carepilot/core/catalog/catalog_content_revision.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/catalog/catalog_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BundledFoodCatalog readCatalog() => BundledFoodCatalog.parse(
    File(BundledFoodCatalog.assetPath).readAsStringSync(),
  );

  test(
    'bundled USDA catalog has strict provenance and broad generic coverage',
    () {
      final catalog = readCatalog();

      expect(catalog.manifest.id, BundledFoodCatalog.manifestId);
      expect(catalog.manifest.schemaVersion, BundledFoodCatalog.schemaVersion);
      expect(catalog.manifest.version, BundledFoodCatalog.manifestVersion);
      expect(catalog.manifest.generatedBy, BundledFoodCatalog.generatedBy);
      expect(catalog.manifest.sourceName, BundledFoodCatalog.sourceName);
      expect(catalog.manifest.sourceRelease, BundledFoodCatalog.sourceRelease);
      expect(catalog.manifest.sourceUrl, BundledFoodCatalog.sourceUrl);
      expect(catalog.manifest.license, BundledFoodCatalog.license);
      expect(
        catalog.manifest.sourceInputSha256,
        BundledFoodCatalog.sourceInputSha256,
      );
      expect(
        catalog.manifest.selectionPolicy,
        BundledFoodCatalog.selectionPolicy,
      );
      expect(catalog.entries, hasLength(catalog.manifest.foodCount));
      expect(
        catalog.entries.length,
        inInclusiveRange(
          BundledFoodCatalog.minimumFoodCount,
          BundledFoodCatalog.maximumFoodCount,
        ),
      );

      expect(
        catalog.entries.map((entry) => entry.category).toSet(),
        containsAll(const [
          'dairy',
          'meat_and_eggs',
          'legumes_and_nuts',
          'grains',
          'fruit',
          'vegetables',
          'fats_and_condiments',
          'beverages',
        ]),
      );

      final ids = <String>{};
      final foodCodes = <String>{};
      for (final entry in catalog.entries) {
        expect(ids.add(entry.food.id), isTrue);
        expect(foodCodes.add(entry.fnddsFoodCode), isTrue);
        expect(entry.food.id, 'usda-fndds-${entry.fnddsFoodCode}');
        expect(entry.fnddsFoodCode, matches(RegExp(r'^\d{8}$')));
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
        expect(
          RegExp(
            r'baby|toddler|infant|formula|medical|restaurant|fast food|'
            r'mcdonald|burger king',
            caseSensitive: false,
          ).hasMatch(entry.nameEn),
          isFalse,
        );
      }
    },
  );

  test(
    'German aliases and FNDDS English descriptions work in local lookup',
    () {
      final catalog = readCatalog();
      final oatDrink = catalog.entries.singleWhere(
        (entry) => entry.fnddsFoodCode == '11360200',
      );
      final chickenBreast = catalog.entries.singleWhere(
        (entry) => entry.fnddsFoodCode == '24122131',
      );

      expect(
        _planMatches('Hafermilch', oatDrink),
        isTrue,
        reason: 'the German alias must find the bundled oat drink offline',
      );
      expect(
        _planMatches('chicken breast', chickenBreast),
        isTrue,
        reason: 'the FNDDS English description must stay locally discoverable',
      );
    },
  );

  test('parser rejects altered source provenance and duplicate food IDs', () {
    final wrongRelease = _assetJson();
    final source = (wrongRelease['manifest'] as Map)['source'] as Map;
    source['release'] = 'another release';
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(wrongRelease)),
      throwsFormatException,
    );

    final duplicateId = _assetJson();
    final foods = duplicateId['foods'] as List;
    final first = foods.first as Map;
    (foods[1] as Map)['id'] = first['id'];
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(duplicateId)),
      throwsFormatException,
    );
  });

  test('parser rejects a food change without a matching content revision', () {
    final alteredFood = _assetJson();
    final nutrients =
        ((alteredFood['foods'] as List).first as Map)['per100'] as Map;
    nutrients['energyKcal'] = (nutrients['energyKcal'] as num) + 1;

    expect(
      () => BundledFoodCatalog.parse(jsonEncode(alteredFood)),
      throwsFormatException,
    );
  });

  test(
    'parser requires the exact root, manifest, source, and entry schemas',
    () {
      final missingGenerator = _assetJson();
      (missingGenerator['manifest'] as Map).remove('generatedBy');
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(missingGenerator)),
        throwsFormatException,
      );

      final unexpectedRoot = _assetJson();
      unexpectedRoot['unexpected'] = true;
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(unexpectedRoot)),
        throwsFormatException,
      );

      final unexpectedManifest = _assetJson();
      (unexpectedManifest['manifest'] as Map)['unexpected'] = true;
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(unexpectedManifest)),
        throwsFormatException,
      );

      final unexpectedSource = _assetJson();
      final source = (unexpectedSource['manifest'] as Map)['source'] as Map;
      source['unexpected'] = true;
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(unexpectedSource)),
        throwsFormatException,
      );

      final missingEntryKey = _assetJson();
      ((missingEntryKey['foods'] as List).first as Map).remove('nameEn');
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(missingEntryKey)),
        throwsFormatException,
      );

      final unexpectedEntryKey = _assetJson();
      ((unexpectedEntryKey['foods'] as List).first as Map)['unexpected'] = true;
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(unexpectedEntryKey)),
        throwsFormatException,
      );
    },
  );

  test('parser rejects unsafe or duplicate aliases and invalid nutrients', () {
    final unsafeAlias = _assetJson();
    final unsafeFood = (unsafeAlias['foods'] as List).first as Map;
    unsafeFood['aliases'] = ['Hafer\u202eMilch'];
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(unsafeAlias)),
      throwsFormatException,
    );

    final duplicateAlias = _assetJson();
    final duplicateFood = (duplicateAlias['foods'] as List).first as Map;
    duplicateFood['aliases'] = ['alias', 'ALIAS'];
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(duplicateAlias)),
      throwsFormatException,
    );

    final invalidNutrients = _assetJson();
    final nutrients =
        ((invalidNutrients['foods'] as List).first as Map)['per100'] as Map;
    nutrients['energyKcal'] = 1000.1;
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(invalidNutrients)),
      throwsFormatException,
    );
  });

  test('parser blocks selection-policy terms in every food label', () {
    final excludedGermanName = _assetJson();
    ((excludedGermanName['foods'] as List).first as Map)['nameDe'] =
        'Säuglingsnahrung';
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(excludedGermanName)),
      throwsFormatException,
    );

    final excludedEnglishName = _assetJson();
    ((excludedEnglishName['foods'] as List).first as Map)['nameEn'] =
        'Medical nutrition';
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(excludedEnglishName)),
      throwsFormatException,
    );

    for (final blockedAlias in const [
      'Kleinkindernahrung',
      'medizinische Spezialnahrung',
      'enterale Ernährung',
      'Nahrungsergänzungsmittel',
      'Restaurantgericht',
      'Schnellimbiss',
    ]) {
      final excludedAlias = _assetJson();
      ((excludedAlias['foods'] as List).first as Map)['aliases'] = [
        blockedAlias,
      ];
      expect(
        () => BundledFoodCatalog.parse(jsonEncode(excludedAlias)),
        throwsFormatException,
        reason: 'blocked policy text must not be searchable: $blockedAlias',
      );
    }
  });

  test(
    'parser rejects an invalid English display name after revision refresh',
    () {
      final invalidEnglishName = _assetJson();
      ((invalidEnglishName['foods'] as List).first as Map)['nameEn'] =
          'Milk\u202ewhole';
      _refreshContentRevision(invalidEnglishName);

      expect(
        () => BundledFoodCatalog.parse(jsonEncode(invalidEnglishName)),
        throwsFormatException,
      );
    },
  );

  test('parser enforces the catalog breadth safety bounds', () {
    final tooSmall = _assetJson();
    final smallManifest = tooSmall['manifest'] as Map;
    final firstFood = (tooSmall['foods'] as List).first;
    tooSmall['foods'] = [firstFood];
    smallManifest['foodCount'] = 1;
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(tooSmall)),
      throwsFormatException,
    );

    final tooLarge = _assetJson();
    final largeManifest = tooLarge['manifest'] as Map;
    final firstLargeFood = (tooLarge['foods'] as List).first;
    tooLarge['foods'] = List<Object?>.filled(501, firstLargeFood);
    largeManifest['foodCount'] = 501;
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(tooLarge)),
      throwsFormatException,
    );
  });
}

bool _planMatches(String query, BundledFoodCatalogEntry entry) {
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
  jsonDecode(File(BundledFoodCatalog.assetPath).readAsStringSync()) as Map,
);

void _refreshContentRevision(Map<String, Object?> catalog) {
  final foods = catalog['foods'] as List;
  (catalog['manifest'] as Map)['contentRevision'] = catalogContentRevision(
    foods,
  );
}
