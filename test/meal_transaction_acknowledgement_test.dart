import 'dart:convert';

import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'batch acknowledgement rejects a changed food before any meal is written',
    () async {
      const profile = _glutenProfile;
      final reviewedFood = _verifiedFood('apple', name: 'Reviewed apple');
      final currentFood = _verifiedFood('apple', name: 'Current catalog apple');
      final database = _AcknowledgementDatabase(
        profile: profile,
        foods: {currentFood.id: currentFood.toMap()},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final acknowledgement = MealEntryAcknowledgement.forReview(
        _review(profile, reviewedFood),
      );
      expect(
        _review(profile, reviewedFood).requiresExplicitConfirmation,
        isTrue,
      );

      await expectLater(
        repository.addMeals([
          (
            items: [MealItem(food: reviewedFood, grams: 100)],
            eatenAt: DateTime.utc(2020, 1, 1, 12),
            label: 'Lunch',
            slot: MealSlot.lunch,
          ),
        ], acknowledgement: acknowledgement),
        throwsA(isA<MealEntryReviewRequired>()),
      );

      expect(database.meals, isEmpty);
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
      expect(database.auditEvents, isEmpty);
    },
  );

  test(
    'update acknowledgement rejects a changed profile before any edit',
    () async {
      final reviewedProfile = _profile;
      const currentProfile = UserProfile(
        id: 'profile',
        goal: 'wellbeing',
        diet: 'gluten-free',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      final food = _food('apple');
      final database = _AcknowledgementDatabase(
        profile: currentProfile,
        foods: {food.id: food.toMap()},
        meals: {
          'meal-1': {
            'id': 'meal-1',
            'label': 'Existing meal',
            'eaten_at': DateTime.utc(2020, 1, 1, 8).toIso8601String(),
            'created_at': DateTime.utc(2020, 1, 1, 8).toIso8601String(),
            'metadata_json': jsonEncode({'slot': 'breakfast'}),
          },
        },
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final acknowledgement = MealEntryAcknowledgement.forReview(
        _review(reviewedProfile, food),
      );

      await expectLater(
        repository.updateMeal(
          id: 'meal-1',
          items: [MealItem(food: food, grams: 100)],
          eatenAt: DateTime.utc(2020, 1, 1, 8),
          label: 'Changed meal',
          slot: MealSlot.breakfast,
          acknowledgement: acknowledgement,
        ),
        throwsA(isA<MealEntryReviewRequired>()),
      );

      expect(database.meals['meal-1']!['label'], 'Existing meal');
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
      expect(database.auditEvents, isEmpty);
    },
  );

  test(
    'missing acknowledged food returns to review before any write',
    () async {
      const profile = _profile;
      final food = _food('missing-apple');
      final database = _AcknowledgementDatabase(
        profile: profile,
        foods: const {},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.addMeal(
          items: [MealItem(food: food, grams: 100)],
          eatenAt: DateTime.utc(2020, 1, 1, 12),
          label: 'Lunch',
          slot: MealSlot.lunch,
          acknowledgement: MealEntryAcknowledgement.forReview(
            _review(profile, food),
          ),
        ),
        throwsA(isA<MealEntryReviewRequired>()),
      );

      expect(database.meals, isEmpty);
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
      expect(database.auditEvents, isEmpty);
    },
  );

  test(
    'corrupt acknowledged food returns to review before any write',
    () async {
      const profile = _profile;
      final food = _food('apple');
      final corruptFood = <String, Object?>{
        ...food.toMap(),
        'energy_kcal': double.nan,
      };
      final database = _AcknowledgementDatabase(
        profile: profile,
        foods: {food.id: corruptFood},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.addMeal(
          items: [MealItem(food: food, grams: 100)],
          eatenAt: DateTime.utc(2020, 1, 1, 12),
          label: 'Lunch',
          slot: MealSlot.lunch,
          acknowledgement: MealEntryAcknowledgement.forReview(
            _review(profile, food),
          ),
        ),
        throwsA(isA<MealEntryReviewRequired>()),
      );

      expect(database.meals, isEmpty);
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
      expect(database.auditEvents, isEmpty);
    },
  );

  test(
    'matching acknowledgement snapshots the transaction-resolved food',
    () async {
      const profile = _profile;
      final dialogFood = _food('apple', name: 'Dialog apple');
      final currentFood = _food('apple', name: 'Current catalog apple');
      final database = _AcknowledgementDatabase(
        profile: profile,
        foods: {currentFood.id: currentFood.toMap()},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.addMeal(
        items: [MealItem(food: dialogFood, grams: 125)],
        eatenAt: DateTime.utc(2020, 1, 1, 12),
        label: 'Lunch',
        slot: MealSlot.lunch,
        acknowledgement: MealEntryAcknowledgement.forReview(
          _review(profile, currentFood, grams: 125),
        ),
      );

      expect(database.meals, hasLength(1));
      expect(database.mealItems, hasLength(1));
      final snapshot =
          jsonDecode(
                database.mealItems.values.single['food_snapshot_json']!
                    as String,
              )
              as Map<String, dynamic>;
      expect(snapshot['id'], currentFood.id);
      expect(snapshot['name'], currentFood.name);
      expect(database.auditEvents, hasLength(1));
    },
  );

  test(
    'direct writes reject an unsupported eating profile without acknowledgement',
    () async {
      final food = _food('apple');
      const unsupportedProfile = UserProfile(
        id: 'profile',
        goal: 'wellbeing',
        diet: 'Vegan',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      final database = _AcknowledgementDatabase(
        profile: unsupportedProfile,
        foods: {food.id: food.toMap()},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.addMeal(
          items: [MealItem(food: food, grams: 100)],
          eatenAt: DateTime.utc(2020, 1, 1, 12),
          label: 'Lunch',
          slot: MealSlot.lunch,
        ),
        throwsStateError,
      );

      expect(database.meals, isEmpty);
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
    },
  );

  test(
    'direct writes still reject an unavailable food without acknowledgement',
    () async {
      final missingFood = _food('missing-apple');
      final database = _AcknowledgementDatabase(
        profile: _profile,
        foods: const {},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.addMeal(
          items: [MealItem(food: missingFood, grams: 100)],
          eatenAt: DateTime.utc(2020, 1, 1, 12),
          label: 'Lunch',
          slot: MealSlot.lunch,
        ),
        throwsArgumentError,
      );

      expect(database.meals, isEmpty);
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
    },
  );

  test(
    'direct writes reject a malformed current profile without acknowledgement',
    () async {
      final food = _food('apple');
      final database = _AcknowledgementDatabase(
        profile: _profile,
        profileRow: {..._profile.toMap(), 'diet': false},
        foods: {food.id: food.toMap()},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.addMeal(
          items: [MealItem(food: food, grams: 100)],
          eatenAt: DateTime.utc(2020, 1, 1, 12),
          label: 'Lunch',
          slot: MealSlot.lunch,
        ),
        throwsStateError,
      );

      expect(database.meals, isEmpty);
      expect(database.mealItems, isEmpty);
      expect(database.foodPreferences, isEmpty);
    },
  );

  test(
    'direct meal writes reject future timestamps before a transaction',
    () async {
      final food = _food('apple');
      final database = _AcknowledgementDatabase(
        profile: _profile,
        foods: {food.id: food.toMap()},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final future = DateTime.now().add(const Duration(minutes: 5));
      final write = (
        items: [MealItem(food: food, grams: 100)],
        eatenAt: future,
        label: 'Future meal',
        slot: MealSlot.lunch,
      );

      await expectLater(
        repository.addMeal(
          items: write.items,
          eatenAt: write.eatenAt,
          label: write.label,
          slot: write.slot,
        ),
        throwsArgumentError,
      );
      await expectLater(repository.addMeals([write]), throwsArgumentError);
      await expectLater(
        repository.updateMeal(
          id: 'meal-1',
          items: write.items,
          eatenAt: write.eatenAt,
          label: write.label,
          slot: write.slot,
        ),
        throwsArgumentError,
      );

      expect(database.transactionCount, 0);
    },
  );

  test(
    'direct meal writes reject unconfirmed photo amounts before a transaction',
    () async {
      final food = _food('apple');
      final database = _AcknowledgementDatabase(
        profile: _profile,
        foods: {food.id: food.toMap()},
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final write = (
        items: [
          MealItem(food: food, grams: 100, hasUnconfirmedPhotoAmount: true),
        ],
        eatenAt: DateTime.utc(2020, 1, 1, 12),
        label: 'Photo meal',
        slot: MealSlot.lunch,
      );

      await expectLater(
        repository.addMeal(
          items: write.items,
          eatenAt: write.eatenAt,
          label: write.label,
          slot: write.slot,
        ),
        throwsArgumentError,
      );
      await expectLater(repository.addMeals([write]), throwsArgumentError);
      await expectLater(
        repository.updateMeal(
          id: 'meal-1',
          items: write.items,
          eatenAt: write.eatenAt,
          label: write.label,
          slot: write.slot,
        ),
        throwsArgumentError,
      );

      expect(database.transactionCount, 0);
    },
  );
}

const _profile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

const _glutenProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'glutenfrei zoeliakie',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

Food _food(String id, {String? name}) => Food(
  id: id,
  name: name ?? id,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.generic,
  source: 'fixture',
);

Food _verifiedFood(String id, {String? name}) => Food(
  id: id,
  name: name ?? id,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
  barcode: '4001234567891',
  allergenDataAvailable: true,
  allergenDataVersion: FoodAllergenMetadata.currentVersion,
  allergenDataExplicitlyReviewed: true,
  allergenDataSourceArraysComplete: true,
  reviewedProductGtin: '4001234567891',
);

MealEntrySafetyReview _review(
  UserProfile profile,
  Food food, {
  double grams = 100,
}) => const MealEntrySafetyReviewService().assess(
  items: [MealItem(food: food, grams: grams)],
  profile: profile,
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _AcknowledgementDatabase extends Fake implements Database {
  _AcknowledgementDatabase({
    required this.profile,
    Map<String, Object?>? profileRow,
    required Map<String, Map<String, Object?>> foods,
    Map<String, Map<String, Object?>> meals = const {},
  }) : profileRow = profileRow ?? profile?.toMap(),
       foods = _copyRows(foods),
       meals = _copyRows(meals);

  final UserProfile? profile;
  final Map<String, Object?>? profileRow;
  final Map<String, Map<String, Object?>> foods;
  final Map<String, Map<String, Object?>> meals;
  final mealItems = <String, Map<String, Object?>>{};
  final foodPreferences = <String, Map<String, Object?>>{};
  final auditEvents = <Map<String, Object?>>[];
  var transactionCount = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    transactionCount++;
    final before = copyWrites();
    try {
      return await action(_AcknowledgementTransaction(this));
    } on Object {
      _restoreWrites(before);
      rethrow;
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'audit_events') {
      throw UnsupportedError('Unexpected database insert into $table');
    }
    auditEvents.add(Map<String, Object?>.of(values));
    return 1;
  }

  Map<String, Map<String, Map<String, Object?>>> copyWrites() => {
    'meals': _copyRows(meals),
    'mealItems': _copyRows(mealItems),
    'foodPreferences': _copyRows(foodPreferences),
  };

  void _restoreWrites(Map<String, Map<String, Map<String, Object?>>> source) {
    _restoreRows(meals, source['meals']!);
    _restoreRows(mealItems, source['mealItems']!);
    _restoreRows(foodPreferences, source['foodPreferences']!);
  }
}

class _AcknowledgementTransaction extends Fake implements Transaction {
  _AcknowledgementTransaction(this._database);

  final _AcknowledgementDatabase _database;

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final id = whereArgs?.single;
    switch (table) {
      case 'profiles':
        return _database.profileRow == null
            ? const []
            : [Map<String, Object?>.of(_database.profileRow!)];
      case 'foods':
        final row = id is String ? _database.foods[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'meals':
        final row = id is String ? _database.meals[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'quick_nutrition_entries':
        return const [];
      case 'settings':
        return const [];
      case 'food_preferences':
        final row = id is String ? _database.foodPreferences[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      default:
        throw UnsupportedError('Unexpected transaction query of $table');
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final row = Map<String, Object?>.of(values);
    final id = switch (table) {
      'meals' || 'meal_items' => row['id'],
      'food_preferences' => row['food_id'],
      _ => null,
    };
    if (id is! String || id.isEmpty) {
      throw UnsupportedError('Unexpected transaction insert into $table');
    }
    switch (table) {
      case 'meals':
        _database.meals[id] = row;
        return 1;
      case 'meal_items':
        _database.mealItems[id] = row;
        return 1;
      case 'food_preferences':
        _database.foodPreferences[id] = row;
        return 1;
      default:
        throw UnsupportedError('Unexpected transaction insert into $table');
    }
  }
}

Map<String, Map<String, Object?>> _copyRows(
  Map<String, Map<String, Object?>> source,
) => {
  for (final entry in source.entries)
    entry.key: Map<String, Object?>.of(entry.value),
};

void _restoreRows(
  Map<String, Map<String, Object?>> destination,
  Map<String, Map<String, Object?>> source,
) {
  destination
    ..clear()
    ..addAll(_copyRows(source));
}
