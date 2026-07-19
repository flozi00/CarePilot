import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/core/time/local_calendar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'keeps historical scalar and chosen multi-time intake statuses separate',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(day.year, day.month, day.day, 8, 15),
          status: IntakeStatus.taken,
        );
      final repository = _intakeRepository(database, day);

      await repository.recordIntakeForSlot(
        medication: medication,
        slot: medication.dailyScheduleSlots.last,
        day: day,
        status: IntakeStatus.missed,
      );

      expect(await repository.intakeStatusByScheduledMinuteForDay(day), {
        medication.id: {
          8 * 60 + 15: IntakeStatus.taken,
          20 * 60: IntakeStatus.missed,
        },
      });
      expect(await repository.intakeStatusForDay(day), {
        medication.id: IntakeStatus.taken,
      });
    },
  );

  test(
    'legacy intake API records the first effective multi-time slot',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day);

      await repository.recordIntake(
        medication: medication,
        day: day,
        status: IntakeStatus.unknown,
      );

      expect(await repository.intakeStatusByScheduledMinuteForDay(day), {
        medication.id: {8 * 60 + 15: IntakeStatus.unknown},
      });
    },
  );

  test(
    'documents an imported legacy plan with unresolved dose syntax',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = Medication(
        id: 'legacy-medication',
        name: 'Legacy plan',
        ingredients: const [
          MedicationIngredient(
            name: 'Own blend',
            amount: 1000000000,
            unit: 'custom serving unit',
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 30,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 4, 2),
      );
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day);

      await repository.recordIntake(
        medication: medication,
        day: day,
        status: IntakeStatus.taken,
      );

      expect(await repository.intakeStatusByScheduledMinuteForDay(day), {
        medication.id: {8 * 60 + 30: IntakeStatus.taken},
      });
    },
  );

  test(
    'rejects recording an intake for a slot outside the saved plan',
    () async {
      final medication = _multiTimeMedication();
      final day = localDayStart(DateTime.now());
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day);

      await expectLater(
        repository.recordIntakeForSlot(
          medication: medication,
          slot: const MedicationScheduleSlot(
            id: 'unexpected',
            hour: 12,
            minute: 0,
          ),
          day: day,
          status: IntakeStatus.taken,
        ),
        throwsArgumentError,
      );
      expect(database.intakeEvents, isEmpty);
    },
  );

  test(
    'rejects a stale slot after the saved plan was retimed',
    () async {
      final day = localDayStart(DateTime.now());
      final staleMedication = _multiTimeMedication();
      final storedMedication = Medication(
        id: staleMedication.id,
        name: staleMedication.name,
        ingredients: staleMedication.ingredients,
        scheduleHour: 20,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: staleMedication.createdAt,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
          MedicationScheduleSlot(id: 'morning', hour: 9, minute: 15),
        ],
      );
      final database = _IntakeDatabase()..seedMedication(storedMedication);
      final repository = _intakeRepository(database, day);

      await expectLater(
        repository.recordIntakeForSlot(
          medication: staleMedication,
          slot: staleMedication.dailyScheduleSlots.first,
          day: day,
          status: IntakeStatus.taken,
        ),
        throwsArgumentError,
      );

      expect(database.intakeEvents, isEmpty);
    },
  );

  test('rejects intake documentation for a non-current local day', () async {
    final day = localDayStart(DateTime.now());
    final medication = _multiTimeMedication();
    final database = _IntakeDatabase()..seedMedication(medication);
    final repository = _intakeRepository(database, day);

    await expectLater(
      repository.recordIntakeForSlot(
        medication: medication,
        slot: medication.dailyScheduleSlots.first,
        day: localDayOffset(day, 1),
        status: IntakeStatus.taken,
      ),
      throwsArgumentError,
    );

    expect(database.intakeEvents, isEmpty);
  });

  test(
    'rejects every status for a later planned time on the current day',
    () async {
      final now = DateTime(2026, 7, 19, 9);
      final day = localDayStart(now);
      final medication = _multiTimeMedication();
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day, now: now);
      final futureSlot = medication.dailyScheduleSlots.last;

      for (final status in IntakeStatus.values) {
        await expectLater(
          repository.recordIntakeForSlot(
            medication: medication,
            slot: futureSlot,
            day: day,
            status: status,
          ),
          throwsA(isA<MedicationIntakeNotDueYet>()),
        );
      }

      expect(database.intakeEvents, isEmpty);
    },
  );

  test('allows intake documentation exactly at the planned time', () async {
    final now = DateTime(2026, 7, 19, 20);
    final day = localDayStart(now);
    final medication = _multiTimeMedication();
    final database = _IntakeDatabase()..seedMedication(medication);
    final repository = _intakeRepository(database, day, now: now);
    final slot = medication.dailyScheduleSlots.last;

    await repository.recordIntakeForSlot(
      medication: medication,
      slot: slot,
      day: day,
      status: IntakeStatus.taken,
    );

    expect(database.intakeEvents, hasLength(1));
    expect(database.intakeEvents.single['status'], IntakeStatus.taken.name);
  });

  test(
    'rejects a stale pre-archive plan without writing an intake',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        ..archiveMedication(medication.id, DateTime.now());
      final repository = _intakeRepository(database, day);

      await expectLater(
        repository.recordIntakeForSlot(
          medication: medication,
          slot: medication.dailyScheduleSlots.first,
          day: day,
          status: IntakeStatus.taken,
        ),
        throwsStateError,
      );

      expect(database.intakeEvents, isEmpty);
    },
  );

  test(
    'rejects stale Undo after its plan is archived',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final slot = medication.dailyScheduleSlots.first;
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day);
      final write = await repository.recordIntakeForSlot(
        medication: medication,
        slot: slot,
        day: day,
        status: IntakeStatus.taken,
      );

      database.archiveMedication(medication.id, DateTime.now());

      await expectLater(
        repository.restoreIntakeForSlot(
          medication: medication,
          slot: slot,
          day: day,
          expectedEventId: write.eventId,
          previousEvent: write.previousEvent,
        ),
        throwsStateError,
      );

      expect(database.intakeEvents.single['id'], write.eventId);
    },
  );

  test(
    'captures and restores the exact pre-write intake status for Undo',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final slot = medication.dailyScheduleSlots.first;
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(
            day.year,
            day.month,
            day.day,
            slot.hour,
            slot.minute,
          ),
          status: IntakeStatus.missed,
        );
      final previousId = database.intakeEvents.single['id'];
      final previousRecordedAt = database.intakeEvents.single['recorded_at'];
      final repository = _intakeRepository(database, day);

      final write = await repository.recordIntakeForSlot(
        medication: medication,
        slot: slot,
        day: day,
        status: IntakeStatus.taken,
      );

      expect(write.previousEvent?.id, previousId);
      expect(write.previousEvent?.status, IntakeStatus.missed);
      expect(write.previousEvent?.recordedAt, previousRecordedAt);
      expect(database.intakeEvents.single['id'], write.eventId);
      expect(database.intakeEvents.single['status'], IntakeStatus.taken.name);

      final restored = await repository.restoreIntakeForSlot(
        medication: medication,
        slot: slot,
        day: day,
        expectedEventId: write.eventId,
        previousEvent: write.previousEvent,
      );

      expect(restored, isTrue);
      expect(database.intakeEvents.single['id'], previousId);
      expect(database.intakeEvents.single['status'], IntakeStatus.missed.name);
      expect(database.intakeEvents.single['recorded_at'], previousRecordedAt);
    },
  );

  test(
    'Undo restores a chained replacement and removes only its exact event',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final slot = medication.dailyScheduleSlots.first;
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day);

      final originalWrite = await repository.recordIntakeForSlot(
        medication: medication,
        slot: slot,
        day: day,
        status: IntakeStatus.taken,
      );
      final originalRecordedAt = database.intakeEvents.single['recorded_at'];
      final replacementWrite = await repository.recordIntakeForSlot(
        medication: medication,
        slot: slot,
        day: day,
        status: IntakeStatus.missed,
      );

      expect(originalWrite.previousEvent, isNull);
      expect(
        await repository.restoreIntakeForSlot(
          medication: medication,
          slot: slot,
          day: day,
          expectedEventId: originalWrite.eventId,
          previousEvent: originalWrite.previousEvent,
        ),
        isFalse,
      );
      expect(database.intakeEvents.single['id'], replacementWrite.eventId);
      expect(database.intakeEvents.single['status'], IntakeStatus.missed.name);

      expect(
        await repository.restoreIntakeForSlot(
          medication: medication,
          slot: slot,
          day: day,
          expectedEventId: replacementWrite.eventId,
          previousEvent: replacementWrite.previousEvent,
        ),
        isTrue,
      );
      expect(database.intakeEvents.single['id'], originalWrite.eventId);
      expect(database.intakeEvents.single['status'], IntakeStatus.taken.name);
      expect(database.intakeEvents.single['recorded_at'], originalRecordedAt);

      expect(
        await repository.restoreIntakeForSlot(
          medication: medication,
          slot: slot,
          day: day,
          expectedEventId: originalWrite.eventId,
          previousEvent: originalWrite.previousEvent,
        ),
        isTrue,
      );
      expect(database.intakeEvents, isEmpty);
    },
  );

  test(
    'rejects malformed prior records without changing the current intake',
    () async {
      final day = localDayStart(DateTime.now());
      final medication = _multiTimeMedication();
      final slot = medication.dailyScheduleSlots.first;
      final database = _IntakeDatabase()..seedMedication(medication);
      final repository = _intakeRepository(database, day);
      final write = await repository.recordIntakeForSlot(
        medication: medication,
        slot: slot,
        day: day,
        status: IntakeStatus.taken,
      );

      await expectLater(
        repository.restoreIntakeForSlot(
          medication: medication,
          slot: slot,
          day: day,
          expectedEventId: write.eventId,
          previousEvent: const MedicationIntakePreviousEvent(
            id: 'prior-intake',
            status: IntakeStatus.missed,
            recordedAt: 'not a timestamp',
          ),
        ),
        throwsArgumentError,
      );

      expect(database.intakeEvents.single['id'], write.eventId);
      expect(database.intakeEvents.single['status'], IntakeStatus.taken.name);
    },
  );

  test(
    'weekly adherence ignores pre-creation, off-slot, and post-archive events',
    () async {
      final medication = Medication(
        id: 'retimed-plan',
        name: 'Retimed plan',
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'current-morning', hour: 8, minute: 0),
        ],
        isSupplement: false,
        createdAt: DateTime(2026, 7, 13, 9),
        archivedAt: DateTime(2026, 7, 19, 7),
      );
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 14, 8),
          status: IntakeStatus.taken,
        )
        // These rows can survive an old or corrupt import, but none belongs
        // to an eligible current-plan occurrence.
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 13, 8),
          status: IntakeStatus.taken,
        )
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 14, 9),
          status: IntakeStatus.taken,
        )
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 19, 8),
          status: IntakeStatus.taken,
        );
      final repository = _intakeRepository(
        database,
        DateTime(2026, 7, 19),
        now: DateTime(2026, 7, 19, 23, 59, 59),
      );

      final report = await repository.weeklyReport(DateTime(2026, 7, 19));

      expect(report.adherenceAssessable, isTrue);
      expect(report.adherencePercent, 20);
    },
  );

  test(
    'counts a taken occurrence before same-day archive once in adherence',
    () async {
      final medication = Medication(
        id: 'archived-today',
        name: 'Archived at noon',
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime(2026, 7, 19),
        startDate: DateTime(2026, 7, 19),
        archivedAt: DateTime(2026, 7, 19, 12),
      );
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        // The 08:00 intake occurred before this plan was archived at noon.
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 19, 8),
          status: IntakeStatus.taken,
        );
      final repository = _intakeRepository(
        database,
        DateTime(2026, 7, 19),
        now: DateTime(2026, 7, 19, 23, 59, 59),
      );

      final report = await repository.weeklyReport(DateTime(2026, 7, 19));

      expect(report.adherenceAssessable, isTrue);
      expect(report.adherencePercent, 100);
      expect(
        report.limitations,
        isNot(contains('Einnahmeplan wurde im Berichtszeitraum geändert')),
      );
    },
  );

  test(
    'current-day adherence excludes later plan times until they are due',
    () async {
      final now = DateTime(2026, 7, 19, 9);
      final medication = Medication(
        id: 'current-day-plan',
        name: 'Twice daily',
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
        ],
        isSupplement: false,
        createdAt: DateTime(2026, 7, 19),
        startDate: DateTime(2026, 7, 19),
      );
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 19, 8),
          status: IntakeStatus.taken,
        );
      final repository = _intakeRepository(database, now, now: now);

      final report = await repository.weeklyReport(now);

      expect(report.adherenceAssessable, isTrue);
      expect(report.adherencePercent, 100);
    },
  );

  test('historical adherence retains all completed report-day slots', () async {
    final reportEnd = DateTime(2026, 7, 19);
    final medication = Medication(
      id: 'historical-plan',
      name: 'Twice daily',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      scheduleSlots: const [
        MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
        MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
      ],
      isSupplement: false,
      createdAt: reportEnd,
      startDate: reportEnd,
    );
    final database = _IntakeDatabase()
      ..seedMedication(medication)
      ..seed(
        medicationId: medication.id,
        scheduledAt: DateTime(2026, 7, 19, 8),
        status: IntakeStatus.taken,
      );
    final repository = _intakeRepository(
      database,
      reportEnd,
      now: DateTime(2026, 7, 20, 9),
    );

    final report = await repository.weeklyReport(reportEnd);

    expect(report.adherenceAssessable, isTrue);
    expect(report.adherencePercent, 50);
  });
}

Medication _multiTimeMedication() => Medication(
  id: 'medication-1',
  name: 'Daily plan',
  ingredients: const [
    MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
  ],
  scheduleHour: 20,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2026, 7, 1),
  scheduleSlots: const [
    MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
    MedicationScheduleSlot(id: 'morning', hour: 8, minute: 15),
  ],
);

CarePilotRepository _intakeRepository(
  _IntakeDatabase database,
  DateTime day, {
  DateTime? now,
}) {
  final localNow = now ?? DateTime(day.year, day.month, day.day, 23, 59, 59);
  return CarePilotRepository(
    _TestCarePilotDatabase(database),
    clock: () => localNow,
  );
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _IntakeDatabase extends Fake implements Database {
  final intakeEvents = <Map<String, Object?>>[];
  final medications = <Map<String, Object?>>[];

  void seedMedication(Medication medication) {
    medications.add(medication.toMap());
  }

  void archiveMedication(String id, DateTime archivedAt) {
    final medication = medications.singleWhere((row) => row['id'] == id);
    medication['archived_at'] = archivedAt.toUtc().toIso8601String();
  }

  void seed({
    required String medicationId,
    required DateTime scheduledAt,
    required IntakeStatus status,
  }) {
    intakeEvents.add({
      'id': 'historical-${intakeEvents.length}',
      'medication_id': medicationId,
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'recorded_at': scheduledAt.toUtc().toIso8601String(),
      'status': status.name,
    });
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table == 'audit_events') return 1;
    if (table != 'intake_events') {
      throw UnsupportedError('Unexpected insert into $table');
    }
    final medicationId = values['medication_id']! as String;
    final scheduledAt = values['scheduled_at']! as String;
    final existingIndex = intakeEvents.indexWhere(
      (event) =>
          event['medication_id'] == medicationId &&
          event['scheduled_at'] == scheduledAt,
    );
    if (existingIndex >= 0 && conflictAlgorithm == ConflictAlgorithm.replace) {
      intakeEvents[existingIndex] = Map<String, Object?>.of(values);
    } else {
      intakeEvents.add(Map<String, Object?>.of(values));
    }
    return 1;
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => action(_IntakeTransaction(this));

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final index = _intakeEventIndex(table, where, whereArgs);
    if (index == -1) return 0;
    intakeEvents.removeAt(index);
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
    final index = _intakeEventIndex(table, where, whereArgs);
    if (index == -1) return 0;
    intakeEvents[index].addAll(values);
    return 1;
  }

  int _intakeEventIndex(
    String table,
    String? where,
    List<Object?>? whereArgs,
  ) {
    if (table != 'intake_events' ||
        where != 'id = ? AND medication_id = ? AND scheduled_at = ?' ||
        whereArgs == null ||
        whereArgs.length != 3) {
      throw UnsupportedError('Unexpected intake event write');
    }
    final eventId = whereArgs[0];
    final medicationId = whereArgs[1];
    final scheduledAt = whereArgs[2];
    return intakeEvents.indexWhere(
      (event) =>
          event['id'] == eventId &&
          event['medication_id'] == medicationId &&
          event['scheduled_at'] == scheduledAt,
    );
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
    if (table == 'medications') {
      if (where == 'id = ?') {
        final id = whereArgs!.single;
        return medications
            .where((medication) => medication['id'] == id)
            .map(Map<String, Object?>.of)
            .toList();
      }
      return medications.map(Map<String, Object?>.of).toList();
    }
    if (table == 'profiles') return const [];
    if (table != 'intake_events') {
      throw UnsupportedError('Unexpected query of $table');
    }
    if (where == 'medication_id = ? AND scheduled_at = ?') {
      final medicationId = whereArgs![0];
      final scheduledAt = whereArgs[1];
      return intakeEvents
          .where(
            (event) =>
                event['medication_id'] == medicationId &&
                event['scheduled_at'] == scheduledAt,
          )
          .map(Map<String, Object?>.of)
          .toList();
    }
    final start = whereArgs![0]! as String;
    final end = whereArgs[1]! as String;
    final rows =
        intakeEvents
            .where((event) {
              final scheduledAt = event['scheduled_at']! as String;
              return scheduledAt.compareTo(start) >= 0 &&
                  scheduledAt.compareTo(end) < 0;
            })
            .map(Map<String, Object?>.of)
            .toList()
          ..sort(
            (first, second) => (first['scheduled_at']! as String).compareTo(
              second['scheduled_at']! as String,
            ),
          );
    return rows;
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    if (sql.contains('SELECT m.id AS summary_meal_id')) {
      return Future.value(const []);
    }
    if (sql.contains('FROM quick_nutrition_entries q')) {
      return Future.value(const []);
    }
    throw UnsupportedError('Unexpected raw query: $sql');
  }
}

class _IntakeTransaction extends Fake implements Transaction {
  _IntakeTransaction(this._database);

  final _IntakeDatabase _database;

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database.insert(
    table,
    values,
    nullColumnHack: nullColumnHack,
    conflictAlgorithm: conflictAlgorithm,
  );

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) => _database.delete(table, where: where, whereArgs: whereArgs);

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database.update(
    table,
    values,
    where: where,
    whereArgs: whereArgs,
    conflictAlgorithm: conflictAlgorithm,
  );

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
  }) => _database.query(
    table,
    distinct: distinct,
    columns: columns,
    where: where,
    whereArgs: whereArgs,
    groupBy: groupBy,
    having: having,
    orderBy: orderBy,
    limit: limit,
    offset: offset,
  );
}
