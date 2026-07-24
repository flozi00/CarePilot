import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/medication_supply_reminder.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/notifications/reminder_service.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('requires an active plan with an explicit current threshold', () {
    final now = DateTime.now();
    final lowPlan = _medication();
    final lowEstimate = MedicationSupplyEstimate.fromMedication(
      lowPlan,
      recordedTakenIntakes: 1,
    );

    expect(
      MedicationSupplyReminder.isEligible(lowPlan, lowEstimate, now: now),
      isTrue,
    );
    final depletedWithThreshold = MedicationSupplyEstimate.fromMedication(
      lowPlan,
      recordedTakenIntakes: 2,
    );
    expect(
      MedicationSupplyReminder.isEligible(
        lowPlan,
        depletedWithThreshold,
        now: now,
      ),
      isTrue,
    );

    final noThreshold = _medication(reorderAtQuantity: null);
    final depletedWithoutThreshold = MedicationSupplyEstimate.fromMedication(
      noThreshold,
      recordedTakenIntakes: 2,
    );
    expect(
      MedicationSupplyReminder.isEligible(
        noThreshold,
        depletedWithoutThreshold,
        now: now,
      ),
      isFalse,
    );

    final futurePlan = _medication(startDate: now.add(const Duration(days: 1)));
    final futureEstimate = MedicationSupplyEstimate.fromMedication(
      futurePlan,
      recordedTakenIntakes: 1,
    );
    expect(
      MedicationSupplyReminder.isEligible(futurePlan, futureEstimate, now: now),
      isFalse,
    );

    final archivedPlan = lowPlan.withArchivedAt(now);
    expect(
      MedicationSupplyReminder.isEligible(archivedPlan, lowEstimate, now: now),
      isFalse,
    );

    final staleSnapshot = MedicationSupplyEstimate.fromMedication(
      _medication(reorderAtQuantity: 0),
      recordedTakenIntakes: 0,
    );
    expect(
      MedicationSupplyReminder.isEligible(lowPlan, staleSnapshot, now: now),
      isFalse,
    );

    final revisedPlan = _medication(countedQuantity: 1);
    final revisedEstimate = MedicationSupplyEstimate.fromMedication(
      revisedPlan,
      recordedTakenIntakes: 0,
    );
    expect(
      MedicationSupplyReminder.episodeFingerprint(revisedEstimate),
      isNot(MedicationSupplyReminder.episodeFingerprint(lowEstimate)),
    );
  });

  test('episode state is device-local and is discarded on import', () {
    expect(
      MedicationSupplyReminder.deviceLocalSettingKeys,
      containsAll([
        MedicationSupplyReminder.enabledSettingKey,
        MedicationSupplyReminder.episodeStateSettingKey,
        MedicationSupplyReminder.permissionConfirmedSettingKey,
      ]),
    );
    expect(
      MedicationSupplyReminder.retainDeviceSettingAfterImport(
        MedicationSupplyReminder.episodeStateSettingKey,
      ),
      isFalse,
    );
    expect(
      MedicationSupplyReminder.retainDeviceSettingAfterImport(
        MedicationSupplyReminder.enabledSettingKey,
      ),
      isTrue,
    );
    expect(
      MedicationSupplyReminder.retainDeviceSettingAfterImport('unrelated'),
      isFalse,
    );
  });

  test(
    'records one generic episode, re-arms after a correction, and cancels',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository([plan]);
      final reminders = _SupplyReminderService();
      final controller = _controller(repository, reminders);

      await controller.configureMedicationSupplyReminder(enabled: true);
      expect(reminders.shown, isEmpty);
      expect(reminders.cancelCount, greaterThanOrEqualTo(1));
      expect(
        repository.settings[MedicationSupplyReminder.enabledSettingKey],
        'true',
      );

      final receipt = await controller.recordIntake(plan, IntakeStatus.taken);
      expect(reminders.shown, hasLength(1));

      await controller.reconcileAfterImport();
      expect(
        reminders.shown,
        hasLength(1),
        reason: 'the same documented count baseline is one episode',
      );

      await controller.restoreIntake(receipt);
      expect(reminders.cancelCount, greaterThanOrEqualTo(2));
      expect(
        repository.settings.containsKey(
          MedicationSupplyReminder.episodeStateSettingKey,
        ),
        isFalse,
      );

      await controller.recordIntake(plan, IntakeStatus.taken);
      expect(reminders.shown, hasLength(2));
    },
  );

  test(
    'startup, import, archive, and unknown supply all reconcile safely',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository(
        [plan],
        takenIntakes: 1,
        settings: {
          MedicationSupplyReminder.enabledSettingKey: 'true',
          MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        },
      );
      final reminders = _SupplyReminderService();
      final controller = _controller(repository, reminders);

      await controller.reconcileAfterImport();
      expect(reminders.shown, hasLength(1));

      await controller.reconcileAfterImport();
      expect(reminders.shown, hasLength(1));

      repository.includeEstimate = false;
      await controller.reconcileAfterImport();
      expect(reminders.cancelCount, greaterThanOrEqualTo(1));

      repository.includeEstimate = true;
      await controller.reconcileAfterImport();
      expect(reminders.shown, hasLength(2));

      await controller.archiveMedication(plan);
      expect(reminders.cancelCount, greaterThanOrEqualTo(2));
      expect(reminders.shown, hasLength(2));
    },
  );

  test(
    'saving a revised documented count re-arms a low-supply episode',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository(
        [plan],
        takenIntakes: 1,
        settings: {
          MedicationSupplyReminder.enabledSettingKey: 'true',
          MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        },
      );
      final reminders = _SupplyReminderService();
      final controller = _controller(repository, reminders);

      await controller.reconcileAfterImport();
      expect(reminders.shown, hasLength(1));

      await controller.saveMedication(
        _medication(countedQuantity: 1),
        intent: MedicationSaveIntent.update,
      );

      expect(reminders.shown, hasLength(2));
    },
  );

  test(
    'an intake cannot revive a low-supply prompt after archive or delete',
    () async {
      final plan = _medication();
      final gate = Completer<void>();
      final started = Completer<void>();
      final repository = _SupplyReminderRepository(
        [plan],
        settings: {
          MedicationSupplyReminder.enabledSettingKey: 'true',
          MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        },
        intakeGate: gate,
        intakeStarted: started,
      );
      final reminders = _SupplyReminderService();
      final controller = _controller(repository, reminders);

      final intake = controller.recordIntake(plan, IntakeStatus.taken);
      await started.future;
      final archive = controller.archiveMedication(plan);
      gate.complete();
      await Future.wait([intake, archive]);

      expect(reminders.isSupplyNotificationVisible, isFalse);

      await controller.permanentlyDeleteMedication(plan);
      expect(reminders.isSupplyNotificationVisible, isFalse);
    },
  );

  test(
    'a generic notification permission request does not re-arm a supply episode',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository(
        [plan],
        takenIntakes: 1,
        settings: {
          MedicationSupplyReminder.enabledSettingKey: 'true',
          MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        },
      );
      final reminders = _SupplyReminderService();
      final controller = _controller(repository, reminders);

      await controller.reconcileAfterImport();
      expect(reminders.shown, hasLength(1));

      expect(await controller.requestReminderPermission(), isTrue);
      expect(reminders.shown, hasLength(1));
      expect(
        repository.settings[MedicationSupplyReminder
            .permissionConfirmedSettingKey],
        'true',
      );

      expect(await controller.requestReminderPermission(), isTrue);
      expect(reminders.shown, hasLength(1));
    },
  );

  test(
    'a denied permission request leaves the low-supply preference off',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository([plan], takenIntakes: 1);
      final reminders = _SupplyReminderService(permissionGranted: false);
      final controller = _controller(repository, reminders);

      expect(
        await controller.configureMedicationSupplyReminder(enabled: true),
        isFalse,
      );
      expect(
        repository.settings[MedicationSupplyReminder.enabledSettingKey],
        'false',
      );
      expect(reminders.shown, isEmpty);
      expect(
        repository.settings.containsKey(
          MedicationSupplyReminder.episodeStateSettingKey,
        ),
        isFalse,
      );
    },
  );

  test(
    'an unconfirmed stored preference cannot show or persist an episode',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository(
        [plan],
        takenIntakes: 1,
        settings: {MedicationSupplyReminder.enabledSettingKey: 'true'},
      );
      final reminders = _SupplyReminderService();
      final controller = _controller(repository, reminders);

      await controller.reconcileAfterImport();

      expect(reminders.shown, isEmpty);
      expect(
        repository.settings.containsKey(
          MedicationSupplyReminder.episodeStateSettingKey,
        ),
        isFalse,
      );
    },
  );

  test(
    'enabling after availability loss requests permission and re-arms',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository(
        [plan],
        takenIntakes: 1,
        settings: {
          MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        },
      );
      final reminders = _SupplyReminderService(
        supplyReminderAvailable: false,
        supplyReminderAvailableAfterPermissionRequest: true,
      );
      final controller = _controller(repository, reminders);

      expect(
        await controller.configureMedicationSupplyReminder(enabled: true),
        isTrue,
      );
      expect(reminders.permissionRequestCount, 1);
      expect(reminders.shown, hasLength(1));
    },
  );

  test(
    'unavailable notifications do not consume a low-supply episode',
    () async {
      final plan = _medication();
      final repository = _SupplyReminderRepository(
        [plan],
        takenIntakes: 1,
        settings: {
          MedicationSupplyReminder.enabledSettingKey: 'true',
          MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        },
      );
      final reminders = _SupplyReminderService(supplyReminderAvailable: false);
      final controller = _controller(repository, reminders);

      await controller.reconcileAfterImport();

      expect(reminders.shown, isEmpty);
      expect(reminders.cancelCount, greaterThanOrEqualTo(1));
      expect(
        repository.settings.containsKey(
          MedicationSupplyReminder.episodeStateSettingKey,
        ),
        isFalse,
      );
    },
  );
}

CarePilotController _controller(
  _SupplyReminderRepository repository,
  _SupplyReminderService reminders,
) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      reminderServiceProvider.overrideWithValue(reminders),
      carePilotControllerProvider.overrideWith(_SupplyReminderController.new),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier);
}

Medication _medication({
  int? reorderAtQuantity = 1,
  int countedQuantity = 2,
  DateTime? startDate,
}) {
  final now = DateTime.now();
  return Medication(
    id: 'plan',
    name: 'Private plan name',
    ingredients: const [
      MedicationIngredient(name: 'Alpha', amount: 1, unit: 'mg'),
    ],
    scheduleHour: 8,
    scheduleMinute: 0,
    isSupplement: false,
    createdAt: now.toUtc().subtract(const Duration(days: 2)),
    startDate: startDate,
    supply: MedicationSupplySnapshot(
      packQuantity: 2,
      countedQuantity: countedQuantity,
      unitsPerDocumentedIntake: 1,
      documentedAt: now.toUtc().subtract(const Duration(hours: 1)),
      reorderAtQuantity: reorderAtQuantity,
    ),
  );
}

class _SupplyReminderController extends CarePilotController {
  final _build = Completer<AppSnapshot>();

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {}
}

class _SupplyReminderRepository extends CarePilotRepository {
  _SupplyReminderRepository(
    List<Medication> medications, {
    this.takenIntakes = 0,
    Map<String, String>? settings,
    this.intakeGate,
    this.intakeStarted,
  }) : includeEstimate = true,
       medications = List.of(medications),
       settings = Map.of(settings ?? const {}),
       super(CarePilotDatabase());

  final List<Medication> medications;
  final Map<String, String> settings;
  int takenIntakes;
  bool includeEstimate;
  final Completer<void>? intakeGate;
  final Completer<void>? intakeStarted;

  @override
  Future<String?> getSetting(String key) async => settings[key];

  @override
  Future<void> setSetting(String key, String value) async {
    settings[key] = value;
  }

  @override
  Future<void> deleteSetting(String key) async {
    settings.remove(key);
  }

  @override
  Future<List<Medication>> listMedications() async => List.of(medications);

  @override
  Future<Map<String, MedicationSupplyEstimate>> medicationSupplyEstimates(
    Iterable<Medication> source,
  ) async {
    if (!includeEstimate) return const {};
    return {
      for (final medication in source)
        if (medication.supply != null)
          medication.id: MedicationSupplyEstimate.fromMedication(
            medication,
            recordedTakenIntakes: takenIntakes,
          ),
    };
  }

  @override
  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    final index = medications.indexWhere(
      (stored) => stored.id == medication.id,
    );
    if (index == -1) {
      medications.add(medication);
    } else {
      medications[index] = medication;
    }
  }

  @override
  Future<MedicationIntakeWriteResult> recordIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    intakeStarted?.complete();
    final gate = intakeGate;
    if (gate != null) await gate.future;
    if (status == IntakeStatus.taken) takenIntakes++;
    return const MedicationIntakeWriteResult(
      eventId: 'intake',
      previousEvent: null,
    );
  }

  @override
  Future<bool> restoreIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required String expectedEventId,
    required MedicationIntakePreviousEvent? previousEvent,
  }) async {
    if (takenIntakes > 0) takenIntakes--;
    return true;
  }

  @override
  Future<bool> archiveMedication(String id, [DateTime? archivedAt]) async {
    final index = medications.indexWhere((medication) => medication.id == id);
    if (index == -1) return false;
    medications[index] = medications[index].withArchivedAt(
      archivedAt ?? DateTime.now(),
    );
    return true;
  }

  @override
  Future<void> permanentlyDeleteMedication(String id) async {
    medications.removeWhere((medication) => medication.id == id);
  }
}

class _SupplyReminderService extends ReminderService {
  _SupplyReminderService({
    this.permissionGranted = true,
    this._supplyReminderAvailable = true,
    this.supplyReminderAvailableAfterPermissionRequest,
  });

  final shown = <MedicationSupplyReminderNotificationLocale>[];
  final bool permissionGranted;
  final bool? supplyReminderAvailableAfterPermissionRequest;
  late bool _supplyReminderAvailable;
  var cancelCount = 0;
  var isSupplyNotificationVisible = false;
  var permissionRequestCount = 0;

  @override
  Future<void> schedule(Medication medication) async {}

  @override
  Future<void> cancel(String medicationId) async {}

  @override
  Future<bool> isMedicationSupplyReminderAvailable() async =>
      _supplyReminderAvailable;

  @override
  Future<void> showMedicationSupplyReminder(
    MedicationSupplyReminderNotificationLocale locale,
  ) async {
    shown.add(locale);
    isSupplyNotificationVisible = true;
  }

  @override
  Future<void> cancelMedicationSupplyReminder() async {
    cancelCount++;
    isSupplyNotificationVisible = false;
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequestCount++;
    if (permissionGranted &&
        supplyReminderAvailableAfterPermissionRequest != null) {
      _supplyReminderAvailable = supplyReminderAvailableAfterPermissionRequest!;
    }
    return permissionGranted;
  }
}
