import 'package:carepilot/core/domain/health_deduplicator.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/native/health_data_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HealthSample sample({
    required String id,
    required String source,
    String? externalId,
    double value = 5000,
    int startOffset = 0,
  }) => HealthSample(
    id: id,
    type: HealthMetricType.steps,
    value: value,
    unit: 'count',
    start: DateTime.utc(2026, 7, 16).add(Duration(seconds: startOffset)),
    end: DateTime.utc(2026, 7, 16, 23, 59),
    source: source,
    importedAt: DateTime.utc(2026, 7, 17),
    confidence: DataConfidence.verified,
    externalId: externalId,
  );

  test('uses external ids before heuristics', () {
    final result = const HealthDeduplicator().deduplicate([
      sample(id: '1', source: 'watch', externalId: 'same'),
      sample(id: '2', source: 'watch', externalId: 'same', value: 9000),
    ]);
    expect(result, hasLength(1));
  });

  test('scopes external ids to their source', () {
    final result = const HealthDeduplicator().deduplicate([
      sample(id: '1', source: 'watch', externalId: 'same'),
      sample(id: '2', source: 'phone', externalId: 'same', value: 9000),
    ]);
    expect(result, hasLength(2));
  });

  test('preferred source wins for overlapping near-equal records', () {
    final watch = sample(id: 'watch', source: 'watch', value: 5000);
    final phone = sample(
      id: 'phone',
      source: 'phone',
      value: 5100,
      startOffset: 10,
    );
    final result = const HealthDeduplicator().deduplicate(
      [phone, watch],
      preferredSources: const {HealthMetricType.steps: 'watch'},
    );
    expect(result.single.id, 'watch');
  });

  test('updates every original when a newly preferred source wins', () {
    final phone = sample(id: 'phone', source: 'phone', value: 5100);
    final watch = sample(
      id: 'watch',
      source: 'watch',
      value: 5000,
      startOffset: 10,
    );

    final result = assignCanonicalHealthIds(
      [phone],
      [watch],
      preferredSources: const {HealthMetricType.steps: 'watch'},
    );

    expect(result, hasLength(2));
    expect(result.map((value) => value.canonicalId), everyElement('watch'));
  });

  test(
    'keeps a stable id when a source imports the same external id again',
    () {
      final first = sample(id: 'stable', source: 'watch', externalId: 'event');
      final refreshed = sample(
        id: 'new-local-id',
        source: 'watch',
        externalId: 'event',
        value: 6000,
      );

      final result = assignCanonicalHealthIds([first], [refreshed]);

      expect(result, hasLength(1));
      expect(result.single.id, 'stable');
      expect(result.single.value, 6000);
      expect(result.single.canonicalId, 'stable');
    },
  );
}
