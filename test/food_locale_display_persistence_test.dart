import 'dart:convert';

import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'repository rejects an oversized English display name before a write',
    () async {
      final database = _MealHistoryDatabase(
        currentFood: _food(),
        snapshotJson: '{}',
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final food = _food(englishDisplayName: 'x' * 201);

      await expectLater(repository.saveFood(food), throwsArgumentError);
      expect(database.transactionCalls, isZero);
    },
  );

  test(
    'meal history enriches a legacy snapshot with current English metadata',
    () async {
      final historical = _food(
        name: 'Historisches Vollkornbrot',
        energyKcal: 240,
      );
      final current = _food(
        name: 'Aktuelles Vollkornbrot',
        energyKcal: 250,
        englishDisplayName: 'Whole-grain bread',
      );
      final snapshotJson = _legacySnapshotWithoutEnglishDisplayName(historical);
      final database = _MealHistoryDatabase(
        currentFood: current,
        snapshotJson: snapshotJson,
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final meals = await repository.listMeals(
        DateTime.utc(2026, 7, 18),
        DateTime.utc(2026, 7, 19),
      );

      final restored = meals.single.items.single.food;
      expect(restored.name, historical.name);
      expect(restored.energyKcal, historical.energyKcal);
      expect(restored.englishDisplayName, current.englishDisplayName);
      expect(restored.displayNameForLanguageCode('en'), 'Whole-grain bread');
      expect(database.itemRow['food_snapshot_json'], snapshotJson);
    },
  );

  test(
    'marks a corrupt meal snapshot as untrusted instead of trusting fallback categories',
    () async {
      final database = _MealHistoryDatabase(
        currentFood: Food(
          id: 'bread',
          name: 'Vollkornbrot',
          energyKcal: 250,
          proteinG: 9,
          carbsG: 40,
          fatG: 4,
          fiberG: 7,
          confidence: DataConfidence.generic,
          source: 'fixture',
          safetyCategories: const ['grapefruit'],
        ),
        snapshotJson: '{not-json',
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final meals = await repository.listMeals(
        DateTime.utc(2026, 7, 18),
        DateTime.utc(2026, 7, 19),
      );

      final restored = meals.single.items.single.food;
      expect(restored.safetyCategories, const ['grapefruit']);
      expect(restored.hasUntrustedHistoricalSnapshot, isTrue);
    },
  );
}

String _legacySnapshotWithoutEnglishDisplayName(Food food) {
  final snapshot = Map<String, Object?>.of(food.toMap());
  final metadata = Map<String, Object?>.from(
    jsonDecode(snapshot['metadata_json']! as String) as Map,
  )..remove('displayNameEn');
  snapshot['metadata_json'] = jsonEncode(metadata);
  return jsonEncode(snapshot);
}

Food _food({
  String name = 'Vollkornbrot',
  double energyKcal = 250,
  String? englishDisplayName,
}) => Food(
  id: 'bread',
  name: name,
  englishDisplayName: englishDisplayName,
  energyKcal: energyKcal,
  proteinG: 9,
  carbsG: 40,
  fatG: 4,
  fiberG: 7,
  confidence: DataConfidence.generic,
  source: 'fixture',
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _MealHistoryDatabase extends Fake implements Database {
  _MealHistoryDatabase({
    required Food currentFood,
    required String snapshotJson,
  }) : itemRow = {
         ...currentFood.toMap(),
         'meal_food_id': currentFood.id,
         'grams': 120.0,
         'food_snapshot_json': snapshotJson,
       };

  final Map<String, Object?> itemRow;
  var transactionCalls = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) {
    transactionCalls += 1;
    throw UnsupportedError('Food validation should run before a transaction');
  }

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
  }) async {
    if (table != 'meals') {
      throw UnsupportedError('Unexpected query of $table');
    }
    return const [
      {
        'id': 'meal',
        'label': null,
        'eaten_at': '2026-07-18T12:00:00.000Z',
        'metadata_json': null,
      },
    ];
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    if (!sql.contains('FROM meal_items mi')) {
      throw UnsupportedError('Unexpected raw query: $sql');
    }
    return [Map<String, Object?>.of(itemRow)];
  }
}
