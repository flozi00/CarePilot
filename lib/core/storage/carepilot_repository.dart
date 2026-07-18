import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../domain/models.dart';
import '../domain/shopping_scan.dart';
import '../security/backup_data_source.dart';
import '../time/local_calendar.dart';
import 'carepilot_database.dart';

typedef MealWrite = ({
  List<MealItem> items,
  DateTime eatenAt,
  String? label,
  MealSlot? slot,
});

class CarePilotRepository implements BackupDataSource {
  CarePilotRepository(this._database, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final CarePilotDatabase _database;
  final Uuid _uuid;

  Database get _db => _database.db;

  Future<void> initialize() async {
    await _database.open();
    await _seedFoodCatalog();
    await setSetting(
      'open_food_facts_enabled',
      await getSetting('open_food_facts_enabled') ?? 'false',
    );
  }

  Future<UserProfile?> getProfile() async {
    final rows = await _db.query('profiles', limit: 1);
    return rows.isEmpty ? null : UserProfile.fromMap(rows.first);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _db.transaction((transaction) async {
      await transaction.insert(
        'profiles',
        profile.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await transaction.delete('recommendations');
    });
    await audit('profile', 'saved');
  }

  Future<String?> getSetting(String key) async {
    final rows = await _db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  Future<void> setSetting(String key, String value) async {
    await _db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSetting(String key) async {
    await _db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }

  Future<List<Food>> listFoods({String? query}) async {
    final rows = await _db.query(
      'foods',
      where: query == null || query.trim().isEmpty ? null : 'name LIKE ?',
      whereArgs: query == null || query.trim().isEmpty
          ? null
          : ['%${query.trim()}%'],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Food.fromMap).toList();
  }

  Future<Food?> findFoodByBarcode(String barcode) async {
    final rows = await _db.query(
      'foods',
      where: 'barcode = ?',
      whereArgs: [barcode],
      limit: 1,
    );
    return rows.isEmpty ? null : Food.fromMap(rows.first);
  }

  Future<void> saveFood(Food food) => _db.insert(
    'foods',
    food.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<Set<String>> favoriteFoodIds() async {
    final raw = await getSetting('favorite_food_ids');
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const {};
      return decoded
          .whereType<String>()
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty && value.length <= 160)
          .take(200)
          .toSet();
    } on FormatException {
      return const {};
    }
  }

  Future<void> toggleFavoriteFood(String foodId) async {
    if (foodId.trim().isEmpty || foodId.length > 160) {
      throw ArgumentError.value(foodId, 'foodId', 'invalid food id');
    }
    final found = await _db.query(
      'foods',
      columns: const ['id'],
      where: 'id = ?',
      whereArgs: [foodId],
      limit: 1,
    );
    if (found.isEmpty) {
      throw ArgumentError.value(foodId, 'foodId', 'food does not exist');
    }
    final favorites = await favoriteFoodIds();
    if (!favorites.add(foodId)) favorites.remove(foodId);
    await setSetting(
      'favorite_food_ids',
      jsonEncode(favorites.toList()..sort()),
    );
    await audit('nutrition', 'food_favorite_toggled');
  }

  Future<List<Food>> listRecentFoods({int limit = 12}) async {
    if (limit < 1 || limit > 50) {
      throw ArgumentError.value(limit, 'limit', 'must be between 1 and 50');
    }
    final rows = await _db.rawQuery(
      '''
      SELECT f.*, MAX(m.eaten_at) AS last_eaten_at
      FROM meals m
      JOIN meal_items mi ON mi.meal_id = m.id
      JOIN foods f ON f.id = mi.food_id
      GROUP BY f.id
      ORDER BY last_eaten_at DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(Food.fromMap).toList(growable: false);
  }

  Future<void> addMeal({
    required List<MealItem> items,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
  }) async {
    await _insertMeals([
      (items: items, eatenAt: eatenAt, label: label, slot: slot),
    ]);
    await audit('nutrition', 'meal_added', {'item_count': items.length});
  }

  /// Writes a user-confirmed batch in one transaction. This is used for the
  /// copy-yesterday action so a rejected or failed later meal cannot leave an
  /// earlier meal behind.
  Future<void> addMeals(List<MealWrite> meals) async {
    await _insertMeals(meals);
    await audit('nutrition', 'meals_added', {
      'meal_count': meals.length,
      'item_count': meals.fold<int>(
        0,
        (count, meal) => count + meal.items.length,
      ),
    });
  }

  Future<void> _insertMeals(List<MealWrite> meals) async {
    _validateMealWrites(meals);
    await _db.transaction((transaction) async {
      for (final meal in meals) {
        final mealId = _uuid.v7();
        await transaction.insert('meals', {
          'id': mealId,
          'label': meal.label,
          'eaten_at': meal.eatenAt.toUtc().toIso8601String(),
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'metadata_json': jsonEncode({'slot': meal.slot?.name}),
        });
        for (final item in meal.items) {
          await transaction.insert('meal_items', {
            'id': _uuid.v7(),
            'meal_id': mealId,
            'food_id': item.food.id,
            'grams': item.grams,
          });
        }
      }
    });
  }

  void _validateMealWrites(List<MealWrite> meals) {
    if (meals.isEmpty) {
      throw ArgumentError.value(meals, 'meals', 'cannot be empty');
    }
    for (final meal in meals) {
      if (meal.items.isEmpty) {
        throw ArgumentError.value(meal.items, 'items', 'cannot be empty');
      }
      for (final item in meal.items) {
        if (item.food.id.trim().isEmpty ||
            !item.grams.isFinite ||
            item.grams <= 0 ||
            item.grams > 5000) {
          throw ArgumentError.value(item, 'items', 'invalid meal item');
        }
      }
    }
  }

  Future<List<Meal>> listMeals(DateTime start, DateTime end) async {
    final meals = await _db.query(
      'meals',
      where: 'eaten_at >= ? AND eaten_at < ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
      ],
      orderBy: 'eaten_at DESC',
    );
    final result = <Meal>[];
    for (final row in meals) {
      final items = await _db.rawQuery(
        '''
        SELECT f.*, mi.grams
        FROM meal_items mi
        JOIN foods f ON f.id = mi.food_id
        WHERE mi.meal_id = ?
        ''',
        [row['id']],
      );
      result.add(
        Meal(
          id: row['id']! as String,
          label: row['label'] as String?,
          eatenAt: DateTime.parse(row['eaten_at']! as String).toLocal(),
          slot: _mealSlotFromMetadata(row['metadata_json'] as String?),
          items: items
              .map(
                (item) => MealItem(
                  food: Food.fromMap(item),
                  grams: (item['grams'] as num).toDouble(),
                ),
              )
              .toList(),
        ),
      );
    }
    return result;
  }

  Future<void> deleteMeal(String id) async {
    await _db.transaction((transaction) async {
      await transaction.delete('meals', where: 'id = ?', whereArgs: [id]);
      await transaction.delete('recommendations');
    });
    await audit('nutrition', 'meal_deleted');
  }

  Future<void> addWater({required int amountMl, DateTime? recordedAt}) async {
    if (amountMl < 1 || amountMl > 5000) {
      throw ArgumentError.value(
        amountMl,
        'amountMl',
        'must be between 1 and 5000',
      );
    }
    final time = recordedAt ?? DateTime.now();
    await _db.insert('water_entries', {
      'id': _uuid.v7(),
      'recorded_at': time.toUtc().toIso8601String(),
      'amount_ml': amountMl,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    await audit('nutrition', 'water_added', {'amount_ml': amountMl});
  }

  Future<int> waterIntakeMl(DateTime start, DateTime end) async {
    final rows = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount_ml), 0) AS amount
      FROM water_entries
      WHERE recorded_at >= ? AND recorded_at < ?
      ''',
      [start.toUtc().toIso8601String(), end.toUtc().toIso8601String()],
    );
    return (rows.single['amount'] as num).toInt();
  }

  /// Dates with any local meal, water, or intake documentation. This is used
  /// only for an opt-in descriptive overview, never for reminders or scoring.
  Future<List<DateTime>> listDocumentedAt(DateTime start, DateTime end) async {
    if (!end.isAfter(start) || end.difference(start).inDays > 366) {
      throw ArgumentError('Invalid documentation range');
    }
    final startUtc = start.toUtc().toIso8601String();
    final endUtc = end.toUtc().toIso8601String();
    final rows = await _db.rawQuery(
      '''
      SELECT eaten_at AS recorded_at FROM meals
      WHERE eaten_at >= ? AND eaten_at < ?
      UNION ALL
      SELECT recorded_at FROM water_entries
      WHERE recorded_at >= ? AND recorded_at < ?
      UNION ALL
      SELECT recorded_at FROM intake_events
      WHERE recorded_at >= ? AND recorded_at < ?
      ''',
      [startUtc, endUtc, startUtc, endUtc, startUtc, endUtc],
    );
    return rows
        .map((row) => DateTime.parse(row['recorded_at']! as String).toLocal())
        .toList(growable: false);
  }

  Future<NutritionSummary> nutritionSummary(
    DateTime start,
    DateTime end,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(f.energy_kcal * mi.grams / 100.0), 0) AS energy,
        COALESCE(SUM(f.protein_g * mi.grams / 100.0), 0) AS protein,
        COALESCE(SUM(f.carbs_g * mi.grams / 100.0), 0) AS carbs,
        COALESCE(SUM(f.fat_g * mi.grams / 100.0), 0) AS fat,
        COALESCE(SUM(f.fiber_g * mi.grams / 100.0), 0) AS fiber,
        COUNT(DISTINCT m.id) AS meals,
        SUM(CASE WHEN f.confidence = 'estimated' THEN 1 ELSE 0 END) AS estimated
      FROM meals m
      JOIN meal_items mi ON mi.meal_id = m.id
      JOIN foods f ON f.id = mi.food_id
      WHERE m.eaten_at >= ? AND m.eaten_at < ?
      ''',
      [start.toUtc().toIso8601String(), end.toUtc().toIso8601String()],
    );
    final row = rows.first;
    final micronutrientRows = await _db.rawQuery(
      '''
      SELECT f.micronutrients_json, mi.grams
      FROM meals m
      JOIN meal_items mi ON mi.meal_id = m.id
      JOIN foods f ON f.id = mi.food_id
      WHERE m.eaten_at >= ? AND m.eaten_at < ?
      ''',
      [start.toUtc().toIso8601String(), end.toUtc().toIso8601String()],
    );
    final micronutrients = <NutrientType, double>{};
    for (final value in micronutrientRows) {
      final food = Food.fromMap({
        'id': 'summary',
        'name': 'summary',
        'energy_kcal': 0.0,
        'protein_g': 0.0,
        'carbs_g': 0.0,
        'fat_g': 0.0,
        'fiber_g': 0.0,
        'confidence': DataConfidence.generic.name,
        'source': 'summary',
        'micronutrients_json': value['micronutrients_json'],
      });
      final factor = (value['grams'] as num).toDouble() / 100;
      for (final entry in food.micronutrients.entries) {
        micronutrients.update(
          entry.key,
          (amount) => amount + entry.value * factor,
          ifAbsent: () => entry.value * factor,
        );
      }
    }
    return NutritionSummary(
      energyKcal: (row['energy'] as num).toDouble(),
      proteinG: (row['protein'] as num).toDouble(),
      carbsG: (row['carbs'] as num).toDouble(),
      fatG: (row['fat'] as num).toDouble(),
      fiberG: (row['fiber'] as num).toDouble(),
      mealCount: (row['meals'] as num).toInt(),
      estimatedItems: (row['estimated'] as num?)?.toInt() ?? 0,
      micronutrients: micronutrients,
    );
  }

  Future<List<Recipe>> listRecipes() async {
    final rows = await _db.query('recipes', orderBy: 'name COLLATE NOCASE');
    final result = <Recipe>[];
    for (final row in rows) {
      final itemRows = await _db.rawQuery(
        '''
        SELECT f.*, ri.grams
        FROM recipe_items ri
        JOIN foods f ON f.id = ri.food_id
        WHERE ri.recipe_id = ?
        ORDER BY ri.rowid
        ''',
        [row['id']],
      );
      result.add(
        Recipe(
          id: row['id']! as String,
          name: row['name']! as String,
          items: itemRows
              .map(
                (item) => MealItem(
                  food: Food.fromMap(item),
                  grams: (item['grams'] as num).toDouble(),
                ),
              )
              .toList(growable: false),
          servings: row['servings']! as int,
          prepMinutes: row['prep_minutes']! as int,
          notes: row['notes'] as String?,
        ),
      );
    }
    return result;
  }

  Future<void> saveRecipe(Recipe recipe) async {
    if (recipe.items.isEmpty) throw ArgumentError('recipe cannot be empty');
    await _db.transaction((transaction) async {
      await transaction.insert('recipes', {
        'id': recipe.id,
        'name': recipe.name,
        'servings': recipe.servings,
        'prep_minutes': recipe.prepMinutes,
        'notes': recipe.notes,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await transaction.delete(
        'recipe_items',
        where: 'recipe_id = ?',
        whereArgs: [recipe.id],
      );
      for (final item in recipe.items) {
        await transaction.insert('recipe_items', {
          'id': _uuid.v7(),
          'recipe_id': recipe.id,
          'food_id': item.food.id,
          'grams': item.grams,
        });
      }
    });
    await audit('nutrition', 'recipe_saved', {
      'item_count': recipe.items.length,
    });
  }

  Future<void> deleteRecipe(String id) async {
    await _db.delete('recipes', where: 'id = ?', whereArgs: [id]);
    await audit('nutrition', 'recipe_deleted');
  }

  Future<List<PantryItem>> listPantryItems() async {
    final rows = await _db.rawQuery('''
      SELECT f.*, p.id AS pantry_id, p.grams AS pantry_grams,
             p.expires_on, p.updated_at AS pantry_updated_at
      FROM pantry_items p
      JOIN foods f ON f.id = p.food_id
      ORDER BY p.expires_on IS NULL, p.expires_on, f.name COLLATE NOCASE
    ''');
    return rows
        .map(
          (row) => PantryItem(
            id: row['pantry_id']! as String,
            food: Food.fromMap(row),
            grams: (row['pantry_grams'] as num).toDouble(),
            expiresOn: row['expires_on'] == null
                ? null
                : DateTime.parse(row['expires_on']! as String).toLocal(),
            updatedAt: DateTime.parse(
              row['pantry_updated_at']! as String,
            ).toLocal(),
          ),
        )
        .toList(growable: false);
  }

  Future<void> savePantryItem(PantryItem item) async {
    await _db.insert('pantry_items', {
      'id': item.id,
      'food_id': item.food.id,
      'grams': item.grams,
      'expires_on': item.expiresOn?.toUtc().toIso8601String(),
      'updated_at': item.updatedAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await audit('nutrition', 'pantry_saved');
  }

  Future<void> deletePantryItem(String id) async {
    await _db.delete('pantry_items', where: 'id = ?', whereArgs: [id]);
    await audit('nutrition', 'pantry_deleted');
  }

  Future<List<ManualWorkout>> listManualWorkouts(
    DateTime start,
    DateTime end,
  ) async {
    final rows = await _db.query(
      'manual_workouts',
      where: 'started_at >= ? AND started_at < ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
      ],
      orderBy: 'started_at DESC',
    );
    return rows.map(_manualWorkoutFromMap).toList(growable: false);
  }

  Future<void> saveManualWorkout(ManualWorkout workout) async {
    await _db.insert('manual_workouts', {
      'id': workout.id,
      'type': workout.type.name,
      'started_at': workout.startedAt.toUtc().toIso8601String(),
      'duration_minutes': workout.durationMinutes,
      'perceived_exertion': workout.perceivedExertion,
      'sets_json': jsonEncode(workout.sets.map((set) => set.toJson()).toList()),
      'notes': workout.notes,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await audit('activity', 'manual_workout_saved', {
      'type': workout.type.name,
      'duration_minutes': workout.durationMinutes,
    });
  }

  Future<void> deleteManualWorkout(String id) async {
    await _db.delete('manual_workouts', where: 'id = ?', whereArgs: [id]);
    await audit('activity', 'manual_workout_deleted');
  }

  Future<List<MedicationObservation>> listMedicationObservations({
    DateTime? start,
    DateTime? end,
  }) async {
    _validateOptionalRange(start, end);
    final rows = await _db.query(
      'medication_observations',
      where: start == null ? null : 'recorded_at >= ? AND recorded_at < ?',
      whereArgs: start == null
          ? null
          : [start.toUtc().toIso8601String(), end!.toUtc().toIso8601String()],
      orderBy: 'recorded_at DESC',
      limit: start == null ? 100 : 1000,
    );
    return rows
        .map(
          (row) => MedicationObservation(
            id: row['id']! as String,
            medicationId: row['medication_id']! as String,
            recordedAt: DateTime.parse(row['recorded_at']! as String).toLocal(),
            text: row['text']! as String,
            severity: row['severity']! as int,
          ),
        )
        .toList(growable: false);
  }

  Future<void> saveMedicationObservation(MedicationObservation value) async {
    await _db.insert('medication_observations', {
      'id': value.id,
      'medication_id': value.medicationId,
      'recorded_at': value.recordedAt.toUtc().toIso8601String(),
      'text': value.text,
      'severity': value.severity,
    });
    await audit('medication', 'observation_saved', {
      'severity': value.severity,
    });
  }

  Future<List<LabResult>> listLabResults({
    DateTime? start,
    DateTime? end,
  }) async {
    _validateOptionalRange(start, end);
    final rows = await _db.query(
      'lab_results',
      where: start == null ? null : 'collected_at >= ? AND collected_at < ?',
      whereArgs: start == null
          ? null
          : [start.toUtc().toIso8601String(), end!.toUtc().toIso8601String()],
      orderBy: 'collected_at DESC',
      limit: 1000,
    );
    return rows
        .map(
          (row) => LabResult(
            id: row['id']! as String,
            testName: row['test_name']! as String,
            value: (row['value'] as num).toDouble(),
            unit: row['unit']! as String,
            collectedAt: DateTime.parse(
              row['collected_at']! as String,
            ).toLocal(),
            source: row['source']! as String,
            referenceMinimum: (row['reference_minimum'] as num?)?.toDouble(),
            referenceMaximum: (row['reference_maximum'] as num?)?.toDouble(),
          ),
        )
        .toList(growable: false);
  }

  Future<void> saveLabResult(LabResult result) async {
    if (result.referenceMinimum != null &&
        result.referenceMaximum != null &&
        result.referenceMinimum! > result.referenceMaximum!) {
      throw ArgumentError('invalid reference interval');
    }
    await _db.insert('lab_results', {
      'id': result.id,
      'test_name': result.testName,
      'value': result.value,
      'unit': result.unit,
      'collected_at': result.collectedAt.toUtc().toIso8601String(),
      'source': result.source,
      'reference_minimum': result.referenceMinimum,
      'reference_maximum': result.referenceMaximum,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await audit('health', 'lab_result_saved', {
      'has_reference_interval':
          result.referenceMinimum != null || result.referenceMaximum != null,
    });
  }

  Future<void> deleteLabResult(String id) async {
    await _db.delete('lab_results', where: 'id = ?', whereArgs: [id]);
    await audit('health', 'lab_result_deleted');
  }

  Future<
    ({
      List<SafetyRule> rules,
      bool isCurrent,
      String? professionalVersion,
      DateTime? expiresAt,
    })
  >
  loadSafetyRules() async {
    final pack = await _db.query('safety_pack', where: 'id = 1', limit: 1);
    if (pack.isEmpty) {
      return (
        rules: const <SafetyRule>[],
        isCurrent: false,
        professionalVersion: null,
        expiresAt: null,
      );
    }
    final expiresAt = DateTime.parse(pack.first['expires_at']! as String);
    final current = expiresAt.isAfter(DateTime.now().toUtc());
    final rows = await _db.query('safety_rules');
    return (
      rules: rows
          .map(
            (row) => SafetyRule(
              id: row['id']! as String,
              ingredientA: row['ingredient_a']! as String,
              ingredientB: row['ingredient_b']! as String,
              severity: SafetySeverity.values.byName(
                row['severity']! as String,
              ),
              problem: row['problem']! as String,
              action: row['action']! as String,
              evidenceQuality: row['evidence_quality']! as String,
              source: row['source']! as String,
              reviewedAt: DateTime.parse(row['reviewed_at']! as String),
              minimumSpacingHours: (row['minimum_spacing_hours'] as num?)
                  ?.toDouble(),
              minimumMatchCount: (row['minimum_match_count'] as num?)?.toInt(),
            ),
          )
          .toList(growable: false),
      isCurrent: current,
      professionalVersion: pack.first['professional_version']! as String,
      expiresAt: expiresAt,
    );
  }

  Future<void> installSafetyRules(
    Map<String, Object?> manifest,
    List<SafetyRule> rules,
  ) async {
    await _db.transaction((transaction) async {
      final existing = await transaction.query(
        'safety_pack',
        columns: ['evidence_date'],
        where: 'id = 1',
        limit: 1,
      );
      final incomingEvidence = DateTime.parse(
        manifest['evidenceDate']! as String,
      ).toUtc();
      if (existing.isNotEmpty &&
          incomingEvidence.isBefore(
            DateTime.parse(existing.first['evidence_date']! as String).toUtc(),
          )) {
        throw StateError('Älteres Sicherheitsregelpaket abgelehnt');
      }
      await transaction.delete('safety_rules');
      await transaction.delete('safety_pack');
      await transaction.insert('safety_pack', {
        'id': 1,
        'professional_version': manifest['professionalVersion'],
        'evidence_date': manifest['evidenceDate'],
        'expires_at': manifest['expiresAt'],
        'license': manifest['license'],
        'installed_at': DateTime.now().toUtc().toIso8601String(),
      });
      for (final rule in rules) {
        await transaction.insert('safety_rules', {
          'id': rule.id,
          'ingredient_a': rule.ingredientA,
          'ingredient_b': rule.ingredientB,
          'severity': rule.severity.name,
          'problem': rule.problem,
          'action': rule.action,
          'evidence_quality': rule.evidenceQuality,
          'source': rule.source,
          'reviewed_at': rule.reviewedAt.toUtc().toIso8601String(),
          'minimum_spacing_hours': rule.minimumSpacingHours,
          'minimum_match_count': rule.minimumMatchCount,
        });
      }
      await transaction.delete('recommendations');
    });
    await audit('safety', 'signed_rule_pack_installed', {
      'professional_version': manifest['professionalVersion'],
      'rule_count': rules.length,
    });
  }

  Future<List<Medication>> listMedications() async {
    final rows = await _db.query('medications', orderBy: 'name COLLATE NOCASE');
    return rows.map(Medication.fromMap).toList();
  }

  Future<void> saveMedication(Medication medication) async {
    await _db.insert(
      'medications',
      medication.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await audit('medication', 'schedule_saved');
  }

  Future<void> deleteMedication(String id) async {
    await _db.transaction((transaction) async {
      await transaction.delete('medications', where: 'id = ?', whereArgs: [id]);
      await transaction.delete('recommendations');
    });
    await audit('medication', 'schedule_deleted');
  }

  Future<void> recordIntake({
    required Medication medication,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    final scheduled = DateTime(
      day.year,
      day.month,
      day.day,
      medication.scheduleHour,
      medication.scheduleMinute,
    );
    await _db.insert('intake_events', {
      'id': _uuid.v7(),
      'medication_id': medication.id,
      'scheduled_at': scheduled.toUtc().toIso8601String(),
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
      'status': status.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await audit('medication', 'intake_recorded', {'status': status.name});
  }

  Future<Map<String, IntakeStatus>> intakeStatusForDay(DateTime day) async {
    final start = localDayStart(day);
    final end = localDayOffset(start, 1);
    final rows = await _db.query(
      'intake_events',
      where: 'scheduled_at >= ? AND scheduled_at < ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
      ],
    );
    return {
      for (final row in rows)
        row['medication_id']! as String: IntakeStatus.values.byName(
          row['status']! as String,
        ),
    };
  }

  Future<List<HealthSample>> listHealthSamples(
    DateTime start,
    DateTime end, {
    bool canonicalOnly = true,
  }) async {
    final rows = await _db.query(
      'health_samples',
      where:
          'start_at < ? AND end_at >= ?${canonicalOnly ? ' AND (canonical_id IS NULL OR canonical_id = id)' : ''}',
      whereArgs: [
        end.toUtc().toIso8601String(),
        start.toUtc().toIso8601String(),
      ],
      orderBy: 'start_at DESC',
    );
    return rows.map(_healthSampleFromMap).toList();
  }

  Future<List<HealthSample>> listAllHealthSamples() async {
    final rows = await _db.query('health_samples', orderBy: 'start_at DESC');
    return rows.map(_healthSampleFromMap).toList(growable: false);
  }

  Future<WeeklyReport> weeklyReport(DateTime end) async {
    final reportEnd = localDayStart(end);
    final start = localDayOffset(reportEnd, -6);
    var energy = 0.0;
    var protein = 0.0;
    var fiber = 0.0;
    var mealDays = 0;
    var estimatedItems = 0;
    var micronutrientDataDays = 0;
    final micronutrients = <NutrientType, double>{};
    for (var offset = 0; offset < 7; offset++) {
      final day = localDayOffset(start, offset);
      final summary = await nutritionSummary(day, localDayOffset(day, 1));
      energy += summary.energyKcal;
      protein += summary.proteinG;
      fiber += summary.fiberG;
      estimatedItems += summary.estimatedItems;
      if (summary.micronutrients.isNotEmpty) micronutrientDataDays++;
      for (final entry in summary.micronutrients.entries) {
        micronutrients.update(
          entry.key,
          (amount) => amount + entry.value,
          ifAbsent: () => entry.value,
        );
      }
      if (summary.mealCount > 0) mealDays++;
    }
    final medications = await listMedications();
    final takenRows = await _db.rawQuery(
      '''
      SELECT COUNT(*) AS count FROM intake_events
      WHERE scheduled_at >= ? AND scheduled_at < ? AND status = 'taken'
      ''',
      [
        start.toUtc().toIso8601String(),
        localDayOffset(reportEnd, 1).toUtc().toIso8601String(),
      ],
    );
    final taken = (takenRows.first['count'] as num).toInt();
    final possible = medications.fold<int>(0, (sum, medication) {
      final created = medication.createdAt.toLocal();
      final createdDay = DateTime(created.year, created.month, created.day);
      var activeDays = 0;
      for (var offset = 0; offset < 7; offset++) {
        final day = localDayOffset(start, offset);
        if (!day.isBefore(createdDay) && medication.isActiveOn(day)) {
          activeDays++;
        }
      }
      return sum + activeDays;
    });
    final averageProtein = protein / 7;
    final averageFiber = fiber / 7;
    final profile = await getProfile();
    final priorities = <String>[
      if (mealDays < 5) 'Mahlzeiten an mehr Tagen vollständig erfassen',
      if (averageProtein < (profile?.proteinTarget ?? 70))
        'Proteinversorgung regelmäßig ergänzen',
      if (averageFiber < (profile?.fiberTarget ?? 25))
        'Ballaststoff- und Gemüsevielfalt erhöhen',
      if (possible > 0 && taken / possible < 0.8)
        'Einnahmen konsistenter dokumentieren',
    ].take(3).toList();
    if (priorities.isEmpty) priorities.add('Bestehende Routinen beibehalten');
    return WeeklyReport(
      start: start,
      end: end,
      averageEnergy: energy / 7,
      averageProtein: averageProtein,
      averageFiber: averageFiber,
      adherencePercent: possible == 0 ? 0 : taken / possible * 100,
      adherenceAssessable: possible > 0,
      mealDays: mealDays,
      priorities: priorities,
      limitations: [
        if (mealDays < 7) 'Nicht alle Tage enthalten vollständige Mahlzeiten',
        if (estimatedItems > 0) '$estimatedItems Lebensmittel wurden geschätzt',
        if (possible == 0)
          'Keine Einnahmepläne für eine Adhärenzbewertung vorhanden',
      ],
      averageMicronutrients: {
        for (final entry in micronutrients.entries) entry.key: entry.value / 7,
      },
      micronutrientDataDays: micronutrientDataDays,
    );
  }

  Future<void> saveHealthSamples(
    List<HealthSample> samples, {
    int? importedCount,
  }) async {
    final batch = _db.batch();
    for (final sample in samples) {
      batch.insert(
        'health_samples',
        _healthSampleToMap(sample),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await audit('health', 'imported', {
      'record_count': importedCount ?? samples.length,
    });
  }

  Future<void> saveManualWeight(
    double kilograms, {
    DateTime? recordedAt,
  }) async {
    if (!kilograms.isFinite || kilograms < 20 || kilograms > 500) {
      throw ArgumentError.value(kilograms, 'kilograms', 'invalid weight');
    }
    final time = recordedAt ?? DateTime.now();
    final id = _uuid.v7();
    await _db.insert('health_samples', {
      'id': id,
      'type': HealthMetricType.weight.name,
      'value': kilograms,
      'unit': 'kg',
      'start_at': time.toUtc().toIso8601String(),
      'end_at': time.toUtc().toIso8601String(),
      'source': 'manual',
      'imported_at': DateTime.now().toUtc().toIso8601String(),
      'confidence': DataConfidence.verified.name,
      'external_id': null,
      'canonical_id': id,
    });
    await audit('health', 'manual_weight_saved');
  }

  Future<void> saveBodyMeasurement(BodyMeasurement measurement) async {
    if (!measurement.centimeters.isFinite ||
        measurement.centimeters < 20 ||
        measurement.centimeters > 300) {
      throw ArgumentError.value(
        measurement.centimeters,
        'centimeters',
        'must be between 20 and 300',
      );
    }
    await _db.insert('body_measurements', {
      'id': measurement.id,
      'type': measurement.type.name,
      'centimeters': measurement.centimeters,
      'recorded_at': measurement.recordedAt.toUtc().toIso8601String(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    await audit('health', 'body_measurement_saved', {
      'type': measurement.type.name,
    });
  }

  Future<void> deleteBodyMeasurement(String id) async {
    if (id.trim().isEmpty || id.length > 160) {
      throw ArgumentError.value(id, 'id', 'must be a non-empty identifier');
    }
    final deleted = await _db.delete(
      'body_measurements',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted > 0) await audit('health', 'body_measurement_deleted');
  }

  Future<List<BodyMeasurement>> listBodyMeasurements(
    DateTime start,
    DateTime end,
  ) async {
    if (!end.isAfter(start) || end.difference(start).inDays > 3660) {
      throw ArgumentError('Invalid body measurement range');
    }
    final rows = await _db.query(
      'body_measurements',
      where: 'recorded_at >= ? AND recorded_at < ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
      ],
      orderBy: 'recorded_at DESC',
    );
    return rows
        .map<BodyMeasurement?>((row) {
          final id = row['id'];
          final typeName = row['type'];
          final centimeters = row['centimeters'];
          final recordedAt = DateTime.tryParse(
            row['recorded_at'] as String? ?? '',
          );
          if (id is! String ||
              typeName is! String ||
              centimeters is! num ||
              recordedAt == null) {
            return null;
          }
          final type = BodyMeasurementType.values
              .where((value) => value.name == typeName)
              .firstOrNull;
          if (type == null) return null;
          try {
            return BodyMeasurement(
              id: id,
              type: type,
              centimeters: centimeters.toDouble(),
              recordedAt: recordedAt.toLocal(),
            );
          } on ArgumentError {
            return null;
          }
        })
        .whereType<BodyMeasurement>()
        .toList(growable: false);
  }

  Future<void> saveShoppingScan(ShoppingScan scan) async {
    await _db.transaction((transaction) async {
      await transaction.insert('shopping_guard_scans', {
        ...scan.toStorageMap(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await transaction.rawDelete('''
        DELETE FROM shopping_guard_scans
        WHERE id IN (
          SELECT id FROM shopping_guard_scans
          ORDER BY rowid DESC
          LIMIT -1 OFFSET ${ShoppingScan.maximumHistoryEntries}
        )
      ''');
    });
    await audit('shopping_guard', 'scan_history_saved', {
      'verdict': scan.verdict.name,
      'basis': scan.basis.name,
      'matched_term_count': scan.matchedTerms.length,
    });
  }

  Future<List<ShoppingScan>> listShoppingScans({
    int limit = ShoppingScan.maximumHistoryEntries,
  }) async {
    if (limit < 1 || limit > ShoppingScan.maximumHistoryEntries) {
      throw ArgumentError.value(
        limit,
        'limit',
        'must be between 1 and ${ShoppingScan.maximumHistoryEntries}',
      );
    }
    final rows = await _db.query(
      'shopping_guard_scans',
      orderBy: 'scanned_at DESC, id DESC',
      limit: limit,
    );
    return ShoppingScanHistory.newestFirst(
      rows.map(ShoppingScan.tryFromStorageMap).whereType<ShoppingScan>(),
    );
  }

  Future<void> deleteShoppingScan(String id) async {
    final normalizedId = ShoppingScan.validateId(id);
    final deleted = await _db.delete(
      'shopping_guard_scans',
      where: 'id = ?',
      whereArgs: [normalizedId],
    );
    if (deleted > 0) await audit('shopping_guard', 'scan_history_deleted');
  }

  Future<int> clearShoppingScans() async {
    final deleted = await _db.delete('shopping_guard_scans');
    if (deleted > 0) {
      await audit('shopping_guard', 'scan_history_cleared', {
        'record_count': deleted,
      });
    }
    return deleted;
  }

  Future<void> saveHealthCanonicalization(List<HealthSample> samples) async {
    final batch = _db.batch();
    for (final sample in samples) {
      batch.update(
        'health_samples',
        {'canonical_id': sample.canonicalId},
        where: 'id = ?',
        whereArgs: [sample.id],
      );
    }
    await batch.commit(noResult: true);
    await audit('health', 'source_preference_applied', {
      'record_count': samples.length,
    });
  }

  Future<void> saveRecommendations(List<Recommendation> recommendations) async {
    await _db.transaction((transaction) async {
      await transaction.delete('recommendations');
      for (final recommendation in recommendations) {
        await transaction.insert('recommendations', {
          'id': recommendation.id,
          'kind': recommendation.kind.name,
          'title': recommendation.title,
          'explanation': recommendation.explanation,
          'action': recommendation.action,
          'priority': recommendation.priority,
          'generated_at': recommendation.generatedAt.toUtc().toIso8601String(),
          'sources_json': jsonEncode(recommendation.sources),
          'limitations_json': jsonEncode(recommendation.limitations),
        });
      }
    });
    await audit('recommendation', 'generated', {
      'count': recommendations.length,
    });
  }

  @override
  Future<Map<String, List<Map<String, Object?>>>> exportAll() async {
    const tables = [
      'profiles',
      'settings',
      'foods',
      'meals',
      'meal_items',
      'medications',
      'intake_events',
      'health_samples',
      'recommendations',
      'recipes',
      'recipe_items',
      'pantry_items',
      'manual_workouts',
      'medication_observations',
      'lab_results',
      'water_entries',
      'body_measurements',
      'shopping_guard_scans',
      'audit_events',
    ];
    final settingPlaceholders = List.filled(
      _deviceLocalSettingKeys.length,
      '?',
    ).join(', ');
    final result = <String, List<Map<String, Object?>>>{};
    for (final table in tables) {
      result[table] = table == 'settings'
          ? await _db.query(
              table,
              where: 'key NOT IN ($settingPlaceholders)',
              whereArgs: _deviceLocalSettingKeys.toList(),
            )
          : await _db.query(table);
    }
    return result;
  }

  @override
  Future<void> importAll(Map<String, Object?> payload) async {
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in _allowedTables) {
      final rows = payload[table];
      if (rows == null) continue;
      if (rows is! List) {
        throw FormatException('Ungültige Tabelle im Backup: $table');
      }
      tables[table] = rows
          .map((row) {
            if (row is! Map) {
              throw FormatException('Ungültige Zeile im Backup: $table');
            }
            final normalized = <String, Object?>{};
            for (final entry in row.entries) {
              if (entry.key is! String) {
                throw FormatException('Ungültige Zeile im Backup: $table');
              }
              normalized[entry.key as String] = entry.value;
            }
            return normalized;
          })
          .toList(growable: false);
      if (table == 'body_measurements') {
        _validateBodyMeasurementBackupRows(tables[table]!);
      }
      if (table == 'shopping_guard_scans') {
        tables[table] = _normalizeShoppingScanBackupRows(tables[table]!);
      }
    }
    final settingPlaceholders = List.filled(
      _deviceLocalSettingKeys.length,
      '?',
    ).join(', ');
    final deviceSettings = await _db.query(
      'settings',
      where: 'key IN ($settingPlaceholders)',
      whereArgs: _deviceLocalSettingKeys.toList(),
    );
    await _db.transaction((transaction) async {
      await transaction.rawQuery('PRAGMA defer_foreign_keys = ON');
      for (final table in _importOrder.reversed) {
        await transaction.delete(table);
      }
      for (final table in _importOrder) {
        for (final row in tables[table] ?? const []) {
          if (table == 'settings' &&
              _deviceLocalSettingKeys.contains(row['key'])) {
            continue;
          }
          await transaction.insert(table, row);
        }
      }
      for (final setting in deviceSettings) {
        await transaction.insert(
          'settings',
          setting,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    await audit('backup', 'imported');
  }

  Future<void> audit(
    String category,
    String action, [
    Map<String, Object?> metadata = const {},
  ]) => _db.insert('audit_events', {
    'category': category,
    'action': action,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'metadata_json': jsonEncode(metadata),
  });

  Future<void> destroy() => _database.destroy();

  Future<void> _seedFoodCatalog() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS count FROM foods');
    final count = (rows.first['count'] as num?)?.toInt() ?? 0;
    if (count > 0) return;
    final document =
        jsonDecode(await rootBundle.loadString('assets/data/food_catalog.json'))
            as Map<String, Object?>;
    final foods = document['foods']! as List;
    final batch = _db.batch();
    for (final value in foods.cast<Map<String, Object?>>()) {
      final nutrients = value['per100']! as Map<String, Object?>;
      batch.insert('foods', {
        'id': value['id'],
        'name': value['nameDe'],
        'barcode': null,
        'energy_kcal': nutrients['energyKcal'],
        'protein_g': nutrients['proteinG'],
        'carbs_g': nutrients['carbsG'],
        'fat_g': nutrients['fatG'],
        'fiber_g': nutrients['fiberG'],
        'micronutrients_json': '{}',
        'metadata_json': '{}',
        'confidence': DataConfidence.generic.name,
        'source': 'CarePilot development starter catalog',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    await batch.commit(noResult: true);
  }

  void _validateOptionalRange(DateTime? start, DateTime? end) {
    if ((start == null) != (end == null)) {
      throw ArgumentError('Both start and end are required');
    }
    if (start != null &&
        (!end!.isAfter(start) || end.difference(start).inDays > 366)) {
      throw ArgumentError('Invalid range');
    }
  }

  void _validateBodyMeasurementBackupRows(List<Map<String, Object?>> rows) {
    for (final row in rows) {
      final id = row['id'];
      final typeName = row['type'];
      final centimeters = row['centimeters'];
      final recordedAtValue = row['recorded_at'];
      final createdAtValue = row['created_at'];
      final recordedAt = recordedAtValue is String
          ? DateTime.tryParse(recordedAtValue)
          : null;
      final createdAt = createdAtValue is String
          ? DateTime.tryParse(createdAtValue)
          : null;
      final type = typeName is String
          ? BodyMeasurementType.values
                .where((value) => value.name == typeName)
                .firstOrNull
          : null;
      if (id is! String ||
          centimeters is! num ||
          type == null ||
          recordedAt == null ||
          createdAt == null) {
        throw const FormatException('Ungültige Körpermessung im Backup');
      }
      try {
        BodyMeasurement(
          id: id,
          type: type,
          centimeters: centimeters.toDouble(),
          recordedAt: recordedAt,
        );
      } on ArgumentError {
        throw const FormatException('Ungültige Körpermessung im Backup');
      }
    }
  }

  List<Map<String, Object?>> _normalizeShoppingScanBackupRows(
    List<Map<String, Object?>> rows,
  ) {
    if (rows.length > ShoppingScan.maximumHistoryEntries) {
      throw const FormatException('Zu viele Shopping-Guard-Verlaufseinträge');
    }
    final identifiers = <String>{};
    final normalizedRows = <Map<String, Object?>>[];
    for (final row in rows) {
      final scan = ShoppingScan.tryFromStorageMap(row);
      final createdAtValue = row['created_at'];
      final createdAt = createdAtValue is String
          ? DateTime.tryParse(createdAtValue)
          : null;
      if (scan == null ||
          createdAt == null ||
          createdAt.year < 2000 ||
          createdAt.year > 2100) {
        throw const FormatException(
          'Ungültiger Shopping-Guard-Verlaufseintrag',
        );
      }
      if (!identifiers.add(scan.id)) {
        throw const FormatException('Doppelter Shopping-Guard-Verlaufseintrag');
      }
      normalizedRows.add({
        ...scan.toStorageMap(),
        'created_at': createdAt.toUtc().toIso8601String(),
      });
    }
    return normalizedRows;
  }
}

const _allowedTables = <String>{
  'profiles',
  'settings',
  'foods',
  'meals',
  'meal_items',
  'medications',
  'intake_events',
  'health_samples',
  'recommendations',
  'recipes',
  'recipe_items',
  'pantry_items',
  'manual_workouts',
  'medication_observations',
  'lab_results',
  'water_entries',
  'body_measurements',
  'shopping_guard_scans',
  'audit_events',
};

const _deviceLocalSettingKeys = <String>{
  'app_lock_enabled',
  'open_food_facts_enabled',
  'external_ai_enabled',
  'external_ai_endpoint',
  'external_ai_model',
  'water_reminder_enabled',
  'water_reminder_hour',
  'water_reminder_minute',
  'meal_logging_reminder_enabled',
  'meal_logging_reminder_hour',
  'meal_logging_reminder_minute',
  'weigh_in_reminder_enabled',
  'weigh_in_reminder_weekday',
  'weigh_in_reminder_hour',
  'weigh_in_reminder_minute',
};

const _importOrder = <String>[
  'profiles',
  'settings',
  'foods',
  'meals',
  'meal_items',
  'medications',
  'intake_events',
  'health_samples',
  'recommendations',
  'recipes',
  'recipe_items',
  'pantry_items',
  'manual_workouts',
  'medication_observations',
  'lab_results',
  'water_entries',
  'body_measurements',
  'shopping_guard_scans',
  'audit_events',
];

Map<String, Object?> _healthSampleToMap(HealthSample sample) => {
  'id': sample.id,
  'type': sample.type.name,
  'value': sample.value,
  'unit': sample.unit,
  'start_at': sample.start.toUtc().toIso8601String(),
  'end_at': sample.end.toUtc().toIso8601String(),
  'source': sample.source,
  'imported_at': sample.importedAt.toUtc().toIso8601String(),
  'confidence': sample.confidence.name,
  'external_id': sample.externalId,
  'canonical_id': sample.canonicalId,
};

HealthSample _healthSampleFromMap(Map<String, Object?> map) => HealthSample(
  id: map['id']! as String,
  type: HealthMetricType.values.byName(map['type']! as String),
  value: (map['value'] as num).toDouble(),
  unit: map['unit']! as String,
  start: DateTime.parse(map['start_at']! as String).toLocal(),
  end: DateTime.parse(map['end_at']! as String).toLocal(),
  source: map['source']! as String,
  importedAt: DateTime.parse(map['imported_at']! as String).toLocal(),
  confidence: DataConfidence.values.byName(map['confidence']! as String),
  externalId: map['external_id'] as String?,
  canonicalId: map['canonical_id'] as String?,
);

ManualWorkout _manualWorkoutFromMap(Map<String, Object?> map) => ManualWorkout(
  id: map['id']! as String,
  type: WorkoutType.values.byName(map['type']! as String),
  startedAt: DateTime.parse(map['started_at']! as String).toLocal(),
  durationMinutes: map['duration_minutes']! as int,
  perceivedExertion: map['perceived_exertion']! as int,
  sets: (jsonDecode(map['sets_json']! as String) as List)
      .map(
        (value) =>
            ExerciseSet.fromJson(Map<String, Object?>.from(value as Map)),
      )
      .toList(growable: false),
  notes: map['notes'] as String?,
);

MealSlot? _mealSlotFromMetadata(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    final value = decoded is Map ? decoded['slot'] : null;
    return value is String
        ? MealSlot.values.where((slot) => slot.name == value).firstOrNull
        : null;
  } on FormatException {
    return null;
  }
}

extension _FirstOrNullRepository<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
