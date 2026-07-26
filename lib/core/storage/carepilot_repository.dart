import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../catalog/catalog_search_models.dart';
import '../catalog/catalog_text.dart';
import '../catalog/bundled_bls_food_catalog.dart';
import '../catalog/bundled_food_catalog.dart';
import '../catalog/bundled_rxnorm_catalog.dart';
import '../catalog/food_catalog_source.dart';
import '../domain/cycle_tracking.dart';
import '../domain/food_allergen_metadata.dart';
import '../domain/food_safety_screening.dart';
import '../domain/label_completeness.dart';
import '../domain/medication_entry_validation.dart';
import '../domain/medication_supply_reminder.dart';
import '../domain/meal_entry_safety_review.dart';
import '../domain/models.dart';
import '../domain/quick_nutrition_review.dart';
import '../domain/safety_rule_validation.dart';
import '../domain/shopping_scan.dart';
import '../domain/substance_catalog.dart';
import '../security/backup_data_source.dart';
import '../security/backup_row_limits.dart';
import '../security/food_allergen_review_record_verifier.dart';
import '../time/local_calendar.dart';
import '../../features/nutrition/data/open_food_facts_text_search.dart';
import '../../features/nutrition/domain/live_label_ocr_consensus.dart';
import '../../features/nutrition/domain/shopping_guard_same_package_attestation.dart';
import 'carepilot_database.dart';
import 'food_snapshot_codec.dart';

typedef MealWrite = ({
  List<MealItem> items,
  DateTime eatenAt,
  String? label,
  MealSlot? slot,
});

typedef _MedicationPersonalSearchTerm = ({
  PersonalMedicationSearchKind kind,
  String termKind,
  String displayName,
  String normalizedName,
  String normalizedTerm,
});

typedef _PersonalMedicationNameCandidate = ({
  String normalizedName,
  String displayName,
  int rank,
  int activeRank,
  int planCount,
  DateTime latestCreatedAt,
});

/// The only signer for reviewed-food allergen sidecars. It is private to the
/// repository library and called only after an opaque Open Food Facts receipt
/// has been reserved for the exact unchanged food.
///
/// Keeping the signing operation here prevents a raw, complete-looking [Food]
/// or fake [DatabaseExecutor] from asking a public domain API to mint green
/// authority. The verifier deliberately lives separately in core security so
/// raw map hydration can still fail closed without importing this repository.
final class _ReviewedFoodAllergenAuthoritySigner {
  static const _signingKeyName =
      'carepilot.food-allergen-review-authority-key.v1';
  static const _macCharacterLength = 43;
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
      synchronizable: false,
      accountName: 'com.carepilot.mobile.food-allergen-review-authority',
    ),
  );
  static final _recordMac = DartHmac.sha256();
  static Future<SecretKey>? _deviceSigningKey;

  static Future<void> persist({
    required Transaction transaction,
    required Food food,
    required OpenFoodFactsReviewReceipt receipt,
  }) async {
    if (!receipt.isReservedFor(food) ||
        !food.allergenDataAvailable ||
        !FoodAllergenMetadata.canReportNoListedAllergens(
          source: food.source,
          version: food.allergenDataVersion,
          explicitlyReviewed: food.allergenDataExplicitlyReviewed,
          sourceArraysComplete: food.allergenDataSourceArraysComplete,
          barcode: food.barcode,
          reviewedProductGtin: food.reviewedProductGtin,
          allergenTags: food.allergenTags,
          traceTags: food.traceTags,
        )) {
      throw ArgumentError.value(
        food,
        'food',
        'reviewed food must have a reserved receipt and complete current '
            'allergen facts',
      );
    }
    final foodId = CatalogText.requireIdentifier(food.id, field: 'foodId');
    final nonce = _newNonce();
    final fingerprint = FoodAllergenReviewAuthority.reviewedFoodFingerprintFor(
      food,
    );
    final mac = await _recordMacFor(
      foodId: foodId,
      nonce: nonce,
      fingerprint: fingerprint,
    );
    await transaction.insert('settings', {
      'key': '${FoodAllergenReviewAuthority.settingKeyPrefix}$foodId',
      'value': jsonEncode({
        'version': FoodAllergenReviewRecordVerifier.recordVersion,
        'nonce': nonce,
        'fingerprint': fingerprint,
        'mac': mac,
      }),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<String> _recordMacFor({
    required String foodId,
    required String nonce,
    required String fingerprint,
  }) async {
    final mac = await _recordMac.calculateMac(
      utf8.encode(
        FoodAllergenReviewRecordVerifier.macPayload(
          foodId: foodId,
          nonce: nonce,
          fingerprint: fingerprint,
        ),
      ),
      secretKey: await _signingKey(),
    );
    final encoded = base64UrlEncode(mac.bytes).replaceAll('=', '');
    if (encoded.length != _macCharacterLength) {
      throw StateError('Unexpected reviewed-food authority MAC length');
    }
    return encoded;
  }

  static Future<SecretKey> _signingKey() async {
    final cached = _deviceSigningKey;
    if (cached != null) return cached;
    final loading = _readOrCreateSigningKey();
    _deviceSigningKey = loading;
    try {
      return await loading;
    } on Object {
      if (identical(_deviceSigningKey, loading)) {
        _deviceSigningKey = null;
      }
      rethrow;
    }
  }

  static Future<SecretKey> _readOrCreateSigningKey() async {
    final existing = await _secureStorage.read(key: _signingKeyName);
    if (existing != null && existing.isNotEmpty) {
      try {
        final bytes = base64Url.decode(existing);
        if (bytes.length == 32) return SecretKey(bytes);
      } on FormatException {
        // Replacing a corrupted device key invalidates all prior sidecars;
        // they then fail closed during verification.
      }
    }
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    await _secureStorage.write(
      key: _signingKeyName,
      value: base64UrlEncode(bytes),
    );
    return SecretKey(bytes);
  }

  static String _newNonce() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}

/// The complete prior state of one intake record, captured atomically before
/// that record is replaced. Keeping the original identity and timestamp lets
/// Undo restore the real historical record rather than creating a new one.
final class MedicationIntakePreviousEvent {
  const MedicationIntakePreviousEvent({
    required this.id,
    required this.status,
    required this.recordedAt,
  });

  final String id;
  final IntakeStatus status;
  final String recordedAt;
}

/// The durable result of replacing one intake record for a plan time.
///
/// [previousEvent] is read and replaced in the same database transaction, so
/// an Undo operation can restore the exact state that preceded the write.
final class MedicationIntakeWriteResult {
  const MedicationIntakeWriteResult({
    required this.eventId,
    required this.previousEvent,
  });

  final String eventId;
  final MedicationIntakePreviousEvent? previousEvent;
}

/// Signals that a medication save committed successfully but its subsequent
/// audit event could not be persisted. Callers must reconcile derived state
/// (notably reminders) from storage before surfacing the audit failure.
final class MedicationSaveCommittedAuditFailed implements Exception {
  const MedicationSaveCommittedAuditFailed(this.cause);

  final Object cause;

  @override
  String toString() => 'MedicationSaveCommittedAuditFailed($cause)';
}

class CarePilotRepository implements BackupDataSource {
  CarePilotRepository(this._database, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _clock = clock ?? DateTime.now;

  final CarePilotDatabase _database;
  final Uuid _uuid;
  final DateTime Function() _clock;
  Future<Map<String, List<String>>>? _bundledFoodAliasesById;

  Database get _db => _database.db;

  Future<void> initialize() async {
    await _database.open();
    final catalogChanged = await _seedFoodCatalog();
    await _invalidateLegacyOpenFoodFactsAllergenMetadata();
    await _rebuildFoodDerivedDataIfNeeded(force: catalogChanged);
    // After its one-time migration this is only an indexed settings lookup.
    await _migrateLegacyFoodFavorites();
    await _seedSubstanceCatalog();
    await _seedBundledRxNormCatalog();
    await _rebuildMedicationPersonalSearchTermsIfNeeded();
    await setSetting(
      'open_food_facts_enabled',
      await getSetting('open_food_facts_enabled') ?? 'false',
    );
    await setSetting(
      cycleTrackingEnabledSettingKey,
      await getSetting(cycleTrackingEnabledSettingKey) ?? 'false',
    );
    // Each free-text provider has a separate, off-by-default device-local
    // consent. These values are deliberately excluded from backups.
    for (final settingKey in _externalCatalogConsentSettingKeys) {
      await setSetting(settingKey, await getSetting(settingKey) ?? 'false');
    }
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
    _rejectPrivateFoodAllergenReviewSettingKey(key);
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
    _rejectPrivateFoodAllergenReviewSettingKey(key);
    await _db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSetting(String key) async {
    _rejectPrivateFoodAllergenReviewSettingKey(key);
    await _db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }

  void _rejectPrivateFoodAllergenReviewSettingKey(String key) {
    if (FoodAllergenReviewAuthority.isPrivateSettingKey(key)) {
      throw ArgumentError.value(
        key,
        'key',
        'food allergen review authority is repository-owned',
      );
    }
  }

  Future<List<Food>> listFoods({String? query}) async {
    // Keep this compatibility helper bounded. New UI should use searchFoods
    // directly so it can render match and preference information.
    return (await searchFoods(
      query ?? '',
      limit: 20,
    )).map((result) => result.food).toList(growable: false);
  }

  /// Resolves one active food together with its local, user-specific use
  /// metadata. This exact lookup lets capture flows retain an editable
  /// last-used amount without relying on a name-search ranking.
  Future<FoodSearchResult?> findFoodSearchResultById(String foodId) async {
    final id = CatalogText.requireIdentifier(foodId, field: 'foodId');
    final foodRows = await _db.query(
      'foods',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (foodRows.isEmpty) return null;

    final food = await _hydrateFoodAllergenReviewAuthority(
      _db,
      Food.fromMap(foodRows.first),
    );
    if (FoodCatalogSources.isRetiredBundledFood(food.source)) return null;

    final preferenceRows = await _db.query(
      'food_preferences',
      where: 'food_id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final preference = preferenceRows.isEmpty ? null : preferenceRows.first;
    return FoodSearchResult(
      food: food,
      match: FoodSearchMatch.browse,
      isFavorite: preference?['is_favorite'] == 1,
      lastUsedAt: _parseStoredDate(preference?['last_used_at']),
      useCount: (preference?['use_count'] as num?)?.toInt() ?? 0,
      lastAmount: (preference?['last_amount'] as num?)?.toDouble(),
    );
  }

  /// Resolves the current records for one submitted meal without materializing
  /// the catalog. Missing IDs are intentionally omitted so the caller can
  /// show an unavailable-product review and block persistence.
  Future<List<Food>> foodsByIds(Iterable<String> foodIds) async {
    final requestedIds = foodIds.toList(growable: false);
    if (requestedIds.length > _maximumMealItemsPerWrite) {
      throw ArgumentError.value(
        requestedIds,
        'foodIds',
        'cannot contain more than $_maximumMealItemsPerWrite meal items',
      );
    }

    final ids = <String>[];
    final seen = <String>{};
    for (final rawId in requestedIds) {
      final id = CatalogText.requireIdentifier(rawId, field: 'foodId');
      if (seen.add(id)) ids.add(id);
    }
    if (ids.isEmpty) return const [];

    // The placeholder count is bounded by the same 100-item invariant as a
    // persisted meal. IDs remain bound values; they never enter SQL text.
    final placeholders = List.filled(ids.length, '?').join(', ');
    final rows = await _db.query(
      'foods',
      where: "id IN ($placeholders) AND ${_activeFoodSourceWhere('source')}",
      whereArgs: [...ids, ...FoodCatalogSources.retiredBundledFoodSources],
    );
    final resolvedFoods = await Future.wait(
      rows.map(
        (row) async => (
          id: row['id'] as String,
          food: await _hydrateFoodAllergenReviewAuthority(
            _db,
            Food.fromMap(row),
          ),
        ),
      ),
    );
    final byId = {for (final item in resolvedFoods) item.id: item.food};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Future<Food?> findFoodByBarcode(String barcode) async {
    final normalizedBarcode = CatalogText.requireBarcode(barcode);
    if (normalizedBarcode == null) return null;
    final rows = await _db.query(
      'foods',
      where: "barcode = ? AND ${_activeFoodSourceWhere('source')}",
      whereArgs: [
        normalizedBarcode,
        ...FoodCatalogSources.retiredBundledFoodSources,
      ],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateFoodAllergenReviewAuthority(_db, Food.fromMap(rows.first));
  }

  Future<Food> _hydrateFoodAllergenReviewAuthority(
    DatabaseExecutor database,
    Food food,
  ) async {
    final authority =
        await FoodAllergenReviewAuthority.readFromDeviceLocalStorage(
          database,
          food,
        );
    return authority == null
        ? food
        : food.withVerifiedLocalAllergenReviewAuthority(authority);
  }

  /// Creates a food or explicitly updates the food with the same identifier.
  /// A barcode already owned by another food is never replaced implicitly.
  Future<void> saveFood(Food food) => _writeFood(food);

  /// Saves one exact candidate after the visible review flow supplies its
  /// opaque, one-shot receipt. A [Food] alone can never create the local
  /// all-clear authority record.
  ///
  /// The returned instance is reloaded through the repository so callers can
  /// safely use it immediately without carrying a raw pre-authority object.
  Future<Food> saveReviewedOpenFoodFactsFood(
    Food food,
    OpenFoodFactsReviewReceipt receipt,
  ) async {
    _validateFood(food);
    if (!receipt.reserveFor(food)) {
      throw ArgumentError.value(
        food,
        'food',
        'does not match an unused reviewed Open Food Facts candidate',
      );
    }
    try {
      await _writeFood(food, reviewedReceipt: receipt);
      receipt.commitReservation();
    } on Object {
      receipt.releaseReservation();
      rethrow;
    }
    final reloaded = await findFoodSearchResultById(food.id);
    if (reloaded == null) {
      throw StateError('Reviewed food was not available after saving');
    }
    return reloaded.food;
  }

  /// Updates an existing food after the caller has made an explicit edit
  /// choice. Use [saveFood] for a new food or an update by the same id.
  Future<void> updateFood(Food food) => _writeFood(food, requireExisting: true);

  Future<void> _writeFood(
    Food food, {
    bool requireExisting = false,
    OpenFoodFactsReviewReceipt? reviewedReceipt,
  }) async {
    _validateFood(food);
    if (reviewedReceipt != null &&
        (!food.allergenDataAvailable ||
            !FoodAllergenMetadata.canReportNoListedAllergens(
              source: food.source,
              version: food.allergenDataVersion,
              explicitlyReviewed: food.allergenDataExplicitlyReviewed,
              sourceArraysComplete: food.allergenDataSourceArraysComplete,
              barcode: food.barcode,
              reviewedProductGtin: food.reviewedProductGtin,
              allergenTags: food.allergenTags,
              traceTags: food.traceTags,
            ))) {
      throw ArgumentError.value(
        food,
        'food',
        'reviewed food must contain complete current allergen facts',
      );
    }
    // Persist reviewed source facts for future exact comparison, but never a
    // portable all-clear result. Authority is the separate private marker.
    final storedFood = food.withoutLocalAllergenReviewAuthority();
    final bundledAliasesByFoodId =
        FoodCatalogSources.isCurrentBundledFood(storedFood.source)
        ? await _bundledFoodAliases()
        : null;
    await _db.transaction((transaction) async {
      final existingById = await transaction.query(
        'foods',
        where: 'id = ?',
        whereArgs: [storedFood.id],
        limit: 1,
      );
      if (requireExisting && existingById.isEmpty) {
        throw StateError('Food does not exist and cannot be updated');
      }
      final barcode = CatalogText.requireBarcode(storedFood.barcode);
      if (barcode != null) {
        final existingBarcode = await transaction.query(
          'foods',
          where: 'barcode = ?',
          whereArgs: [barcode],
          limit: 1,
        );
        if (existingBarcode.isNotEmpty &&
            existingBarcode.first['id'] != storedFood.id) {
          final owner = Food.fromMap(existingBarcode.first);
          if (FoodCatalogSources.canReleaseBarcodeForCurrentReplacement(
            owner.source,
          )) {
            // SQLite's legacy global UNIQUE constraint on foods.barcode does
            // not permit an active replacement alongside its retired starter
            // row. Meal snapshots retain the original historical data, so
            // release only this retired routing value. Custom and third-party
            // data always retains its barcode and still yields a conflict.
            await transaction.update(
              'foods',
              {
                'barcode': null,
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              },
              where: 'id = ?',
              whereArgs: [owner.id],
            );
            await transaction.delete(
              'food_search_terms',
              where: 'food_id = ?',
              whereArgs: [owner.id],
            );
          } else {
            throw FoodBarcodeConflictException(
              barcode: barcode,
              existingFood: owner,
            );
          }
        }
      }
      if (existingById.isEmpty) {
        await transaction.insert('foods', storedFood.toMap());
      } else {
        await transaction.update(
          'foods',
          storedFood.toMap(),
          where: 'id = ?',
          whereArgs: [storedFood.id],
        );
      }
      await _replaceFoodSearchTerms(
        transaction,
        storedFood,
        bundledAliasesByFoodId: bundledAliasesByFoodId,
      );
      if (reviewedReceipt != null) {
        await _ReviewedFoodAllergenAuthoritySigner.persist(
          transaction: transaction,
          food: food,
          receipt: reviewedReceipt,
        );
      } else {
        await FoodAllergenReviewAuthority.removeForFood(
          transaction,
          storedFood.id,
        );
      }
    });
  }

  /// Lists a food's personal search names. These are local navigation data,
  /// not product facts, and are deliberately kept outside meal snapshots.
  Future<List<String>> listFoodUserAliases(String foodId) async {
    final id = CatalogText.requireIdentifier(foodId, field: 'foodId');
    return _db.transaction((transaction) async {
      await _activeFoodForUserAlias(transaction, id);
      final rows = await transaction.query(
        'food_user_aliases',
        columns: const ['food_id', 'normalized_alias', 'display_alias'],
        where: 'food_id = ?',
        whereArgs: [id],
        orderBy: 'display_alias COLLATE NOCASE, normalized_alias',
        limit: _maximumFoodUserAliasesPerFood + 1,
      );
      return _validatedFoodUserAliases(
        rows,
        foodId: id,
      ).map((alias) => alias.displayAlias).toList(growable: false);
    });
  }

  /// Adds one personal, on-device search name to an active food.
  ///
  /// The name is never a substitute for the food's canonical identity. It is
  /// stored separately and inserted into the derived search index only after
  /// the active food row has been verified in the same transaction.
  Future<void> addFoodUserAlias(String foodId, String displayAlias) async {
    final alias = _validatedFoodUserAlias(
      foodId: foodId,
      displayAlias: displayAlias,
    );
    final bundledAliasesByFoodId = await _bundledAliasesForFoodId(alias.foodId);
    var inserted = false;
    await _db.transaction((transaction) async {
      final food = await _activeFoodForUserAlias(transaction, alias.foodId);
      final existing = _validatedFoodUserAliases(
        await transaction.query(
          'food_user_aliases',
          columns: const ['food_id', 'normalized_alias', 'display_alias'],
          where: 'food_id = ?',
          whereArgs: [alias.foodId],
          limit: _maximumFoodUserAliasesPerFood + 1,
        ),
        foodId: alias.foodId,
      );
      if (existing.any(
        (stored) => stored.normalizedAlias == alias.normalizedAlias,
      )) {
        return;
      }
      if (existing.length >= _maximumFoodUserAliasesPerFood) {
        throw StateError(
          'A food can have at most $_maximumFoodUserAliasesPerFood personal names',
        );
      }

      await transaction.insert('food_user_aliases', {
        'food_id': alias.foodId,
        'normalized_alias': alias.normalizedAlias,
        'display_alias': alias.displayAlias,
      });
      await _replaceFoodSearchTerms(
        transaction,
        food,
        bundledAliasesByFoodId: bundledAliasesByFoodId,
      );
      inserted = true;
    });
    if (inserted) {
      try {
        await audit('nutrition', 'food_user_alias_added');
      } on Object {
        // The alias and its index committed atomically above. Audit history is
        // useful but must not make the caller treat that successful mutation
        // as a failed save.
      }
    }
  }

  /// Removes one exact personal search name from an active food. Deleting an
  /// absent name is intentionally idempotent, but a retired or missing food
  /// is never silently made current again.
  Future<void> deleteFoodUserAlias(String foodId, String displayAlias) async {
    final alias = _validatedFoodUserAlias(
      foodId: foodId,
      displayAlias: displayAlias,
    );
    final bundledAliasesByFoodId = await _bundledAliasesForFoodId(alias.foodId);
    var deleted = false;
    await _db.transaction((transaction) async {
      final food = await _activeFoodForUserAlias(transaction, alias.foodId);
      final count = await transaction.delete(
        'food_user_aliases',
        where: 'food_id = ? AND normalized_alias = ?',
        whereArgs: [alias.foodId, alias.normalizedAlias],
      );
      if (count == 0) return;
      await _replaceFoodSearchTerms(
        transaction,
        food,
        bundledAliasesByFoodId: bundledAliasesByFoodId,
      );
      deleted = true;
    });
    if (deleted) {
      try {
        await audit('nutrition', 'food_user_alias_deleted');
      } on Object {
        // Keep the successful delete visible even if audit storage is full.
      }
    }
  }

  Future<Food> _activeFoodForUserAlias(
    Transaction transaction,
    String foodId,
  ) async {
    final rows = await transaction.query(
      'foods',
      where: 'id = ?',
      whereArgs: [foodId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw ArgumentError.value(foodId, 'foodId', 'food does not exist');
    }
    final food = await _hydrateFoodAllergenReviewAuthority(
      transaction,
      Food.fromMap(rows.single),
    );
    if (FoodCatalogSources.isRetiredBundledFood(food.source)) {
      throw ArgumentError.value(foodId, 'foodId', 'food is no longer active');
    }
    return food;
  }

  /// Avoid parsing the full starter bundle for custom and imported foods.
  /// The authoritative active-record check still happens inside each write
  /// transaction; this small preflight only lets starter rows warm the shared
  /// alias cache before the transaction begins.
  Future<Map<String, List<String>>?> _bundledAliasesForFoodId(
    String foodId,
  ) async {
    final rows = await _db.query(
      'foods',
      columns: const ['source'],
      where: 'id = ?',
      whereArgs: [foodId],
      limit: 1,
    );
    final source = rows.isEmpty ? null : rows.single['source'];
    return source is String && FoodCatalogSources.isCurrentBundledFood(source)
        ? _bundledFoodAliases()
        : null;
  }

  Future<Set<String>> favoriteFoodIds() async {
    final rows = await _db.query(
      'food_preferences p',
      columns: const ['p.food_id'],
      where:
          '''
        p.is_favorite = 1
        AND EXISTS (
          SELECT 1 FROM foods f
          WHERE f.id = p.food_id
            AND ${_activeFoodSourceWhere('f.source')}
        )
      ''',
      whereArgs: FoodCatalogSources.retiredBundledFoodSources,
      orderBy: 'food_id',
    );
    return rows.map((row) => row['food_id']).whereType<String>().toSet();
  }

  Future<void> toggleFavoriteFood(String foodId) async {
    final normalizedId = CatalogText.requireIdentifier(foodId, field: 'foodId');
    await _db.transaction((transaction) async {
      final found = await transaction.query(
        'foods',
        columns: const ['id'],
        where: "id = ? AND ${_activeFoodSourceWhere('source')}",
        whereArgs: [
          normalizedId,
          ...FoodCatalogSources.retiredBundledFoodSources,
        ],
        limit: 1,
      );
      if (found.isEmpty) {
        throw ArgumentError.value(foodId, 'foodId', 'food does not exist');
      }
      final preference = await transaction.query(
        'food_preferences',
        where: 'food_id = ?',
        whereArgs: [normalizedId],
        limit: 1,
      );
      if (preference.isEmpty) {
        await transaction.insert('food_preferences', {
          'food_id': normalizedId,
          'is_favorite': 1,
          'use_count': 0,
        });
      } else {
        final favorite = preference.first['is_favorite'] == 1;
        await transaction.update(
          'food_preferences',
          {'is_favorite': favorite ? 0 : 1},
          where: 'food_id = ?',
          whereArgs: [normalizedId],
        );
      }
    });
    await audit('nutrition', 'food_favorite_toggled');
  }

  /// Returns recently used foods together with the local preference data used
  /// to make the next deliberate entry easier to confirm and edit.
  Future<List<FoodSearchResult>> listRecentFoodSearchResults({
    int limit = 12,
  }) async {
    if (limit < 1 || limit > 50) {
      throw ArgumentError.value(limit, 'limit', 'must be between 1 and 50');
    }
    final rows = await _db.rawQuery(
      '''
      SELECT f.*, COALESCE(p.is_favorite, 0) AS pref_is_favorite,
             p.last_used_at AS pref_last_used_at,
             COALESCE(p.use_count, 0) AS pref_use_count,
             p.last_amount AS pref_last_amount
      FROM food_preferences p
      JOIN foods f ON f.id = p.food_id
      WHERE p.last_used_at IS NOT NULL
        AND ${_activeFoodSourceWhere('f.source')}
      ORDER BY p.last_used_at DESC, p.use_count DESC, f.name COLLATE NOCASE, f.id
      LIMIT ?
      ''',
      [...FoodCatalogSources.retiredBundledFoodSources, limit],
    );
    return _hydrateFoodSearchResults(
      rows.map(
        (row) => _foodSearchResultFromRow(row, match: FoodSearchMatch.browse),
      ),
    );
  }

  /// Compatibility helper for callers that only need food records.
  Future<List<Food>> listRecentFoods({int limit = 12}) async =>
      (await listRecentFoodSearchResults(
        limit: limit,
      )).map((result) => result.food).toList(growable: false);

  /// Rebuilds a short list of complete meals from the current local catalog.
  ///
  /// Historical meal snapshots are intentionally not selected here. A prior
  /// meal becomes a convenience suggestion only when every item still has a
  /// valid, non-retired current food record and a plausible editable amount.
  /// The result is bounded before item inspection so this remains a local UI
  /// convenience, not an unbounded history query.
  Future<List<RecentMealSuggestion>> listRecentMealSuggestions({
    int limit = _maximumRecentMealSuggestionResults,
  }) async {
    if (limit < 1 || limit > _maximumRecentMealSuggestionResults) {
      throw ArgumentError.value(
        limit,
        'limit',
        'must be between 1 and $_maximumRecentMealSuggestionResults',
      );
    }
    final mealRows = await _db.query(
      'meals',
      columns: const ['id', 'label', 'eaten_at', 'metadata_json'],
      orderBy: 'eaten_at DESC, id',
      limit: _maximumRecentMealSuggestionCandidates,
    );
    final suggestions = <RecentMealSuggestion>[];
    for (final row in mealRows) {
      if (suggestions.length >= limit) break;
      final mealId = _recentMealSuggestionId(row['id']);
      if (mealId == null || _parseStoredDate(row['eaten_at']) == null) {
        continue;
      }
      final items = await _currentMealSuggestionItems(mealId);
      if (items == null) continue;
      final metadata = row['metadata_json'];
      suggestions.add(
        RecentMealSuggestion(
          items: items,
          label: _recentMealSuggestionLabel(row['label']),
          slot: metadata is String ? _mealSlotFromMetadata(metadata) : null,
        ),
      );
    }
    return suggestions.toList(growable: false);
  }

  Future<List<MealItem>?> _currentMealSuggestionItems(String mealId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT mi.id AS meal_item_id,
             mi.food_id AS meal_food_id,
             mi.grams AS meal_grams,
             f.*
      FROM meal_items mi
      LEFT JOIN foods f ON f.id = mi.food_id
      WHERE mi.meal_id = ?
      ORDER BY mi.rowid
      LIMIT ?
      ''',
      [mealId, _maximumRecentMealSuggestionItems + 1],
    );
    if (rows.isEmpty || rows.length > _maximumRecentMealSuggestionItems) {
      return null;
    }
    final foodIds = <String>{};
    final items = <MealItem>[];
    for (final row in rows) {
      final storedFoodId = row['meal_food_id'];
      final grams = (row['meal_grams'] as num?)?.toDouble();
      if (storedFoodId is! String ||
          grams == null ||
          !grams.isFinite ||
          grams <= 0 ||
          grams > 5000) {
        return null;
      }
      try {
        final food = await _hydrateFoodAllergenReviewAuthority(
          _db,
          Food.fromMap(row),
        );
        _validateFood(food);
        if (food.id != storedFoodId ||
            FoodCatalogSources.isRetiredBundledFood(food.source) ||
            !foodIds.add(food.id)) {
          return null;
        }
        items.add(MealItem(food: food, grams: grams));
      } on Object {
        // A damaged current catalog row cannot be safely reused as a new
        // entry, even though a historical meal snapshot may still be shown.
        return null;
      }
    }
    return items;
  }

  String? _recentMealSuggestionId(Object? value) {
    if (value is! String) return null;
    try {
      return CatalogText.requireIdentifier(value, field: 'mealId');
    } on ArgumentError {
      return null;
    }
  }

  String? _recentMealSuggestionLabel(Object? value) {
    if (value == null) return null;
    if (value is! String) return null;
    try {
      return CatalogText.requireDisplayText(
        value,
        field: 'mealLabel',
        maximum: 120,
      );
    } on ArgumentError {
      return null;
    }
  }

  /// Returns repeat foods with a valid, locally confirmed last amount.
  ///
  /// This is deliberately separate from recency: a food must be recorded at
  /// least twice before it becomes a frequent quick choice. The result stays
  /// local and still requires an explicit selection in the meal form.
  Future<List<FoodSearchResult>> listFrequentFoodSearchResults({
    int limit = 12,
  }) async {
    if (limit < 1 || limit > 50) {
      throw ArgumentError.value(limit, 'limit', 'must be between 1 and 50');
    }
    final rows = await _db.rawQuery(
      '''
      SELECT f.*, COALESCE(p.is_favorite, 0) AS pref_is_favorite,
             p.last_used_at AS pref_last_used_at,
             COALESCE(p.use_count, 0) AS pref_use_count,
             p.last_amount AS pref_last_amount
      FROM food_preferences p
      JOIN foods f ON f.id = p.food_id
      WHERE p.use_count >= ?
        AND p.last_used_at IS NOT NULL
        AND p.last_amount IS NOT NULL
        AND p.last_amount > 0
        AND p.last_amount <= 5000
        AND ${_activeFoodSourceWhere('f.source')}
      ORDER BY p.use_count DESC, p.last_used_at DESC, f.name COLLATE NOCASE, f.id
      LIMIT ?
      ''',
      [
        _minimumFrequentFoodUseCount,
        ...FoodCatalogSources.retiredBundledFoodSources,
        _maximumFrequentFoodCandidates,
      ],
    );
    final results = rows
        .map(
          (row) => _foodSearchResultFromRow(row, match: FoodSearchMatch.browse),
        )
        .where(_hasUsableFrequentFoodMetadata)
        .take(limit)
        .toList(growable: false);
    return _hydrateFoodSearchResults(results);
  }

  /// Searches only the on-device catalog. Remote providers must remain an
  /// explicit, separately consented action in the presentation layer.
  Future<List<FoodSearchResult>> searchFoods(
    String query, {
    int limit = 12,
  }) async {
    CatalogSearchRanking.foodLimit(limit);
    if (query.trim().isEmpty) return _browseFoods(limit);
    final variants = CatalogText.searchTermVariants(query);
    if (variants.isEmpty) return const [];
    final results = <FoodSearchResult>[];
    for (final normalized in variants) {
      results.addAll(await _searchFoodsForVariant(normalized, limit: 20));
    }
    return _hydrateFoodSearchResults(
      CatalogSearchRanking.rankFoods(results, limit: limit),
    );
  }

  Future<List<FoodSearchResult>> _browseFoods(int limit) async {
    final rows = await _db.rawQuery(
      '''
      SELECT f.*, COALESCE(p.is_favorite, 0) AS pref_is_favorite,
             p.last_used_at AS pref_last_used_at,
             COALESCE(p.use_count, 0) AS pref_use_count,
             p.last_amount AS pref_last_amount
      FROM foods f
      LEFT JOIN food_preferences p ON p.food_id = f.id
      WHERE ${_activeFoodSourceWhere('f.source')}
      ORDER BY pref_is_favorite DESC,
               pref_last_used_at IS NULL,
               pref_last_used_at DESC,
               pref_use_count DESC,
               f.name COLLATE NOCASE,
               f.id
      LIMIT ?
      ''',
      [...FoodCatalogSources.retiredBundledFoodSources, limit],
    );
    return _hydrateFoodSearchResults(
      rows.map(
        (row) => _foodSearchResultFromRow(row, match: FoodSearchMatch.browse),
      ),
    );
  }

  Future<List<FoodSearchResult>> _searchFoodsForVariant(
    String normalized, {
    required int limit,
  }) async {
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    if (plan.hasTooManyTokens || plan.tokens.isEmpty) return const [];
    const tokenPrefix = 'st.normalized_term GLOB ?';
    final where = List<String>.filled(
      plan.tokens.length,
      tokenPrefix,
    ).join(' OR ');
    final coverage = List<String>.filled(
      plan.tokens.length,
      'MAX(CASE WHEN $tokenPrefix THEN 1 ELSE 0 END)',
    ).join(' + ');
    final termPatterns = plan.tokenPrefixPatterns;
    final rows = await _db.rawQuery(
      '''
      SELECT f.*, COALESCE(p.is_favorite, 0) AS pref_is_favorite,
             p.last_used_at AS pref_last_used_at,
             COALESCE(p.use_count, 0) AS pref_use_count,
             p.last_amount AS pref_last_amount,
             CASE
               WHEN MAX(CASE WHEN st.normalized_term = ?
                              AND st.term_kind != 'token' THEN 1 ELSE 0 END) = 1
                 THEN 3
               WHEN MAX(CASE WHEN st.normalized_term GLOB ?
                              AND st.term_kind != 'token' THEN 1 ELSE 0 END) = 1
                 THEN 2
               ELSE 1
             END AS match_rank,
             ($coverage) AS token_match_count
      FROM foods f
      JOIN food_search_terms st ON st.food_id = f.id
      LEFT JOIN food_preferences p ON p.food_id = f.id
      WHERE ${_activeFoodSourceWhere('f.source')}
        AND ($where)
      GROUP BY f.id
      HAVING token_match_count = ${plan.tokens.length}
      ORDER BY match_rank DESC,
               pref_is_favorite DESC,
               pref_last_used_at IS NULL,
               pref_last_used_at DESC,
               pref_use_count DESC,
               f.name COLLATE NOCASE,
               f.id
      LIMIT ?
      ''',
      [
        normalized,
        plan.fullPrefixPattern,
        ...termPatterns,
        ...FoodCatalogSources.retiredBundledFoodSources,
        ...termPatterns,
        limit,
      ],
    );
    return rows
        .map(
          (row) => _foodSearchResultFromRow(
            row,
            match: switch ((row['match_rank'] as num?)?.toInt()) {
              3 => FoodSearchMatch.exact,
              2 => FoodSearchMatch.prefix,
              _ => FoodSearchMatch.token,
            },
          ),
        )
        .toList(growable: false);
  }

  FoodSearchResult _foodSearchResultFromRow(
    Map<String, Object?> row, {
    required FoodSearchMatch match,
  }) => FoodSearchResult(
    food: Food.fromMap(row),
    match: match,
    isFavorite: row['pref_is_favorite'] == 1,
    lastUsedAt: _parseStoredDate(row['pref_last_used_at']),
    useCount: (row['pref_use_count'] as num?)?.toInt() ?? 0,
    lastAmount: (row['pref_last_amount'] as num?)?.toDouble(),
  );

  Future<List<FoodSearchResult>> _hydrateFoodSearchResults(
    Iterable<FoodSearchResult> results,
  ) async {
    final values = results.toList(growable: false);
    if (values.isEmpty) return values;
    final authorities =
        await FoodAllergenReviewAuthority.readManyFromDeviceLocalStorage(
          _db,
          values.map((result) => result.food),
        );
    if (authorities.isEmpty) return values;
    return [
      for (final result in values)
        if (authorities[result.food.id] case final authority?)
          FoodSearchResult(
            food: result.food.withVerifiedLocalAllergenReviewAuthority(
              authority,
            ),
            match: result.match,
            isFavorite: result.isFavorite,
            lastUsedAt: result.lastUsedAt,
            useCount: result.useCount,
            lastAmount: result.lastAmount,
          )
        else
          result,
    ];
  }

  bool _hasUsableFrequentFoodMetadata(FoodSearchResult result) {
    final amount = result.lastAmount;
    return result.useCount >= _minimumFrequentFoodUseCount &&
        result.lastUsedAt != null &&
        amount != null &&
        amount.isFinite &&
        amount > 0 &&
        amount <= 5000;
  }

  /// Searches the bundled local identity catalog only. A result is a typed
  /// candidate, never a dose, schedule, or safety determination.
  Future<List<SubstanceSearchResult>> searchSubstances(
    String query, {
    int limit = 12,
  }) async {
    CatalogSearchRanking.substanceLimit(limit);
    final variants = CatalogText.searchTermVariants(query);
    if (variants.isEmpty) return const [];
    final candidates =
        <String, ({SubstanceSearchResult result, int rank, int curatedRank})>{};
    for (final normalized in variants) {
      for (final candidate in await _searchSubstancesForVariant(
        normalized,
        limit: limit,
      )) {
        final existing = candidates[candidate.result.id];
        if (existing == null ||
            _compareSubstanceSearchCandidates(candidate, existing) < 0) {
          candidates[candidate.result.id] = candidate;
        }
      }
    }
    final results = candidates.values.toList(growable: false)
      ..sort(_compareSubstanceSearchCandidates);
    return results
        .take(limit)
        .map((candidate) => candidate.result)
        .toList(growable: false);
  }

  /// Searches names already documented in local medication plans. This is a
  /// spelling aid only: results do not expose an ID, dose, form, schedule, or
  /// safety identity, and callers must keep any selection manually reviewed.
  Future<List<String>> searchPersonalMedicationNames(
    String query, {
    required PersonalMedicationSearchKind kind,
    int limit = _maximumPersonalMedicationSearchResults,
  }) async {
    CatalogSearchRanking.personalMedicationNameLimit(limit);
    final maximumInput = kind == PersonalMedicationSearchKind.ingredient
        ? MedicationEntryValidator.maximumIngredientNameLength
        : MedicationEntryValidator.maximumNameLength;
    final variants = CatalogText.searchTermVariants(
      query,
      maximumInput: maximumInput,
    );
    if (variants.isEmpty) return const [];

    final candidates = <String, _PersonalMedicationNameCandidate>{};
    for (final normalized in variants) {
      for (final candidate in await _searchPersonalMedicationNamesForVariant(
        normalized,
        kind: kind,
        limit: limit,
      )) {
        final existing = candidates[candidate.normalizedName];
        if (existing == null ||
            _comparePersonalMedicationNameCandidates(candidate, existing) < 0) {
          candidates[candidate.normalizedName] = candidate;
        }
      }
    }
    final results = candidates.values.toList(growable: false)
      ..sort(_comparePersonalMedicationNameCandidates);
    return results
        .take(limit)
        .map((candidate) => candidate.displayName)
        .toList(growable: false);
  }

  int _comparePersonalMedicationNameCandidates(
    _PersonalMedicationNameCandidate left,
    _PersonalMedicationNameCandidate right,
  ) {
    // An exact or prefix match remains more useful than a weak token match.
    // Archive-only history breaks ties without hiding the most relevant name.
    final rank = right.rank.compareTo(left.rank);
    if (rank != 0) return rank;
    final active = right.activeRank.compareTo(left.activeRank);
    if (active != 0) return active;
    final planCount = right.planCount.compareTo(left.planCount);
    if (planCount != 0) return planCount;
    final recency = right.latestCreatedAt.compareTo(left.latestCreatedAt);
    if (recency != 0) return recency;
    return CatalogText.normalizeSearchTerm(
      left.displayName,
      maximumInput: MedicationEntryValidator.maximumNameLength,
    ).compareTo(
      CatalogText.normalizeSearchTerm(
        right.displayName,
        maximumInput: MedicationEntryValidator.maximumNameLength,
      ),
    );
  }

  Future<List<_PersonalMedicationNameCandidate>>
  _searchPersonalMedicationNamesForVariant(
    String normalized, {
    required PersonalMedicationSearchKind kind,
    required int limit,
  }) async {
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    if (plan.hasTooManyTokens || plan.tokens.isEmpty) return const [];
    const tokenPrefix = 'pst.normalized_term GLOB ?';
    final where = List<String>.filled(
      plan.tokens.length,
      tokenPrefix,
    ).join(' OR ');
    final coverage = List<String>.filled(
      plan.tokens.length,
      'MAX(CASE WHEN $tokenPrefix THEN 1 ELSE 0 END)',
    ).join(' + ');
    final termPatterns = plan.tokenPrefixPatterns;
    final rows = await _db.rawQuery(
      '''
      SELECT pst.normalized_name,
             MIN(pst.display_name) AS display_name,
             CASE
               WHEN MAX(CASE WHEN pst.term_kind = 'name' AND pst.normalized_term = ? THEN 1 ELSE 0 END) = 1
                 THEN 3
               WHEN MAX(CASE WHEN pst.term_kind = 'name' AND pst.normalized_term GLOB ? THEN 1 ELSE 0 END) = 1
                 THEN 2
               ELSE 1
             END AS match_rank,
             MAX(CASE WHEN m.archived_at IS NULL THEN 1 ELSE 0 END) AS active_rank,
             COUNT(DISTINCT pst.medication_id) AS plan_count,
             MAX(m.created_at) AS latest_created_at,
             ($coverage) AS token_match_count
      FROM medication_personal_search_terms pst
      JOIN medications m ON m.id = pst.medication_id
      WHERE pst.name_kind = ?
        AND ($where)
      GROUP BY pst.normalized_name
      HAVING token_match_count = ${plan.tokens.length}
      ORDER BY match_rank DESC,
               active_rank DESC,
               plan_count DESC,
               latest_created_at DESC,
               display_name COLLATE NOCASE,
               pst.normalized_name
      LIMIT ?
      ''',
      [
        normalized,
        plan.fullPrefixPattern,
        ...termPatterns,
        kind.storageValue,
        ...termPatterns,
        limit,
      ],
    );
    final candidates = <_PersonalMedicationNameCandidate>[];
    final maximumDisplayLength = kind == PersonalMedicationSearchKind.ingredient
        ? MedicationEntryValidator.maximumIngredientNameLength
        : MedicationEntryValidator.maximumNameLength;
    for (final row in rows) {
      final normalizedName = row['normalized_name'];
      final displayName = row['display_name'];
      if (normalizedName is! String ||
          displayName is! String ||
          displayName.trim().isEmpty ||
          displayName != displayName.trim() ||
          displayName.length > maximumDisplayLength ||
          normalizedName.isEmpty ||
          normalizedName.length > CatalogText.maximumSearchCharacters ||
          CatalogText.hasUnsafeText(normalizedName) ||
          CatalogText.hasUnsafeText(displayName) ||
          CatalogText.normalizeSearchTerm(
                displayName,
                maximumInput: maximumDisplayLength,
              ) !=
              normalizedName) {
        continue;
      }
      final rank = (row['match_rank'] as num?)?.toInt();
      final activeRank = (row['active_rank'] as num?)?.toInt();
      final planCount = (row['plan_count'] as num?)?.toInt();
      final latestCreatedAt = DateTime.tryParse(
        row['latest_created_at'] as String? ?? '',
      );
      if (rank == null ||
          rank < 1 ||
          rank > 3 ||
          activeRank == null ||
          (activeRank != 0 && activeRank != 1) ||
          planCount == null ||
          planCount < 1 ||
          latestCreatedAt == null) {
        continue;
      }
      candidates.add((
        normalizedName: normalizedName,
        displayName: displayName,
        rank: rank,
        activeRank: activeRank,
        planCount: planCount,
        latestCreatedAt: latestCreatedAt,
      ));
    }
    return candidates;
  }

  int _compareSubstanceSearchCandidates(
    ({SubstanceSearchResult result, int rank, int curatedRank}) left,
    ({SubstanceSearchResult result, int rank, int curatedRank}) right,
  ) {
    final rank = right.rank.compareTo(left.rank);
    if (rank != 0) return rank;
    final curated = right.curatedRank.compareTo(left.curatedRank);
    if (curated != 0) return curated;
    final name = CatalogText.normalizeSearchTerm(
      left.result.canonicalName,
    ).compareTo(CatalogText.normalizeSearchTerm(right.result.canonicalName));
    if (name != 0) return name;
    return left.result.id.compareTo(right.result.id);
  }

  Future<List<({SubstanceSearchResult result, int rank, int curatedRank})>>
  _searchSubstancesForVariant(String normalized, {required int limit}) async {
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    if (plan.hasTooManyTokens || plan.tokens.isEmpty) return const [];
    const tokenPrefix = 'sa.normalized_alias GLOB ?';
    final where = List<String>.filled(
      plan.tokens.length,
      tokenPrefix,
    ).join(' OR ');
    final coverage = List<String>.filled(
      plan.tokens.length,
      'MAX(CASE WHEN $tokenPrefix THEN 1 ELSE 0 END)',
    ).join(' + ');
    final termPatterns = plan.tokenPrefixPatterns;
    final rows = await _db.rawQuery(
      '''
      SELECT s.*,
             MIN(CASE WHEN sa.normalized_alias = ? THEN sa.display_alias END)
               AS exact_alias,
             MIN(CASE WHEN sa.normalized_alias GLOB ?
                      THEN sa.display_alias END) AS prefix_alias,
             MIN(sa.display_alias) AS token_alias,
             CASE
               WHEN MAX(CASE WHEN sa.normalized_alias = ? THEN 1 ELSE 0 END) = 1
                 THEN 3
               WHEN MAX(CASE WHEN sa.normalized_alias GLOB ? THEN 1 ELSE 0 END) = 1
                 THEN 2
               ELSE 1
             END AS match_rank,
             CASE WHEN s.source = ? THEN 1 ELSE 0 END AS curated_rank,
             ($coverage) AS token_match_count
      FROM substances s
      JOIN substance_aliases sa ON sa.substance_id = s.id
      WHERE ($where)
      GROUP BY s.id
      HAVING token_match_count = ${plan.tokens.length}
      ORDER BY match_rank DESC,
               curated_rank DESC,
               s.canonical_name COLLATE NOCASE,
               s.id
      LIMIT ?
      ''',
      [
        normalized,
        plan.fullPrefixPattern,
        normalized,
        plan.fullPrefixPattern,
        _starterSubstanceSource,
        ...termPatterns,
        ...termPatterns,
        limit,
      ],
    );
    return rows
        .map((row) {
          final id = row['id'];
          final canonicalName = row['canonical_name'];
          final matchedAlias =
              row['exact_alias'] ?? row['prefix_alias'] ?? row['token_alias'];
          if (id is! String ||
              canonicalName is! String ||
              matchedAlias is! String ||
              CatalogText.hasUnsafeText(canonicalName) ||
              CatalogText.hasUnsafeText(matchedAlias)) {
            throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
          }
          return (
            result: SubstanceSearchResult(
              id: id,
              canonicalName: canonicalName,
              matchedAlias: matchedAlias,
              atcCode: row['source'] == _starterSubstanceSource
                  ? row['atc_code'] as String?
                  : null,
              classFlags: row['source'] == _starterSubstanceSource
                  ? _stringSetFromJson(row['class_flags_json'])
                  : const {},
              isCarePilotCurated: row['source'] == _starterSubstanceSource,
              isBundledRxNormIdentity:
                  row['source'] == _bundledRxNormSubstanceSource,
            ),
            rank: (row['match_rank'] as num?)?.toInt() ?? 1,
            curatedRank: (row['curated_rank'] as num?)?.toInt() ?? 0,
          );
        })
        .toList(growable: false);
  }

  Future<void> addMeal({
    required List<MealItem> items,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    await _insertMeals([
      (items: items, eatenAt: eatenAt, label: label, slot: slot),
    ], acknowledgement: acknowledgement);
    await audit('nutrition', 'meal_added', {'item_count': items.length});
  }

  /// Records one reviewed aggregate without creating a synthetic food or meal
  /// item. Null totals remain unknown; this path must never affect food search
  /// or preference data.
  Future<void> addQuickNutritionEntry({
    required QuickNutritionEntry entry,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    required QuickNutritionAcknowledgement acknowledgement,
  }) async {
    final validatedEntry = _validatedQuickNutritionEntry(entry);
    _validateQuickNutritionMealDetails(eatenAt: eatenAt, label: label);
    await _db.transaction((transaction) async {
      final storedEatenAt = eatenAt.toUtc();
      await _requireCurrentQuickNutritionAcknowledgement(
        transaction,
        entry: validatedEntry,
        acknowledgement: acknowledgement,
        eatenAt: storedEatenAt,
        slot: slot,
        label: label,
      );
      final mealId = _uuid.v7();
      await transaction.insert('meals', {
        'id': mealId,
        'label': label,
        'eaten_at': storedEatenAt.toIso8601String(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'metadata_json': jsonEncode({'slot': slot?.name}),
      });
      await transaction.insert(
        'quick_nutrition_entries',
        _quickNutritionEntryRow(mealId, validatedEntry),
      );
      await transaction.delete('recommendations');
    });
    try {
      await audit('nutrition', 'quick_nutrition_entry_added');
    } on Object {
      // The meal and its known totals already committed atomically. Audit
      // history must not make the caller retry and create a duplicate entry.
    }
  }

  /// Replaces the known totals and meal details of one existing quick entry.
  /// It deliberately cannot convert an itemized meal into an aggregate entry.
  Future<void> updateQuickNutritionEntry({
    required String id,
    required QuickNutritionEntry entry,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    required QuickNutritionAcknowledgement acknowledgement,
  }) async {
    final mealId = CatalogText.requireIdentifier(id, field: 'mealId');
    final validatedEntry = _validatedQuickNutritionEntry(entry);
    _validateQuickNutritionMealDetails(eatenAt: eatenAt, label: label);
    await _db.transaction((transaction) async {
      final existingMeal = await transaction.query(
        'meals',
        columns: const ['id'],
        where: 'id = ?',
        whereArgs: [mealId],
        limit: 1,
      );
      if (existingMeal.isEmpty) {
        throw StateError('The meal no longer exists');
      }
      final itemRows = await transaction.query(
        'meal_items',
        columns: const ['id'],
        where: 'meal_id = ?',
        whereArgs: [mealId],
        limit: 1,
      );
      if (itemRows.isNotEmpty) {
        throw StateError(
          'An itemized meal cannot be updated as quick nutrition',
        );
      }
      final quickRows = await transaction.query(
        'quick_nutrition_entries',
        columns: const ['meal_id'],
        where: 'meal_id = ?',
        whereArgs: [mealId],
        limit: 2,
      );
      if (quickRows.length != 1) {
        throw StateError('The meal no longer has a quick nutrition entry');
      }
      await _requireCurrentQuickNutritionAcknowledgement(
        transaction,
        entry: validatedEntry,
        acknowledgement: acknowledgement,
        eatenAt: eatenAt.toUtc(),
        slot: slot,
        label: label,
      );
      final updatedMeal = await transaction.update(
        'meals',
        {
          'label': label,
          'eaten_at': eatenAt.toUtc().toIso8601String(),
          'metadata_json': jsonEncode({'slot': slot?.name}),
        },
        where: 'id = ?',
        whereArgs: [mealId],
      );
      if (updatedMeal != 1) {
        throw StateError('The meal changed before it could be updated');
      }
      final updatedEntry = await transaction.update(
        'quick_nutrition_entries',
        _quickNutritionEntryValues(validatedEntry),
        where: 'meal_id = ?',
        whereArgs: [mealId],
      );
      if (updatedEntry != 1) {
        throw StateError(
          'The quick nutrition entry changed before it could be updated',
        );
      }
      await transaction.delete('recommendations');
    });
    try {
      await audit('nutrition', 'quick_nutrition_entry_updated');
    } on Object {
      // The update already committed atomically. Do not misreport it as a
      // failed save merely because non-critical audit storage is unavailable.
    }
  }

  /// Replaces the editable fields of one existing meal without changing its
  /// durable identity or rewriting retained historical food snapshots.
  ///
  /// A retained item is identified by its persisted meal-item ID, so editing
  /// one of two identical foods cannot retain the other row's snapshot. New
  /// draft rows have no ID and receive a snapshot of the current catalog
  /// record. The meal, its item changes, derived food-use preferences, and
  /// recommendations are updated in one transaction.
  Future<void> updateMeal({
    required String id,
    required List<MealItem> items,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    final mealId = CatalogText.requireIdentifier(id, field: 'mealId');
    final write = (items: items, eatenAt: eatenAt, label: label, slot: slot);
    _validateMealWrites([write]);

    await _db.transaction((transaction) async {
      final existingMeal = await transaction.query(
        'meals',
        columns: const ['id'],
        where: 'id = ?',
        whereArgs: [mealId],
        limit: 1,
      );
      if (existingMeal.isEmpty) {
        throw StateError('The meal no longer exists');
      }
      final quickRows = await transaction.query(
        'quick_nutrition_entries',
        columns: const ['meal_id'],
        where: 'meal_id = ?',
        whereArgs: [mealId],
        limit: 1,
      );
      if (quickRows.isNotEmpty) {
        throw StateError(
          'A quick nutrition meal must be updated as quick nutrition',
        );
      }

      // Controller-mediated writes carry the acknowledgement generated by the
      // review UI. Rebuild that review inside this transaction, so a product
      // or profile change after the sheet was shown cannot reach either the
      // meal row or a new item snapshot. Direct repository callers remain
      // compatible by omitting the optional acknowledgement.
      final currentFoodsById = await _reviewAcknowledgedMealFoods(
        transaction,
        items,
        acknowledgement,
      );

      final existingRows = await transaction.query(
        'meal_items',
        columns: const ['id', 'food_id', 'food_snapshot_json'],
        where: 'meal_id = ?',
        whereArgs: [mealId],
        orderBy: 'rowid',
      );
      final existingItemsById = <String, String>{};
      for (final row in existingRows) {
        final itemId = row['id'];
        final foodId = row['food_id'];
        final snapshot = row['food_snapshot_json'];
        if (itemId is! String ||
            foodId is! String ||
            snapshot is! String ||
            itemId.isEmpty ||
            foodId.isEmpty) {
          // Do not silently replace corrupted historical data while editing.
          throw StateError('The existing meal contains an invalid food item');
        }
        if (existingItemsById.containsKey(itemId)) {
          throw StateError('The existing meal contains duplicate food items');
        }
        existingItemsById[itemId] = foodId;
      }
      final affectedFoodIds = <String>{...existingItemsById.values};

      // Resolve every requested food before changing the historical entry, so
      // a deleted or retired catalog row rolls the whole edit back.
      final retainedItemIds = <String>{};
      final resolvedItems = <({MealItem item, Food food, String? itemId})>[];
      for (final item in items) {
        final food = await _foodForMealItem(
          transaction,
          item.food.id,
          currentFoodsById,
        );
        String? persistedItemId;
        final requestedItemId = item.mealItemId;
        if (requestedItemId != null) {
          try {
            persistedItemId = CatalogText.requireIdentifier(
              requestedItemId,
              field: 'mealItemId',
            );
          } on ArgumentError {
            throw ArgumentError.value(item, 'items', 'invalid meal item ID');
          }
          final existingFoodId = existingItemsById[persistedItemId];
          if (existingFoodId == null || existingFoodId != food.id) {
            throw StateError('A meal item no longer belongs to this meal');
          }
          if (!retainedItemIds.add(persistedItemId)) {
            throw StateError('A meal item was included more than once');
          }
        }
        resolvedItems.add((item: item, food: food, itemId: persistedItemId));
        affectedFoodIds.add(food.id);
      }

      final storedEatenAt = eatenAt.toUtc();
      final updatedMeals = await transaction.update(
        'meals',
        {
          'label': label,
          'eaten_at': storedEatenAt.toIso8601String(),
          'metadata_json': jsonEncode({'slot': slot?.name}),
        },
        where: 'id = ?',
        whereArgs: [mealId],
      );
      if (updatedMeals != 1) {
        throw StateError('The meal changed before it could be updated');
      }

      for (final resolved in resolvedItems) {
        final retainedItemId = resolved.itemId;
        if (retainedItemId != null) {
          final updatedItems = await transaction.update(
            'meal_items',
            {'grams': resolved.item.grams},
            where: 'id = ? AND meal_id = ?',
            whereArgs: [retainedItemId, mealId],
          );
          if (updatedItems != 1) {
            throw StateError('A meal item changed before it could be updated');
          }
        } else {
          await transaction.insert('meal_items', {
            'id': _uuid.v7(),
            'meal_id': mealId,
            'food_id': resolved.food.id,
            'grams': resolved.item.grams,
            'food_snapshot_json': _foodSnapshot(resolved.food),
          });
        }
      }

      for (final itemId in existingItemsById.keys) {
        if (retainedItemIds.contains(itemId)) continue;
        final deletedItems = await transaction.delete(
          'meal_items',
          where: 'id = ? AND meal_id = ?',
          whereArgs: [itemId, mealId],
        );
        if (deletedItems != 1) {
          throw StateError('A meal item changed before it could be removed');
        }
      }

      for (final foodId in affectedFoodIds) {
        await _refreshFoodUsage(transaction, foodId);
      }
      await transaction.delete('recommendations');
    });
    await audit('nutrition', 'meal_updated', {'item_count': items.length});
  }

  /// Writes a user-confirmed batch in one transaction. This is used for the
  /// copy-yesterday action so a rejected or failed later meal cannot leave an
  /// earlier meal behind.
  Future<void> addMeals(
    List<MealWrite> meals, {
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    await _insertMeals(meals, acknowledgement: acknowledgement);
    await audit('nutrition', 'meals_added', {
      'meal_count': meals.length,
      'item_count': meals.fold<int>(
        0,
        (count, meal) => count + meal.items.length,
      ),
    });
  }

  Future<void> _insertMeals(
    List<MealWrite> meals, {
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    _validateMealWrites(meals);
    await _db.transaction((transaction) async {
      // Resolve and confirm every submitted food before creating even the
      // first meal row. The returned objects are reused below, which binds
      // every new snapshot to the exact catalog records that were reviewed.
      final foodsById = await _reviewAcknowledgedMealFoods(transaction, [
        for (final meal in meals) ...meal.items,
      ], acknowledgement);
      for (final meal in meals) {
        final mealId = _uuid.v7();
        final eatenAt = meal.eatenAt.toUtc();
        await transaction.insert('meals', {
          'id': mealId,
          'label': meal.label,
          'eaten_at': eatenAt.toIso8601String(),
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'metadata_json': jsonEncode({'slot': meal.slot?.name}),
        });
        for (final item in meal.items) {
          final storedFood = await _foodForMealItem(
            transaction,
            item.food.id,
            foodsById,
          );
          await transaction.insert('meal_items', {
            'id': _uuid.v7(),
            'meal_id': mealId,
            'food_id': storedFood.id,
            'grams': item.grams,
            'food_snapshot_json': _foodSnapshot(storedFood),
          });
          await _recordFoodUse(
            transaction,
            foodId: storedFood.id,
            eatenAt: eatenAt,
            grams: item.grams,
          );
        }
      }
    });
  }

  /// Repeats the local meal safety review at the durable write boundary.
  ///
  /// The optional acknowledgement distinguishes controller-mediated writes
  /// from established direct repository callers. A direct write may retain
  /// that compatibility only when no unsupported eating profile is selected;
  /// otherwise it must carry the same current acknowledgement as every UI
  /// path. Both paths still resolve foods from the transaction before
  /// snapshots are written.
  Future<Map<String, Food>> _reviewAcknowledgedMealFoods(
    Transaction transaction,
    List<MealItem> items,
    MealEntryAcknowledgement? acknowledgement,
  ) async {
    if (acknowledgement == null) {
      // Keep direct callers compatible with the legacy no-review API, while
      // still resolving every catalog row before a meal row can be inserted.
      // This also avoids letting a missing or retired food evade the durable
      // write boundary merely because the caller has no acknowledgement.
      final currentFoodsById = <String, Food>{};
      for (final item in items) {
        await _foodForMealItem(transaction, item.food.id, currentFoodsById);
      }
      final profile = await _profileForAcknowledgedMealReview(
        transaction,
        rejectMalformed: true,
      );
      if (profile != null &&
          const FoodSafetyScreening().hasUnsupportedEatingProfile(profile)) {
        throw StateError(
          'An unsupported eating profile requires a current meal acknowledgement',
        );
      }
      return currentFoodsById;
    }

    final currentFoodsById = <String, Food>{};
    final unavailableFoodIds = <String>{};
    final currentItems = <MealItem>[];
    for (final item in items) {
      final foodId = CatalogText.requireIdentifier(
        item.food.id,
        field: 'foodId',
      );
      final currentFood = await _acknowledgedMealFood(
        transaction,
        foodId,
        currentFoodsById,
        unavailableFoodIds,
      );
      currentItems.add(
        currentFood == null
            ? item
            : MealItem(
                food: currentFood,
                grams: item.grams,
                mealItemId: item.mealItemId,
              ),
      );
    }

    final review = const MealEntrySafetyReviewService().assess(
      items: currentItems,
      profile: await _profileForAcknowledgedMealReview(transaction),
      unavailableFoodIds: unavailableFoodIds,
    );
    MealEntryPersistenceGate.requireCurrentAcknowledgement(
      review,
      acknowledgement,
    );
    // The controller also supplies a synthetic acknowledgement for an entry
    // that did not need a visible confirmation. At the transaction boundary
    // it still proves which exact local review preceded this write.
    if (acknowledgement.confirmationFingerprint !=
        review.confirmationFingerprint) {
      throw MealEntryReviewRequired(review);
    }
    return currentFoodsById;
  }

  /// Returns a current food for the transaction review, treating malformed,
  /// missing, and retired rows as unavailable rather than leaking a raw
  /// storage error past the confirmation helper.
  Future<Food?> _acknowledgedMealFood(
    Transaction transaction,
    String foodId,
    Map<String, Food> currentFoodsById,
    Set<String> unavailableFoodIds,
  ) async {
    if (unavailableFoodIds.contains(foodId)) return null;
    final cached = currentFoodsById[foodId];
    if (cached != null) return cached;
    try {
      final food = await _foodForMealItem(
        transaction,
        foodId,
        currentFoodsById,
      );
      _validateFood(food);
      if (food.id != foodId) {
        currentFoodsById.remove(foodId);
        unavailableFoodIds.add(foodId);
        return null;
      }
      return food;
    } on Object catch (error) {
      if (!_isMalformedCurrentMealRecord(error)) rethrow;
      unavailableFoodIds.add(foodId);
      return null;
    }
  }

  /// A damaged profile has the same safe result as a missing profile for an
  /// acknowledged write: no current review can authorize the diary entry.
  /// Direct legacy writes can request a hard rejection so corruption is not
  /// mistaken for a deliberately absent profile.
  Future<UserProfile?> _profileForAcknowledgedMealReview(
    Transaction transaction, {
    bool rejectMalformed = false,
  }) async {
    final rows = await transaction.query('profiles', limit: 1);
    if (rows.isEmpty) return null;
    try {
      return UserProfile.fromMap(rows.first);
    } on Object catch (error) {
      if (!_isMalformedCurrentMealRecord(error)) rethrow;
      if (rejectMalformed) {
        throw StateError('The current profile cannot be reviewed');
      }
      return null;
    }
  }

  bool _isMalformedCurrentMealRecord(Object error) =>
      error is ArgumentError ||
      error is FormatException ||
      error is StateError ||
      error is TypeError;

  Future<Food> _foodForMealItem(
    Transaction transaction,
    String id,
    Map<String, Food> cache,
  ) async {
    final normalizedId = CatalogText.requireIdentifier(id, field: 'foodId');
    final cached = cache[normalizedId];
    if (cached != null) return cached;
    final rows = await transaction.query(
      'foods',
      where: 'id = ?',
      whereArgs: [normalizedId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw ArgumentError.value(id, 'foodId', 'food does not exist');
    }
    final food = await _hydrateFoodAllergenReviewAuthority(
      transaction,
      Food.fromMap(rows.single),
    );
    if (FoodCatalogSources.isRetiredBundledFood(food.source)) {
      throw ArgumentError.value(id, 'foodId', 'food is no longer available');
    }
    cache[normalizedId] = food;
    return food;
  }

  String _foodSnapshot(Food food) =>
      encodeFoodSnapshot(food.withoutLocalAllergenReviewAuthority());

  Future<void> _recordFoodUse(
    Transaction transaction, {
    required String foodId,
    required DateTime eatenAt,
    required double grams,
  }) async {
    final existing = await transaction.query(
      'food_preferences',
      where: 'food_id = ?',
      whereArgs: [foodId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await transaction.insert('food_preferences', {
        'food_id': foodId,
        'is_favorite': 0,
        'last_used_at': eatenAt.toIso8601String(),
        'use_count': 1,
        'last_amount': grams,
      });
      return;
    }
    final current = existing.single;
    final lastUsedAt = _parseStoredDate(current['last_used_at']);
    final shouldReplaceLast =
        lastUsedAt == null || !lastUsedAt.isAfter(eatenAt);
    final useCount = (current['use_count'] as num?)?.toInt() ?? 0;
    await transaction.update(
      'food_preferences',
      {
        'last_used_at': shouldReplaceLast
            ? eatenAt.toIso8601String()
            : current['last_used_at'],
        'last_amount': shouldReplaceLast ? grams : current['last_amount'],
        // Ranking metadata must remain portable through the bounded backup
        // format. Saturation is sufficient once a food is already very common.
        'use_count': useCount >= _maximumFoodPreferenceUseCount
            ? _maximumFoodPreferenceUseCount
            : useCount + 1,
      },
      where: 'food_id = ?',
      whereArgs: [foodId],
    );
  }

  QuickNutritionEntry _validatedQuickNutritionEntry(
    QuickNutritionEntry entry,
  ) => QuickNutritionEntry(
    energyKcal: entry.energyKcal,
    proteinG: entry.proteinG,
    carbsG: entry.carbsG,
    fatG: entry.fatG,
  );

  void _validateQuickNutritionMealDetails({
    required DateTime eatenAt,
    required String? label,
  }) {
    final now = DateTime.now().toUtc();
    final storedEatenAt = eatenAt.toUtc();
    if (storedEatenAt.year < 2000 || storedEatenAt.year > 2100) {
      throw ArgumentError.value(eatenAt, 'eatenAt', 'invalid date');
    }
    if (storedEatenAt.isAfter(now)) {
      throw ArgumentError.value(
        eatenAt,
        'eatenAt',
        'Meal entries cannot be recorded in the future',
      );
    }
    if (label != null) {
      CatalogText.requireDisplayText(label, field: 'label', maximum: 200);
    }
  }

  Future<void> _requireCurrentQuickNutritionAcknowledgement(
    Transaction transaction, {
    required QuickNutritionEntry entry,
    required QuickNutritionAcknowledgement acknowledgement,
    required DateTime eatenAt,
    required MealSlot? slot,
    required String? label,
  }) async {
    final review = QuickNutritionReviewService().assess(
      entry: entry,
      profile: await _profileForAcknowledgedMealReview(transaction),
      eatenAt: eatenAt,
      slot: slot,
      label: label,
    );
    QuickNutritionPersistenceGate.requireCurrentAcknowledgement(
      review,
      acknowledgement,
    );
    if (acknowledgement.confirmationFingerprint !=
        review.confirmationFingerprint) {
      throw QuickNutritionReviewRequired(review);
    }
  }

  Map<String, Object?> _quickNutritionEntryRow(
    String mealId,
    QuickNutritionEntry entry,
  ) => {'meal_id': mealId, ..._quickNutritionEntryValues(entry)};

  Map<String, Object?> _quickNutritionEntryValues(QuickNutritionEntry entry) =>
      {
        'energy_kcal': entry.energyKcal,
        'protein_g': entry.proteinG,
        'carbs_g': entry.carbsG,
        'fat_g': entry.fatG,
      };

  void _validateMealWrites(List<MealWrite> meals) {
    if (meals.isEmpty || meals.length > 50) {
      throw ArgumentError.value(meals, 'meals', 'cannot be empty');
    }
    final now = DateTime.now();
    for (final meal in meals) {
      if (meal.items.isEmpty || meal.items.length > _maximumMealItemsPerWrite) {
        throw ArgumentError.value(meal.items, 'items', 'cannot be empty');
      }
      MealEntryPersistenceGate.validateItems(meal.items);
      if (meal.eatenAt.year < 2000 || meal.eatenAt.year > 2100) {
        throw ArgumentError.value(meal.eatenAt, 'eatenAt', 'invalid date');
      }
      if (meal.eatenAt.isAfter(now)) {
        throw ArgumentError.value(
          meal.eatenAt,
          'eatenAt',
          'Meal entries cannot be recorded in the future',
        );
      }
      if (meal.label != null) {
        CatalogText.requireDisplayText(
          meal.label!,
          field: 'label',
          maximum: 200,
        );
      }
      for (final item in meal.items) {
        try {
          CatalogText.requireIdentifier(item.food.id, field: 'foodId');
        } on ArgumentError {
          throw ArgumentError.value(item, 'items', 'invalid meal item');
        }
        if (!item.grams.isFinite || item.grams <= 0 || item.grams > 5000) {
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
      final mealId = row['id'];
      if (mealId is! String) {
        throw const FormatException('Invalid stored meal');
      }
      final items = await _db.rawQuery(
        '''
        SELECT mi.id AS meal_item_id, mi.food_id AS meal_food_id,
               mi.grams, mi.food_snapshot_json, f.*
        FROM meal_items mi
        JOIN foods f ON f.id = mi.food_id
        WHERE mi.meal_id = ?
        ORDER BY mi.rowid
        ''',
        [mealId],
      );
      final quickRows = await _db.query(
        'quick_nutrition_entries',
        where: 'meal_id = ?',
        whereArgs: [mealId],
        limit: 2,
      );
      if (quickRows.length > 1) {
        throw const FormatException('Invalid stored quick nutrition entry');
      }
      final quickNutrition = quickRows.isEmpty
          ? null
          : _quickNutritionEntryFromRow(
              quickRows.single,
              expectedMealId: mealId,
            );
      if (quickNutrition != null && items.isNotEmpty) {
        throw StateError(
          'A meal cannot contain food items and quick nutrition totals',
        );
      }
      result.add(
        Meal(
          id: mealId,
          label: row['label'] as String?,
          eatenAt: DateTime.parse(row['eaten_at']! as String).toLocal(),
          slot: _mealSlotFromMetadata(row['metadata_json'] as String?),
          items: items
              .map((item) {
                final mealItemId = item['meal_item_id'];
                return MealItem(
                  food: _foodFromMealItemRow(item),
                  grams: (item['grams'] as num).toDouble(),
                  mealItemId: mealItemId is String && mealItemId.isNotEmpty
                      ? mealItemId
                      : null,
                );
              })
              .toList(growable: false),
          quickNutrition: quickNutrition,
        ),
      );
    }
    return result.toList(growable: false);
  }

  QuickNutritionEntry _quickNutritionEntryFromRow(
    Map<String, Object?> row, {
    required String expectedMealId,
  }) {
    final storedMealId = row['meal_id'];
    if (storedMealId is! String || storedMealId != expectedMealId) {
      throw const FormatException('Invalid stored quick nutrition entry');
    }
    double? value(String field) {
      final raw = row[field];
      if (raw == null) return null;
      if (raw is! num) {
        throw const FormatException('Invalid stored quick nutrition entry');
      }
      return raw.toDouble();
    }

    try {
      return QuickNutritionEntry(
        energyKcal: value('energy_kcal'),
        proteinG: value('protein_g'),
        carbsG: value('carbs_g'),
        fatG: value('fat_g'),
      );
    } on ArgumentError {
      throw const FormatException('Invalid stored quick nutrition entry');
    }
  }

  Food _foodFromMealItemRow(Map<String, Object?> row) {
    final snapshot = _foodFromSnapshot(
      row['food_snapshot_json'],
      expectedFoodId: row['meal_food_id'] as String?,
    );
    if (snapshot == null) {
      // Current catalog data can still show the meal, but its categories must
      // not be treated as authoritative for medication-food review.
      return Food.fromMap(row).withUntrustedHistoricalSnapshot();
    }
    if (snapshot.englishDisplayName != null) {
      return snapshot;
    }
    try {
      final englishDisplayName = Food.fromMap(row).englishDisplayName;
      return englishDisplayName == null
          ? snapshot
          : snapshot.withEnglishDisplayName(englishDisplayName);
    } on Object {
      // A valid historical snapshot must remain readable even if the joined
      // current catalog row is malformed. This metadata is optional only.
      return snapshot;
    }
  }

  Food? _foodFromSnapshot(Object? raw, {required String? expectedFoodId}) {
    if (raw is! String || raw.isEmpty || !isFoodSnapshotWithinSizeLimit(raw)) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final food = Food.fromMap(Map<String, Object?>.from(decoded));
      if (food.id != expectedFoodId) return null;
      _validateFood(food);
      return food;
    } on Object {
      return null;
    }
  }

  Future<void> deleteMeal(String id) async {
    await _db.transaction((transaction) async {
      final itemRows = await transaction.query(
        'meal_items',
        columns: const ['food_id'],
        where: 'meal_id = ?',
        whereArgs: [id],
      );
      await transaction.delete('meals', where: 'id = ?', whereArgs: [id]);
      for (final foodId
          in itemRows
              .map((row) => row['food_id'])
              .whereType<String>()
              .toSet()) {
        await _refreshFoodUsage(transaction, foodId);
      }
      await transaction.delete('recommendations');
    });
    await audit('nutrition', 'meal_deleted');
  }

  Future<void> _refreshFoodUsage(Transaction transaction, String foodId) async {
    final countRows = await transaction.rawQuery(
      '''
      SELECT COUNT(*) AS use_count
      FROM meal_items mi
      JOIN meals m ON m.id = mi.meal_id
      WHERE mi.food_id = ?
      ''',
      [foodId],
    );
    final rawUseCount = (countRows.single['use_count'] as num?)?.toInt() ?? 0;
    // Deleting one meal recomputes history instead of decrementing. Keep the
    // resulting ranking metadata within the portable backup representation.
    final useCount = rawUseCount > _maximumFoodPreferenceUseCount
        ? _maximumFoodPreferenceUseCount
        : rawUseCount;
    final latestRows = await transaction.rawQuery(
      '''
      SELECT mi.grams, m.eaten_at
      FROM meal_items mi
      JOIN meals m ON m.id = mi.meal_id
      WHERE mi.food_id = ?
      ORDER BY m.eaten_at DESC, mi.rowid DESC
      LIMIT 1
      ''',
      [foodId],
    );
    final existing = await transaction.query(
      'food_preferences',
      where: 'food_id = ?',
      whereArgs: [foodId],
      limit: 1,
    );
    if (existing.isEmpty && useCount == 0) return;
    final latest = latestRows.firstOrNull;
    final values = {
      'last_used_at': latest?['eaten_at'],
      'use_count': useCount,
      'last_amount': latest?['grams'],
    };
    if (existing.isEmpty) {
      await transaction.insert('food_preferences', {
        'food_id': foodId,
        'is_favorite': 0,
        ...values,
      });
    } else {
      await transaction.update(
        'food_preferences',
        values,
        where: 'food_id = ?',
        whereArgs: [foodId],
      );
    }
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
      SELECT m.id AS summary_meal_id,
             mi.food_id AS meal_food_id,
             mi.grams,
             mi.food_snapshot_json,
             f.*
      FROM meals m
      JOIN meal_items mi ON mi.meal_id = m.id
      JOIN foods f ON f.id = mi.food_id
      WHERE m.eaten_at >= ? AND m.eaten_at < ?
      ''',
      [start.toUtc().toIso8601String(), end.toUtc().toIso8601String()],
    );
    var energy = 0.0;
    var protein = 0.0;
    var carbs = 0.0;
    var fat = 0.0;
    var fiber = 0.0;
    var estimatedItems = 0;
    final mealIds = <String>{};
    final foodBackedMealIds = <String>{};
    final micronutrients = <NutrientType, double>{};
    for (final row in rows) {
      final mealId = row['summary_meal_id'];
      if (mealId is String) foodBackedMealIds.add(mealId);
      final grams = (row['grams'] as num?)?.toDouble();
      if (grams == null || !grams.isFinite || grams <= 0) continue;
      if (mealId is String) mealIds.add(mealId);
      final food = _foodFromMealItemRow(row);
      final factor = grams / 100;
      energy += food.energyKcal * factor;
      protein += food.proteinG * factor;
      carbs += food.carbsG * factor;
      fat += food.fatG * factor;
      fiber += food.fiberG * factor;
      if (food.confidence == DataConfidence.estimated) estimatedItems++;
      for (final entry in food.micronutrients.entries) {
        micronutrients.update(
          entry.key,
          (amount) => amount + entry.value * factor,
          ifAbsent: () => entry.value * factor,
        );
      }
    }
    final quickRows = await _db.rawQuery(
      '''
      SELECT q.meal_id, q.energy_kcal, q.protein_g, q.carbs_g, q.fat_g
      FROM quick_nutrition_entries q
      JOIN meals m ON m.id = q.meal_id
      WHERE m.eaten_at >= ? AND m.eaten_at < ?
      ''',
      [start.toUtc().toIso8601String(), end.toUtc().toIso8601String()],
    );
    final quickMealIds = <String>{};
    var incompleteQuickNutritionEntryCount = 0;
    var hasCompleteEnergyKcalData = true;
    var hasCompleteProteinData = true;
    var hasCompleteCarbsData = true;
    var hasCompleteFatData = true;
    for (final row in quickRows) {
      final mealId = row['meal_id'];
      if (mealId is! String ||
          !quickMealIds.add(mealId) ||
          foodBackedMealIds.contains(mealId)) {
        throw StateError(
          'A meal cannot contain food items and quick nutrition totals',
        );
      }
      final entry = _quickNutritionEntryFromRow(row, expectedMealId: mealId);
      energy += entry.energyKcal ?? 0;
      protein += entry.proteinG ?? 0;
      carbs += entry.carbsG ?? 0;
      fat += entry.fatG ?? 0;
      hasCompleteEnergyKcalData &= entry.hasKnownEnergyKcal;
      hasCompleteProteinData &= entry.hasKnownProtein;
      hasCompleteCarbsData &= entry.hasKnownCarbs;
      hasCompleteFatData &= entry.hasKnownFat;
      if (entry.hasUnknownMacronutrients) {
        incompleteQuickNutritionEntryCount++;
      }
    }
    return NutritionSummary(
      energyKcal: energy,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
      fiberG: fiber,
      mealCount: mealIds.length,
      estimatedItems: estimatedItems,
      micronutrients: micronutrients,
      quickNutritionEntryCount: quickMealIds.length,
      incompleteQuickNutritionEntryCount: incompleteQuickNutritionEntryCount,
      hasCompleteEnergyKcalData: hasCompleteEnergyKcalData,
      hasCompleteProteinData: hasCompleteProteinData,
      hasCompleteCarbsData: hasCompleteCarbsData,
      hasCompleteFatData: hasCompleteFatData,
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
          items: await Future.wait(
            itemRows.map(
              (item) async => MealItem(
                food: await _hydrateFoodAllergenReviewAuthority(
                  _db,
                  Food.fromMap(item),
                ),
                grams: (item['grams'] as num).toDouble(),
              ),
            ),
          ),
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
      final foodsById = <String, Food>{};
      final foodIds = <String>[];
      for (final item in recipe.items) {
        final food = await _foodForMealItem(
          transaction,
          item.food.id,
          foodsById,
        );
        foodIds.add(food.id);
      }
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
      for (var index = 0; index < recipe.items.length; index++) {
        final item = recipe.items[index];
        await transaction.insert('recipe_items', {
          'id': _uuid.v7(),
          'recipe_id': recipe.id,
          'food_id': foodIds[index],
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
    return Future.wait(
      rows.map(
        (row) async => PantryItem(
          id: row['pantry_id']! as String,
          food: await _hydrateFoodAllergenReviewAuthority(
            _db,
            Food.fromMap(row),
          ),
          grams: (row['pantry_grams'] as num).toDouble(),
          expiresOn: row['expires_on'] == null
              ? null
              : DateTime.parse(row['expires_on']! as String).toLocal(),
          updatedAt: DateTime.parse(
            row['pantry_updated_at']! as String,
          ).toLocal(),
        ),
      ),
    );
  }

  Future<void> savePantryItem(PantryItem item) async {
    await _db.transaction((transaction) async {
      final food = await _foodForMealItem(
        transaction,
        item.food.id,
        <String, Food>{},
      );
      await transaction.insert('pantry_items', {
        'id': item.id,
        'food_id': food.id,
        'grams': item.grams,
        'expires_on': item.expiresOn?.toUtc().toIso8601String(),
        'updated_at': item.updatedAt.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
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
    await _db.transaction((transaction) async {
      final plan = await transaction.query(
        'medications',
        where: 'id = ?',
        whereArgs: [value.medicationId],
        limit: 1,
      );
      if (plan.isEmpty) {
        throw StateError('Medication plan is not available for observation');
      }
      final medication = Medication.fromMap(plan.single);
      if (!medication.allowsObservationAt(value.recordedAt)) {
        throw MedicationObservationOutsidePlanWindow(value.medicationId);
      }
      await transaction.insert('medication_observations', {
        'id': value.id,
        'medication_id': value.medicationId,
        'recorded_at': value.recordedAt.toUtc().toIso8601String(),
        'text': value.text,
        'severity': value.severity,
      });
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
      int schemaVersion,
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
        schemaVersion: 1,
      );
    }
    final storedPack = pack.first;
    final storedProfessionalVersion = storedPack['professional_version'];
    final professionalVersion = storedProfessionalVersion is String
        ? storedProfessionalVersion
        : null;
    final storedExpiresAt = storedPack['expires_at'];
    final expiresAt = storedExpiresAt is String
        ? DateTime.tryParse(storedExpiresAt)?.toUtc()
        : null;
    final rows = await _db.query('safety_rules');
    final schemaVersion = storedPack['schema_version'] ?? 1;
    final unavailable = (
      rules: const <SafetyRule>[],
      isCurrent: false,
      professionalVersion: professionalVersion,
      expiresAt: expiresAt,
      schemaVersion: 1,
    );
    if (expiresAt == null || professionalVersion == null) return unavailable;
    if (schemaVersion is! int ||
        !SafetyRuleValidation.supportedPackSchemaVersions.contains(
          schemaVersion,
        ) ||
        (schemaVersion == 1 && _hasLegacyAtcSubject(rows))) {
      return unavailable;
    }
    final rules = _parseStoredSafetyRules(rows, schemaVersion: schemaVersion);
    if (rules == null) return unavailable;
    final current = expiresAt.isAfter(DateTime.now().toUtc());
    return (
      rules: rules,
      isCurrent: current,
      professionalVersion: professionalVersion,
      expiresAt: expiresAt,
      schemaVersion: schemaVersion,
    );
  }

  Future<void> installSafetyRules(
    Map<String, Object?> manifest,
    List<SafetyRule> rules,
  ) async {
    final schemaVersion = manifest['schemaVersion'];
    if (schemaVersion is! int ||
        !SafetyRuleValidation.supportedPackSchemaVersions.contains(
          schemaVersion,
        )) {
      throw ArgumentError.value(
        schemaVersion,
        'manifest.schemaVersion',
        'unsupported safety pack schema',
      );
    }
    for (final rule in rules) {
      final issue = SafetyRuleValidation.issueFor(
        rule,
        schemaVersion: schemaVersion,
      );
      if (issue != null) {
        throw ArgumentError.value(rule, 'rules', issue);
      }
    }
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
        'schema_version': schemaVersion,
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
      'schema_version': schemaVersion,
      'rule_count': rules.length,
    });
  }

  Future<List<Medication>> listMedications() async {
    final rows = await _db.query('medications', orderBy: 'name COLLATE NOCASE');
    return rows.map(Medication.fromMap).toList();
  }

  /// Estimates remaining locally documented package units for plans that have
  /// an explicit supply snapshot. The calculation deliberately counts only
  /// later local records marked Taken; it does not infer missed doses,
  /// prescriptions, or a clinical refill date.
  Future<Map<String, MedicationSupplyEstimate>> medicationSupplyEstimates(
    Iterable<Medication> medications,
  ) async {
    final tracked = [
      for (final medication in medications)
        if (medication.supply != null) medication,
    ];
    // This also keeps existing lightweight repository fakes usable when no
    // plan has opted into local supply tracking.
    if (tracked.isEmpty) return const {};

    final estimates = <String, MedicationSupplyEstimate>{};
    for (final medication in tracked) {
      final snapshot = medication.supply!;
      final rows = await _db.rawQuery(
        '''
          SELECT COUNT(*) AS taken_count
          FROM intake_events
          WHERE medication_id = ?
            AND status = ?
            AND recorded_at > ?
        ''',
        [
          medication.id,
          IntakeStatus.taken.name,
          snapshot.documentedAt.toUtc().toIso8601String(),
        ],
      );
      if (rows.length != 1 || rows.single['taken_count'] is! int) {
        throw StateError('Could not read documented medication supply');
      }
      final takenCount = rows.single['taken_count']! as int;
      if (takenCount < 0) {
        throw StateError('Could not read documented medication supply');
      }
      estimates[medication.id] = MedicationSupplyEstimate.fromMedication(
        medication,
        recordedTakenIntakes: takenCount,
      );
    }
    return Map<String, MedicationSupplyEstimate>.unmodifiable(estimates);
  }

  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    final normalizedMedication = _normalizedMedicationForStorage(medication);
    final values = normalizedMedication.toMap();
    final updateValues = Map<String, Object?>.of(values)
      ..remove('id')
      // An edit must not rewrite a medication's original creation time.
      ..remove('created_at');
    await _db.transaction((transaction) async {
      final existing = await transaction.query(
        'medications',
        where: 'id = ?',
        whereArgs: [normalizedMedication.id],
        limit: 1,
      );
      if (existing.isEmpty) {
        if (intent != MedicationSaveIntent.create) {
          throw StateError('Medication plan does not exist');
        }
        if (normalizedMedication.archivedAt != null) {
          throw ArgumentError.value(
            medication.archivedAt,
            'archivedAt',
            'may only be set by archiveMedication',
          );
        }
        await transaction.insert('medications', values);
        await _replaceMedicationPersonalSearchTerms(
          transaction,
          normalizedMedication,
        );
        return;
      }
      if (intent != MedicationSaveIntent.update) {
        throw StateError('Medication plan already exists');
      }
      // Do not use REPLACE here: SQLite implements it as a delete followed by
      // an insert, which would activate the child tables' ON DELETE CASCADE.
      // An archived plan is a read-only historical record. Its lifecycle
      // marker may only be written once by archiveMedication below.
      if (existing.single['archived_at'] != null) {
        throw MedicationPlanArchived(normalizedMedication.id);
      }
      if (normalizedMedication.archivedAt != null) {
        throw ArgumentError.value(
          medication.archivedAt,
          'archivedAt',
          'may only be set by archiveMedication',
        );
      }
      updateValues['archived_at'] = null;
      final documentedIntakes = await transaction.query(
        'intake_events',
        columns: const ['id'],
        where: 'medication_id = ?',
        whereArgs: [normalizedMedication.id],
        limit: 1,
      );
      if (documentedIntakes.isNotEmpty &&
          _changesDocumentedMedicationPlan(
            Medication.fromMap(existing.single),
            normalizedMedication,
          )) {
        throw MedicationPlanHistoryLocked(normalizedMedication.id);
      }
      await transaction.update(
        'medications',
        updateValues,
        where: 'id = ?',
        whereArgs: [normalizedMedication.id],
      );
      await _replaceMedicationPersonalSearchTerms(
        transaction,
        normalizedMedication,
      );
    });
    try {
      await audit('medication', 'schedule_saved');
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        MedicationSaveCommittedAuditFailed(error),
        stackTrace,
      );
    }
  }

  /// Ends active tracking without deleting a plan or its linked history.
  ///
  /// The first archive timestamp is retained so repeated taps cannot rewrite
  /// the documented lifecycle. Without an explicit [archivedAt], the marker
  /// is chosen inside the write transaction, after earlier intake writes have
  /// completed. A non-null legacy or malformed marker is treated as already
  /// archived, which is safer than scheduling it again.
  Future<bool> archiveMedication(String id, [DateTime? archivedAt]) async {
    final medicationId = CatalogText.requireIdentifier(
      id,
      field: 'medicationId',
      maximum: MedicationEntryValidator.maximumIdLength,
    );
    final requestedTimestamp = archivedAt?.toUtc();
    final changed = await _db.transaction((transaction) async {
      final timestamp = requestedTimestamp ?? DateTime.now().toUtc();
      if (timestamp.year < 2000 || timestamp.year > 2100) {
        throw ArgumentError.value(
          archivedAt,
          'archivedAt',
          'must be a supported timestamp',
        );
      }
      if (requestedTimestamp != null &&
          requestedTimestamp.isAfter(DateTime.now().toUtc())) {
        throw ArgumentError.value(
          archivedAt,
          'archivedAt',
          'must not be in the future',
        );
      }
      final rows = await transaction.query(
        'medications',
        columns: const ['archived_at', 'created_at'],
        where: 'id = ?',
        whereArgs: [medicationId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Medication plan does not exist');
      }
      if (rows.single['archived_at'] != null) return false;
      final createdAtText = rows.single['created_at'];
      final createdAt = createdAtText is String
          ? DateTime.tryParse(createdAtText)
          : null;
      if (createdAt == null) {
        throw StateError('Medication plan has an invalid creation timestamp');
      }
      if (timestamp.isBefore(createdAt.toUtc())) {
        throw ArgumentError.value(
          archivedAt,
          'archivedAt',
          'must not precede the plan creation time',
        );
      }
      final updated = await transaction.update(
        'medications',
        {'archived_at': timestamp.toIso8601String()},
        where: 'id = ?',
        whereArgs: [medicationId],
      );
      if (updated != 1) {
        throw StateError('Medication plan could not be archived');
      }
      await transaction.delete('recommendations');
      await _synchronizeMedicationPersonalSearchTerms(transaction);
      return true;
    });
    if (changed) await audit('medication', 'schedule_archived');
    return changed;
  }

  /// Permanently removes a plan and its database-cascaded child history.
  /// Presentation code must expose this only through explicit confirmation.
  Future<void> permanentlyDeleteMedication(String id) async {
    await _db.transaction((transaction) async {
      final deleted = await transaction.delete(
        'medications',
        where: 'id = ?',
        whereArgs: [id],
      );
      await transaction.delete('recommendations');
      if (deleted > 0) {
        await _synchronizeMedicationPersonalSearchTerms(transaction);
      }
    });
    await audit('medication', 'schedule_deleted');
  }

  /// Backward-compatible storage alias. New presentation flows must use
  /// [permanentlyDeleteMedication] so their destructive intent is explicit.
  @Deprecated('Use permanentlyDeleteMedication for explicit destructive use.')
  Future<void> deleteMedication(String id) => permanentlyDeleteMedication(id);

  Future<void> recordIntake({
    required Medication medication,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    final scheduleSlots = const MedicationEntryValidator()
        .normalizeScheduleSlots(medication);
    await _recordIntakeForSlot(
      medication: medication,
      slot: scheduleSlots.first,
      day: day,
      status: status,
    );
  }

  /// Records one explicitly chosen daily plan time.
  ///
  /// The slot has to belong to [medication], so callers cannot accidentally
  /// document an intake for an arbitrary time. Existing scalar callers should
  /// use [recordIntake], which keeps recording the first effective slot.
  /// Later planned times on the current day are rejected until their own
  /// documented time arrives, preventing a plan from being pre-recorded.
  Future<MedicationIntakeWriteResult> recordIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required IntakeStatus status,
  }) => _recordIntakeForSlot(
    medication: medication,
    slot: slot,
    day: day,
    status: status,
  );

  /// Restores a just-recorded current intake only while it still refers to the
  /// same immutable event. This prevents a stale Undo action from changing a
  /// later explicit intake choice for the same plan time.
  Future<bool> restoreIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required String expectedEventId,
    required MedicationIntakePreviousEvent? previousEvent,
  }) async {
    if (expectedEventId.trim().isEmpty || expectedEventId.length > 160) {
      throw ArgumentError.value(
        expectedEventId,
        'expectedEventId',
        'must be a non-empty identifier',
      );
    }
    final restoredPreviousEvent = previousEvent == null
        ? null
        : _validatedPreviousIntakeEvent(previousEvent);
    if (restoredPreviousEvent?.id == expectedEventId) {
      throw ArgumentError.value(
        previousEvent,
        'previousEvent',
        'must refer to the record replaced by this event',
      );
    }
    final restored = await _db.transaction((transaction) async {
      final resolved = await _storedMedicationIntakeSlot(
        transaction,
        medicationId: medication.id,
        requestedSlot: slot,
        day: day,
      );
      final scheduledAt = _scheduledIntakeAt(
        resolved.day,
        resolved.slot,
      ).toUtc().toIso8601String();
      final whereArgs = [expectedEventId, resolved.medication.id, scheduledAt];
      return restoredPreviousEvent == null
          ? transaction.delete(
              'intake_events',
              where: 'id = ? AND medication_id = ? AND scheduled_at = ?',
              whereArgs: whereArgs,
            )
          : transaction.update(
              'intake_events',
              {
                'id': restoredPreviousEvent.id,
                'status': restoredPreviousEvent.status.name,
                'recorded_at': restoredPreviousEvent.recordedAt,
              },
              where: 'id = ? AND medication_id = ? AND scheduled_at = ?',
              whereArgs: whereArgs,
            );
    });
    if (restored > 0) {
      await audit('medication', 'intake_restored');
    }
    return restored > 0;
  }

  Future<MedicationIntakeWriteResult> _recordIntakeForSlot({
    required Medication medication,
    required MedicationScheduleSlot slot,
    required DateTime day,
    required IntakeStatus status,
  }) async {
    // Use one local clock reading for the day boundary, due check, and stored
    // timestamp. A write straddling midnight must not be validated against
    // one day and stored as another.
    final now = _clock().toLocal();
    final writeResult = await _db.transaction((transaction) async {
      final resolved = await _storedMedicationIntakeSlot(
        transaction,
        medicationId: medication.id,
        requestedSlot: slot,
        day: day,
        now: now,
      );
      final scheduledAt = _scheduledIntakeAt(resolved.day, resolved.slot);
      if (!resolved.slot.isDueOnLocalDay(resolved.day, now)) {
        throw MedicationIntakeNotDueYet(
          medicationId: resolved.medication.id,
          scheduledAt: scheduledAt,
        );
      }
      final scheduledAtText = scheduledAt.toUtc().toIso8601String();
      final priorRows = await transaction.query(
        'intake_events',
        columns: const ['id', 'status', 'recorded_at'],
        where: 'medication_id = ? AND scheduled_at = ?',
        whereArgs: [resolved.medication.id, scheduledAtText],
        limit: 1,
      );
      final previousEvent = priorRows.isEmpty
          ? null
          : _previousIntakeEventFromRow(priorRows.single);
      final eventId = _uuid.v7();
      await transaction.insert('intake_events', {
        'id': eventId,
        'medication_id': resolved.medication.id,
        'scheduled_at': scheduledAtText,
        'recorded_at': now.toUtc().toIso8601String(),
        'status': status.name,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return MedicationIntakeWriteResult(
        eventId: eventId,
        previousEvent: previousEvent,
      );
    });
    await audit('medication', 'intake_recorded', {'status': status.name});
    return writeResult;
  }

  /// Resolves a write against the current durable plan inside the same
  /// transaction as the intake mutation. Callers can hold stale model objects
  /// while a plan is archived or revised, so their fields are never authority
  /// for a current-day intake or Undo action.
  Future<({Medication medication, MedicationScheduleSlot slot, DateTime day})>
  _storedMedicationIntakeSlot(
    Transaction transaction, {
    required String medicationId,
    required MedicationScheduleSlot requestedSlot,
    required DateTime day,
    DateTime? now,
  }) async {
    final currentLocalTime = (now ?? _clock()).toLocal();
    final currentDay = localDayStart(currentLocalTime);
    final documentedDay = localDayStart(day.toLocal());
    if (documentedDay != currentDay) {
      throw ArgumentError.value(
        day,
        'day',
        'Intake documentation is available only for the current local day',
      );
    }
    final rows = await transaction.query(
      'medications',
      where: 'id = ?',
      whereArgs: [medicationId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('Medication plan does not exist');
    }
    final storedMedication = Medication.fromMap(rows.single);
    if (!storedMedication.isActiveOn(documentedDay)) {
      throw StateError('Medication plan is not active today');
    }
    final storedSlots = const MedicationEntryValidator().normalizeScheduleSlots(
      storedMedication,
    );
    final storedSlot = _scheduleSlotForMedication(storedSlots, requestedSlot);
    return (medication: storedMedication, slot: storedSlot, day: documentedDay);
  }

  DateTime _scheduledIntakeAt(DateTime day, MedicationScheduleSlot slot) =>
      DateTime(day.year, day.month, day.day, slot.hour, slot.minute);

  MedicationIntakePreviousEvent _previousIntakeEventFromRow(
    Map<String, Object?> row,
  ) {
    final id = row['id'];
    final status = row['status'];
    final recordedAt = row['recorded_at'];
    if (id is! String || status is! String || recordedAt is! String) {
      throw const FormatException('Invalid stored intake record');
    }
    try {
      return _validatedPreviousIntakeEvent(
        MedicationIntakePreviousEvent(
          id: id,
          status: IntakeStatus.values.byName(status),
          recordedAt: recordedAt,
        ),
      );
    } on ArgumentError {
      throw const FormatException('Invalid stored intake record');
    }
  }

  MedicationIntakePreviousEvent _validatedPreviousIntakeEvent(
    MedicationIntakePreviousEvent event,
  ) {
    final id = CatalogText.requireIdentifier(
      event.id,
      field: 'previousIntakeEventId',
    );
    final recordedAt = event.recordedAt;
    final parsedRecordedAt = DateTime.tryParse(recordedAt);
    if (id != event.id ||
        parsedRecordedAt == null ||
        parsedRecordedAt.toUtc().toIso8601String() != recordedAt) {
      throw ArgumentError.value(
        event,
        'previousEvent',
        'must contain a canonical stored intake record',
      );
    }
    return MedicationIntakePreviousEvent(
      id: id,
      status: event.status,
      recordedAt: recordedAt,
    );
  }

  /// Returns every recorded daily plan time, keyed by medication and the
  /// local minute after midnight (0–1439). Historical scalar events naturally
  /// remain addressable at their recorded minute.
  Future<Map<String, Map<int, IntakeStatus>>>
  intakeStatusByScheduledMinuteForDay(DateTime day) async {
    final start = localDayStart(day);
    final end = localDayOffset(start, 1);
    final rows = await _db.query(
      'intake_events',
      where: 'scheduled_at >= ? AND scheduled_at < ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
      ],
      orderBy: 'scheduled_at ASC',
    );
    final statuses = <String, Map<int, IntakeStatus>>{};
    for (final row in rows) {
      final scheduledAt = DateTime.parse(
        row['scheduled_at']! as String,
      ).toLocal();
      final medicationId = row['medication_id']! as String;
      statuses.putIfAbsent(
        medicationId,
        () => <int, IntakeStatus>{},
      )[scheduledAt.hour * 60 + scheduledAt.minute] = IntakeStatus.values
          .byName(row['status']! as String);
    }
    return Map<String, Map<int, IntakeStatus>>.unmodifiable({
      for (final entry in statuses.entries)
        entry.key: Map<int, IntakeStatus>.unmodifiable(entry.value),
    });
  }

  /// Compatibility view for a one-time daily plan. For a multi-time plan it
  /// exposes the earliest recorded scheduled minute; use
  /// [intakeStatusByScheduledMinuteForDay] when every time matters.
  Future<Map<String, IntakeStatus>> intakeStatusForDay(DateTime day) async {
    final statuses = await intakeStatusByScheduledMinuteForDay(day);
    final compatibilityStatuses = <String, IntakeStatus>{};
    for (final entry in statuses.entries) {
      final minutes = entry.value.keys.toList()..sort();
      if (minutes.isNotEmpty) {
        compatibilityStatuses[entry.key] = entry.value[minutes.first]!;
      }
    }
    return Map<String, IntakeStatus>.unmodifiable(compatibilityStatuses);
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
    final reportNow = _clock().toLocal();
    final currentDay = localDayStart(reportNow);
    final start = localDayOffset(reportEnd, -6);
    var energy = 0.0;
    var protein = 0.0;
    var fiber = 0.0;
    var mealDays = 0;
    var foodBackedMealDays = 0;
    var estimatedItems = 0;
    var micronutrientDataDays = 0;
    var quickNutritionEntryCount = 0;
    var incompleteQuickNutritionEntryCount = 0;
    var hasCompleteEnergyKcalData = true;
    var hasCompleteProteinData = true;
    var hasCompleteCarbsData = true;
    var hasCompleteFatData = true;
    final micronutrients = <NutrientType, double>{};
    for (var offset = 0; offset < 7; offset++) {
      final day = localDayOffset(start, offset);
      final summary = await nutritionSummary(day, localDayOffset(day, 1));
      energy += summary.energyKcal;
      protein += summary.proteinG;
      fiber += summary.fiberG;
      estimatedItems += summary.estimatedItems;
      quickNutritionEntryCount += summary.quickNutritionEntryCount;
      incompleteQuickNutritionEntryCount +=
          summary.incompleteQuickNutritionEntryCount;
      hasCompleteEnergyKcalData &= summary.hasCompleteEnergyKcalData;
      hasCompleteProteinData &= summary.hasCompleteProteinData;
      hasCompleteCarbsData &= summary.hasCompleteCarbsData;
      hasCompleteFatData &= summary.hasCompleteFatData;
      if (summary.micronutrients.isNotEmpty) micronutrientDataDays++;
      for (final entry in summary.micronutrients.entries) {
        micronutrients.update(
          entry.key,
          (amount) => amount + entry.value,
          ifAbsent: () => entry.value,
        );
      }
      if (summary.recordedEntryCount > 0) mealDays++;
      // Quick totals document a day, but cannot make a food-level meal
      // complete because their ingredients and fibre remain unknown.
      if (summary.mealCount > 0) foodBackedMealDays++;
    }
    final medications = await listMedications();
    final expectedOccurrences = <({String medicationId, String scheduledAt})>{};
    for (final medication in medications) {
      for (var offset = 0; offset < 7; offset++) {
        final day = localDayOffset(start, offset);
        for (final slot in medication.dailyScheduleSlots) {
          final scheduledAt = DateTime(
            day.year,
            day.month,
            day.day,
            slot.hour,
            slot.minute,
          );
          final isUndueCurrentOccurrence =
              day == currentDay && !slot.isDueOnLocalDay(day, reportNow);
          if (medication.isHistoricalOccurrenceEligibleAt(scheduledAt) &&
              !isUndueCurrentOccurrence) {
            expectedOccurrences.add((
              medicationId: medication.id,
              scheduledAt: scheduledAt.toUtc().toIso8601String(),
            ));
          }
        }
      }
    }
    final intakeRows = await _db.query(
      'intake_events',
      columns: const ['medication_id', 'scheduled_at', 'status'],
      where: 'scheduled_at >= ? AND scheduled_at < ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        localDayOffset(reportEnd, 1).toUtc().toIso8601String(),
      ],
    );
    final takenOccurrences = <({String medicationId, String scheduledAt})>{};
    for (final row in intakeRows) {
      if (row['status'] != IntakeStatus.taken.name) continue;
      final medicationId = row['medication_id'];
      final storedScheduledAt = row['scheduled_at'];
      if (medicationId is! String || storedScheduledAt is! String) continue;
      final scheduledAt = DateTime.tryParse(storedScheduledAt);
      if (scheduledAt == null) continue;
      final occurrence = (
        medicationId: medicationId,
        scheduledAt: scheduledAt.toUtc().toIso8601String(),
      );
      if (expectedOccurrences.contains(occurrence)) {
        takenOccurrences.add(occurrence);
      }
    }
    final taken = takenOccurrences.length;
    final possible = expectedOccurrences.length;
    // The numerator is a subset of expected occurrence keys. Corrupt or
    // legacy rows outside the current documented plan cannot inflate it.
    final adherenceAssessable = possible > 0;
    final averageProtein = protein / 7;
    final averageFiber = fiber / 7;
    final profile = await getProfile();
    final priorities = <String>[
      if (foodBackedMealDays < 5)
        'Mahlzeiten an mehr Tagen vollständig erfassen',
      if (hasCompleteProteinData &&
          averageProtein < (profile?.proteinTarget ?? 70))
        'Proteinversorgung regelmäßig ergänzen',
      // Quick totals never include fibre, so a fibre deficit would be an
      // unsupported inference whenever one is present in the period.
      if (quickNutritionEntryCount == 0 &&
          averageFiber < (profile?.fiberTarget ?? 25))
        'Ballaststoff- und Gemüsevielfalt erhöhen',
      if (adherenceAssessable && taken / possible < 0.8)
        'Einnahmen konsistenter dokumentieren',
    ].take(3).toList();
    if (priorities.isEmpty) priorities.add('Bestehende Routinen beibehalten');
    return WeeklyReport(
      start: start,
      end: end,
      averageEnergy: energy / 7,
      averageProtein: averageProtein,
      averageFiber: averageFiber,
      adherencePercent: adherenceAssessable ? taken / possible * 100 : 0,
      adherenceAssessable: adherenceAssessable,
      mealDays: mealDays,
      foodBackedMealDays: foodBackedMealDays,
      priorities: priorities,
      limitations: [
        if (foodBackedMealDays < 7)
          'Nicht alle Tage enthalten vollständige Mahlzeiten',
        if (estimatedItems > 0) '$estimatedItems Lebensmittel wurden geschätzt',
        if (possible == 0)
          'Keine Einnahmepläne für eine Adhärenzbewertung vorhanden',
      ],
      averageMicronutrients: {
        for (final entry in micronutrients.entries) entry.key: entry.value / 7,
      },
      micronutrientDataDays: micronutrientDataDays,
      quickNutritionEntryCount: quickNutritionEntryCount,
      incompleteQuickNutritionEntryCount: incompleteQuickNutritionEntryCount,
      hasCompleteEnergyKcalData: hasCompleteEnergyKcalData,
      hasCompleteProteinData: hasCompleteProteinData,
      hasCompleteCarbsData: hasCompleteCarbsData,
      hasCompleteFatData: hasCompleteFatData,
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

  Future<List<CycleEntry>> listCycleEntries(
    DateTime start,
    DateTime end,
  ) async {
    final localStart = localDayStart(start);
    final localEnd = localDayStart(end);
    if (!localEnd.isAfter(localStart) ||
        localEnd.difference(localStart).inDays > 3660) {
      throw ArgumentError('Invalid cycle entry range');
    }
    final rows = await _db.query(
      'cycle_entries',
      where: 'local_date >= ? AND local_date < ?',
      whereArgs: [cycleDateKey(localStart), cycleDateKey(localEnd)],
      orderBy: 'local_date DESC',
    );
    return rows.map(_cycleEntryFromMap).toList(growable: false);
  }

  Future<void> saveCycleEntry(CycleEntry entry) async {
    if (entry.date.isAfter(localDayStart(_clock()))) {
      throw ArgumentError.value(entry.date, 'date', 'cannot be in the future');
    }
    final now = _clock().toUtc().toIso8601String();
    final existing = await _db.query(
      'cycle_entries',
      columns: const ['id', 'created_at'],
      where: 'local_date = ?',
      whereArgs: [cycleDateKey(entry.date)],
      limit: 1,
    );
    final row = _cycleEntryToMap(
      entry,
      createdAt: existing.firstOrNull?['created_at'] as String? ?? now,
      updatedAt: now,
    );
    if (existing.isEmpty) {
      await _db.insert('cycle_entries', row);
    } else {
      await _db.update(
        'cycle_entries',
        {...row, 'id': existing.single['id']},
        where: 'local_date = ?',
        whereArgs: [cycleDateKey(entry.date)],
      );
    }
    await audit('cycle', 'entry_saved');
  }

  Future<void> deleteCycleEntry(String id) async {
    if (id.trim() != id || id.isEmpty || id.length > 160) {
      throw ArgumentError.value(id, 'id', 'must be a valid identifier');
    }
    final deleted = await _db.delete(
      'cycle_entries',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted > 0) await audit('cycle', 'entry_deleted');
  }

  /// Saves only an unresolved, yellow barcode scan from a generic caller.
  ///
  /// Resolved products must use [saveShoppingProductScan], which reads the
  /// current catalog product and profile inside its transaction. Label text
  /// must use [saveShoppingLabelScan]. This legacy model-shaped entry point
  /// deliberately ignores the caller-generated identifier and timestamp.
  Future<void> saveShoppingScan(ShoppingScan scan) async {
    if (scan.basis != ShoppingScanBasis.productData ||
        scan.verdict != ShoppingVerdict.unclear ||
        scan.matchedTerms.isNotEmpty ||
        scan.barcode == null ||
        scan.productId != null ||
        scan.productName != null ||
        scan.capturedLabelText != null) {
      throw ArgumentError.value(
        scan,
        'scan.basis',
        'generic saves only allow unresolved yellow barcode scans',
      );
    }
    await saveUnresolvedShoppingBarcodeScan(barcode: scan.barcode!);
  }

  /// Saves a current, catalog-bound product review.
  ///
  /// The submitted [product] only selects the record to review. Its displayed
  /// name, nutrients, safety metadata, and any caller-supplied verdict are
  /// never persisted. Within one transaction this reads the current product
  /// and profile, verifies that the barcode still belongs to that product,
  /// reads its private local review authority, re-screens it, and generates
  /// the history timestamp.
  Future<void> saveShoppingProductScan({
    required Food product,
    String? barcode,
  }) async {
    final productId = CatalogText.requireIdentifier(
      product.id,
      field: 'productId',
    );
    final submittedProductBarcode = product.barcode == null
        ? null
        : _requireShoppingBarcode(product.barcode!, field: 'product.barcode');
    final requestedBarcode = barcode == null
        ? submittedProductBarcode
        : _requireShoppingBarcode(barcode, field: 'barcode');
    if (requestedBarcode == null) {
      throw ArgumentError.value(
        barcode,
        'barcode',
        'a resolved product review requires its scanned barcode',
      );
    }
    if (submittedProductBarcode != null &&
        submittedProductBarcode != requestedBarcode) {
      throw ArgumentError.value(
        barcode,
        'barcode',
        'does not match the submitted product barcode',
      );
    }

    late final ShoppingScan savedScan;
    await _db.transaction((transaction) async {
      final rows = await transaction.query(
        'foods',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.length != 1) {
        throw StateError('The selected product is no longer available');
      }
      late Food currentProduct;
      try {
        currentProduct = Food.fromMap(rows.single);
        _validateFood(currentProduct);
      } on Object {
        // Do not turn malformed or stale catalog data into a trusted shopping
        // verdict. The caller can still save an unresolved barcode instead.
        throw StateError('The selected product can no longer be reviewed');
      }
      if (currentProduct.id != productId ||
          FoodCatalogSources.isRetiredBundledFood(currentProduct.source)) {
        throw StateError('The selected product is no longer available');
      }
      currentProduct = await _hydrateFoodAllergenReviewAuthority(
        transaction,
        currentProduct,
      );
      final currentBarcode = CatalogText.requireBarcode(currentProduct.barcode);
      if (currentBarcode == null || currentBarcode != requestedBarcode) {
        throw ArgumentError.value(
          barcode,
          'barcode',
          'does not belong to the selected current product',
        );
      }
      savedScan = ShoppingScan.reviewedProductData(
        id: _uuid.v7(),
        scannedAt: _clock().toUtc(),
        product: currentProduct,
        profile: await _profileForShoppingReview(transaction),
        barcode: currentBarcode,
      );
      await _insertShoppingScanRecord(transaction, savedScan);
    });
    await _auditShoppingScanSaved(savedScan);
  }

  /// Saves one transactionally cross-checked product and live-label review.
  ///
  /// The submitted [product] only selects the current catalog row; this
  /// method never trusts its display metadata or any caller-side verdict.
  /// Within one database transaction it verifies the selected barcode against
  /// the current row, reads the current profile and private product-review
  /// authority, re-screens the row and exact label text, and persists the
  /// repository-owned combined result. A missing,
  /// stale, or edited [liveOcrProof] remains useful for red/yellow history but
  /// cannot make the label source or combined result green. A matching
  /// capture-barcode context also needs a scanner-issued
  /// [samePackageAttestation]; it records person confirmation, not automatic
  /// proof of physical package identity.
  Future<void> saveShoppingCrossCheckedScan({
    required Food product,
    required String barcode,
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    ShoppingGuardSamePackageAttestation? samePackageAttestation,
  }) async {
    final productId = CatalogText.requireIdentifier(
      product.id,
      field: 'productId',
    );
    final requestedBarcode = _requireShoppingBarcode(barcode, field: 'barcode');
    final submittedProductBarcode = product.barcode == null
        ? null
        : _requireShoppingBarcode(product.barcode!, field: 'product.barcode');
    if (submittedProductBarcode != null &&
        submittedProductBarcode != requestedBarcode) {
      throw ArgumentError.value(
        barcode,
        'barcode',
        'does not match the submitted product barcode',
      );
    }
    final text = ShoppingScan.validateCapturedLabelText(capturedLabelText);

    late final ShoppingScan savedScan;
    await _db.transaction((transaction) async {
      final rows = await transaction.query(
        'foods',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.length != 1) {
        throw StateError('The selected product is no longer available');
      }
      late Food currentProduct;
      try {
        currentProduct = Food.fromMap(rows.single);
        _validateFood(currentProduct);
      } on Object {
        throw StateError('The selected product can no longer be reviewed');
      }
      if (currentProduct.id != productId ||
          FoodCatalogSources.isRetiredBundledFood(currentProduct.source)) {
        throw StateError('The selected product is no longer available');
      }
      currentProduct = await _hydrateFoodAllergenReviewAuthority(
        transaction,
        currentProduct,
      );
      final currentBarcode = CatalogText.requireBarcode(currentProduct.barcode);
      if (currentBarcode == null || currentBarcode != requestedBarcode) {
        throw ArgumentError.value(
          barcode,
          'barcode',
          'does not belong to the selected current product',
        );
      }
      savedScan = ShoppingScan.reviewedCrossCheckedProductAndLabel(
        id: _uuid.v7(),
        scannedAt: _clock().toUtc(),
        product: currentProduct,
        profile: await _profileForShoppingReview(transaction),
        barcode: currentBarcode,
        capturedLabelText: text,
        liveOcrProof: liveOcrProof,
        samePackageAttestation: samePackageAttestation,
      );
      await _insertShoppingScanRecord(transaction, savedScan);
    });
    await _auditShoppingScanSaved(savedScan);
  }

  /// Saves an unresolved barcode without accepting a caller-selected result.
  Future<void> saveUnresolvedShoppingBarcodeScan({
    required String barcode,
  }) async {
    final normalizedBarcode = _requireShoppingBarcode(
      barcode,
      field: 'barcode',
    );
    late final ShoppingScan savedScan;
    await _db.transaction((transaction) async {
      savedScan = ShoppingScan(
        id: _uuid.v7(),
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.productData,
        scannedAt: _clock().toUtc(),
        barcode: normalizedBarcode,
      );
      await _insertShoppingScanRecord(transaction, savedScan);
    });
    await _auditShoppingScanSaved(savedScan);
  }

  /// Saves a label-text review after re-screening it against the profile that
  /// exists at the moment of the database transaction.
  ///
  /// Callers may provide only the exact label text, optional source barcode,
  /// and an opaque live proof. They cannot supply a verdict, matched terms,
  /// profile fingerprint, or provenance. A missing/stale/mismatching proof is
  /// still useful for red/yellow history but cannot create a green record.
  Future<void> saveShoppingLabelScan({
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    String? barcode,
  }) async {
    final text = ShoppingScan.validateCapturedLabelText(capturedLabelText);
    late final ShoppingScan savedScan;
    await _db.transaction((transaction) async {
      savedScan = ShoppingScan.reviewedLiveLabelText(
        id: _uuid.v7(),
        scannedAt: _clock().toUtc(),
        capturedLabelText: text,
        profile: await _profileForShoppingReview(transaction),
        liveOcrProof: liveOcrProof,
        barcode: barcode,
      );
      await _insertShoppingScanRecord(transaction, savedScan);
    });
    await _auditShoppingScanSaved(savedScan);
  }

  Future<UserProfile?> _profileForShoppingReview(
    Transaction transaction,
  ) async {
    final rows = await transaction.query('profiles', limit: 1);
    if (rows.isEmpty) return null;
    try {
      return UserProfile.fromMap(rows.first);
    } on Object {
      // A damaged profile cannot provide a label all-clear. Preserve the
      // label record as explicitly unconfigured instead of trusting a stale
      // UI snapshot or aborting after the person confirmed their save.
      return null;
    }
  }

  Future<void> _insertShoppingScanRecord(
    Transaction transaction,
    ShoppingScan scan,
  ) async {
    await transaction.insert('shopping_guard_scans', {
      ...scan.toStorageMap(),
      'created_at': scan.scannedAt.toUtc().toIso8601String(),
    });
    await transaction.rawDelete('''
      DELETE FROM shopping_guard_scans
      WHERE id IN (
        SELECT id FROM shopping_guard_scans
        ORDER BY rowid DESC
        LIMIT -1 OFFSET ${ShoppingScan.maximumHistoryEntries}
      )
    ''');
  }

  Future<void> _auditShoppingScanSaved(ShoppingScan scan) =>
      audit('shopping_guard', 'scan_history_saved', {
        'verdict': scan.verdict.name,
        'basis': scan.basis.name,
        'matched_term_count': scan.matchedTerms.length,
        if (scan.hasVerifiedLiveLabelProvenance) 'live_label_proof': true,
        if (scan.hasVerifiedCurrentProductProvenance)
          'current_product_review': true,
        if (scan.basis == ShoppingScanBasis.crossCheckedProductAndLabel)
          'cross_checked': true,
        if (scan.combinedCaptureBinding ==
            ShoppingScanCombinedCaptureBinding.userAttestedSamePackage)
          'same_package_user_attested': true,
        if (scan.basis == ShoppingScanBasis.crossCheckedProductAndLabel &&
            scan.combinedEvidence!.productVerdict !=
                scan.combinedEvidence!.labelVerdict)
          'source_disagreement': true,
      });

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
      'food_user_aliases',
      'food_preferences',
      'meals',
      'meal_items',
      'quick_nutrition_entries',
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
      'cycle_entries',
      'shopping_guard_scans',
      'audit_events',
    ];
    final settingPlaceholders = List.filled(
      _deviceLocalSettingKeys.length,
      '?',
    ).join(', ');
    final portableSettingsWhere =
        'key NOT IN ($settingPlaceholders) AND substr(key, 1, ?) != ?';
    final portableSettingsArgs = [
      ..._deviceLocalSettingKeys,
      FoodAllergenReviewAuthority.settingKeyPrefix.length,
      FoodAllergenReviewAuthority.settingKeyPrefix,
    ];
    final result = <String, List<Map<String, Object?>>>{};
    for (final table in tables) {
      if (table == 'settings') {
        await _requireExportRowLimit(
          table,
          where: portableSettingsWhere,
          whereArgs: portableSettingsArgs,
        );
        result[table] = await _db.query(
          table,
          where: portableSettingsWhere,
          whereArgs: portableSettingsArgs,
        );
      } else if (table == 'audit_events') {
        // External-catalog activity is device-local and must not leave the
        // device in a CarePilot backup. Retain the legacy barcode action in
        // this filter too, so a backup made after upgrading cannot carry its
        // earlier network audit forward.
        await _requireExportRowLimit(
          table,
          where: '''
            category != ?
            AND NOT (category = ? AND action = ?)
          ''',
          whereArgs: const [
            'external_catalog',
            'network',
            'open_food_facts_lookup',
          ],
        );
        result[table] = await _db.query(
          table,
          where: '''
            category != ?
            AND NOT (category = ? AND action = ?)
          ''',
          whereArgs: const [
            'external_catalog',
            'network',
            'open_food_facts_lookup',
          ],
        );
      } else if (table == 'food_preferences') {
        await _requireExportRowLimit(table);
        result[table] = (await _db.query(
          table,
        )).map(_portableFoodPreferenceRow).toList(growable: false);
      } else if (table == 'foods') {
        await _requireExportRowLimit(table);
        result[table] = (await _db.query(
          table,
        )).map(_portableFoodRow).toList(growable: false);
      } else if (table == 'food_user_aliases') {
        await _requireExportRowLimit(table);
        result[table] = _normalizeFoodUserAliasBackupRows(
          await _db.query(table),
        );
      } else if (table == 'meal_items') {
        await _requireExportRowLimit(table);
        result[table] = await _portableMealItemRowsForExport();
      } else if (table == 'quick_nutrition_entries') {
        await _requireExportRowLimit(table);
        result[table] = _normalizeQuickNutritionEntryBackupRows(
          await _db.query(table),
        );
      } else if (table == 'shopping_guard_scans') {
        await _requireExportRowLimit(table);
        // A portable backup cannot carry the opaque live-session capability
        // that authorized a local label all-clear. Canonicalize it through
        // the same downgrade path used on import rather than exporting a
        // provenance-looking field an older or tampered client could trust.
        result[table] = _normalizeShoppingScanBackupRows(
          await _db.query(table),
        );
      } else {
        await _requireExportRowLimit(table);
        result[table] = await _db.query(table);
      }
    }
    return result;
  }

  Future<void> _requireExportRowLimit(
    String table, {
    String? where,
    List<Object?> whereArgs = const [],
  }) async {
    // Dense health histories have no safe universal row count. They remain
    // bounded by BackupService's encrypted-document byte limit instead.
    if (BackupRowLimits.maximumRowsFor(table) == null) return;
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS count FROM $table${where == null ? '' : ' WHERE $where'}',
      whereArgs,
    );
    final count = (rows.single['count'] as num?)?.toInt();
    if (count == null) {
      throw FormatException(
        'Zu viele Einträge für ein wiederherstellbares Backup: $table',
      );
    }
    BackupRowLimits.requireWithinLimit(table, count);
  }

  Map<String, Object?> _portableFoodPreferenceRow(Map<String, Object?> row) {
    final useCount = row['use_count'];
    if (useCount is! int ||
        useCount < 0 ||
        useCount > _maximumFoodPreferenceUseCount) {
      throw const FormatException('Ungültige Lebensmittelpräferenz im Backup');
    }
    return row;
  }

  /// Backups are a compatibility boundary: never copy a legacy green flag
  /// verbatim when the current proof rules would downgrade it to unavailable.
  Map<String, Object?> _portableFoodRow(Map<String, Object?> row) {
    try {
      final food = Food.fromMap(row);
      _validateFood(food);
      final updatedAt = _requireStoredDate(
        row['updated_at'],
        field: 'food.updated_at',
      );
      return {
        ...food.toMap(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException('Ungültiges Lebensmittel im Backup');
    }
  }

  Future<List<Map<String, Object?>>> _portableMealItemRowsForExport() async {
    // Do the byte cap in SQLite before values cross the database boundary.
    // A damaged legacy snapshot must not be copied into the JSON backup just
    // so Dart can reject it later. Valid snapshots are canonicalized below so
    // legacy completeness flags cannot cross the backup boundary unchanged.
    final rows = await _db.rawQuery('''
SELECT id, meal_id, food_id, grams,
  CASE
    WHEN typeof(food_snapshot_json) = 'text'
      AND length(CAST(food_snapshot_json AS BLOB)) <= $maximumFoodSnapshotBytes
    THEN food_snapshot_json
    ELSE '{}'
  END AS food_snapshot_json
FROM meal_items
''');
    return rows.map(_portableMealItemRow).toList(growable: false);
  }

  Map<String, Object?> _portableMealItemRow(Map<String, Object?> row) {
    final foodId = row['food_id'];
    final snapshot = _foodFromSnapshot(
      row['food_snapshot_json'],
      expectedFoodId: foodId is String ? foodId : null,
    );
    return {
      ...row,
      'food_snapshot_json': snapshot == null ? '{}' : _foodSnapshot(snapshot),
    };
  }

  @override
  Future<void> importAll(Map<String, Object?> payload) async {
    for (final table in payload.keys) {
      if (!_allowedTables.contains(table)) {
        throw FormatException('Nicht unterstützte Tabelle im Backup: $table');
      }
    }
    // Bound every incoming table before copying or normalizing any row maps.
    // That keeps a later oversized table from making a restore do unbounded
    // work on otherwise valid earlier tables.
    for (final table in _allowedTables) {
      final rows = payload[table];
      if (rows == null) continue;
      if (rows is! List) {
        throw FormatException('Ungültige Tabelle im Backup: $table');
      }
      BackupRowLimits.requireWithinLimit(table, rows.length);
    }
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
      if (table == 'cycle_entries') {
        tables[table] = _normalizeCycleEntryBackupRows(
          tables[table]!,
          now: _clock(),
        );
      }
      if (table == 'foods') {
        tables[table] = _normalizeFoodBackupRows(tables[table]!);
      }
      if (table == 'food_user_aliases') {
        tables[table] = _normalizeFoodUserAliasBackupRows(tables[table]!);
      }
      if (table == 'food_preferences') {
        tables[table] = _normalizeFoodPreferenceBackupRows(tables[table]!);
      }
      if (table == 'meal_items') {
        tables[table] = _normalizeMealItemBackupRows(tables[table]!);
      }
      if (table == 'quick_nutrition_entries') {
        tables[table] = _normalizeQuickNutritionEntryBackupRows(tables[table]!);
      }
      if (table == 'medications') {
        tables[table] = const MedicationBackupRowNormalizer().normalize(
          tables[table]!,
        );
      }
      if (table == 'shopping_guard_scans') {
        tables[table] = _normalizeShoppingScanBackupRows(tables[table]!);
      }
    }
    // Use one injected instant for every future-record check so a long import
    // cannot accept one row before midnight and reject the next after it.
    _normalizeMedicationDependentBackupRows(tables, now: _clock().toUtc());
    _validateQuickNutritionBackupRelationships(tables);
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
      // The broad identity catalog is derived from the app bundle, never a
      // portable medical record. Clearing it before restoring means an
      // interrupted restore cannot leave a stale marker-backed catalog that
      // looks current on the next launch.
      await transaction.delete(
        'substances',
        where: 'source = ?',
        whereArgs: [_bundledRxNormSubstanceSource],
      );
      for (final table in _importOrder.reversed) {
        await transaction.delete(table);
      }
      for (final table in _importOrder) {
        for (final row in tables[table] ?? const []) {
          if (table == 'settings' &&
              (_deviceLocalSettingKeys.contains(row['key']) ||
                  (row['key'] is String &&
                      FoodAllergenReviewAuthority.isPrivateSettingKey(
                        row['key']! as String,
                      )))) {
            continue;
          }
          if (table == 'audit_events' &&
              (row['category'] == 'external_catalog' ||
                  (row['category'] == 'network' &&
                      row['action'] == 'open_food_facts_lookup'))) {
            // Ignore current and legacy external-catalog activity records so
            // lookup usage stays device-local even after a restore.
            continue;
          }
          await transaction.insert(table, row);
        }
      }
      for (final setting in deviceSettings) {
        // These technical markers describe derived catalog data that was just
        // cleared in this transaction. Do not restore a current marker before
        // the post-restore rebuild has actually completed: if the process is
        // interrupted, the next launch must seed and rebuild safely.
        final settingKey = setting['key'];
        if (_derivedCatalogSettingKeys.contains(settingKey) ||
            (settingKey is String &&
                MedicationSupplyReminder.deviceLocalSettingKeys.contains(
                  settingKey,
                ) &&
                !MedicationSupplyReminder.retainDeviceSettingAfterImport(
                  settingKey,
                ))) {
          // A low-supply episode is only meaningful for the data state on
          // this device. Recompute it after an import instead of carrying a
          // stale marker across restored plans.
          continue;
        }
        await transaction.insert(
          'settings',
          setting,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    await _database.backfillMealFoodSnapshots();
    await _seedFoodCatalog(force: true);
    await _invalidateLegacyOpenFoodFactsAllergenMetadata(force: true);
    // The derived search terms are deliberately absent from backups, so a
    // restore must rebuild them even if this device already knows the bundle.
    await _rebuildFoodDerivedDataIfNeeded(force: true);
    await _migrateLegacyFoodFavorites();
    await _seedSubstanceCatalog();
    await _seedBundledRxNormCatalog(force: true);
    await _rebuildMedicationPersonalSearchTermsIfNeeded(force: true);
    await audit('backup', 'imported');
  }

  /// Checks every medication-linked history row before [importAll] opens its
  /// destructive transaction. Foreign keys alone cannot establish that an
  /// intake actually belongs to a documented plan time or that a wellbeing
  /// note falls inside the plan's lifecycle.
  void _normalizeMedicationDependentBackupRows(
    Map<String, List<Map<String, Object?>>> tables, {
    required DateTime now,
  }) {
    final medications = <String, Medication>{};
    for (final row in tables['medications'] ?? const []) {
      try {
        final medication = Medication.fromMap(row);
        final id = CatalogText.requireIdentifier(
          medication.id,
          field: 'medicationId',
          maximum: MedicationEntryValidator.maximumIdLength,
        );
        if (id != medication.id || medications.containsKey(id)) {
          throw const FormatException('Ungültiger Medikationsplan im Backup');
        }
        medications[id] = medication;
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültiger Medikationsplan im Backup');
      }
    }
    if (tables.containsKey('intake_events')) {
      tables['intake_events'] = _normalizeMedicationIntakeBackupRows(
        tables['intake_events']!,
        medications,
        now: now,
      );
    }
    if (tables.containsKey('medication_observations')) {
      tables['medication_observations'] =
          _normalizeMedicationObservationBackupRows(
            tables['medication_observations']!,
            medications,
          );
    }
  }

  List<Map<String, Object?>> _normalizeCycleEntryBackupRows(
    List<Map<String, Object?>> rows, {
    required DateTime now,
  }) {
    final ids = <String>{};
    final dates = <String>{};
    final today = localDayStart(now);
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final entry = _cycleEntryFromMap(row);
        final date = cycleDateKey(entry.date);
        if (!ids.add(entry.id) ||
            !dates.add(date) ||
            entry.date.isAfter(today)) {
          throw const FormatException('Ungültiger Zykluseintrag im Backup');
        }
        final createdAt = _requireStoredDate(
          row['created_at'],
          field: 'cycle_entry.created_at',
        );
        final updatedAt = _requireStoredDate(
          row['updated_at'],
          field: 'cycle_entry.updated_at',
        );
        if (updatedAt.isBefore(createdAt)) {
          throw const FormatException('Ungültiger Zykluseintrag im Backup');
        }
        normalized.add(
          _cycleEntryToMap(
            entry,
            createdAt: createdAt.toIso8601String(),
            updatedAt: updatedAt.toIso8601String(),
          ),
        );
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültiger Zykluseintrag im Backup');
      }
    }
    return normalized;
  }

  List<Map<String, Object?>> _normalizeMedicationIntakeBackupRows(
    List<Map<String, Object?>> rows,
    Map<String, Medication> medications, {
    required DateTime now,
  }) {
    final eventIds = <String>{};
    final occurrences = <String>{};
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final id = _requirePortableMedicationIdentifier(
          row['id'],
          field: 'intakeEventId',
        );
        final medicationId = _requirePortableMedicationIdentifier(
          row['medication_id'],
          field: 'intakeMedicationId',
        );
        final medication = medications[medicationId];
        if (medication == null || !eventIds.add(id)) {
          throw const FormatException(
            'Ungültige Einnahmedokumentation im Backup',
          );
        }
        final scheduledAt = _requirePortableMedicationTimestamp(
          row['scheduled_at'],
          field: 'scheduled_at',
        );
        final recordedAt = _requirePortableMedicationTimestamp(
          row['recorded_at'],
          field: 'recorded_at',
        );
        final status = _requirePortableIntakeStatus(row['status']);
        final canonicalOccurrence = _canonicalScheduledMedicationOccurrence(
          medication,
          scheduledAt,
        );
        if (scheduledAt.isAfter(now) ||
            recordedAt.isAfter(now) ||
            canonicalOccurrence == null ||
            !medication.isHistoricalOccurrenceEligibleAt(scheduledAt) ||
            !medication.isHistoricalOccurrenceEligibleAt(recordedAt) ||
            !occurrences.add(
              '$medicationId\u0000${canonicalOccurrence.toIso8601String()}',
            )) {
          throw const FormatException(
            'Ungültige Einnahmedokumentation im Backup',
          );
        }
        normalized.add({
          'id': id,
          'medication_id': medicationId,
          'scheduled_at': canonicalOccurrence.toIso8601String(),
          'recorded_at': recordedAt.toIso8601String(),
          'status': status.name,
        });
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException(
          'Ungültige Einnahmedokumentation im Backup',
        );
      }
    }
    return normalized;
  }

  List<Map<String, Object?>> _normalizeMedicationObservationBackupRows(
    List<Map<String, Object?>> rows,
    Map<String, Medication> medications,
  ) {
    final observationIds = <String>{};
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final id = _requirePortableMedicationIdentifier(
          row['id'],
          field: 'observationId',
        );
        final medicationId = _requirePortableMedicationIdentifier(
          row['medication_id'],
          field: 'observationMedicationId',
        );
        final medication = medications[medicationId];
        final recordedAt = _requirePortableMedicationTimestamp(
          row['recorded_at'],
          field: 'recorded_at',
        );
        final text = row['text'];
        final severity = row['severity'];
        if (medication == null ||
            !observationIds.add(id) ||
            text is! String ||
            severity is! int ||
            severity < 1 ||
            severity > 5 ||
            !medication.allowsObservationAt(recordedAt)) {
          throw const FormatException('Ungültige Beobachtung im Backup');
        }
        normalized.add({
          'id': id,
          'medication_id': medicationId,
          'recorded_at': recordedAt.toIso8601String(),
          'text': text,
          'severity': severity,
        });
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültige Beobachtung im Backup');
      }
    }
    return normalized;
  }

  String _requirePortableMedicationIdentifier(
    Object? value, {
    required String field,
  }) {
    if (value is! String) {
      throw const FormatException(
        'Ungültige Medikamentendokumentation im Backup',
      );
    }
    final id = CatalogText.requireIdentifier(
      value,
      field: field,
      maximum: MedicationEntryValidator.maximumIdLength,
    );
    if (id != value) {
      throw const FormatException(
        'Ungültige Medikamentendokumentation im Backup',
      );
    }
    return id;
  }

  DateTime _requirePortableMedicationTimestamp(
    Object? value, {
    required String field,
  }) {
    if (value is! String || value.length > 64) {
      throw FormatException('Ungültiger Zeitstempel im Backup: $field');
    }
    final parsed = DateTime.tryParse(value);
    // Only a canonical UTC timestamp is portable. A local wall-clock string
    // could otherwise point to a different schedule occurrence after restore.
    if (parsed == null ||
        !parsed.isUtc ||
        parsed.year < 2000 ||
        parsed.year > 2100 ||
        parsed.toUtc().toIso8601String() != value) {
      throw FormatException('Ungültiger Zeitstempel im Backup: $field');
    }
    return parsed.toUtc();
  }

  IntakeStatus _requirePortableIntakeStatus(Object? value) {
    if (value is! String) {
      throw const FormatException('Ungültige Einnahmedokumentation im Backup');
    }
    try {
      return IntakeStatus.values.byName(value);
    } on ArgumentError {
      throw const FormatException('Ungültige Einnahmedokumentation im Backup');
    }
  }

  DateTime? _canonicalScheduledMedicationOccurrence(
    Medication medication,
    DateTime scheduledAt,
  ) {
    final local = scheduledAt.toLocal();
    final slot = medication.dailyScheduleSlots.where(
      (slot) => slot.hour == local.hour && slot.minute == local.minute,
    );
    if (slot.length != 1) return null;
    final expected = DateTime(
      local.year,
      local.month,
      local.day,
      slot.single.hour,
      slot.single.minute,
    ).toUtc();
    return expected == scheduledAt ? expected : null;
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

  /// Imports both bundled food catalogs only when their manifests or the
  /// reviewed FNDDS identity-category mapping changes. Both assets are parsed
  /// concurrently and share one seed transaction and one derived search index.
  Future<bool> _seedFoodCatalog({bool force = false}) async {
    await _normalizeLegacyRetiredFoodSources(force: force);
    final catalogs = await _readBundledFoodCatalogs();
    final seedVersion = _bundledFoodCatalogSeedVersion(catalogs);
    final entries = _bundledFoodEntries(catalogs);
    _bundledFoodAliasesById ??= Future.value(
      _bundledFoodAliasesFromEntries(entries),
    );
    if (!force &&
        await getSetting(_starterFoodCatalogVersionSettingKey) == seedVersion) {
      return false;
    }
    await _db.transaction((transaction) async {
      final updatedAt = DateTime.now().toUtc().toIso8601String();
      final reconciledEntries = await _bundledEntriesWithAvailableBarcodes(
        transaction,
        entries,
      );
      for (
        var start = 0;
        start < reconciledEntries.length;
        start += _catalogBatchSize
      ) {
        final end = start + _catalogBatchSize > reconciledEntries.length
            ? reconciledEntries.length
            : start + _catalogBatchSize;
        final batch = transaction.batch();
        for (final entry in reconciledEntries.sublist(start, end)) {
          batch.insert(
            'foods',
            entry.food.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await batch.commit(noResult: true);
      }

      // Fetch each chunk once after conflict-ignore inserts. Bundle-managed
      // rows are reconciled so corrected names or nutrients take effect on a
      // manifest upgrade; any row from another source remains untouched.
      for (
        var start = 0;
        start < reconciledEntries.length;
        start += _catalogBatchSize
      ) {
        final end = start + _catalogBatchSize > reconciledEntries.length
            ? reconciledEntries.length
            : start + _catalogBatchSize;
        final chunk = reconciledEntries.sublist(start, end);
        final ids = chunk.map((entry) => entry.food.id).toList(growable: false);
        final placeholders = List.filled(ids.length, '?').join(', ');
        final storedRows = await transaction.query(
          'foods',
          where: 'id IN ($placeholders)',
          whereArgs: ids,
        );
        final storedById = {
          for (final row in storedRows) (row['id'] as String): row,
        };
        for (final entry in chunk) {
          final stored = storedById[entry.food.id];
          final storedSource = stored?['source'];
          if (stored == null ||
              storedSource is! String ||
              !_isManagedSourceForBundledEntry(
                storedSource,
                entry.food.source,
              )) {
            continue;
          }
          if (_matchesBundledFood(stored, entry.food)) continue;
          await transaction.update(
            'foods',
            entry.food.toMap(),
            where: 'id = ?',
            whereArgs: [entry.food.id],
          );
        }
      }

      // Keep removed bundled foods for existing meal foreign keys and their
      // immutable snapshots, but stop treating them as current catalog
      // choices. A later manifest can safely reintroduce the same ID: the
      // reconciliation above restores its active starter data first.
      // Keep catalog reconciliation portable to SQLite builds with a
      // 999-variable limit. Read only managed rows, then retire stale IDs in
      // bounded chunks inside this same transaction.
      final currentIds = reconciledEntries
          .where(
            (entry) => FoodCatalogSources.isCurrentStarter(entry.food.source),
          )
          .map((entry) => entry.food.id)
          .toSet();
      final currentBlsIds = reconciledEntries
          .where((entry) => entry.food.source == FoodCatalogSources.bls4)
          .map((entry) => entry.food.id)
          .toSet();
      final managedRows = await transaction.query(
        'foods',
        columns: const ['id', 'source'],
        where: 'source IN (?, ?, ?)',
        whereArgs: [
          _starterFoodSource,
          FoodCatalogSources.legacyStarter,
          FoodCatalogSources.bls4,
        ],
      );
      final staleIdsBySource = <String, List<String>>{};
      for (final row in managedRows) {
        final id = row['id'];
        final source = row['source'];
        if (id is! String || source is! String) {
          continue;
        }
        final isCurrent = source == FoodCatalogSources.bls4
            ? currentBlsIds.contains(id)
            : currentIds.contains(id);
        if (isCurrent) continue;
        staleIdsBySource.putIfAbsent(source, () => []).add(id);
      }
      for (final staleIdsBySourceEntry in staleIdsBySource.entries) {
        final source = staleIdsBySourceEntry.key;
        final staleIds = staleIdsBySourceEntry.value;
        for (
          var start = 0;
          start < staleIds.length;
          start += _catalogBatchSize
        ) {
          final end = start + _catalogBatchSize > staleIds.length
              ? staleIds.length
              : start + _catalogBatchSize;
          final chunk = staleIds.sublist(start, end);
          final placeholders = List.filled(chunk.length, '?').join(', ');
          await transaction.update(
            'foods',
            {
              'source': source == FoodCatalogSources.bls4
                  ? FoodCatalogSources.retiredBls4
                  : _retiredStarterFoodSource,
              'updated_at': updatedAt,
            },
            where: 'source = ? AND id IN ($placeholders)',
            whereArgs: [source, ...chunk],
          );
        }
      }
      await transaction.insert('settings', {
        'key': _starterFoodCatalogVersionSettingKey,
        'value': seedVersion,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    return true;
  }

  Future<void> _normalizeLegacyRetiredFoodSources({bool force = false}) async {
    // An intermediate catalog migration wrote this legacy marker. Normalize
    // it before the seed-version early return: current catalog SQL only needs
    // to exclude the canonical retired marker, even for restored backups.
    if (!force &&
        await getSetting(_legacyRetiredFoodMigrationSettingKey) ==
            _legacyRetiredFoodMigrationVersion) {
      return;
    }
    await _db.transaction((transaction) async {
      await transaction.update(
        'foods',
        {
          'source': _retiredStarterFoodSource,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'source = ?',
        whereArgs: [FoodCatalogSources.legacyRetiredStarter],
      );
      await transaction.insert('settings', {
        'key': _legacyRetiredFoodMigrationSettingKey,
        'value': _legacyRetiredFoodMigrationVersion,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> _invalidateLegacyOpenFoodFactsAllergenMetadata({
    bool force = false,
  }) async {
    // Older barcode lookups could mark provider data complete without an
    // explicit package review. Their cached facts must remain yellow after an
    // upgrade. Historical meal snapshots fail closed on deserialization too:
    // they lack the new reviewed-source marker. Corrupt legacy metadata is
    // also rewritten to a readable, unavailable record.
    if (!force &&
        await getSetting(_openFoodFactsAllergenMigrationSettingKey) ==
            _openFoodFactsAllergenMigrationVersion) {
      return;
    }
    await _db.transaction((transaction) async {
      final rows = await transaction.query(
        'foods',
        columns: const ['id', 'metadata_json'],
        where: 'source = ?',
        whereArgs: const [_openFoodFactsApiSource],
      );
      final updatedAt = DateTime.now().toUtc().toIso8601String();
      final updates = <({String id, String metadataJson})>[];
      for (final row in rows) {
        final id = row['id'];
        final metadataJson = row['metadata_json'];
        if (id is! String || metadataJson is! String) continue;
        final metadata =
            _jsonObjectForMigration(metadataJson) ?? <String, Object?>{};
        if (metadata['allergenDataAvailable'] == false &&
            metadata['allergenDataVersion'] ==
                _openFoodFactsAllergenDataVersion &&
            metadata['allergenDataExplicitlyReviewed'] == false &&
            metadata['allergenDataSourceArraysComplete'] == false) {
          continue;
        }
        metadata['allergenDataAvailable'] = false;
        metadata['allergenDataVersion'] = _openFoodFactsAllergenDataVersion;
        metadata['allergenDataExplicitlyReviewed'] = false;
        metadata['allergenDataSourceArraysComplete'] = false;
        updates.add((id: id, metadataJson: jsonEncode(metadata)));
      }
      for (var start = 0; start < updates.length; start += _catalogBatchSize) {
        final end = start + _catalogBatchSize > updates.length
            ? updates.length
            : start + _catalogBatchSize;
        final batch = transaction.batch();
        for (final update in updates.sublist(start, end)) {
          batch.update(
            'foods',
            {'metadata_json': update.metadataJson, 'updated_at': updatedAt},
            where: 'id = ?',
            whereArgs: [update.id],
          );
        }
        await batch.commit(noResult: true);
      }
      await transaction.insert('settings', {
        'key': _openFoodFactsAllergenMigrationSettingKey,
        'value': _openFoodFactsAllergenMigrationVersion,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Map<String, Object?>? _jsonObjectForMigration(String encoded) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) return null;
      return Map<String, Object?>.from(decoded);
    } on FormatException {
      // Food.fromMap already treats malformed metadata as unavailable, so it
      // cannot produce a permissive verdict and needs no rewrite here.
      return null;
    }
  }

  bool _matchesBundledFood(Map<String, Object?> stored, Food expected) {
    final expectedRow = expected.toMap()..remove('updated_at');
    return expectedRow.entries.every(
      (entry) => stored[entry.key] == entry.value,
    );
  }

  Future<List<({Food food, List<String> aliases})>>
  _bundledEntriesWithAvailableBarcodes(
    Transaction transaction,
    List<({Food food, List<String> aliases})> entries,
  ) async {
    // Keep an existing current barcode owner authoritative. This preflight
    // also lets a new manifest entry insert safely under SQLite's legacy
    // globally-unique barcode column.
    final barcodes = {
      for (final entry in entries)
        if (entry.food.barcode != null) entry.food.barcode!,
    }.toList(growable: false);
    if (barcodes.isEmpty) return entries;

    final requestedBarcodeByStarterId = <String, String?>{
      for (final entry in entries) entry.food.id: entry.food.barcode,
    };
    final ownerByBarcode = <String, ({String id, String source})>{};
    for (var start = 0; start < barcodes.length; start += _catalogBatchSize) {
      final end = start + _catalogBatchSize > barcodes.length
          ? barcodes.length
          : start + _catalogBatchSize;
      final chunk = barcodes.sublist(start, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await transaction.query(
        'foods',
        columns: const ['id', 'barcode', 'source'],
        where: 'barcode IN ($placeholders)',
        whereArgs: chunk,
      );
      for (final row in rows) {
        final id = row['id'];
        final barcode = row['barcode'];
        final source = row['source'];
        if (id is String && barcode is String && source is String) {
          ownerByBarcode[barcode] = (id: id, source: source);
        }
      }
    }

    final reconciled = <({Food food, List<String> aliases})>[];
    for (final entry in entries) {
      final barcode = entry.food.barcode;
      var owner = barcode == null ? null : ownerByBarcode[barcode];
      final ownerWillRelinquish =
          owner != null &&
          owner.id != entry.food.id &&
          (FoodCatalogSources.isRetiredBundledFood(owner.source) ||
              (FoodCatalogSources.isCurrentStarter(owner.source) &&
                  requestedBarcodeByStarterId[owner.id] != barcode));
      if (ownerWillRelinquish) {
        final relinquishingOwner = owner;
        // A retired row is kept for history, not barcode routing. The same is
        // true of a bundled row whose current manifest entry gives up this
        // barcode. Release it before the conflict-ignore insert below so the
        // active replacement remains scannable.
        await transaction.update(
          'foods',
          {
            'barcode': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [relinquishingOwner.id],
        );
        await transaction.delete(
          'food_search_terms',
          where: 'food_id = ?',
          whereArgs: [relinquishingOwner.id],
        );
        ownerByBarcode.remove(barcode);
        owner = null;
      }
      final reconciledBarcode =
          FoodCatalogSources.barcodeForReintroducedStarter(
            starterFoodId: entry.food.id,
            requestedBarcode: barcode,
            existingBarcodeOwnerId: owner?.id,
            existingBarcodeOwnerSource: owner?.source,
          );
      if (reconciledBarcode != barcode) {
        reconciled.add((
          food: _foodWithBarcode(entry.food, null),
          aliases: entry.aliases,
        ));
      } else {
        reconciled.add(entry);
      }
    }
    return reconciled;
  }

  Food _foodWithBarcode(Food food, String? barcode) =>
      Food.fromMap({...food.toMap(), 'barcode': barcode});

  bool _isManagedSourceForBundledEntry(
    String storedSource,
    String expectedSource,
  ) => switch (expectedSource) {
    FoodCatalogSources.starter => FoodCatalogSources.isManagedStarter(
      storedSource,
    ),
    FoodCatalogSources.bls4 =>
      storedSource == FoodCatalogSources.bls4 ||
          storedSource == FoodCatalogSources.retiredBls4,
    _ => false,
  };

  Future<List<({Food food, List<String> aliases})>>
  _readBundledFoodEntries() async {
    return _bundledFoodEntries(await _readBundledFoodCatalogs());
  }

  Future<Map<String, List<String>>> _bundledFoodAliases() =>
      _bundledFoodAliasesById ??= _loadBundledFoodAliases();

  Future<Map<String, List<String>>> _loadBundledFoodAliases() async {
    return _bundledFoodAliasesFromEntries(await _readBundledFoodEntries());
  }

  Map<String, List<String>> _bundledFoodAliasesFromEntries(
    Iterable<({Food food, List<String> aliases})> entries,
  ) {
    final aliasesByFoodId = <String, List<String>>{};
    for (final entry in entries) {
      aliasesByFoodId[entry.food.id] = List.unmodifiable(entry.aliases);
    }
    return Map.unmodifiable(aliasesByFoodId);
  }

  Future<BundledFoodCatalog> _readBundledFoodCatalog() async =>
      BundledFoodCatalog.parse(
        await rootBundle.loadString(BundledFoodCatalog.assetPath),
      );

  Future<BundledBlsFoodCatalog> _readBundledBlsFoodCatalog() async =>
      BundledBlsFoodCatalog.parse(
        await rootBundle.loadString(BundledBlsFoodCatalog.assetPath),
      );

  Future<({BundledFoodCatalog starter, BundledBlsFoodCatalog bls})>
  _readBundledFoodCatalogs() async {
    final catalogs = await Future.wait<Object>([
      _readBundledFoodCatalog(),
      _readBundledBlsFoodCatalog(),
    ]);
    return (
      starter: catalogs[0] as BundledFoodCatalog,
      bls: catalogs[1] as BundledBlsFoodCatalog,
    );
  }

  List<({Food food, List<String> aliases})> _bundledFoodEntries(
    ({BundledFoodCatalog starter, BundledBlsFoodCatalog bls}) catalogs,
  ) => [
    ...catalogs.starter.entries.map(
      (entry) => (food: entry.food, aliases: entry.searchAliases),
    ),
    ...catalogs.bls.entries.map(
      (entry) => (food: entry.food, aliases: entry.searchAliases),
    ),
  ];

  Future<void> _rebuildFoodDerivedDataIfNeeded({bool force = false}) async {
    final needsSearchIndex =
        force ||
        await getSetting(_foodSearchIndexVersionSettingKey) !=
            _foodSearchIndexVersion;
    if (needsSearchIndex) {
      await _ensureFoodSearchTerms();
      await setSetting(
        _foodSearchIndexVersionSettingKey,
        _foodSearchIndexVersion,
      );
    }

    final needsPreferenceBackfill =
        force ||
        await getSetting(_foodPreferenceBackfillVersionSettingKey) !=
            _foodPreferenceBackfillVersion;
    if (needsPreferenceBackfill) {
      await _backfillFoodUsagePreferences();
      await setSetting(
        _foodPreferenceBackfillVersionSettingKey,
        _foodPreferenceBackfillVersion,
      );
    }
  }

  /// The personal medication-name index is derived solely from already saved
  /// plan text. Rebuild it after an app upgrade or restore rather than making
  /// it part of a portable medical record.
  Future<void> _rebuildMedicationPersonalSearchTermsIfNeeded({
    bool force = false,
  }) async {
    if (!force &&
        await getSetting(_medicationPersonalSearchIndexVersionSettingKey) ==
            _medicationPersonalSearchIndexVersion) {
      return;
    }
    await _ensureMedicationPersonalSearchTerms();
    await setSetting(
      _medicationPersonalSearchIndexVersionSettingKey,
      _medicationPersonalSearchIndexVersion,
    );
  }

  Future<void> _ensureMedicationPersonalSearchTerms() async {
    await _db.transaction(_synchronizeMedicationPersonalSearchTerms);
  }

  Future<void> _synchronizeMedicationPersonalSearchTerms(
    Transaction transaction,
  ) async {
    // This is a spelling aid, not a clinical record. Bound it to active and
    // recent plans so a malformed or very large history cannot turn app open
    // or restore into an unbounded derived-data rebuild.
    final medications = await transaction.query(
      'medications',
      orderBy: _personalMedicationIndexPlanOrderBy,
      limit: _maximumPersonalMedicationIndexedPlans,
    );
    await transaction.delete('medication_personal_search_terms');
    var batch = transaction.batch();
    var pendingTerms = 0;
    for (final row in medications) {
      late Medication medication;
      late List<_MedicationPersonalSearchTerm> terms;
      try {
        medication = Medication.fromMap(row);
        if (medication.ingredients.isEmpty ||
            medication.ingredients.length >
                MedicationEntryValidator.maximumIngredients) {
          throw const FormatException('Invalid medication ingredients');
        }
        terms = _medicationPersonalSearchTerms(medication);
      } on Object {
        // A malformed legacy row must remain available for repair or export
        // and cannot prevent the rest of the local index from opening.
        continue;
      }
      // Storage failures intentionally remain outside the legacy-row guard:
      // they roll back this replacement and any enclosing lifecycle change.
      // During initialization, that also leaves the version marker absent so
      // the complete rebuild retries on the next open.
      for (final term in terms) {
        batch.insert(
          'medication_personal_search_terms',
          _medicationPersonalSearchTermValues(medication.id, term),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        pendingTerms++;
        if (pendingTerms == _catalogBatchSize) {
          await batch.commit(noResult: true);
          batch = transaction.batch();
          pendingTerms = 0;
        }
      }
    }
    if (pendingTerms > 0) await batch.commit(noResult: true);
  }

  Future<void> _replaceMedicationPersonalSearchTerms(
    Transaction transaction,
    Medication medication,
  ) async {
    await transaction.delete(
      'medication_personal_search_terms',
      where: 'medication_id = ?',
      whereArgs: [medication.id],
    );
    await _insertMedicationPersonalSearchTerms(transaction, medication);
    await _pruneMedicationPersonalSearchTerms(transaction);
  }

  Future<void> _insertMedicationPersonalSearchTerms(
    Transaction transaction,
    Medication medication,
  ) async {
    for (final term in _medicationPersonalSearchTerms(medication)) {
      await transaction.insert(
        'medication_personal_search_terms',
        _medicationPersonalSearchTermValues(medication.id, term),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Map<String, Object?> _medicationPersonalSearchTermValues(
    String medicationId,
    _MedicationPersonalSearchTerm term,
  ) => {
    'medication_id': medicationId,
    'name_kind': term.kind.storageValue,
    'term_kind': term.termKind,
    'display_name': term.displayName,
    'normalized_name': term.normalizedName,
    'normalized_term': term.normalizedTerm,
  };

  Future<void> _pruneMedicationPersonalSearchTerms(Transaction transaction) =>
      transaction.delete(
        'medication_personal_search_terms',
        where:
            '''
      medication_id NOT IN (
        SELECT id
        FROM medications
        ORDER BY $_personalMedicationIndexPlanOrderBy
        LIMIT ?
      )
    ''',
        whereArgs: [_maximumPersonalMedicationIndexedPlans],
      );

  List<_MedicationPersonalSearchTerm> _medicationPersonalSearchTerms(
    Medication medication,
  ) {
    final terms = <_MedicationPersonalSearchTerm>{};

    void addName(
      String value,
      PersonalMedicationSearchKind kind, {
      required int maximumLength,
    }) {
      final displayName = CatalogText.requireDisplayText(
        value,
        field: 'medicationSearchName',
        maximum: maximumLength,
      );
      final normalizedName = CatalogText.normalizeSearchTerm(
        displayName,
        maximumInput: maximumLength,
      );
      if (normalizedName.isEmpty) return;
      void addTerms(Iterable<String> values, String termKind) {
        for (final normalizedTerm in values) {
          if (normalizedTerm.isEmpty) continue;
          terms.add((
            kind: kind,
            termKind: termKind,
            displayName: displayName,
            normalizedName: normalizedName,
            normalizedTerm: normalizedTerm,
          ));
        }
      }

      // Only a complete name can earn exact or prefix rank. Token rows make
      // interior-word matching possible without overstating its relevance.
      addTerms(
        CatalogText.searchTermVariants(
          displayName,
          maximumInput: maximumLength,
        ),
        _personalMedicationNameTermKind,
      );
      addTerms(
        CatalogText.searchTokenVariants(
          displayName,
          maximumInput: maximumLength,
        ),
        _personalMedicationTokenTermKind,
      );
    }

    // Product and ingredient names deliberately occupy different namespaces.
    // A stored supplement product is never treated as evidence for any active
    // ingredient, and medication product names are not indexed in this slice.
    if (medication.isSupplement) {
      addName(
        medication.name,
        PersonalMedicationSearchKind.supplementProduct,
        maximumLength: MedicationEntryValidator.maximumNameLength,
      );
    }
    for (final ingredient in medication.ingredients) {
      addName(
        ingredient.name,
        PersonalMedicationSearchKind.ingredient,
        maximumLength: MedicationEntryValidator.maximumIngredientNameLength,
      );
    }
    return terms.toList(growable: false);
  }

  Future<void> _ensureFoodSearchTerms() async {
    // Curated aliases are derived data, so a true rebuild must load them
    // again before clearing the derived table. The English display name is
    // persisted too, which keeps it searchable after an individual food
    // update replaces its terms.
    final bundledAliasesByFoodId = await _bundledFoodAliases();
    await _db.transaction((transaction) async {
      // Read the source rows in the same transaction that replaces the
      // derived index. Otherwise a concurrently saved food could land after
      // this snapshot and have its new terms deleted by the rebuild.
      final userAliasesByFoodId = await _foodUserAliasDisplaysByFoodId(
        transaction,
      );
      final foods = await transaction.query('foods');
      await transaction.delete('food_search_terms');
      var batch = transaction.batch();
      var pendingTerms = 0;
      for (final row in foods) {
        try {
          final food = Food.fromMap(row);
          _validateFood(food);
          if (FoodCatalogSources.isRetiredBundledFood(food.source)) continue;
          final aliases = <String>[
            if (FoodCatalogSources.isCurrentBundledFood(food.source))
              ...?bundledAliasesByFoodId[food.id],
            ...?userAliasesByFoodId[food.id],
          ];
          for (final term in _foodSearchTerms(food, aliases: aliases)) {
            batch.insert('food_search_terms', {
              'food_id': food.id,
              'normalized_term': term.term,
              'term_kind': term.kind,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
            pendingTerms++;
            if (pendingTerms == _catalogBatchSize) {
              await batch.commit(noResult: true);
              batch = transaction.batch();
              pendingTerms = 0;
            }
          }
        } on Object {
          // A pre-existing unreadable row remains available to the backup
          // repair path, but is not exposed through the new search index.
        }
      }
      if (pendingTerms > 0) await batch.commit(noResult: true);
    });
  }

  Future<void> _replaceFoodSearchTerms(
    Transaction transaction,
    Food food, {
    Map<String, List<String>>? bundledAliasesByFoodId,
  }) async {
    await transaction.delete(
      'food_search_terms',
      where: 'food_id = ?',
      whereArgs: [food.id],
    );
    if (FoodCatalogSources.isRetiredBundledFood(food.source)) return;
    final aliases = await _foodUserAliasDisplaysForFood(transaction, food.id);
    if (FoodCatalogSources.isCurrentBundledFood(food.source)) {
      final bundledAliases =
          bundledAliasesByFoodId ?? await _bundledFoodAliases();
      aliases.insertAll(0, bundledAliases[food.id] ?? const []);
    }
    await _insertFoodSearchTerms(transaction, food, aliases: aliases);
  }

  Future<List<String>> _foodUserAliasDisplaysForFood(
    Transaction transaction,
    String foodId,
  ) async {
    final rows = await transaction.query(
      'food_user_aliases',
      columns: const ['food_id', 'normalized_alias', 'display_alias'],
      where: 'food_id = ?',
      whereArgs: [foodId],
      limit: _maximumFoodUserAliasesPerFood + 1,
    );
    return _validatedFoodUserAliases(
      rows,
      foodId: foodId,
    ).map((alias) => alias.displayAlias).toList(growable: true);
  }

  Future<Map<String, List<String>>> _foodUserAliasDisplaysByFoodId(
    Transaction transaction,
  ) async {
    final aliasesByFoodId = <String, List<String>>{};
    for (final alias in _validatedFoodUserAliases(
      await transaction.query(
        'food_user_aliases',
        columns: const ['food_id', 'normalized_alias', 'display_alias'],
      ),
    )) {
      aliasesByFoodId
          .putIfAbsent(alias.foodId, () => <String>[])
          .add(alias.displayAlias);
    }
    return aliasesByFoodId;
  }

  Future<void> _insertFoodSearchTerms(
    Transaction transaction,
    Food food, {
    Iterable<String> aliases = const [],
  }) async {
    for (final term in _foodSearchTerms(food, aliases: aliases)) {
      await transaction.insert('food_search_terms', {
        'food_id': food.id,
        'normalized_term': term.term,
        'term_kind': term.kind,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  List<({String kind, String term})> _foodSearchTerms(
    Food food, {
    Iterable<String> aliases = const [],
  }) {
    final terms = <({String kind, String term})>{};

    void addText(String value, String kind) {
      for (final normalized in CatalogText.searchTermVariants(
        value,
        maximumInput: 200,
      )) {
        terms.add((kind: kind, term: normalized));
      }
      if (kind != 'barcode') {
        for (final token in CatalogText.searchTokenVariants(
          value,
          maximumInput: 200,
        )) {
          terms.add((kind: 'token', term: token));
        }
      }
    }

    addText(food.name, 'name');
    final englishDisplayName = food.englishDisplayName;
    if (englishDisplayName != null) {
      addText(englishDisplayName, 'alias');
    }
    for (final alias in aliases) {
      addText(alias, 'alias');
    }
    final barcode = food.barcode;
    if (barcode != null) addText(barcode, 'barcode');
    return terms.toList(growable: false);
  }

  Future<void> _backfillFoodUsagePreferences() =>
      _db.transaction((transaction) async {
        await transaction.execute(
          'UPDATE food_preferences SET use_count = ? WHERE use_count > ?',
          [_maximumFoodPreferenceUseCount, _maximumFoodPreferenceUseCount],
        );
        await transaction.execute('''
        INSERT OR IGNORE INTO food_preferences (
          food_id, is_favorite, last_used_at, use_count, last_amount
        )
        SELECT mi.food_id,
               0,
               MAX(m.eaten_at),
               CASE WHEN COUNT(*) > $_maximumFoodPreferenceUseCount
                 THEN $_maximumFoodPreferenceUseCount ELSE COUNT(*) END,
               (
                 SELECT recent.grams
                 FROM meal_items recent
                 JOIN meals recent_meal ON recent_meal.id = recent.meal_id
                 WHERE recent.food_id = mi.food_id
                 ORDER BY recent_meal.eaten_at DESC, recent.rowid DESC
                 LIMIT 1
               )
        FROM meal_items mi
        JOIN meals m ON m.id = mi.meal_id
        GROUP BY mi.food_id
      ''');
      });

  Future<void> _migrateLegacyFoodFavorites() async {
    final raw = await getSetting(_legacyFavoriteFoodIdsKey);
    if (raw == null) return;
    final ids = <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final value in decoded.whereType<String>().take(200)) {
          try {
            ids.add(
              CatalogText.requireIdentifier(value, field: 'favoriteFoodId'),
            );
          } on ArgumentError {
            // Ignore malformed legacy values and retire the legacy setting.
          }
        }
      }
    } on FormatException {
      // The setting is retired below even when it cannot be decoded.
    }
    await _db.transaction((transaction) async {
      for (final id in ids) {
        final food = await transaction.query(
          'foods',
          columns: const ['id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (food.isEmpty) continue;
        final preference = await transaction.query(
          'food_preferences',
          where: 'food_id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (preference.isEmpty) {
          await transaction.insert('food_preferences', {
            'food_id': id,
            'is_favorite': 1,
            'use_count': 0,
          });
        } else {
          await transaction.update(
            'food_preferences',
            {'is_favorite': 1},
            where: 'food_id = ?',
            whereArgs: [id],
          );
        }
      }
      await transaction.delete(
        'settings',
        where: 'key = ?',
        whereArgs: [_legacyFavoriteFoodIdsKey],
      );
    });
  }

  Future<void> _seedSubstanceCatalog() async {
    final starterIds = {
      for (final entry in SubstanceCatalog.entries)
        CatalogText.requireIdentifier(entry.id, field: 'substanceId'),
    };
    if (starterIds.length != SubstanceCatalog.entries.length) {
      throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
    }
    await _db.transaction((transaction) async {
      // A removed bundled entry must not remain as a stale local suggestion.
      // Rows from other sources are deliberately left alone, even if they use
      // an ID that a later bundled catalog also uses.
      final storedStarterRows = await transaction.query(
        'substances',
        columns: const ['id'],
        where: 'source = ?',
        whereArgs: [_starterSubstanceSource],
      );
      for (final row in storedStarterRows) {
        final id = row['id'];
        if (id is! String) {
          throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
        }
        if (!starterIds.contains(id)) {
          await transaction.delete(
            'substances',
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }
      for (final entry in SubstanceCatalog.entries) {
        await _reconcileStarterSubstance(transaction, entry);
      }
    });
  }

  /// Seeds the broad RxNorm bundle as local identity lookup data only. It is
  /// intentionally separate from [SubstanceCatalog], whose small reviewed
  /// list is the only source that may carry safety metadata.
  Future<void> _seedBundledRxNormCatalog({bool force = false}) async {
    final catalog = await _readBundledRxNormCatalog();
    final seedVersion = _rxNormCatalogSeedVersion(catalog);
    if (!force &&
        await getSetting(_rxNormCatalogVersionSettingKey) == seedVersion) {
      return;
    }

    final entriesById = <String, BundledRxNormCatalogEntry>{};
    for (final entry in catalog.entries) {
      final id = CatalogText.requireIdentifier(
        entry.id,
        field: 'rxNormSubstanceId',
      );
      if (entriesById.containsKey(id)) {
        throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
      }
      entriesById[id] = entry;
    }
    if (entriesById.length != catalog.entries.length) {
      throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
    }

    await _db.transaction((transaction) async {
      final foreignIds = await _foreignRxNormSubstanceIds(
        transaction,
        entriesById.keys.toList(growable: false),
      );

      // These rows have no durable references and no safety meaning. A clean
      // replacement makes an updated bundle deterministic and lets the
      // version marker remain a reliable signal that all aliases are current.
      await transaction.delete(
        'substances',
        where: 'source = ?',
        whereArgs: [_bundledRxNormSubstanceSource],
      );

      final updatedAt = DateTime.now().toUtc().toIso8601String();
      final entries = entriesById.entries
          .where((entry) => !foreignIds.contains(entry.key))
          .map((entry) => entry.value)
          .toList(growable: false);
      for (var start = 0; start < entries.length; start += _catalogBatchSize) {
        final end = start + _catalogBatchSize > entries.length
            ? entries.length
            : start + _catalogBatchSize;
        final substanceBatch = transaction.batch();
        final aliasBatch = transaction.batch();
        for (final entry in entries.sublist(start, end)) {
          final id = CatalogText.requireIdentifier(
            entry.id,
            field: 'rxNormSubstanceId',
          );
          final canonicalName = CatalogText.requireDisplayText(
            entry.name,
            field: 'rxNormSubstanceName',
            maximum: 120,
          );
          final normalizedName = CatalogText.normalizeSearchTerm(canonicalName);
          if (normalizedName.isEmpty) {
            throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
          }
          substanceBatch.insert('substances', {
            'id': id,
            'canonical_name': canonicalName,
            'normalized_name': normalizedName,
            'atc_code': null,
            'class_flags_json': '[]',
            'source': _bundledRxNormSubstanceSource,
            'updated_at': updatedAt,
          });
          for (final alias in _searchableSubstanceAliases(
            canonicalName,
            maximum: 120,
          ).entries) {
            aliasBatch.insert('substance_aliases', {
              'substance_id': id,
              'normalized_alias': alias.key,
              'display_alias': alias.value,
            });
          }
        }
        await substanceBatch.commit(noResult: true);
        await aliasBatch.commit(noResult: true);
      }
      // Write only after every row and its lookup aliases are durable in this
      // transaction. A crash or failed bundle leaves no current marker and
      // therefore triggers a complete local rebuild on the next launch.
      await transaction.insert('settings', {
        'key': _rxNormCatalogVersionSettingKey,
        'value': seedVersion,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<Set<String>> _foreignRxNormSubstanceIds(
    Transaction transaction,
    List<String> ids,
  ) async {
    final foreignIds = <String>{};
    final requestedIds = ids.toSet();
    for (var start = 0; start < ids.length; start += _catalogBatchSize) {
      final end = start + _catalogBatchSize > ids.length
          ? ids.length
          : start + _catalogBatchSize;
      final chunk = ids.sublist(start, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await transaction.query(
        'substances',
        columns: const ['id', 'source'],
        where: 'id IN ($placeholders)',
        whereArgs: chunk,
      );
      for (final row in rows) {
        final id = row['id'];
        if (id is! String || !requestedIds.contains(id)) {
          throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
        }
        if (row['source'] != _bundledRxNormSubstanceSource) {
          foreignIds.add(id);
        }
      }
    }
    return foreignIds;
  }

  Future<BundledRxNormCatalog> _readBundledRxNormCatalog() async =>
      BundledRxNormCatalog.parse(
        await rootBundle.loadString(BundledRxNormCatalog.assetPath),
      );

  Future<void> _reconcileStarterSubstance(
    Transaction transaction,
    SubstanceDefinition entry,
  ) async {
    final id = CatalogText.requireIdentifier(entry.id, field: 'substanceId');
    final canonicalName = CatalogText.requireDisplayText(
      entry.canonicalName,
      field: 'substanceName',
      maximum: 200,
    );
    final normalizedName = CatalogText.normalizeSearchTerm(canonicalName);
    if (normalizedName.isEmpty) {
      throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
    }
    final classFlagsJson = jsonEncode(entry.classFlags.toList()..sort());
    final aliases = _starterSubstanceAliases(entry, canonicalName);
    final existing = await transaction.query(
      'substances',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isNotEmpty &&
        existing.single['source'] != _starterSubstanceSource) {
      return;
    }

    final expectedRow = <String, Object?>{
      'canonical_name': canonicalName,
      'normalized_name': normalizedName,
      'atc_code': entry.atcCode,
      'class_flags_json': classFlagsJson,
      'source': _starterSubstanceSource,
    };
    if (existing.isEmpty) {
      await transaction.insert('substances', {
        'id': id,
        ...expectedRow,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } else if (!_matchesStarterSubstance(existing.single, expectedRow)) {
      await transaction.update(
        'substances',
        {
          ...expectedRow,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    final storedAliases = await transaction.query(
      'substance_aliases',
      where: 'substance_id = ?',
      whereArgs: [id],
    );
    if (_matchesStarterAliases(storedAliases, aliases)) return;

    await transaction.delete(
      'substance_aliases',
      where: 'substance_id = ?',
      whereArgs: [id],
    );
    for (final alias in aliases.entries) {
      await transaction.insert('substance_aliases', {
        'substance_id': id,
        'normalized_alias': alias.key,
        'display_alias': alias.value,
      });
    }
  }

  Map<String, String> _starterSubstanceAliases(
    SubstanceDefinition entry,
    String canonicalName,
  ) {
    final aliases = <String, String>{};
    for (final alias in [canonicalName, ...entry.aliases.toList()..sort()]) {
      final displayAlias = CatalogText.requireDisplayText(
        alias,
        field: 'substanceAlias',
        maximum: 200,
      );
      for (final searchableAlias in _searchableSubstanceAliases(
        displayAlias,
        maximum: 200,
      ).entries) {
        aliases.putIfAbsent(searchableAlias.key, () => searchableAlias.value);
      }
    }
    return aliases;
  }

  /// Projects a display alias into full and individual token search terms.
  /// Token rows intentionally retain the full display alias: an interior-word
  /// search may find ``hydrochloride`` without turning the saved medication
  /// name into that ambiguous token.
  Map<String, String> _searchableSubstanceAliases(
    String value, {
    required int maximum,
  }) {
    final displayAlias = CatalogText.requireDisplayText(
      value,
      field: 'substanceAlias',
      maximum: maximum,
    );
    final aliases = <String, String>{};
    for (final normalized in CatalogText.searchTermVariants(
      displayAlias,
      maximumInput: maximum,
    )) {
      aliases.putIfAbsent(normalized, () => displayAlias);
    }
    for (final token in CatalogText.searchTokenVariants(
      displayAlias,
      maximumInput: maximum,
    )) {
      aliases.putIfAbsent(token, () => displayAlias);
    }
    if (aliases.isEmpty) {
      throw const FormatException('Ungültiger lokaler Wirkstoffkatalog');
    }
    return aliases;
  }

  bool _matchesStarterSubstance(
    Map<String, Object?> stored,
    Map<String, Object?> expected,
  ) => expected.entries.every((entry) => stored[entry.key] == entry.value);

  bool _matchesStarterAliases(
    List<Map<String, Object?>> stored,
    Map<String, String> expected,
  ) =>
      stored.length == expected.length &&
      stored.every(
        (row) =>
            row['normalized_alias'] is String &&
            row['display_alias'] is String &&
            expected[row['normalized_alias']] == row['display_alias'],
      );

  void _validateFood(Food food) {
    final id = CatalogText.requireIdentifier(food.id, field: 'foodId');
    final name = CatalogText.requireDisplayText(
      food.name,
      field: 'foodName',
      maximum: 200,
    );
    final englishDisplayName = food.englishDisplayName;
    final normalizedEnglishDisplayName = englishDisplayName == null
        ? null
        : CatalogText.requireDisplayText(
            englishDisplayName,
            field: 'englishDisplayName',
            maximum: 200,
          );
    final source = CatalogText.requireDisplayText(
      food.source,
      field: 'foodSource',
      maximum: 300,
    );
    final barcode = CatalogText.requireBarcode(food.barcode);
    if (food.id != id ||
        food.name != name ||
        food.englishDisplayName != normalizedEnglishDisplayName ||
        food.source != source ||
        food.barcode != barcode) {
      throw ArgumentError.value(food, 'food', 'text must be canonical');
    }
    _validateFoodNumber(food.energyKcal, 'energyKcal', maximum: 1000);
    _validateFoodNumber(food.proteinG, 'proteinG', maximum: 100);
    _validateFoodNumber(food.carbsG, 'carbsG', maximum: 100);
    _validateFoodNumber(food.fatG, 'fatG', maximum: 100);
    _validateFoodNumber(food.fiberG, 'fiberG', maximum: 100);
    if (food.micronutrients.length > NutrientType.values.length) {
      throw ArgumentError.value(food, 'food', 'too many micronutrients');
    }
    if (food.allergenDataVersion < 0 ||
        food.allergenDataVersion > FoodAllergenMetadata.currentVersion) {
      throw ArgumentError.value(
        food.allergenDataVersion,
        'allergenDataVersion',
        'invalid version',
      );
    }
    for (final entry in food.micronutrients.entries) {
      _validateFoodNumber(
        entry.value,
        'micronutrient.${entry.key.name}',
        maximum: 100000,
      );
    }
    _validateFoodTags('allergenTags', food.allergenTags);
    _validateFoodTags('traceTags', food.traceTags);
    _validateFoodTags('ingredientAnalysisTags', food.ingredientAnalysisTags);
    _validateFoodTags('safetyCategories', food.safetyCategories);
    final hasCurrentReviewedProductGtin =
        FoodAllergenMetadata.hasValidReviewedProductGtin(
          barcode: food.barcode,
          reviewedProductGtin: food.reviewedProductGtin,
        );
    if (food.reviewedProductGtin != null && !hasCurrentReviewedProductGtin) {
      throw ArgumentError.value(
        food.reviewedProductGtin,
        'reviewedProductGtin',
        'must be the current valid GTIN',
      );
    }
    if (food.allergenDataExplicitlyReviewed &&
        (!FoodAllergenMetadata.hasValidExplicitReviewMarker(
              source: food.source,
              version: food.allergenDataVersion,
              explicitlyReviewed: true,
            ) ||
            !hasCurrentReviewedProductGtin)) {
      throw ArgumentError.value(
        food,
        'food',
        'invalid explicit allergen-data review marker',
      );
    }
    if (food.allergenDataAvailable &&
        !FoodAllergenMetadata.canReportNoListedAllergens(
          source: food.source,
          version: food.allergenDataVersion,
          explicitlyReviewed: food.allergenDataExplicitlyReviewed,
          sourceArraysComplete: food.allergenDataSourceArraysComplete,
          barcode: food.barcode,
          reviewedProductGtin: food.reviewedProductGtin,
          allergenTags: food.allergenTags,
          traceTags: food.traceTags,
        )) {
      throw ArgumentError.value(
        food,
        'food',
        'complete allergen data requires supported source terms',
      );
    }
    if (food.safetyCategories.any(
      (category) => !_foodSafetyCategories.contains(category),
    )) {
      throw ArgumentError.value(
        food.safetyCategories,
        'safetyCategories',
        'unsupported food safety category',
      );
    }
    final servingSize = food.servingSize;
    if (servingSize != null) {
      final canonicalServingSize = CatalogText.requireDisplayText(
        servingSize,
        field: 'servingSize',
        maximum: 80,
      );
      if (servingSize != canonicalServingSize) {
        throw ArgumentError.value(
          servingSize,
          'servingSize',
          'must be canonical',
        );
      }
    }
    final servingQuantity = food.servingQuantity;
    if (servingQuantity != null) {
      _validateFoodNumber(servingQuantity, 'servingQuantity', maximum: 10000);
      if (servingQuantity == 0) {
        throw ArgumentError.value(
          servingQuantity,
          'servingQuantity',
          'must be positive',
        );
      }
    }
    final nutriScore = food.nutriScoreGrade;
    if (nutriScore != null && !RegExp(r'^[a-e]$').hasMatch(nutriScore)) {
      throw ArgumentError.value(nutriScore, 'nutriScoreGrade', 'invalid grade');
    }
    _foodSnapshot(food);
  }

  void _validateFoodNumber(
    double value,
    String field, {
    required double maximum,
  }) {
    if (!value.isFinite || value < 0 || value > maximum) {
      throw ArgumentError.value(value, field, 'invalid value');
    }
  }

  void _validateFoodTags(String field, List<String> values) {
    if (values.length > 100) {
      throw ArgumentError.value(values, field, 'too many tags');
    }
    final seen = <String>{};
    for (final value in values) {
      final canonical = CatalogText.requireDisplayText(
        value,
        field: field,
        maximum: 120,
      );
      if (value != canonical || !seen.add(canonical)) {
        throw ArgumentError.value(
          values,
          field,
          'must be canonical and unique',
        );
      }
    }
  }

  MedicationScheduleSlot _scheduleSlotForMedication(
    Iterable<MedicationScheduleSlot> scheduleSlots,
    MedicationScheduleSlot selected,
  ) {
    for (final slot in scheduleSlots) {
      if (slot.id == selected.id &&
          slot.hour == selected.hour &&
          slot.minute == selected.minute) {
        return slot;
      }
    }
    throw ArgumentError.value(
      selected,
      'slot',
      'must belong to the medication schedule',
    );
  }

  Medication _normalizedMedicationForStorage(Medication medication) {
    final result = const MedicationEntryValidator().validate(medication);
    return switch (result) {
      ValidMedicationEntry(:final normalizedMedication) => normalizedMedication,
      InvalidMedicationEntry(:final issues) => throw ArgumentError.value(
        issues,
        'medication',
        'invalid medication entry',
      ),
    };
  }

  /// A persisted intake is evidence for the plan that existed at that time.
  /// Do not let a later edit reinterpret it as a different product, strength,
  /// timing, or course. Archiving is deliberately a separate UPDATE-only
  /// operation and therefore does not pass through this guard.
  ///
  /// A supply snapshot is deliberately excluded: changing a physical count
  /// starts a new local estimate and does not reinterpret an earlier intake.
  bool _changesDocumentedMedicationPlan(
    Medication stored,
    Medication incoming,
  ) =>
      stored.id != incoming.id ||
      stored.name != incoming.name ||
      stored.isSupplement != incoming.isSupplement ||
      stored.dosageForm != incoming.dosageForm ||
      stored.prescriber != incoming.prescriber ||
      stored.reason != incoming.reason ||
      stored.foodRequirement != incoming.foodRequirement ||
      !_sameCalendarDate(stored.startDate, incoming.startDate) ||
      !_sameCalendarDate(stored.endDate, incoming.endDate) ||
      stored.scheduleHour != incoming.scheduleHour ||
      stored.scheduleMinute != incoming.scheduleMinute ||
      !_sameScheduleSlots(stored.scheduleSlots, incoming.scheduleSlots) ||
      !_sameIngredients(stored.ingredients, incoming.ingredients);

  bool _sameCalendarDate(DateTime? first, DateTime? second) {
    if (first == null || second == null) return first == second;
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  bool _sameScheduleSlots(
    List<MedicationScheduleSlot>? first,
    List<MedicationScheduleSlot>? second,
  ) {
    if (first == null || second == null) return first == second;
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      final left = first[index];
      final right = second[index];
      if (left.id != right.id ||
          left.hour != right.hour ||
          left.minute != right.minute) {
        return false;
      }
    }
    return true;
  }

  bool _sameIngredients(
    List<MedicationIngredient> first,
    List<MedicationIngredient> second,
  ) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      final left = first[index];
      final right = second[index];
      if (left.name != right.name ||
          left.amount != right.amount ||
          left.unit != right.unit ||
          left.canonicalId != right.canonicalId ||
          left.canonicalName != right.canonicalName ||
          left.atcCode != right.atcCode ||
          left.isCompatibilityUnresolved != right.isCompatibilityUnresolved ||
          left.requiresManualIdentityReview !=
              right.requiresManualIdentityReview ||
          !_sameStrings(left.classFlags, right.classFlags)) {
        return false;
      }
    }
    return true;
  }

  bool _sameStrings(List<String> first, List<String> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }

  List<Map<String, Object?>> _normalizeFoodBackupRows(
    List<Map<String, Object?>> rows,
  ) {
    if (rows.length > _maximumBackupFoodRows) {
      throw const FormatException('Zu viele Lebensmittel im Backup');
    }
    final ids = <String>{};
    final barcodes = <String>{};
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final food = Food.fromMap(row);
        _validateFood(food);
        final updatedAt = _requireStoredDate(
          row['updated_at'],
          field: 'updated_at',
        );
        if (!ids.add(food.id)) {
          throw const FormatException('Doppeltes Lebensmittel im Backup');
        }
        final barcode = food.barcode;
        if (barcode != null && !barcodes.add(barcode)) {
          throw const FormatException('Doppelter Barcode im Backup');
        }
        normalized.add({
          ...food.toMap(),
          'updated_at': updatedAt.toUtc().toIso8601String(),
        });
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültiges Lebensmittel im Backup');
      }
    }
    return normalized;
  }

  _ValidatedFoodUserAlias _validatedFoodUserAlias({
    required String foodId,
    required String displayAlias,
  }) {
    final normalizedFoodId = CatalogText.requireIdentifier(
      foodId,
      field: 'foodId',
    );
    final canonicalDisplayAlias = CatalogText.requireDisplayText(
      displayAlias,
      field: 'foodUserAlias',
      maximum: CatalogText.maximumSearchCharacters,
    );
    final normalizedAlias = CatalogText.normalizeSearchTerm(
      canonicalDisplayAlias,
      maximumInput: CatalogText.maximumSearchCharacters,
    );
    final tokens = CatalogText.searchTokens(normalizedAlias);
    if (normalizedAlias.runes.length < _minimumFoodUserAliasRunes ||
        normalizedAlias.runes.length > CatalogText.maximumSearchCharacters ||
        tokens.isEmpty ||
        tokens.length > CatalogText.maximumSearchTokens) {
      throw ArgumentError.value(
        displayAlias,
        'foodUserAlias',
        'must contain a usable search name',
      );
    }
    return _ValidatedFoodUserAlias(
      foodId: normalizedFoodId,
      normalizedAlias: normalizedAlias,
      displayAlias: canonicalDisplayAlias,
    );
  }

  List<_ValidatedFoodUserAlias> _validatedFoodUserAliases(
    Iterable<Map<String, Object?>> rows, {
    String? foodId,
  }) {
    final aliases = <_ValidatedFoodUserAlias>[];
    final normalizedAliases = <String>{};
    final countsByFoodId = <String, int>{};
    for (final row in rows) {
      final storedFoodId = row['food_id'];
      final storedNormalizedAlias = row['normalized_alias'];
      final storedDisplayAlias = row['display_alias'];
      if (storedFoodId is! String ||
          storedNormalizedAlias is! String ||
          storedDisplayAlias is! String) {
        throw const FormatException('Ungültiger persönlicher Lebensmittelname');
      }
      try {
        final alias = _validatedFoodUserAlias(
          foodId: storedFoodId,
          displayAlias: storedDisplayAlias,
        );
        final aliasKey = '${alias.foodId}\u0000${alias.normalizedAlias}';
        if (alias.foodId != storedFoodId ||
            alias.displayAlias != storedDisplayAlias ||
            alias.normalizedAlias != storedNormalizedAlias ||
            (foodId != null && alias.foodId != foodId) ||
            !normalizedAliases.add(aliasKey)) {
          throw const FormatException(
            'Ungültiger persönlicher Lebensmittelname',
          );
        }
        final count = (countsByFoodId[alias.foodId] ?? 0) + 1;
        if (count > _maximumFoodUserAliasesPerFood) {
          throw const FormatException('Zu viele persönliche Lebensmittelnamen');
        }
        countsByFoodId[alias.foodId] = count;
        aliases.add(alias);
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültiger persönlicher Lebensmittelname');
      }
    }
    return aliases;
  }

  List<Map<String, Object?>> _normalizeFoodUserAliasBackupRows(
    List<Map<String, Object?>> rows,
  ) {
    try {
      return _validatedFoodUserAliases(rows)
          .map(
            (alias) => <String, Object?>{
              'food_id': alias.foodId,
              'normalized_alias': alias.normalizedAlias,
              'display_alias': alias.displayAlias,
            },
          )
          .toList(growable: false);
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException('Ungültiger persönlicher Lebensmittelname');
    }
  }

  List<Map<String, Object?>> _normalizeFoodPreferenceBackupRows(
    List<Map<String, Object?>> rows,
  ) {
    if (rows.length > _maximumBackupFoodRows) {
      throw const FormatException('Zu viele Lebensmittelpräferenzen im Backup');
    }
    final ids = <String>{};
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final idValue = row['food_id'];
        if (idValue is! String) throw const FormatException();
        final foodId = CatalogText.requireIdentifier(idValue, field: 'foodId');
        if (!ids.add(foodId)) {
          throw const FormatException(
            'Doppelte Lebensmittelpräferenz im Backup',
          );
        }
        final favorite = row['is_favorite'];
        if (favorite is! int || (favorite != 0 && favorite != 1)) {
          throw const FormatException(
            'Ungültige Lebensmittelpräferenz im Backup',
          );
        }
        final useCount = row['use_count'];
        if (useCount is! int ||
            useCount < 0 ||
            useCount > _maximumFoodPreferenceUseCount) {
          throw const FormatException(
            'Ungültige Lebensmittelpräferenz im Backup',
          );
        }
        final lastUsedRaw = row['last_used_at'];
        final lastUsedAt = lastUsedRaw == null
            ? null
            : _requireStoredDate(lastUsedRaw, field: 'last_used_at');
        final lastAmountRaw = row['last_amount'];
        if (lastAmountRaw != null && lastAmountRaw is! num) {
          throw const FormatException(
            'Ungültige Lebensmittelpräferenz im Backup',
          );
        }
        final lastAmount = lastAmountRaw == null
            ? null
            : (lastAmountRaw as num?)?.toDouble();
        if (lastAmount != null &&
            (!lastAmount.isFinite || lastAmount <= 0 || lastAmount > 5000)) {
          throw const FormatException(
            'Ungültige Lebensmittelpräferenz im Backup',
          );
        }
        normalized.add({
          'food_id': foodId,
          'is_favorite': favorite,
          'last_used_at': lastUsedAt?.toUtc().toIso8601String(),
          'use_count': useCount,
          'last_amount': lastAmount,
        });
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException(
          'Ungültige Lebensmittelpräferenz im Backup',
        );
      }
    }
    return normalized;
  }

  List<Map<String, Object?>> _normalizeMealItemBackupRows(
    List<Map<String, Object?>> rows,
  ) {
    final ids = <String>{};
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final idValue = row['id'];
        final mealIdValue = row['meal_id'];
        final foodIdValue = row['food_id'];
        final gramsValue = row['grams'];
        if (idValue is! String ||
            mealIdValue is! String ||
            foodIdValue is! String ||
            gramsValue is! num) {
          throw const FormatException('Ungültiger Mahlzeiteneintrag im Backup');
        }
        final id = CatalogText.requireIdentifier(idValue, field: 'mealItemId');
        final mealId = CatalogText.requireIdentifier(
          mealIdValue,
          field: 'mealId',
        );
        final foodId = CatalogText.requireIdentifier(
          foodIdValue,
          field: 'foodId',
        );
        final grams = gramsValue.toDouble();
        if (!ids.add(id) || !grams.isFinite || grams <= 0 || grams > 5000) {
          throw const FormatException('Ungültiger Mahlzeiteneintrag im Backup');
        }
        final rawSnapshot = row['food_snapshot_json'];
        final snapshot = _foodFromSnapshot(rawSnapshot, expectedFoodId: foodId);
        normalized.add({
          'id': id,
          'meal_id': mealId,
          'food_id': foodId,
          'grams': grams,
          // Old backups had no snapshot. A validated snapshot is retained;
          // every other case is rebuilt from the restored food row.
          'food_snapshot_json': snapshot == null
              ? '{}'
              : _foodSnapshot(snapshot),
        });
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültiger Mahlzeiteneintrag im Backup');
      }
    }
    return normalized;
  }

  List<Map<String, Object?>> _normalizeQuickNutritionEntryBackupRows(
    List<Map<String, Object?>> rows,
  ) {
    final mealIds = <String>{};
    final normalized = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        if (row.length != _quickNutritionBackupColumns.length ||
            !row.keys.toSet().containsAll(_quickNutritionBackupColumns)) {
          throw const FormatException(
            'Ungültiger Schnellnährwert-Eintrag im Backup',
          );
        }
        final rawMealId = row['meal_id'];
        if (rawMealId is! String) {
          throw const FormatException(
            'Ungültiger Schnellnährwert-Eintrag im Backup',
          );
        }
        final mealId = CatalogText.requireIdentifier(
          rawMealId,
          field: 'mealId',
        );
        if (mealId != rawMealId || !mealIds.add(mealId)) {
          throw const FormatException(
            'Ungültiger Schnellnährwert-Eintrag im Backup',
          );
        }
        double? value(String field) {
          final raw = row[field];
          if (raw == null) return null;
          if (raw is! num) {
            throw const FormatException(
              'Ungültiger Schnellnährwert-Eintrag im Backup',
            );
          }
          return raw.toDouble();
        }

        final entry = QuickNutritionEntry(
          energyKcal: value('energy_kcal'),
          proteinG: value('protein_g'),
          carbsG: value('carbs_g'),
          fatG: value('fat_g'),
        );
        normalized.add(_quickNutritionEntryRow(mealId, entry));
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException(
          'Ungültiger Schnellnährwert-Eintrag im Backup',
        );
      }
    }
    return normalized;
  }

  /// A quick aggregate needs a matching meal header and can never share that
  /// header with itemized foods. Do this before the destructive restore
  /// transaction so malformed backup data cannot rely on SQLite trigger order.
  void _validateQuickNutritionBackupRelationships(
    Map<String, List<Map<String, Object?>>> tables,
  ) {
    final quickRows = tables['quick_nutrition_entries'];
    if (quickRows == null || quickRows.isEmpty) return;

    final mealIds = <String>{};
    for (final row in tables['meals'] ?? const []) {
      final rawId = row['id'];
      if (rawId is! String) {
        throw const FormatException('Ungültige Mahlzeit im Backup');
      }
      try {
        final mealId = CatalogText.requireIdentifier(rawId, field: 'mealId');
        if (mealId != rawId || !mealIds.add(mealId)) {
          throw const FormatException('Ungültige Mahlzeit im Backup');
        }
      } on FormatException {
        rethrow;
      } on Object {
        throw const FormatException('Ungültige Mahlzeit im Backup');
      }
    }

    final itemizedMealIds = <String>{
      for (final row in tables['meal_items'] ?? const [])
        if (row['meal_id'] is String) row['meal_id']! as String,
    };
    for (final row in quickRows) {
      final mealId = row['meal_id'];
      if (mealId is! String ||
          !mealIds.contains(mealId) ||
          itemizedMealIds.contains(mealId)) {
        throw const FormatException(
          'Eine Mahlzeit im Backup darf nicht gleichzeitig Lebensmittel und Schnellnährwerte enthalten',
        );
      }
    }
  }

  DateTime _requireStoredDate(Object? value, {required String field}) {
    final parsed = _parseStoredDate(value);
    if (parsed == null) {
      throw FormatException('Ungültiges Datum im Backup: $field');
    }
    return parsed;
  }

  DateTime? _parseStoredDate(Object? value) {
    if (value is! String || value.length > 64) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed == null || parsed.year < 2000 || parsed.year > 2100) {
      return null;
    }
    return parsed.toUtc();
  }

  Set<String> _stringSetFromJson(Object? value) {
    if (value is! String || value.length > 2048) return const {};
    try {
      final decoded = jsonDecode(value);
      if (decoded is! List || decoded.length > 50) return const {};
      return decoded
          .whereType<String>()
          .where(
            (item) =>
                item.length <= 120 &&
                item.trim().isNotEmpty &&
                !CatalogText.hasUnsafeText(item),
          )
          .map((item) => item.trim())
          .toSet();
    } on FormatException {
      return const {};
    }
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
      final portable = Map<String, Object?>.of(row);
      if (portable['basis'] == ShoppingScanBasis.labelText.name) {
        // A proof object is deliberately live and non-portable. Even a row
        // that looks current can have been manually constructed in a backup,
        // so never restore its green label claim without a fresh scan.
        if (portable['verdict'] == ShoppingVerdict.noListedAllergens.name) {
          portable['verdict'] = ShoppingVerdict.unclear.name;
          portable['matched_terms_json'] = '[]';
        }
        portable['label_provenance'] = null;
        portable['label_proof_fingerprint'] = null;
        portable['label_profile_fingerprint'] = null;
        portable['label_matcher_version'] = null;
      }
      if (portable['basis'] == ShoppingScanBasis.productData.name) {
        // A product all-clear is authorized by the current catalog row and
        // profile at one local transaction. Backups cannot carry that live
        // authority, so preserve the identity but require a fresh review.
        if (portable['verdict'] == ShoppingVerdict.noListedAllergens.name) {
          portable['verdict'] = ShoppingVerdict.unclear.name;
          portable['matched_terms_json'] = '[]';
        }
        portable['product_provenance'] = null;
        portable['product_review_fingerprint'] = null;
        portable['product_profile_fingerprint'] = null;
        portable['product_matcher_version'] = null;
      }
      if (portable['basis'] ==
          ShoppingScanBasis.crossCheckedProductAndLabel.name) {
        // A combined green is two independent local capabilities, not a
        // portable assertion. Downgrade each green source separately, then
        // derive the persisted result again so no imported disagreement can
        // present as a definitive red or green result.
        // Parse source evidence directly before the final model validation.
        // Version-22 backups can legitimately lack the later same-package
        // attestation field; parsing them as a full scan first would reject a
        // row we can safely downgrade to yellow.
        final hadSamePackageConfirmation =
            portable['combined_capture_binding'] ==
            ShoppingScanCombinedCaptureBinding.userAttestedSamePackage.name;
        ShoppingScanCombinedEvidence? evidence;
        try {
          evidence = ShoppingScanCombinedEvidence.fromStorageFields(
            productVerdictValue: portable['combined_product_verdict'],
            labelVerdictValue: portable['combined_label_verdict'],
            productTermsValue: portable['combined_product_terms_json'],
            labelTermsValue: portable['combined_label_terms_json'],
            labelIncompletenessReasonsValue:
                portable['combined_label_incompleteness_json'],
          );
        } on Object {
          evidence = null;
        }
        if (evidence != null) {
          final productVerdict =
              evidence.productVerdict == ShoppingVerdict.noListedAllergens
              ? ShoppingVerdict.unclear
              : evidence.productVerdict;
          final labelVerdict =
              evidence.labelVerdict == ShoppingVerdict.noListedAllergens
              ? ShoppingVerdict.unclear
              : evidence.labelVerdict;
          portable['combined_product_verdict'] = productVerdict.name;
          portable['combined_label_verdict'] = labelVerdict.name;
          portable['combined_product_terms_json'] = jsonEncode(
            evidence.productMatchedTerms,
          );
          portable['combined_label_terms_json'] = jsonEncode(
            evidence.labelMatchedTerms,
          );
          portable['combined_label_incompleteness_json'] = jsonEncode(
            evidence.labelIncompletenessReasons
                .map((reason) => reason.name)
                .toList(growable: false),
          );
          final matchedTerms = <String>{
            ...evidence.productMatchedTerms,
            ...evidence.labelMatchedTerms,
          }.toList()..sort();
          portable['matched_terms_json'] = jsonEncode(matchedTerms);
          portable['verdict'] = productVerdict == labelVerdict
              ? productVerdict.name
              : ShoppingVerdict.unclear.name;
          if (evidence.productVerdict == ShoppingVerdict.noListedAllergens) {
            portable['product_provenance'] = null;
            portable['product_review_fingerprint'] = null;
            portable['product_profile_fingerprint'] = null;
            portable['product_matcher_version'] = null;
          }
          if (evidence.labelVerdict == ShoppingVerdict.noListedAllergens) {
            portable['label_provenance'] = null;
            portable['label_proof_fingerprint'] = null;
            portable['label_profile_fingerprint'] = null;
            portable['label_matcher_version'] = null;
            portable['combined_label_incompleteness_json'] = jsonEncode([
              (hadSamePackageConfirmation
                      ? LabelCompletenessReason.nonPortableCaptureAttestation
                      : LabelCompletenessReason.samePackageNotConfirmed)
                  .name,
            ]);
          }
          // The combined marker is local audit context. Keeping it after the
          // source-authority downgrade would be misleading, even for red or
          // yellow rows that remain historically useful.
          portable['combined_provenance'] = null;
          portable['combined_capture_binding'] = null;
          portable['combined_capture_attestation_fingerprint'] = null;
          portable['combined_review_fingerprint'] = null;
        }
      }
      final scan = ShoppingScan.tryFromStorageMap(portable);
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

final class _ValidatedFoodUserAlias {
  const _ValidatedFoodUserAlias({
    required this.foodId,
    required this.normalizedAlias,
    required this.displayAlias,
  });

  final String foodId;
  final String normalizedAlias;
  final String displayAlias;
}

String _requireShoppingBarcode(String value, {required String field}) {
  final normalized = CatalogText.requireBarcode(value);
  if (normalized == null) {
    throw ArgumentError.value(value, field, 'a barcode is required');
  }
  return normalized;
}

String _activeFoodSourceWhere(String sourceColumn) {
  final placeholders = List.filled(
    FoodCatalogSources.retiredBundledFoodSources.length,
    '?',
  ).join(', ');
  return '$sourceColumn NOT IN ($placeholders)';
}

const _starterFoodSource = FoodCatalogSources.starter;
const _retiredStarterFoodSource = FoodCatalogSources.retiredStarter;
const _starterSubstanceSource = 'CarePilot curated starter catalog';
const _bundledRxNormSubstanceSource = BundledRxNormCatalog.sourceId;
const _legacyFavoriteFoodIdsKey = 'favorite_food_ids';
String _bundledFoodCatalogSeedVersion(
  ({BundledFoodCatalog starter, BundledBlsFoodCatalog bls}) catalogs,
) =>
    '${catalogs.starter.manifest.id}/${catalogs.starter.manifest.version}/'
    '${catalogs.starter.manifest.contentRevision}/'
    '${BundledFoodCatalog.safetyCategoryMappingRevision}|'
    '${catalogs.bls.manifest.id}/${catalogs.bls.manifest.version}/'
    '${catalogs.bls.manifest.contentRevision}';
String _rxNormCatalogSeedVersion(BundledRxNormCatalog catalog) =>
    '${catalog.manifest.id}/${catalog.manifest.version}/'
    '${catalog.manifest.contentRevision}';
const _starterFoodCatalogVersionSettingKey = 'starter_food_catalog_version';
const _rxNormCatalogVersionSettingKey = 'rxnorm_identity_catalog_version';
const _legacyRetiredFoodMigrationSettingKey =
    'legacy_retired_food_source_migration_version';
const _legacyRetiredFoodMigrationVersion = '1';
const _openFoodFactsAllergenMigrationSettingKey =
    'open_food_facts_allergen_metadata_migration_version';
const _openFoodFactsAllergenMigrationVersion = '4';
const _openFoodFactsAllergenDataVersion = FoodAllergenMetadata.currentVersion;
const _openFoodFactsApiSource = 'Open Food Facts API v3';
const _foodSearchIndexVersionSettingKey = 'food_search_index_version';
const _foodSearchIndexVersion = '5';
const _medicationPersonalSearchIndexVersionSettingKey =
    'medication_personal_search_index_version';
const _medicationPersonalSearchIndexVersion = '1';
const _foodPreferenceBackfillVersionSettingKey =
    'food_preference_backfill_version';
const _foodPreferenceBackfillVersion = '2';
const _derivedFoodSettingKeys = <String>{
  _starterFoodCatalogVersionSettingKey,
  _legacyRetiredFoodMigrationSettingKey,
  _openFoodFactsAllergenMigrationSettingKey,
  _foodSearchIndexVersionSettingKey,
  _foodPreferenceBackfillVersionSettingKey,
};
const _derivedCatalogSettingKeys = <String>{
  ..._derivedFoodSettingKeys,
  _rxNormCatalogVersionSettingKey,
  _medicationPersonalSearchIndexVersionSettingKey,
};
const _catalogBatchSize = 200;
const _maximumMealItemsPerWrite = 100;
const _foodSafetyCategories = <String>{
  'alcohol',
  'caffeine',
  'grapefruit',
  'vitamin-k-rich',
};
const _maximumBackupFoodRows = BackupRowLimits.standardHistoryRows;
const _maximumFoodUserAliasesPerFood = 8;
const _minimumFoodUserAliasRunes = 2;
const _maximumFoodPreferenceUseCount = 1000000;
const _minimumFrequentFoodUseCount = 2;
const _maximumFrequentFoodCandidates = 50;
const _maximumRecentMealSuggestionResults = 6;
const _maximumRecentMealSuggestionCandidates = 30;
const _maximumRecentMealSuggestionItems = 12;
const _maximumPersonalMedicationSearchResults = 6;
const _maximumPersonalMedicationIndexedPlans = 250;
const _personalMedicationIndexPlanOrderBy =
    'CASE WHEN archived_at IS NULL THEN 0 ELSE 1 END, created_at DESC, id ASC';
const _personalMedicationNameTermKind = 'name';
const _personalMedicationTokenTermKind = 'token';
const _quickNutritionBackupColumns = <String>{
  'meal_id',
  'energy_kcal',
  'protein_g',
  'carbs_g',
  'fat_g',
};
const _externalCatalogConsentSettingKeys = <String>{
  'open_food_facts_text_search_enabled',
  'rxnorm_lookup_enabled',
  'dsld_supplement_lookup_enabled',
};

bool _hasLegacyAtcSubject(Iterable<Map<String, Object?>> rules) => rules.any(
  (rule) =>
      SafetyRuleValidation.isAtcLikeSubject(rule['ingredient_a']) ||
      SafetyRuleValidation.isAtcLikeSubject(rule['ingredient_b']),
);

List<SafetyRule>? _parseStoredSafetyRules(
  Iterable<Map<String, Object?>> rows, {
  required int schemaVersion,
}) {
  try {
    final rules = rows.map(_parseStoredSafetyRule).toList(growable: false);
    if (rules.map((rule) => rule.id).toSet().length != rules.length ||
        rules.any(
          (rule) => !SafetyRuleValidation.isSemanticallyValid(
            rule,
            schemaVersion: schemaVersion,
          ),
        )) {
      return null;
    }
    return rules;
  } on Object {
    return null;
  }
}

SafetyRule _parseStoredSafetyRule(Map<String, Object?> row) {
  String text(String field) {
    final value = row[field];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Ungültiges gespeichertes Regelfeld: $field');
    }
    return value;
  }

  final storedMatchCount = row['minimum_match_count'];
  if (storedMatchCount != null &&
      (storedMatchCount is! num ||
          !storedMatchCount.isFinite ||
          storedMatchCount != storedMatchCount.roundToDouble())) {
    throw const FormatException('Ungültige gespeicherte Mindestanzahl');
  }
  final storedSpacing = row['minimum_spacing_hours'];
  if (storedSpacing != null && storedSpacing is! num) {
    throw const FormatException('Ungültiger gespeicherter Mindestabstand');
  }
  final reviewedAt = DateTime.tryParse(text('reviewed_at'));
  if (reviewedAt == null) {
    throw const FormatException('Ungültiges gespeichertes Prüfdatum');
  }
  return SafetyRule(
    id: text('id'),
    ingredientA: text('ingredient_a'),
    ingredientB: text('ingredient_b'),
    severity: SafetySeverity.values.byName(text('severity')),
    problem: text('problem'),
    action: text('action'),
    evidenceQuality: text('evidence_quality'),
    source: text('source'),
    reviewedAt: reviewedAt.toUtc(),
    minimumSpacingHours: (storedSpacing as num?)?.toDouble(),
    minimumMatchCount: (storedMatchCount as num?)?.toInt(),
  );
}

const _allowedTables = <String>{
  'profiles',
  'settings',
  'foods',
  'food_user_aliases',
  'food_preferences',
  'meals',
  'meal_items',
  'quick_nutrition_entries',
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
  'cycle_entries',
  'shopping_guard_scans',
  'audit_events',
};

const _deviceLocalSettingKeys = <String>{
  'app_lock_enabled',
  cycleTrackingEnabledSettingKey,
  'open_food_facts_enabled',
  ..._derivedCatalogSettingKeys,
  ..._externalCatalogConsentSettingKeys,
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
  ...MedicationSupplyReminder.deviceLocalSettingKeys,
};

const _importOrder = <String>[
  'profiles',
  'settings',
  'foods',
  'food_user_aliases',
  // Derived terms are intentionally excluded from encrypted backups and are
  // rebuilt from food rows after import.
  'food_search_terms',
  'food_preferences',
  'meals',
  'meal_items',
  'quick_nutrition_entries',
  'medications',
  // Derived terms are intentionally excluded from encrypted backups and are
  // rebuilt from medication rows after import.
  'medication_personal_search_terms',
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
  'cycle_entries',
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

Map<String, Object?> _cycleEntryToMap(
  CycleEntry entry, {
  required String createdAt,
  required String updatedAt,
}) => {
  'id': entry.id,
  'local_date': cycleDateKey(entry.date),
  'flow': entry.flow.name,
  'symptoms_json': jsonEncode(
    entry.symptoms.map((symptom) => symptom.name).toList()..sort(),
  ),
  'symptom_intensity': entry.symptomIntensity,
  'notes': entry.notes,
  'created_at': createdAt,
  'updated_at': updatedAt,
};

CycleEntry _cycleEntryFromMap(Map<String, Object?> map) {
  final id = map['id'];
  final date = map['local_date'];
  final flowName = map['flow'];
  final symptomsJson = map['symptoms_json'];
  final symptomIntensity = map['symptom_intensity'];
  final notes = map['notes'];
  if (id is! String ||
      date is! String ||
      flowName is! String ||
      symptomsJson is! String ||
      symptomsJson.length > 512 ||
      (symptomIntensity != null && symptomIntensity is! int) ||
      (notes != null && notes is! String)) {
    throw const FormatException('Ungültiger Zykluseintrag');
  }
  final parsedDate = cycleDateFromKey(date);
  final flow = MenstrualFlow.values
      .where((value) => value.name == flowName)
      .firstOrNull;
  final decodedSymptoms = jsonDecode(symptomsJson);
  if (parsedDate == null || flow == null || decodedSymptoms is! List) {
    throw const FormatException('Ungültiger Zykluseintrag');
  }
  final symptomNames = <String>{};
  for (final value in decodedSymptoms) {
    if (value is! String || !symptomNames.add(value)) {
      throw const FormatException('Ungültiger Zykluseintrag');
    }
  }
  final symptoms = <CycleSymptom>{};
  for (final name in symptomNames) {
    final symptom = CycleSymptom.values
        .where((value) => value.name == name)
        .firstOrNull;
    if (symptom == null) {
      throw const FormatException('Ungültiger Zykluseintrag');
    }
    symptoms.add(symptom);
  }
  try {
    return CycleEntry(
      id: id,
      date: parsedDate,
      flow: flow,
      symptoms: symptoms,
      symptomIntensity: symptomIntensity as int?,
      notes: notes as String?,
    );
  } on ArgumentError {
    throw const FormatException('Ungültiger Zykluseintrag');
  }
}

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
