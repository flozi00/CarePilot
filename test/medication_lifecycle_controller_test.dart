import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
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
          _medication(id: 'edited', ingredient: 'Alpha'),
          _medication(id: 'active', ingredient: 'Beta'),
          _medication(
            id: 'ended',
            ingredient: 'Gamma',
            endDate: DateTime.now().subtract(const Duration(days: 2)),
          ),
          _medication(
            id: 'future',
            ingredient: 'Delta',
            startDate: DateTime.now().add(const Duration(days: 2)),
          ),
        ],
        safetyRules: [
          _rule('alpha-beta', 'alpha', 'beta'),
          _rule('gamma-beta', 'gamma', 'beta'),
          _rule('delta-beta', 'delta', 'beta'),
        ],
      );
      final controller = _controller(repository: repository);

      final preview = await controller.previewMedicationSafety(
        _medication(id: 'edited', ingredient: 'Omega'),
      );

      expect(preview, isEmpty);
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

    await controller.saveMedication(ended);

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

      await controller.saveMedication(future);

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
    List<SafetyRule> safetyRules = const [],
  }) : _medications = List.of(medications),
       _safetyRules = List.of(safetyRules),
       super(CarePilotDatabase());

  final List<Medication> _medications;
  final List<SafetyRule> _safetyRules;
  final saved = <Medication>[];
  final intakeWrites =
      <({Medication medication, DateTime day, IntakeStatus status})>[];

  @override
  Future<void> saveMedication(Medication medication) async {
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
  Future<List<Meal>> listMeals(DateTime start, DateTime end) async => const [];

  @override
  Future<
    ({
      List<SafetyRule> rules,
      bool isCurrent,
      String? professionalVersion,
      DateTime? expiresAt,
    })
  >
  loadSafetyRules() async => (
    rules: List.of(_safetyRules),
    isCurrent: true,
    professionalVersion: 'test',
    expiresAt: null,
  );

  @override
  Future<void> recordIntake({
    required Medication medication,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    intakeWrites.add((medication: medication, day: day, status: status));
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
