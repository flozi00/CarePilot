import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../domain/medication_entry_validation.dart';
import '../domain/models.dart';
import 'database_key_service.dart';
import 'food_snapshot_codec.dart';

enum StorageFailureStage {
  deviceKey('CP-STORAGE-KEY'),
  databasePath('CP-STORAGE-PATH'),
  databaseOpen('CP-STORAGE-OPEN'),
  encryptionCheck('CP-STORAGE-CIPHER');

  const StorageFailureStage(this.diagnosticCode);

  final String diagnosticCode;
}

class StorageOpenException implements Exception {
  const StorageOpenException(this.stage, this.cause);

  final StorageFailureStage stage;
  final Object cause;

  String get diagnosticCode => stage.diagnosticCode;

  @override
  String toString() => 'StorageOpenException(${stage.name}): $cause';
}

class CarePilotDatabase {
  CarePilotDatabase({DatabaseKeyService? keyService})
    : _keyService = keyService ?? DatabaseKeyService();

  static const schemaVersion = 16;
  static const fileName = 'carepilot.sqlite3';

  final DatabaseKeyService _keyService;
  Database? _database;
  String? _databasePath;

  Database get db {
    final value = _database;
    if (value == null) throw StateError('Database has not been opened');
    return value;
  }

  String get databasePath {
    final value = _databasePath;
    if (value == null) throw StateError('Database has not been opened');
    return value;
  }

  Future<void> open() async {
    if (_database != null) return;
    try {
      final key = await _storageStep(
        StorageFailureStage.deviceKey,
        _keyService.readOrCreate,
      );
      final directory = await _storageStep(
        StorageFailureStage.databasePath,
        getDatabasesPath,
      );
      _databasePath = path.join(directory, fileName);
      _database = await _storageStep(
        StorageFailureStage.databaseOpen,
        () => openDatabase(
          databasePath,
          password: key,
          version: schemaVersion,
          onConfigure: (database) async {
            await database.rawQuery('PRAGMA foreign_keys = ON');
            await database.rawQuery('PRAGMA secure_delete = ON');
          },
          onCreate: (database, _) => _createSchema(database),
          onUpgrade: (database, oldVersion, _) async {
            if (oldVersion < 2) {
              await database.execute(
                "ALTER TABLE foods ADD COLUMN micronutrients_json TEXT NOT NULL DEFAULT '{}'",
              );
              for (final statement in _v2Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 3) {
              for (final statement in _v3Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 4) {
              await _addColumnIfMissing(
                database,
                table: 'meals',
                column: 'metadata_json',
                definition: "TEXT NOT NULL DEFAULT '{}'",
              );
              await _addColumnIfMissing(
                database,
                table: 'medications',
                column: 'metadata_json',
                definition: "TEXT NOT NULL DEFAULT '{}'",
              );
            }
            if (oldVersion < 5) {
              await _addColumnIfMissing(
                database,
                table: 'foods',
                column: 'metadata_json',
                definition: "TEXT NOT NULL DEFAULT '{}'",
              );
              await _addColumnIfMissing(
                database,
                table: 'safety_rules',
                column: 'minimum_spacing_hours',
                definition: 'REAL',
              );
            }
            if (oldVersion < 6) {
              for (final statement in _v6Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 7) {
              await _addColumnIfMissing(
                database,
                table: 'safety_rules',
                column: 'minimum_match_count',
                definition: 'INTEGER',
              );
            }
            if (oldVersion < 8) {
              await _addColumnIfMissing(
                database,
                table: 'profiles',
                column: 'nutrition_targets_json',
                definition: "TEXT NOT NULL DEFAULT '{}'",
              );
            }
            if (oldVersion < 9) {
              for (final statement in _v9Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 10) {
              for (final statement in _v10Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 11) {
              await _addColumnIfMissing(
                database,
                table: 'meal_items',
                column: 'food_snapshot_json',
                definition: "TEXT NOT NULL DEFAULT '{}'",
              );
              for (final statement in _v11Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion >= 11 && oldVersion < 12) {
              for (final statement in _v12IndexMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 13) {
              for (final statement in _v13IndexMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 14) {
              await _addColumnIfMissing(
                database,
                table: 'safety_pack',
                column: 'schema_version',
                definition:
                    'INTEGER NOT NULL DEFAULT 1 CHECK (schema_version IN (1, 2))',
              );
            }
            if (oldVersion < 15) {
              for (final statement in _v15IndexMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 16) {
              // Preserve the existing medication row and its child intake /
              // observation history. A nullable marker is backward-compatible
              // with every older plan and lets archive stop active tracking
              // without using ON DELETE CASCADE.
              await _addColumnIfMissing(
                database,
                table: 'medications',
                column: 'archived_at',
                definition: 'TEXT',
              );
              for (final statement in _v16IndexMigration) {
                await database.execute(statement);
              }
            }
          },
        ),
      );
      await _storageStep(StorageFailureStage.encryptionCheck, () async {
        final cipher = await db.rawQuery('PRAGMA cipher_version');
        if (cipher.isEmpty || cipher.first.values.firstOrNull == null) {
          throw StateError(
            'SQLCipher is unavailable; refusing unencrypted storage',
          );
        }
        final header = await File(databasePath)
            .openRead(0, 16)
            .fold<List<int>>(<int>[], (bytes, chunk) => bytes..addAll(chunk));
        if (header.length >= 16 &&
            String.fromCharCodes(header.take(16)) == 'SQLite format 3\u0000') {
          throw StateError(
            'Database has a plaintext SQLite header; refusing storage',
          );
        }
        await _excludeFromBackup(path.dirname(databasePath));
      });
      await _storageStep(
        StorageFailureStage.databaseOpen,
        backfillMealFoodSnapshots,
      );
      await _storageStep(
        StorageFailureStage.databaseOpen,
        backfillLegacyMedicationCompatibility,
      );
    } on Object {
      try {
        await close();
      } on Object {
        // Preserve the original initialization failure.
      }
      rethrow;
    }
  }

  /// Pre-marker releases could retain custom units and larger doses in local
  /// medication rows. Mark that historic syntax during every open until all
  /// rows have been upgraded, so an interrupted startup can resume safely.
  ///
  /// A row that cannot be decoded is left untouched: this backfill must not
  /// discard a person's local record merely because it is malformed. A
  /// separate runtime safety guard treats such a row as unresolved.
  Future<void> backfillLegacyMedicationCompatibility() async {
    final rows = await db.query('medications');
    if (rows.isEmpty) return;
    const validator = MedicationEntryValidator();
    final updates = <({String id, String ingredientsJson})>[];
    for (final row in rows) {
      Medication? marked;
      try {
        marked = validator.markExistingLegacyMedication(
          Medication.fromMap(row),
        );
      } on Object {
        continue;
      }
      if (marked == null) continue;
      updates.add((
        id: marked.id,
        ingredientsJson: marked.toMap()['ingredients_json']! as String,
      ));
    }
    if (updates.isEmpty) return;
    await db.transaction((transaction) async {
      for (final update in updates) {
        await transaction.update(
          'medications',
          {'ingredients_json': update.ingredientsJson},
          where: 'id = ?',
          whereArgs: [update.id],
        );
      }
    });
  }

  Future<T> _storageStep<T>(
    StorageFailureStage stage,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on StorageOpenException {
      rethrow;
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(StorageOpenException(stage, error), stackTrace);
    }
  }

  Future<void> _addColumnIfMissing(
    Database database, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final columns = await database.rawQuery('PRAGMA table_info($table)');
    if (columns.any((value) => value['name'] == column)) return;
    await database.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  Future<void> close() async {
    final database = _database;
    _database = null;
    if (database != null) await database.close();
  }

  /// Gives existing meal entries an immutable copy of the food data that was
  /// available when the database was migrated. New entries are snapshotted by
  /// the repository at write time. Invalid legacy rows remain readable through
  /// the repository's current-food fallback rather than blocking startup.
  Future<void> backfillMealFoodSnapshots() async {
    final rows = await db.rawQuery('''
      SELECT mi.id AS meal_item_id, mi.food_id AS meal_food_id,
             mi.food_snapshot_json, f.*
      FROM meal_items mi
      JOIN foods f ON f.id = mi.food_id
      WHERE mi.food_snapshot_json IS NULL
         OR mi.food_snapshot_json = ''
         OR mi.food_snapshot_json = '{}'
    ''');
    if (rows.isEmpty) return;
    await db.transaction((transaction) async {
      for (final row in rows) {
        final mealItemId = row['meal_item_id'];
        if (mealItemId is! String || mealItemId.isEmpty) continue;
        try {
          final food = Food.fromMap(row);
          await transaction.update(
            'meal_items',
            {'food_snapshot_json': encodeFoodSnapshot(food)},
            where: 'id = ?',
            whereArgs: [mealItemId],
          );
        } on Object {
          // Preserve a readable legacy row; repository reads fall back to f.*.
        }
      }
    });
  }

  Future<void> destroy() async {
    final target =
        _databasePath ?? path.join(await getDatabasesPath(), fileName);
    await close();
    await _keyService.destroy();
    await deleteDatabase(target);
    final journal = File('$target-journal');
    final wal = File('$target-wal');
    final shm = File('$target-shm');
    for (final file in [journal, wal, shm]) {
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _excludeFromBackup(String filePath) async {
    if (!Platform.isIOS) return;
    const channel = MethodChannel('com.carepilot.mobile/privacy');
    await channel.invokeMethod<void>('excludeFromBackup', {'path': filePath});
  }

  Future<void> _createSchema(Database database) async {
    for (final statement in _schema) {
      await database.execute(statement);
    }
  }
}

const _schema = <String>[
  '''
  CREATE TABLE profiles (
    id TEXT PRIMARY KEY,
    goal TEXT NOT NULL,
    diet TEXT NOT NULL,
    activity_level TEXT NOT NULL,
    calories_visible INTEGER NOT NULL CHECK (calories_visible IN (0, 1)),
    completed INTEGER NOT NULL CHECK (completed IN (0, 1)),
    height_cm REAL,
    weight_kg REAL,
    calorie_target REAL NOT NULL CHECK (calorie_target > 0),
    protein_target REAL NOT NULL CHECK (protein_target > 0),
    fiber_target REAL NOT NULL CHECK (fiber_target > 0),
    nutrition_targets_json TEXT NOT NULL DEFAULT '{}',
    allergies_json TEXT NOT NULL,
    safety_flags_json TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE foods (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    barcode TEXT UNIQUE,
    energy_kcal REAL NOT NULL CHECK (energy_kcal >= 0),
    protein_g REAL NOT NULL CHECK (protein_g >= 0),
    carbs_g REAL NOT NULL CHECK (carbs_g >= 0),
    fat_g REAL NOT NULL CHECK (fat_g >= 0),
    fiber_g REAL NOT NULL CHECK (fiber_g >= 0),
    micronutrients_json TEXT NOT NULL DEFAULT '{}',
    metadata_json TEXT NOT NULL DEFAULT '{}',
    confidence TEXT NOT NULL,
    source TEXT NOT NULL,
    updated_at TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE meals (
    id TEXT PRIMARY KEY,
    label TEXT,
    eaten_at TEXT NOT NULL,
    created_at TEXT NOT NULL,
    metadata_json TEXT NOT NULL DEFAULT '{}'
  )
  ''',
  '''
  CREATE TABLE meal_items (
    id TEXT PRIMARY KEY,
    meal_id TEXT NOT NULL REFERENCES meals(id) ON DELETE CASCADE,
    food_id TEXT NOT NULL REFERENCES foods(id),
    grams REAL NOT NULL CHECK (grams > 0),
    food_snapshot_json TEXT NOT NULL DEFAULT '{}'
  )
  ''',
  'CREATE INDEX meal_items_meal_idx ON meal_items(meal_id)',
  'CREATE INDEX meals_eaten_at_idx ON meals(eaten_at)',
  '''
  CREATE TABLE medications (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    ingredients_json TEXT NOT NULL,
    schedule_hour INTEGER NOT NULL CHECK (schedule_hour BETWEEN 0 AND 23),
    schedule_minute INTEGER NOT NULL CHECK (schedule_minute BETWEEN 0 AND 59),
    is_supplement INTEGER NOT NULL CHECK (is_supplement IN (0, 1)),
    created_at TEXT NOT NULL,
    archived_at TEXT,
    metadata_json TEXT NOT NULL DEFAULT '{}'
  )
  ''',
  '''
  CREATE TABLE intake_events (
    id TEXT PRIMARY KEY,
    medication_id TEXT NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    scheduled_at TEXT NOT NULL,
    recorded_at TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('taken', 'missed', 'unknown')),
    UNIQUE(medication_id, scheduled_at)
  )
  ''',
  'CREATE INDEX intake_events_schedule_idx ON intake_events(scheduled_at)',
  '''
  CREATE TABLE health_samples (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL,
    value REAL NOT NULL,
    unit TEXT NOT NULL,
    start_at TEXT NOT NULL,
    end_at TEXT NOT NULL,
    source TEXT NOT NULL,
    imported_at TEXT NOT NULL,
    confidence TEXT NOT NULL,
    external_id TEXT,
    canonical_id TEXT,
    UNIQUE(source, external_id)
  )
  ''',
  'CREATE INDEX health_samples_type_time_idx ON health_samples(type, start_at)',
  '''
  CREATE TABLE recommendations (
    id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    title TEXT NOT NULL,
    explanation TEXT NOT NULL,
    action TEXT NOT NULL,
    priority INTEGER NOT NULL,
    generated_at TEXT NOT NULL,
    sources_json TEXT NOT NULL,
    limitations_json TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE audit_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    category TEXT NOT NULL,
    action TEXT NOT NULL,
    created_at TEXT NOT NULL,
    metadata_json TEXT NOT NULL
  )
  ''',
  ..._v2Tables,
  ..._v3Tables,
  ..._v6Tables,
  ..._v9Tables,
  ..._v10Tables,
  ..._v11Tables,
  ..._v13IndexMigration,
  ..._v15IndexMigration,
  ..._v16IndexMigration,
];

const _v9Tables = <String>[
  '''
  CREATE TABLE body_measurements (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL,
    centimeters REAL NOT NULL CHECK (centimeters BETWEEN 20 AND 300),
    recorded_at TEXT NOT NULL,
    created_at TEXT NOT NULL
  )
  ''',
  'CREATE INDEX body_measurements_time_idx ON body_measurements(recorded_at)',
];

const _v10Tables = <String>[
  '''
  CREATE TABLE shopping_guard_scans (
    id TEXT PRIMARY KEY CHECK (length(id) BETWEEN 1 AND 160),
    barcode TEXT CHECK (barcode IS NULL OR length(barcode) BETWEEN 1 AND 64),
    product_id TEXT CHECK (product_id IS NULL OR length(product_id) BETWEEN 1 AND 160),
    product_name TEXT CHECK (product_name IS NULL OR length(product_name) BETWEEN 1 AND 200),
    verdict TEXT NOT NULL CHECK (verdict IN ('notConfigured', 'conflict', 'noListedAllergens', 'unclear')),
    basis TEXT NOT NULL CHECK (basis IN ('productData', 'labelText')),
    matched_terms_json TEXT NOT NULL CHECK (length(matched_terms_json) BETWEEN 2 AND 4096),
    label_text TEXT CHECK (label_text IS NULL OR length(label_text) BETWEEN 1 AND 4000),
    scanned_at TEXT NOT NULL,
    created_at TEXT NOT NULL,
    CHECK (
      barcode IS NOT NULL OR product_id IS NOT NULL OR product_name IS NOT NULL OR label_text IS NOT NULL
    ),
    CHECK (
      (basis = 'productData' AND label_text IS NULL) OR
      (basis = 'labelText' AND label_text IS NOT NULL)
    )
  )
  ''',
  'CREATE INDEX shopping_guard_scans_time_idx ON shopping_guard_scans(scanned_at DESC)',
  'CREATE INDEX shopping_guard_scans_barcode_idx ON shopping_guard_scans(barcode)',
];

const _v11Tables = <String>[
  '''
  CREATE TABLE food_search_terms (
    food_id TEXT NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
    normalized_term TEXT NOT NULL CHECK (length(normalized_term) BETWEEN 1 AND 120),
    term_kind TEXT NOT NULL CHECK (term_kind IN ('name', 'alias', 'token', 'barcode')),
    PRIMARY KEY (food_id, normalized_term, term_kind)
  )
  ''',
  // GLOB prefix queries use BINARY collation and can seek this index without
  // relying on the process-wide case_sensitive_like PRAGMA.
  'CREATE INDEX food_search_terms_lookup_idx ON food_search_terms(normalized_term, food_id, term_kind)',
  '''
  CREATE TABLE food_preferences (
    food_id TEXT PRIMARY KEY REFERENCES foods(id) ON DELETE CASCADE,
    is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1)),
    last_used_at TEXT,
    use_count INTEGER NOT NULL DEFAULT 0 CHECK (use_count >= 0),
    last_amount REAL CHECK (last_amount IS NULL OR (last_amount > 0 AND last_amount <= 5000))
  )
  ''',
  'CREATE INDEX food_preferences_recent_idx ON food_preferences(last_used_at DESC)',
  '''
  CREATE TABLE substances (
    id TEXT PRIMARY KEY CHECK (length(id) BETWEEN 1 AND 160),
    canonical_name TEXT NOT NULL CHECK (length(canonical_name) BETWEEN 1 AND 200),
    normalized_name TEXT NOT NULL CHECK (length(normalized_name) BETWEEN 1 AND 120),
    atc_code TEXT CHECK (atc_code IS NULL OR length(atc_code) BETWEEN 1 AND 32),
    class_flags_json TEXT NOT NULL CHECK (length(class_flags_json) BETWEEN 2 AND 2048),
    source TEXT NOT NULL CHECK (length(source) BETWEEN 1 AND 160),
    updated_at TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE substance_aliases (
    substance_id TEXT NOT NULL REFERENCES substances(id) ON DELETE CASCADE,
    normalized_alias TEXT NOT NULL CHECK (length(normalized_alias) BETWEEN 1 AND 120),
    display_alias TEXT NOT NULL CHECK (length(display_alias) BETWEEN 1 AND 200),
    PRIMARY KEY (substance_id, normalized_alias)
  )
  ''',
  'CREATE INDEX substance_aliases_lookup_idx ON substance_aliases(normalized_alias, substance_id, display_alias)',
];

const _v12IndexMigration = <String>[
  'DROP INDEX IF EXISTS food_search_terms_lookup_idx',
  'CREATE INDEX food_search_terms_lookup_idx ON food_search_terms(normalized_term, food_id, term_kind)',
  'DROP INDEX IF EXISTS substance_aliases_lookup_idx',
  'CREATE INDEX substance_aliases_lookup_idx ON substance_aliases(normalized_alias, substance_id, display_alias)',
];

const _v13IndexMigration = <String>[
  'CREATE INDEX foods_source_idx ON foods(source)',
];

const _v15IndexMigration = <String>[
  'CREATE INDEX IF NOT EXISTS food_preferences_frequent_idx ON food_preferences(use_count DESC, last_used_at DESC, food_id)',
];

const _v16IndexMigration = <String>[
  'CREATE INDEX IF NOT EXISTS medications_archived_idx ON medications(archived_at)',
];

const _v2Tables = <String>[
  '''
  CREATE TABLE recipes (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    servings INTEGER NOT NULL CHECK (servings BETWEEN 1 AND 100),
    prep_minutes INTEGER NOT NULL CHECK (prep_minutes BETWEEN 0 AND 1440),
    notes TEXT,
    created_at TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE recipe_items (
    id TEXT PRIMARY KEY,
    recipe_id TEXT NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
    food_id TEXT NOT NULL REFERENCES foods(id),
    grams REAL NOT NULL CHECK (grams > 0)
  )
  ''',
  'CREATE INDEX recipe_items_recipe_idx ON recipe_items(recipe_id)',
  '''
  CREATE TABLE pantry_items (
    id TEXT PRIMARY KEY,
    food_id TEXT NOT NULL REFERENCES foods(id),
    grams REAL NOT NULL CHECK (grams >= 0),
    expires_on TEXT,
    updated_at TEXT NOT NULL,
    UNIQUE(food_id)
  )
  ''',
  '''
  CREATE TABLE manual_workouts (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL,
    started_at TEXT NOT NULL,
    duration_minutes INTEGER NOT NULL CHECK (duration_minutes BETWEEN 1 AND 1440),
    perceived_exertion INTEGER NOT NULL CHECK (perceived_exertion BETWEEN 1 AND 10),
    sets_json TEXT NOT NULL,
    notes TEXT,
    created_at TEXT NOT NULL
  )
  ''',
  'CREATE INDEX manual_workouts_started_idx ON manual_workouts(started_at)',
  '''
  CREATE TABLE medication_observations (
    id TEXT PRIMARY KEY,
    medication_id TEXT NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    recorded_at TEXT NOT NULL,
    text TEXT NOT NULL,
    severity INTEGER NOT NULL CHECK (severity BETWEEN 1 AND 5)
  )
  ''',
  'CREATE INDEX medication_observations_med_idx ON medication_observations(medication_id, recorded_at)',
  '''
  CREATE TABLE safety_pack (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    schema_version INTEGER NOT NULL DEFAULT 1 CHECK (schema_version IN (1, 2)),
    professional_version TEXT NOT NULL,
    evidence_date TEXT NOT NULL,
    expires_at TEXT NOT NULL,
    license TEXT NOT NULL,
    installed_at TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE safety_rules (
    id TEXT PRIMARY KEY,
    ingredient_a TEXT NOT NULL,
    ingredient_b TEXT NOT NULL,
    severity TEXT NOT NULL,
    problem TEXT NOT NULL,
    action TEXT NOT NULL,
    evidence_quality TEXT NOT NULL,
    source TEXT NOT NULL,
    reviewed_at TEXT NOT NULL,
    minimum_spacing_hours REAL,
    minimum_match_count INTEGER
  )
  ''',
];

const _v3Tables = <String>[
  '''
  CREATE TABLE lab_results (
    id TEXT PRIMARY KEY,
    test_name TEXT NOT NULL,
    value REAL NOT NULL,
    unit TEXT NOT NULL,
    collected_at TEXT NOT NULL,
    source TEXT NOT NULL,
    reference_minimum REAL,
    reference_maximum REAL,
    created_at TEXT NOT NULL
  )
  ''',
  'CREATE INDEX lab_results_test_time_idx ON lab_results(test_name, collected_at)',
];

const _v6Tables = <String>[
  '''
  CREATE TABLE water_entries (
    id TEXT PRIMARY KEY,
    recorded_at TEXT NOT NULL,
    amount_ml INTEGER NOT NULL CHECK (amount_ml BETWEEN 1 AND 5000),
    created_at TEXT NOT NULL
  )
  ''',
  'CREATE INDEX water_entries_recorded_at_idx ON water_entries(recorded_at)',
];

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
