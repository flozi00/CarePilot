import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../domain/medication_entry_validation.dart';
import '../domain/models.dart';
import '../../l10n/app_localizations.dart';

/// The only supported lock-screen language choices for the fixed, generic
/// low-supply prompt. Callers cannot supply arbitrary notification text.
enum MedicationSupplyReminderNotificationLocale { de, en }

class ReminderService {
  /// Maximum future dated occurrences kept with the operating system at once.
  /// The controller refreshes this rolling horizon whenever CarePilot opens.
  static const maximumDatedMedicationNotifications = 30;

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

  /// Returns whether this device can currently display the generic low-supply
  /// prompt. A stored preference is not treated as proof: notification access
  /// can be revoked after it was granted. Unsupported or indeterminate
  /// platforms fail closed so no delivery episode is recorded without a
  /// current OS capability check.
  Future<bool> isMedicationSupplyReminderAvailable() async {
    try {
      if (Platform.isAndroid) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.areNotificationsEnabled() ==
            true;
      }
      if (Platform.isIOS) {
        final permissions = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.checkPermissions();
        return permissions?.isEnabled == true &&
            permissions?.isAlertEnabled == true;
      }
    } on Object {
      // Local reminder delivery is optional. Unknown OS state is not a grant.
    }
    return false;
  }

  Future<void> schedule(Medication medication) async {
    // Keep this guard at the notification boundary as well as in the
    // controller: a stale caller must never revive reminders for a historical
    // plan, even when its schedule itself is malformed.
    if (medication.isArchived) {
      await cancel(medication.id);
      return;
    }
    final slots = const MedicationEntryValidator().normalizeScheduleSlots(
      medication,
    );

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
    final end = medication.endDate;
    if (end == null) {
      for (final (slotIndex, slot) in slots.indexed) {
        await _scheduleOne(
          medication,
          _firstScheduledAt(now: now, firstDay: firstDay, slot: slot),
          id: _recurringNotificationId(medication.id, slotIndex),
          repeatDaily: true,
        );
      }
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
    final nextBySlot = [
      for (final slot in slots)
        _firstScheduledAt(now: now, firstDay: firstDay, slot: slot),
    ];
    // A finite plan uses a single bounded horizon across all times. This keeps
    // the total below iOS's pending-notification limit while still scheduling
    // the earliest documented occurrences in chronological order.
    for (
      var occurrenceIndex = 0;
      occurrenceIndex < maximumDatedMedicationNotifications;
      occurrenceIndex++
    ) {
      final slotIndex = _nextSlotIndexBeforeEnd(nextBySlot, endDay);
      if (slotIndex == null) break;
      final scheduled = nextBySlot[slotIndex];
      await _scheduleOne(
        medication,
        scheduled,
        id: _datedNotificationId(medication.id, occurrenceIndex),
      );
      final slot = slots[slotIndex];
      nextBySlot[slotIndex] = tz.TZDateTime(
        tz.local,
        scheduled.year,
        scheduled.month,
        scheduled.day + 1,
        slot.hour,
        slot.minute,
      );
    }
  }

  int? _nextSlotIndexBeforeEnd(
    List<tz.TZDateTime> nextBySlot,
    tz.TZDateTime endDay,
  ) {
    int? nextIndex;
    for (var index = 0; index < nextBySlot.length; index++) {
      final scheduled = nextBySlot[index];
      if (scheduled.isAfter(endDay)) continue;
      if (nextIndex == null || scheduled.isBefore(nextBySlot[nextIndex])) {
        nextIndex = index;
      }
    }
    return nextIndex;
  }

  tz.TZDateTime _firstScheduledAt({
    required tz.TZDateTime now,
    required tz.TZDateTime firstDay,
    required MedicationScheduleSlot slot,
  }) {
    var scheduled = tz.TZDateTime(
      tz.local,
      firstDay.year,
      firstDay.month,
      firstDay.day,
      slot.hour,
      slot.minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        slot.hour,
        slot.minute,
      );
    }
    return scheduled;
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
    // v1 used one ID per day without a slot component. Keep cancelling its
    // bounded range so upgrades and edits cannot leave a legacy reminder.
    for (
      var offset = 0;
      offset < maximumDatedMedicationNotifications;
      offset++
    ) {
      await _plugin.cancel(id: _legacyNotificationId(medicationId, offset));
    }
    // Recurring IDs are position based instead of slot-ID based: a removed
    // slot is no longer available to identify itself, but every bounded
    // position is still cancellable. Scheduling clears this range first.
    for (
      var slotIndex = 0;
      slotIndex < MedicationEntryValidator.maximumScheduleSlots;
      slotIndex++
    ) {
      await _plugin.cancel(
        id: _recurringNotificationId(medicationId, slotIndex),
      );
    }
    for (
      var occurrenceIndex = 0;
      occurrenceIndex < maximumDatedMedicationNotifications;
      occurrenceIndex++
    ) {
      await _plugin.cancel(
        id: _datedNotificationId(medicationId, occurrenceIndex),
      );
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

  /// Schedules a generic, local daily prompt. Its visible copy intentionally
  /// does not reveal food, medication, or other health information.
  Future<void> scheduleMealLoggingReminder({
    required int hour,
    required int minute,
  }) async {
    ReminderSchedule.validateTime(hour: hour, minute: minute);
    await cancelMealLoggingReminder();
    await _plugin.zonedSchedule(
      id: _mealLoggingReminderId,
      title: 'CarePilot Erinnerung',
      body: 'Eine persönliche Routine kann jetzt passend sein.',
      scheduledDate: ReminderSchedule.nextDaily(
        now: tz.TZDateTime.now(tz.local),
        hour: hour,
        minute: minute,
      ),
      notificationDetails: _routineNotificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'meal-logging-reminder',
    );
  }

  Future<void> cancelMealLoggingReminder() =>
      _plugin.cancel(id: _mealLoggingReminderId);

  /// Schedules a generic, local weekly prompt. The notification avoids
  /// exposing weight or any other health data on the lock screen.
  Future<void> scheduleWeighInReminder({
    required int weekday,
    required int hour,
    required int minute,
  }) async {
    ReminderSchedule.validateWeekday(weekday);
    ReminderSchedule.validateTime(hour: hour, minute: minute);
    await cancelWeighInReminder();
    await _plugin.zonedSchedule(
      id: _weighInReminderId,
      title: 'CarePilot Erinnerung',
      body: 'Eine private Notiz kann heute passend sein.',
      scheduledDate: ReminderSchedule.nextWeekly(
        now: tz.TZDateTime.now(tz.local),
        weekday: weekday,
        hour: hour,
        minute: minute,
      ),
      notificationDetails: _routineNotificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: 'weigh-in-reminder',
    );
  }

  Future<void> cancelWeighInReminder() =>
      _plugin.cancel(id: _weighInReminderId);

  /// Shows one generic, local notification after an explicitly documented
  /// package count reaches the user's own threshold. It intentionally accepts
  /// no medication name, amount, schedule, or treatment data, so those details
  /// cannot appear on a lock screen through this notification path.
  Future<void> showMedicationSupplyReminder(
    MedicationSupplyReminderNotificationLocale locale,
  ) async {
    final languageCode = locale == MedicationSupplyReminderNotificationLocale.de
        ? 'de'
        : 'en';
    final copy = lookupAppLocalizations(Locale(languageCode));
    await _plugin.show(
      id: _medicationSupplyReminderId,
      title: copy.medicationSupplyReminderNotificationTitle,
      body: copy.medicationSupplyReminderNotificationBody,
      notificationDetails: _routineNotificationDetails,
      payload: 'medication-supply-reminder',
    );
  }

  /// Dismisses the generic local low-supply notification when its documented
  /// episode is no longer current or the person turns the preference off.
  Future<void> cancelMedicationSupplyReminder() =>
      _plugin.cancel(id: _medicationSupplyReminderId);

  int _legacyNotificationId(String medicationId, int offset) =>
      _notificationId('$medicationId:$offset');

  int _recurringNotificationId(String medicationId, int slotIndex) =>
      _notificationId('medication-recurring-v1:$medicationId:$slotIndex');

  int _datedNotificationId(String medicationId, int occurrenceIndex) =>
      _notificationId('medication-dated-v1:$medicationId:$occurrenceIndex');

  int _notificationId(String value) =>
      value.codeUnits.fold<int>(17, (hash, unit) {
        return ((hash * 31) + unit) & 0x7fffffff;
      });
}

/// Small, platform-free scheduling helpers shared by notification calls and
/// tests. Weekdays use [DateTime.monday] through [DateTime.sunday].
abstract final class ReminderSchedule {
  static void validateTime({required int hour, required int minute}) {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Invalid reminder time');
    }
  }

  static void validateWeekday(int weekday) {
    if (weekday < DateTime.monday || weekday > DateTime.sunday) {
      throw ArgumentError.value(weekday, 'weekday', 'must be Monday to Sunday');
    }
  }

  static tz.TZDateTime nextDaily({
    required tz.TZDateTime now,
    required int hour,
    required int minute,
  }) {
    validateTime(hour: hour, minute: minute);
    var scheduled = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }
    return scheduled;
  }

  static tz.TZDateTime nextWeekly({
    required tz.TZDateTime now,
    required int weekday,
    required int hour,
    required int minute,
  }) {
    validateWeekday(weekday);
    validateTime(hour: hour, minute: minute);
    final daysUntilWeekday = (weekday - now.weekday + 7) % 7;
    var scheduled = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + daysUntilWeekday,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + daysUntilWeekday + 7,
        hour,
        minute,
      );
    }
    return scheduled;
  }
}

const _waterReminderId = 729341;
const _mealLoggingReminderId = 729342;
const _weighInReminderId = 729343;
const _medicationSupplyReminderId = 729344;

const _routineNotificationDetails = NotificationDetails(
  android: AndroidNotificationDetails(
    'personal_reminders',
    'Persönliche Erinnerungen',
    channelDescription:
        'Optionale lokale Erinnerungen für persönliche Routinen',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  ),
  iOS: DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: false,
    presentSound: true,
  ),
);
