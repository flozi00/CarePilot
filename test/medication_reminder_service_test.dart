import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/notifications/reminder_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final calls = <MethodCall>[];

  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
  });

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('schedules every ordered daily time for an ongoing plan', () async {
    final service = ReminderService();
    final start = _futureLocalDay(1);

    await service.schedule(
      _medication(
        startDate: start,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
        ],
      ),
    );

    final schedules = _callsNamed(calls, 'zonedSchedule');
    expect(schedules, hasLength(2));
    expect(
      schedules.map(_scheduledDateTime),
      orderedEquals([
        '${_dateLabel(start)}T08:00:00',
        '${_dateLabel(start)}T20:30:00',
      ]),
    );
    expect(
      schedules.map(_matchDateTimeComponents),
      everyElement(DateTimeComponents.time.index),
    );
    expect(schedules.map(_payload), everyElement('plan'));
  });

  test('keeps a legacy scalar plan as one daily reminder', () async {
    final service = ReminderService();
    final start = _futureLocalDay(1);

    await service.schedule(
      _medication(startDate: start, scheduleHour: 9, scheduleMinute: 45),
    );

    final schedules = _callsNamed(calls, 'zonedSchedule');
    expect(schedules, hasLength(1));
    expect(
      _scheduledDateTime(schedules.single),
      '${_dateLabel(start)}T09:45:00',
    );
    expect(
      _matchDateTimeComponents(schedules.single),
      DateTimeComponents.time.index,
    );
  });

  test('schedules every daily time across a dated plan', () async {
    final service = ReminderService();
    final start = _futureLocalDay(1);
    final end = _futureLocalDay(2);

    await service.schedule(
      _medication(
        startDate: start,
        endDate: end,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
        ],
      ),
    );

    final schedules = _callsNamed(calls, 'zonedSchedule');
    expect(schedules, hasLength(4));
    expect(
      schedules.map(_scheduledDateTime),
      unorderedEquals([
        '${_dateLabel(start)}T08:00:00',
        '${_dateLabel(start)}T20:30:00',
        '${_dateLabel(end)}T08:00:00',
        '${_dateLabel(end)}T20:30:00',
      ]),
    );
    expect(schedules.map(_matchDateTimeComponents), everyElement(isNull));
  });

  test('bounds a long dated plan across all times chronologically', () async {
    final service = ReminderService();
    final start = _futureLocalDay(1);

    await service.schedule(
      _medication(
        startDate: start,
        endDate: _futureLocalDay(60),
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
        ],
      ),
    );

    final schedules = _callsNamed(calls, 'zonedSchedule').toList();
    expect(schedules, hasLength(30));
    expect(
      _scheduledDateTime(schedules.first),
      '${_dateLabel(start)}T08:00:00',
    );
    expect(
      _scheduledDateTime(schedules.last),
      '${_dateLabel(_dateAfter(start, 14))}T20:30:00',
    );
  });

  test('rescheduling clears legacy and removed-slot notifications', () async {
    final service = ReminderService();
    final start = _futureLocalDay(1);
    final end = _futureLocalDay(2);
    final original = _medication(
      startDate: start,
      endDate: end,
      scheduleSlots: const [
        MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
        MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
      ],
    );

    await service.schedule(original);
    final originalIds = _callsNamed(
      calls,
      'zonedSchedule',
    ).map(_notificationId).toSet();
    expect(originalIds, hasLength(4));

    calls.clear();
    await service.schedule(
      _medication(
        startDate: start,
        endDate: end,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
        ],
      ),
    );

    final cancelled = _callsNamed(
      calls,
      'cancel',
    ).map(_notificationId).toList(growable: false);
    final boundedIds = 60 + MedicationEntryValidator.maximumScheduleSlots;
    expect(cancelled, hasLength(boundedIds));
    expect(cancelled.toSet(), hasLength(boundedIds));
    expect(cancelled, containsAll(originalIds));
    expect(cancelled, contains(_legacyNotificationId('plan', 0)));
    expect(cancelled, contains(_legacyNotificationId('plan', 29)));
  });

  test('rescheduling clears a removed recurring slot notification', () async {
    final service = ReminderService();
    final original = _medication(
      startDate: _futureLocalDay(1),
      scheduleSlots: const [
        MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
        MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
      ],
    );

    await service.schedule(original);
    final originalIds = _callsNamed(
      calls,
      'zonedSchedule',
    ).map(_notificationId).toSet();
    expect(originalIds, hasLength(2));

    calls.clear();
    await service.schedule(
      _medication(
        startDate: _futureLocalDay(1),
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
        ],
      ),
    );

    final cancelled = _callsNamed(calls, 'cancel').map(_notificationId).toSet();
    expect(cancelled, containsAll(originalIds));
  });

  test(
    'rejects an empty slot list before cancelling existing reminders',
    () async {
      final service = ReminderService();

      await expectLater(
        service.schedule(_medication(scheduleSlots: const [])),
        throwsArgumentError,
      );

      expect(calls, isEmpty);
    },
  );

  test(
    'rejects duplicate slot data before cancelling existing reminders',
    () async {
      final service = ReminderService();

      await expectLater(
        service.schedule(
          _medication(
            scheduleSlots: const [
              MedicationScheduleSlot(id: 'same', hour: 8, minute: 0),
              MedicationScheduleSlot(id: 'same', hour: 20, minute: 0),
            ],
          ),
        ),
        throwsArgumentError,
      );

      expect(calls, isEmpty);
    },
  );

  test(
    'an archived plan clears reminders without scheduling new ones',
    () async {
      final service = ReminderService();

      await service.schedule(_medication(archivedAt: DateTime.now()));

      expect(_callsNamed(calls, 'zonedSchedule'), isEmpty);
      expect(_callsNamed(calls, 'cancel'), isNotEmpty);
    },
  );

  test(
    'shows and dismisses one generic local low-supply notification',
    () async {
      final service = ReminderService();

      await service.showMedicationSupplyReminder(
        MedicationSupplyReminderNotificationLocale.en,
      );

      final shown = _callsNamed(calls, 'show').single;
      expect(_payload(shown), 'medication-supply-reminder');
      final shownArguments = _arguments(shown);
      expect(shownArguments['title'], 'CarePilot reminder');
      expect(
        shownArguments['body'],
        'A private record may be ready to review.',
      );
      expect(shownArguments['title'], isNot(contains('Plan')));
      expect(shownArguments['body'], isNot(contains('1')));

      calls.clear();
      await service.cancelMedicationSupplyReminder();

      expect(
        _callsNamed(calls, 'cancel').map(_notificationId),
        contains(_notificationId(shown)),
      );
    },
  );
}

Medication _medication({
  int scheduleHour = 8,
  int scheduleMinute = 0,
  List<MedicationScheduleSlot>? scheduleSlots,
  DateTime? startDate,
  DateTime? endDate,
  DateTime? archivedAt,
}) => Medication(
  id: 'plan',
  name: 'Plan',
  ingredients: const [
    MedicationIngredient(name: 'Alpha', amount: 1, unit: 'mg'),
  ],
  scheduleHour: scheduleHour,
  scheduleMinute: scheduleMinute,
  scheduleSlots: scheduleSlots,
  isSupplement: false,
  createdAt: DateTime.utc(2026),
  startDate: startDate,
  endDate: endDate,
  archivedAt: archivedAt,
);

DateTime _futureLocalDay(int days) {
  final now = tz.TZDateTime.now(tz.local);
  return DateTime(now.year, now.month, now.day + days);
}

DateTime _dateAfter(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

String _dateLabel(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

Iterable<MethodCall> _callsNamed(Iterable<MethodCall> calls, String name) =>
    calls.where((call) => call.method == name);

Map<Object?, Object?> _arguments(MethodCall call) =>
    Map<Object?, Object?>.from(call.arguments as Map);

int _notificationId(MethodCall call) => _arguments(call)['id']! as int;

String _scheduledDateTime(MethodCall call) =>
    _arguments(call)['scheduledDateTime']! as String;

Object? _matchDateTimeComponents(MethodCall call) =>
    _arguments(call)['matchDateTimeComponents'];

String _payload(MethodCall call) => _arguments(call)['payload']! as String;

int _legacyNotificationId(String medicationId, int offset) =>
    '$medicationId:$offset'.codeUnits.fold<int>(17, (hash, unit) {
      return ((hash * 31) + unit) & 0x7fffffff;
    });
