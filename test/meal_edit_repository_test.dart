import 'dart:convert';

import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'edits a historical meal without replacing retained snapshots or IDs',
    () async {
      final historicalApple = _food(
        'apple',
        name: 'Historical apple',
        energyKcal: 48,
      );
      final currentApple = _food(
        'apple',
        name: 'Current apple',
        energyKcal: 52,
      );
      final bread = _food('bread', name: 'Historical bread');
      final banana = _food('banana', name: 'Current banana');
      final preservedAppleSnapshot = jsonEncode(historicalApple.toMap());
      final removedBreadSnapshot = jsonEncode(bread.toMap());
      final updatedAt = DateTime.utc(2026, 7, 18, 12, 30);
      final state = _MealEditState(
        foods: {
          currentApple.id: currentApple.toMap(),
          bread.id: bread.toMap(),
          banana.id: banana.toMap(),
        },
        meals: {
          'meal-1': _mealRow(
            id: 'meal-1',
            label: 'Old breakfast',
            eatenAt: DateTime.utc(2026, 7, 19, 8),
            createdAt: DateTime.utc(2026, 7, 19, 8, 5),
            slot: MealSlot.breakfast,
          ),
          'meal-2': _mealRow(
            id: 'meal-2',
            label: 'Later apple',
            eatenAt: DateTime.utc(2026, 7, 19, 8),
            createdAt: DateTime.utc(2026, 7, 19, 8, 5),
            slot: MealSlot.breakfast,
          ),
        },
        mealItems: {
          'meal-item-apple': _mealItemRow(
            id: 'meal-item-apple',
            mealId: 'meal-1',
            foodId: 'apple',
            grams: 100,
            snapshot: preservedAppleSnapshot,
          ),
          'meal-item-bread': _mealItemRow(
            id: 'meal-item-bread',
            mealId: 'meal-1',
            foodId: 'bread',
            grams: 50,
            snapshot: removedBreadSnapshot,
          ),
          'meal-item-later-apple': _mealItemRow(
            id: 'meal-item-later-apple',
            mealId: 'meal-2',
            foodId: 'apple',
            grams: 30,
            snapshot: jsonEncode(currentApple.toMap()),
          ),
        },
        foodPreferences: {
          'apple': _preferenceRow(
            'apple',
            favorite: true,
            lastUsedAt: DateTime.utc(2026, 7, 19, 8),
            useCount: 99,
            lastAmount: 999,
          ),
          'bread': _preferenceRow(
            'bread',
            favorite: true,
            lastUsedAt: DateTime.utc(2026, 7, 19, 8),
            useCount: 1,
            lastAmount: 50,
          ),
        },
      );
      final database = _MealEditDatabase(state);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.updateMeal(
        id: 'meal-1',
        items: [
          MealItem(
            food: historicalApple,
            grams: 150,
            mealItemId: 'meal-item-apple',
          ),
          MealItem(food: banana, grams: 80),
        ],
        eatenAt: updatedAt,
        label: 'Backfilled lunch',
        slot: MealSlot.lunch,
      );

      final meal = state.meals['meal-1']!;
      expect(meal['id'], 'meal-1');
      expect(
        meal['created_at'],
        DateTime.utc(2026, 7, 19, 8, 5).toIso8601String(),
      );
      expect(meal['label'], 'Backfilled lunch');
      expect(meal['eaten_at'], updatedAt.toIso8601String());
      expect(jsonDecode(meal['metadata_json']! as String), {'slot': 'lunch'});

      final retainedApple = state.mealItems['meal-item-apple']!;
      expect(retainedApple['meal_id'], 'meal-1');
      expect(retainedApple['food_id'], 'apple');
      expect(retainedApple['grams'], 150.0);
      expect(retainedApple['food_snapshot_json'], preservedAppleSnapshot);
      expect(state.mealItems.containsKey('meal-item-bread'), isFalse);

      final insertedBanana = state.mealItems.values.singleWhere(
        (item) => item['meal_id'] == 'meal-1' && item['food_id'] == 'banana',
      );
      final bananaSnapshot =
          jsonDecode(insertedBanana['food_snapshot_json']! as String)
              as Map<String, dynamic>;
      expect(bananaSnapshot['id'], 'banana');
      expect(bananaSnapshot['name'], 'Current banana');

      expect(state.foodPreferences['apple'], {
        'food_id': 'apple',
        'is_favorite': 1,
        'last_used_at': DateTime.utc(2026, 7, 19, 8).toIso8601String(),
        'use_count': 2,
        'last_amount': 30.0,
      });
      expect(state.foodPreferences['banana'], {
        'food_id': 'banana',
        'is_favorite': 0,
        'last_used_at': updatedAt.toIso8601String(),
        'use_count': 1,
        'last_amount': 80.0,
      });
      expect(state.foodPreferences['bread'], {
        'food_id': 'bread',
        'is_favorite': 1,
        'last_used_at': null,
        'use_count': 0,
        'last_amount': null,
      });
      expect(state.recommendationsDeleted, isTrue);
      expect(database.auditEvents.single['action'], 'meal_updated');
    },
  );

  test(
    'retains the intended snapshot when removing either duplicate food row',
    () async {
      final currentApple = _food('apple', name: 'Current apple');
      final firstSnapshot = jsonEncode(
        _food('apple', name: 'First historical apple').toMap(),
      );
      final secondSnapshot = jsonEncode(
        _food('apple', name: 'Second historical apple').toMap(),
      );

      for (final scenario in [
        (
          removedId: 'meal-item-first-apple',
          retainedId: 'meal-item-second-apple',
          retainedSnapshot: secondSnapshot,
        ),
        (
          removedId: 'meal-item-second-apple',
          retainedId: 'meal-item-first-apple',
          retainedSnapshot: firstSnapshot,
        ),
      ]) {
        final state = _MealEditState(
          foods: {currentApple.id: currentApple.toMap()},
          meals: {
            'meal-1': _mealRow(
              id: 'meal-1',
              label: 'Duplicate apples',
              eatenAt: DateTime.utc(2026, 7, 19, 8),
              createdAt: DateTime.utc(2026, 7, 19, 8, 5),
              slot: MealSlot.breakfast,
            ),
          },
          mealItems: {
            'meal-item-first-apple': _mealItemRow(
              id: 'meal-item-first-apple',
              mealId: 'meal-1',
              foodId: 'apple',
              grams: 100,
              snapshot: firstSnapshot,
            ),
            'meal-item-second-apple': _mealItemRow(
              id: 'meal-item-second-apple',
              mealId: 'meal-1',
              foodId: 'apple',
              grams: 50,
              snapshot: secondSnapshot,
            ),
          },
          foodPreferences: const {},
        );
        final repository = CarePilotRepository(
          _TestCarePilotDatabase(_MealEditDatabase(state)),
        );

        await repository.updateMeal(
          id: 'meal-1',
          items: [
            MealItem(
              food: currentApple,
              grams: 125,
              mealItemId: scenario.retainedId,
            ),
          ],
          eatenAt: DateTime.utc(2026, 7, 19, 8),
          label: 'Duplicate apples',
          slot: MealSlot.breakfast,
        );

        expect(state.mealItems.containsKey(scenario.removedId), isFalse);
        final retained = state.mealItems[scenario.retainedId];
        expect(retained, isNotNull);
        expect(retained!['grams'], 125.0);
        expect(retained['food_snapshot_json'], scenario.retainedSnapshot);
      }
    },
  );

  test(
    'treats a null meal item ID as a deliberately new same-food row',
    () async {
      final historicalApple = _food('apple', name: 'Historical apple');
      final currentApple = _food('apple', name: 'Current apple');
      final currentAppleRow = currentApple.toMap();
      final state = _MealEditState(
        foods: {currentApple.id: currentAppleRow},
        meals: {
          'meal-1': _mealRow(
            id: 'meal-1',
            label: 'Apple snack',
            eatenAt: DateTime.utc(2026, 7, 19, 8),
            createdAt: DateTime.utc(2026, 7, 19, 8, 5),
            slot: MealSlot.breakfast,
          ),
        },
        mealItems: {
          'meal-item-historical-apple': _mealItemRow(
            id: 'meal-item-historical-apple',
            mealId: 'meal-1',
            foodId: 'apple',
            grams: 100,
            snapshot: jsonEncode(historicalApple.toMap()),
          ),
        },
        foodPreferences: const {},
      );
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(_MealEditDatabase(state)),
      );

      await repository.updateMeal(
        id: 'meal-1',
        items: [MealItem(food: currentApple, grams: 125)],
        eatenAt: DateTime.utc(2026, 7, 19, 8),
        label: 'Apple snack',
        slot: MealSlot.breakfast,
      );

      expect(
        state.mealItems.containsKey('meal-item-historical-apple'),
        isFalse,
      );
      final replacement = state.mealItems.values.single;
      expect(replacement['id'], isNot('meal-item-historical-apple'));
      expect(replacement['meal_id'], 'meal-1');
      expect(replacement['food_id'], 'apple');
      expect(replacement['grams'], 125.0);
      final replacementSnapshot =
          jsonDecode(replacement['food_snapshot_json']! as String)
              as Map<String, dynamic>;
      final expectedSnapshot = Map<String, Object?>.of(currentAppleRow);
      expect(replacementSnapshot.remove('updated_at'), isA<String>());
      expect(expectedSnapshot.remove('updated_at'), isA<String>());
      expect(replacementSnapshot, expectedSnapshot);
    },
  );

  test('rejects a persisted meal item ID from another meal', () async {
    final apple = _food('apple');
    final state = _MealEditState(
      foods: {apple.id: apple.toMap()},
      meals: {
        'meal-1': _mealRow(
          id: 'meal-1',
          label: 'First meal',
          eatenAt: DateTime.utc(2026, 7, 19, 8),
          createdAt: DateTime.utc(2026, 7, 19, 8, 5),
          slot: MealSlot.breakfast,
        ),
        'meal-2': _mealRow(
          id: 'meal-2',
          label: 'Second meal',
          eatenAt: DateTime.utc(2026, 7, 19, 12),
          createdAt: DateTime.utc(2026, 7, 19, 12, 5),
          slot: MealSlot.lunch,
        ),
      },
      mealItems: {
        'meal-item-first': _mealItemRow(
          id: 'meal-item-first',
          mealId: 'meal-1',
          foodId: 'apple',
          grams: 100,
          snapshot: jsonEncode(apple.toMap()),
        ),
        'meal-item-second': _mealItemRow(
          id: 'meal-item-second',
          mealId: 'meal-2',
          foodId: 'apple',
          grams: 50,
          snapshot: jsonEncode(apple.toMap()),
        ),
      },
      foodPreferences: const {},
    );
    final before = state.copy();
    final database = _MealEditDatabase(state);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await expectLater(
      repository.updateMeal(
        id: 'meal-1',
        items: [
          MealItem(food: apple, grams: 125, mealItemId: 'meal-item-second'),
        ],
        eatenAt: DateTime.utc(2026, 7, 19, 8),
        label: 'First meal',
        slot: MealSlot.breakfast,
      ),
      throwsStateError,
    );

    expect(state.meals, before.meals);
    expect(state.mealItems, before.mealItems);
    expect(state.foodPreferences, before.foodPreferences);
    expect(database.auditEvents, isEmpty);
  });

  test(
    'rolls every meal edit change back when preference refresh fails',
    () async {
      final apple = _food('apple');
      final banana = _food('banana');
      final state = _MealEditState(
        foods: {apple.id: apple.toMap(), banana.id: banana.toMap()},
        meals: {
          'meal-1': _mealRow(
            id: 'meal-1',
            label: 'Original',
            eatenAt: DateTime.utc(2026, 7, 19, 8),
            createdAt: DateTime.utc(2026, 7, 19, 8, 5),
            slot: MealSlot.breakfast,
          ),
        },
        mealItems: {
          'meal-item-apple': _mealItemRow(
            id: 'meal-item-apple',
            mealId: 'meal-1',
            foodId: 'apple',
            grams: 100,
            snapshot: jsonEncode(apple.toMap()),
          ),
        },
        foodPreferences: {
          'apple': _preferenceRow(
            'apple',
            favorite: true,
            lastUsedAt: DateTime.utc(2026, 7, 19, 8),
            useCount: 1,
            lastAmount: 100,
          ),
        },
        failPreferenceRefresh: true,
      );
      final before = state.copy();
      final database = _MealEditDatabase(state);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.updateMeal(
          id: 'meal-1',
          items: [MealItem(food: banana, grams: 80)],
          eatenAt: DateTime.utc(2026, 7, 18, 12),
          label: 'Replacement',
          slot: MealSlot.lunch,
        ),
        throwsStateError,
      );

      expect(state.meals, before.meals);
      expect(state.mealItems, before.mealItems);
      expect(state.foodPreferences, before.foodPreferences);
      expect(state.recommendationsDeleted, before.recommendationsDeleted);
      expect(database.auditEvents, isEmpty);
    },
  );
}

Food _food(String id, {String? name, double energyKcal = 100}) => Food(
  id: id,
  name: name ?? id,
  energyKcal: energyKcal,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.generic,
  source: 'fixture',
);

Map<String, Object?> _mealRow({
  required String id,
  required String label,
  required DateTime eatenAt,
  required DateTime createdAt,
  required MealSlot? slot,
}) => {
  'id': id,
  'label': label,
  'eaten_at': eatenAt.toIso8601String(),
  'created_at': createdAt.toIso8601String(),
  'metadata_json': jsonEncode({'slot': slot?.name}),
};

Map<String, Object?> _mealItemRow({
  required String id,
  required String mealId,
  required String foodId,
  required double grams,
  required String snapshot,
}) => {
  'id': id,
  'meal_id': mealId,
  'food_id': foodId,
  'grams': grams,
  'food_snapshot_json': snapshot,
};

Map<String, Object?> _preferenceRow(
  String foodId, {
  required bool favorite,
  required DateTime lastUsedAt,
  required int useCount,
  required double lastAmount,
}) => {
  'food_id': foodId,
  'is_favorite': favorite ? 1 : 0,
  'last_used_at': lastUsedAt.toIso8601String(),
  'use_count': useCount,
  'last_amount': lastAmount,
};

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _MealEditDatabase extends Fake implements Database {
  _MealEditDatabase(this.state);

  final _MealEditState state;
  final auditEvents = <Map<String, Object?>>[];

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    final before = state.copy();
    try {
      return await action(_MealEditTransaction(state));
    } on Object {
      state.restore(before);
      rethrow;
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    if (table != 'audit_events') {
      throw UnsupportedError('Unexpected insert into $table');
    }
    auditEvents.add(Map<String, Object?>.of(values));
    return Future.value(1);
  }
}

class _MealEditTransaction extends Fake implements Transaction {
  _MealEditTransaction(this._state);

  final _MealEditState _state;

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
    final id = whereArgs?.single;
    switch (table) {
      case 'meals':
        final row = id is String ? _state.meals[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'meal_items':
        if (where != 'meal_id = ?' || id is! String) {
          throw UnsupportedError('Unexpected meal item query: $where');
        }
        return [
          for (final row in _state.mealItems.values)
            if (row['meal_id'] == id) Map<String, Object?>.of(row),
        ];
      case 'quick_nutrition_entries':
        return const [];
      case 'profiles':
      case 'settings':
        return const [];
      case 'foods':
        final row = id is String ? _state.foods[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'food_preferences':
        final row = id is String ? _state.foodPreferences[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      default:
        throw UnsupportedError('Unexpected query of $table');
    }
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    switch (table) {
      case 'meals':
        final mealId = whereArgs?.single;
        if (where != 'id = ?' || mealId is! String) {
          throw UnsupportedError('Unexpected meal update: $where');
        }
        final row = _state.meals[mealId];
        if (row == null) return 0;
        row.addAll(values);
        return 1;
      case 'meal_items':
        if (where != 'id = ? AND meal_id = ?' || whereArgs?.length != 2) {
          throw UnsupportedError('Unexpected meal item update: $where');
        }
        final id = whereArgs![0];
        final mealId = whereArgs[1];
        final row = id is String ? _state.mealItems[id] : null;
        if (row == null || row['meal_id'] != mealId) return 0;
        row.addAll(values);
        return 1;
      case 'food_preferences':
        final foodId = whereArgs?.single;
        if (where != 'food_id = ?' || foodId is! String) {
          throw UnsupportedError('Unexpected preference update: $where');
        }
        final row = _state.foodPreferences[foodId];
        if (row == null) return 0;
        row.addAll(values);
        return 1;
      default:
        throw UnsupportedError('Unexpected update of $table');
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    switch (table) {
      case 'meal_items':
        final id = values['id'];
        if (id is! String || _state.mealItems.containsKey(id)) {
          throw StateError('Invalid new meal item');
        }
        _state.mealItems[id] = Map<String, Object?>.of(values);
        return 1;
      case 'food_preferences':
        final foodId = values['food_id'];
        if (foodId is! String || _state.foodPreferences.containsKey(foodId)) {
          throw StateError('Invalid new food preference');
        }
        _state.foodPreferences[foodId] = Map<String, Object?>.of(values);
        return 1;
      default:
        throw UnsupportedError('Unexpected insert into $table');
    }
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'meal_items':
        if (where != 'id = ? AND meal_id = ?' || whereArgs?.length != 2) {
          throw UnsupportedError('Unexpected meal item delete: $where');
        }
        final id = whereArgs![0];
        final mealId = whereArgs[1];
        final row = id is String ? _state.mealItems[id] : null;
        if (row == null || row['meal_id'] != mealId) return 0;
        _state.mealItems.remove(id);
        return 1;
      case 'recommendations':
        _state.recommendationsDeleted = true;
        return 0;
      default:
        throw UnsupportedError('Unexpected delete from $table');
    }
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    if (_state.failPreferenceRefresh) {
      throw StateError('Simulated preference refresh failure');
    }
    final foodId = arguments?.single;
    if (foodId is! String) throw UnsupportedError('Missing preference food ID');
    final uses =
        <({Map<String, Object?> item, Map<String, Object?> meal, int row})>[];
    var row = 0;
    for (final item in _state.mealItems.values) {
      if (item['food_id'] != foodId) {
        row++;
        continue;
      }
      final mealId = item['meal_id'];
      final meal = mealId is String ? _state.meals[mealId] : null;
      if (meal != null) uses.add((item: item, meal: meal, row: row));
      row++;
    }
    if (sql.contains('COUNT(*) AS use_count')) {
      return [
        {'use_count': uses.length},
      ];
    }
    if (sql.contains('SELECT mi.grams, m.eaten_at')) {
      uses.sort((left, right) {
        final dateComparison = (right.meal['eaten_at']! as String).compareTo(
          left.meal['eaten_at']! as String,
        );
        return dateComparison != 0
            ? dateComparison
            : right.row.compareTo(left.row);
      });
      if (uses.isEmpty) return const [];
      final latest = uses.first;
      return [
        {'grams': latest.item['grams'], 'eaten_at': latest.meal['eaten_at']},
      ];
    }
    throw UnsupportedError('Unexpected raw query: $sql');
  }
}

class _MealEditState {
  _MealEditState({
    required Map<String, Map<String, Object?>> foods,
    required Map<String, Map<String, Object?>> meals,
    required Map<String, Map<String, Object?>> mealItems,
    required Map<String, Map<String, Object?>> foodPreferences,
    this.recommendationsDeleted = false,
    this.failPreferenceRefresh = false,
  }) : foods = _copyTable(foods),
       meals = _copyTable(meals),
       mealItems = _copyTable(mealItems),
       foodPreferences = _copyTable(foodPreferences);

  final Map<String, Map<String, Object?>> foods;
  final Map<String, Map<String, Object?>> meals;
  final Map<String, Map<String, Object?>> mealItems;
  final Map<String, Map<String, Object?>> foodPreferences;
  bool recommendationsDeleted;
  bool failPreferenceRefresh;

  _MealEditState copy() => _MealEditState(
    foods: foods,
    meals: meals,
    mealItems: mealItems,
    foodPreferences: foodPreferences,
    recommendationsDeleted: recommendationsDeleted,
    failPreferenceRefresh: failPreferenceRefresh,
  );

  void restore(_MealEditState source) {
    _restoreTable(foods, source.foods);
    _restoreTable(meals, source.meals);
    _restoreTable(mealItems, source.mealItems);
    _restoreTable(foodPreferences, source.foodPreferences);
    recommendationsDeleted = source.recommendationsDeleted;
    failPreferenceRefresh = source.failPreferenceRefresh;
  }
}

Map<String, Map<String, Object?>> _copyTable(
  Map<String, Map<String, Object?>> source,
) => {
  for (final entry in source.entries)
    entry.key: Map<String, Object?>.of(entry.value),
};

void _restoreTable(
  Map<String, Map<String, Object?>> destination,
  Map<String, Map<String, Object?>> source,
) {
  destination
    ..clear()
    ..addAll(_copyTable(source));
}
