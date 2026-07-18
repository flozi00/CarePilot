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
    },
  );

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
}
