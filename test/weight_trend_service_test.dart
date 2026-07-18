import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/weight_trend_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = WeightTrendService();
  final base = DateTime.utc(2026, 7, 1);

  HealthSample weight({
    required String id,
    required double value,
    int day = 0,
    String source = 'manual',
    HealthMetricType type = HealthMetricType.weight,
    String unit = 'kg',
    String? canonicalId,
    DateTime? end,
    DateTime? importedAt,
  }) {
    final start = base.add(Duration(days: day));
    return HealthSample(
      id: id,
      type: type,
      value: value,
      unit: unit,
      start: start,
      end: end ?? start,
      source: source,
      importedAt: importedAt ?? start.add(const Duration(hours: 1)),
      confidence: DataConfidence.verified,
      canonicalId: canonicalId,
    );
  }

  test('sorts valid manual weights and bounds the moving average to seven', () {
    final summary = service.summarize(
      [
        for (var day = 0; day < 9; day += 1)
          weight(id: 'weight-$day', value: 60.0 + day, day: day),
      ].reversed,
    );

    expect(summary.records, hasLength(9));
    expect(summary.latest?.id, 'weight-8');
    expect(summary.averagingRecordCount, 7);
    expect(summary.movingAverageKg, 65);
  });

  test('fails closed for non-manual, malformed, and implausible records', () {
    final summary = service.summarize([
      weight(id: 'valid', value: 70, day: 1),
      weight(id: ' ', value: 71, day: 2),
      weight(id: 'wrong-type', value: 20, type: HealthMetricType.bodyFat),
      weight(id: 'wrong-source', value: 72, source: 'healthkit'),
      weight(id: 'wrong-unit', value: 73, unit: 'lb'),
      weight(id: 'too-low', value: 19.9),
      weight(id: 'too-high', value: 500.1),
      weight(id: 'not-a-number', value: double.nan),
      weight(id: 'infinite', value: double.infinity),
      weight(
        id: 'backwards-time',
        value: 74,
        day: 4,
        end: base.add(const Duration(days: 3)),
      ),
    ]);

    expect(summary.records.map((sample) => sample.id), ['valid']);
    expect(summary.movingAverageKg, 70);
    expect(summary.direction, WeightTrendDirection.insufficientData);
  });

  test('deduplicates canonical records deterministically', () {
    final summary = service.summarize([
      weight(
        id: 'older-import',
        canonicalId: 'same-record',
        value: 69.5,
        day: 2,
      ),
      weight(
        id: 'newer-import',
        canonicalId: 'same-record',
        value: 70,
        day: 2,
        importedAt: base.add(const Duration(days: 2, hours: 2)),
      ),
      weight(id: 'same-id', value: 71, day: 3, canonicalId: 'first-copy'),
      weight(id: 'same-id', value: 72, day: 4, canonicalId: 'second-copy'),
    ]);

    expect(summary.records, hasLength(2));
    expect(summary.records.map((sample) => sample.id), [
      'same-id',
      'newer-import',
    ]);
  });

  test('describes only a sufficiently supported recent direction', () {
    final higher = service.summarize([
      weight(id: 'old-1', value: 68.8, day: 0),
      weight(id: 'old-2', value: 68.9, day: 1),
      weight(id: 'old-3', value: 69, day: 2),
      weight(id: 'new-1', value: 70, day: 3),
      weight(id: 'new-2', value: 70.1, day: 4),
      weight(id: 'new-3', value: 70.2, day: 5),
    ]);
    final stable = service.summarize([
      weight(id: 'old-1', value: 70, day: 0),
      weight(id: 'old-2', value: 70.1, day: 1),
      weight(id: 'new-1', value: 70.2, day: 2),
      weight(id: 'new-2', value: 70, day: 3),
    ]);
    final lower = service.summarize([
      weight(id: 'old-1', value: 71, day: 0),
      weight(id: 'old-2', value: 71.1, day: 1),
      weight(id: 'new-1', value: 70.2, day: 2),
      weight(id: 'new-2', value: 70, day: 3),
    ]);

    expect(higher.direction, WeightTrendDirection.higher);
    expect(stable.direction, WeightTrendDirection.stable);
    expect(lower.direction, WeightTrendDirection.lower);
    expect(
      service.summarize([weight(id: 'only-one', value: 70)]).direction,
      WeightTrendDirection.insufficientData,
    );
  });
}
