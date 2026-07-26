import 'package:carepilot/core/security/backup_row_limits.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test('makes health samples byte-bounded and other tables row-bounded', () {
    expect(
      BackupRowLimits.tableMaximumRows.keys,
      unorderedEquals(const [
        'profiles',
        'settings',
        'foods',
        'food_user_aliases',
        'food_preferences',
        'meals',
        'meal_items',
        'quick_nutrition_entries',
        'medications',
        'intake_events',
        'health_samples',
        'recommendations',
        'recipes',
        'recipe_items',
        'pantry_items',
        'manual_workouts',
        'medication_observations',
        'lab_results',
        'water_entries',
        'body_measurements',
        'cycle_entries',
        'shopping_guard_scans',
        'audit_events',
      ]),
    );
    for (final maximum
        in BackupRowLimits.tableMaximumRows.values.whereType<int>()) {
      expect(maximum, greaterThan(0));
    }
    expect(BackupRowLimits.maximumRowsFor('health_samples'), isNull);
    expect(
      BackupRowLimits.maximumRowsFor('food_user_aliases'),
      BackupRowLimits.standardHistoryRows,
    );
    expect(
      BackupRowLimits.maximumRowsFor('quick_nutrition_entries'),
      BackupRowLimits.standardHistoryRows,
    );
    expect(
      () => BackupRowLimits.requireWithinLimit('health_samples', 1 << 30),
      returnsNormally,
    );
  });

  test(
    'export rejects an oversized table before materializing its rows',
    () async {
      final database = _RowLimitDatabase(
        rowCounts: {'meals': BackupRowLimits.maximumRowsFor('meals')! + 1},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(repository.exportAll(), throwsFormatException);

      expect(database.queriedTables, isNot(contains('meals')));
    },
  );

  test(
    'import rejects an oversized table before copying rows or a transaction',
    () async {
      final database = _RowLimitDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final rows = List<Map<String, Object?>>.filled(
        BackupRowLimits.maximumRowsFor('meal_items')! + 1,
        const <String, Object?>{},
      );

      await expectLater(
        repository.importAll({'meal_items': rows}),
        throwsFormatException,
      );

      expect(database.transactionCalls, 0);
    },
  );

  test('import preflights every table before normalizing any row', () async {
    final database = _RowLimitDatabase();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final rows = List<Map<String, Object?>>.filled(
      BackupRowLimits.maximumRowsFor('meal_items')! + 1,
      const <String, Object?>{},
    );

    try {
      await repository.importAll({
        'foods': <Object?>[
          const <Object?, Object?>{1: 'would fail during row normalization'},
        ],
        'meal_items': rows,
      });
      fail('Expected the oversized meal-items table to be rejected.');
    } on FormatException catch (error) {
      expect(error.message, contains('meal_items'));
    }

    expect(database.transactionCalls, 0);
  });

  test('export counts only portable audit events', () async {
    final database = _RowLimitDatabase(
      countForSql: (sql) => sql.contains('FROM audit_events')
          ? sql.contains('category != ?')
                ? 0
                : BackupRowLimits.maximumRowsFor('audit_events')! + 1
          : 0,
    );
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.exportAll();

    expect(
      database.countQueries.any(
        (sql) =>
            sql.contains('FROM audit_events') && sql.contains('category != ?'),
      ),
      isTrue,
    );
  });

  test(
    'health sample export is byte-bounded rather than row-bounded',
    () async {
      final database = _RowLimitDatabase(
        rowCounts: const {'health_samples': 1 << 30},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.exportAll();

      expect(
        database.countQueries.where(
          (sql) => sql.contains('FROM health_samples'),
        ),
        isEmpty,
      );
      expect(database.queriedTables, contains('health_samples'));
    },
  );
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _RowLimitDatabase extends Fake implements Database {
  _RowLimitDatabase({
    Map<String, int> rowCounts = const <String, int>{},
    this.countForSql,
  }) : _rowCounts = Map<String, int>.of(rowCounts);

  final Map<String, int> _rowCounts;
  final int? Function(String sql)? countForSql;
  final queriedTables = <String>[];
  final countQueries = <String>[];
  var transactionCalls = 0;

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    if (sql.startsWith('SELECT id, meal_id, food_id, grams,')) {
      return const [];
    }
    countQueries.add(sql);
    final overridden = countForSql?.call(sql);
    if (overridden != null) {
      return [
        <String, Object?>{'count': overridden},
      ];
    }
    final table = RegExp(
      r'^SELECT COUNT\(\*\) AS count FROM (\w+)',
    ).firstMatch(sql)?.group(1);
    if (table == null) throw UnsupportedError('Unexpected raw query: $sql');
    return [
      <String, Object?>{'count': _rowCounts[table] ?? 0},
    ];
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
    queriedTables.add(table);
    return const [];
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    transactionCalls++;
    throw StateError('The import limit must reject before a transaction.');
  }
}
