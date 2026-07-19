import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'editing a plan without intakes keeps its linked observations',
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
        ..linkObservation('medication-1', 'observation-1');
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.saveMedication(
        edited,
        intent: MedicationSaveIntent.update,
      );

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
      intent: MedicationSaveIntent.create,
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

  test(
    'creating a fresh plan leaves an archived source and its intakes untouched',
    () async {
      final source = _medication(
        id: 'archived-source',
        createdAt: DateTime.utc(2024, 1, 1),
        archivedAt: DateTime.utc(2024, 2, 1),
      );
      final freshPlan = Medication(
        id: 'fresh-plan',
        name: source.name,
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 30,
        isSupplement: false,
        createdAt: DateTime.utc(2026, 7, 19, 9),
      );
      final transaction = _MedicationTransaction()
        ..seedMedication(source.toMap())
        ..linkIntake(source.id, 'source-intake')
        ..linkObservation(source.id, 'source-observation');
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.saveMedication(
        freshPlan,
        intent: MedicationSaveIntent.create,
      );

      expect(transaction.updateCalls, isEmpty);
      expect(transaction.insertCalls, hasLength(1));
      expect(transaction.insertCalls.single.values['id'], freshPlan.id);
      expect(transaction.medications[source.id], source.toMap());
      expect(transaction.intakeIdsByMedication[source.id], ['source-intake']);
      expect(transaction.observationIdsByMedication[source.id], [
        'source-observation',
      ]);
    },
  );

  test(
    'documented intakes lock material plan edits without touching history',
    () async {
      final original = _medication(
        createdAt: DateTime.utc(2026, 7, 1),
      );
      final transaction = _MedicationTransaction()
        ..seedMedication(original.toMap())
        ..linkIntake('medication-1', 'intake-1')
        ..linkObservation('medication-1', 'observation-1');
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.saveMedication(
          _medication(
            hour: 9,
            createdAt: DateTime.utc(2026, 7, 1),
          ),
          intent: MedicationSaveIntent.update,
        ),
        throwsA(isA<MedicationPlanHistoryLocked>()),
      );

      expect(transaction.updateCalls, isEmpty);
      expect(transaction.medications['medication-1']!['schedule_hour'], 8);
      expect(transaction.intakeIdsByMedication['medication-1'], ['intake-1']);
      expect(transaction.observationIdsByMedication['medication-1'], [
        'observation-1',
      ]);
      expect(database.auditRows, isEmpty);
    },
  );

  test(
    'archive preserves linked history and makes its plan immutable',
    () async {
      final original = _medication(createdAt: DateTime.utc(2025, 7, 1));
      final archiveAt = DateTime.utc(2025, 7, 19, 12);
      final transaction = _MedicationTransaction()
        ..seedMedication(original.toMap())
        ..linkIntake('medication-1', 'intake-1')
        ..linkObservation('medication-1', 'observation-1');
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      expect(
        await repository.archiveMedication('medication-1', archiveAt),
        isTrue,
      );
      expect(
        transaction.medications['medication-1']!['archived_at'],
        archiveAt.toIso8601String(),
      );
      expect(transaction.intakeIdsByMedication['medication-1'], ['intake-1']);
      expect(transaction.observationIdsByMedication['medication-1'], [
        'observation-1',
      ]);
      expect(
        transaction.deleteCalls.map((call) => call.table),
        ['recommendations'],
      );
      expect(database.auditRows.single['action'], 'schedule_archived');

      expect(
        await repository.archiveMedication(
          'medication-1',
          DateTime.utc(2025, 7, 20),
        ),
        isFalse,
      );
      await expectLater(
        repository.saveMedication(
          original.withArchivedAt(DateTime.utc(2025, 7, 21)),
          intent: MedicationSaveIntent.update,
        ),
        throwsA(isA<MedicationPlanArchived>()),
      );

      expect(
        transaction.medications['medication-1']!['archived_at'],
        archiveAt.toIso8601String(),
      );
      expect(database.auditRows.map((row) => row['action']), [
        'schedule_archived',
      ]);
    },
  );

  test('archive rejects future and pre-creation timestamps', () async {
    final original = _medication(createdAt: DateTime.utc(2025, 7, 1));
    final transaction = _MedicationTransaction()..seedMedication(
      original.toMap(),
    );
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await expectLater(
      repository.archiveMedication(
        original.id,
        DateTime.now().add(const Duration(minutes: 1)),
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.archiveMedication(original.id, DateTime.utc(2025, 6, 30)),
      throwsArgumentError,
    );

    expect(transaction.medications[original.id]!['archived_at'], isNull);
    expect(transaction.updateCalls, isEmpty);
    expect(database.auditRows, isEmpty);
  });

  test('permanent deletion is explicit and cascades linked history', () async {
    final original = _medication(createdAt: DateTime.utc(2026, 7, 1));
    final transaction = _MedicationTransaction()
      ..seedMedication(original.toMap())
      ..linkIntake('medication-1', 'intake-1')
      ..linkObservation('medication-1', 'observation-1');
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.permanentlyDeleteMedication('medication-1');

    expect(transaction.medications, isEmpty);
    expect(transaction.intakeIdsByMedication, isEmpty);
    expect(transaction.observationIdsByMedication, isEmpty);
    expect(transaction.deleteCalls.map((call) => call.table), [
      'medications',
      'recommendations',
    ]);
    expect(database.auditRows.single['action'], 'schedule_deleted');
  });

  test('an update cannot recreate a permanently deleted medication', () async {
    final original = _medication(createdAt: DateTime.utc(2025, 7, 1));
    final transaction = _MedicationTransaction()..seedMedication(
      original.toMap(),
    );
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.permanentlyDeleteMedication(original.id);

    await expectLater(
      repository.saveMedication(
        original,
        intent: MedicationSaveIntent.update,
      ),
      throwsStateError,
    );

    expect(transaction.medications, isEmpty);
    expect(transaction.insertCalls, isEmpty);
    expect(database.auditRows.map((row) => row['action']), [
      'schedule_deleted',
    ]);
  });

  test('historical observations are allowed only before archive or end', () async {
    final archived = _medication(
      createdAt: DateTime.utc(2025, 7, 1),
      archivedAt: DateTime.utc(2025, 7, 19, 12),
    );
    final transaction = _MedicationTransaction()..seedMedication(
      archived.toMap(),
    );
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.saveMedicationObservation(
      MedicationObservation(
        id: 'before-archive',
        medicationId: archived.id,
        recordedAt: DateTime.utc(2025, 7, 19, 11),
        text: 'Documented before archive',
        severity: 2,
      ),
    );
    await expectLater(
      repository.saveMedicationObservation(
        MedicationObservation(
          id: 'after-archive',
          medicationId: archived.id,
          recordedAt: DateTime.utc(2025, 7, 19, 12),
          text: 'Too late',
          severity: 2,
        ),
      ),
      throwsA(isA<MedicationObservationOutsidePlanWindow>()),
    );

    expect(transaction.insertedObservations.single['id'], 'before-archive');
    expect(database.auditRows.map((row) => row['action']), [
      'observation_saved',
    ]);
  });

  test('repository rejects a future direct medication observation', () async {
    final medication = _medication(createdAt: DateTime.utc(2025, 7, 1));
    final transaction = _MedicationTransaction()..seedMedication(
      medication.toMap(),
    );
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await expectLater(
      repository.saveMedicationObservation(
        MedicationObservation(
          id: 'future-observation',
          medicationId: medication.id,
          recordedAt: DateTime.now().add(const Duration(minutes: 1)),
          text: 'Cannot be documented yet',
          severity: 2,
        ),
      ),
      throwsA(isA<MedicationObservationOutsidePlanWindow>()),
    );

    expect(transaction.insertedObservations, isEmpty);
    expect(database.auditRows, isEmpty);
  });
}

Medication _medication({
  String id = 'medication-1',
  String name = 'Morning plan',
  int hour = 8,
  DateTime? archivedAt,
  required DateTime createdAt,
}) => Medication(
  id: id,
  name: name,
  ingredients: const [
    MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
  ],
  scheduleHour: hour,
  scheduleMinute: 30,
  isSupplement: false,
  createdAt: createdAt,
  archivedAt: archivedAt,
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
  final insertedObservations = <Map<String, Object?>>[];
  final insertCalls = <_InsertCall>[];
  final updateCalls = <_UpdateCall>[];
  final deleteCalls = <_DeleteCall>[];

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
    if (table == 'intake_events') {
      final medicationId = whereArgs!.single as String;
      return [
        for (final intakeId in intakeIdsByMedication[medicationId] ?? const [])
          {'id': intakeId},
      ];
    }
    if (table != 'medications') throw UnsupportedError('Unexpected query of $table');
    final medicationId = whereArgs!.single as String;
    final medication = medications[medicationId];
    if (medication == null) return const [];
    if (columns == null) return [Map<String, Object?>.of(medication)];
    return [
      {
        for (final column in columns) column: medication[column],
      },
    ];
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table == 'medication_observations') {
      insertedObservations.add(Map<String, Object?>.of(values));
      return insertedObservations.length;
    }
    if (table != 'medications') throw UnsupportedError('Unexpected insert into $table');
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

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    deleteCalls.add(
      _DeleteCall(table: table, where: where, whereArgs: whereArgs),
    );
    if (table == 'recommendations') return 0;
    if (table != 'medications' || whereArgs == null) {
      throw UnsupportedError('Unexpected delete from $table');
    }
    final medicationId = whereArgs.single as String;
    if (medications.remove(medicationId) == null) return 0;
    intakeIdsByMedication.remove(medicationId);
    observationIdsByMedication.remove(medicationId);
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

class _DeleteCall {
  const _DeleteCall({
    required this.table,
    required this.where,
    required this.whereArgs,
  });

  final String table;
  final String? where;
  final List<Object?>? whereArgs;
}
