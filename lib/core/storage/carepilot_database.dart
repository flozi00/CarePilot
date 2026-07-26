import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../domain/medication_entry_validation.dart';
import '../domain/models.dart';
import 'database_key_service.dart';
import 'food_snapshot_codec.dart';

enum StorageFailureStage {
  deviceKey('CAPI-STORAGE-KEY'),
  databasePath('CAPI-STORAGE-PATH'),
  databaseOpen('CAPI-STORAGE-OPEN'),
  encryptionCheck('CAPI-STORAGE-CIPHER');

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

  static const schemaVersion = 28;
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
            if (oldVersion < 17) {
              for (final statement in _v17Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 18) {
              for (final statement in _v18Tables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 19) {
              for (final statement in _v19QuickNutritionConsistencyMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 20) {
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'label_provenance',
                definition:
                    "TEXT CHECK (label_provenance IS NULL OR label_provenance = 'liveOcrProof')",
              );
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'label_proof_fingerprint',
                definition:
                    "TEXT CHECK (label_proof_fingerprint IS NULL OR (length(label_proof_fingerprint) = 64 AND label_proof_fingerprint NOT GLOB '*[^0-9a-f]*'))",
              );
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'label_profile_fingerprint',
                definition:
                    "TEXT CHECK (label_profile_fingerprint IS NULL OR (length(label_profile_fingerprint) = 64 AND label_profile_fingerprint NOT GLOB '*[^0-9a-f]*'))",
              );
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'label_matcher_version',
                definition:
                    'INTEGER CHECK (label_matcher_version IS NULL OR label_matcher_version BETWEEN 1 AND 999)',
              );
              for (final statement in _v20ShoppingGuardMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 21) {
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'product_provenance',
                definition:
                    "TEXT CHECK (product_provenance IS NULL OR product_provenance = 'currentCatalogReview')",
              );
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'product_review_fingerprint',
                definition:
                    "TEXT CHECK (product_review_fingerprint IS NULL OR (length(product_review_fingerprint) = 64 AND product_review_fingerprint NOT GLOB '*[^0-9a-f]*'))",
              );
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'product_profile_fingerprint',
                definition:
                    "TEXT CHECK (product_profile_fingerprint IS NULL OR (length(product_profile_fingerprint) = 64 AND product_profile_fingerprint NOT GLOB '*[^0-9a-f]*'))",
              );
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'product_matcher_version',
                definition:
                    'INTEGER CHECK (product_matcher_version IS NULL OR product_matcher_version BETWEEN 1 AND 999)',
              );
              for (final statement in _v21ShoppingGuardMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 22) {
              for (final statement in _v22ShoppingGuardMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 23) {
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'combined_capture_binding',
                definition:
                    "TEXT CHECK (combined_capture_binding IS NULL OR combined_capture_binding = 'userAttestedSamePackage')",
              );
              for (final statement in _v23ShoppingGuardMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 24) {
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'combined_capture_attestation_fingerprint',
                definition: '''TEXT CHECK (
                  combined_capture_attestation_fingerprint IS NULL OR (
                    length(combined_capture_attestation_fingerprint) = 64 AND
                    combined_capture_attestation_fingerprint NOT GLOB '*[^0-9a-f]*'
                  )
                )''',
              );
              for (final statement in _v24ShoppingGuardMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 25) {
              await _addColumnIfMissing(
                database,
                table: 'shopping_guard_scans',
                column: 'unsupported_eating_profile',
                definition:
                    'INTEGER NOT NULL DEFAULT 0 CHECK (unsupported_eating_profile IN (0, 1))',
              );
              for (final statement in _v25ShoppingGuardMigration) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 26) {
              for (final statement in _v26MedicationPersonalSearchTables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 27) {
              for (final statement in _v27CycleTrackingTables) {
                await database.execute(statement);
              }
            }
            if (oldVersion < 28) {
              await _addColumnIfMissing(
                database,
                table: 'cycle_entries',
                column: 'symptom_intensity',
                definition: 'INTEGER CHECK (symptom_intensity BETWEEN 1 AND 5)',
              );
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

final _schema = <String>[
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
  ..._v17Tables,
  ..._v18Tables,
  ..._v19QuickNutritionConsistencyTriggers,
  ..._v22ShoppingGuardTriggers,
  ..._v25ShoppingGuardTriggers,
  ..._v26MedicationPersonalSearchTables,
  ..._v27CycleTrackingTables,
];

const _v27CycleTrackingTables = <String>[
  '''
  CREATE TABLE cycle_entries (
    id TEXT PRIMARY KEY CHECK (length(id) BETWEEN 1 AND 160),
    local_date TEXT NOT NULL UNIQUE CHECK (length(local_date) = 10),
    flow TEXT NOT NULL CHECK (flow IN ('none', 'spotting', 'light', 'medium', 'heavy')),
    symptoms_json TEXT NOT NULL CHECK (length(symptoms_json) BETWEEN 2 AND 512),
    symptom_intensity INTEGER CHECK (symptom_intensity BETWEEN 1 AND 5),
    notes TEXT CHECK (notes IS NULL OR length(notes) BETWEEN 1 AND 500),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
  )
  ''',
  'CREATE INDEX cycle_entries_date_idx ON cycle_entries(local_date DESC)',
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

String _shoppingGuardScansTableSql(String tableName) =>
    '''
  CREATE TABLE $tableName (
    id TEXT PRIMARY KEY CHECK (length(id) BETWEEN 1 AND 160),
    barcode TEXT CHECK (barcode IS NULL OR length(barcode) BETWEEN 1 AND 64),
    product_id TEXT CHECK (product_id IS NULL OR length(product_id) BETWEEN 1 AND 160),
    product_name TEXT CHECK (product_name IS NULL OR length(product_name) BETWEEN 1 AND 200),
    verdict TEXT NOT NULL CHECK (verdict IN ('notConfigured', 'conflict', 'noListedAllergens', 'unclear')),
    basis TEXT NOT NULL CHECK (basis IN ('productData', 'labelText', 'crossCheckedProductAndLabel')),
    matched_terms_json TEXT NOT NULL CHECK (length(matched_terms_json) BETWEEN 2 AND 4096),
    label_text TEXT CHECK (label_text IS NULL OR length(label_text) BETWEEN 1 AND 4000),
    unsupported_eating_profile INTEGER NOT NULL DEFAULT 0 CHECK (
      unsupported_eating_profile IN (0, 1)
    ),
    label_provenance TEXT CHECK (label_provenance IS NULL OR label_provenance = 'liveOcrProof'),
    label_proof_fingerprint TEXT CHECK (
      label_proof_fingerprint IS NULL OR (
        length(label_proof_fingerprint) = 64 AND
        label_proof_fingerprint NOT GLOB '*[^0-9a-f]*'
      )
    ),
    label_profile_fingerprint TEXT CHECK (
      label_profile_fingerprint IS NULL OR (
        length(label_profile_fingerprint) = 64 AND
        label_profile_fingerprint NOT GLOB '*[^0-9a-f]*'
      )
    ),
    label_matcher_version INTEGER CHECK (
      label_matcher_version IS NULL OR
      label_matcher_version BETWEEN 1 AND 999
    ),
    product_provenance TEXT CHECK (
      product_provenance IS NULL OR product_provenance = 'currentCatalogReview'
    ),
    product_review_fingerprint TEXT CHECK (
      product_review_fingerprint IS NULL OR (
        length(product_review_fingerprint) = 64 AND
        product_review_fingerprint NOT GLOB '*[^0-9a-f]*'
      )
    ),
    product_profile_fingerprint TEXT CHECK (
      product_profile_fingerprint IS NULL OR (
        length(product_profile_fingerprint) = 64 AND
        product_profile_fingerprint NOT GLOB '*[^0-9a-f]*'
      )
    ),
    product_matcher_version INTEGER CHECK (
      product_matcher_version IS NULL OR
      product_matcher_version BETWEEN 1 AND 999
    ),
    combined_product_verdict TEXT CHECK (
      combined_product_verdict IS NULL OR
      combined_product_verdict IN ('notConfigured', 'conflict', 'noListedAllergens', 'unclear')
    ),
    combined_label_verdict TEXT CHECK (
      combined_label_verdict IS NULL OR
      combined_label_verdict IN ('notConfigured', 'conflict', 'noListedAllergens', 'unclear')
    ),
    combined_product_terms_json TEXT CHECK (
      combined_product_terms_json IS NULL OR
      length(combined_product_terms_json) BETWEEN 2 AND 2048
    ),
    combined_label_terms_json TEXT CHECK (
      combined_label_terms_json IS NULL OR
      length(combined_label_terms_json) BETWEEN 2 AND 2048
    ),
    combined_label_incompleteness_json TEXT CHECK (
      combined_label_incompleteness_json IS NULL OR
      length(combined_label_incompleteness_json) BETWEEN 2 AND 1024
    ),
    combined_provenance TEXT CHECK (
      combined_provenance IS NULL OR
      combined_provenance = 'transactionallyReScreened'
    ),
    combined_capture_binding TEXT CHECK (
      combined_capture_binding IS NULL OR
      combined_capture_binding = 'userAttestedSamePackage'
    ),
    combined_capture_attestation_fingerprint TEXT CHECK (
      combined_capture_attestation_fingerprint IS NULL OR (
        length(combined_capture_attestation_fingerprint) = 64 AND
        combined_capture_attestation_fingerprint NOT GLOB '*[^0-9a-f]*'
      )
    ),
    combined_review_fingerprint TEXT CHECK (
      combined_review_fingerprint IS NULL OR (
        length(combined_review_fingerprint) = 64 AND
        combined_review_fingerprint NOT GLOB '*[^0-9a-f]*'
      )
    ),
    scanned_at TEXT NOT NULL,
    created_at TEXT NOT NULL,
    CHECK (
      barcode IS NOT NULL OR product_id IS NOT NULL OR product_name IS NOT NULL OR label_text IS NOT NULL
    ),
    CHECK (
      (basis = 'productData' AND label_text IS NULL) OR
      (basis = 'labelText' AND label_text IS NOT NULL) OR
      (basis = 'crossCheckedProductAndLabel' AND
        barcode IS NOT NULL AND
        product_id IS NOT NULL AND
        product_name IS NOT NULL AND
        label_text IS NOT NULL)
    )
  )
  ''';

final _v10Tables = <String>[
  _shoppingGuardScansTableSql('shopping_guard_scans'),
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

/// Personal medication search rows are derived navigation data. They carry
/// only a displayed name and never a dose, schedule, identity, or safety
/// conclusion. The medication foreign key makes permanent plan deletion
/// remove its derived spelling aids in the same database operation.
const _v26MedicationPersonalSearchTables = <String>[
  '''
  CREATE TABLE medication_personal_search_terms (
    medication_id TEXT NOT NULL REFERENCES medications(id) ON DELETE CASCADE,
    name_kind TEXT NOT NULL CHECK (name_kind IN ('ingredient', 'supplement_product')),
    term_kind TEXT NOT NULL CHECK (term_kind IN ('name', 'token')),
    display_name TEXT NOT NULL CHECK (length(display_name) BETWEEN 1 AND 160),
    normalized_name TEXT NOT NULL CHECK (length(normalized_name) BETWEEN 1 AND 120),
    normalized_term TEXT NOT NULL CHECK (length(normalized_term) BETWEEN 1 AND 120),
    PRIMARY KEY (medication_id, name_kind, normalized_name, term_kind, normalized_term)
  )
  ''',
  'CREATE INDEX medication_personal_search_terms_lookup_idx ON medication_personal_search_terms(name_kind, normalized_term, term_kind, medication_id, normalized_name)',
];

/// Personal food names are navigation data only. They intentionally live
/// outside [foods] so they cannot change a product's nutrition, provenance,
/// or immutable meal snapshots.
const _v17Tables = <String>[
  '''
  CREATE TABLE food_user_aliases (
    food_id TEXT NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
    normalized_alias TEXT NOT NULL CHECK (length(normalized_alias) BETWEEN 2 AND 120),
    display_alias TEXT NOT NULL CHECK (length(display_alias) BETWEEN 2 AND 120),
    PRIMARY KEY (food_id, normalized_alias)
  )
  ''',
  'CREATE INDEX food_user_aliases_lookup_idx ON food_user_aliases(normalized_alias, food_id)',
];

/// A quick nutrition entry stores only totals explicitly known by the person.
/// It is a distinct meal mode: it never invents a Food row and SQLite rejects
/// mixing it with itemized meal rows for the same meal.
const _v18Tables = <String>[
  '''
  CREATE TABLE quick_nutrition_entries (
    meal_id TEXT PRIMARY KEY REFERENCES meals(id) ON DELETE CASCADE,
    energy_kcal REAL CHECK (energy_kcal IS NULL OR (energy_kcal >= 0 AND energy_kcal <= 20000)),
    protein_g REAL CHECK (protein_g IS NULL OR (protein_g >= 0 AND protein_g <= 5000)),
    carbs_g REAL CHECK (carbs_g IS NULL OR (carbs_g >= 0 AND carbs_g <= 5000)),
    fat_g REAL CHECK (fat_g IS NULL OR (fat_g >= 0 AND fat_g <= 5000)),
    CHECK (
      COALESCE(energy_kcal, 0) > 0 OR
      COALESCE(protein_g, 0) > 0 OR
      COALESCE(carbs_g, 0) > 0 OR
      COALESCE(fat_g, 0) > 0
    )
  )
  ''',
  '''
  CREATE TRIGGER meal_items_reject_quick_nutrition_insert
  BEFORE INSERT ON meal_items
  WHEN EXISTS (
    SELECT 1 FROM quick_nutrition_entries
    WHERE meal_id = NEW.meal_id
  )
  BEGIN
    SELECT RAISE(ABORT, 'A meal cannot contain food items and quick nutrition totals');
  END
  ''',
  '''
  CREATE TRIGGER meal_items_reject_quick_nutrition_update
  BEFORE UPDATE OF meal_id ON meal_items
  WHEN EXISTS (
    SELECT 1 FROM quick_nutrition_entries
    WHERE meal_id = NEW.meal_id
  )
  BEGIN
    SELECT RAISE(ABORT, 'A meal cannot contain food items and quick nutrition totals');
  END
  ''',
  '''
  CREATE TRIGGER quick_nutrition_reject_meal_items_insert
  BEFORE INSERT ON quick_nutrition_entries
  WHEN EXISTS (
    SELECT 1 FROM meal_items WHERE meal_id = NEW.meal_id
  )
  BEGIN
    SELECT RAISE(ABORT, 'A meal cannot contain food items and quick nutrition totals');
  END
  ''',
  '''
  CREATE TRIGGER quick_nutrition_reject_meal_items_update
  BEFORE UPDATE OF meal_id ON quick_nutrition_entries
  WHEN EXISTS (
    SELECT 1 FROM meal_items WHERE meal_id = NEW.meal_id
  )
  BEGIN
    SELECT RAISE(ABORT, 'A meal cannot contain food items and quick nutrition totals');
  END
  ''',
];

/// Version 19 adds a deliberately conservative integrity guard for entries
/// that have both calories and known protein/fat totals. Existing version-18
/// rows may predate that guard. When one is materially contradictory, retain
/// its known macros and represent only its calorie total as unknown rather
/// than inventing a replacement number or making the historical meal unreadable.
const _v19QuickNutritionConsistencyMigration = <String>[
  '''
  UPDATE quick_nutrition_entries
  SET energy_kcal = NULL
  WHERE energy_kcal IS NOT NULL
    AND (
      COALESCE(protein_g, 0) * 4.0 +
      COALESCE(fat_g, 0) * 9.0
    ) > 0
    AND energy_kcal + MAX(
      25.0,
      0.20 * (
        COALESCE(protein_g, 0) * 4.0 +
        COALESCE(fat_g, 0) * 9.0
      )
    ) < (
      COALESCE(protein_g, 0) * 4.0 +
      COALESCE(fat_g, 0) * 9.0
    )
  ''',
  ..._v19QuickNutritionConsistencyTriggers,
];

/// This mirrors [QuickNutritionEntry.hasGrossEnergyMacroMismatch]. It is
/// intentionally one-sided: extra energy may come from alcohol or omitted
/// nutrients, and carbohydrates can include low-energy fibre or polyols.
const _v19QuickNutritionConsistencyTriggers = <String>[
  '''
  CREATE TRIGGER quick_nutrition_reject_gross_energy_macro_mismatch_insert
  BEFORE INSERT ON quick_nutrition_entries
  WHEN NEW.energy_kcal IS NOT NULL
    AND (
      COALESCE(NEW.protein_g, 0) * 4.0 +
      COALESCE(NEW.fat_g, 0) * 9.0
    ) > 0
    AND NEW.energy_kcal + MAX(
      25.0,
      0.20 * (
        COALESCE(NEW.protein_g, 0) * 4.0 +
        COALESCE(NEW.fat_g, 0) * 9.0
      )
    ) < (
      COALESCE(NEW.protein_g, 0) * 4.0 +
      COALESCE(NEW.fat_g, 0) * 9.0
    )
  BEGIN
    SELECT RAISE(ABORT, 'Quick nutrition energy is materially below the known protein and fat totals');
  END
  ''',
  '''
  CREATE TRIGGER quick_nutrition_reject_gross_energy_macro_mismatch_update
  BEFORE UPDATE OF energy_kcal, protein_g, carbs_g, fat_g
  ON quick_nutrition_entries
  WHEN NEW.energy_kcal IS NOT NULL
    AND (
      COALESCE(NEW.protein_g, 0) * 4.0 +
      COALESCE(NEW.fat_g, 0) * 9.0
    ) > 0
    AND NEW.energy_kcal + MAX(
      25.0,
      0.20 * (
        COALESCE(NEW.protein_g, 0) * 4.0 +
        COALESCE(NEW.fat_g, 0) * 9.0
      )
    ) < (
      COALESCE(NEW.protein_g, 0) * 4.0 +
      COALESCE(NEW.fat_g, 0) * 9.0
    )
  BEGIN
    SELECT RAISE(ABORT, 'Quick nutrition energy is materially below the known protein and fat totals');
  END
  ''',
];

/// Version 20 makes a label-text all-clear a provenance-bearing historical
/// record. Older releases could save a caller-provided green label verdict
/// with no live-session proof, so downgrade those entries rather than retain a
/// claim that can no longer be verified. Product reviews receive the analogous
/// current-catalog boundary in version 21.
const _v20ShoppingGuardMigration = <String>[
  '''
  UPDATE shopping_guard_scans
  SET verdict = 'unclear',
      matched_terms_json = '[]',
      label_provenance = NULL,
      label_proof_fingerprint = NULL,
      label_profile_fingerprint = NULL,
      label_matcher_version = NULL
  WHERE basis = 'labelText'
    AND verdict = 'noListedAllergens'
  ''',
  ..._v20ShoppingGuardTriggers,
];

/// SQLite is the final storage boundary too: direct inserts cannot label a
/// static or legacy OCR string green merely by setting one provenance field.
const _v20ShoppingGuardTriggers = <String>[
  '''
  CREATE TRIGGER shopping_guard_scans_validate_label_provenance_insert
  BEFORE INSERT ON shopping_guard_scans
  WHEN
    (NEW.basis = 'productData' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict = 'noListedAllergens' AND NOT (
      NEW.label_provenance IS 'liveOcrProof' AND
      NEW.label_proof_fingerprint IS NOT NULL AND
      length(NEW.label_proof_fingerprint) = 64 AND
      NEW.label_proof_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_profile_fingerprint IS NOT NULL AND
      length(NEW.label_profile_fingerprint) = 64 AND
      NEW.label_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_matcher_version IS NOT NULL AND
      NEW.label_matcher_version BETWEEN 1 AND 999 AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict != 'noListedAllergens' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL
    ))
  BEGIN
    SELECT RAISE(ABORT, 'A label all-clear requires verified live OCR provenance');
  END
  ''',
  '''
  CREATE TRIGGER shopping_guard_scans_validate_label_provenance_update
  BEFORE UPDATE OF basis, verdict, matched_terms_json, label_provenance,
                   label_proof_fingerprint, label_profile_fingerprint,
                   label_matcher_version ON shopping_guard_scans
  WHEN
    (NEW.basis = 'productData' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict = 'noListedAllergens' AND NOT (
      NEW.label_provenance IS 'liveOcrProof' AND
      NEW.label_proof_fingerprint IS NOT NULL AND
      length(NEW.label_proof_fingerprint) = 64 AND
      NEW.label_proof_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_profile_fingerprint IS NOT NULL AND
      length(NEW.label_profile_fingerprint) = 64 AND
      NEW.label_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_matcher_version IS NOT NULL AND
      NEW.label_matcher_version BETWEEN 1 AND 999 AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict != 'noListedAllergens' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL
    ))
  BEGIN
    SELECT RAISE(ABORT, 'A label all-clear requires verified live OCR provenance');
  END
  ''',
];

/// Version 21 applies the same current-review boundary to product-data
/// all-clears. Earlier product greens did not retain a catalog/profile review
/// fingerprint, so they are downgraded rather than presented as verified.
const _v21ShoppingGuardMigration = <String>[
  '''
  UPDATE shopping_guard_scans
  SET verdict = 'unclear',
      matched_terms_json = '[]',
      product_provenance = NULL,
      product_review_fingerprint = NULL,
      product_profile_fingerprint = NULL,
      product_matcher_version = NULL
  WHERE basis = 'productData'
    AND verdict = 'noListedAllergens'
  ''',
  // Recreate v20's triggers with null-safe predicates. SQLite `=` yields
  // NULL for a missing provenance value, which a trigger WHEN clause would
  // otherwise treat as false instead of rejecting a forged all-clear.
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_label_provenance_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_label_provenance_update',
  ..._v20ShoppingGuardTriggers,
  ..._v21ShoppingGuardTriggers,
];

/// Product-data all-clears must carry a current-catalog review marker. The
/// repository creates that marker only after it has bound the barcode and
/// catalog row and re-screened the profile in one transaction.
const _v21ShoppingGuardTriggers = <String>[
  '''
  CREATE TRIGGER shopping_guard_scans_validate_product_provenance_insert
  BEFORE INSERT ON shopping_guard_scans
  WHEN
    (NEW.basis = 'labelText' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict = 'noListedAllergens' AND NOT (
      NEW.product_provenance IS 'currentCatalogReview' AND
      NEW.product_review_fingerprint IS NOT NULL AND
      length(NEW.product_review_fingerprint) = 64 AND
      NEW.product_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_profile_fingerprint IS NOT NULL AND
      length(NEW.product_profile_fingerprint) = 64 AND
      NEW.product_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_matcher_version IS NOT NULL AND
      NEW.product_matcher_version BETWEEN 1 AND 999 AND
      NEW.barcode IS NOT NULL AND
      NEW.product_id IS NOT NULL AND
      NEW.product_name IS NOT NULL AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict != 'noListedAllergens' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL
    ))
  BEGIN
    SELECT RAISE(ABORT, 'A product all-clear requires a current catalog review');
  END
  ''',
  '''
  CREATE TRIGGER shopping_guard_scans_validate_product_provenance_update
  BEFORE UPDATE OF basis, verdict, barcode, product_id, product_name,
                   matched_terms_json, product_provenance,
                   product_review_fingerprint, product_profile_fingerprint,
                   product_matcher_version ON shopping_guard_scans
  WHEN
    (NEW.basis = 'labelText' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict = 'noListedAllergens' AND NOT (
      NEW.product_provenance IS 'currentCatalogReview' AND
      NEW.product_review_fingerprint IS NOT NULL AND
      length(NEW.product_review_fingerprint) = 64 AND
      NEW.product_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_profile_fingerprint IS NOT NULL AND
      length(NEW.product_profile_fingerprint) = 64 AND
      NEW.product_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_matcher_version IS NOT NULL AND
      NEW.product_matcher_version BETWEEN 1 AND 999 AND
      NEW.barcode IS NOT NULL AND
      NEW.product_id IS NOT NULL AND
      NEW.product_name IS NOT NULL AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict != 'noListedAllergens' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL
    ))
  BEGIN
    SELECT RAISE(ABORT, 'A product all-clear requires a current catalog review');
  END
  ''',
];

/// Version 22 adds a single, repository-owned cross-check record. SQLite
/// cannot widen the old `basis` CHECK in place, so rebuild the bounded history
/// table after the version 20/21 columns are present. Existing rows retain
/// their historical values; only the new source-evidence fields start null.
final _v22ShoppingGuardMigration = <String>[
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_label_provenance_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_label_provenance_update',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_product_provenance_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_product_provenance_update',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_cross_checked_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_cross_checked_update',
  _shoppingGuardScansTableSql('shopping_guard_scans_v22'),
  '''
  INSERT INTO shopping_guard_scans_v22 (
    id, barcode, product_id, product_name, verdict, basis,
    matched_terms_json, label_text,
    label_provenance, label_proof_fingerprint, label_profile_fingerprint,
    label_matcher_version,
    product_provenance, product_review_fingerprint,
    product_profile_fingerprint, product_matcher_version,
    combined_product_verdict, combined_label_verdict,
    combined_product_terms_json, combined_label_terms_json,
    combined_label_incompleteness_json, combined_provenance,
    combined_capture_binding, combined_capture_attestation_fingerprint,
    combined_review_fingerprint, scanned_at,
    created_at
  )
  SELECT
    id, barcode, product_id, product_name, verdict, basis,
    matched_terms_json, label_text,
    label_provenance, label_proof_fingerprint, label_profile_fingerprint,
    label_matcher_version,
    product_provenance, product_review_fingerprint,
    product_profile_fingerprint, product_matcher_version,
    NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, scanned_at, created_at
  FROM shopping_guard_scans
  ''',
  'DROP TABLE shopping_guard_scans',
  'ALTER TABLE shopping_guard_scans_v22 RENAME TO shopping_guard_scans',
  'CREATE INDEX shopping_guard_scans_time_idx ON shopping_guard_scans(scanned_at DESC)',
  'CREATE INDEX shopping_guard_scans_barcode_idx ON shopping_guard_scans(barcode)',
  ..._v22ShoppingGuardTriggers,
];

/// Version 23 records the explicit same-package attestation needed when a
/// barcode-product review keeps a green label source. Earlier combined rows
/// cannot establish that relationship, so every prior green source is
/// conservatively downgraded before version 24 installs the strengthened
/// provenance trigger.
final _v23ShoppingGuardMigration = <String>[
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_cross_checked_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_cross_checked_update',
  '''
  UPDATE shopping_guard_scans
  SET
    verdict = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' OR
           combined_label_verdict IS 'noListedAllergens'
        THEN 'unclear'
      ELSE verdict
    END,
    combined_product_verdict = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN 'unclear'
      ELSE combined_product_verdict
    END,
    combined_label_verdict = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN 'unclear'
      ELSE combined_label_verdict
    END,
    combined_label_incompleteness_json = CASE
      WHEN combined_label_verdict IS 'noListedAllergens'
        THEN '["nonPortableCaptureAttestation"]'
      ELSE combined_label_incompleteness_json
    END,
    label_provenance = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_provenance
    END,
    label_proof_fingerprint = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_proof_fingerprint
    END,
    label_profile_fingerprint = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_profile_fingerprint
    END,
    label_matcher_version = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_matcher_version
    END,
    product_provenance = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_provenance
    END,
    product_review_fingerprint = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_review_fingerprint
    END,
    product_profile_fingerprint = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_profile_fingerprint
    END,
    product_matcher_version = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_matcher_version
    END,
    combined_provenance = NULL,
    combined_capture_binding = NULL,
    combined_review_fingerprint = NULL
  WHERE basis = 'crossCheckedProductAndLabel'
  ''',
  // Version 24 immediately adds the proof-bound attestation column and then
  // installs the current triggers. Recreating them here would make a v22
  // upgrade reference that column before it exists.
];

/// Version 24 makes the same-package confirmation an opaque capability bound
/// to the exact live proof, barcode, and visible label. Earlier combined
/// records have no such capability fingerprint, so historical green sources
/// are conservatively downgraded before the strengthened guards are installed.
final _v24ShoppingGuardMigration = <String>[
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_cross_checked_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_cross_checked_update',
  '''
  UPDATE shopping_guard_scans
  SET
    verdict = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' OR
           combined_label_verdict IS 'noListedAllergens'
        THEN 'unclear'
      ELSE verdict
    END,
    combined_product_verdict = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN 'unclear'
      ELSE combined_product_verdict
    END,
    combined_label_verdict = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN 'unclear'
      ELSE combined_label_verdict
    END,
    combined_label_incompleteness_json = CASE
      WHEN combined_label_verdict IS 'noListedAllergens'
        THEN '["nonPortableCaptureAttestation"]'
      ELSE combined_label_incompleteness_json
    END,
    label_provenance = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_provenance
    END,
    label_proof_fingerprint = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_proof_fingerprint
    END,
    label_profile_fingerprint = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_profile_fingerprint
    END,
    label_matcher_version = CASE
      WHEN combined_label_verdict IS 'noListedAllergens' THEN NULL
      ELSE label_matcher_version
    END,
    product_provenance = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_provenance
    END,
    product_review_fingerprint = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_review_fingerprint
    END,
    product_profile_fingerprint = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_profile_fingerprint
    END,
    product_matcher_version = CASE
      WHEN combined_product_verdict IS 'noListedAllergens' THEN NULL
      ELSE product_matcher_version
    END,
    combined_provenance = NULL,
    combined_capture_binding = NULL,
    combined_capture_attestation_fingerprint = NULL,
    combined_review_fingerprint = NULL
  WHERE basis = 'crossCheckedProductAndLabel'
  ''',
  ..._v22ShoppingGuardTriggers,
];

/// Version 25 preserves the non-identifying reason that an otherwise yellow
/// review could not assess the saved eating profile. Earlier history has no
/// reliable way to infer that reason, so its new column defaults to false.
const _v25ShoppingGuardMigration = <String>[
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_unsupported_eating_profile_insert',
  'DROP TRIGGER IF EXISTS shopping_guard_scans_validate_unsupported_eating_profile_update',
  ..._v25ShoppingGuardTriggers,
];

/// An unsupported profile can coexist with a concrete allergen conflict, but
/// it must never be attached to a green or unconfigured historical verdict.
const _v25ShoppingGuardTriggers = <String>[
  '''
  CREATE TRIGGER shopping_guard_scans_validate_unsupported_eating_profile_insert
  BEFORE INSERT ON shopping_guard_scans
  WHEN (NEW.unsupported_eating_profile IS NOT 0
    AND NEW.unsupported_eating_profile IS NOT 1)
    OR (NEW.unsupported_eating_profile IS 1 AND
        NEW.verdict IS NOT 'unclear' AND
        NEW.verdict IS NOT 'conflict')
  BEGIN
    SELECT RAISE(ABORT, 'Unsupported eating profile requires an unresolved Shopping Guard verdict');
  END
  ''',
  '''
  CREATE TRIGGER shopping_guard_scans_validate_unsupported_eating_profile_update
  BEFORE UPDATE OF unsupported_eating_profile, verdict ON shopping_guard_scans
  WHEN (NEW.unsupported_eating_profile IS NOT 0
    AND NEW.unsupported_eating_profile IS NOT 1)
    OR (NEW.unsupported_eating_profile IS 1 AND
        NEW.verdict IS NOT 'unclear' AND
        NEW.verdict IS NOT 'conflict')
  BEGIN
    SELECT RAISE(ABORT, 'Unsupported eating profile requires an unresolved Shopping Guard verdict');
  END
  ''',
];

/// Version 22 introduced source provenance; version 24 extends these guards
/// with a proof-, barcode-, and text-bound same-package attestation for every
/// green label source in a combined review.
const _v22ShoppingGuardTriggers = <String>[
  '''
  CREATE TRIGGER shopping_guard_scans_validate_cross_checked_insert
  BEFORE INSERT ON shopping_guard_scans
  WHEN
    (NEW.basis = 'productData' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL OR
      NEW.combined_product_verdict IS NOT NULL OR
      NEW.combined_label_verdict IS NOT NULL OR
      NEW.combined_product_terms_json IS NOT NULL OR
      NEW.combined_label_terms_json IS NOT NULL OR
      NEW.combined_label_incompleteness_json IS NOT NULL OR
      NEW.combined_provenance IS NOT NULL OR
      NEW.combined_capture_binding IS NOT NULL OR
      NEW.combined_capture_attestation_fingerprint IS NOT NULL OR
      NEW.combined_review_fingerprint IS NOT NULL
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict IS 'noListedAllergens' AND NOT (
      NEW.product_provenance IS 'currentCatalogReview' AND
      NEW.product_review_fingerprint IS NOT NULL AND
      length(NEW.product_review_fingerprint) = 64 AND
      NEW.product_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_profile_fingerprint IS NOT NULL AND
      length(NEW.product_profile_fingerprint) = 64 AND
      NEW.product_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_matcher_version IS NOT NULL AND
      NEW.product_matcher_version BETWEEN 1 AND 999 AND
      NEW.barcode IS NOT NULL AND
      NEW.product_id IS NOT NULL AND
      NEW.product_name IS NOT NULL AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict IS NOT 'noListedAllergens' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'labelText' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL OR
      NEW.combined_product_verdict IS NOT NULL OR
      NEW.combined_label_verdict IS NOT NULL OR
      NEW.combined_product_terms_json IS NOT NULL OR
      NEW.combined_label_terms_json IS NOT NULL OR
      NEW.combined_label_incompleteness_json IS NOT NULL OR
      NEW.combined_provenance IS NOT NULL OR
      NEW.combined_capture_binding IS NOT NULL OR
      NEW.combined_capture_attestation_fingerprint IS NOT NULL OR
      NEW.combined_review_fingerprint IS NOT NULL
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict IS 'noListedAllergens' AND NOT (
      NEW.label_provenance IS 'liveOcrProof' AND
      NEW.label_proof_fingerprint IS NOT NULL AND
      length(NEW.label_proof_fingerprint) = 64 AND
      NEW.label_proof_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_profile_fingerprint IS NOT NULL AND
      length(NEW.label_profile_fingerprint) = 64 AND
      NEW.label_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_matcher_version IS NOT NULL AND
      NEW.label_matcher_version BETWEEN 1 AND 999 AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict IS NOT 'noListedAllergens' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'crossCheckedProductAndLabel' AND NOT (
      NEW.barcode IS NOT NULL AND
      NEW.product_id IS NOT NULL AND
      NEW.product_name IS NOT NULL AND
      NEW.label_text IS NOT NULL AND
      NEW.combined_product_verdict IS NOT NULL AND
      NEW.combined_label_verdict IS NOT NULL AND
      NEW.combined_product_terms_json IS NOT NULL AND
      NEW.combined_label_terms_json IS NOT NULL AND
      NEW.combined_label_incompleteness_json IS NOT NULL AND
      (
        (NEW.combined_product_verdict IS NEW.combined_label_verdict AND
          NEW.verdict IS NEW.combined_product_verdict) OR
        (NEW.combined_product_verdict IS NOT NEW.combined_label_verdict AND
          NEW.verdict IS 'unclear')
      ) AND
      (
        NEW.combined_label_verdict IS NOT 'noListedAllergens' OR (
          NEW.label_provenance IS 'liveOcrProof' AND
          NEW.label_proof_fingerprint IS NOT NULL AND
          length(NEW.label_proof_fingerprint) = 64 AND
          NEW.label_proof_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.label_profile_fingerprint IS NOT NULL AND
          length(NEW.label_profile_fingerprint) = 64 AND
          NEW.label_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.label_matcher_version IS NOT NULL AND
          NEW.label_matcher_version BETWEEN 1 AND 999 AND
          NEW.combined_capture_binding IS 'userAttestedSamePackage' AND
          NEW.combined_capture_attestation_fingerprint IS NOT NULL AND
          length(NEW.combined_capture_attestation_fingerprint) = 64 AND
          NEW.combined_capture_attestation_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.combined_label_terms_json = '[]' AND
          NEW.combined_label_incompleteness_json = '[]'
        )
      ) AND
      (
        NEW.combined_label_verdict IS 'noListedAllergens' OR (
          NEW.label_provenance IS NULL AND
          NEW.label_proof_fingerprint IS NULL AND
          NEW.label_profile_fingerprint IS NULL AND
          NEW.label_matcher_version IS NULL AND
          NEW.combined_capture_binding IS NULL AND
          NEW.combined_capture_attestation_fingerprint IS NULL
        )
      ) AND
      (
        NEW.combined_product_verdict IS NOT 'noListedAllergens' OR (
          NEW.product_provenance IS 'currentCatalogReview' AND
          NEW.product_review_fingerprint IS NOT NULL AND
          length(NEW.product_review_fingerprint) = 64 AND
          NEW.product_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.product_profile_fingerprint IS NOT NULL AND
          length(NEW.product_profile_fingerprint) = 64 AND
          NEW.product_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.product_matcher_version IS NOT NULL AND
          NEW.product_matcher_version BETWEEN 1 AND 999 AND
          NEW.combined_product_terms_json = '[]'
        )
      ) AND
      (
        NEW.combined_product_verdict IS 'noListedAllergens' OR (
          NEW.product_provenance IS NULL AND
          NEW.product_review_fingerprint IS NULL AND
          NEW.product_profile_fingerprint IS NULL AND
          NEW.product_matcher_version IS NULL
        )
      ) AND
      (
        (NEW.combined_product_verdict IS NOT 'noListedAllergens' AND
          NEW.combined_label_verdict IS NOT 'noListedAllergens') OR
        (NEW.combined_provenance IS 'transactionallyReScreened' AND
          NEW.combined_review_fingerprint IS NOT NULL AND
          length(NEW.combined_review_fingerprint) = 64 AND
          NEW.combined_review_fingerprint NOT GLOB '*[^0-9a-f]*')
      ) AND
      (
        NEW.verdict IS NOT 'noListedAllergens' OR (
          NEW.combined_product_verdict IS 'noListedAllergens' AND
          NEW.combined_label_verdict IS 'noListedAllergens' AND
          NEW.combined_provenance IS 'transactionallyReScreened' AND
          NEW.combined_capture_binding IS 'userAttestedSamePackage' AND
          NEW.combined_capture_attestation_fingerprint IS NOT NULL AND
          length(NEW.combined_capture_attestation_fingerprint) = 64 AND
          NEW.combined_capture_attestation_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.combined_review_fingerprint IS NOT NULL AND
          length(NEW.combined_review_fingerprint) = 64 AND
          NEW.combined_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.matched_terms_json = '[]'
        )
      ) AND
      (
        NEW.verdict IS 'noListedAllergens' OR
        (NEW.combined_provenance IS NULL AND
          NEW.combined_review_fingerprint IS NULL) OR
        (NEW.combined_provenance IS 'transactionallyReScreened' AND
          NEW.combined_review_fingerprint IS NOT NULL AND
          length(NEW.combined_review_fingerprint) = 64 AND
          NEW.combined_review_fingerprint NOT GLOB '*[^0-9a-f]*')
      )
    ))
  BEGIN
    SELECT RAISE(ABORT, 'Invalid Shopping Guard provenance or cross-check');
  END
  ''',
  '''
  CREATE TRIGGER shopping_guard_scans_validate_cross_checked_update
  BEFORE UPDATE ON shopping_guard_scans
  WHEN
    (NEW.basis = 'productData' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL OR
      NEW.combined_product_verdict IS NOT NULL OR
      NEW.combined_label_verdict IS NOT NULL OR
      NEW.combined_product_terms_json IS NOT NULL OR
      NEW.combined_label_terms_json IS NOT NULL OR
      NEW.combined_label_incompleteness_json IS NOT NULL OR
      NEW.combined_provenance IS NOT NULL OR
      NEW.combined_capture_binding IS NOT NULL OR
      NEW.combined_capture_attestation_fingerprint IS NOT NULL OR
      NEW.combined_review_fingerprint IS NOT NULL
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict IS 'noListedAllergens' AND NOT (
      NEW.product_provenance IS 'currentCatalogReview' AND
      NEW.product_review_fingerprint IS NOT NULL AND
      length(NEW.product_review_fingerprint) = 64 AND
      NEW.product_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_profile_fingerprint IS NOT NULL AND
      length(NEW.product_profile_fingerprint) = 64 AND
      NEW.product_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.product_matcher_version IS NOT NULL AND
      NEW.product_matcher_version BETWEEN 1 AND 999 AND
      NEW.barcode IS NOT NULL AND
      NEW.product_id IS NOT NULL AND
      NEW.product_name IS NOT NULL AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'productData' AND NEW.verdict IS NOT 'noListedAllergens' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'labelText' AND (
      NEW.product_provenance IS NOT NULL OR
      NEW.product_review_fingerprint IS NOT NULL OR
      NEW.product_profile_fingerprint IS NOT NULL OR
      NEW.product_matcher_version IS NOT NULL OR
      NEW.combined_product_verdict IS NOT NULL OR
      NEW.combined_label_verdict IS NOT NULL OR
      NEW.combined_product_terms_json IS NOT NULL OR
      NEW.combined_label_terms_json IS NOT NULL OR
      NEW.combined_label_incompleteness_json IS NOT NULL OR
      NEW.combined_provenance IS NOT NULL OR
      NEW.combined_capture_binding IS NOT NULL OR
      NEW.combined_capture_attestation_fingerprint IS NOT NULL OR
      NEW.combined_review_fingerprint IS NOT NULL
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict IS 'noListedAllergens' AND NOT (
      NEW.label_provenance IS 'liveOcrProof' AND
      NEW.label_proof_fingerprint IS NOT NULL AND
      length(NEW.label_proof_fingerprint) = 64 AND
      NEW.label_proof_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_profile_fingerprint IS NOT NULL AND
      length(NEW.label_profile_fingerprint) = 64 AND
      NEW.label_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
      NEW.label_matcher_version IS NOT NULL AND
      NEW.label_matcher_version BETWEEN 1 AND 999 AND
      NEW.matched_terms_json = '[]'
    ))
    OR
    (NEW.basis = 'labelText' AND NEW.verdict IS NOT 'noListedAllergens' AND (
      NEW.label_provenance IS NOT NULL OR
      NEW.label_proof_fingerprint IS NOT NULL OR
      NEW.label_profile_fingerprint IS NOT NULL OR
      NEW.label_matcher_version IS NOT NULL
    ))
    OR
    (NEW.basis = 'crossCheckedProductAndLabel' AND NOT (
      NEW.barcode IS NOT NULL AND
      NEW.product_id IS NOT NULL AND
      NEW.product_name IS NOT NULL AND
      NEW.label_text IS NOT NULL AND
      NEW.combined_product_verdict IS NOT NULL AND
      NEW.combined_label_verdict IS NOT NULL AND
      NEW.combined_product_terms_json IS NOT NULL AND
      NEW.combined_label_terms_json IS NOT NULL AND
      NEW.combined_label_incompleteness_json IS NOT NULL AND
      (
        (NEW.combined_product_verdict IS NEW.combined_label_verdict AND
          NEW.verdict IS NEW.combined_product_verdict) OR
        (NEW.combined_product_verdict IS NOT NEW.combined_label_verdict AND
          NEW.verdict IS 'unclear')
      ) AND
      (
        NEW.combined_label_verdict IS NOT 'noListedAllergens' OR (
          NEW.label_provenance IS 'liveOcrProof' AND
          NEW.label_proof_fingerprint IS NOT NULL AND
          length(NEW.label_proof_fingerprint) = 64 AND
          NEW.label_proof_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.label_profile_fingerprint IS NOT NULL AND
          length(NEW.label_profile_fingerprint) = 64 AND
          NEW.label_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.label_matcher_version IS NOT NULL AND
          NEW.label_matcher_version BETWEEN 1 AND 999 AND
          NEW.combined_capture_binding IS 'userAttestedSamePackage' AND
          NEW.combined_capture_attestation_fingerprint IS NOT NULL AND
          length(NEW.combined_capture_attestation_fingerprint) = 64 AND
          NEW.combined_capture_attestation_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.combined_label_terms_json = '[]' AND
          NEW.combined_label_incompleteness_json = '[]'
        )
      ) AND
      (
        NEW.combined_label_verdict IS 'noListedAllergens' OR (
          NEW.label_provenance IS NULL AND
          NEW.label_proof_fingerprint IS NULL AND
          NEW.label_profile_fingerprint IS NULL AND
          NEW.label_matcher_version IS NULL AND
          NEW.combined_capture_binding IS NULL AND
          NEW.combined_capture_attestation_fingerprint IS NULL
        )
      ) AND
      (
        NEW.combined_product_verdict IS NOT 'noListedAllergens' OR (
          NEW.product_provenance IS 'currentCatalogReview' AND
          NEW.product_review_fingerprint IS NOT NULL AND
          length(NEW.product_review_fingerprint) = 64 AND
          NEW.product_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.product_profile_fingerprint IS NOT NULL AND
          length(NEW.product_profile_fingerprint) = 64 AND
          NEW.product_profile_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.product_matcher_version IS NOT NULL AND
          NEW.product_matcher_version BETWEEN 1 AND 999 AND
          NEW.combined_product_terms_json = '[]'
        )
      ) AND
      (
        NEW.combined_product_verdict IS 'noListedAllergens' OR (
          NEW.product_provenance IS NULL AND
          NEW.product_review_fingerprint IS NULL AND
          NEW.product_profile_fingerprint IS NULL AND
          NEW.product_matcher_version IS NULL
        )
      ) AND
      (
        (NEW.combined_product_verdict IS NOT 'noListedAllergens' AND
          NEW.combined_label_verdict IS NOT 'noListedAllergens') OR
        (NEW.combined_provenance IS 'transactionallyReScreened' AND
          NEW.combined_review_fingerprint IS NOT NULL AND
          length(NEW.combined_review_fingerprint) = 64 AND
          NEW.combined_review_fingerprint NOT GLOB '*[^0-9a-f]*')
      ) AND
      (
        NEW.verdict IS NOT 'noListedAllergens' OR (
          NEW.combined_product_verdict IS 'noListedAllergens' AND
          NEW.combined_label_verdict IS 'noListedAllergens' AND
          NEW.combined_provenance IS 'transactionallyReScreened' AND
          NEW.combined_capture_binding IS 'userAttestedSamePackage' AND
          NEW.combined_capture_attestation_fingerprint IS NOT NULL AND
          length(NEW.combined_capture_attestation_fingerprint) = 64 AND
          NEW.combined_capture_attestation_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.combined_review_fingerprint IS NOT NULL AND
          length(NEW.combined_review_fingerprint) = 64 AND
          NEW.combined_review_fingerprint NOT GLOB '*[^0-9a-f]*' AND
          NEW.matched_terms_json = '[]'
        )
      ) AND
      (
        NEW.verdict IS 'noListedAllergens' OR
        (NEW.combined_provenance IS NULL AND
          NEW.combined_review_fingerprint IS NULL) OR
        (NEW.combined_provenance IS 'transactionallyReScreened' AND
          NEW.combined_review_fingerprint IS NOT NULL AND
          length(NEW.combined_review_fingerprint) = 64 AND
          NEW.combined_review_fingerprint NOT GLOB '*[^0-9a-f]*')
      )
    ))
  BEGIN
    SELECT RAISE(ABORT, 'Invalid Shopping Guard provenance or cross-check');
  END
  ''',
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
