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
    'bundled USDA catalog has strict provenance and broad survey-food coverage',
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
          'generic',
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
        expect(
          entry.food.safetyCategories.toSet().difference(const {
            'alcohol',
            'caffeine',
            'grapefruit',
          }),
          isEmpty,
          reason: 'the FNDDS identity allowlist must never emit unknown tags',
        );
        expect(entry.food.energyKcal, inInclusiveRange(0, 1000));
        expect(entry.food.proteinG, inInclusiveRange(0, 100));
        expect(entry.food.carbsG, inInclusiveRange(0, 100));
        expect(entry.food.fatG, inInclusiveRange(0, 100));
        expect(entry.food.fiberG, inInclusiveRange(0, 100));
        expect(
          RegExp(
            r'baby|toddler|infant|formula|medical|nutrition|meal bar|'
            r'restaurant|fast food|school|mcdonald|burger king',
            caseSensitive: false,
          ).hasMatch(entry.nameEn),
          isFalse,
        );
      }
      expect(
        foodCodes,
        isNot(contains('53720400')),
        reason: 'meal-replacement records must not enter the local catalog',
      );
      expect(
        foodCodes,
        isNot(contains('24198735')),
        reason: 'school-lunch records must not enter the local catalog',
      );
      expect(
        foodCodes,
        isNot(contains('55100080')),
        reason: 'other school-meal records must not enter the local catalog',
      );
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

  test(
    'keeps reviewed plural whole-egg aliases limited to raw and cooked eggs',
    () {
      final catalog = readCatalog();
      final rawEgg = catalog.entries.singleWhere(
        (entry) => entry.fnddsFoodCode == '31101010',
      );
      final cookedEgg = catalog.entries.singleWhere(
        (entry) => entry.fnddsFoodCode == '31103010',
      );
      final pluralEggAliasOwners = catalog.entries
          .where(
            (entry) =>
                entry.aliases.contains('Eier') ||
                entry.aliases.contains('eggs'),
          )
          .map((entry) => entry.fnddsFoodCode);

      expect(
        pluralEggAliasOwners,
        unorderedEquals(const ['31101010', '31103010']),
      );
      for (final query in const ['Eier', 'eggs']) {
        expect(_planMatches(query, rawEgg), isTrue, reason: query);
        expect(_planMatches(query, cookedEgg), isTrue, reason: query);
      }
    },
  );

  test(
    'uses only exact reviewed FNDDS identities for food safety categories',
    () {
      final catalog = readCatalog();
      BundledFoodCatalogEntry entry(String foodCode) => catalog.entries
          .singleWhere((candidate) => candidate.fnddsFoodCode == foodCode);

      expect(entry('61101010').food.safetyCategories, const ['grapefruit']);
      expect(entry('92101000').food.safetyCategories, const ['caffeine']);
      expect(entry('93101000').food.safetyCategories, const ['alcohol']);

      expect(entry('92801000').food.safetyCategories, isEmpty);
      expect(
        entry('92302500').food.safetyCategories,
        isEmpty,
        reason: 'decaffeinated tea must not inherit a caffeine tag',
      );
      expect(
        entry('72125100').food.safetyCategories,
        isEmpty,
        reason:
            'the core FNDDS nutrient payload does not support vitamin-K tags',
      );
    },
  );

  test('does not infer safety categories from a bundled catalog group', () {
    final catalog = readCatalog();
    BundledFoodCatalogEntry entry(String foodCode) => catalog.entries
        .singleWhere((candidate) => candidate.fnddsFoodCode == foodCode);

    expect(entry('61210010').category, 'beverages');
    expect(entry('61210010').food.safetyCategories, isEmpty);
    expect(entry('92306000').category, 'beverages');
    expect(entry('92306000').food.safetyCategories, isEmpty);
    expect(entry('61101010').category, 'fruit');
    expect(entry('61101010').food.safetyCategories, const ['grapefruit']);
  });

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
    _refreshContentRevision(excludedGermanName);
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(excludedGermanName)),
      throwsFormatException,
    );

    final excludedEnglishName = _assetJson();
    ((excludedEnglishName['foods'] as List).first as Map)['nameEn'] =
        'Medical nutrition';
    _refreshContentRevision(excludedEnglishName);
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(excludedEnglishName)),
      throwsFormatException,
    );

    for (final blockedAlias in const [
      'Kleinkindernahrung',
      'medizinische Spezialnahrung',
      'enterale Ernährung',
      'Nahrungsergänzungsmittel',
      'Nutrition bar',
      'Meal bar',
      'Restaurantgericht',
      'Schnellimbiss',
      'School lunch',
    ]) {
      final excludedAlias = _assetJson();
      ((excludedAlias['foods'] as List).first as Map)['aliases'] = [
        blockedAlias,
      ];
      _refreshContentRevision(excludedAlias);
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
    tooSmall['foods'] = List<Object?>.filled(
      BundledFoodCatalog.minimumFoodCount - 1,
      firstFood,
    );
    smallManifest['foodCount'] = BundledFoodCatalog.minimumFoodCount - 1;
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(tooSmall)),
      throwsFormatException,
    );

    final tooLarge = _assetJson();
    final largeManifest = tooLarge['manifest'] as Map;
    final firstLargeFood = (tooLarge['foods'] as List).first;
    tooLarge['foods'] = List<Object?>.filled(
      BundledFoodCatalog.maximumFoodCount + 1,
      firstLargeFood,
    );
    largeManifest['foodCount'] = BundledFoodCatalog.maximumFoodCount + 1;
    expect(
      () => BundledFoodCatalog.parse(jsonEncode(tooLarge)),
      throwsFormatException,
    );
  });

  test('parser accepts a large generic fallback catalog shape', () {
    const largeCatalogCount = 1000;
    expect(BundledFoodCatalog.maximumFoodCount, greaterThanOrEqualTo(5432));
    final payload = _largeGenericCatalogJson(largeCatalogCount);
    final manifest = payload['manifest'] as Map;
    expect(manifest['version'], BundledFoodCatalog.manifestVersion);
    expect(manifest['foodCount'], largeCatalogCount);
    expect(manifest['selectionPolicy'], BundledFoodCatalog.selectionPolicy);

    final catalog = BundledFoodCatalog.parse(jsonEncode(payload));

    expect(catalog.entries, hasLength(largeCatalogCount));
    expect(catalog.entries.first.category, 'generic');
    expect(catalog.entries.last.fnddsFoodCode, '10000999');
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

Map<String, Object?> _largeGenericCatalogJson(int count) {
  final catalog = _assetJson();
  final template = Map<String, Object?>.from(
    (catalog['foods'] as List).first as Map,
  );
  final per100 = Map<String, Object?>.from(template['per100'] as Map);
  final foods = List<Object?>.generate(count, (index) {
    final foodCode = (10000000 + index).toString();
    return <String, Object?>{
      ...template,
      'id': 'usda-fndds-$foodCode',
      'fnddsFoodCode': foodCode,
      'catalogGroup': 'generic',
      'aliases': const <String>[],
      'per100': per100,
    };
  });
  final manifest = catalog['manifest'] as Map;
  manifest['foodCount'] = count;
  manifest['selectionPolicy'] = BundledFoodCatalog.selectionPolicy;
  manifest['contentRevision'] = catalogContentRevision(foods);
  catalog['foods'] = foods;
  return catalog;
}
