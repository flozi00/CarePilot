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
}
