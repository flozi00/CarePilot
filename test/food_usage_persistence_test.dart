import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test('deleting a meal keeps recomputed food usage backup-portable', () async {
    final transaction = _FoodUsageTransaction();
    final database = _FoodUsageDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.deleteMeal('deleted-meal');

    expect(transaction.updatedPreference!['use_count'], 1000000);
  });
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _FoodUsageDatabase extends Fake implements Database {
  _FoodUsageDatabase(this.transactionValue);

  final _FoodUsageTransaction transactionValue;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => action(transactionValue);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    if (table == 'audit_events') return Future.value(1);
    throw UnsupportedError('Unexpected insert into $table');
  }
}

class _FoodUsageTransaction extends Fake implements Transaction {
  Map<String, Object?>? updatedPreference;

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
  }) {
    switch (table) {
      case 'meal_items':
        return Future.value([
          {'food_id': 'food-1'},
        ]);
      case 'food_preferences':
        return Future.value([
          {'food_id': 'food-1', 'is_favorite': 0, 'use_count': 1000000},
        ]);
    }
    throw UnsupportedError('Unexpected query of $table');
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    if (sql.contains('COUNT(*) AS use_count')) {
      return Future.value([
        {'use_count': 1000001},
      ]);
    }
    if (sql.contains('SELECT mi.grams, m.eaten_at')) {
      return Future.value([
        {'grams': 80.0, 'eaten_at': '2026-07-18T10:00:00.000Z'},
      ]);
    }
    throw UnsupportedError('Unexpected raw query: $sql');
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    if (table != 'food_preferences') {
      throw UnsupportedError('Unexpected update of $table');
    }
    updatedPreference = Map<String, Object?>.of(values);
    return Future.value(1);
  }

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) {
    if (table != 'meals' && table != 'recommendations') {
      throw UnsupportedError('Unexpected delete of $table');
    }
    return Future.value(1);
  }
}
