import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/notifications/reminder_service.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/core/time/local_calendar.dart';
import 'package:carepilot/features/medication/presentation/add_medication_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'archiving cancels immediately and excludes the plan from current work',
    () async {
      final plan = _medication();
      final repository = _LifecycleRepository([plan]);
      final reminders = _RecordingReminderService();
      final controller = _controller(repository, reminders);

      await controller.archiveMedication(plan);

      final archived = repository.medications.single;
      expect(repository.archivedIds, [plan.id]);
      expect(reminders.cancelled, [plan.id]);
      expect(reminders.scheduled, isEmpty);
      expect(archived.isArchived, isTrue);
      expect(
        dueMedicationSlotCount(
          medications: [archived],
          intakeStatusBySlot: const {},
          now: DateTime.now(),
        ),
        0,
      );
      expect(
        medicationPlansForSafety([archived], asOf: DateTime.now()),
        isEmpty,
      );
      expect(
        archived.isHistoricalOccurrenceEligibleAt(
          DateTime.now().subtract(const Duration(days: 1)),
        ),
        isTrue,
      );
    },
  );

  test(
    'controller preserves a history lock without scheduling a changed plan',
    () async {
      final plan = _medication();
      final repository = _LifecycleRepository([plan], historyLocked: true);
      final reminders = _RecordingReminderService();
      final controller = _controller(repository, reminders);

      await expectLater(
        controller.saveMedication(plan, intent: MedicationSaveIntent.update),
        throwsA(isA<MedicationPlanHistoryLocked>()),
      );

      expect(reminders.scheduled, isEmpty);
      expect(reminders.cancelled, isEmpty);
    },
  );

  test(
    'save and archive serialize reminder reconciliation for one plan',
    () async {
      final plan = _medication();
      final repository = _LifecycleRepository([plan]);
      final reminders = _BlockingReminderService();
      final controller = _controller(repository, reminders);

      final save = controller.saveMedication(
        plan,
        intent: MedicationSaveIntent.update,
      );
      await reminders.scheduleStarted.future;
      final archive = controller.archiveMedication(plan);

      reminders.releaseSchedule.complete();
      await Future.wait([save, archive]);

      expect(reminders.operations, ['schedule', 'cancel']);
    },
  );

  test(
    'a post-write audit failure completes the save and reconciles its reminder',
    () async {
      final plan = _medication();
      final ended = _medication(
        endDate: DateTime.now().subtract(const Duration(days: 1)),
      );
      final repository = _LifecycleRepository([
        plan,
      ], saveAuditFailsAfterWrite: true);
      final reminders = _RecordingReminderService();
      final controller = _controller(repository, reminders);

      await controller.saveMedication(
        ended,
        intent: MedicationSaveIntent.update,
      );

      expect(
        repository.medications.single.endDate,
        localDayStart(ended.endDate!),
      );
      expect(reminders.cancelled, [ended.id]);
      expect(reminders.scheduled, isEmpty);
      expect(controller.refreshCount, 1);
    },
  );

  test(
    'a committed save completes when reminder reconciliation cannot read storage',
    () async {
      final plan = _medication();
      final ended = _medication(
        endDate: DateTime.now().subtract(const Duration(days: 1)),
      );
      final repository = _LifecycleRepository(
        [plan],
        saveAuditFailsAfterWrite: true,
        listFailsAfterSave: true,
      );
      final reminders = _RecordingReminderService();
      final controller = _controller(repository, reminders);

      await controller.saveMedication(
        ended,
        intent: MedicationSaveIntent.update,
      );

      expect(
        repository.medications.single.endDate,
        localDayStart(ended.endDate!),
      );
      expect(reminders.cancelled, isEmpty);
      expect(reminders.scheduled, isEmpty);
      expect(controller.refreshCount, 1);
    },
  );

  test(
    'controller allows a correction before archive but blocks archive time',
    () async {
      final plan = _medication(archivedAt: DateTime.utc(2025, 7, 19, 12));
      final repository = _LifecycleRepository([plan]);
      final controller = _controller(repository, _RecordingReminderService());

      await controller.saveMedicationObservation(
        MedicationObservation(
          id: 'before-archive',
          medicationId: plan.id,
          recordedAt: DateTime.utc(2025, 7, 19, 11),
          text: 'Historical correction',
          severity: 2,
        ),
      );
      await expectLater(
        controller.saveMedicationObservation(
          MedicationObservation(
            id: 'at-archive',
            medicationId: plan.id,
            recordedAt: DateTime.utc(2025, 7, 19, 12),
            text: 'Not allowed',
            severity: 2,
          ),
        ),
        throwsA(isA<MedicationObservationOutsidePlanWindow>()),
      );

      expect(repository.observations.map((value) => value.id), [
        'before-archive',
      ]);
    },
  );

  testWidgets('history lock explains how to safely revise a documented plan', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    final controller = _HistoryLockedDialogController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [carePilotControllerProvider.overrideWith(() => controller)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AddMedicationDialog(initialMedication: _medication()),
          ),
        ),
      ),
    );

    final save = find.byKey(const Key('medication-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This plan already has documented intakes. To change it, end and archive this plan, then create a revised plan.',
      ),
      findsOneWidget,
    );
  });
}

_LifecycleController _controller(
  _LifecycleRepository repository,
  ReminderService reminders,
) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      reminderServiceProvider.overrideWithValue(reminders),
      carePilotControllerProvider.overrideWith(_LifecycleController.new),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier)
      as _LifecycleController;
}

Medication _medication({DateTime? archivedAt, DateTime? endDate}) => Medication(
  id: 'plan',
  name: 'Sertraline plan',
  ingredients: const [
    MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
  ],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2025, 7, 1),
  foodRequirement: MedicationFoodRequirement.unknown,
  archivedAt: archivedAt,
  endDate: endDate,
);

class _LifecycleController extends CarePilotController {
  final _build = Completer<AppSnapshot>();
  var refreshCount = 0;

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {
    refreshCount++;
  }
}

class _LifecycleRepository extends CarePilotRepository {
  _LifecycleRepository(
    List<Medication> medications, {
    this.historyLocked = false,
    this.saveAuditFailsAfterWrite = false,
    this.listFailsAfterSave = false,
  }) : medications = List.of(medications),
       super(CarePilotDatabase());

  final List<Medication> medications;
  final bool historyLocked;
  final bool saveAuditFailsAfterWrite;
  final bool listFailsAfterSave;
  final archivedIds = <String>[];
  final observations = <MedicationObservation>[];

  @override
  Future<List<Medication>> listMedications() async {
    if (listFailsAfterSave) {
      throw StateError('Simulated medication read failure');
    }
    return List.of(medications);
  }

  @override
  Future<bool> archiveMedication(String id, [DateTime? archivedAt]) async {
    final index = medications.indexWhere((medication) => medication.id == id);
    if (index == -1) throw StateError('Missing test plan');
    archivedIds.add(id);
    medications[index] = medications[index].withArchivedAt(
      archivedAt ?? DateTime.now(),
    );
    return true;
  }

  @override
  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    if (historyLocked) throw MedicationPlanHistoryLocked(medication.id);
    final index = medications.indexWhere((plan) => plan.id == medication.id);
    if (index == -1) {
      medications.add(medication);
    } else {
      medications[index] = medication;
    }
    if (saveAuditFailsAfterWrite) {
      throw MedicationSaveCommittedAuditFailed(
        StateError('Simulated audit failure'),
      );
    }
  }

  @override
  Future<void> saveMedicationObservation(
    MedicationObservation observation,
  ) async {
    observations.add(observation);
  }
}

class _RecordingReminderService extends ReminderService {
  final scheduled = <Medication>[];
  final cancelled = <String>[];

  @override
  Future<void> schedule(Medication medication) async {
    scheduled.add(medication);
  }

  @override
  Future<void> cancel(String medicationId) async {
    cancelled.add(medicationId);
  }
}

class _BlockingReminderService extends ReminderService {
  final scheduleStarted = Completer<void>();
  final releaseSchedule = Completer<void>();
  final operations = <String>[];

  @override
  Future<void> schedule(Medication medication) async {
    scheduleStarted.complete();
    await releaseSchedule.future;
    operations.add('schedule');
  }

  @override
  Future<void> cancel(String medicationId) async {
    operations.add('cancel');
  }
}

class _HistoryLockedDialogController extends CarePilotController {
  final _build = Completer<AppSnapshot>();

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<List<SafetyAssessment>> previewMedicationSafety(
    Medication medication,
  ) async => const [];

  @override
  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    throw MedicationPlanHistoryLocked(medication.id);
  }
}
