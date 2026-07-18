import 'package:carepilot/core/domain/logging_consistency.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 7, 18, 14);

  test(
    'summarizes recent, consecutive local documentation without a target',
    () {
      final summary = LoggingConsistency.fromRecordedAt([
        DateTime(2026, 7, 18, 8),
        DateTime(2026, 7, 17, 9),
        DateTime(2026, 7, 16, 10),
        DateTime(2026, 7, 8, 12),
        DateTime(2026, 7, 8, 14),
      ], now);

      expect(summary.documentedToday, isTrue);
      expect(summary.consecutiveDocumentedDays, 3);
      expect(summary.documentedDaysLast14, 4);
    },
  );

  test('continues from yesterday when today has not yet been documented', () {
    final summary = LoggingConsistency.fromRecordedAt([
      DateTime(2026, 7, 17, 8),
      DateTime(2026, 7, 16, 8),
    ], now);

    expect(summary.documentedToday, isFalse);
    expect(summary.consecutiveDocumentedDays, 2);
  });
}
