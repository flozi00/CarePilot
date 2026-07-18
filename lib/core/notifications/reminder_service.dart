import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../domain/models.dart';

class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  Future<void> initialize() async {
    tz.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localTimezone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> requestPermission() async {
    if (Platform.isIOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    if (Platform.isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    return false;
  }

  Future<void> schedule(Medication medication) async {
    await cancel(medication.id);
    final now = tz.TZDateTime.now(tz.local);
    final start = medication.startDate;
    var firstDay = tz.TZDateTime(tz.local, now.year, now.month, now.day);
    if (start != null) {
      final configuredStart = tz.TZDateTime(
        tz.local,
        start.year,
        start.month,
        start.day,
      );
      if (configuredStart.isAfter(firstDay)) firstDay = configuredStart;
    }
    var scheduled = tz.TZDateTime(
      tz.local,
      firstDay.year,
      firstDay.month,
      firstDay.day,
      medication.scheduleHour,
      medication.scheduleMinute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        medication.scheduleHour,
        medication.scheduleMinute,
      );
    }
    final end = medication.endDate;
    if (end == null) {
      await _scheduleOne(
        medication,
        scheduled,
        id: _notificationId(medication.id, 0),
        repeatDaily: true,
      );
      return;
    }
    final endDay = tz.TZDateTime(
      tz.local,
      end.year,
      end.month,
      end.day,
      23,
      59,
    );
    for (
      var offset = 0;
      offset < _maximumDatedNotifications && !scheduled.isAfter(endDay);
      offset++
    ) {
      if (scheduled.isAfter(now)) {
        await _scheduleOne(
          medication,
          scheduled,
          id: _notificationId(medication.id, offset),
        );
      }
      scheduled = tz.TZDateTime(
        tz.local,
        scheduled.year,
        scheduled.month,
        scheduled.day + 1,
        medication.scheduleHour,
        medication.scheduleMinute,
      );
    }
  }

  Future<void> _scheduleOne(
    Medication medication,
    tz.TZDateTime scheduled, {
    required int id,
    bool repeatDaily = false,
  }) => _plugin.zonedSchedule(
    id: id,
    title: 'CarePilot Erinnerung',
    body: 'Eine geplante Einnahme ist fällig.',
    scheduledDate: scheduled,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        'medication_reminders',
        'Einnahmeerinnerungen',
        channelDescription: 'Lokale Erinnerungen für hinterlegte Einnahmepläne',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: true,
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
    payload: medication.id,
  );

  Future<void> cancel(String medicationId) async {
    for (var offset = 0; offset < _maximumDatedNotifications; offset++) {
      await _plugin.cancel(id: _notificationId(medicationId, offset));
    }
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  Future<void> scheduleWaterReminder({
    required int hour,
    required int minute,
  }) async {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Invalid water reminder time');
    }
    await cancelWaterReminder();
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }
    await _plugin.zonedSchedule(
      id: _waterReminderId,
      title: 'CarePilot Erinnerung',
      body: 'Eine Trinkpause kann jetzt sinnvoll sein.',
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'water_reminders',
          'Trinkerinnerungen',
          channelDescription: 'Optionale lokale Erinnerungen zum Trinken',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: false,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'water-reminder',
    );
  }

  Future<void> cancelWaterReminder() => _plugin.cancel(id: _waterReminderId);

  int _notificationId(String value, int offset) =>
      '$value:$offset'.codeUnits.fold<int>(17, (hash, unit) {
        return ((hash * 31) + unit) & 0x7fffffff;
      });
}

const _maximumDatedNotifications = 30;
const _waterReminderId = 729341;
