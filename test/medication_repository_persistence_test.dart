import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'editing a medication keeps its linked intake history and observations',
    () async {
      final original = _medication(
        name: 'Morning plan',
        hour: 8,
        createdAt: DateTime.utc(2026, 1, 4, 8),
      );
      final edited = _medication(
        name: 'Evening plan',
        hour: 21,
        createdAt: DateTime.utc(2026, 7, 18, 9),
      );
      final transaction = _MedicationTransaction()
        ..seedMedication(original.toMap())
        ..linkIntake('medication-1', 'intake-1')
        ..linkObservation('medication-1', 'observation-1');
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.saveMedication(edited);

      expect(database.transactionCount, 1);
      expect(transaction.insertCalls, isEmpty);
      expect(transaction.updateCalls, hasLength(1));
      expect(transaction.updateCalls.single.table, 'medications');
      expect(transaction.updateCalls.single.where, 'id = ?');
      expect(transaction.updateCalls.single.whereArgs, ['medication-1']);
      expect(transaction.updateCalls.single.values, isNot(contains('id')));
      expect(
        transaction.updateCalls.single.values,
        isNot(contains('created_at')),
      );
      expect(transaction.medications['medication-1']!['name'], 'Evening plan');
      expect(
        transaction.medications['medication-1']!['created_at'],
        original.toMap()['created_at'],
      );
      expect(transaction.intakeIdsByMedication['medication-1'], ['intake-1']);
      expect(transaction.observationIdsByMedication['medication-1'], [
        'observation-1',
      ]);
      expect(database.auditRows, hasLength(1));
    },
  );

  test('saving a new medication inserts it inside the transaction', () async {
    final transaction = _MedicationTransaction();
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.saveMedication(
      _medication(createdAt: DateTime.utc(2026, 7, 18, 9)),
    );

    expect(database.transactionCount, 1);
    expect(transaction.updateCalls, isEmpty);
    expect(transaction.insertCalls, hasLength(1));
    final insert = transaction.insertCalls.single;
    expect(insert.table, 'medications');
    expect(insert.conflictAlgorithm, isNull);
    expect(insert.values['id'], 'medication-1');
    expect(insert.values['created_at'], isNotNull);
    expect(database.auditRows, hasLength(1));
  });
}

Medication _medication({
  String name = 'Morning plan',
  int hour = 8,
  required DateTime createdAt,
}) => Medication(
  id: 'medication-1',
  name: name,
  ingredients: const [
    MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
  ],
  scheduleHour: hour,
  scheduleMinute: 30,
  isSupplement: false,
  createdAt: createdAt,
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

// sqflite_sqlcipher is native in this project and no FFI database test factory
// is available in the dev dependencies. This fake exercises the repository's
// actual transaction flow and models the schema's ON DELETE CASCADE behavior:
// a SQLite REPLACE of a medication deletes its linked child rows first.
class _MedicationDatabase extends Fake implements Database {
  _MedicationDatabase(this.transactionValue);

  final _MedicationTransaction transactionValue;
  final auditRows = <Map<String, Object?>>[];
  var transactionCount = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    transactionCount++;
    return action(transactionValue);
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table == 'medications') {
      return transactionValue.insert(
        table,
        values,
        nullColumnHack: nullColumnHack,
        conflictAlgorithm: conflictAlgorithm,
      );
    }
    if (table == 'audit_events') {
      auditRows.add(Map<String, Object?>.of(values));
      return auditRows.length;
    }
    throw UnsupportedError('Unexpected insert into $table');
  }
}

class _MedicationTransaction extends Fake implements Transaction {
  final medications = <String, Map<String, Object?>>{};
  final intakeIdsByMedication = <String, List<String>>{};
  final observationIdsByMedication = <String, List<String>>{};
  final insertCalls = <_InsertCall>[];
  final updateCalls = <_UpdateCall>[];

  void seedMedication(Map<String, Object?> medication) {
    medications[medication['id']! as String] = Map<String, Object?>.of(
      medication,
    );
  }

  void linkIntake(String medicationId, String intakeId) {
    (intakeIdsByMedication[medicationId] ??= []).add(intakeId);
  }

  void linkObservation(String medicationId, String observationId) {
    (observationIdsByMedication[medicationId] ??= []).add(observationId);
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
    if (table != 'medications') {
      throw UnsupportedError('Unexpected query of $table');
    }
    final medicationId = whereArgs!.single as String;
    return medications.containsKey(medicationId)
        ? [
            {'id': medicationId},
          ]
        : const [];
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'medications') {
      throw UnsupportedError('Unexpected insert into $table');
    }
    insertCalls.add(
      _InsertCall(
        table: table,
        values: Map<String, Object?>.of(values),
        conflictAlgorithm: conflictAlgorithm,
      ),
    );
    final medicationId = values['id']! as String;
    if (conflictAlgorithm == ConflictAlgorithm.replace &&
        medications.containsKey(medicationId)) {
      intakeIdsByMedication.remove(medicationId);
      observationIdsByMedication.remove(medicationId);
    }
    medications[medicationId] = Map<String, Object?>.of(values);
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'medications') {
      throw UnsupportedError('Unexpected update of $table');
    }
    final medicationId = whereArgs!.single as String;
    final existing = medications[medicationId];
    if (existing == null) return 0;
    updateCalls.add(
      _UpdateCall(
        table: table,
        values: Map<String, Object?>.of(values),
        where: where,
        whereArgs: List<Object?>.of(whereArgs),
      ),
    );
    existing.addAll(values);
    return 1;
  }
}

class _InsertCall {
  const _InsertCall({
    required this.table,
    required this.values,
    required this.conflictAlgorithm,
  });

  final String table;
  final Map<String, Object?> values;
  final ConflictAlgorithm? conflictAlgorithm;
}

class _UpdateCall {
  const _UpdateCall({
    required this.table,
    required this.values,
    required this.where,
    required this.whereArgs,
  });

  final String table;
  final Map<String, Object?> values;
  final String? where;
  final List<Object?> whereArgs;
}
