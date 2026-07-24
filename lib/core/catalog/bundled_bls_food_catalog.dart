import 'dart:convert';

import '../domain/models.dart';
import 'catalog_content_revision.dart';
import 'catalog_text.dart';
import 'food_catalog_source.dart';

/// Strict loader for the offline German BLS 4.0 food-composition catalog.
class BundledBlsFoodCatalog {
  const BundledBlsFoodCatalog._({
    required this.manifest,
    required this.entries,
  });

  static const assetPath = 'assets/data/bls_food_catalog.json';
  static const manifestId = 'carepilot-mri-bls4-generic-foods';
  static const manifestVersion = '4.0-2025-v1';
  static const schemaVersion = 1;
  static const sourceName = 'Max Rubner-Institut — Bundeslebensmittelschlüssel';
  static const sourceRelease = 'BLS 4.0 (2025)';
  static const sourceUrl = 'https://blsdb.de/download';
  static const license = 'CC-BY-4.0';
  static const sourceWorkbookSha256 =
      '524bbefe25b691f5cb3de7a9f3e27fa2967aebfeabf217d99414ba7806e78c60';
  static const generatorInputSha256 =
      '3c135ad747133ed3f2e37c83ee8e469827f893cf4710a9ce9fcd216dc2f899a2';
  static const generatedBy = 'tool/generate_bls_food_catalog.dart';
  static const selectionPolicy =
      'Pinned BLS 4.0 foods with German and English source names and complete '
      'core nutrients; excludes infant, medical, enteral, supplement, and '
      'meal-replacement records. Optional supported micronutrients are kept '
      'only when the source reports a numeric value. No barcode, allergen, '
      'ingredient, or clinical safety inference is added.';
  static const minimumFoodCount = 6000;
  static const maximumFoodCount = 7500;
  static const _invalidCatalog = 'Invalid bundled BLS food catalog';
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
    'workbookSha256',
    'generatorInputSha256',
  };
  static const _entryKeys = <String>{
    'id',
    'blsCode',
    'nameDe',
    'nameEn',
    'per100',
    'micronutrients',
  };
  static const _nutrientKeys = <String>{
    'energyKcal',
    'proteinG',
    'carbsG',
    'fatG',
    'fiberG',
  };
  static const _micronutrientMaximums = <NutrientType, double>{
    NutrientType.calcium: 100000,
    NutrientType.magnesium: 100000,
    NutrientType.iron: 100000,
    NutrientType.potassium: 100000,
    NutrientType.zinc: 100000,
    NutrientType.sodium: 100000,
    NutrientType.vitaminC: 100000,
    NutrientType.vitaminD: 100000,
    NutrientType.vitaminB12: 100000,
    NutrientType.folate: 100000,
    NutrientType.omega3: 100,
  };
  static final _blockedSelectionPolicyText = RegExp(
    r'(?:\b(?:baby|toddler|infant|formula|human milk|medical|enteral|'
    r'supplement|meal(?:[- ]replacement| bar))\b|'
    r'(?:säugling|saeugling|kleinkind|babynahrung|milchnahrung|'
    r'anfangsnahrung|folgemilch|muttermilch|medizinisch|enteral|'
    r'nahrungsergänzung|nahrungsergaenzung|ergänzungsmittel|'
    r'ergaenzungsmittel|mahlzeitenersatz|mahlzeit(?:en)?ersatz))',
    caseSensitive: false,
  );

  final BundledBlsFoodCatalogManifest manifest;
  final List<BundledBlsFoodCatalogEntry> entries;

  factory BundledBlsFoodCatalog.parse(String encoded) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) throw const FormatException(_invalidCatalog);
      final root = Map<Object?, Object?>.from(decoded);
      if (!_hasExactKeys(root, _rootKeys) ||
          root['manifest'] is! Map ||
          root['foods'] is! List) {
        throw const FormatException(_invalidCatalog);
      }
      final manifest = BundledBlsFoodCatalogManifest._fromJson(
        Map<String, Object?>.from(root['manifest'] as Map),
      );
      final rawFoods = root['foods'] as List;
      if (rawFoods.length != manifest.foodCount ||
          rawFoods.length < minimumFoodCount ||
          rawFoods.length > maximumFoodCount ||
          catalogContentRevision(rawFoods) != manifest.contentRevision) {
        throw const FormatException(_invalidCatalog);
      }

      final ids = <String>{};
      final blsCodes = <String>{};
      final entries = <BundledBlsFoodCatalogEntry>[];
      for (final rawFood in rawFoods) {
        if (rawFood is! Map) throw const FormatException(_invalidCatalog);
        final entry = BundledBlsFoodCatalogEntry._fromJson(
          Map<String, Object?>.from(rawFood),
        );
        if (!ids.add(entry.food.id) || !blsCodes.add(entry.blsCode)) {
          throw const FormatException(_invalidCatalog);
        }
        entries.add(entry);
      }
      return BundledBlsFoodCatalog._(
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
}

class BundledBlsFoodCatalogManifest {
  const BundledBlsFoodCatalogManifest._({
    required this.id,
    required this.schemaVersion,
    required this.version,
    required this.foodCount,
    required this.sourceName,
    required this.sourceRelease,
    required this.sourceUrl,
    required this.license,
    required this.sourceWorkbookSha256,
    required this.generatorInputSha256,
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
  final String sourceWorkbookSha256;
  final String generatorInputSha256;
  final String selectionPolicy;
  final String generatedBy;
  final String contentRevision;

  factory BundledBlsFoodCatalogManifest._fromJson(Map<String, Object?> json) {
    final source = json['source'];
    if (!BundledBlsFoodCatalog._hasExactKeys(
          Map<Object?, Object?>.from(json),
          BundledBlsFoodCatalog._manifestKeys,
        ) ||
        json['id'] != BundledBlsFoodCatalog.manifestId ||
        json['schemaVersion'] != BundledBlsFoodCatalog.schemaVersion ||
        json['version'] != BundledBlsFoodCatalog.manifestVersion ||
        json['foodCount'] is! int ||
        source is! Map ||
        json['selectionPolicy'] != BundledBlsFoodCatalog.selectionPolicy ||
        json['generatedBy'] != BundledBlsFoodCatalog.generatedBy ||
        json['contentRevision'] is! String ||
        !RegExp(
          r'^[a-f0-9]{16}$',
        ).hasMatch(json['contentRevision']! as String)) {
      throw const FormatException(BundledBlsFoodCatalog._invalidCatalog);
    }
    final sourceMap = Map<String, Object?>.from(source);
    if (!BundledBlsFoodCatalog._hasExactKeys(
          Map<Object?, Object?>.from(sourceMap),
          BundledBlsFoodCatalog._sourceKeys,
        ) ||
        sourceMap['name'] != BundledBlsFoodCatalog.sourceName ||
        sourceMap['release'] != BundledBlsFoodCatalog.sourceRelease ||
        sourceMap['url'] != BundledBlsFoodCatalog.sourceUrl ||
        sourceMap['license'] != BundledBlsFoodCatalog.license ||
        sourceMap['workbookSha256'] !=
            BundledBlsFoodCatalog.sourceWorkbookSha256 ||
        sourceMap['generatorInputSha256'] !=
            BundledBlsFoodCatalog.generatorInputSha256) {
      throw const FormatException(BundledBlsFoodCatalog._invalidCatalog);
    }
    return BundledBlsFoodCatalogManifest._(
      id: json['id']! as String,
      schemaVersion: json['schemaVersion']! as int,
      version: json['version']! as String,
      foodCount: json['foodCount']! as int,
      sourceName: sourceMap['name']! as String,
      sourceRelease: sourceMap['release']! as String,
      sourceUrl: sourceMap['url']! as String,
      license: sourceMap['license']! as String,
      sourceWorkbookSha256: sourceMap['workbookSha256']! as String,
      generatorInputSha256: sourceMap['generatorInputSha256']! as String,
      selectionPolicy: json['selectionPolicy']! as String,
      generatedBy: json['generatedBy']! as String,
      contentRevision: json['contentRevision']! as String,
    );
  }
}

class BundledBlsFoodCatalogEntry {
  const BundledBlsFoodCatalogEntry._({
    required this.food,
    required this.blsCode,
    required this.nameEn,
  });

  final Food food;
  final String blsCode;
  final String nameEn;

  List<String> get searchAliases => List.unmodifiable({nameEn});

  factory BundledBlsFoodCatalogEntry._fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final blsCode = json['blsCode'];
    final nameDe = json['nameDe'];
    final nameEn = json['nameEn'];
    final per100 = json['per100'];
    final rawMicronutrients = json['micronutrients'];
    if (!BundledBlsFoodCatalog._hasExactKeys(
          Map<Object?, Object?>.from(json),
          BundledBlsFoodCatalog._entryKeys,
        ) ||
        id is! String ||
        blsCode is! String ||
        nameDe is! String ||
        nameEn is! String ||
        per100 is! Map ||
        rawMicronutrients is! Map ||
        !RegExp(r'^[A-Z][A-Z0-9]{6}$').hasMatch(blsCode) ||
        id != 'bls4-${blsCode.toLowerCase()}' ||
        BundledBlsFoodCatalog._blockedSelectionPolicyText.hasMatch(nameDe) ||
        BundledBlsFoodCatalog._blockedSelectionPolicyText.hasMatch(nameEn)) {
      throw const FormatException(BundledBlsFoodCatalog._invalidCatalog);
    }
    try {
      final validatedNameDe = CatalogText.requireDisplayText(
        nameDe,
        field: 'blsNameDe',
        maximum: 200,
      );
      final validatedNameEn = CatalogText.requireDisplayText(
        nameEn,
        field: 'blsNameEn',
        maximum: 200,
      );
      final nutrients = Map<String, Object?>.from(per100);
      if (!BundledBlsFoodCatalog._hasExactKeys(
        Map<Object?, Object?>.from(nutrients),
        BundledBlsFoodCatalog._nutrientKeys,
      )) {
        throw ArgumentError('invalid BLS core nutrients');
      }
      final micronutrients = <NutrientType, double>{};
      for (final entry in rawMicronutrients.entries) {
        if (entry.key is! String || entry.value is! num) {
          throw ArgumentError('invalid BLS micronutrient');
        }
        final type = NutrientType.values
            .where((candidate) => candidate.name == entry.key)
            .firstOrNull;
        final maximum = BundledBlsFoodCatalog._micronutrientMaximums[type];
        final amount = (entry.value! as num).toDouble();
        if (type == null ||
            maximum == null ||
            !amount.isFinite ||
            amount < 0 ||
            amount > maximum) {
          throw ArgumentError('invalid BLS micronutrient');
        }
        micronutrients[type] = amount;
      }
      return BundledBlsFoodCatalogEntry._(
        food: Food(
          id: CatalogText.requireIdentifier(id, field: 'foodId'),
          name: validatedNameDe,
          englishDisplayName: validatedNameEn,
          energyKcal: _nutrient(nutrients, 'energyKcal', maximum: 1000),
          proteinG: _nutrient(nutrients, 'proteinG', maximum: 100),
          carbsG: _nutrient(nutrients, 'carbsG', maximum: 100),
          fatG: _nutrient(nutrients, 'fatG', maximum: 100),
          fiberG: _nutrient(nutrients, 'fiberG', maximum: 100),
          micronutrients: Map.unmodifiable(micronutrients),
          confidence: DataConfidence.generic,
          source: FoodCatalogSources.bls4,
        ),
        blsCode: blsCode,
        nameEn: validatedNameEn,
      );
    } on ArgumentError {
      throw const FormatException(BundledBlsFoodCatalog._invalidCatalog);
    }
  }

  static double _nutrient(
    Map<String, Object?> values,
    String key, {
    required double maximum,
  }) {
    final value = values[key];
    if (value is! num) throw ArgumentError('missing BLS nutrient');
    final amount = value.toDouble();
    if (!amount.isFinite || amount < 0 || amount > maximum) {
      throw ArgumentError('invalid BLS nutrient');
    }
    return amount;
  }
}
