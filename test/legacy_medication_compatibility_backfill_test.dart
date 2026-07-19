import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test('local legacy medication backfill is narrow and idempotent', () async {
    final legacy = Medication(
      id: 'legacy-medication',
      name: 'Legacy plan',
      ingredients: const [
        MedicationIngredient(
          name: 'Sertralin',
          amount: 1000001,
          unit: 'custom serving unit',
          canonicalId: 'sertraline',
          canonicalName: 'sertraline',
          atcCode: 'N06AB06',
          classFlags: ['ssri'],
        ),
      ],
      scheduleHour: 8,
      scheduleMinute: 30,
      isSupplement: false,
      createdAt: DateTime.utc(2025, 4, 2),
    );
    final database = _LegacyMedicationDatabase(legacy.toMap());
    final storage = _TestCarePilotDatabase(database);

    await storage.backfillLegacyMedicationCompatibility();

    expect(database.transactionCalls, 1);
    expect(database.writes, hasLength(1));
    expect(database.writes.single.keys, ['ingredients_json']);
    final migrated = Medication.fromMap(database.row).ingredients.single;
    expect(migrated.isCompatibilityUnresolved, isTrue);
    expect(migrated.canonicalId, isNull);
    expect(migrated.canonicalName, isNull);
    expect(migrated.atcCode, isNull);
    expect(migrated.classFlags, isEmpty);
    expect(database.row['metadata_json'], legacy.toMap()['metadata_json']);

    await storage.backfillLegacyMedicationCompatibility();

    expect(database.transactionCalls, 1);
    expect(database.writes, hasLength(1));
  });
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _LegacyMedicationDatabase extends Fake implements Database {
  _LegacyMedicationDatabase(Map<String, Object?> medication)
    : row = Map<String, Object?>.of(medication);

  final Map<String, Object?> row;
  final writes = <Map<String, Object?>>[];
  var transactionCalls = 0;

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
    if (table != 'medications') {
      throw UnsupportedError('Unexpected query: $table');
    }
    return [Map<String, Object?>.of(row)];
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) {
    transactionCalls++;
    return action(_LegacyMedicationTransaction(this));
  }
}

class _LegacyMedicationTransaction extends Fake implements Transaction {
  _LegacyMedicationTransaction(this.database);

  @override
  final _LegacyMedicationDatabase database;

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'medications' || where != 'id = ?') {
      throw UnsupportedError('Unexpected update: $table');
    }
    if (whereArgs!.single != database.row['id']) return 0;
    database.writes.add(Map<String, Object?>.of(values));
    database.row.addAll(values);
    return 1;
  }
}
