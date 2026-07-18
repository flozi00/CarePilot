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
}

Map<String, Object?> _rule({
  required String ingredientA,
  required String ingredientB,
  int? minimumMatchCount,
}) => {
  'id': 'fixture',
  'ingredientA': ingredientA,
  'ingredientB': ingredientB,
  'severity': 'major',
  'problem': 'Fixture problem',
  'action': 'Fixture action',
  'evidenceQuality': 'fixture',
  'source': 'fixture',
  'reviewedAt': '2026-01-01T00:00:00Z',
  'minimumMatchCount': minimumMatchCount,
};
