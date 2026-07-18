import 'dart:convert';

import '../domain/models.dart';
import 'catalog_content_revision.dart';
import 'catalog_text.dart';
import 'food_catalog_source.dart';

/// Strict loader for the offline generic-food catalog.
///
/// The bundle contains broad FNDDS survey-food coverage. It is not a
/// branded-product database, an allergen dataset, or a DACH/FDDB replacement.
class BundledFoodCatalog {
  const BundledFoodCatalog._({required this.manifest, required this.entries});

  static const assetPath = 'assets/data/food_catalog.json';
  static const manifestId = 'carepilot-usda-fndds-generic-foods';
  static const manifestVersion = '2021-2023-2024-10-v4';
  static const schemaVersion = 1;
  static const sourceName =
      'USDA FoodData Central — Food and Nutrient Database for Dietary Studies';
  static const sourceRelease = 'FNDDS 2021–2023 (published 2024-10-31)';
  static const sourceUrl = 'https://fdc.nal.usda.gov/download-datasets/';
  static const license = 'CC0-1.0';
  static const sourceInputSha256 =
      '2e7eb9fda92adf1d4d784dba5eaa3a7fd4418cd86ccff383c7c9294d79e9b808';
  static const generatedBy = 'tool/generate_fndds_food_catalog.dart';
  static const selectionPolicy =
      'Pinned repository catalog of FNDDS survey foods with complete core '
      'nutrients; excludes infant, medical, nutrition or meal-replacement, '
      'restaurant, fast-food, and school-meal records. Some source '
      'descriptions retain named products; they are nutrition-only survey '
      'entries, not verified barcode products. Not clinically or nutrition '
      'reviewed, and not a complete DACH/FDDB or branded-product catalog.';
  static const minimumFoodCount = 1000;
  static const maximumFoodCount = 6000;
  static const _invalidCatalog = 'Invalid bundled food catalog';
  static const _rootKeys = <String>{'manifest', 'foods'};
  static const _manifestKeys = <String>{
    'id',
    'schemaVersion',
    'version',
    'foodCount',
    'source',
    'selectionPolicy',
    'generatedBy',
    'contentRevision',
  };
  static const _sourceKeys = <String>{
    'name',
    'release',
    'url',
    'license',
    'inputSha256',
  };
  static const _entryKeys = <String>{
    'id',
    'fnddsFoodCode',
    'catalogGroup',
    'nameDe',
    'nameEn',
    'aliases',
    'per100',
  };
  static const _nutrientKeys = <String>{
    'energyKcal',
    'proteinG',
    'carbsG',
    'fatG',
    'fiberG',
  };
  static final _blockedSelectionPolicyText = RegExp(
    r'(?:\b(?:baby|toddler|infant|formula|human milk|medical|enteral|'
    r'supplement|nutrition(?:al)?|meal(?:[- ]replacement| bar)|restaurant|'
    r'fast[- ]food|'
    r"mcdonald(?:'?s)?|burger king|similac|enfamil|gerber|school|"
    r'commercial|branded|brand[- ]specific)\b|'
    r'(?:säugling|saeugling|kleinkind|babynahrung|milchnahrung|'
    r'anfangsnahrung|folgemilch|muttermilch|medizinisch|enteral|'
    r'nahrungsergänzung|nahrungsergaenzung|ergänzungsmittel|'
    r'ergaenzungsmittel|mahlzeitenersatz|mahlzeit(?:en)?ersatz|'
    r'schnellimbiss|schnellrestaurant|restaurant|fast[- ]food|imbiss|'
    r'markenprodukt|markenspezifisch|handelsmarke)|'
    r'for use (?:with|on)|guideline amount|quantity not specified)',
    caseSensitive: false,
  );

  final BundledFoodCatalogManifest manifest;
  final List<BundledFoodCatalogEntry> entries;

  factory BundledFoodCatalog.parse(String encoded) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) throw const FormatException(_invalidCatalog);
      final root = Map<Object?, Object?>.from(decoded);
      if (!_hasExactKeys(root, _rootKeys) ||
          root['manifest'] is! Map ||
          root['foods'] is! List) {
        throw const FormatException(_invalidCatalog);
      }
      final manifest = BundledFoodCatalogManifest._fromJson(
        Map<String, Object?>.from(root['manifest'] as Map),
      );
      final rawFoods = root['foods'] as List;
      if (rawFoods.length != manifest.foodCount ||
          rawFoods.length < minimumFoodCount ||
          rawFoods.length > maximumFoodCount) {
        throw const FormatException(_invalidCatalog);
      }
      if (catalogContentRevision(rawFoods) != manifest.contentRevision) {
        throw const FormatException(_invalidCatalog);
      }

      final ids = <String>{};
      final foodCodes = <String>{};
      final entries = <BundledFoodCatalogEntry>[];
      for (final rawFood in rawFoods) {
        if (rawFood is! Map) throw const FormatException(_invalidCatalog);
        final entry = BundledFoodCatalogEntry._fromJson(
          Map<String, Object?>.from(rawFood),
        );
        if (!ids.add(entry.food.id) || !foodCodes.add(entry.fnddsFoodCode)) {
          throw const FormatException(_invalidCatalog);
        }
        entries.add(entry);
      }
      return BundledFoodCatalog._(
        manifest: manifest,
        entries: List.unmodifiable(entries),
      );
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException(_invalidCatalog);
    }
  }

  static bool _hasExactKeys(
    Map<Object?, Object?> object,
    Set<String> expectedKeys,
  ) =>
      object.length == expectedKeys.length &&
      object.keys.every((key) => key is String && expectedKeys.contains(key));

  static bool _hasBlockedSelectionPolicyText(String value) =>
      _blockedSelectionPolicyText.hasMatch(value);
}

class BundledFoodCatalogManifest {
  const BundledFoodCatalogManifest._({
    required this.id,
    required this.schemaVersion,
    required this.version,
    required this.foodCount,
    required this.sourceName,
    required this.sourceRelease,
    required this.sourceUrl,
    required this.license,
    required this.sourceInputSha256,
    required this.selectionPolicy,
    required this.generatedBy,
    required this.contentRevision,
  });

  final String id;
  final int schemaVersion;
  final String version;
  final int foodCount;
  final String sourceName;
  final String sourceRelease;
  final String sourceUrl;
  final String license;
  final String sourceInputSha256;
  final String selectionPolicy;
  final String generatedBy;
  final String contentRevision;

  factory BundledFoodCatalogManifest._fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final version = json['version'];
    final schema = json['schemaVersion'];
    final foodCount = json['foodCount'];
    final source = json['source'];
    final selectionPolicy = json['selectionPolicy'];
    final generatedBy = json['generatedBy'];
    final contentRevision = json['contentRevision'];
    if (!BundledFoodCatalog._hasExactKeys(
          Map<Object?, Object?>.from(json),
          BundledFoodCatalog._manifestKeys,
        ) ||
        id != BundledFoodCatalog.manifestId ||
        version != BundledFoodCatalog.manifestVersion ||
        schema != BundledFoodCatalog.schemaVersion ||
        foodCount is! int ||
        source is! Map ||
        selectionPolicy is! String ||
        generatedBy != BundledFoodCatalog.generatedBy ||
        contentRevision is! String ||
        !RegExp(r'^[a-f0-9]{16}$').hasMatch(contentRevision)) {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
    final sourceMap = Map<String, Object?>.from(source);
    final sourceName = sourceMap['name'];
    final sourceRelease = sourceMap['release'];
    final sourceUrl = sourceMap['url'];
    final license = sourceMap['license'];
    final sourceInputSha256 = sourceMap['inputSha256'];
    if (!BundledFoodCatalog._hasExactKeys(
          Map<Object?, Object?>.from(sourceMap),
          BundledFoodCatalog._sourceKeys,
        ) ||
        sourceName != BundledFoodCatalog.sourceName ||
        sourceRelease != BundledFoodCatalog.sourceRelease ||
        sourceUrl != BundledFoodCatalog.sourceUrl ||
        license != BundledFoodCatalog.license ||
        sourceInputSha256 != BundledFoodCatalog.sourceInputSha256 ||
        selectionPolicy != BundledFoodCatalog.selectionPolicy) {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
    try {
      return BundledFoodCatalogManifest._(
        id: CatalogText.requireIdentifier(id as String, field: 'manifestId'),
        schemaVersion: schema as int,
        version: CatalogText.requireDisplayText(
          version as String,
          field: 'manifestVersion',
          maximum: 80,
        ),
        foodCount: foodCount,
        sourceName: CatalogText.requireDisplayText(
          sourceName as String,
          field: 'sourceName',
          maximum: 200,
        ),
        sourceRelease: CatalogText.requireDisplayText(
          sourceRelease as String,
          field: 'sourceRelease',
          maximum: 100,
        ),
        sourceUrl: sourceUrl as String,
        license: license as String,
        sourceInputSha256: sourceInputSha256 as String,
        selectionPolicy: CatalogText.requireDisplayText(
          selectionPolicy,
          field: 'selectionPolicy',
          maximum: 500,
        ),
        generatedBy: CatalogText.requireDisplayText(
          generatedBy as String,
          field: 'generatedBy',
          maximum: 200,
        ),
        contentRevision: contentRevision,
      );
    } on ArgumentError {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
  }
}

class BundledFoodCatalogEntry {
  const BundledFoodCatalogEntry._({
    required this.food,
    required this.fnddsFoodCode,
    required this.nameEn,
    required this.category,
    required this.aliases,
  });

  final Food food;
  final String fnddsFoodCode;
  final String nameEn;
  final String category;
  final List<String> aliases;

  /// The English source description is persisted as alternate display text;
  /// it and the supplied aliases are also derived search data.
  List<String> get searchAliases => List.unmodifiable({nameEn, ...aliases});

  factory BundledFoodCatalogEntry._fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final foodCode = json['fnddsFoodCode'];
    final nameDe = json['nameDe'];
    final nameEn = json['nameEn'];
    final catalogGroup = json['catalogGroup'];
    final aliases = json['aliases'];
    final per100 = json['per100'];
    if (!BundledFoodCatalog._hasExactKeys(
          Map<Object?, Object?>.from(json),
          BundledFoodCatalog._entryKeys,
        ) ||
        id is! String ||
        foodCode is! String ||
        nameDe is! String ||
        nameEn is! String ||
        catalogGroup is! String ||
        aliases is! List ||
        per100 is! Map) {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
    if (!RegExp(r'^\d{8}$').hasMatch(foodCode) ||
        id != 'usda-fndds-$foodCode' ||
        BundledFoodCatalog._hasBlockedSelectionPolicyText(nameDe) ||
        BundledFoodCatalog._hasBlockedSelectionPolicyText(nameEn)) {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
    try {
      final validatedNameDe = CatalogText.requireDisplayText(
        nameDe,
        field: 'catalogNameDe',
        maximum: 200,
      );
      final validatedNameEn = CatalogText.requireDisplayText(
        nameEn,
        field: 'catalogNameEn',
        maximum: 200,
      );
      final normalizedAliases = <String>[];
      final seenSearchKeys = <String>{
        _searchKey(validatedNameDe),
        _searchKey(validatedNameEn),
      };
      if (aliases.length > 12) throw ArgumentError('too many aliases');
      for (final alias in aliases) {
        if (alias is! String) throw ArgumentError('invalid alias');
        if (BundledFoodCatalog._hasBlockedSelectionPolicyText(alias)) {
          throw ArgumentError('blocked alias');
        }
        final normalized = CatalogText.requireDisplayText(
          alias,
          field: 'foodAlias',
          maximum: 200,
        );
        if (!seenSearchKeys.add(_searchKey(normalized))) {
          throw ArgumentError('duplicate alias');
        }
        normalizedAliases.add(normalized);
      }
      final nutrients = Map<String, Object?>.from(per100);
      if (!BundledFoodCatalog._hasExactKeys(
            Map<Object?, Object?>.from(nutrients),
            BundledFoodCatalog._nutrientKeys,
          ) ||
          !_catalogGroups.contains(catalogGroup)) {
        throw ArgumentError('invalid catalog food schema');
      }
      final food = Food(
        id: CatalogText.requireIdentifier(id, field: 'foodId'),
        name: validatedNameDe,
        englishDisplayName: validatedNameEn,
        energyKcal: _nutrient(nutrients, 'energyKcal', maximum: 1000),
        proteinG: _nutrient(nutrients, 'proteinG', maximum: 100),
        carbsG: _nutrient(nutrients, 'carbsG', maximum: 100),
        fatG: _nutrient(nutrients, 'fatG', maximum: 100),
        fiberG: _nutrient(nutrients, 'fiberG', maximum: 100),
        confidence: DataConfidence.generic,
        source: FoodCatalogSources.starter,
      );
      return BundledFoodCatalogEntry._(
        food: food,
        fnddsFoodCode: foodCode,
        nameEn: validatedNameEn,
        category: CatalogText.requireIdentifier(
          catalogGroup,
          field: 'catalogGroup',
          maximum: 40,
        ),
        aliases: List.unmodifiable(normalizedAliases),
      );
    } on ArgumentError {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
  }

  static String _searchKey(String value) {
    final normalized = CatalogText.normalizeSearchTerm(
      value,
      maximumInput: 200,
    );
    if (normalized.isEmpty) throw ArgumentError('unsearchable alias');
    return normalized;
  }

  static const _catalogGroups = <String>{
    'dairy',
    'meat_and_eggs',
    'legumes_and_nuts',
    'grains',
    'fruit',
    'vegetables',
    'fats_and_condiments',
    'beverages',
    'generic',
  };

  static double _nutrient(
    Map<String, Object?> values,
    String key, {
    required double maximum,
  }) {
    final value = (values[key] as num?)?.toDouble();
    if (value == null || !value.isFinite || value < 0 || value > maximum) {
      throw const FormatException(BundledFoodCatalog._invalidCatalog);
    }
    return value;
  }
}
