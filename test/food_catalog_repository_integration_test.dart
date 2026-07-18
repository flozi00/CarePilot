import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/catalog/bundled_food_catalog.dart';
import 'package:carepilot/core/catalog/bundled_rxnorm_catalog.dart';
import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/substance_catalog.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'initialization retires legacy fixture rows, preserves meal links, and indexes bundled aliases',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      for (final id in _legacyFoodIds) {
        expect(
          database.foods[id]!['source'],
          FoodCatalogSources.retiredStarter,
          reason: 'legacy fixture rows must stay addressable for history only',
        );
      }
      expect(
        database.mealItems['legacy-meal-item']!['food_id'],
        'oats',
        reason: 'retiring a food must not rewrite an existing meal foreign key',
      );
      expect(database.foods.containsKey('oats'), isTrue);
      expect(
        await repository.foodsByIds(['water']),
        isEmpty,
        reason: 'retired foods must be unavailable during entry-time review',
      );

      expect(
        database.foods['usda-fndds-11360200']!['source'],
        FoodCatalogSources.starter,
      );
      expect(
        database.foods['usda-fndds-24122131']!['source'],
        FoodCatalogSources.starter,
      );

      final oatDrink = await repository.searchFoods('Hafermilch');
      expect(
        oatDrink.map((result) => result.food.id),
        contains('usda-fndds-11360200'),
      );
      final chickenBreast = await repository.searchFoods('Hähnchenbrust');
      expect(
        chickenBreast.map((result) => result.food.id),
        contains('usda-fndds-24122131'),
      );
      final genericFood = await repository.searchFoods('plantain raw');
      expect(
        genericFood.map((result) => result.food.id),
        contains('usda-fndds-71905000'),
        reason:
            'a generic FNDDS row outside the former curated subset must '
            'stay searchable from the local database',
      );
      expect(
        database.maximumFoodUpdateWhereArgumentCount,
        lessThanOrEqualTo(201),
        reason: 'catalog reconciliation must keep SQL statements portable',
      );
    },
  );

  test(
    'normalizes legacy-retired rows even when the catalog is already seeded',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.setStarterCatalogVersion(await _currentSeedMarker());
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      expect(
        database.foods['water']!['source'],
        FoodCatalogSources.retiredStarter,
      );
      expect(database.foods.containsKey('usda-fndds-11360200'), isFalse);
    },
  );

  test('rebuilds when a legacy seed marker has no content revision', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    database.setStarterCatalogVersion(
      '${BundledFoodCatalog.manifestId}/${BundledFoodCatalog.manifestVersion}',
    );
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    expect(database.foods.containsKey('usda-fndds-11360200'), isTrue);
  });

  test('retires removed starter rows in bounded update chunks', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    for (var index = 0; index < 1000; index++) {
      final food = _staleStarterFood(index);
      database.foods[food.id] = food.toMap();
    }
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    expect(
      database.foods['retired-starter-999']!['source'],
      FoodCatalogSources.retiredStarter,
    );
    expect(
      database.maximumFoodUpdateWhereArgumentCount,
      lessThanOrEqualTo(201),
      reason: 'catalog reconciliation must use bounded SQL variable chunks',
    );
  });

  test(
    'legacy catalog reseed persists English names and keeps them searchable after an update',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      const oatMilkId = 'usda-fndds-11360200';
      final catalog = BundledFoodCatalog.parse(
        await rootBundle.loadString(BundledFoodCatalog.assetPath),
      );
      final currentOatMilk = catalog.entries
          .singleWhere((entry) => entry.food.id == oatMilkId)
          .food;
      final v1Row = Map<String, Object?>.of(currentOatMilk.toMap());
      v1Row['metadata_json'] =
          '{"allergenTags":[],"traceTags":[],"ingredientAnalysisTags":[],"safetyCategories":[],"allergenDataAvailable":false,"allergenDataVersion":0,"servingSize":null,"servingQuantity":null,"nutriScoreGrade":null}';
      database.foods[oatMilkId] = v1Row;
      database.setStarterCatalogVersion(
        '${catalog.manifest.id}/2021-2023-2024-10-v1/'
        '${catalog.manifest.contentRevision}',
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final upgraded = Food.fromMap(database.foods[oatMilkId]!);
      expect(upgraded.englishDisplayName, 'Oat milk');

      // saveFood replaces the derived terms. The alternate display name must
      // survive that path instead of requiring a later full index rebuild.
      await repository.saveFood(upgraded);
      final matches = await repository.searchFoods('oat milk');
      expect(matches.map((result) => result.food.id), contains(oatMilkId));
    },
  );

  test(
    'downgrades cached legacy Open Food Facts allergen completeness',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.foods['legacy-open-food-facts'] = _legacyOpenFoodFactsFood()
          .toMap();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final cached = await repository.findFoodByBarcode('4000000000000');
      expect(cached, isNotNull);
      expect(cached!.allergenTags, contains('en:gluten'));
      expect(cached.traceTags, contains('en:soy'));
      expect(cached.allergenDataAvailable, isFalse);
      expect(cached.allergenDataVersion, 3);
      expect(cached.allergenDataExplicitlyReviewed, isFalse);
      expect(cached.allergenDataSourceArraysComplete, isFalse);
    },
  );

  test(
    'downgrades pre-review v2 Open Food Facts cache after a prior migration',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.foods['current-open-food-facts'] = _currentOpenFoodFactsFood()
          .toMap();
      database._settings['open_food_facts_allergen_metadata_migration_version'] =
          '3';
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final cached = await repository.findFoodByBarcode('4000000000001');
      expect(cached, isNotNull);
      expect(cached!.allergenDataAvailable, isFalse);
      expect(cached.allergenDataVersion, 3);
      expect(cached.allergenDataExplicitlyReviewed, isFalse);
    },
  );

  test('normalizes malformed legacy Open Food Facts metadata', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final malformed = _legacyOpenFoodFactsFood().toMap()
      ..['id'] = 'malformed-open-food-facts'
      ..['barcode'] = '4000000000002'
      ..['metadata_json'] = '{not-json';
    database.foods['malformed-open-food-facts'] = malformed;
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    final cached = await repository.findFoodByBarcode('4000000000002');
    expect(cached, isNotNull);
    expect(cached!.allergenTags, isEmpty);
    expect(cached.traceTags, isEmpty);
    expect(cached.allergenDataAvailable, isFalse);
    expect(cached.allergenDataVersion, 3);
    expect(cached.allergenDataExplicitlyReviewed, isFalse);
    expect(cached.allergenDataSourceArraysComplete, isFalse);
  });

  test(
    'rejects a forged complete-allergen record before it reaches storage',
    () async {
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(_CatalogDatabase.withLegacyFixture()),
      );

      await expectLater(
        repository.saveFood(
          const Food(
            id: 'forged-allergen-food',
            name: 'Forged food',
            energyKcal: 1,
            proteinG: 1,
            carbsG: 1,
            fatG: 1,
            fiberG: 1,
            confidence: DataConfidence.community,
            source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
            allergenTags: ['en:unmapped-allergen'],
            allergenDataAvailable: true,
            allergenDataVersion: FoodAllergenMetadata.currentVersion,
            allergenDataExplicitlyReviewed: true,
            allergenDataSourceArraysComplete: true,
          ),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'seeds, ranks, reseeds, and restores the local RxNorm identity catalog safely',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final abacavir = database._substances['rxnorm:190521'];
      expect(abacavir, isNotNull);
      expect(abacavir!['source'], BundledRxNormCatalog.sourceId);
      expect(abacavir['atc_code'], isNull);
      expect(abacavir['class_flags_json'], '[]');
      expect(SubstanceCatalog.resolve('abacavir'), isNull);

      final abacavirResult = (await repository.searchSubstances(
        'abacavir',
      )).singleWhere((result) => result.id == 'rxnorm:190521');
      expect(abacavirResult.canonicalName, 'abacavir');
      expect(abacavirResult.atcCode, isNull);
      expect(abacavirResult.classFlags, isEmpty);
      expect(abacavirResult.isCarePilotCurated, isFalse);
      expect(abacavirResult.isBundledRxNormIdentity, isTrue);

      final tokenResults = await repository.searchSubstances('hydrochloride');
      expect(tokenResults, isNotEmpty);
      expect(tokenResults.first.matchedAlias, contains('hydrochloride'));
      expect(
        (await repository.searchSubstances(
          'epinephrine hydrochloride',
        )).map((result) => result.id),
        contains('rxnorm:362'),
      );

      database._substances['unreviewed-zoloft'] = {
        'id': 'unreviewed-zoloft',
        'canonical_name': 'zoloft',
        'normalized_name': 'zoloft',
        'atc_code': 'unreviewed-atc',
        'class_flags_json': '["unreviewed"]',
        'source': 'unreviewed source',
        'updated_at': DateTime.utc(2026).toIso8601String(),
      };
      database._substanceAliases['unreviewed-zoloft'] = {
        (display: 'zoloft', normalized: 'zoloft'),
      };
      final curatedAlias = await repository.searchSubstances('zoloft');
      expect(curatedAlias.first.id, 'sertraline');
      expect(curatedAlias.first.isCarePilotCurated, isTrue);
      final unreviewedAlias = curatedAlias.singleWhere(
        (result) => result.id == 'unreviewed-zoloft',
      );
      expect(unreviewedAlias.atcCode, isNull);
      expect(unreviewedAlias.classFlags, isEmpty);
      expect(unreviewedAlias.isCarePilotCurated, isFalse);
      expect(unreviewedAlias.isBundledRxNormIdentity, isFalse);

      final seededCount = database.substanceInsertCount;
      await repository.initialize();
      expect(
        database.substanceInsertCount,
        seededCount,
        reason: 'a matching device-local marker must avoid a second seed',
      );

      database._substances['rxnorm:obsolete'] = {
        'id': 'rxnorm:obsolete',
        'canonical_name': 'obsolete identity',
        'normalized_name': 'obsolete identity',
        'atc_code': null,
        'class_flags_json': '[]',
        'source': BundledRxNormCatalog.sourceId,
        'updated_at': DateTime.utc(2026).toIso8601String(),
      };
      database._substanceAliases['rxnorm:obsolete'] = {
        (display: 'obsolete identity', normalized: 'obsolete'),
      };
      database._settings['rxnorm_identity_catalog_version'] = 'obsolete';
      await repository.initialize();
      expect(database._substances.containsKey('rxnorm:obsolete'), isFalse);
      expect(
        database._substanceAliases.containsKey('rxnorm:obsolete'),
        isFalse,
      );

      final exported = await repository.exportAll();
      expect(exported.containsKey('substances'), isFalse);
      expect(
        exported['settings']!.map((row) => row['key']),
        isNot(contains('rxnorm_identity_catalog_version')),
      );

      database._substances['rxnorm:restore-stale'] = {
        'id': 'rxnorm:restore-stale',
        'canonical_name': 'restore stale',
        'normalized_name': 'restore stale',
        'atc_code': null,
        'class_flags_json': '[]',
        'source': BundledRxNormCatalog.sourceId,
        'updated_at': DateTime.utc(2026).toIso8601String(),
      };
      database._substanceAliases['rxnorm:restore-stale'] = {
        (display: 'restore stale', normalized: 'restore'),
      };
      await repository.importAll(const {});
      expect(database._substances.containsKey('rxnorm:restore-stale'), isFalse);
      expect(
        database._substances['rxnorm:190521']!['source'],
        BundledRxNormCatalog.sourceId,
      );
      expect(database._settings['rxnorm_identity_catalog_version'], isNotNull);
    },
  );

  test('keeps a foreign RxNorm-ID collision untouched and unaliased', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    database._substances['rxnorm:190521'] = {
      'id': 'rxnorm:190521',
      'canonical_name': 'foreign record',
      'normalized_name': 'foreign record',
      'atc_code': 'FOREIGN',
      'class_flags_json': '["foreign"]',
      'source': 'foreign source',
      'updated_at': DateTime.utc(2026).toIso8601String(),
    };
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    expect(database._substances['rxnorm:190521']!['source'], 'foreign source');
    expect(database._substanceAliases['rxnorm:190521'], isNull);
  });
}

Future<String> _currentSeedMarker() async {
  final catalog = BundledFoodCatalog.parse(
    await rootBundle.loadString(BundledFoodCatalog.assetPath),
  );
  return '${catalog.manifest.id}/${catalog.manifest.version}/'
      '${catalog.manifest.contentRevision}';
}

const _legacyFoodIds = <String>[
  'lentils-cooked',
  'plain-yogurt',
  'wholegrain-bread',
  'broccoli-cooked',
  'oats',
  'water',
];

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;

  @override
  Future<void> open() async {}

  @override
  Future<void> backfillMealFoodSnapshots() async {}
}

/// Narrow in-memory fake for the repository's catalog initialization path.
/// It models just the tables and SQL predicates that initialization and local
/// food lookup use; it is not a general SQL implementation.
class _CatalogDatabase extends Fake implements Database {
  _CatalogDatabase.withLegacyFixture() {
    for (final food in _legacyFixtureFoods) {
      foods[food.id] = food.toMap();
    }
    // Models a backup created while the short-lived intermediate retirement
    // marker was in use. Initialization must normalize it before catalog
    // browse, search, favorite, recent, or barcode queries can expose it.
    foods['water']!['source'] = FoodCatalogSources.legacyRetiredStarter;
    mealItems['legacy-meal-item'] = {
      'id': 'legacy-meal-item',
      'meal_id': 'legacy-meal',
      'food_id': 'oats',
      'grams': 50.0,
      'food_snapshot_json': '{}',
    };
  }

  final foods = <String, Map<String, Object?>>{};
  final mealItems = <String, Map<String, Object?>>{};
  final _settings = <String, String>{};
  final _foodSearchTerms = <String, Set<({String kind, String term})>>{};
  final _foodPreferences = <String, Map<String, Object?>>{};
  final _substances = <String, Map<String, Object?>>{};
  final _substanceAliases =
      <String, Set<({String display, String normalized})>>{};
  var substanceInsertCount = 0;
  var maximumFoodUpdateWhereArgumentCount = 0;

  void setStarterCatalogVersion(String value) {
    _settings['starter_food_catalog_version'] = value;
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => action(_CatalogTransaction(this));

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => _query(table, where: where, whereArgs: whereArgs);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _insert(table, values, conflictAlgorithm: conflictAlgorithm);

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _update(table, values, where: where, whereArgs: whereArgs);

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _delete(table, where: where, whereArgs: whereArgs);

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {}

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    if (sql.contains('JOIN food_search_terms st')) {
      return _searchFoods(arguments!);
    }
    if (sql.contains('JOIN substance_aliases sa')) {
      return _searchSubstances(arguments!);
    }
    if (sql.startsWith('SELECT COUNT(*) AS count FROM ')) {
      final table = sql.substring('SELECT COUNT(*) AS count FROM '.length);
      return Future.value([
        {
          'count': switch (table) {
            'foods' => foods.length,
            'food_preferences' => _foodPreferences.length,
            _ => 0,
          },
        },
      ]);
    }
    if (sql.startsWith('PRAGMA ')) return Future.value(const []);
    throw UnsupportedError('Unexpected raw query: $sql');
  }

  Future<List<Map<String, Object?>>> _query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'settings':
        if (where == null) {
          return _settings.entries
              .map((entry) => {'key': entry.key, 'value': entry.value})
              .toList(growable: false);
        }
        if (where.startsWith('key NOT IN')) {
          final excluded = whereArgs?.whereType<String>().toSet() ?? const {};
          return _settings.entries
              .where((entry) => !excluded.contains(entry.key))
              .map((entry) => {'key': entry.key, 'value': entry.value})
              .toList(growable: false);
        }
        if (where.startsWith('key IN')) {
          final included = whereArgs?.whereType<String>().toSet() ?? const {};
          return _settings.entries
              .where((entry) => included.contains(entry.key))
              .map((entry) => {'key': entry.key, 'value': entry.value})
              .toList(growable: false);
        }
        final key = whereArgs?.single;
        if (key is! String || !_settings.containsKey(key)) return const [];
        return [
          {'key': key, 'value': _settings[key]!},
        ];
      case 'foods':
        final rows = foods.values.where((row) {
          if (where == null) return true;
          if (where.startsWith('id IN')) {
            if (where.contains('source NOT IN')) {
              final ids = whereArgs!.sublist(0, whereArgs.length - 2);
              final retiredSources = whereArgs.sublist(whereArgs.length - 2);
              return ids.contains(row['id']) &&
                  !retiredSources.contains(row['source']);
            }
            return whereArgs!.contains(row['id']);
          }
          if (where == 'source = ?') {
            return row['source'] == whereArgs!.single;
          }
          if (where.startsWith('source IN')) {
            return whereArgs!.contains(row['source']);
          }
          if (where.contains('id = ?')) return row['id'] == whereArgs!.single;
          if (where.contains('barcode = ?')) {
            return row['barcode'] == whereArgs!.first;
          }
          throw UnsupportedError('Unexpected foods predicate: $where');
        });
        return _copyRows(rows);
      case 'food_preferences':
        final id = whereArgs?.single;
        final row = id is String ? _foodPreferences[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'substances':
        final rows = _substances.values.where((row) {
          if (where == null) return true;
          if (where.startsWith('id IN')) {
            return whereArgs!.contains(row['id']);
          }
          if (where.contains('source = ?')) {
            return row['source'] == whereArgs!.single;
          }
          if (where.contains('id = ?')) {
            return row['id'] == whereArgs!.single;
          }
          throw UnsupportedError('Unexpected substances predicate: $where');
        });
        return _copyRows(rows);
      case 'substance_aliases':
        final id = whereArgs?.single;
        if (id is! String) return const [];
        return [
          for (final alias in _substanceAliases[id] ?? const {})
            {
              'substance_id': id,
              'normalized_alias': alias.normalized,
              'display_alias': alias.display,
            },
        ];
      default:
        return const [];
    }
  }

  Future<int> _insert(
    String table,
    Map<String, Object?> values, {
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    switch (table) {
      case 'settings':
        _settings[values['key']! as String] = values['value']! as String;
        break;
      case 'foods':
        final id = values['id']! as String;
        if (conflictAlgorithm == ConflictAlgorithm.ignore &&
            foods.containsKey(id)) {
          return 0;
        }
        foods[id] = Map<String, Object?>.of(values);
        break;
      case 'food_search_terms':
        final id = values['food_id']! as String;
        _foodSearchTerms.putIfAbsent(id, () => {}).add((
          kind: values['term_kind']! as String,
          term: values['normalized_term']! as String,
        ));
        break;
      case 'food_preferences':
        _foodPreferences[values['food_id']! as String] =
            Map<String, Object?>.of(values);
        break;
      case 'substances':
        _substances[values['id']! as String] = Map<String, Object?>.of(values);
        substanceInsertCount++;
        break;
      case 'substance_aliases':
        final id = values['substance_id']! as String;
        _substanceAliases.putIfAbsent(id, () => {}).add((
          normalized: values['normalized_alias']! as String,
          display: values['display_alias']! as String,
        ));
        break;
      case 'audit_events':
        break;
      default:
        break;
    }
    return 1;
  }

  Future<int> _update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    if (table == 'foods') {
      if ((whereArgs?.length ?? 0) > maximumFoodUpdateWhereArgumentCount) {
        maximumFoodUpdateWhereArgumentCount = whereArgs!.length;
      }
      final rows = foods.values.where((row) {
        if (where == 'id = ?') return row['id'] == whereArgs!.single;
        if (where == 'source = ?') {
          return row['source'] == whereArgs!.single;
        }
        if (where != null && where.startsWith('source = ? AND id IN')) {
          return row['source'] == whereArgs!.first &&
              whereArgs.skip(1).contains(row['id']);
        }
        if (where != null && where.startsWith('source = ? AND id NOT IN')) {
          return row['source'] == whereArgs!.first &&
              !whereArgs.skip(1).contains(row['id']);
        }
        throw UnsupportedError('Unexpected foods update predicate: $where');
      });
      for (final row in rows) {
        row.addAll(values);
      }
      return 1;
    }
    if (table == 'food_preferences') {
      final row = _foodPreferences[whereArgs!.single as String];
      row?.addAll(values);
      return row == null ? 0 : 1;
    }
    if (table == 'substances') {
      final id = whereArgs!.first as String;
      final row = _substances[id];
      if (row == null) return 0;
      if (where != null &&
          where.contains('source = ?') &&
          row['source'] != whereArgs.last) {
        return 0;
      }
      row.addAll(values);
      return 1;
    }
    return 0;
  }

  Future<int> _delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'food_search_terms':
        if (whereArgs == null) {
          _foodSearchTerms.clear();
        } else {
          _foodSearchTerms.remove(whereArgs.single);
        }
        break;
      case 'settings':
        if (whereArgs == null) {
          _settings.clear();
        } else {
          _settings.remove(whereArgs.single);
        }
        break;
      case 'substance_aliases':
        if (whereArgs == null) {
          _substanceAliases.clear();
        } else {
          _substanceAliases.remove(whereArgs.single);
        }
        break;
      case 'substances':
        final rows = _substances.entries
            .where((entry) {
              if (where == null) return true;
              if (where.contains('source = ?')) {
                return entry.value['source'] == whereArgs!.single;
              }
              if (where.contains('id = ?')) {
                return entry.key == whereArgs!.single;
              }
              throw UnsupportedError('Unexpected substances delete: $where');
            })
            .map((entry) => entry.key)
            .toList(growable: false);
        for (final id in rows) {
          _substances.remove(id);
          _substanceAliases.remove(id);
        }
        break;
      case 'foods':
        if (where == null) {
          foods.clear();
        }
        break;
      case 'food_preferences':
        if (where == null) _foodPreferences.clear();
        break;
      case 'meal_items':
        if (where == null) mealItems.clear();
        break;
      default:
        break;
    }
    return 1;
  }

  Future<List<Map<String, Object?>>> _searchFoods(
    List<Object?> arguments,
  ) async {
    final normalized = arguments.first as String;
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    final rows = <Map<String, Object?>>[];
    for (final row in foods.values) {
      if (row['source'] == FoodCatalogSources.retiredStarter) continue;
      final terms = _foodSearchTerms[row['id']] ?? const {};
      if (!plan.hasTokenCoverage(terms.map((term) => term.term))) continue;
      final fullTerms = terms.where((term) => term.kind != 'token');
      final matchRank = fullTerms.any((term) => term.term == normalized)
          ? 3
          : fullTerms.any((term) => term.term.startsWith(normalized))
          ? 2
          : 1;
      final preference = _foodPreferences[row['id']] ?? const {};
      rows.add({
        ...row,
        'pref_is_favorite': preference['is_favorite'] ?? 0,
        'pref_last_used_at': preference['last_used_at'],
        'pref_use_count': preference['use_count'] ?? 0,
        'pref_last_amount': preference['last_amount'],
        'match_rank': matchRank,
      });
    }
    return rows;
  }

  Future<List<Map<String, Object?>>> _searchSubstances(
    List<Object?> arguments,
  ) async {
    final normalized = arguments.first as String;
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    final rows = <Map<String, Object?>>[];
    for (final row in _substances.values) {
      final id = row['id'];
      if (id is! String) continue;
      final aliases = _substanceAliases[id] ?? const {};
      if (!plan.hasTokenCoverage(aliases.map((alias) => alias.normalized))) {
        continue;
      }
      final exactAliases =
          aliases
              .where((alias) => alias.normalized == normalized)
              .map((alias) => alias.display)
              .toList(growable: false)
            ..sort();
      final prefixAliases =
          aliases
              .where((alias) => alias.normalized.startsWith(normalized))
              .map((alias) => alias.display)
              .toList(growable: false)
            ..sort();
      final displayAliases =
          aliases.map((alias) => alias.display).toList(growable: false)..sort();
      final matchRank = exactAliases.isNotEmpty
          ? 3
          : prefixAliases.isNotEmpty
          ? 2
          : 1;
      rows.add({
        ...row,
        'exact_alias': exactAliases.firstOrNull,
        'prefix_alias': prefixAliases.firstOrNull,
        'token_alias': displayAliases.firstOrNull,
        'match_rank': matchRank,
        'curated_rank': row['source'] == 'CarePilot curated starter catalog'
            ? 1
            : 0,
      });
    }
    rows.sort((left, right) {
      final rank = (right['match_rank'] as int).compareTo(
        left['match_rank'] as int,
      );
      if (rank != 0) return rank;
      final curated = (right['curated_rank'] as int).compareTo(
        left['curated_rank'] as int,
      );
      if (curated != 0) return curated;
      final name = (left['canonical_name'] as String).compareTo(
        right['canonical_name'] as String,
      );
      if (name != 0) return name;
      return (left['id'] as String).compareTo(right['id'] as String);
    });
    final limit = arguments.last as int;
    return rows.take(limit).toList(growable: false);
  }

  List<Map<String, Object?>> _copyRows(Iterable<Map<String, Object?>> rows) =>
      rows.map(Map<String, Object?>.of).toList(growable: false);
}

class _CatalogTransaction extends Fake implements Transaction {
  _CatalogTransaction(this._database);

  final _CatalogDatabase _database;

  @override
  Database get database => _database;

  @override
  Batch batch() => _CatalogBatch(_database);

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => _database._query(table, where: where, whereArgs: whereArgs);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database._insert(table, values, conflictAlgorithm: conflictAlgorithm);

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database._update(table, values, where: where, whereArgs: whereArgs);

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _database._delete(table, where: where, whereArgs: whereArgs);

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) => _database.rawQuery(sql, arguments);

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) =>
      _database.execute(sql, arguments);
}

class _CatalogBatch extends Fake implements Batch {
  _CatalogBatch(this._database);

  final _CatalogDatabase _database;
  final _operations = <Future<void> Function()>[];

  @override
  int get length => _operations.length;

  @override
  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final copy = Map<String, Object?>.of(values);
    _operations.add(() async {
      await _database._insert(
        table,
        copy,
        conflictAlgorithm: conflictAlgorithm,
      );
    });
  }

  @override
  void update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final copy = Map<String, Object?>.of(values);
    _operations.add(() async {
      await _database._update(table, copy, where: where, whereArgs: whereArgs);
    });
  }

  @override
  Future<List<Object?>> commit({
    bool? exclusive,
    bool? noResult,
    bool? continueOnError,
  }) async {
    for (final operation in _operations) {
      await operation();
    }
    return const [];
  }
}

final _legacyFixtureFoods = <Food>[
  _legacyFood('lentils-cooked', 'Linsen, gekocht', 116, 9, 20.1, 0.4, 7.9),
  _legacyFood('plain-yogurt', 'Naturjoghurt', 61, 3.5, 4.7, 3.3, 0),
  _legacyFood('wholegrain-bread', 'Vollkornbrot', 247, 8.5, 41, 3.3, 7),
  _legacyFood('broccoli-cooked', 'Brokkoli, gegart', 35, 2.4, 7.2, 0.4, 3.3),
  _legacyFood('oats', 'Haferflocken', 372, 13.5, 58.7, 7, 10),
  _legacyFood('water', 'Wasser', 0, 0, 0, 0, 0),
];

Food _legacyFood(
  String id,
  String name,
  double energyKcal,
  double proteinG,
  double carbsG,
  double fatG,
  double fiberG,
) => Food(
  id: id,
  name: name,
  energyKcal: energyKcal,
  proteinG: proteinG,
  carbsG: carbsG,
  fatG: fatG,
  fiberG: fiberG,
  confidence: DataConfidence.generic,
  source: FoodCatalogSources.legacyStarter,
);

Food _staleStarterFood(int index) => Food(
  id: 'retired-starter-$index',
  name: 'Entfernte Katalogzeile $index',
  energyKcal: 0,
  proteinG: 0,
  carbsG: 0,
  fatG: 0,
  fiberG: 0,
  confidence: DataConfidence.generic,
  source: FoodCatalogSources.starter,
);

Food _legacyOpenFoodFactsFood() => const Food(
  id: 'legacy-open-food-facts',
  name: 'Legacy product',
  barcode: '4000000000000',
  energyKcal: 100,
  proteinG: 1,
  carbsG: 10,
  fatG: 2,
  fiberG: 1,
  confidence: DataConfidence.community,
  source: 'Open Food Facts API v3',
  allergenTags: ['en:gluten'],
  traceTags: ['en:soy'],
  allergenDataAvailable: true,
);

Food _currentOpenFoodFactsFood() => const Food(
  id: 'current-open-food-facts',
  name: 'Current product',
  barcode: '4000000000001',
  energyKcal: 100,
  proteinG: 1,
  carbsG: 10,
  fatG: 2,
  fiberG: 1,
  confidence: DataConfidence.community,
  source: 'Open Food Facts API v3',
  allergenTags: ['en:gluten'],
  traceTags: [],
  allergenDataAvailable: true,
  allergenDataVersion: 2,
);
