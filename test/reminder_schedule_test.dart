import 'package:carepilot/core/notifications/reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
  });

  test('daily prompts always schedule after the current time', () {
    final now = tz.TZDateTime(tz.local, 2026, 7, 18, 18, 0);

    final laterToday = ReminderSchedule.nextDaily(
      now: now,
      hour: 18,
      minute: 1,
    );
    final tomorrow = ReminderSchedule.nextDaily(now: now, hour: 18, minute: 0);

    expect(laterToday, tz.TZDateTime(tz.local, 2026, 7, 18, 18, 1));
    expect(tomorrow, tz.TZDateTime(tz.local, 2026, 7, 19, 18));
  });

  test('weekly prompts choose the next selected weekday', () {
    final saturdayMorning = tz.TZDateTime(tz.local, 2026, 7, 18, 8);

    final tomorrow = ReminderSchedule.nextWeekly(
      now: saturdayMorning,
      weekday: DateTime.sunday,
      hour: 9,
      minute: 0,
    );
    final nextWeek = ReminderSchedule.nextWeekly(
      now: tz.TZDateTime(tz.local, 2026, 7, 19, 9),
      weekday: DateTime.sunday,
      hour: 9,
      minute: 0,
    );

    expect(tomorrow, tz.TZDateTime(tz.local, 2026, 7, 19, 9));
    expect(nextWeek, tz.TZDateTime(tz.local, 2026, 7, 26, 9));
  });

  test('rejects malformed times and weekdays before scheduling', () {
    expect(
      () => ReminderSchedule.validateTime(hour: -1, minute: 0),
      throwsArgumentError,
    );
    expect(
      () => ReminderSchedule.validateTime(hour: 23, minute: 60),
      throwsArgumentError,
    );
    expect(
      () => ReminderSchedule.validateWeekday(DateTime.monday - 1),
      throwsArgumentError,
    );
    expect(
      () => ReminderSchedule.validateWeekday(DateTime.sunday + 1),
      throwsArgumentError,
    );
  });
}
