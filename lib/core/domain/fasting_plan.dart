/// A local, time-restricted eating schedule. It deliberately does not make
/// nutrition, medication, or medical suitability claims.
class FastingPlan {
  const FastingPlan({
    required this.enabled,
    required this.startMinuteOfDay,
    required this.durationHours,
  });

  final bool enabled;
  final int startMinuteOfDay;
  final int durationHours;

  int get startHour => startMinuteOfDay ~/ 60;
  int get startMinute => startMinuteOfDay % 60;
  int get eatingWindowHours => 24 - durationHours;

  void validate() {
    if (startMinuteOfDay < 0 || startMinuteOfDay >= 24 * 60) {
      throw ArgumentError.value(
        startMinuteOfDay,
        'startMinuteOfDay',
        'must be within a day',
      );
    }
    if (durationHours < 12 || durationHours > 20) {
      throw ArgumentError.value(
        durationHours,
        'durationHours',
        'must be between 12 and 20',
      );
    }
  }

  FastingWindow windowAt(DateTime time) {
    validate();
    final local = time.toLocal();
    final startToday = DateTime(
      local.year,
      local.month,
      local.day,
      startHour,
      startMinute,
    );
    final latestStart = startToday.isAfter(local)
        ? DateTime(
            local.year,
            local.month,
            local.day - 1,
            startHour,
            startMinute,
          )
        : startToday;
    final latestEnd = latestStart.add(Duration(hours: durationHours));
    if (local.isBefore(latestEnd)) {
      return FastingWindow(start: latestStart, end: latestEnd, active: true);
    }
    final nextStart = DateTime(
      latestStart.year,
      latestStart.month,
      latestStart.day + 1,
      startHour,
      startMinute,
    );
    return FastingWindow(
      start: nextStart,
      end: nextStart.add(Duration(hours: durationHours)),
      active: false,
    );
  }

  static FastingPlan? fromSettings({
    required bool enabled,
    required String? startMinuteOfDay,
    required String? durationHours,
  }) {
    if (!enabled) return null;
    final start = int.tryParse(startMinuteOfDay ?? '');
    final duration = int.tryParse(durationHours ?? '');
    if (start == null || duration == null) return null;
    final plan = FastingPlan(
      enabled: true,
      startMinuteOfDay: start,
      durationHours: duration,
    );
    try {
      plan.validate();
      return plan;
    } on ArgumentError {
      return null;
    }
  }
}

class FastingWindow {
  const FastingWindow({
    required this.start,
    required this.end,
    required this.active,
  });

  final DateTime start;
  final DateTime end;
  final bool active;

  Duration durationFrom(DateTime time) => active
      ? end.difference(time.toLocal())
      : start.difference(time.toLocal());
}
