import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'keeps historical scalar and chosen multi-time intake statuses separate',
    () async {
      final day = DateTime(2026, 7, 19);
      final medication = _multiTimeMedication();
      final database = _IntakeDatabase()
        ..seed(
          medicationId: medication.id,
          scheduledAt: DateTime(2026, 7, 19, 8, 15),
          status: IntakeStatus.taken,
        );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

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
      final day = DateTime(2026, 7, 19);
      final medication = _multiTimeMedication();
      final database = _IntakeDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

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
      final day = DateTime(2026, 7, 19);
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
      final database = _IntakeDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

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
      final database = _IntakeDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.recordIntakeForSlot(
          medication: medication,
          slot: const MedicationScheduleSlot(
            id: 'unexpected',
            hour: 12,
            minute: 0,
          ),
          day: DateTime(2026, 7, 19),
          status: IntakeStatus.taken,
        ),
        throwsArgumentError,
      );
      expect(database.intakeEvents, isEmpty);
    },
  );

  test(
    'fails closed when edited daily-slot counts make weekly adherence impossible',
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
        createdAt: DateTime.utc(2026, 7, 1),
      );
      final database = _IntakeDatabase()
        ..seedMedication(medication)
        // These retained events can occur after a twice-daily plan is edited
        // to one documented daily time within the same report window.
        ..takenCount = 14;
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final report = await repository.weeklyReport(DateTime(2026, 7, 19));

      expect(report.adherenceAssessable, isFalse);
      expect(report.adherencePercent, 0);
      expect(
        report.limitations,
        contains('Einnahmeplan wurde im Berichtszeitraum geändert'),
      );
      expect(
        report.priorities,
        isNot(contains('Einnahmen konsistenter dokumentieren')),
      );
    },
  );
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

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _IntakeDatabase extends Fake implements Database {
  final intakeEvents = <Map<String, Object?>>[];
  final medications = <Map<String, Object?>>[];
  var takenCount = 0;

  void seedMedication(Medication medication) {
    medications.add(medication.toMap());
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
      return medications.map(Map<String, Object?>.of).toList();
    }
    if (table == 'profiles') return const [];
    if (table != 'intake_events') {
      throw UnsupportedError('Unexpected query of $table');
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
    if (sql.contains("COUNT(*) AS count FROM intake_events")) {
      return Future.value([
        {'count': takenCount},
      ]);
    }
    throw UnsupportedError('Unexpected raw query: $sql');
  }
}
