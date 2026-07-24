import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('copy batch persists the current foods that were reviewed', () {
    final staleFood = _food(name: 'Old label', allergens: const ['en:gluten']);
    final currentFood = _food(name: 'Updated label');
    final writes = <MealWrite>[
      (
        items: [MealItem(food: staleFood, grams: 120)],
        eatenAt: DateTime.utc(2026, 7, 18, 8),
        label: 'Breakfast',
        slot: MealSlot.breakfast,
      ),
      (
        items: [MealItem(food: staleFood, grams: 40)],
        eatenAt: DateTime.utc(2026, 7, 18, 12),
        label: 'Lunch',
        slot: MealSlot.lunch,
      ),
    ];

    final rebuilt = rebuildCopiedMealWritesWithCurrentItems(writes, [
      MealItem(food: currentFood, grams: 120),
      MealItem(food: currentFood, grams: 40),
    ]);

    expect(rebuilt, hasLength(2));
    expect(rebuilt[0].items.single.food.name, 'Updated label');
    expect(rebuilt[1].items.single.food.name, 'Updated label');
    expect(rebuilt[0].items.single.grams, 120);
    expect(rebuilt[1].items.single.grams, 40);
    expect(writes[0].items.single.food.name, 'Old label');
  });

  test('copy batch refuses an item-count mismatch before persistence', () {
    final writes = <MealWrite>[
      (
        items: [MealItem(food: _food(), grams: 100)],
        eatenAt: DateTime.utc(2026, 7, 18),
        label: null,
        slot: null,
      ),
    ];

    expect(
      () => rebuildCopiedMealWritesWithCurrentItems(writes, const []),
      throwsStateError,
    );
  });

  test(
    'copy yesterday skips aggregate, empty, and future source rows',
    () async {
      final now = DateTime(2026, 7, 19, 12);
      final food = _food();
      final repository = _CopyYesterdayRepository(
        now: now,
        sourceMeals: [
          Meal(
            id: 'past-breakfast',
            eatenAt: DateTime(2026, 7, 18, 8),
            label: 'Breakfast',
            items: [MealItem(food: food, grams: 120)],
            slot: MealSlot.breakfast,
          ),
          Meal(
            id: 'known-total',
            eatenAt: DateTime(2026, 7, 18, 9),
            label: 'Known total',
            items: const [],
            slot: MealSlot.breakfast,
            quickNutrition: QuickNutritionEntry(energyKcal: 250),
          ),
          Meal(
            id: 'empty-legacy-row',
            eatenAt: DateTime(2026, 7, 18, 10),
            label: 'Malformed legacy row',
            items: const [],
            slot: MealSlot.breakfast,
          ),
          Meal(
            id: 'future-dinner',
            eatenAt: DateTime(2026, 7, 18, 18),
            label: 'Dinner',
            items: [MealItem(food: food, grams: 180)],
            slot: MealSlot.dinner,
          ),
        ],
        foods: [food],
      );
      final container = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          carePilotControllerProvider.overrideWith(
            () => _CopyYesterdayController(now),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(carePilotControllerProvider.notifier);
      final review = await controller.reviewYesterdayMealsForCopy();

      expect(review, isNotNull);
      final copied = await controller.copyYesterdayMeals(
        acknowledgement: MealEntryAcknowledgement.forReview(review!),
      );

      expect(copied, 1);
      expect(repository.savedMeals, hasLength(1));
      expect(repository.savedMeals.single.eatenAt, DateTime(2026, 7, 19, 8));
      expect(repository.savedMeals.single.label, 'Breakfast');
    },
  );
}

Food _food({String name = 'Food', List<String> allergens = const []}) => Food(
  id: 'food-1',
  name: name,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: 'test',
  allergenTags: allergens,
  allergenDataAvailable: true,
);

const _copyProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

class _CopyYesterdayController extends CarePilotController {
  _CopyYesterdayController(DateTime now) : super(mealCopyClock: () => now);

  final _build = Completer<AppSnapshot>();

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {}
}

class _CopyYesterdayRepository extends CarePilotRepository {
  _CopyYesterdayRepository({
    required this.now,
    required List<Meal> sourceMeals,
    required List<Food> foods,
  }) : _sourceMeals = List.of(sourceMeals),
       _foods = List.of(foods),
       super(CarePilotDatabase());

  final DateTime now;
  final List<Meal> _sourceMeals;
  final List<Food> _foods;
  final savedMeals = <MealWrite>[];

  @override
  Future<UserProfile?> getProfile() async => _copyProfile;

  @override
  Future<List<Food>> foodsByIds(Iterable<String> foodIds) async {
    final requestedIds = foodIds.toSet();
    return [
      for (final food in _foods)
        if (requestedIds.contains(food.id)) food,
    ];
  }

  @override
  Future<List<Meal>> listMeals(DateTime start, DateTime end) async {
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    if (start == yesterday && end == today) return List.of(_sourceMeals);
    if (start == today && end == tomorrow) return const [];
    throw StateError('Unexpected meal range: $start – $end');
  }

  @override
  Future<void> addMeals(
    List<MealWrite> meals, {
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    savedMeals.addAll(meals);
  }
}
