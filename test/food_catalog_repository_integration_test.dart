import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/catalog/bundled_food_catalog.dart';
import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:carepilot/core/domain/models.dart';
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
      final chickenBreast = await repository.searchFoods('chicken breast');
      expect(
        chickenBreast.map((result) => result.food.id),
        contains('usda-fndds-24122131'),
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

  test(
    'v1-to-v2 reseed persists English names and keeps them searchable after an update',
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
      expect(cached.allergenDataAvailable, isFalse);
      expect(cached.allergenDataVersion, 2);
    },
  );

  test(
    'keeps strict-version cached Open Food Facts allergen completeness',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.foods['current-open-food-facts'] = _currentOpenFoodFactsFood()
          .toMap();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final cached = await repository.findFoodByBarcode('4000000000001');
      expect(cached, isNotNull);
      expect(cached!.allergenDataAvailable, isTrue);
      expect(cached.allergenDataVersion, 2);
    },
  );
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
    throw UnsupportedError('Unexpected raw query: $sql');
  }

  Future<List<Map<String, Object?>>> _query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'settings':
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
        throw UnsupportedError('Unexpected query of $table');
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
        throw UnsupportedError('Unexpected insert into $table');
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
      final rows = foods.values.where((row) {
        if (where == 'id = ?') return row['id'] == whereArgs!.single;
        if (where == 'source = ?') {
          return row['source'] == whereArgs!.single;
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
      final row = _substances[whereArgs!.single as String];
      row?.addAll(values);
      return row == null ? 0 : 1;
    }
    throw UnsupportedError('Unexpected update of $table');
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
        _settings.remove(whereArgs!.single);
        break;
      case 'substance_aliases':
        _substanceAliases.remove(whereArgs!.single);
        break;
      default:
        throw UnsupportedError('Unexpected delete from $table');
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
  allergenDataAvailable: true,
  allergenDataVersion: 2,
);
