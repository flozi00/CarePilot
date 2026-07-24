import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/safety_rules_engine.dart';
import 'package:carepilot/core/notifications/reminder_service.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('safety plans include only active plans and substitute edits by ID', () {
    final asOf = DateTime(2026, 7, 19, 10);

    final plans = medicationPlansForSafety([
      _medication(id: 'active'),
      _medication(id: 'ends-today', endDate: DateTime(2026, 7, 19)),
      _medication(id: 'ended', endDate: DateTime(2026, 7, 18)),
      _medication(id: 'future', startDate: DateTime(2026, 7, 20)),
    ], asOf: asOf);

    expect(plans.map((plan) => plan.id), ['active', 'ends-today']);

    final editedPlans = medicationPlansForSafety(
      [_medication(id: 'edited', ingredient: 'Alpha')],
      asOf: asOf,
      replacement: _medication(id: 'edited', ingredient: 'Omega'),
    );

    expect(editedPlans, hasLength(1));
    expect(editedPlans.single.ingredients.single.name, 'Omega');
  });

  test(
    'a safety preview replaces the edited plan and ignores inactive plans',
    () async {
      final repository = _MedicationLifecycleRepository(
        medications: [
          _medication(id: 'edited', ingredient: 'Sertralin'),
          _medication(id: 'active', ingredient: 'Ibuprofen'),
          _medication(
            id: 'ended',
            ingredient: 'Levothyroxin',
            endDate: DateTime.now().subtract(const Duration(days: 2)),
          ),
          _medication(
            id: 'future',
            ingredient: 'Calcium',
            startDate: DateTime.now().add(const Duration(days: 2)),
          ),
        ],
        safetyRules: [
          _rule('sertraline-ibuprofen', 'sertraline', 'ibuprofen'),
          _rule('levothyroxine-ibuprofen', 'levothyroxine', 'ibuprofen'),
          _rule('calcium-ibuprofen', 'calcium', 'ibuprofen'),
        ],
      );
      final controller = _controller(repository: repository);

      final preview = await controller.previewMedicationSafety(
        _medication(id: 'edited', ingredient: 'Magnesium'),
      );

      expect(preview, isEmpty);
    },
  );

  test('a safety preview fails closed for a new unresolved identity', () async {
    final repository = _MedicationLifecycleRepository();
    final controller = _controller(repository: repository);

    final preview = await controller.previewMedicationSafety(
      _medication(id: 'free-text', ingredient: 'abacavir'),
    );

    expect(preview, hasLength(1));
    expect(preview.single.severity, SafetySeverity.insufficient);
    expect(
      preview.single.title,
      startsWith(SafetyRulesEngine.unresolvedMedicationIdentityTitle),
    );
  });

  test(
    'a quick nutrition total fails closed for medication-food context',
    () async {
      final repository = _MedicationLifecycleRepository(
        meals: [
          Meal(
            id: 'quick-total',
            eatenAt: DateTime.now(),
            items: const [],
            quickNutrition: QuickNutritionEntry(energyKcal: 320),
          ),
        ],
      );
      final controller = _controller(repository: repository);

      final preview = await controller.previewMedicationSafety(
        _medication(id: 'with-quick-total'),
      );

      final incomplete = preview.where(
        (assessment) =>
            assessment.title ==
            SafetyRulesEngine.incompleteFoodCategoryDataTitle,
      );
      expect(incomplete, hasLength(1));
      expect(incomplete.single.severity, SafetySeverity.insufficient);
    },
  );

  test(
    'a safety preview forwards the signed pack schema to the engine',
    () async {
      Future<List<SafetyAssessment>> previewForSchema(int schemaVersion) {
        final repository = _MedicationLifecycleRepository(
          medications: [_medication(id: 'ibuprofen', ingredient: 'Ibuprofen')],
          safetyRules: [_rule('atc-pair', 'atc:N06AB', 'atc:M01AE')],
          safetyPackSchemaVersion: schemaVersion,
        );
        return _controller(repository: repository).previewMedicationSafety(
          _medication(id: 'sertraline', ingredient: 'Sertralin'),
        );
      }

      final v1Preview = await previewForSchema(1);
      final v2Preview = await previewForSchema(2);

      expect(
        v1Preview.map((assessment) => assessment.ruleId),
        isNot(contains('atc-pair')),
      );
      expect(
        v2Preview.map((assessment) => assessment.ruleId),
        contains('atc-pair'),
      );
    },
  );

  test(
    'an approximate RxNorm alias stays unresolved through preview and save until a trusted local selection',
    () async {
      final repository = _MedicationLifecycleRepository(
        medications: [_medication(id: 'ibuprofen', ingredient: 'Ibuprofen')],
        safetyRules: [_rule('sertraline-ibuprofen', 'sertraline', 'ibuprofen')],
      );
      final controller = _controller(repository: repository);
      final approximateRxNormAlias = Medication(
        id: 'sertraline',
        name: 'Approximate RxNorm plan',
        ingredients: const [
          MedicationIngredient(
            name: 'Sertralin',
            amount: 50,
            unit: 'mg',
            requiresManualIdentityReview: true,
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2026, 7, 1),
      );

      final unresolvedPreview = await controller.previewMedicationSafety(
        approximateRxNormAlias,
      );

      expect(unresolvedPreview, hasLength(1));
      expect(unresolvedPreview.single.severity, SafetySeverity.insufficient);
      expect(
        unresolvedPreview.single.title,
        startsWith(SafetyRulesEngine.unresolvedMedicationIdentityTitle),
      );
      expect(unresolvedPreview.single.ruleId, isNull);

      await controller.saveMedication(
        approximateRxNormAlias,
        intent: MedicationSaveIntent.create,
      );

      final persistedApproximate = repository.saved.single.ingredients.single;
      expect(persistedApproximate.requiresManualIdentityReview, isTrue);
      expect(persistedApproximate.canonicalId, isNull);
      expect(persistedApproximate.canonicalName, isNull);
      expect(persistedApproximate.classFlags, isEmpty);

      // The dialog creates this raw, unmarked entry only after someone taps
      // its explicit trusted-local catalog action.
      final trustedLocalSelection = Medication(
        id: approximateRxNormAlias.id,
        name: approximateRxNormAlias.name,
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: approximateRxNormAlias.createdAt,
      );

      final curatedPreview = await controller.previewMedicationSafety(
        trustedLocalSelection,
      );
      expect(curatedPreview.single.ruleId, 'sertraline-ibuprofen');
      expect(
        curatedPreview.any(
          (assessment) => assessment.title.startsWith(
            SafetyRulesEngine.unresolvedMedicationIdentityTitle,
          ),
        ),
        isFalse,
      );

      await controller.saveMedication(
        trustedLocalSelection,
        intent: MedicationSaveIntent.update,
      );

      final persistedCurated = repository.saved.last.ingredients.single;
      expect(persistedCurated.requiresManualIdentityReview, isFalse);
      expect(persistedCurated.canonicalId, 'sertraline');
      expect(persistedCurated.canonicalName, 'sertraline');
    },
  );

  test('saving an ended plan cancels its old reminder', () async {
    final repository = _MedicationLifecycleRepository();
    final reminders = _RecordingReminderService();
    final controller = _controller(
      repository: repository,
      reminders: reminders,
    );
    final ended = _medication(
      id: 'ended',
      endDate: DateTime.now().subtract(const Duration(days: 2)),
    );

    await controller.saveMedication(ended, intent: MedicationSaveIntent.create);

    expect(repository.saved.map((plan) => plan.id), ['ended']);
    expect(reminders.cancelled, ['ended']);
    expect(reminders.scheduled, isEmpty);
  });

  test(
    'saving a future plan schedules its reminder from its start date',
    () async {
      final repository = _MedicationLifecycleRepository();
      final reminders = _RecordingReminderService();
      final controller = _controller(
        repository: repository,
        reminders: reminders,
      );
      final future = _medication(
        id: 'future',
        startDate: DateTime.now().add(const Duration(days: 2)),
      );

      await controller.saveMedication(
        future,
        intent: MedicationSaveIntent.create,
      );

      expect(repository.saved.map((plan) => plan.id), ['future']);
      expect(reminders.scheduled.map((plan) => plan.id), ['future']);
      expect(reminders.cancelled, isEmpty);
    },
  );

  test(
    'recording an intake rejects an inactive stored plan without writing',
    () async {
      final ended = _medication(
        id: 'ended',
        endDate: DateTime.now().subtract(const Duration(days: 2)),
      );
      final repository = _MedicationLifecycleRepository(medications: [ended]);
      final controller = _controller(repository: repository);

      await expectLater(
        controller.recordIntake(_medication(id: ended.id), IntakeStatus.taken),
        throwsArgumentError,
      );

      expect(repository.intakeWrites, isEmpty);
    },
  );

  test('Undo restores the prior status captured by the intake write', () async {
    final medication = _medication(id: 'active');
    final repository = _MedicationLifecycleRepository(
      medications: [medication],
      previousEventForRecordedIntake: const MedicationIntakePreviousEvent(
        id: 'prior-intake',
        status: IntakeStatus.missed,
        recordedAt: '2026-07-19T08:15:00.000Z',
      ),
    );
    final controller = _controller(repository: repository);
    final slot = medication.dailyScheduleSlots.single;

    final receipt = await controller.recordIntake(
      medication,
      IntakeStatus.taken,
      slot: slot,
    );

    expect(receipt.restoresPreviousStatus, isTrue);
    expect(repository.intakeWrites, hasLength(1));
    final write = repository.intakeWrites.single;
    expect(write.medication, medication);
    expect(write.slot.id, slot.id);
    expect(write.slot.hour, slot.hour);
    expect(write.slot.minute, slot.minute);
    expect(write.day, isA<DateTime>());
    expect(write.status, IntakeStatus.taken);

    await controller.restoreIntake(receipt);

    expect(repository.intakeRestores, hasLength(1));
    final restore = repository.intakeRestores.single;
    expect(restore.medication, medication);
    expect(restore.slot.id, slot.id);
    expect(restore.slot.hour, slot.hour);
    expect(restore.slot.minute, slot.minute);
    expect(restore.day, isA<DateTime>());
    expect(restore.expectedEventId, 'intake-0');
    expect(restore.previousEvent?.id, 'prior-intake');
    expect(restore.previousEvent?.status, IntakeStatus.missed);
    expect(restore.previousEvent?.recordedAt, '2026-07-19T08:15:00.000Z');
  });

  test(
    'Undo removes a new intake and fails closed when it becomes stale',
    () async {
      final medication = _medication(id: 'active');
      final repository = _MedicationLifecycleRepository(
        medications: [medication],
        restoreSucceeds: false,
      );
      final controller = _controller(repository: repository);

      final receipt = await controller.recordIntake(
        medication,
        IntakeStatus.taken,
      );

      expect(receipt.restoresPreviousStatus, isFalse);
      await expectLater(controller.restoreIntake(receipt), throwsStateError);
      expect(repository.intakeRestores.single.previousEvent, isNull);
    },
  );
}

CarePilotController _controller({
  required _MedicationLifecycleRepository repository,
  ReminderService? reminders,
}) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      reminderServiceProvider.overrideWithValue(
        reminders ?? _RecordingReminderService(),
      ),
      carePilotControllerProvider.overrideWith(
        _MedicationLifecycleController.new,
      ),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier);
}

Medication _medication({
  required String id,
  String ingredient = 'Alpha',
  DateTime? startDate,
  DateTime? endDate,
}) => Medication(
  id: id,
  name: '$ingredient plan',
  ingredients: [MedicationIngredient(name: ingredient, amount: 1, unit: 'mg')],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2026, 7, 1),
  startDate: startDate,
  endDate: endDate,
);

SafetyRule _rule(String id, String ingredientA, String ingredientB) =>
    SafetyRule(
      id: id,
      ingredientA: ingredientA,
      ingredientB: ingredientB,
      severity: SafetySeverity.major,
      problem: 'Fixture problem',
      action: 'Fixture action',
      evidenceQuality: 'Fixture evidence',
      source: 'Fixture source',
      reviewedAt: DateTime.utc(2026, 7, 1),
    );

class _MedicationLifecycleController extends CarePilotController {
  final _build = Completer<AppSnapshot>();

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {}
}

class _MedicationLifecycleRepository extends CarePilotRepository {
  _MedicationLifecycleRepository({
    List<Medication> medications = const [],
    List<Meal> meals = const [],
    List<SafetyRule> safetyRules = const [],
    this.safetyPackSchemaVersion = 1,
    this.previousEventForRecordedIntake,
    this.restoreSucceeds = true,
  }) : _medications = List.of(medications),
       _meals = List.of(meals),
       _safetyRules = List.of(safetyRules),
       super(CarePilotDatabase());

  final List<Medication> _medications;
  final List<Meal> _meals;
  final List<SafetyRule> _safetyRules;
  final int safetyPackSchemaVersion;
  final MedicationIntakePreviousEvent? previousEventForRecordedIntake;
  final bool restoreSucceeds;
  final saved = <Medication>[];
  final intakeWrites =
      <
        ({
          Medication medication,
          MedicationScheduleSlot slot,
          DateTime day,
          IntakeStatus status,
        })
      >[];
  final intakeRestores =
      <
        ({
          Medication medication,
          MedicationScheduleSlot slot,
          DateTime day,
          String expectedEventId,
          MedicationIntakePreviousEvent? previousEvent,
        })
      >[];

  @override
  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    saved.add(medication);
    final index = _medications.indexWhere((plan) => plan.id == medication.id);
    if (index == -1) {
      _medications.add(medication);
    } else {
      _medications[index] = medication;
    }
  }

  @override
  Future<List<Medication>> listMedications() async => List.of(_medications);

  @override
  Future<UserProfile?> getProfile() async => null;

  @override
  Future<List<Meal>> listMeals(DateTime start, DateTime end) async =>
      List.of(_meals);

  @override
  Future<
    ({
      List<SafetyRule> rules,
      bool isCurrent,
      String? professionalVersion,
      DateTime? expiresAt,
      int schemaVersion,
    })
  >
  loadSafetyRules() async => (
    rules: List.of(_safetyRules),
    isCurrent: true,
    professionalVersion: 'test',
    expiresAt: null,
    schemaVersion: safetyPackSchemaVersion,
  );

  @override
  Future<MedicationIntakeWriteResult> recordIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    final eventId = 'intake-${intakeWrites.length}';
    intakeWrites.add((
      medication: medication,
      slot: slot,
      day: day,
      status: status,
    ));
    return MedicationIntakeWriteResult(
      eventId: eventId,
      previousEvent: previousEventForRecordedIntake,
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
    intakeRestores.add((
      medication: medication,
      slot: slot,
      day: day,
      expectedEventId: expectedEventId,
      previousEvent: previousEvent,
    ));
    return restoreSucceeds;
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
