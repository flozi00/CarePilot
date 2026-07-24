import 'package:carepilot/core/catalog/catalog_search_models.dart';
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

  test('saving plans refreshes the names-only personal search index', () async {
    final transaction = _MedicationTransaction();
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final initial = Medication(
      id: 'personal-name-plan',
      name: 'Morning magnesium drops',
      ingredients: const [
        MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: true,
      createdAt: DateTime.utc(2026, 7, 19),
    );

    await repository.saveMedication(
      initial,
      intent: MedicationSaveIntent.create,
    );

    expect(
      transaction.personalSearchTerms[initial.id]!.map(
        (row) => (row['name_kind'], row['display_name']),
      ),
      containsAll([
        ('supplement_product', 'Morning magnesium drops'),
        ('ingredient', 'Magnesium'),
      ]),
    );
    expect(
      transaction.personalSearchTerms[initial.id]!.map((row) => row.keys),
      everyElement(
        allOf(
          isNot(contains('schedule_hour')),
          isNot(contains('ingredients_json')),
          isNot(contains('metadata_json')),
        ),
      ),
    );

    final edited = Medication.fromMap({
      ...initial.toMap(),
      'name': 'Evening magnesium drops',
    });
    await repository.saveMedication(
      edited,
      intent: MedicationSaveIntent.update,
    );

    expect(
      transaction.personalSearchTerms[initial.id]!.map(
        (row) => row['display_name'],
      ),
      contains('Evening magnesium drops'),
    );
    expect(
      transaction.personalSearchTerms[initial.id]!.map(
        (row) => row['display_name'],
      ),
      isNot(contains('Morning magnesium drops')),
    );

    await repository.permanentlyDeleteMedication(initial.id);
    expect(transaction.personalSearchTerms, isEmpty);
  });

  test(
    'personal index preserves full names alongside shared token rows',
    () async {
      final transaction = _MedicationTransaction();
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final medication = Medication(
        id: 'shared-token-plan',
        name: 'Magnesium blend',
        ingredients: const [
          MedicationIngredient(
            name: 'Citrate magnesium',
            amount: 100,
            unit: 'mg',
          ),
          MedicationIngredient(
            name: 'Oxide magnesium',
            amount: 100,
            unit: 'mg',
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2026, 7, 19),
      );

      await repository.saveMedication(
        medication,
        intent: MedicationSaveIntent.create,
      );

      final rows = transaction.personalSearchTerms[medication.id]!;
      expect(
        rows.where(
          (row) =>
              row['term_kind'] == 'name' &&
              row['normalized_term'] == 'citrate magnesium',
        ),
        isNotEmpty,
      );
      expect(
        rows.where(
          (row) =>
              row['term_kind'] == 'name' &&
              row['normalized_term'] == 'oxide magnesium',
        ),
        isNotEmpty,
      );
      expect(
        rows.where(
          (row) =>
              row['term_kind'] == 'token' &&
              row['normalized_term'] == 'magnesium',
        ),
        hasLength(3),
      );
      expect(
        rows.where(
          (row) =>
              row['name_kind'] == 'supplement_product' &&
              row['term_kind'] == 'token' &&
              row['normalized_term'] == 'magnesium',
        ),
        hasLength(1),
      );
    },
  );

  test(
    'personal name search keeps relevance ahead of archived status',
    () async {
      final transaction = _MedicationTransaction();
      final database = _MedicationDatabase(transaction);
      String? query;
      List<Object?>? arguments;
      database.personalNameSearch = (sql, values) async {
        query = sql;
        arguments = values;
        return const [
          {
            'normalized_name': 'citrate magnesium',
            'display_name': 'Citrate magnesium',
            'match_rank': 1,
            'active_rank': 1,
            'plan_count': 4,
            'latest_created_at': '2026-07-19T00:00:00.000Z',
          },
          {
            'normalized_name': 'magnesium citrate',
            'display_name': 'Magnesium citrate',
            'match_rank': 2,
            'active_rank': 1,
            'plan_count': 1,
            'latest_created_at': '2026-07-18T00:00:00.000Z',
          },
          {
            'normalized_name': 'magnesium',
            'display_name': 'Magnesium',
            'match_rank': 3,
            'active_rank': 0,
            'plan_count': 1,
            'latest_created_at': '2020-01-01T00:00:00.000Z',
          },
        ];
      };
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final results = await repository.searchPersonalMedicationNames(
        'magnesium',
        kind: PersonalMedicationSearchKind.ingredient,
        limit: 2,
      );

      expect(results, ['Magnesium', 'Magnesium citrate']);
      expect(query, contains("pst.term_kind = 'name'"));
      expect(arguments, contains('ingredient'));
    },
  );

  test('archiving synchronizes a promoted personal-name index plan', () async {
    final transaction = _MedicationTransaction();
    _seedPersonalIndexWindow(transaction);
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.archiveMedication(
      'active-plan-0',
      DateTime.utc(2026, 7, 1),
    );

    expect(transaction.personalSearchTerms, contains('archived-promoted-plan'));
  });

  test('deleting synchronizes a promoted personal-name index plan', () async {
    final transaction = _MedicationTransaction();
    _seedPersonalIndexWindow(transaction);
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.permanentlyDeleteMedication('active-plan-0');

    expect(transaction.personalSearchTerms, contains('archived-promoted-plan'));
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
      final original = _medication(createdAt: DateTime.utc(2026, 7, 1));
      final transaction = _MedicationTransaction()
        ..seedMedication(original.toMap())
        ..linkIntake('medication-1', 'intake-1')
        ..linkObservation('medication-1', 'observation-1');
      final database = _MedicationDatabase(transaction);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.saveMedication(
          _medication(hour: 9, createdAt: DateTime.utc(2026, 7, 1)),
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
      expect(transaction.deleteCalls.map((call) => call.table), [
        'recommendations',
      ]);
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
    final transaction = _MedicationTransaction()
      ..seedMedication(original.toMap());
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
    final transaction = _MedicationTransaction()
      ..seedMedication(original.toMap());
    final database = _MedicationDatabase(transaction);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.permanentlyDeleteMedication(original.id);

    await expectLater(
      repository.saveMedication(original, intent: MedicationSaveIntent.update),
      throwsStateError,
    );

    expect(transaction.medications, isEmpty);
    expect(transaction.insertCalls, isEmpty);
    expect(database.auditRows.map((row) => row['action']), [
      'schedule_deleted',
    ]);
  });

  test(
    'historical observations are allowed only before archive or end',
    () async {
      final archived = _medication(
        createdAt: DateTime.utc(2025, 7, 1),
        archivedAt: DateTime.utc(2025, 7, 19, 12),
      );
      final transaction = _MedicationTransaction()
        ..seedMedication(archived.toMap());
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
    },
  );

  test('repository rejects a future direct medication observation', () async {
    final medication = _medication(createdAt: DateTime.utc(2025, 7, 1));
    final transaction = _MedicationTransaction()
      ..seedMedication(medication.toMap());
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

void _seedPersonalIndexWindow(_MedicationTransaction transaction) {
  for (var index = 0; index < 250; index++) {
    transaction.seedMedication(
      _medication(
        id: 'active-plan-$index',
        createdAt: DateTime.utc(2025, 1, 1).add(Duration(days: index)),
      ).toMap(),
    );
  }
  transaction.seedMedication(
    _medication(
      id: 'archived-promoted-plan',
      createdAt: DateTime.utc(2026, 6, 1),
      archivedAt: DateTime.utc(2026, 6, 2),
    ).toMap(),
  );
}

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
  Future<List<Map<String, Object?>>> Function(String, List<Object?>?)?
  personalNameSearch;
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

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    final search = personalNameSearch;
    if (search == null) throw UnsupportedError('Unexpected raw query');
    return search(sql, arguments);
  }
}

class _MedicationTransaction extends Fake implements Transaction {
  final medications = <String, Map<String, Object?>>{};
  final personalSearchTerms = <String, List<Map<String, Object?>>>{};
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
    if (table != 'medications') {
      throw UnsupportedError('Unexpected query of $table');
    }
    if (whereArgs == null) {
      final rows = medications.values.map(Map<String, Object?>.of).toList()
        ..sort((left, right) {
          final archived = (left['archived_at'] == null ? 0 : 1).compareTo(
            right['archived_at'] == null ? 0 : 1,
          );
          if (archived != 0) return archived;
          final createdAt = (right['created_at'] as String).compareTo(
            left['created_at'] as String,
          );
          if (createdAt != 0) return createdAt;
          return (left['id'] as String).compareTo(right['id'] as String);
        });
      return limit == null ? rows : rows.take(limit).toList(growable: false);
    }
    final medicationId = whereArgs.single as String;
    final medication = medications[medicationId];
    if (medication == null) return const [];
    if (columns == null) return [Map<String, Object?>.of(medication)];
    return [
      {for (final column in columns) column: medication[column]},
    ];
  }

  @override
  Batch batch() => _MedicationBatch(this);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table == 'medication_personal_search_terms') {
      final medicationId = values['medication_id']! as String;
      final rows = personalSearchTerms.putIfAbsent(
        medicationId,
        () => <Map<String, Object?>>[],
      );
      final duplicate = rows.any(
        (row) =>
            row['name_kind'] == values['name_kind'] &&
            row['normalized_name'] == values['normalized_name'] &&
            row['term_kind'] == values['term_kind'] &&
            row['normalized_term'] == values['normalized_term'],
      );
      if (duplicate && conflictAlgorithm == ConflictAlgorithm.ignore) return 0;
      rows.add(Map<String, Object?>.of(values));
      return 1;
    }
    if (table == 'medication_observations') {
      insertedObservations.add(Map<String, Object?>.of(values));
      return insertedObservations.length;
    }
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

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    if (table == 'medication_personal_search_terms') {
      if (whereArgs == null) {
        personalSearchTerms.clear();
      } else if (where == 'medication_id = ?') {
        personalSearchTerms.remove(whereArgs.single);
      }
      return 0;
    }
    deleteCalls.add(
      _DeleteCall(table: table, where: where, whereArgs: whereArgs),
    );
    if (table == 'recommendations') return 0;
    if (table != 'medications' || whereArgs == null) {
      throw UnsupportedError('Unexpected delete from $table');
    }
    final medicationId = whereArgs.single as String;
    if (medications.remove(medicationId) == null) return 0;
    personalSearchTerms.remove(medicationId);
    intakeIdsByMedication.remove(medicationId);
    observationIdsByMedication.remove(medicationId);
    return 1;
  }
}

class _MedicationBatch extends Fake implements Batch {
  _MedicationBatch(this._transaction);

  final _MedicationTransaction _transaction;
  final _inserts =
      <
        ({
          String table,
          Map<String, Object?> values,
          String? nullColumnHack,
          ConflictAlgorithm? conflictAlgorithm,
        })
      >[];

  @override
  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    _inserts.add((
      table: table,
      values: Map<String, Object?>.of(values),
      nullColumnHack: nullColumnHack,
      conflictAlgorithm: conflictAlgorithm,
    ));
  }

  @override
  Future<List<Object?>> commit({
    bool? exclusive,
    bool? noResult,
    bool? continueOnError,
  }) async {
    final results = <Object?>[];
    for (final insert in _inserts) {
      results.add(
        await _transaction.insert(
          insert.table,
          insert.values,
          nullColumnHack: insert.nullColumnHack,
          conflictAlgorithm: insert.conflictAlgorithm,
        ),
      );
    }
    _inserts.clear();
    return noResult == true ? const [] : results;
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
