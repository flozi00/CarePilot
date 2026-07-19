import 'dart:convert';

import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // CarePilotDatabase uses native sqflite_sqlcipher and this project has no
  // FFI database test factory. importAll invokes this exact pure boundary
  // before its destructive transaction, so this tests the import-row policy.
  const normalizer = MedicationBackupRowNormalizer();

  test(
    'import-row normalization preserves a safe legacy dose as unresolved',
    () {
      final rows = normalizer.normalize([
        Medication(
          id: 'legacy-medication',
          name: 'Legacy supplement',
          ingredients: const [
            MedicationIngredient(
              name: 'Sertralin',
              amount: 1000000000,
              unit: 'custom serving unit',
              canonicalId: 'warfarin',
              canonicalName: 'warfarin',
              atcCode: 'B01AA03',
              classFlags: ['anticoagulant'],
            ),
          ],
          scheduleHour: 8,
          scheduleMinute: 30,
          isSupplement: true,
          createdAt: DateTime.utc(2025, 4, 2),
        ).toMap(),
      ]);

      final restored = Medication.fromMap(rows.single);
      final ingredient = restored.ingredients.single;
      expect(restored.id, 'legacy-medication');
      expect(ingredient.name, 'Sertralin');
      expect(ingredient.amount, 1000000000);
      expect(ingredient.unit, 'custom serving unit');
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
      expect(ingredient.isCompatibilityUnresolved, isTrue);
    },
  );

  test('import-row normalization removes a forged compatibility marker', () {
    final rows = normalizer.normalize([
      Medication(
        id: 'current-medication',
        name: 'Current plan',
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            isCompatibilityUnresolved: true,
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 30,
        isSupplement: false,
        createdAt: DateTime.utc(2025, 4, 2),
      ).toMap(),
    ]);

    final ingredient = Medication.fromMap(rows.single).ingredients.single;
    expect(ingredient.isCompatibilityUnresolved, isFalse);
    expect(ingredient.canonicalId, 'sertraline');
  });

  test('import preserves approximate-identity review state fail-closed', () {
    final rows = normalizer.normalize([
      Medication(
        id: 'approximate-medication',
        name: 'Approximate plan',
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            requiresManualIdentityReview: true,
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 30,
        isSupplement: false,
        createdAt: DateTime.utc(2025, 4, 2),
      ).toMap(),
    ]);

    final ingredient = Medication.fromMap(rows.single).ingredients.single;
    expect(ingredient.requiresManualIdentityReview, isTrue);
    expect(ingredient.canonicalId, isNull);
    expect(ingredient.classFlags, isEmpty);
  });

  test('import-row normalization rejects a corrupt legacy medication row', () {
    final corrupt = Medication(
      id: 'legacy-medication',
      name: 'Legacy supplement',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 1, unit: 'm\u202Eg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 30,
      isSupplement: true,
      createdAt: DateTime.utc(2025, 4, 2),
    ).toMap();

    expect(() => normalizer.normalize([corrupt]), throwsFormatException);
  });

  test('import-row normalization round-trips multi-time schedule slots', () {
    final rows = normalizer.normalize([
      Medication(
        id: 'multi-time-medication',
        name: 'Multi-time supplement',
        ingredients: const [
          MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
        ],
        scheduleHour: 20,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2026, 7, 1),
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 30),
        ],
      ).toMap(),
    ]);

    final restored = Medication.fromMap(rows.single);
    expect(restored.scheduleHour, 8);
    expect(restored.scheduleMinute, 30);
    expect(restored.dailyScheduleSlots.map((slot) => (slot.id, slot.label)), [
      ('morning', '08:30'),
      ('evening', '20:00'),
    ]);
  });

  test('import-row normalization preserves an archived plan marker', () {
    final archivedAt = DateTime.utc(2025, 7, 19, 12);
    final rows = normalizer.normalize([
      Medication(
        id: 'archived-medication',
        name: 'Archived supplement',
        ingredients: const [
          MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 30,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 7, 1),
        archivedAt: archivedAt,
      ).toMap(),
    ]);

    final restored = Medication.fromMap(rows.single);
    expect(restored.archivedAt!.toUtc(), archivedAt);
    expect(restored.isArchived, isTrue);
  });

  test('import-row normalization rejects impossible archive timestamps', () {
    Medication planWithArchive(DateTime archivedAt) => Medication(
      id: 'archived-medication',
      name: 'Archived supplement',
      ingredients: const [
        MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 30,
      isSupplement: true,
      createdAt: DateTime.utc(2025, 7, 1),
      archivedAt: archivedAt,
    );

    expect(
      () => normalizer.normalize([
        planWithArchive(DateTime.utc(2025, 6, 30)).toMap(),
      ]),
      throwsFormatException,
    );
    expect(
      () => normalizer.normalize([
        planWithArchive(DateTime.now().add(const Duration(minutes: 1))).toMap(),
      ]),
      throwsFormatException,
    );
  });

  test('import-row normalization rejects malformed stored schedule slots', () {
    final row = Medication(
      id: 'multi-time-medication',
      name: 'Multi-time supplement',
      ingredients: const [
        MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 30,
      isSupplement: true,
      createdAt: DateTime.utc(2026, 7, 1),
    ).toMap();
    final metadata = jsonDecode(row['metadata_json']! as String) as Map;
    metadata['scheduleSlots'] = [
      {'id': 'morning', 'hour': '08', 'minute': 30},
    ];
    row['metadata_json'] = jsonEncode(metadata);

    expect(() => normalizer.normalize([row]), throwsFormatException);
  });
}
