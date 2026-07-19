import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/notifications/reminder_service.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/features/medication/presentation/add_medication_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('archiving cancels immediately and excludes the plan from current work', () async {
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
  });

  test('controller preserves a history lock without scheduling a changed plan', () async {
    final plan = _medication();
    final repository = _LifecycleRepository([plan], historyLocked: true);
    final reminders = _RecordingReminderService();
    final controller = _controller(repository, reminders);

    await expectLater(
      controller.saveMedication(plan),
      throwsA(isA<MedicationPlanHistoryLocked>()),
    );

    expect(reminders.scheduled, isEmpty);
    expect(reminders.cancelled, isEmpty);
  });

  test('controller allows a correction before archive but blocks archive time', () async {
    final plan = _medication(archivedAt: DateTime.utc(2026, 7, 19, 12));
    final repository = _LifecycleRepository([plan]);
    final controller = _controller(repository, _RecordingReminderService());

    await controller.saveMedicationObservation(
      MedicationObservation(
        id: 'before-archive',
        medicationId: plan.id,
        recordedAt: DateTime.utc(2026, 7, 19, 11),
        text: 'Historical correction',
        severity: 2,
      ),
    );
    await expectLater(
      controller.saveMedicationObservation(
        MedicationObservation(
          id: 'at-archive',
          medicationId: plan.id,
          recordedAt: DateTime.utc(2026, 7, 19, 12),
          text: 'Not allowed',
          severity: 2,
        ),
      ),
      throwsA(isA<MedicationObservationOutsidePlanWindow>()),
    );

    expect(repository.observations.map((value) => value.id), ['before-archive']);
  });

  testWidgets('history lock explains how to safely revise a documented plan', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    final controller = _HistoryLockedDialogController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          carePilotControllerProvider.overrideWith(() => controller),
        ],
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

CarePilotController _controller(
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
  return container.read(carePilotControllerProvider.notifier);
}

Medication _medication({DateTime? archivedAt}) => Medication(
  id: 'plan',
  name: 'Sertraline plan',
  ingredients: const [
    MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
  ],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2026, 7, 1),
  foodRequirement: MedicationFoodRequirement.unknown,
  archivedAt: archivedAt,
);

class _LifecycleController extends CarePilotController {
  final _build = Completer<AppSnapshot>();

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {}
}

class _LifecycleRepository extends CarePilotRepository {
  _LifecycleRepository(
    List<Medication> medications, {
    this.historyLocked = false,
  }) : medications = List.of(medications),
       super(CarePilotDatabase());

  final List<Medication> medications;
  final bool historyLocked;
  final archivedIds = <String>[];
  final observations = <MedicationObservation>[];

  @override
  Future<List<Medication>> listMedications() async => List.of(medications);

  @override
  Future<bool> archiveMedication(String id, DateTime archivedAt) async {
    final index = medications.indexWhere((medication) => medication.id == id);
    if (index == -1) throw StateError('Missing test plan');
    archivedIds.add(id);
    medications[index] = medications[index].withArchivedAt(archivedAt);
    return true;
  }

  @override
  Future<void> saveMedication(Medication medication) async {
    if (historyLocked) throw MedicationPlanHistoryLocked(medication.id);
  }

  @override
  Future<void> saveMedicationObservation(MedicationObservation observation) async {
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

class _HistoryLockedDialogController extends CarePilotController {
  final _build = Completer<AppSnapshot>();

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<List<SafetyAssessment>> previewMedicationSafety(
    Medication medication,
  ) async => const [];

  @override
  Future<void> saveMedication(Medication medication) async {
    throw MedicationPlanHistoryLocked(medication.id);
  }
}
