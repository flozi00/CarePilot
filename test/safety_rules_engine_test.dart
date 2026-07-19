import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/safety_rules_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final medications = [
    Medication(
      id: '1',
      name: 'Sertralin',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    ),
    Medication(
      id: '2',
      name: 'Ibuprofen',
      ingredients: const [
        MedicationIngredient(name: 'Ibuprofen', amount: 2, unit: 'mg'),
      ],
      scheduleHour: 9,
      scheduleMinute: 0,
      isSupplement: true,
      createdAt: DateTime.utc(2026),
    ),
  ];

  test('missing clinical pack never returns a positive safety decision', () {
    final result = const SafetyRulesEngine(
      rules: [],
      isPackCurrent: false,
    ).assess(medications);
    expect(result, hasLength(1));
    expect(result.single.severity, SafetySeverity.insufficient);
    expect(result.single.action, contains('pharmazeutisch'));
  });

  test(
    'missing clinical pack fails closed for one medication with food or condition context',
    () {
      const engine = SafetyRulesEngine(rules: [], isPackCurrent: false);

      for (final context in [
        (foodCategories: const ['alcohol'], conditionFlags: const <String>[]),
        (
          foodCategories: const <String>[],
          conditionFlags: const ['renal-impairment'],
        ),
      ]) {
        final result = engine.assess(
          [medications.first],
          foodCategories: context.foodCategories,
          conditionFlags: context.conditionFlags,
        );

        expect(result, hasLength(1));
        expect(result.single.severity, SafetySeverity.insufficient);
        expect(result.single.action, contains('pharmazeutisch'));
      }
    },
  );

  test('missing clinical pack keeps food-only context quiet', () {
    final result = const SafetyRulesEngine(
      rules: [],
      isPackCurrent: false,
    ).assess(const [], foodCategories: ['alcohol']);

    expect(result, isEmpty);
  });

  test(
    'fails closed when food categories are unavailable',
    () {
      final result = const SafetyRulesEngine(
        rules: [],
        isPackCurrent: true,
      ).assess([medications.first], foodCategoryDataIncomplete: true);

      expect(result, hasLength(1));
      expect(result.single.severity, SafetySeverity.insufficient);
      expect(
        result.single.title,
        SafetyRulesEngine.incompleteFoodCategoryDataTitle,
      );
      expect(
        result.single.problem,
        'Mindestens ein Mahlzeiteneintrag enthält keine prüfbaren Lebensmittelkategorien. Das kann an einem unlesbaren historischen Lebensmittelschnappschuss oder an einer nur als Nährwertsumme erfassten Mahlzeit liegen. Daraus wird keine Aussage zur Verträglichkeit mit Medikamenten abgeleitet.',
      );
      expect(
        result.single.evidenceQuality,
        'Lebensmittelkategorien unvollständig',
      );
    },
  );

  test('retains incomplete food-category data in a medication preview', () {
    const engine = SafetyRulesEngine(rules: [], isPackCurrent: true);
    final before = engine.assess([
      medications.first,
    ], foodCategoryDataIncomplete: true);
    final after = engine.assess(medications, foodCategoryDataIncomplete: true);

    final preview = medicationSafetyPreviewAssessments(
      before,
      after,
      foodCategoryDataIncomplete: true,
    );

    expect(
      preview.map((assessment) => assessment.title),
      contains(SafetyRulesEngine.incompleteFoodCategoryDataTitle),
    );
  });

  test('checks multi-ingredient products as combinations', () {
    final combination = Medication(
      id: 'combination',
      name: 'Kombiprodukt',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 1, unit: 'mg'),
        MedicationIngredient(name: 'Ibuprofen', amount: 2, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: true,
      createdAt: DateTime.utc(2026),
    );

    final result = const SafetyRulesEngine(
      rules: [],
      isPackCurrent: false,
    ).assess([combination]);

    expect(result.single.severity, SafetySeverity.insufficient);
  });

  test('flags one normalized ingredient across two products', () {
    final duplicates = [
      Medication(
        id: 'first',
        name: 'Paracetamol 500',
        ingredients: const [
          MedicationIngredient(name: 'Paracetamol', amount: 500, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2026),
      ),
      Medication(
        id: 'second',
        name: 'Kombipräparat',
        ingredients: const [
          MedicationIngredient(name: ' paracetamol ', amount: 250, unit: 'mg'),
        ],
        scheduleHour: 12,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2026),
      ),
    ];

    final result = const SafetyRulesEngine(
      rules: [],
      isPackCurrent: false,
    ).assess(duplicates);

    expect(result, hasLength(1));
    expect(result.single.severity, SafetySeverity.insufficient);
    expect(result.single.title, contains('paracetamol'));
    expect(result.single.problem, contains('keine Aussage'));
  });

  test('deterministic rules are normalized and sorted by severity', () {
    final engine = SafetyRulesEngine(
      isPackCurrent: true,
      rules: [
        SafetyRule(
          id: 'monitor',
          ingredientA: 'sertraline',
          ingredientB: 'ibuprofen',
          severity: SafetySeverity.monitor,
          problem: 'Beobachten',
          action: 'Symptome beobachten',
          evidenceQuality: 'mittel',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
        SafetyRule(
          id: 'critical',
          ingredientA: ' Sertralin ',
          ingredientB: 'Ibuprofen',
          severity: SafetySeverity.critical,
          problem: 'Kritisch',
          action: 'Unmittelbar prüfen',
          evidenceQuality: 'hoch',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
      ],
    );

    final result = engine.assess(medications);
    expect(result, hasLength(2));
    expect(result.first.severity, SafetySeverity.critical);
  });

  test('uses curated aliases before matching deterministic rules', () {
    final result =
        SafetyRulesEngine(
          isPackCurrent: true,
          rules: [
            SafetyRule(
              id: 'alias',
              ingredientA: 'sertraline',
              ingredientB: 'ibuprofen',
              severity: SafetySeverity.major,
              problem: 'fixture',
              action: 'fixture',
              evidenceQuality: 'fixture',
              source: 'fixture',
              reviewedAt: DateTime.utc(2026),
            ),
          ],
        ).assess([
          Medication(
            id: 'sertraline',
            name: 'Zoloft',
            ingredients: const [
              MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
            ],
            scheduleHour: 8,
            scheduleMinute: 0,
            isSupplement: false,
            createdAt: DateTime.utc(2026),
          ),
          Medication(
            id: 'ibuprofen',
            name: 'Ibuprofen',
            ingredients: const [
              MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
            ],
            scheduleHour: 12,
            scheduleMinute: 0,
            isSupplement: false,
            createdAt: DateTime.utc(2026),
          ),
        ]);

    expect(result.single.ruleId, 'alias');
  });

  test('matches a curated ingredient against an ATC hierarchy subject', () {
    final result = SafetyRulesEngine(
      isPackCurrent: true,
      packSchemaVersion: 2,
      rules: [
        SafetyRule(
          id: 'atc-parent',
          ingredientA: 'atc:N06A',
          ingredientB: 'atc:M01AE',
          severity: SafetySeverity.major,
          problem: 'fixture',
          action: 'fixture',
          evidenceQuality: 'fixture',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
      ],
    ).assess(medications);

    expect(result.single.ruleId, 'atc-parent');
  });

  test('does not activate typed ATC rules outside schema v2', () {
    const defaultEngine = SafetyRulesEngine(rules: [], isPackCurrent: true);
    expect(defaultEngine.packSchemaVersion, 1);
    final rule = SafetyRule(
      id: 'atc-unsupported-schema',
      ingredientA: 'atc:N06A',
      ingredientB: 'atc:M01AE',
      severity: SafetySeverity.major,
      problem: 'fixture',
      action: 'fixture',
      evidenceQuality: 'fixture',
      source: 'fixture',
      reviewedAt: DateTime.utc(2026),
    );

    for (final schemaVersion in [1, 3]) {
      final result = SafetyRulesEngine(
        isPackCurrent: true,
        packSchemaVersion: schemaVersion,
        rules: [rule],
      ).assess(medications);

      expect(result, isEmpty, reason: 'schema $schemaVersion');
    }
  });

  test('does not trust persisted ATC data for a safety match', () {
    final result =
        SafetyRulesEngine(
          isPackCurrent: true,
          packSchemaVersion: 2,
          rules: [
            SafetyRule(
              id: 'forged-atc',
              ingredientA: 'atc:N06AB',
              ingredientB: 'atc:M01AE',
              severity: SafetySeverity.major,
              problem: 'fixture',
              action: 'fixture',
              evidenceQuality: 'fixture',
              source: 'fixture',
              reviewedAt: DateTime.utc(2026),
            ),
          ],
        ).assess([
          Medication(
            id: 'forged',
            name: 'Unknown product',
            ingredients: const [
              MedicationIngredient(
                name: 'unknown product',
                amount: 1,
                unit: 'mg',
                atcCode: 'N06AB06',
              ),
            ],
            scheduleHour: 8,
            scheduleMinute: 0,
            isSupplement: false,
            createdAt: DateTime.utc(2026),
          ),
          medications.last,
        ]);

    expect(
      result.map((assessment) => assessment.ruleId),
      isNot(contains('forged-atc')),
    );
  });

  test('fails closed for overlapping ATC hierarchy rule subjects', () {
    final result = SafetyRulesEngine(
      isPackCurrent: true,
      packSchemaVersion: 2,
      rules: [
        SafetyRule(
          id: 'overlapping-atc',
          ingredientA: 'atc:N06AB',
          ingredientB: 'atc:N06AB06',
          severity: SafetySeverity.major,
          problem: 'fixture',
          action: 'fixture',
          evidenceQuality: 'fixture',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
      ],
    ).assess([medications.first]);

    expect(result, isEmpty);
  });

  test('allows a reviewed cumulative ATC self-rule', () {
    final additionalSertraline = Medication(
      id: 'second-sertraline',
      name: 'Second sertraline',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
      ],
      scheduleHour: 12,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );
    final result = SafetyRulesEngine(
      isPackCurrent: true,
      packSchemaVersion: 2,
      rules: [
        SafetyRule(
          id: 'atc-cumulative',
          ingredientA: 'atc:N06AB',
          ingredientB: 'atc:N06AB',
          minimumMatchCount: 2,
          severity: SafetySeverity.major,
          problem: 'fixture',
          action: 'fixture',
          evidenceQuality: 'fixture',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
      ],
    ).assess([medications.first, additionalSertraline]);

    expect(
      result.map((assessment) => assessment.ruleId),
      contains('atc-cumulative'),
    );
  });

  test('fails closed for unsafe cumulative ATC self-rule thresholds', () {
    for (final minimumMatchCount in [1, 21]) {
      final result = SafetyRulesEngine(
        isPackCurrent: true,
        packSchemaVersion: 2,
        rules: [
          SafetyRule(
            id: 'atc-cumulative-$minimumMatchCount',
            ingredientA: 'atc:N06AB',
            ingredientB: 'atc:N06AB',
            minimumMatchCount: minimumMatchCount,
            severity: SafetySeverity.major,
            problem: 'fixture',
            action: 'fixture',
            evidenceQuality: 'fixture',
            source: 'fixture',
            reviewedAt: DateTime.utc(2026),
          ),
        ],
      ).assess([medications.first]);

      expect(result, isEmpty, reason: '$minimumMatchCount');
    }
  });

  test('fails closed for ATC rules paired with a bare or class selector', () {
    for (final otherSubject in ['sertraline', 'class:ssri']) {
      final result = SafetyRulesEngine(
        isPackCurrent: true,
        packSchemaVersion: 2,
        rules: [
          SafetyRule(
            id: otherSubject,
            ingredientA: 'atc:N06AB',
            ingredientB: otherSubject,
            severity: SafetySeverity.major,
            problem: 'fixture',
            action: 'fixture',
            evidenceQuality: 'fixture',
            source: 'fixture',
            reviewedAt: DateTime.utc(2026),
          ),
        ],
      ).assess([medications.first]);

      expect(result, isEmpty, reason: otherSubject);
    }
  });

  test('allows an ATC rule with structured food context', () {
    final result = SafetyRulesEngine(
      isPackCurrent: true,
      packSchemaVersion: 2,
      rules: [
        SafetyRule(
          id: 'atc-food',
          ingredientA: 'atc:N06AB',
          ingredientB: 'food:alcohol',
          severity: SafetySeverity.major,
          problem: 'fixture',
          action: 'fixture',
          evidenceQuality: 'fixture',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
      ],
    ).assess([medications.first], foodCategories: const ['alcohol']);

    expect(result.single.ruleId, 'atc-food');
  });

  test(
    'does not safety-match a compatibility-unresolved backup ingredient',
    () {
      final result =
          SafetyRulesEngine(
            isPackCurrent: true,
            rules: [
              SafetyRule(
                id: 'legacy-alias',
                ingredientA: 'sertraline',
                ingredientB: 'ibuprofen',
                severity: SafetySeverity.major,
                problem: 'fixture',
                action: 'fixture',
                evidenceQuality: 'fixture',
                source: 'fixture',
                reviewedAt: DateTime.utc(2026),
              ),
            ],
          ).assess([
            Medication(
              id: 'legacy-sertraline',
              name: 'Legacy plan',
              ingredients: const [
                MedicationIngredient(
                  name: 'Sertralin',
                  amount: 1000000000,
                  unit: 'custom serving unit',
                  isCompatibilityUnresolved: true,
                ),
              ],
              scheduleHour: 8,
              scheduleMinute: 0,
              isSupplement: false,
              createdAt: DateTime.utc(2026),
            ),
            Medication(
              id: 'ibuprofen',
              name: 'Ibuprofen',
              ingredients: const [
                MedicationIngredient(
                  name: 'Ibuprofen',
                  amount: 400,
                  unit: 'mg',
                ),
              ],
              scheduleHour: 12,
              scheduleMinute: 0,
              isSupplement: false,
              createdAt: DateTime.utc(2026),
            ),
          ]);

      expect(result, hasLength(1));
      expect(result.single.ruleId, isNull);
      expect(
        result.single.title,
        SafetyRulesEngine.compatibilityMedicationIdentityTitle,
      );
      expect(result.single.severity, SafetySeverity.insufficient);
    },
  );

  test(
    'keeps current identities safety-matchable beside compatibility data',
    () {
      final result =
          SafetyRulesEngine(
            isPackCurrent: true,
            rules: [
              SafetyRule(
                id: 'current-sertraline',
                ingredientA: 'sertraline',
                ingredientB: 'ibuprofen',
                severity: SafetySeverity.major,
                problem: 'fixture',
                action: 'fixture',
                evidenceQuality: 'fixture',
                source: 'fixture',
                reviewedAt: DateTime.utc(2026),
              ),
            ],
          ).assess([
            Medication(
              id: 'mixed',
              name: 'Mixed plan',
              ingredients: const [
                MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
                MedicationIngredient(
                  name: 'Own blend',
                  amount: 1000000000,
                  unit: 'custom serving unit',
                  isCompatibilityUnresolved: true,
                ),
              ],
              scheduleHour: 8,
              scheduleMinute: 0,
              isSupplement: false,
              createdAt: DateTime.utc(2026),
            ),
            Medication(
              id: 'ibuprofen',
              name: 'Ibuprofen',
              ingredients: const [
                MedicationIngredient(
                  name: 'Ibuprofen',
                  amount: 400,
                  unit: 'mg',
                ),
              ],
              scheduleHour: 12,
              scheduleMinute: 0,
              isSupplement: false,
              createdAt: DateTime.utc(2026),
            ),
          ]);

      expect(
        result.map((assessment) => assessment.ruleId),
        contains('current-sertraline'),
      );
      expect(
        result.map((assessment) => assessment.title),
        contains(SafetyRulesEngine.compatibilityMedicationIdentityTitle),
      );
    },
  );

  test('fails closed for an ordinary unresolved medication identity', () {
    final entry = const MedicationEntryValidator().validate(
      Medication(
        id: 'unresolved',
        name: 'Abacavir plan',
        ingredients: const [
          MedicationIngredient(name: 'abacavir', amount: 300, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2026),
      ),
    );
    expect(entry, isA<ValidMedicationEntry>());
    final normalized = (entry as ValidMedicationEntry).normalizedMedication;
    expect(normalized.ingredients.single.canonicalId, isNull);

    final result = const SafetyRulesEngine(
      isPackCurrent: true,
      rules: [],
    ).assess([normalized]);

    expect(result, hasLength(1));
    expect(result.single.severity, SafetySeverity.insufficient);
    expect(
      result.single.title,
      startsWith(SafetyRulesEngine.unresolvedMedicationIdentityTitle),
    );
    expect(result.single.title, contains('abacavir'));
    expect(result.single.action, contains('pharmazeutisch'));
  });

  test('fails closed when valid free text has no catalog normalization', () {
    final entry = const MedicationEntryValidator().validate(
      Medication(
        id: 'non-latin',
        name: 'Free-text plan',
        ingredients: const [
          MedicationIngredient(name: '薬', amount: 1, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2026),
      ),
    );
    expect(entry, isA<ValidMedicationEntry>());

    final result = const SafetyRulesEngine(
      isPackCurrent: true,
      rules: [],
    ).assess([(entry as ValidMedicationEntry).normalizedMedication]);

    expect(result, hasLength(1));
    expect(result.single.severity, SafetySeverity.insufficient);
    expect(
      result.single.title,
      startsWith(SafetyRulesEngine.unresolvedMedicationIdentityTitle),
    );
    expect(result.single.title, contains('薬'));
  });

  test('does not mark an exact curated identity as unresolved', () {
    final result = const SafetyRulesEngine(isPackCurrent: true, rules: [])
        .assess([
          Medication(
            id: 'curated',
            name: 'Sertralin plan',
            ingredients: const [
              MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
            ],
            scheduleHour: 8,
            scheduleMinute: 0,
            isSupplement: false,
            createdAt: DateTime.utc(2026),
          ),
        ]);

    expect(result, isEmpty);
  });

  test('keeps a newly unresolved identity visible in the save preview', () {
    const engine = SafetyRulesEngine(isPackCurrent: true, rules: []);
    final current = Medication(
      id: 'current',
      name: 'Sertralin plan',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );
    final proposed = Medication(
      id: 'proposed',
      name: 'Abacavir plan',
      ingredients: const [
        MedicationIngredient(name: 'abacavir', amount: 300, unit: 'mg'),
      ],
      scheduleHour: 12,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );

    final preview = medicationSafetyPreviewAssessments(
      engine.assess([current]),
      engine.assess([current, proposed]),
      foodCategoryDataIncomplete: false,
    );

    expect(
      preview.map((assessment) => assessment.title),
      contains(startsWith(SafetyRulesEngine.unresolvedMedicationIdentityTitle)),
    );
  });

  test('does not double-count an alias-equivalent cumulative self-rule', () {
    final rule = SafetyRule(
      id: 'sertraline-cumulative',
      ingredientA: 'Sertralin',
      ingredientB: 'sertraline',
      severity: SafetySeverity.major,
      problem: 'fixture',
      action: 'fixture',
      evidenceQuality: 'fixture',
      source: 'fixture',
      reviewedAt: DateTime.utc(2026),
      minimumMatchCount: 2,
    );
    final medication = Medication(
      id: 'sertraline',
      name: 'Zoloft',
      ingredients: const [
        MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );

    final result = SafetyRulesEngine(
      isPackCurrent: true,
      rules: [rule],
    ).assess([medication]);

    expect(result, isEmpty);
  });

  test('only reports a spacing rule for schedules that are too close', () {
    final rule = SafetyRule(
      id: 'spacing',
      ingredientA: 'levothyroxine',
      ingredientB: 'calcium',
      severity: SafetySeverity.spacing,
      problem: 'fixture',
      action: 'fixture',
      evidenceQuality: 'fixture',
      source: 'fixture',
      reviewedAt: DateTime.utc(2026),
      minimumSpacingHours: 4,
    );
    Medication medication(String id, String ingredient, int hour) => Medication(
      id: id,
      name: ingredient,
      ingredients: [
        MedicationIngredient(name: ingredient, amount: 1, unit: 'mg'),
      ],
      scheduleHour: hour,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );

    final engine = SafetyRulesEngine(isPackCurrent: true, rules: [rule]);
    expect(
      engine.assess([
        medication('thyroid', 'Levothyroxin', 8),
        medication('calcium', 'Calcium', 12),
      ]),
      isEmpty,
    );
    final conflicts = engine.assess([
      medication('thyroid', 'Levothyroxin', 8),
      medication('calcium', 'Calcium', 10),
    ]);
    expect(conflicts.single.severity, SafetySeverity.spacing);
    expect(conflicts.single.problem, contains('2 Stunden'));
  });

  test('spacing checks every daily slot and reports the closest conflict', () {
    final rule = SafetyRule(
      id: 'spacing-multi-time',
      ingredientA: 'levothyroxine',
      ingredientB: 'calcium',
      severity: SafetySeverity.spacing,
      problem: 'fixture',
      action: 'fixture',
      evidenceQuality: 'fixture',
      source: 'fixture',
      reviewedAt: DateTime.utc(2026),
      minimumSpacingHours: 4,
    );
    Medication medication({
      required String id,
      required String ingredient,
      required List<MedicationScheduleSlot> slots,
    }) => Medication(
      id: id,
      name: ingredient,
      ingredients: [
        MedicationIngredient(name: ingredient, amount: 1, unit: 'mg'),
      ],
      scheduleHour: slots.first.hour,
      scheduleMinute: slots.first.minute,
      scheduleSlots: slots,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );

    final conflicts = SafetyRulesEngine(isPackCurrent: true, rules: [rule])
        .assess([
          medication(
            id: 'thyroid',
            ingredient: 'Levothyroxin',
            slots: const [
              MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
              MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
            ],
          ),
          medication(
            id: 'calcium',
            ingredient: 'Calcium',
            slots: const [
              MedicationScheduleSlot(id: 'lunch', hour: 12, minute: 30),
              MedicationScheduleSlot(id: 'night', hour: 21, minute: 0),
            ],
          ),
        ]);

    expect(conflicts, hasLength(1));
    expect(conflicts.single.severity, SafetySeverity.spacing);
    expect(conflicts.single.problem, contains('1 Stunde'));
  });

  test(
    'matches a pack rule against a structured condition or food subject',
    () {
      final medication = Medication(
        id: 'ibuprofen',
        name: 'Ibuprofen',
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2026),
      );
      SafetyRule rule(String id, String other) => SafetyRule(
        id: id,
        ingredientA: 'ibuprofen',
        ingredientB: other,
        severity: SafetySeverity.major,
        problem: 'fixture',
        action: 'fixture',
        evidenceQuality: 'fixture',
        source: 'fixture',
        reviewedAt: DateTime.utc(2026),
      );

      expect(
        SafetyRulesEngine(
              isPackCurrent: true,
              rules: [rule('renal', 'condition:renal-impairment')],
            )
            .assess([medication], conditionFlags: const ['renal-impairment'])
            .single
            .ruleId,
        'renal',
      );
      expect(
        SafetyRulesEngine(
          isPackCurrent: true,
          rules: [rule('alcohol', 'food:alcohol')],
        ).assess([medication], foodCategories: const ['alcohol']).single.ruleId,
        'alcohol',
      );
    },
  );

  test('uses a reviewed count threshold for cumulative class rules', () {
    final rule = SafetyRule(
      id: 'serotonergic-burden',
      ingredientA: 'class:serotonergic',
      ingredientB: 'class:serotonergic',
      minimumMatchCount: 2,
      severity: SafetySeverity.monitor,
      problem: 'fixture',
      action: 'fixture',
      evidenceQuality: 'fixture',
      source: 'fixture',
      reviewedAt: DateTime.utc(2026),
    );
    Medication medication(String id, String ingredient) => Medication(
      id: id,
      name: ingredient,
      ingredients: [
        MedicationIngredient(name: ingredient, amount: 1, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    );

    final result = SafetyRulesEngine(isPackCurrent: true, rules: [rule]).assess(
      [
        medication('ssri', 'Sertralin'),
        medication('supplement', 'Johanniskraut'),
      ],
    );

    expect(result.any((assessment) => assessment.ruleId == rule.id), isTrue);
  });
}
