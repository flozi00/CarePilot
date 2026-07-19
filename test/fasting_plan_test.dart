import 'package:carepilot/core/domain/fasting_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const plan = FastingPlan(
    enabled: true,
    startMinuteOfDay: 20 * 60,
    durationHours: 16,
  );

  test('identifies an overnight fasting window and its remaining time', () {
    final window = plan.windowAt(DateTime(2026, 7, 18, 8));

    expect(window.active, isTrue);
    expect(window.start, DateTime(2026, 7, 17, 20));
    expect(window.end, DateTime(2026, 7, 18, 12));
    expect(
      window.durationFrom(DateTime(2026, 7, 18, 8)),
      const Duration(hours: 4),
    );
  });

  test('returns the next window after the eating period', () {
    final window = plan.windowAt(DateTime(2026, 7, 18, 16));

    expect(window.active, isFalse);
    expect(window.start, DateTime(2026, 7, 18, 20));
    expect(window.end, DateTime(2026, 7, 19, 12));
  });

  test('finds valid daily times across an overnight fasting window', () {
    final window = plan.windowAt(DateTime(2026, 7, 18, 8));

    expect(window.containsDailyTime(hour: 21, minute: 30), isTrue);
    expect(window.containsDailyTime(hour: 7, minute: 30), isTrue);
    expect(window.containsDailyTime(hour: 12, minute: 0), isFalse);
    expect(window.containsDailyTime(hour: 24, minute: 0), isFalse);
    expect(window.containsDailyTime(hour: 7, minute: 60), isFalse);
  });

  test(
    'fails closed for malformed persisted settings and unsafe durations',
    () {
      expect(
        FastingPlan.fromSettings(
          enabled: true,
          startMinuteOfDay: '1440',
          durationHours: '16',
        ),
        isNull,
      );
      expect(
        () => const FastingPlan(
          enabled: true,
          startMinuteOfDay: 0,
          durationHours: 22,
        ).validate(),
        throwsArgumentError,
      );
    },
  );
}
