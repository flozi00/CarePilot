import 'dart:convert';

import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  Medication plan({
    MedicationSupplySnapshot? supply,
    List<MedicationScheduleSlot>? scheduleSlots,
    DateTime? createdAt,
  }) => Medication(
    id: 'medication-1',
    name: 'Documented plan',
    ingredients: const [
      MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
    ],
    scheduleHour: 8,
    scheduleMinute: 0,
    isSupplement: false,
    createdAt: createdAt ?? DateTime.utc(2025, 7, 1),
    supply: supply,
    scheduleSlots: scheduleSlots,
  );

  test('supply snapshot round-trips through backup normalization', () {
    final snapshot = MedicationSupplySnapshot(
      packQuantity: 30,
      countedQuantity: 24,
      unitsPerDocumentedIntake: 1,
      documentedAt: DateTime.utc(2025, 7, 2, 9),
      reorderAtQuantity: 5,
    );

    final rows = const MedicationBackupRowNormalizer().normalize([
      plan(supply: snapshot).toMap(),
    ]);
    final restored = Medication.fromMap(rows.single);

    expect(restored.supply, isNotNull);
    expect(restored.supply!.packQuantity, 30);
    expect(restored.supply!.countedQuantity, 24);
    expect(restored.supply!.unitsPerDocumentedIntake, 1);
    expect(restored.supply!.reorderAtQuantity, 5);
    expect(restored.supply!.documentedAt, DateTime.utc(2025, 7, 2, 9));
  });

  test('supply metadata rejects partial or local timestamp backups', () {
    Map<String, Object?> rowWithSupply(Object? supply) {
      final row = plan().toMap();
      final metadata = jsonDecode(row['metadata_json']! as String) as Map;
      metadata['supply'] = supply;
      return {...row, 'metadata_json': jsonEncode(metadata)};
    }

    expect(
      () => Medication.fromMap(rowWithSupply({'packQuantity': 30})),
      throwsFormatException,
    );
    expect(
      () => Medication.fromMap(
        rowWithSupply({
          'packQuantity': 30,
          'countedQuantity': 24,
          'unitsPerDocumentedIntake': 1,
          'documentedAt': '2025-07-02T09:00:00.000',
          'reorderAtQuantity': null,
        }),
      ),
      throwsFormatException,
    );
  });

  test('validator fails closed for future, local, and incoherent counts', () {
    const validator = MedicationEntryValidator();
    final now = DateTime.now().toUtc();
    final createdAt = now.subtract(const Duration(days: 1));

    Iterable<MedicationEntryValidationCode> codes(
      MedicationSupplySnapshot snapshot,
    ) {
      final result = validator.validate(
        plan(supply: snapshot, createdAt: createdAt),
      );
      expect(result, isA<InvalidMedicationEntry>());
      return (result as InvalidMedicationEntry).issues.map(
        (issue) => issue.code,
      );
    }

    expect(
      codes(
        MedicationSupplySnapshot(
          packQuantity: 30,
          countedQuantity: 24,
          unitsPerDocumentedIntake: 1,
          documentedAt: now.add(const Duration(minutes: 1)),
        ),
      ),
      contains(MedicationEntryValidationCode.invalidSupply),
    );
    expect(
      codes(
        MedicationSupplySnapshot(
          packQuantity: 30,
          countedQuantity: 24,
          unitsPerDocumentedIntake: 1,
          documentedAt: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      ),
      contains(MedicationEntryValidationCode.invalidSupply),
    );
    expect(
      codes(
        MedicationSupplySnapshot(
          packQuantity: 30,
          countedQuantity: 31,
          unitsPerDocumentedIntake: 1,
          documentedAt: now.subtract(const Duration(minutes: 1)),
        ),
      ),
      contains(MedicationEntryValidationCode.invalidSupply),
    );
    expect(
      codes(
        MedicationSupplySnapshot(
          packQuantity: MedicationSupplySnapshot.maximumQuantity + 1,
          countedQuantity: 24,
          unitsPerDocumentedIntake: 1,
          documentedAt: now.subtract(const Duration(minutes: 1)),
        ),
      ),
      contains(MedicationEntryValidationCode.invalidSupply),
    );
  });

  test(
    'estimate only consumes later Taken records and never goes negative',
    () {
      final estimate = MedicationSupplyEstimate.fromMedication(
        plan(
          supply: MedicationSupplySnapshot(
            packQuantity: 30,
            countedQuantity: 25,
            unitsPerDocumentedIntake: 2,
            documentedAt: DateTime.utc(2025, 7, 2, 9),
            reorderAtQuantity: 5,
          ),
          scheduleSlots: const [
            MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
            MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
          ],
        ),
        recordedTakenIntakes: 10,
      );

      expect(estimate.remainingQuantity, 5);
      expect(estimate.remainingDocumentedIntakes, 2);
      expect(estimate.estimatedCompletePlanDays, 1);
      expect(estimate.status, MedicationSupplyStatus.localThresholdReached);

      final depleted = MedicationSupplyEstimate.fromMedication(
        plan(
          supply: MedicationSupplySnapshot(
            packQuantity: 30,
            countedQuantity: 3,
            unitsPerDocumentedIntake: 2,
            documentedAt: DateTime.utc(2025, 7, 2, 9),
          ),
        ),
        recordedTakenIntakes: 100,
      );
      expect(depleted.remainingQuantity, 0);
      expect(depleted.status, MedicationSupplyStatus.depleted);
    },
  );

  test(
    'repository counts only later local Taken records for a snapshot',
    () async {
      final database = _SupplyDatabase(takenCount: 10);
      final repository = CarePilotRepository(
        _SupplyCarePilotDatabase(database),
      );
      final snapshot = MedicationSupplySnapshot(
        packQuantity: 30,
        countedQuantity: 25,
        unitsPerDocumentedIntake: 2,
        documentedAt: DateTime.utc(2025, 7, 2, 9),
        reorderAtQuantity: 5,
      );

      final estimates = await repository.medicationSupplyEstimates([
        plan(supply: snapshot),
      ]);

      expect(estimates['medication-1']!.remainingQuantity, 5);
      expect(database.queries, hasLength(1));
      expect(database.queries.single.sql, contains('status = ?'));
      expect(database.queries.single.arguments, [
        'medication-1',
        IntakeStatus.taken.name,
        snapshot.documentedAt.toIso8601String(),
      ]);
    },
  );

  test(
    'repository does not query when local supply tracking is not set',
    () async {
      final database = _SupplyDatabase(takenCount: 1);
      final repository = CarePilotRepository(
        _SupplyCarePilotDatabase(database),
      );

      final estimates = await repository.medicationSupplyEstimates([plan()]);

      expect(estimates, isEmpty);
      expect(database.queries, isEmpty);
    },
  );
}

class _SupplyCarePilotDatabase extends CarePilotDatabase {
  _SupplyCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _SupplyDatabase extends Fake implements Database {
  _SupplyDatabase({required this.takenCount});

  final int takenCount;
  final queries = <({String sql, List<Object?> arguments})>[];

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    queries.add((sql: sql, arguments: List<Object?>.of(arguments ?? const [])));
    return [
      {'taken_count': takenCount},
    ];
  }
}
