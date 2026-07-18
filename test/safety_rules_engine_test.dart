import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/safety_rules_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final medications = [
    Medication(
      id: '1',
      name: 'A',
      ingredients: const [
        MedicationIngredient(name: 'Alpha', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026),
    ),
    Medication(
      id: '2',
      name: 'B',
      ingredients: const [
        MedicationIngredient(name: 'Beta', amount: 2, unit: 'mg'),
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
    'fails closed when a historical meal category snapshot is untrusted',
    () {
      final result = const SafetyRulesEngine(
        rules: [],
        isPackCurrent: true,
      ).assess([medications.first], foodCategoryDataIncomplete: true);

      expect(result, hasLength(1));
      expect(result.single.severity, SafetySeverity.insufficient);
      expect(result.single.title, 'Lebensmitteldaten unvollständig');
    },
  );

  test('retains incomplete historical food data in a medication preview', () {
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
        MedicationIngredient(name: 'Alpha', amount: 1, unit: 'mg'),
        MedicationIngredient(name: 'Beta', amount: 2, unit: 'mg'),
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
          ingredientA: 'alpha',
          ingredientB: 'beta',
          severity: SafetySeverity.monitor,
          problem: 'Beobachten',
          action: 'Symptome beobachten',
          evidenceQuality: 'mittel',
          source: 'fixture',
          reviewedAt: DateTime.utc(2026),
        ),
        SafetyRule(
          id: 'critical',
          ingredientA: ' Alpha ',
          ingredientB: 'Beta',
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
