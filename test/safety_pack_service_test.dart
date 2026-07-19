import 'package:carepilot/core/security/safety_pack_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rejects a normalized self-rule without a count threshold', () {
    expect(
      () => SafetyPackService.parseVerifiedRules([
        _rule(ingredientA: 'food:alcohol', ingredientB: 'food alcohol'),
      ]),
      throwsFormatException,
    );
    expect(
      () => SafetyPackService.parseVerifiedRules([
        _rule(ingredientA: 'Sertralin', ingredientB: 'sertraline'),
      ]),
      throwsFormatException,
    );
  });

  test('keeps reviewed cumulative self-rules valid', () {
    final rules = SafetyPackService.parseVerifiedRules([
      _rule(
        ingredientA: 'class:serotonergic',
        ingredientB: 'class serotonergic',
        minimumMatchCount: 2,
      ),
    ]);

    expect(rules, hasLength(1));
    expect(rules.single.minimumMatchCount, 2);
  });

  test('rejects a rule object with non-string keys', () {
    expect(
      () => SafetyPackService.parseVerifiedRules([
        {1: 'not a JSON object'},
      ]),
      throwsFormatException,
    );
  });

  test('keeps ATC subjects out of schema v1 packs', () {
    expect(
      () => SafetyPackService.parseVerifiedRules([
        _rule(ingredientA: 'atc:N06AB', ingredientB: 'food:alcohol'),
      ]),
      throwsFormatException,
    );
  });

  test('canonicalizes valid v2 ATC subjects', () {
    final rules = SafetyPackService.parseVerifiedRules([
      _rule(ingredientA: 'ATC:n06ab', ingredientB: 'food:alcohol'),
    ], schemaVersion: 2);

    expect(rules.single.ingredientA, 'atc:N06AB');
  });

  test('rejects malformed v2 ATC subjects instead of literal fallbacks', () {
    for (final subject in [
      'atc:',
      'atc :N06AB',
      'atc/N06AB',
      'atc:N06 AB',
      'atc:N06AB0',
      'atc:X99',
    ]) {
      expect(
        () => SafetyPackService.parseVerifiedRules([
          _rule(ingredientA: subject, ingredientB: 'food:alcohol'),
        ], schemaVersion: 2),
        throwsFormatException,
        reason: subject,
      );
    }
  });

  test('rejects potentially overlapping v2 ATC selectors', () {
    for (final rule in [
      _rule(
        ingredientA: 'atc:N06AB',
        ingredientB: 'atc:N06AB06',
        minimumMatchCount: 2,
      ),
      _rule(ingredientA: 'atc:N06AB', ingredientB: 'sertraline'),
      _rule(ingredientA: 'atc:N06AB', ingredientB: 'class:ssri'),
    ]) {
      expect(
        () => SafetyPackService.parseVerifiedRules([rule], schemaVersion: 2),
        throwsFormatException,
      );
    }
  });

  test('rejects unsafe cumulative ATC self-rule thresholds', () {
    for (final minimumMatchCount in [null, 1, 21]) {
      expect(
        () => SafetyPackService.parseVerifiedRules([
          _rule(
            ingredientA: 'atc:N06AB',
            ingredientB: 'atc:N06AB',
            minimumMatchCount: minimumMatchCount,
          ),
        ], schemaVersion: 2),
        throwsFormatException,
        reason: '$minimumMatchCount',
      );
    }
  });

  test('rejects ATC spacing rules with food or condition context', () {
    for (final otherSubject in ['food:alcohol', 'condition:pregnancy']) {
      expect(
        () => SafetyPackService.parseVerifiedRules([
          _rule(
            ingredientA: 'atc:N06AB',
            ingredientB: otherSubject,
            severity: 'spacing',
            minimumSpacingHours: 2,
          ),
        ], schemaVersion: 2),
        throwsFormatException,
        reason: otherSubject,
      );
    }
  });

  test('allows non-overlapping v2 ATC selectors', () {
    final rules = SafetyPackService.parseVerifiedRules([
      _rule(id: 'atc-pair', ingredientA: 'atc:N06AB', ingredientB: 'atc:M01AE'),
      _rule(
        id: 'food-pair',
        ingredientA: 'atc:N06AB',
        ingredientB: 'food:alcohol',
      ),
      _rule(
        id: 'condition-pair',
        ingredientA: 'atc:N06AB',
        ingredientB: 'condition:pregnancy',
      ),
      _rule(
        id: 'counted-self-pair',
        ingredientA: 'atc:N06AB',
        ingredientB: 'atc:N06AB',
        minimumMatchCount: 2,
      ),
    ], schemaVersion: 2);

    expect(rules, hasLength(4));
  });
}

Map<String, Object?> _rule({
  String id = 'fixture',
  required String ingredientA,
  required String ingredientB,
  int? minimumMatchCount,
  String severity = 'major',
  double? minimumSpacingHours,
}) => {
  'id': id,
  'ingredientA': ingredientA,
  'ingredientB': ingredientB,
  'severity': severity,
  'problem': 'Fixture problem',
  'action': 'Fixture action',
  'evidenceQuality': 'fixture',
  'source': 'fixture',
  'reviewedAt': '2026-01-01T00:00:00Z',
  'minimumMatchCount': minimumMatchCount,
  'minimumSpacingHours': minimumSpacingHours,
};
