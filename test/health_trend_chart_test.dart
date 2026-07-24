import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/activity/presentation/health_trend_chart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HealthSample sample(
    String id,
    HealthMetricType type,
    double value,
    DateTime end,
  ) => HealthSample(
    id: id,
    type: type,
    value: value,
    unit: type == HealthMetricType.steps ? 'count' : 'bpm',
    start: end,
    end: end,
    source: 'WHOOP',
    importedAt: end,
    confidence: DataConfidence.verified,
  );

  test('builds additive daily activity totals and preserves empty days', () {
    final endDay = DateTime(2026, 7, 24);
    final points = buildDailyHealthTrend(
      [
        sample('one', HealthMetricType.steps, 1200, DateTime(2026, 7, 23, 8)),
        sample('two', HealthMetricType.steps, 800, DateTime(2026, 7, 23, 18)),
      ],
      HealthMetricType.steps,
      endDay: endDay,
    );

    expect(points, hasLength(14));
    expect(points[12].value, 2000);
    expect(points[13].value, isNull);
  });

  test('averages repeated vital readings for each day', () {
    final endDay = DateTime(2026, 7, 24);
    final points = buildDailyHealthTrend(
      [
        sample(
          'one',
          HealthMetricType.restingHeartRate,
          50,
          DateTime(2026, 7, 24, 7),
        ),
        sample(
          'two',
          HealthMetricType.restingHeartRate,
          54,
          DateTime(2026, 7, 24, 8),
        ),
      ],
      HealthMetricType.restingHeartRate,
      endDay: endDay,
    );

    expect(points.last.value, 52);
  });
}
