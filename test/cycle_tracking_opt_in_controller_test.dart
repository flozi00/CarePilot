import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/cycle_tracking.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cycle entries cannot be saved before explicit activation', () async {
    final repository = _CycleTrackingRepository();
    final controller = _controller(repository);

    await expectLater(
      controller.saveCycleEntry(
        date: DateTime(2026, 7, 26),
        flow: MenstrualFlow.light,
      ),
      throwsStateError,
    );

    expect(repository.savedEntries, isEmpty);
    expect(controller.refreshCalls, 0);
  });

  test('activation permits cycle entry saves', () async {
    final repository = _CycleTrackingRepository(enabled: true);
    final controller = _controller(repository);

    await controller.saveCycleEntry(
      date: DateTime(2026, 7, 26),
      flow: MenstrualFlow.light,
    );

    expect(repository.savedEntries, hasLength(1));
    expect(controller.refreshCalls, 1);
  });

  test('cycle preference is persisted and refreshes the UI', () async {
    final repository = _CycleTrackingRepository();
    final controller = _controller(repository);

    await controller.setCycleTrackingEnabled(true);

    expect(repository.enabled, isTrue);
    expect(controller.refreshCalls, 1);
  });
}

_CycleTrackingController _controller(_CycleTrackingRepository repository) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      carePilotControllerProvider.overrideWith(_CycleTrackingController.new),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier)
      as _CycleTrackingController;
}

class _CycleTrackingController extends CarePilotController {
  final _build = Completer<AppSnapshot>();
  var refreshCalls = 0;

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }
}

class _CycleTrackingRepository extends CarePilotRepository {
  _CycleTrackingRepository({this.enabled = false}) : super(CarePilotDatabase());

  bool enabled;
  final savedEntries = <CycleEntry>[];

  @override
  Future<String?> getSetting(String key) async =>
      key == cycleTrackingEnabledSettingKey ? enabled.toString() : null;

  @override
  Future<void> setSetting(String key, String value) async {
    if (key == cycleTrackingEnabledSettingKey) {
      enabled = value == 'true';
    }
  }

  @override
  Future<void> saveCycleEntry(CycleEntry entry) async {
    savedEntries.add(entry);
  }
}
