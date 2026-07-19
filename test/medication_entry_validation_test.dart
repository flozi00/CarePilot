import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const validator = MedicationEntryValidator();

  Medication medication({
    String id = 'medication-1',
    String name = 'Morning plan',
    List<MedicationIngredient> ingredients = const [
      MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
    ],
    int hour = 8,
    int minute = 30,
    DateTime? createdAt,
    DateTime? startDate,
    DateTime? endDate,
    String? dosageForm,
    String? prescriber,
    String? reason,
    List<MedicationScheduleSlot>? scheduleSlots,
  }) => Medication(
    id: id,
    name: name,
    ingredients: ingredients,
    scheduleHour: hour,
    scheduleMinute: minute,
    isSupplement: false,
    createdAt: createdAt ?? DateTime.utc(2026, 7, 18, 9),
    startDate: startDate,
    endDate: endDate,
    dosageForm: dosageForm,
    prescriber: prescriber,
    reason: reason,
    scheduleSlots: scheduleSlots,
  );

  ValidMedicationEntry valid(Medication value) {
    final result = validator.validate(value);
    expect(result, isA<ValidMedicationEntry>());
    return result as ValidMedicationEntry;
  }

  Iterable<MedicationEntryValidationCode> invalidCodes(Medication value) {
    final result = validator.validate(value);
    expect(result, isA<InvalidMedicationEntry>());
    return (result as InvalidMedicationEntry).issues.map((issue) => issue.code);
  }

  test('normalizes valid data and reports exact catalog resolutions', () {
    final result = valid(
      medication(
        id: ' medication-1 ',
        name: '  Morning plan  ',
        dosageForm: '  tablet ',
        prescriber: ' Praxis Nord ',
        reason: '  recorded plan ',
        startDate: DateTime(2026, 7, 1, 14),
        endDate: DateTime(2026, 7, 31, 18),
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'MG'),
          MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'Kapseln'),
          MedicationIngredient(name: 'Own blend', amount: 1, unit: 'portion'),
        ],
      ),
    );

    final normalized = result.normalizedMedication;
    expect(normalized.id, 'medication-1');
    expect(normalized.name, 'Morning plan');
    expect(normalized.createdAt.isUtc, isTrue);
    expect(normalized.dosageForm, 'tablet');
    expect(normalized.prescriber, 'Praxis Nord');
    expect(normalized.reason, 'recorded plan');
    expect(normalized.startDate, DateTime(2026, 7, 1));
    expect(normalized.endDate, DateTime(2026, 7, 31));
    expect(normalized.ingredients.map((item) => item.unit), [
      'mg',
      'capsule',
      'dose',
    ]);
    expect(normalized.ingredients[0].canonicalId, 'sertraline');
    expect(normalized.ingredients[1].canonicalId, 'magnesium');
    expect(normalized.ingredients[2].canonicalId, isNull);
    expect(result.resolutionReport.resolvedIngredientNames, [
      'Sertralin',
      'Magnesium',
    ]);
    expect(result.resolutionReport.unresolvedIngredientNames, ['Own blend']);
    expect(result.resolutionReport.hasUnresolvedIngredients, isTrue);
  });

  test('replaces stale or false caller-supplied canonical fields', () {
    final result = valid(
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            canonicalId: 'warfarin',
            canonicalName: 'warfarin',
            atcCode: 'B01AA03',
            classFlags: ['anticoagulant'],
          ),
        ],
      ),
    );

    final ingredient = result.normalizedMedication.ingredients.single;
    expect(ingredient.canonicalId, 'sertraline');
    expect(ingredient.canonicalName, 'sertraline');
    expect(ingredient.atcCode, 'N06AB06');
    expect(ingredient.classFlags, containsAll(['ssri', 'serotonergic']));
    expect(ingredient.classFlags, isNot(contains('anticoagulant')));
  });

  test('normalizes ordered daily schedule slots and their scalar fallback', () {
    final normalized = valid(
      medication(
        hour: 22,
        minute: 30,
        scheduleSlots: const [
          MedicationScheduleSlot(id: ' evening ', hour: 20, minute: 0),
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 15),
        ],
      ),
    ).normalizedMedication;

    expect(normalized.scheduleHour, 8);
    expect(normalized.scheduleMinute, 15);
    expect(normalized.scheduleSlots!.map((slot) => (slot.id, slot.label)), [
      ('morning', '08:15'),
      ('evening', '20:00'),
    ]);
    expect(normalized.scheduleLabel, '08:15, 20:00');
  });

  test('preserves safe legacy backup doses as unresolved ingredients', () {
    final normalized = validator.normalizeBackupMedication(
      medication(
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
      ),
    );

    final ingredient = normalized.ingredients.single;
    expect(ingredient.name, 'Sertralin');
    expect(ingredient.amount, 1000000000);
    expect(ingredient.unit, 'custom serving unit');
    expect(ingredient.canonicalId, isNull);
    expect(ingredient.canonicalName, isNull);
    expect(ingredient.atcCode, isNull);
    expect(ingredient.classFlags, isEmpty);
    expect(ingredient.isCompatibilityUnresolved, isTrue);
  });

  test('current entries cannot opt out of catalog safety matching', () {
    final normalized = valid(
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            isCompatibilityUnresolved: true,
          ),
        ],
      ),
    ).normalizedMedication;

    final ingredient = normalized.ingredients.single;
    expect(ingredient.isCompatibilityUnresolved, isFalse);
    expect(ingredient.canonicalId, 'sertraline');
  });

  test(
    'a compatibility marker does not make a custom unit valid for editing',
    () {
      final codes = invalidCodes(
        medication(
          ingredients: const [
            MedicationIngredient(
              name: 'Legacy blend',
              amount: 1,
              unit: 'custom serving unit',
              isCompatibilityUnresolved: true,
            ),
          ],
        ),
      );

      expect(
        codes,
        contains(MedicationEntryValidationCode.invalidIngredientUnit),
      );
    },
  );

  test('preserves current identities beside retired legacy dose syntax', () {
    final normalized = validator.normalizeBackupMedication(
      medication(
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
          MedicationIngredient(
            name: 'Own blend',
            amount: 1000000000,
            unit: 'custom serving unit',
          ),
        ],
      ),
    );

    final current = normalized.ingredients[0];
    expect(current.canonicalId, 'sertraline');
    expect(current.isCompatibilityUnresolved, isFalse);

    final legacy = normalized.ingredients[1];
    expect(legacy.canonicalId, isNull);
    expect(legacy.isCompatibilityUnresolved, isTrue);
  });

  test('rejects unsafe or excessive legacy backup doses', () {
    expect(
      () => validator.normalizeBackupMedication(
        medication(
          ingredients: const [
            MedicationIngredient(
              name: 'Sertraline',
              amount: 1000000001,
              unit: 'mg',
            ),
          ],
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => validator.normalizeBackupMedication(
        medication(
          ingredients: const [
            MedicationIngredient(
              name: 'Sertralin',
              amount: 1,
              unit: 'm\u202Eg',
            ),
          ],
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => validator.normalizeBackupMedication(
        medication(
          ingredients: List.generate(
            MedicationEntryValidator.maximumIngredients + 1,
            (_) => const MedicationIngredient(
              name: 'Sertralin',
              amount: 1,
              unit: 'mg',
            ),
          ),
        ),
      ),
      throwsArgumentError,
    );
  });

  test('keeps unknown and fuzzy names explicitly unresolved', () {
    final result = valid(
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertraline-like herbal mix',
            amount: 1,
            unit: 'capsule',
            canonicalId: 'sertraline',
            canonicalName: 'sertraline',
            atcCode: 'N06AB06',
            classFlags: ['ssri'],
          ),
        ],
      ),
    );

    final ingredient = result.normalizedMedication.ingredients.single;
    expect(ingredient.canonicalId, isNull);
    expect(ingredient.canonicalName, isNull);
    expect(ingredient.atcCode, isNull);
    expect(ingredient.classFlags, isEmpty);
    expect(result.resolutionReport.unresolvedIngredientNames, [
      'Sertraline-like herbal mix',
    ]);
  });

  test('keeps an RxNorm-only identity explicitly unresolved', () {
    final result = valid(
      medication(
        ingredients: const [
          MedicationIngredient(name: 'abacavir', amount: 300, unit: 'mg'),
        ],
      ),
    );

    final ingredient = result.normalizedMedication.ingredients.single;
    expect(ingredient.canonicalId, isNull);
    expect(ingredient.canonicalName, isNull);
    expect(ingredient.atcCode, isNull);
    expect(ingredient.classFlags, isEmpty);
    expect(result.resolutionReport.unresolvedIngredientNames, ['abacavir']);
  });

  test(
    'does not re-resolve a generic-confirmed remote identity matching a local alias',
    () {
      // This is the post-confirmation payload saved from a remote result.
      final result = valid(
        medication(
          ingredients: const [
            MedicationIngredient(
              name: 'Sertraline',
              amount: 50,
              unit: 'mg',
              requiresManualIdentityReview: true,
            ),
          ],
        ),
      );

      final ingredient = result.normalizedMedication.ingredients.single;
      expect(ingredient.requiresManualIdentityReview, isTrue);
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
      expect(result.resolutionReport.unresolvedIngredientNames, ['Sertraline']);
    },
  );

  test(
    'marks safely readable pre-marker local syntax as compatibility data',
    () {
      final marked = validator.markExistingLegacyMedication(
        medication(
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
            MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
          ],
        ),
      );

      expect(marked, isNotNull);
      final legacy = marked!.ingredients.first;
      expect(legacy.isCompatibilityUnresolved, isTrue);
      expect(legacy.canonicalId, isNull);
      expect(legacy.canonicalName, isNull);
      expect(legacy.atcCode, isNull);
      expect(legacy.classFlags, isEmpty);
      expect(marked.ingredients.last.isCompatibilityUnresolved, isFalse);
      expect(validator.markExistingLegacyMedication(marked), isNull);
    },
  );

  test('rejects unsafe controls in every persisted text field', () {
    final unsafe = <Medication>[
      medication(id: 'id\u202E'),
      medication(name: 'plan\u0085name'),
      medication(dosageForm: 'tablet\u2028'),
      medication(prescriber: 'Praxis\u2066'),
      medication(reason: 'reason\nnext line'),
      medication(
        ingredients: const [
          MedicationIngredient(name: 'Sertralin\uFEFF', amount: 50, unit: 'mg'),
        ],
      ),
      medication(
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'm\u202Eg'),
        ],
      ),
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            canonicalId: 'sertraline\u200D',
          ),
        ],
      ),
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            canonicalName: 'sertraline\u2061',
          ),
        ],
      ),
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            atcCode: 'N06AB06\u206F',
          ),
        ],
      ),
      medication(
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            classFlags: ['ssri\u206A'],
          ),
        ],
      ),
    ];

    for (final value in unsafe) {
      expect(validator.validate(value), isA<InvalidMedicationEntry>());
    }
  });

  test('rejects blank or oversized identifiers and names', () {
    expect(
      invalidCodes(medication(id: ' ')),
      contains(MedicationEntryValidationCode.invalidId),
    );
    expect(
      invalidCodes(medication(id: 'x' * 161)),
      contains(MedicationEntryValidationCode.invalidId),
    );
    expect(
      invalidCodes(medication(name: ' ')),
      contains(MedicationEntryValidationCode.invalidName),
    );
    expect(
      invalidCodes(medication(name: 'x' * 161)),
      contains(MedicationEntryValidationCode.invalidName),
    );
  });

  test('bounds optional and ingredient metadata text before persistence', () {
    final oversized = <Medication>[
      medication(dosageForm: 'x' * 81),
      medication(prescriber: 'x' * 161),
      medication(reason: 'x' * 301),
      medication(
        ingredients: [
          MedicationIngredient(name: 'x' * 121, amount: 1, unit: 'mg'),
        ],
      ),
      medication(
        ingredients: [
          MedicationIngredient(name: 'Magnesium', amount: 1, unit: 'x' * 25),
        ],
      ),
      medication(
        ingredients: [
          MedicationIngredient(
            name: 'Magnesium',
            amount: 1,
            unit: 'mg',
            canonicalId: 'x' * 121,
          ),
        ],
      ),
      medication(
        ingredients: [
          MedicationIngredient(
            name: 'Magnesium',
            amount: 1,
            unit: 'mg',
            canonicalName: 'x' * 161,
          ),
        ],
      ),
      medication(
        ingredients: [
          MedicationIngredient(
            name: 'Magnesium',
            amount: 1,
            unit: 'mg',
            atcCode: 'x' * 33,
          ),
        ],
      ),
      medication(
        ingredients: [
          MedicationIngredient(
            name: 'Magnesium',
            amount: 1,
            unit: 'mg',
            classFlags: ['x' * 81],
          ),
        ],
      ),
    ];

    for (final value in oversized) {
      expect(validator.validate(value), isA<InvalidMedicationEntry>());
    }
  });

  test('rejects invalid timestamps, schedules, and date ranges', () {
    expect(
      invalidCodes(medication(createdAt: DateTime.utc(1999, 12, 31))),
      contains(MedicationEntryValidationCode.invalidCreatedAt),
    );
    expect(
      invalidCodes(medication(hour: 24)),
      contains(MedicationEntryValidationCode.invalidSchedule),
    );
    expect(
      invalidCodes(medication(minute: 60)),
      contains(MedicationEntryValidationCode.invalidSchedule),
    );
    for (final value in [
      medication(scheduleSlots: const []),
      medication(
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'morning', hour: 20, minute: 0),
        ],
      ),
      medication(
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 8, minute: 0),
        ],
      ),
      medication(
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning time', hour: 8, minute: 0),
        ],
      ),
      medication(
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 24, minute: 0),
        ],
      ),
      medication(
        scheduleSlots: List.generate(
          MedicationEntryValidator.maximumScheduleSlots + 1,
          (index) =>
              MedicationScheduleSlot(id: 'slot-$index', hour: 8, minute: index),
        ),
      ),
    ]) {
      expect(
        invalidCodes(value),
        contains(MedicationEntryValidationCode.invalidSchedule),
      );
    }
    expect(
      invalidCodes(medication(startDate: DateTime(2101, 1, 1))),
      contains(MedicationEntryValidationCode.invalidStartDate),
    );
    expect(
      invalidCodes(
        medication(
          startDate: DateTime(2026, 7, 2),
          endDate: DateTime(2026, 7, 1),
        ),
      ),
      contains(MedicationEntryValidationCode.incoherentDateRange),
    );
  });

  test('rejects empty, excessive, and malformed ingredients', () {
    expect(
      invalidCodes(medication(ingredients: const [])),
      contains(MedicationEntryValidationCode.invalidIngredientCount),
    );
    expect(
      invalidCodes(
        medication(
          ingredients: List.generate(
            21,
            (_) => const MedicationIngredient(
              name: 'Magnesium',
              amount: 1,
              unit: 'mg',
            ),
          ),
        ),
      ),
      contains(MedicationEntryValidationCode.invalidIngredientCount),
    );
    for (final amount in [0.0, -1.0, double.nan, double.infinity, 1000001.0]) {
      expect(
        invalidCodes(
          medication(
            ingredients: [
              MedicationIngredient(
                name: 'Magnesium',
                amount: amount,
                unit: 'mg',
              ),
            ],
          ),
        ),
        contains(MedicationEntryValidationCode.invalidIngredientAmount),
      );
    }
    expect(
      invalidCodes(
        medication(
          ingredients: const [
            MedicationIngredient(name: ' ', amount: 1, unit: 'mg'),
          ],
        ),
      ),
      contains(MedicationEntryValidationCode.invalidIngredientName),
    );
    expect(
      invalidCodes(
        medication(
          ingredients: const [
            MedicationIngredient(
              name: 'Magnesium',
              amount: 1,
              unit: 'spoonful',
            ),
          ],
        ),
      ),
      contains(MedicationEntryValidationCode.invalidIngredientUnit),
    );
  });

  test('rejects unsafe or unbounded caller-supplied canonical metadata', () {
    expect(
      invalidCodes(
        medication(
          ingredients: const [
            MedicationIngredient(
              name: 'Magnesium',
              amount: 1,
              unit: 'mg',
              canonicalName: 'x\u202E',
            ),
          ],
        ),
      ),
      contains(MedicationEntryValidationCode.invalidSuppliedCanonicalData),
    );
    expect(
      invalidCodes(
        medication(
          ingredients: [
            MedicationIngredient(
              name: 'Magnesium',
              amount: 1,
              unit: 'mg',
              classFlags: List.filled(21, 'old-flag'),
            ),
          ],
        ),
      ),
      contains(MedicationEntryValidationCode.invalidSuppliedCanonicalData),
    );
  });
}
