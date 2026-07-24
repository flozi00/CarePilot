import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/quick_nutrition_review.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'quick totals reject missing and stale acknowledgement before a write',
    () async {
      final repository = _QuickNutritionRepository();
      final controller = _controller(repository);
      final entry = QuickNutritionEntry(energyKcal: 240, proteinG: 15);
      final eatenAt = DateTime.now().subtract(const Duration(minutes: 2));

      await expectLater(
        controller.addQuickNutritionEntry(entry, eatenAt: eatenAt),
        throwsA(isA<QuickNutritionReviewRequired>()),
      );
      expect(repository.addCalls, 0);
      expect(controller.refreshCalls, 0);

      final acknowledgement = QuickNutritionAcknowledgement.forReview(
        await controller.reviewQuickNutritionEntry(
          entry,
          eatenAt: eatenAt,
          label: 'Before breakfast',
          slot: MealSlot.breakfast,
        ),
      );
      await expectLater(
        controller.addQuickNutritionEntry(
          entry,
          eatenAt: eatenAt,
          label: 'After breakfast',
          slot: MealSlot.breakfast,
          acknowledgement: acknowledgement,
        ),
        throwsA(isA<QuickNutritionReviewRequired>()),
      );
      expect(repository.addCalls, 0);
      expect(controller.refreshCalls, 0);
    },
  );

  test(
    'quick totals persist and refresh only after current acknowledgement',
    () async {
      final repository = _QuickNutritionRepository();
      final controller = _controller(repository);
      final entry = QuickNutritionEntry(carbsG: 48, fatG: 10);
      final eatenAt = DateTime.now().subtract(const Duration(minutes: 2));
      final acknowledgement = QuickNutritionAcknowledgement.forReview(
        await controller.reviewQuickNutritionEntry(
          entry,
          eatenAt: eatenAt,
          label: 'Known lunch total',
          slot: MealSlot.lunch,
        ),
      );

      await controller.addQuickNutritionEntry(
        entry,
        eatenAt: eatenAt,
        label: 'Known lunch total',
        slot: MealSlot.lunch,
        acknowledgement: acknowledgement,
      );

      expect(repository.addCalls, 1);
      expect(repository.addedEntry, same(entry));
      expect(repository.addedEatenAt, eatenAt);
      expect(repository.addedLabel, 'Known lunch total');
      expect(repository.addedSlot, MealSlot.lunch);
      expect(repository.addedAcknowledgement, same(acknowledgement));
      expect(controller.refreshCalls, 1);
    },
  );

  test('a missing profile cannot authorize a quick-total write', () async {
    final repository = _QuickNutritionRepository(profile: null);
    final controller = _controller(repository);
    final entry = QuickNutritionEntry(proteinG: 20);
    final eatenAt = DateTime.now().subtract(const Duration(minutes: 2));
    final review = await controller.reviewQuickNutritionEntry(
      entry,
      eatenAt: eatenAt,
    );

    expect(review.canSave, isFalse);
    await expectLater(
      controller.addQuickNutritionEntry(
        entry,
        eatenAt: eatenAt,
        acknowledgement: QuickNutritionAcknowledgement.forReview(review),
      ),
      throwsA(isA<QuickNutritionReviewRequired>()),
    );
    expect(repository.addCalls, 0);
  });
}

_QuickNutritionController _controller(_QuickNutritionRepository repository) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      carePilotControllerProvider.overrideWith(_QuickNutritionController.new),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier)
      as _QuickNutritionController;
}

const _profile = UserProfile(
  id: 'quick-profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

class _QuickNutritionController extends CarePilotController {
  final _build = Completer<AppSnapshot>();
  var refreshCalls = 0;

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }
}

class _QuickNutritionRepository extends CarePilotRepository {
  _QuickNutritionRepository({this.profile = _profile})
    : super(CarePilotDatabase());

  final UserProfile? profile;
  var addCalls = 0;
  QuickNutritionEntry? addedEntry;
  DateTime? addedEatenAt;
  String? addedLabel;
  MealSlot? addedSlot;
  QuickNutritionAcknowledgement? addedAcknowledgement;

  @override
  Future<UserProfile?> getProfile() async => profile;

  @override
  Future<void> addQuickNutritionEntry({
    required QuickNutritionEntry entry,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    required QuickNutritionAcknowledgement acknowledgement,
  }) async {
    addCalls++;
    addedEntry = entry;
    addedEatenAt = eatenAt;
    addedLabel = label;
    addedSlot = slot;
    addedAcknowledgement = acknowledgement;
  }
}
