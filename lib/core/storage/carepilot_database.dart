import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'database_key_service.dart';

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

  static const schemaVersion = 10;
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
    } on Object {
      try {
        await close();
      } on Object {
        // Preserve the original initialization failure.
      }
      rethrow;
    }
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
    grams REAL NOT NULL CHECK (grams > 0)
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
