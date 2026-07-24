import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/quick_nutrition_review.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test('quick nutrition writes atomically without food-side effects', () async {
    final database = _QuickNutritionDatabase(profile: _profile);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final eatenAt = DateTime.utc(2026, 7, 19, 12);
    final entry = QuickNutritionEntry(energyKcal: 540, carbsG: 50, fatG: 18);

    await repository.addQuickNutritionEntry(
      entry: entry,
      eatenAt: eatenAt,
      label: 'Restaurant lunch',
      slot: MealSlot.lunch,
      acknowledgement: _acknowledgement(
        entry: entry,
        eatenAt: eatenAt,
        label: 'Restaurant lunch',
        slot: MealSlot.lunch,
      ),
    );

    expect(database.meals, hasLength(1));
    expect(database.quickEntries, hasLength(1));
    expect(database.mealItems, isEmpty);
    expect(database.foodPreferences, isEmpty);
    expect(database.recommendationsDeleted, isTrue);
    expect(
      database.auditEvents.single['action'],
      'quick_nutrition_entry_added',
    );

    final mealId = database.meals.keys.single;
    final meals = await repository.listMeals(
      DateTime.utc(2026, 7, 19),
      DateTime.utc(2026, 7, 20),
    );
    expect(meals, hasLength(1));
    expect(meals.single.id, mealId);
    expect(meals.single.items, isEmpty);
    expect(meals.single.quickNutrition?.energyKcal, 540);
    expect(meals.single.quickNutrition?.proteinG, isNull);
    expect(meals.single.hasIncompleteFoodCategoryContext, isTrue);

    final summary = await repository.nutritionSummary(
      DateTime.utc(2026, 7, 19),
      DateTime.utc(2026, 7, 20),
    );
    expect(summary.energyKcal, 540);
    expect(summary.proteinG, 0);
    expect(summary.carbsG, 50);
    expect(summary.fatG, 18);
    expect(summary.mealCount, 0);
    expect(summary.recordedEntryCount, 1);
    expect(summary.quickNutritionEntryCount, 1);
    expect(summary.incompleteQuickNutritionEntryCount, 1);
    expect(summary.hasIncompleteProteinData, isTrue);
    expect(summary.hasIncompleteNutrientData, isTrue);

    final replacement = QuickNutritionEntry(
      energyKcal: 620,
      proteinG: 28,
      carbsG: 60,
      fatG: 20,
    );
    await repository.updateQuickNutritionEntry(
      id: mealId,
      entry: replacement,
      eatenAt: eatenAt,
      label: 'Updated restaurant lunch',
      slot: MealSlot.lunch,
      acknowledgement: _acknowledgement(
        entry: replacement,
        eatenAt: eatenAt,
        label: 'Updated restaurant lunch',
        slot: MealSlot.lunch,
      ),
    );

    expect(database.quickEntries[mealId]!['energy_kcal'], 620.0);
    expect(database.quickEntries[mealId]!['protein_g'], 28.0);
    expect(database.meals[mealId]!['label'], 'Updated restaurant lunch');
    expect(database.foodPreferences, isEmpty);
    expect(
      database.auditEvents.last['action'],
      'quick_nutrition_entry_updated',
    );
  });

  test(
    'quick nutrition rejects future timestamps before its transaction',
    () async {
      final database = _QuickNutritionDatabase(profile: _profile);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final eatenAt = DateTime.now().add(const Duration(minutes: 5));
      final entry = QuickNutritionEntry(energyKcal: 200);

      await expectLater(
        repository.addQuickNutritionEntry(
          entry: entry,
          eatenAt: eatenAt,
          acknowledgement: _acknowledgement(entry: entry, eatenAt: eatenAt),
        ),
        throwsArgumentError,
      );

      expect(database.transactionCount, 0);
      expect(database.meals, isEmpty);
    },
  );

  test(
    'quick nutrition repository revalidates untrusted submitted totals',
    () async {
      final database = _QuickNutritionDatabase(profile: _profile);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      const entry = _UncheckedQuickNutritionEntry(
        energyKcal: 1,
        proteinG: 5000,
      );

      await expectLater(
        repository.addQuickNutritionEntry(
          entry: entry,
          eatenAt: DateTime.utc(2026, 7, 19, 12),
          acknowledgement: const QuickNutritionAcknowledgement('unreachable'),
        ),
        throwsArgumentError,
      );

      expect(database.transactionCount, 0);
      expect(database.meals, isEmpty);
      expect(database.quickEntries, isEmpty);
    },
  );

  test(
    'quick nutrition save stays successful when post-commit audit fails',
    () async {
      final database = _QuickNutritionDatabase(
        profile: _profile,
        failAudit: true,
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final eatenAt = DateTime.utc(2026, 7, 19, 12);
      final entry = QuickNutritionEntry(energyKcal: 300, proteinG: 20);

      await repository.addQuickNutritionEntry(
        entry: entry,
        eatenAt: eatenAt,
        acknowledgement: _acknowledgement(entry: entry, eatenAt: eatenAt),
      );

      expect(database.meals, hasLength(1));
      expect(database.quickEntries, hasLength(1));
      final mealId = database.meals.keys.single;
      final replacement = QuickNutritionEntry(energyKcal: 400, proteinG: 30);
      await repository.updateQuickNutritionEntry(
        id: mealId,
        entry: replacement,
        eatenAt: eatenAt,
        acknowledgement: _acknowledgement(entry: replacement, eatenAt: eatenAt),
      );

      expect(database.quickEntries[mealId]!['energy_kcal'], 400.0);
    },
  );

  test(
    'quick nutrition rejects a stale acknowledgement inside its transaction',
    () async {
      final database = _QuickNutritionDatabase(profile: _profile);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final eatenAt = DateTime.utc(2026, 7, 19, 12);
      final reviewedEntry = QuickNutritionEntry(energyKcal: 300);
      final changedEntry = QuickNutritionEntry(energyKcal: 400);

      await expectLater(
        repository.addQuickNutritionEntry(
          entry: changedEntry,
          eatenAt: eatenAt,
          acknowledgement: _acknowledgement(
            entry: reviewedEntry,
            eatenAt: eatenAt,
          ),
        ),
        throwsA(isA<QuickNutritionReviewRequired>()),
      );

      expect(database.transactionCount, 1);
      expect(database.meals, isEmpty);
      expect(database.quickEntries, isEmpty);
    },
  );

  test(
    'quick nutrition rejects acknowledgement when the profile disappears',
    () async {
      final database = _QuickNutritionDatabase(profile: _profile);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final eatenAt = DateTime.utc(2026, 7, 19, 12);
      final entry = QuickNutritionEntry(energyKcal: 300);
      final acknowledgement = _acknowledgement(entry: entry, eatenAt: eatenAt);
      database.profile = null;

      await expectLater(
        repository.addQuickNutritionEntry(
          entry: entry,
          eatenAt: eatenAt,
          acknowledgement: acknowledgement,
        ),
        throwsA(isA<QuickNutritionReviewRequired>()),
      );

      expect(database.transactionCount, 1);
      expect(database.meals, isEmpty);
      expect(database.quickEntries, isEmpty);
    },
  );

  test('quick updates refuse an itemized meal without changing it', () async {
    final database = _QuickNutritionDatabase(
      profile: _profile,
      meals: {
        'itemized-meal': _mealRow(
          'itemized-meal',
          DateTime.utc(2026, 7, 19, 12),
        ),
      },
      mealItems: {
        'item-1': {
          'id': 'item-1',
          'meal_id': 'itemized-meal',
          'food_id': 'food-1',
          'grams': 100.0,
          'food_snapshot_json': '{}',
        },
      },
    );
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final entry = QuickNutritionEntry(energyKcal: 300);

    await expectLater(
      repository.updateQuickNutritionEntry(
        id: 'itemized-meal',
        entry: entry,
        eatenAt: DateTime.utc(2026, 7, 19, 12),
        acknowledgement: _acknowledgement(
          entry: entry,
          eatenAt: DateTime.utc(2026, 7, 19, 12),
        ),
      ),
      throwsStateError,
    );

    expect(database.quickEntries, isEmpty);
    expect(database.mealItems, hasLength(1));
  });

  test(
    'backup import rejects orphan, mixed, invalid, duplicate, and extra quick rows',
    () async {
      final database = _ImportGuardDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final meal = _mealRow('meal-1', DateTime.utc(2026, 7, 19, 12));
      final quick = _quickRow('meal-1');
      final item = <String, Object?>{
        'id': 'item-1',
        'meal_id': 'meal-1',
        'food_id': 'food-1',
        'grams': 100.0,
        'food_snapshot_json': '{}',
      };
      final impossibleQuick = <String, Object?>{
        ...quick,
        'energy_kcal': 1.0,
        'protein_g': 5000.0,
        'carbs_g': null,
        'fat_g': null,
      };

      for (final payload in <Map<String, Object?>>[
        {
          'quick_nutrition_entries': [_quickRow('missing-meal')],
        },
        {
          'meals': [meal],
          'meal_items': [item],
          'quick_nutrition_entries': [quick],
        },
        {
          'meals': [meal],
          'quick_nutrition_entries': [quick, _quickRow('meal-1')],
        },
        {
          'meals': [meal],
          'quick_nutrition_entries': [impossibleQuick],
        },
        {
          'meals': [meal],
          'quick_nutrition_entries': [
            {...quick, 'unexpected': true},
          ],
        },
      ]) {
        await expectLater(repository.importAll(payload), throwsFormatException);
      }

      // An invalid backup is rejected before the restore transaction rather
      // than being silently repaired into a zero or a different macro total.
      expect(impossibleQuick['energy_kcal'], 1.0);
      expect(impossibleQuick['protein_g'], 5000.0);
      expect(database.transactionCount, 0);
    },
  );
}

const _profile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

QuickNutritionAcknowledgement _acknowledgement({
  required QuickNutritionEntry entry,
  required DateTime eatenAt,
  String? label,
  MealSlot? slot,
}) => QuickNutritionAcknowledgement.forReview(
  const QuickNutritionReviewService().assess(
    entry: entry,
    profile: _profile,
    eatenAt: eatenAt.toUtc(),
    label: label,
    slot: slot,
  ),
);

Map<String, Object?> _mealRow(String id, DateTime eatenAt) => {
  'id': id,
  'label': null,
  'eaten_at': eatenAt.toUtc().toIso8601String(),
  'created_at': eatenAt.toUtc().toIso8601String(),
  'metadata_json': '{"slot":null}',
};

Map<String, Object?> _quickRow(String mealId) => {
  'meal_id': mealId,
  'energy_kcal': 540.0,
  'protein_g': null,
  'carbs_g': 50.0,
  'fat_g': 18.0,
};

/// Simulates a value crossing an untyped boundary without the constructor.
/// Repository writes must reconstruct it before a transaction begins.
class _UncheckedQuickNutritionEntry implements QuickNutritionEntry {
  const _UncheckedQuickNutritionEntry({this.energyKcal, this.proteinG})
    : carbsG = null,
      fatG = null;

  @override
  final double? energyKcal;
  @override
  final double? proteinG;
  @override
  final double? carbsG;
  @override
  final double? fatG;

  @override
  bool get hasKnownEnergyKcal => energyKcal != null;
  @override
  bool get hasKnownProtein => proteinG != null;
  @override
  bool get hasKnownCarbs => carbsG != null;
  @override
  bool get hasKnownFat => fatG != null;
  @override
  int get knownMacronutrientCount =>
      [energyKcal, proteinG, carbsG, fatG].whereType<double>().length;
  @override
  bool get hasUnknownMacronutrients => knownMacronutrientCount < 4;
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _QuickNutritionDatabase extends Fake implements Database {
  _QuickNutritionDatabase({
    required this.profile,
    this.failAudit = false,
    Map<String, Map<String, Object?>> meals = const {},
    Map<String, Map<String, Object?>> mealItems = const {},
  }) : meals = _copyRows(meals),
       mealItems = _copyRows(mealItems);

  UserProfile? profile;
  final bool failAudit;
  final Map<String, Map<String, Object?>> meals;
  final Map<String, Map<String, Object?>> mealItems;
  final quickEntries = <String, Map<String, Object?>>{};
  final foodPreferences = <String, Map<String, Object?>>{};
  final auditEvents = <Map<String, Object?>>[];
  var recommendationsDeleted = false;
  var transactionCount = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    transactionCount++;
    final before = _QuickNutritionSnapshot.from(this);
    try {
      return await action(_QuickNutritionTransaction(this));
    } on Object {
      before.restore(this);
      rethrow;
    }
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
    switch (table) {
      case 'meals':
        return meals.values.map(Map<String, Object?>.of).toList();
      case 'quick_nutrition_entries':
        final mealId = whereArgs?.single;
        final row = mealId is String ? quickEntries[mealId] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      default:
        throw UnsupportedError('Unexpected database query of $table');
    }
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    if (sql.contains('FROM meal_items mi')) return const [];
    if (sql.contains('FROM quick_nutrition_entries q')) {
      return quickEntries.values.map(Map<String, Object?>.of).toList();
    }
    if (sql.contains('JOIN meal_items mi')) return const [];
    throw UnsupportedError('Unexpected database raw query');
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'audit_events') {
      throw UnsupportedError('Unexpected database insert into $table');
    }
    if (failAudit) throw StateError('Audit storage unavailable');
    auditEvents.add(Map<String, Object?>.of(values));
    return 1;
  }
}

class _QuickNutritionTransaction extends Fake implements Transaction {
  _QuickNutritionTransaction(this._database);

  final _QuickNutritionDatabase _database;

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
      case 'profiles':
        return _database.profile == null
            ? const []
            : [_database.profile!.toMap()];
      case 'meals':
        final row = id is String ? _database.meals[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'meal_items':
        return [
          for (final row in _database.mealItems.values)
            if (row['meal_id'] == id) Map<String, Object?>.of(row),
        ];
      case 'quick_nutrition_entries':
        final row = id is String ? _database.quickEntries[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      default:
        throw UnsupportedError('Unexpected transaction query of $table');
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final row = Map<String, Object?>.of(values);
    switch (table) {
      case 'meals':
        final id = row['id'];
        if (id is! String || _database.meals.containsKey(id)) {
          throw StateError('Invalid meal');
        }
        _database.meals[id] = row;
        return 1;
      case 'quick_nutrition_entries':
        final mealId = row['meal_id'];
        if (mealId is! String ||
            _database.quickEntries.containsKey(mealId) ||
            _database.mealItems.values.any(
              (item) => item['meal_id'] == mealId,
            )) {
          throw StateError('Invalid quick nutrition entry');
        }
        _database.quickEntries[mealId] = row;
        return 1;
      default:
        throw UnsupportedError('Unexpected transaction insert into $table');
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
    final id = whereArgs?.single;
    switch (table) {
      case 'meals':
        final row = id is String ? _database.meals[id] : null;
        if (row == null) return 0;
        row.addAll(values);
        return 1;
      case 'quick_nutrition_entries':
        final row = id is String ? _database.quickEntries[id] : null;
        if (row == null) return 0;
        row.addAll(values);
        return 1;
      default:
        throw UnsupportedError('Unexpected transaction update of $table');
    }
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    if (table != 'recommendations') {
      throw UnsupportedError('Unexpected transaction delete of $table');
    }
    _database.recommendationsDeleted = true;
    return 0;
  }
}

class _QuickNutritionSnapshot {
  _QuickNutritionSnapshot({
    required this.meals,
    required this.quickEntries,
    required this.recommendationsDeleted,
  });

  factory _QuickNutritionSnapshot.from(_QuickNutritionDatabase database) =>
      _QuickNutritionSnapshot(
        meals: _copyRows(database.meals),
        quickEntries: _copyRows(database.quickEntries),
        recommendationsDeleted: database.recommendationsDeleted,
      );

  final Map<String, Map<String, Object?>> meals;
  final Map<String, Map<String, Object?>> quickEntries;
  final bool recommendationsDeleted;

  void restore(_QuickNutritionDatabase database) {
    _restoreRows(database.meals, meals);
    _restoreRows(database.quickEntries, quickEntries);
    database.recommendationsDeleted = recommendationsDeleted;
  }
}

class _ImportGuardDatabase extends Fake implements Database {
  var transactionCount = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    transactionCount++;
    throw StateError('Invalid quick backup reached its transaction');
  }
}

Map<String, Map<String, Object?>> _copyRows(
  Map<String, Map<String, Object?>> source,
) => {
  for (final entry in source.entries)
    entry.key: Map<String, Object?>.of(entry.value),
};

void _restoreRows(
  Map<String, Map<String, Object?>> destination,
  Map<String, Map<String, Object?>> source,
) {
  destination
    ..clear()
    ..addAll(_copyRows(source));
}
