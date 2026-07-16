import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../domain/models.dart';
import '../security/backup_data_source.dart';
import '../time/local_calendar.dart';
import 'carepilot_database.dart';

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

  Future<void> addMeal({
    required List<MealItem> items,
    required DateTime eatenAt,
    String? label,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError.value(items, 'items', 'cannot be empty');
    }
    await _db.transaction((transaction) async {
      final mealId = _uuid.v7();
      await transaction.insert('meals', {
        'id': mealId,
        'label': label,
        'eaten_at': eatenAt.toUtc().toIso8601String(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      for (final item in items) {
        await transaction.insert('meal_items', {
          'id': _uuid.v7(),
          'meal_id': mealId,
          'food_id': item.food.id,
          'grams': item.grams,
        });
      }
    });
    await audit('nutrition', 'meal_added', {'item_count': items.length});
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
    return NutritionSummary(
      energyKcal: (row['energy'] as num).toDouble(),
      proteinG: (row['protein'] as num).toDouble(),
      carbsG: (row['carbs'] as num).toDouble(),
      fatG: (row['fat'] as num).toDouble(),
      fiberG: (row['fiber'] as num).toDouble(),
      mealCount: (row['meals'] as num).toInt(),
      estimatedItems: (row['estimated'] as num?)?.toInt() ?? 0,
    );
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
    for (var offset = 0; offset < 7; offset++) {
      final day = localDayOffset(start, offset);
      final summary = await nutritionSummary(day, localDayOffset(day, 1));
      energy += summary.energyKcal;
      protein += summary.proteinG;
      fiber += summary.fiberG;
      estimatedItems += summary.estimatedItems;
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
      final firstDay = createdDay.isAfter(start) ? createdDay : start;
      if (firstDay.isAfter(reportEnd)) return sum;
      final utcFirst = DateTime.utc(
        firstDay.year,
        firstDay.month,
        firstDay.day,
      );
      final utcEnd = DateTime.utc(
        reportEnd.year,
        reportEnd.month,
        reportEnd.day,
      );
      return sum + utcEnd.difference(utcFirst).inDays + 1;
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
      mealDays: mealDays,
      priorities: priorities,
      limitations: [
        if (mealDays < 7) 'Nicht alle Tage enthalten vollständige Mahlzeiten',
        if (estimatedItems > 0) '$estimatedItems Lebensmittel wurden geschätzt',
        if (possible == 0)
          'Keine Einnahmepläne für eine Adhärenzbewertung vorhanden',
      ],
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
      'audit_events',
    ];
    final result = <String, List<Map<String, Object?>>>{};
    for (final table in tables) {
      result[table] = table == 'settings'
          ? await _db.query(
              table,
              where: 'key NOT IN (?, ?)',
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
      tables[table] = rows.cast<Map<String, Object?>>();
    }
    final deviceSettings = await _db.query(
      'settings',
      where: 'key IN (?, ?)',
      whereArgs: _deviceLocalSettingKeys.toList(),
    );
    await _db.transaction((transaction) async {
      await transaction.execute('PRAGMA defer_foreign_keys = ON');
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
        'confidence': DataConfidence.generic.name,
        'source': 'CarePilot development starter catalog',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    await batch.commit(noResult: true);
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
  'audit_events',
};

const _deviceLocalSettingKeys = <String>{
  'app_lock_enabled',
  'open_food_facts_enabled',
  'external_ai_enabled',
  'external_ai_endpoint',
  'external_ai_model',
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
