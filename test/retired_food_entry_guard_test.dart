import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:carepilot/core/domain/meal_planning_service.dart';
import 'package:carepilot/core/domain/meal_suggestion_engine.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_list_service.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'retired foods remain manageable but cannot re-enter planning or entry',
    () async {
      final database = _RetiredFoodDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final recipes = await repository.listRecipes();
      final pantry = await repository.listPantryItems();
      expect(recipes, hasLength(1));
      expect(pantry, hasLength(1));
      expect(
        const MealSuggestionEngine().rank(
          profile: _profile,
          nutrition: const NutritionSummary(),
          recipes: recipes,
          pantry: pantry,
          safetyAssessments: const [],
        ),
        isEmpty,
      );
      expect(
        const MealPlanningService()
            .build(
              profile: _profile,
              nutrition: const NutritionSummary(),
              recipes: recipes,
              pantry: pantry,
              safetyAssessments: const [],
              startDate: DateTime.utc(2026, 7, 18),
            )
            .isEmpty,
        isTrue,
      );
      expect(
        const ShoppingListService().build(
          plan: [PlannedRecipe(recipe: recipes.single)],
          pantry: const [],
        ),
        isEmpty,
      );

      await expectLater(
        repository.saveRecipe(_recipe),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.savePantryItem(_pantryItem),
        throwsA(isA<ArgumentError>()),
      );
      expect(database.transactionWrites, isEmpty);
    },
  );

  test('retired BLS foods cannot re-enter planning or shopping', () {
    const retiredBlsFood = Food(
      id: 'retired-bls-food',
      name: 'Retired BLS food',
      energyKcal: 10,
      proteinG: 1,
      carbsG: 1,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.generic,
      source: FoodCatalogSources.retiredBls4,
    );
    const recipe = Recipe(
      id: 'retired-bls-recipe',
      name: 'Retired BLS recipe',
      items: [MealItem(food: retiredBlsFood, grams: 50)],
      servings: 1,
      prepMinutes: 0,
    );
    final pantry = PantryItem(
      id: 'retired-bls-pantry',
      food: retiredBlsFood,
      grams: 50,
      updatedAt: DateTime.utc(2026, 7, 18, 10),
    );

    expect(
      const MealSuggestionEngine().rank(
        profile: _profile,
        nutrition: const NutritionSummary(),
        recipes: [recipe],
        pantry: [pantry],
        safetyAssessments: const [],
      ),
      isEmpty,
    );
    expect(
      const MealPlanningService()
          .build(
            profile: _profile,
            nutrition: const NutritionSummary(),
            recipes: [recipe],
            pantry: [pantry],
            safetyAssessments: const [],
            startDate: DateTime.utc(2026, 7, 18),
          )
          .isEmpty,
      isTrue,
    );
    expect(
      const ShoppingListService().build(
        plan: [PlannedRecipe(recipe: recipe)],
        pantry: [pantry],
      ),
      isEmpty,
    );
  });
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _RetiredFoodDatabase extends Fake implements Database {
  final transactionWrites = <String>[];

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => action(_RetiredFoodTransaction(this));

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
    if (table == 'recipes') {
      return const [
        {
          'id': 'legacy-recipe',
          'name': 'Legacy recipe',
          'servings': 1,
          'prep_minutes': 0,
          'notes': null,
        },
      ];
    }
    throw UnsupportedError('Unexpected query of $table');
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    if (sql.contains('FROM recipe_items ri')) {
      return [
        {..._retiredFood.toMap(), 'grams': 50.0},
      ];
    }
    if (sql.contains('FROM pantry_items p')) {
      return [
        {
          ..._retiredFood.toMap(),
          'pantry_id': 'legacy-pantry',
          'pantry_grams': 50.0,
          'expires_on': null,
          'pantry_updated_at': '2026-07-18T10:00:00.000Z',
        },
      ];
    }
    throw UnsupportedError('Unexpected raw query: $sql');
  }
}

class _RetiredFoodTransaction extends Fake implements Transaction {
  _RetiredFoodTransaction(this._database);

  final _RetiredFoodDatabase _database;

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
    if (table == 'foods' && where == 'id = ?') {
      return [_retiredFood.toMap()];
    }
    throw UnsupportedError('Unexpected query of $table');
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    _database.transactionWrites.add(table);
    return 1;
  }
}

const _retiredFood = Food(
  id: 'legacy-food',
  name: 'Legacy food',
  energyKcal: 10,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.generic,
  source: FoodCatalogSources.retiredStarter,
);

const _profile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'mixed',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

const _recipe = Recipe(
  id: 'recipe',
  name: 'Recipe',
  items: [MealItem(food: _retiredFood, grams: 50)],
  servings: 1,
  prepMinutes: 0,
);

final _pantryItem = PantryItem(
  id: 'pantry',
  food: _retiredFood,
  grams: 50,
  updatedAt: DateTime.utc(2026, 7, 18, 10),
);
