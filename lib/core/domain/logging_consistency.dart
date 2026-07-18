/// A descriptive summary of local documentation. It intentionally contains no
/// score, target, notification, or penalty for missed days.
class LoggingConsistency {
  const LoggingConsistency({
    required this.documentedDaysLast14,
    required this.consecutiveDocumentedDays,
    required this.documentedToday,
  });

  final int documentedDaysLast14;
  final int consecutiveDocumentedDays;
  final bool documentedToday;

  static LoggingConsistency fromRecordedAt(
    Iterable<DateTime> recordedAt,
    DateTime now,
  ) {
    final localNow = now.toLocal();
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final days = {
      for (final value in recordedAt)
        () {
          final local = value.toLocal();
          return DateTime(local.year, local.month, local.day);
        }(),
    };
    var recent = 0;
    for (var offset = 0; offset < 14; offset++) {
      if (days.contains(_dayOffset(today, -offset))) recent++;
    }
    var consecutive = 0;
    var cursor = days.contains(today) ? today : _dayOffset(today, -1);
    while (days.contains(cursor)) {
      consecutive++;
      cursor = _dayOffset(cursor, -1);
    }
    return LoggingConsistency(
      documentedDaysLast14: recent,
      consecutiveDocumentedDays: consecutive,
      documentedToday: days.contains(today),
    );
  }

  static DateTime _dayOffset(DateTime day, int offset) =>
      DateTime(day.year, day.month, day.day + offset);
}
