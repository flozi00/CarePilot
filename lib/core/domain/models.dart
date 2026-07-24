import 'dart:convert';

import 'package:sqflite_sqlcipher/sqflite.dart';

import '../catalog/catalog_text.dart';
import '../security/food_allergen_review_record_verifier.dart';
import 'food_allergen_metadata.dart';
import 'food_serving_preset.dart';

enum DataConfidence { manufacturer, verified, community, estimated, generic }

enum IntakeStatus { taken, missed, unknown }

/// A user-recorded label or plan note, not an instruction from CarePilot.
enum MedicationFoodRequirement { unknown, withFood, independent }

enum NutritionDayType { regular, training, rest }

class MacroSplit {
  MacroSplit({
    required this.proteinPercent,
    required this.carbsPercent,
    required this.fatPercent,
  }) {
    _validate();
  }

  final double proteinPercent;
  final double carbsPercent;
  final double fatPercent;

  void _validate() {
    final values = [proteinPercent, carbsPercent, fatPercent];
    if (values.any((value) => !value.isFinite || value < 5 || value > 80) ||
        (proteinPercent + carbsPercent + fatPercent - 100).abs() > 0.01) {
      throw ArgumentError('Macro percentages must each be 5–80 and total 100');
    }
  }

  MacroTargets targetsFor(double energyKcal) {
    if (!energyKcal.isFinite || energyKcal < 1200 || energyKcal > 6000) {
      throw ArgumentError.value(energyKcal, 'energyKcal', 'must be 1200–6000');
    }
    return MacroTargets(
      proteinG: energyKcal * proteinPercent / 100 / 4,
      carbsG: energyKcal * carbsPercent / 100 / 4,
      fatG: energyKcal * fatPercent / 100 / 9,
    );
  }

  Map<String, Object?> toJson() => {
    'proteinPercent': proteinPercent,
    'carbsPercent': carbsPercent,
    'fatPercent': fatPercent,
  };

  static MacroSplit? fromJson(Object? value) {
    if (value is! Map) return null;
    final protein = (value['proteinPercent'] as num?)?.toDouble();
    final carbs = (value['carbsPercent'] as num?)?.toDouble();
    final fat = (value['fatPercent'] as num?)?.toDouble();
    if (protein == null || carbs == null || fat == null) return null;
    try {
      return MacroSplit(
        proteinPercent: protein,
        carbsPercent: carbs,
        fatPercent: fat,
      );
    } on ArgumentError {
      return null;
    }
  }
}

class MacroTargets {
  const MacroTargets({
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final double proteinG;
  final double carbsG;
  final double fatG;
}

enum SafetySeverity { critical, major, spacing, monitor, insufficient }

enum RecommendationKind {
  safety,
  medication,
  nutrition,
  recovery,
  activity,
  dataQuality,
}

enum HealthMetricType {
  steps,
  workout,
  activeEnergy,
  sleep,
  heartRate,
  restingHeartRate,
  hrv,
  height,
  weight,
  bodyFat,
  respiratoryRate,
  oxygenSaturation,
}

enum NutrientType {
  calcium,
  magnesium,
  iron,
  potassium,
  zinc,
  sodium,
  vitaminC,
  vitaminD,
  vitaminB12,
  folate,
  omega3,
}

extension NutrientTypeInfo on NutrientType {
  String get label => switch (this) {
    NutrientType.calcium => 'Calcium',
    NutrientType.magnesium => 'Magnesium',
    NutrientType.iron => 'Eisen',
    NutrientType.potassium => 'Kalium',
    NutrientType.zinc => 'Zink',
    NutrientType.sodium => 'Natrium',
    NutrientType.vitaminC => 'Vitamin C',
    NutrientType.vitaminD => 'Vitamin D',
    NutrientType.vitaminB12 => 'Vitamin B12',
    NutrientType.folate => 'Folat',
    NutrientType.omega3 => 'Omega-3-Fettsäuren',
  };

  String get unit => switch (this) {
    NutrientType.vitaminD ||
    NutrientType.vitaminB12 ||
    NutrientType.folate => 'µg',
    NutrientType.omega3 => 'g',
    _ => 'mg',
  };
}

enum WorkoutType { strength, cardio, mobility, walk, sport }

class Quantity {
  const Quantity(this.value, this.unit, {this.minimum, this.maximum});

  final double value;
  final String unit;
  final double? minimum;
  final double? maximum;

  Map<String, Object?> toJson() => {
    'value': value,
    'unit': unit,
    'minimum': minimum,
    'maximum': maximum,
  };

  factory Quantity.fromJson(Map<String, Object?> json) => Quantity(
    (json['value'] as num).toDouble(),
    json['unit']! as String,
    minimum: (json['minimum'] as num?)?.toDouble(),
    maximum: (json['maximum'] as num?)?.toDouble(),
  );
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.goal,
    required this.diet,
    required this.activityLevel,
    required this.caloriesVisible,
    required this.completed,
    this.heightCm,
    this.weightKg,
    this.calorieTarget = 2100,
    this.proteinTarget = 80,
    this.fiberTarget = 30,
    this.trainingCalorieTarget,
    this.restCalorieTarget,
    this.macroSplit,
    this.allergies = const [],
    this.safetyFlags = const [],
  });

  final String id;
  final String goal;
  final String diet;
  final String activityLevel;
  final bool caloriesVisible;
  final bool completed;
  final double? heightCm;
  final double? weightKg;
  final double calorieTarget;
  final double proteinTarget;
  final double fiberTarget;
  final double? trainingCalorieTarget;
  final double? restCalorieTarget;
  final MacroSplit? macroSplit;
  final List<String> allergies;
  final List<String> safetyFlags;

  Map<String, Object?> toMap() => {
    'id': id,
    'goal': goal,
    'diet': diet,
    'activity_level': activityLevel,
    'calories_visible': caloriesVisible ? 1 : 0,
    'completed': completed ? 1 : 0,
    'height_cm': heightCm,
    'weight_kg': weightKg,
    'calorie_target': calorieTarget,
    'protein_target': proteinTarget,
    'fiber_target': fiberTarget,
    'nutrition_targets_json': jsonEncode({
      'trainingCalorieTarget': trainingCalorieTarget,
      'restCalorieTarget': restCalorieTarget,
      'macroSplit': macroSplit?.toJson(),
    }),
    'allergies_json': jsonEncode(allergies),
    'safety_flags_json': jsonEncode(safetyFlags),
  };

  factory UserProfile.fromMap(Map<String, Object?> map) {
    final targets = _jsonObject(map['nutrition_targets_json'] as String?);
    return UserProfile(
      id: map['id']! as String,
      goal: map['goal']! as String,
      diet: map['diet']! as String,
      activityLevel: map['activity_level']! as String,
      caloriesVisible: map['calories_visible'] == 1,
      completed: map['completed'] == 1,
      heightCm: (map['height_cm'] as num?)?.toDouble(),
      weightKg: (map['weight_kg'] as num?)?.toDouble(),
      calorieTarget: (map['calorie_target'] as num).toDouble(),
      proteinTarget: (map['protein_target'] as num).toDouble(),
      fiberTarget: (map['fiber_target'] as num).toDouble(),
      trainingCalorieTarget: _optionalEnergyTarget(
        targets['trainingCalorieTarget'],
      ),
      restCalorieTarget: _optionalEnergyTarget(targets['restCalorieTarget']),
      macroSplit: MacroSplit.fromJson(targets['macroSplit']),
      allergies: List<String>.from(
        jsonDecode(map['allergies_json']! as String) as List,
      ),
      safetyFlags: List<String>.from(
        jsonDecode(map['safety_flags_json']! as String) as List,
      ),
    );
  }

  double calorieTargetFor(NutritionDayType dayType) => switch (dayType) {
    NutritionDayType.training => trainingCalorieTarget ?? calorieTarget,
    NutritionDayType.rest => restCalorieTarget ?? calorieTarget,
    NutritionDayType.regular => calorieTarget,
  };

  MacroTargets? macroTargetsFor(NutritionDayType dayType) => caloriesVisible
      ? macroSplit?.targetsFor(calorieTargetFor(dayType))
      : null;

  double proteinTargetFor(NutritionDayType dayType) =>
      macroTargetsFor(dayType)?.proteinG ?? proteinTarget;
}

class Food {
  const Food({
    required this.id,
    required this.name,
    required this.energyKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.confidence,
    required this.source,
    this.barcode,
    this.micronutrients = const {},
    this.allergenTags = const [],
    this.traceTags = const [],
    this.ingredientAnalysisTags = const [],
    this.safetyCategories = const [],
    this.allergenDataAvailable = false,
    this.allergenDataVersion = 0,
    this.allergenDataExplicitlyReviewed = false,
    this.allergenDataSourceArraysComplete = false,
    this.reviewedProductGtin,
    this.servingSize,
    this.servingQuantity,
    this.nutriScoreGrade,
    this.englishDisplayName,
    this.hasUntrustedHistoricalSnapshot = false,
    FoodAllergenReviewAuthority? localAllergenReviewAuthority,
  }) : _localAllergenReviewAuthority = localAllergenReviewAuthority;

  final String id;
  final String name;
  final double energyKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final DataConfidence confidence;
  final String source;
  final String? barcode;
  final Map<NutrientType, double> micronutrients;
  final List<String> allergenTags;
  final List<String> traceTags;
  final List<String> ingredientAnalysisTags;
  final List<String> safetyCategories;
  final bool allergenDataAvailable;
  final int allergenDataVersion;
  final bool allergenDataExplicitlyReviewed;
  final bool allergenDataSourceArraysComplete;
  final String? reviewedProductGtin;
  final String? servingSize;
  final double? servingQuantity;
  final String? nutriScoreGrade;
  final String? englishDisplayName;

  /// Device-local capability set only after the repository validates its
  /// private reviewed-product record. It deliberately has no public
  /// constructor parameter, map representation, or backup form.
  final FoodAllergenReviewAuthority? _localAllergenReviewAuthority;

  /// The opaque local review capability, if this object was hydrated through
  /// the repository. It cannot be constructed from a [Food] map or by the
  /// public [Food] constructor.
  FoodAllergenReviewAuthority? get localAllergenReviewAuthority =>
      _localAllergenReviewAuthority;

  bool get hasLocalAllergenReviewAuthority =>
      _localAllergenReviewAuthority?.authorizes(this) ?? false;

  /// A source-backed serving shortcut, if both stored source fields remain
  /// usable. Legacy partial metadata stays readable but cannot become a meal
  /// preset.
  FoodServingPreset? get servingPreset => FoodServingPreset.tryCreate(
    label: servingSize,
    quantity: servingQuantity,
  );

  /// Read-only provenance set when a historical meal snapshot cannot be
  /// validated. It is deliberately not persisted back to the food catalog.
  final bool hasUntrustedHistoricalSnapshot;

  /// Returns the localized display name when the catalog has one, otherwise
  /// the canonical stored name. Callers pass a locale's language code, not a
  /// full locale tag.
  String displayNameForLanguageCode(String languageCode) =>
      languageCode.toLowerCase() == 'en' && englishDisplayName != null
      ? englishDisplayName!
      : name;

  Food scaled(double grams) {
    final factor = grams / 100;
    return Food(
      id: id,
      name: name,
      energyKcal: energyKcal * factor,
      proteinG: proteinG * factor,
      carbsG: carbsG * factor,
      fatG: fatG * factor,
      fiberG: fiberG * factor,
      confidence: confidence,
      source: source,
      barcode: barcode,
      micronutrients: {
        for (final entry in micronutrients.entries)
          entry.key: entry.value * factor,
      },
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientAnalysisTags,
      safetyCategories: safetyCategories,
      allergenDataAvailable: allergenDataAvailable,
      allergenDataVersion: allergenDataVersion,
      allergenDataExplicitlyReviewed: allergenDataExplicitlyReviewed,
      allergenDataSourceArraysComplete: allergenDataSourceArraysComplete,
      reviewedProductGtin: reviewedProductGtin,
      servingSize: servingSize,
      servingQuantity: servingQuantity,
      nutriScoreGrade: nutriScoreGrade,
      englishDisplayName: englishDisplayName,
      hasUntrustedHistoricalSnapshot: hasUntrustedHistoricalSnapshot,
    );
  }

  /// Keeps immutable historical food facts while replacing only its optional
  /// locale-specific display metadata.
  Food withEnglishDisplayName(
    String? value, {
    bool? hasUntrustedHistoricalSnapshot,
  }) => Food(
    id: id,
    name: name,
    energyKcal: energyKcal,
    proteinG: proteinG,
    carbsG: carbsG,
    fatG: fatG,
    fiberG: fiberG,
    confidence: confidence,
    source: source,
    barcode: barcode,
    micronutrients: micronutrients,
    allergenTags: allergenTags,
    traceTags: traceTags,
    ingredientAnalysisTags: ingredientAnalysisTags,
    safetyCategories: safetyCategories,
    allergenDataAvailable: allergenDataAvailable,
    allergenDataVersion: allergenDataVersion,
    allergenDataExplicitlyReviewed: allergenDataExplicitlyReviewed,
    allergenDataSourceArraysComplete: allergenDataSourceArraysComplete,
    reviewedProductGtin: reviewedProductGtin,
    servingSize: servingSize,
    servingQuantity: servingQuantity,
    nutriScoreGrade: nutriScoreGrade,
    englishDisplayName: value,
    hasUntrustedHistoricalSnapshot:
        hasUntrustedHistoricalSnapshot ?? this.hasUntrustedHistoricalSnapshot,
  );

  Food withUntrustedHistoricalSnapshot() => withEnglishDisplayName(
    englishDisplayName,
    hasUntrustedHistoricalSnapshot: true,
  );

  /// Produces a portable/storage-safe view. This only removes an ephemeral
  /// repository capability; it retains the reviewed source facts so a later
  /// local authority check can compare the exact product record.
  Food withoutLocalAllergenReviewAuthority() {
    if (_localAllergenReviewAuthority == null && !allergenDataAvailable) {
      return this;
    }
    return Food(
      id: id,
      name: name,
      energyKcal: energyKcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      fiberG: fiberG,
      confidence: confidence,
      source: source,
      barcode: barcode,
      micronutrients: micronutrients,
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientAnalysisTags,
      safetyCategories: safetyCategories,
      allergenDataAvailable: false,
      allergenDataVersion: allergenDataVersion,
      allergenDataExplicitlyReviewed: allergenDataExplicitlyReviewed,
      allergenDataSourceArraysComplete: allergenDataSourceArraysComplete,
      reviewedProductGtin: reviewedProductGtin,
      servingSize: servingSize,
      servingQuantity: servingQuantity,
      nutriScoreGrade: nutriScoreGrade,
      englishDisplayName: englishDisplayName,
      hasUntrustedHistoricalSnapshot: hasUntrustedHistoricalSnapshot,
    );
  }

  /// Attaches an opaque capability that was read from the repository-owned
  /// local authority record. The capability is bound to every canonical food
  /// fact, so an authority for another product (or an edited product) is
  /// discarded rather than copied.
  ///
  /// The only producer of [FoodAllergenReviewAuthority] validates a
  /// device-local HMAC sidecar through the core-security verifier.
  Food withVerifiedLocalAllergenReviewAuthority(
    FoodAllergenReviewAuthority authority,
  ) {
    if (!authority.authorizes(this)) return withoutLocalAllergenReviewAuthority();
    return Food(
      id: id,
      name: name,
      energyKcal: energyKcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      fiberG: fiberG,
      confidence: confidence,
      source: source,
      barcode: barcode,
      micronutrients: micronutrients,
      allergenTags: allergenTags,
      traceTags: traceTags,
      ingredientAnalysisTags: ingredientAnalysisTags,
      safetyCategories: safetyCategories,
      allergenDataAvailable: true,
      allergenDataVersion: allergenDataVersion,
      allergenDataExplicitlyReviewed: allergenDataExplicitlyReviewed,
      allergenDataSourceArraysComplete: allergenDataSourceArraysComplete,
      reviewedProductGtin: reviewedProductGtin,
      servingSize: servingSize,
      servingQuantity: servingQuantity,
      nutriScoreGrade: nutriScoreGrade,
      englishDisplayName: englishDisplayName,
      hasUntrustedHistoricalSnapshot: hasUntrustedHistoricalSnapshot,
      localAllergenReviewAuthority: authority,
    );
  }

  Map<String, Object?> toMap() {
    final storedAllergenDataVersion = _allergenDataVersion(allergenDataVersion);
    final hasCurrentReviewedProductGtin =
        FoodAllergenMetadata.hasValidReviewedProductGtin(
          barcode: barcode,
          reviewedProductGtin: reviewedProductGtin,
        );
    final storedExplicitReview =
        FoodAllergenMetadata.hasValidExplicitReviewMarker(
          source: source,
          version: storedAllergenDataVersion,
          explicitlyReviewed: allergenDataExplicitlyReviewed,
        ) &&
        hasCurrentReviewedProductGtin;
    // The authority capability is process-local. Persisting its outcome
    // would let a generic save, snapshot, or backup claim green without the
    // repository sidecar, so every map is deliberately yellow.
    const storedAllergenDataAvailable = false;
    return {
      'id': id,
      'name': name,
      'barcode': barcode,
      'energy_kcal': energyKcal,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
      'fiber_g': fiberG,
      'micronutrients_json': jsonEncode({
        for (final entry in micronutrients.entries) entry.key.name: entry.value,
      }),
      'metadata_json': jsonEncode({
        'allergenTags': allergenTags,
        'traceTags': traceTags,
        'ingredientAnalysisTags': ingredientAnalysisTags,
        'safetyCategories': safetyCategories,
        'allergenDataAvailable': storedAllergenDataAvailable,
        'allergenDataVersion': storedAllergenDataVersion,
        'allergenDataExplicitlyReviewed': storedExplicitReview,
        'allergenDataSourceArraysComplete': allergenDataSourceArraysComplete,
        'reviewedProductGtin': storedExplicitReview
            ? reviewedProductGtin
            : null,
        'servingSize': servingSize,
        'servingQuantity': servingQuantity,
        'nutriScoreGrade': nutriScoreGrade,
        'displayNameEn': englishDisplayName,
      }),
      'confidence': confidence.name,
      'source': source,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  factory Food.fromMap(Map<String, Object?> map) {
    final metadata = _strictFoodMetadataObject(map['metadata_json'] as String?);
    final ingredientAnalysisTags = _strictFoodTagList(
      metadata['ingredientAnalysisTags'],
    );
    final safetyCategories = _strictFoodTagList(metadata['safetyCategories']);
    if (metadata.containsKey('safetyCategories') && safetyCategories == null) {
      throw const FormatException('Invalid food safety categories');
    }
    final allergenDataVersion = _allergenDataVersion(
      metadata['allergenDataVersion'],
    );
    final source = map['source']! as String;
    final barcode = map['barcode'] as String?;
    final parsedReviewedProductGtin = _reviewedProductGtin(
      metadata['reviewedProductGtin'],
    );
    final hasCurrentReviewedProductGtin =
        FoodAllergenMetadata.hasValidReviewedProductGtin(
          barcode: barcode,
          reviewedProductGtin: parsedReviewedProductGtin,
        );
    final hasValidExplicitReviewMarker =
        FoodAllergenMetadata.hasValidExplicitReviewMarker(
          source: source,
          version: allergenDataVersion,
          explicitlyReviewed:
              metadata['allergenDataExplicitlyReviewed'] == true,
        );
    // Invalid or stale proof is deliberately discarded on read. Declared tags
    // remain below so a conflict cannot be hidden by a damaged proof field.
    final reviewedProductGtin =
        hasValidExplicitReviewMarker && hasCurrentReviewedProductGtin
        ? parsedReviewedProductGtin
        : null;
    final allergenDataExplicitlyReviewed =
        hasValidExplicitReviewMarker && hasCurrentReviewedProductGtin;
    final allergenDataSourceArraysComplete =
        metadata['allergenDataSourceArraysComplete'] == true;
    return Food(
      id: map['id']! as String,
      name: map['name']! as String,
      barcode: barcode,
      energyKcal: (map['energy_kcal'] as num).toDouble(),
      proteinG: (map['protein_g'] as num).toDouble(),
      carbsG: (map['carbs_g'] as num).toDouble(),
      fatG: (map['fat_g'] as num).toDouble(),
      fiberG: (map['fiber_g'] as num).toDouble(),
      micronutrients: _micronutrientsFromJson(
        map['micronutrients_json'] as String?,
      ),
      // A damaged source array cannot support a green verdict, but any safe
      // declared term still matters for conflict detection.
      allergenTags: _declaredFoodTagList(metadata['allergenTags']),
      traceTags: _declaredFoodTagList(metadata['traceTags']),
      ingredientAnalysisTags: ingredientAnalysisTags ?? const [],
      safetyCategories: safetyCategories ?? const [],
      // A metadata map is portable user data, never an authority record.
      // Keep the validated reviewed-product facts below for a repository
      // sidecar comparison, but force every raw map/backup/snapshot to start
      // yellow until that private local record is verified.
      allergenDataAvailable: false,
      allergenDataVersion: allergenDataVersion,
      allergenDataExplicitlyReviewed: allergenDataExplicitlyReviewed,
      allergenDataSourceArraysComplete: allergenDataSourceArraysComplete,
      reviewedProductGtin: reviewedProductGtin,
      servingSize: _boundedString(metadata['servingSize'], maximum: 80),
      servingQuantity: _boundedNumber(
        metadata['servingQuantity'],
        minimum: 0,
        maximum: 10000,
      ),
      nutriScoreGrade: _nutriScoreGrade(metadata['nutriScoreGrade']),
      englishDisplayName: _optionalDisplayNameEn(metadata['displayNameEn']),
      confidence: DataConfidence.values.byName(map['confidence']! as String),
      source: source,
    );
  }
}

/// Opaque, device-local proof that one exact food record was explicitly
/// reviewed against current product data. Its constructor is private; callers
/// can obtain it only after a MAC-protected device-local marker verifies.
///
/// The marker never appears in [Food.toMap], snapshots, backups, or public
/// settings APIs. It is deliberately not a substitute for medical advice.
final class FoodAllergenReviewAuthority {
  FoodAllergenReviewAuthority._({
    required String foodId,
    required String fingerprint,
    required String nonce,
  }) : _foodId = foodId,
       _fingerprint = fingerprint,
       _nonce = nonce;

  static const settingKeyPrefix = 'food_allergen_review_authority:v1:';
  static const _maximumStoredRecordCharacters = 256 * 1024;

  final String _foodId;
  final String _fingerprint;
  final String _nonce;

  /// This exact-match predicate makes an authority non-transferable between
  /// products and invalid after any product-fact edit.
  bool authorizes(Food food) =>
      _nonce.isNotEmpty &&
      food.id == _foodId &&
      _hasCompleteReviewedFacts(food) &&
      _fingerprintFor(food) == _fingerprint;

  static bool isPrivateSettingKey(String key) =>
      key.startsWith(settingKeyPrefix);

  /// Canonical non-secret input for the repository-private sidecar signer.
  /// Knowing it is insufficient to create an authority without the device
  /// HMAC key and an opaque, reserved review receipt.
  static String reviewedFoodFingerprintFor(Food food) => _fingerprintFor(food);

  /// Removes the private capability alongside every generic food write.
  static Future<void> removeForFood(
    DatabaseExecutor database,
    String foodId,
  ) => database.delete(
    'settings',
    where: 'key = ?',
    whereArgs: [_settingKeyFor(foodId)],
  );

  /// Reads and validates a MAC-protected device-local marker. Supplying a
  /// fake [database] alone cannot manufacture authority because the
  /// core-security verifier also requires this device's secure-storage key.
  static Future<FoodAllergenReviewAuthority?> readFromDeviceLocalStorage(
    DatabaseExecutor database,
    Food food,
  ) async {
    if (!_hasCompleteReviewedFacts(food)) return null;
    final rows = await database.query(
      'settings',
      columns: const ['value'],
      where: 'key = ?',
      whereArgs: [_settingKeyFor(food.id)],
      limit: 1,
    );
    if (rows.length != 1) return null;
    return _readStoredRecord(food, rows.single['value']);
  }

  /// Batch-hydrates only complete reviewed foods from their private local
  /// sidecars. Each returned authority still verifies its exact food
  /// fingerprint and device-local MAC; missing or malformed records fail
  /// closed just like a single-record read.
  ///
  /// Batches are deliberately bounded below SQLite's variable limit. Current
  /// food type-ahead paths request at most 50 results, so they use one read.
  static Future<Map<String, FoodAllergenReviewAuthority>>
  readManyFromDeviceLocalStorage(
    DatabaseExecutor database,
    Iterable<Food> foods,
  ) async {
    final foodsBySettingKey = <String, Food>{};
    for (final food in foods) {
      if (_hasCompleteReviewedFacts(food)) {
        foodsBySettingKey[_settingKeyFor(food.id)] = food;
      }
    }
    if (foodsBySettingKey.isEmpty) return const {};

    const maximumSidecarsPerQuery = 100;
    final entries = foodsBySettingKey.entries.toList(growable: false);
    final authorities = <String, FoodAllergenReviewAuthority>{};
    for (
      var start = 0;
      start < entries.length;
      start += maximumSidecarsPerQuery
    ) {
      final end = start + maximumSidecarsPerQuery < entries.length
          ? start + maximumSidecarsPerQuery
          : entries.length;
      final batch = entries.sublist(start, end);
      final rows = await database.query(
        'settings',
        columns: const ['key', 'value'],
        where: 'key IN (${List.filled(batch.length, '?').join(', ')})',
        whereArgs: batch.map((entry) => entry.key).toList(growable: false),
      );
      final verified = await Future.wait(
        rows.map((row) async {
          final key = row['key'];
          final food = key is String ? foodsBySettingKey[key] : null;
          if (food == null) return null;
          final authority = await _readStoredRecord(food, row['value']);
          return authority == null ? null : MapEntry(food.id, authority);
        }),
      );
      for (final entry in verified) {
        if (entry != null) authorities[entry.key] = entry.value;
      }
    }
    return authorities;
  }

  static Future<FoodAllergenReviewAuthority?> _readStoredRecord(
    Food food,
    Object? raw,
  ) async {
    if (raw is! String || raw.length > _maximumStoredRecordCharacters) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      final fingerprint = _fingerprintFor(food);
      final nonce = await FoodAllergenReviewRecordVerifier.verifiedNonce(
        foodId: food.id,
        expectedFingerprint: fingerprint,
        record: decoded,
      );
      if (nonce == null) return null;
      return FoodAllergenReviewAuthority._(
        foodId: food.id,
        fingerprint: fingerprint,
        nonce: nonce,
      );
    } on Object {
      return null;
    }
  }

  static bool _hasCompleteReviewedFacts(Food food) =>
      FoodAllergenMetadata.canReportNoListedAllergens(
        source: food.source,
        version: food.allergenDataVersion,
        explicitlyReviewed: food.allergenDataExplicitlyReviewed,
        sourceArraysComplete: food.allergenDataSourceArraysComplete,
        barcode: food.barcode,
        reviewedProductGtin: food.reviewedProductGtin,
        allergenTags: food.allergenTags,
        traceTags: food.traceTags,
      );

  static String _settingKeyFor(String foodId) =>
      '$settingKeyPrefix${CatalogText.requireIdentifier(foodId, field: 'foodId')}';

  static String _fingerprintFor(Food food) => jsonEncode({
    'id': food.id,
    'name': food.name,
    'barcode': food.barcode,
    'energyKcal': _number(food.energyKcal),
    'proteinG': _number(food.proteinG),
    'carbsG': _number(food.carbsG),
    'fatG': _number(food.fatG),
    'fiberG': _number(food.fiberG),
    'micronutrients': {
      for (final entry in _sortedMicronutrients(food.micronutrients).entries)
        entry.key: _number(entry.value),
    },
    'confidence': food.confidence.name,
    'source': food.source,
    'allergenTags': _sortedStrings(food.allergenTags),
    'traceTags': _sortedStrings(food.traceTags),
    'ingredientAnalysisTags': _sortedStrings(food.ingredientAnalysisTags),
    'safetyCategories': _sortedStrings(food.safetyCategories),
    'allergenDataVersion': food.allergenDataVersion,
    'allergenDataExplicitlyReviewed': food.allergenDataExplicitlyReviewed,
    'allergenDataSourceArraysComplete': food.allergenDataSourceArraysComplete,
    'reviewedProductGtin': food.reviewedProductGtin,
    'servingSize': food.servingSize,
    'servingQuantity': food.servingQuantity == null
        ? null
        : _number(food.servingQuantity!),
    'nutriScoreGrade': food.nutriScoreGrade,
    'englishDisplayName': food.englishDisplayName,
  });

  static Map<String, double> _sortedMicronutrients(
    Map<NutrientType, double> micronutrients,
  ) {
    final entries = micronutrients.entries.toList()
      ..sort((left, right) => left.key.name.compareTo(right.key.name));
    return {for (final entry in entries) entry.key.name: entry.value};
  }

  static List<String> _sortedStrings(Iterable<String> values) {
    final sorted = values.toList()..sort();
    return sorted;
  }

  static String _number(double value) => value == 0 ? '0' : value.toString();
}

class MealItem {
  const MealItem({
    required this.food,
    required this.grams,
    this.mealItemId,
    this.hasUnconfirmedPhotoAmount = false,
  });

  final Food food;
  final double grams;

  /// The durable row identity when this item was read from a saved meal.
  ///
  /// It is intentionally absent for drafts and new entries. Editing uses it
  /// to retain the exact historical snapshot for the selected row, including
  /// when a meal contains the same food more than once.
  final String? mealItemId;

  /// Transient provenance for a photo-flow fallback amount.
  ///
  /// It is deliberately not serialized: the meal form must first turn this
  /// into a deliberately confirmed gram amount before a write is allowed.
  final bool hasUnconfirmedPhotoAmount;
}

/// A deliberately limited nutrition total recorded without identifying foods.
///
/// This is for a known calorie or macro total when an itemized food record is
/// unavailable. A null value is unknown, never zero. It does not contain food
/// identity, ingredients, fibre, micronutrients, or safety-category data.
class QuickNutritionEntry {
  QuickNutritionEntry({
    this.energyKcal,
    this.proteinG,
    this.carbsG,
    this.fatG,
  }) {
    final values = <({String field, double? value, double maximum})>[
      (
        field: 'energyKcal',
        value: energyKcal,
        maximum: maximumEnergyKcal,
      ),
      (
        field: 'proteinG',
        value: proteinG,
        maximum: maximumMacronutrientGrams,
      ),
      (
        field: 'carbsG',
        value: carbsG,
        maximum: maximumMacronutrientGrams,
      ),
      (
        field: 'fatG',
        value: fatG,
        maximum: maximumMacronutrientGrams,
      ),
    ];
    for (final value in values) {
      final amount = value.value;
      if (amount != null &&
          (!amount.isFinite || amount < 0 || amount > value.maximum)) {
        throw ArgumentError.value(
          amount,
          value.field,
          'must be finite and between 0 and ${value.maximum}',
        );
      }
    }
    if (!values.any((value) => (value.value ?? 0) > 0)) {
      throw ArgumentError(
        'At least one known quick nutrition total must be positive',
      );
    }
    if (hasGrossEnergyMacroMismatch(
      energyKcal: energyKcal,
      proteinG: proteinG,
      fatG: fatG,
    )) {
      throw ArgumentError.value(
        energyKcal,
        'energyKcal',
        'is materially below the known protein and fat totals',
      );
    }
  }

  /// A generous but finite ceiling prevents accidental unit mistakes from
  /// becoming durable diary totals while still allowing an aggregate entry.
  static const maximumEnergyKcal = 20000.0;
  static const maximumMacronutrientGrams = 5000.0;

  /// A gross input-integrity floor, not a dietary or label-compliance rule.
  ///
  /// Protein and fat use their standard 4/9 kcal-per-gram factors. The
  /// carbohydrate field intentionally does not contribute to this hard floor:
  /// it can include fibre, polyols, or other low-energy carbohydrates, but the
  /// quick entry has no metadata to distinguish them. The check is one-sided
  /// because alcohol and omitted nutrients can legitimately make energy higher
  /// than the entered protein/fat totals.
  static const proteinEnergyKcalPerGram = 4.0;
  static const fatEnergyKcalPerGram = 9.0;

  /// The allowed shortfall is deliberately broad enough for label rounding,
  /// serving multiplication, and small transcription differences. It remains
  /// a guard against material unit or digit mistakes rather than a claim that
  /// the totals form a complete nutrition label.
  static const minimumEnergyConsistencyToleranceKcal = 25.0;
  static const energyConsistencyToleranceFraction = 0.20;

  static double knownProteinAndFatEnergyKcal({
    double? proteinG,
    double? fatG,
  }) =>
      (proteinG ?? 0) * proteinEnergyKcalPerGram +
      (fatG ?? 0) * fatEnergyKcalPerGram;

  static double energyConsistencyToleranceKcal(double expectedEnergyKcal) {
    final proportional = expectedEnergyKcal *
        energyConsistencyToleranceFraction;
    return proportional > minimumEnergyConsistencyToleranceKcal
        ? proportional
        : minimumEnergyConsistencyToleranceKcal;
  }

  /// Returns true only for a calorie total that is materially lower than the
  /// known protein/fat energy after the deliberately conservative tolerance.
  /// A null calorie total remains unknown and is therefore never rejected.
  static bool hasGrossEnergyMacroMismatch({
    required double? energyKcal,
    required double? proteinG,
    required double? fatG,
  }) {
    if (energyKcal == null) return false;
    final expectedEnergyKcal = knownProteinAndFatEnergyKcal(
      proteinG: proteinG,
      fatG: fatG,
    );
    if (expectedEnergyKcal <= 0) return false;
    return energyKcal + energyConsistencyToleranceKcal(expectedEnergyKcal) <
        expectedEnergyKcal;
  }

  final double? energyKcal;
  final double? proteinG;
  final double? carbsG;
  final double? fatG;

  bool get hasKnownEnergyKcal => energyKcal != null;
  bool get hasKnownProtein => proteinG != null;
  bool get hasKnownCarbs => carbsG != null;
  bool get hasKnownFat => fatG != null;

  int get knownMacronutrientCount =>
      [energyKcal, proteinG, carbsG, fatG].whereType<double>().length;

  bool get hasUnknownMacronutrients => knownMacronutrientCount < 4;
}

enum MealSlot { breakfast, lunch, dinner, snacks, other }

class Meal {
  Meal({
    required this.id,
    required this.eatenAt,
    required this.items,
    this.label,
    this.slot,
    this.quickNutrition,
  }) {
    if (quickNutrition != null && items.isNotEmpty) {
      throw ArgumentError(
        'A meal cannot contain food items and quick nutrition totals',
      );
    }
  }

  final String id;
  final DateTime eatenAt;
  final List<MealItem> items;
  final String? label;
  final MealSlot? slot;

  /// Present only for a non-itemized quick nutrition entry. Repository and
  /// SQLite boundaries reject a meal that has both this and [items].
  final QuickNutritionEntry? quickNutrition;

  bool get isQuickNutrition => quickNutrition != null;

  /// Quick totals contain no food-category data, and an empty/corrupt item
  /// collection cannot support a medication-food conclusion either.
  bool get hasIncompleteFoodCategoryContext =>
      isQuickNutrition ||
      items.isEmpty ||
      items.any((item) => item.food.hasUntrustedHistoricalSnapshot);
}

/// A deliberately non-persistent, local suggestion reconstructed from a
/// previously recorded meal.
///
/// Its items must come from the current food catalog rather than the
/// historical meal snapshot. Selecting one only fills a new editable meal
/// draft; it never represents a saved meal or a completed safety review.
class RecentMealSuggestion {
  const RecentMealSuggestion({
    required this.items,
    this.label,
    this.slot,
  });

  final List<MealItem> items;
  final String? label;
  final MealSlot? slot;
}

class NutritionSummary {
  const NutritionSummary({
    this.energyKcal = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
    this.fiberG = 0,
    this.mealCount = 0,
    this.estimatedItems = 0,
    this.micronutrients = const {},
    this.quickNutritionEntryCount = 0,
    this.incompleteQuickNutritionEntryCount = 0,
    this.hasCompleteEnergyKcalData = true,
    this.hasCompleteProteinData = true,
    this.hasCompleteCarbsData = true,
    this.hasCompleteFatData = true,
  });

  final double energyKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final int mealCount;
  final int estimatedItems;
  final Map<NutrientType, double> micronutrients;

  /// The number of non-itemized totals included in this summary. Their fibre,
  /// micronutrients, food identity, and safety categories remain unknown.
  final int quickNutritionEntryCount;

  /// The subset of [quickNutritionEntryCount] missing at least one displayed
  /// calorie or macro total. Nulls must stay unknown rather than becoming 0.
  final int incompleteQuickNutritionEntryCount;

  final bool hasCompleteEnergyKcalData;
  final bool hasCompleteProteinData;
  final bool hasCompleteCarbsData;
  final bool hasCompleteFatData;

  /// Total recorded nutrition entries, including identity-free quick totals.
  /// [mealCount] remains limited to itemized, food-backed meals.
  int get recordedEntryCount => mealCount + quickNutritionEntryCount;

  bool get hasIncompleteEnergyData => !hasCompleteEnergyKcalData;
  bool get hasIncompleteProteinData => !hasCompleteProteinData;
  bool get hasIncompleteCarbsData => !hasCompleteCarbsData;
  bool get hasIncompleteFatData => !hasCompleteFatData;

  bool get hasIncompleteMacronutrientData =>
      !hasCompleteEnergyKcalData ||
      !hasCompleteProteinData ||
      !hasCompleteCarbsData ||
      !hasCompleteFatData;

  bool get hasIncompleteNutrientData => quickNutritionEntryCount > 0;
}

class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.items,
    required this.servings,
    required this.prepMinutes,
    this.notes,
  });

  final String id;
  final String name;
  final List<MealItem> items;
  final int servings;
  final int prepMinutes;
  final String? notes;
}

class PantryItem {
  const PantryItem({
    required this.id,
    required this.food,
    required this.grams,
    required this.updatedAt,
    this.expiresOn,
  });

  final String id;
  final Food food;
  final double grams;
  final DateTime updatedAt;
  final DateTime? expiresOn;
}

class ExerciseSet {
  const ExerciseSet({
    required this.exercise,
    required this.repetitions,
    required this.weightKg,
  });

  final String exercise;
  final int repetitions;
  final double weightKg;

  Map<String, Object?> toJson() => {
    'exercise': exercise,
    'repetitions': repetitions,
    'weightKg': weightKg,
  };

  factory ExerciseSet.fromJson(Map<String, Object?> json) => ExerciseSet(
    exercise: json['exercise']! as String,
    repetitions: (json['repetitions'] as num).toInt(),
    weightKg: (json['weightKg'] as num).toDouble(),
  );
}

class ManualWorkout {
  const ManualWorkout({
    required this.id,
    required this.type,
    required this.startedAt,
    required this.durationMinutes,
    required this.perceivedExertion,
    required this.sets,
    this.notes,
  });

  final String id;
  final WorkoutType type;
  final DateTime startedAt;
  final int durationMinutes;
  final int perceivedExertion;
  final List<ExerciseSet> sets;
  final String? notes;

  double get strengthVolume =>
      sets.fold(0, (sum, set) => sum + set.repetitions * set.weightKg);
}

class MedicationIngredient {
  const MedicationIngredient({
    required this.name,
    required this.amount,
    required this.unit,
    this.canonicalId,
    this.canonicalName,
    this.atcCode,
    this.classFlags = const [],
    this.isCompatibilityUnresolved = false,
    this.requiresManualIdentityReview = false,
  });

  final String name;
  final double amount;
  final String unit;
  final String? canonicalId;
  final String? canonicalName;
  final String? atcCode;
  final List<String> classFlags;

  /// Set only when backup restoration preserves a safe historic dose or unit
  /// syntax that current entry validation no longer accepts. Its raw name is
  /// retained for the person's record, but must not be auto-resolved by a
  /// safety rule until they explicitly re-enter it in the current form.
  final bool isCompatibilityUnresolved;

  /// Keeps a manually confirmed remote external suggestion unresolved.
  /// A later save must not turn it into a local safety identity merely because
  /// the displayed name happens to match a curated alias. It is cleared only
  /// by explicitly selecting a trusted local catalog match.
  final bool requiresManualIdentityReview;

  Map<String, Object?> toJson() => {
    'name': name,
    'amount': amount,
    'unit': unit,
    'canonicalId': canonicalId,
    'canonicalName': canonicalName,
    'atcCode': atcCode,
    'classFlags': classFlags,
    if (isCompatibilityUnresolved) 'compatibilityUnresolved': true,
    if (requiresManualIdentityReview) 'requiresManualIdentityReview': true,
  };

  factory MedicationIngredient.fromJson(Map<String, Object?> json) =>
      MedicationIngredient(
        name: json['name']! as String,
        amount: (json['amount'] as num).toDouble(),
        unit: json['unit']! as String,
        canonicalId: json['canonicalId'] as String?,
        canonicalName: json['canonicalName'] as String?,
        atcCode: json['atcCode'] as String?,
        classFlags: _stringList(json['classFlags']),
        isCompatibilityUnresolved: json['compatibilityUnresolved'] == true,
        requiresManualIdentityReview:
            json['requiresManualIdentityReview'] == true,
      );
}

/// One daily time in a person-recorded medication or supplement plan.
///
/// [id] is stable within a plan so callers can keep a particular planned time
/// selected while the list is reordered. Older one-time plans derive the
/// reserved [legacyId] through [Medication.dailyScheduleSlots].
class MedicationScheduleSlot {
  const MedicationScheduleSlot({
    required this.id,
    required this.hour,
    required this.minute,
  });

  static const legacyId = 'legacy-primary';

  final String id;
  final int hour;
  final int minute;

  int get minutesSinceMidnight => hour * 60 + minute;

  /// Whether this documented local plan time has arrived on [localDay].
  ///
  /// Intake writes use this only as a documentation boundary: it prevents a
  /// later planned intake from being marked before its own scheduled time.
  /// It neither recommends a timing nor infers that an intake occurred.
  bool isDueOnLocalDay(DateTime localDay, DateTime now) {
    final scheduledAt = DateTime(
      localDay.year,
      localDay.month,
      localDay.day,
      hour,
      minute,
    );
    return !scheduledAt.isAfter(now);
  }

  String get label =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {'id': id, 'hour': hour, 'minute': minute};

  factory MedicationScheduleSlot.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final hour = json['hour'];
    final minute = json['minute'];
    if (id is! String || hour is! int || minute is! int) {
      throw const FormatException('Invalid medication schedule slot');
    }
    return MedicationScheduleSlot(id: id, hour: hour, minute: minute);
  }
}

/// A locally documented package count used only for a transparent supply
/// estimate. It is deliberately separate from a medication's stated strength
/// or schedule: CarePilot never derives a dose, prescription, or refill
/// instruction from these values.
class MedicationSupplySnapshot {
  const MedicationSupplySnapshot({
    required this.packQuantity,
    required this.countedQuantity,
    required this.unitsPerDocumentedIntake,
    required this.documentedAt,
    this.reorderAtQuantity,
  });

  static const maximumQuantity = 1000000;

  /// Number of countable units in the documented package.
  final int packQuantity;

  /// Number of countable units physically counted when [documentedAt] was
  /// recorded. This is a user-entered snapshot, not an inferred refill.
  final int countedQuantity;

  /// Countable units associated with one documented Taken intake. This is
  /// only an arithmetic input for a local estimate; it is not dose advice.
  final int unitsPerDocumentedIntake;

  /// Canonical UTC instant of the physical count. Local or future timestamps
  /// are rejected at the validation and import boundaries.
  final DateTime documentedAt;

  /// Optional, user-selected local threshold for a neutral on-screen status.
  /// It never schedules a clinical alert or suggests changing treatment. A
  /// separate, explicitly enabled device-local reminder may use this threshold
  /// only to prompt a review of the documented count.
  final int? reorderAtQuantity;

  Map<String, Object?> toJson() => {
    'packQuantity': packQuantity,
    'countedQuantity': countedQuantity,
    'unitsPerDocumentedIntake': unitsPerDocumentedIntake,
    'documentedAt': documentedAt.toUtc().toIso8601String(),
    'reorderAtQuantity': reorderAtQuantity,
  };

  factory MedicationSupplySnapshot.fromJson(Map<String, Object?> json) {
    const keys = {
      'packQuantity',
      'countedQuantity',
      'unitsPerDocumentedIntake',
      'documentedAt',
      'reorderAtQuantity',
    };
    if (json.length != keys.length || !json.keys.every(keys.contains)) {
      throw const FormatException('Invalid medication supply snapshot');
    }
    final packQuantity = json['packQuantity'];
    final countedQuantity = json['countedQuantity'];
    final unitsPerDocumentedIntake = json['unitsPerDocumentedIntake'];
    final reorderAtQuantity = json['reorderAtQuantity'];
    final documentedAtText = json['documentedAt'];
    if (packQuantity is! int ||
        countedQuantity is! int ||
        unitsPerDocumentedIntake is! int ||
        (reorderAtQuantity != null && reorderAtQuantity is! int) ||
        documentedAtText is! String) {
      throw const FormatException('Invalid medication supply snapshot');
    }
    final documentedAt = DateTime.tryParse(documentedAtText);
    // Backups use this canonical representation so a local timestamp or a
    // non-canonical offset cannot quietly change the baseline on another
    // device.
    if (documentedAt == null ||
        !documentedAt.isUtc ||
        documentedAt.toIso8601String() != documentedAtText) {
      throw const FormatException('Invalid medication supply timestamp');
    }
    return MedicationSupplySnapshot(
      packQuantity: packQuantity,
      countedQuantity: countedQuantity,
      unitsPerDocumentedIntake: unitsPerDocumentedIntake,
      documentedAt: documentedAt,
      reorderAtQuantity: reorderAtQuantity as int?,
    );
  }
}

/// A neutral local status for an explicitly documented supply snapshot.
enum MedicationSupplyStatus { tracking, localThresholdReached, depleted }

/// Transparent arithmetic over one [MedicationSupplySnapshot].
///
/// The estimate consumes units only for later local intake records marked
/// Taken. Missed and unknown records do not affect it, and it intentionally
/// does not predict an exact run-out date or recommend a dose change.
class MedicationSupplyEstimate {
  const MedicationSupplyEstimate({
    required this.medicationId,
    required this.snapshot,
    required this.recordedTakenIntakes,
    required this.remainingQuantity,
    required this.status,
    required this.documentedDailyIntakes,
  });

  factory MedicationSupplyEstimate.fromMedication(
    Medication medication, {
    required int recordedTakenIntakes,
  }) {
    final snapshot = medication.supply;
    if (snapshot == null ||
        recordedTakenIntakes < 0 ||
        !snapshot.documentedAt.isUtc ||
        snapshot.documentedAt.year < 2000 ||
        snapshot.documentedAt.year > 2100 ||
        snapshot.documentedAt.isAfter(DateTime.now().toUtc()) ||
        snapshot.documentedAt.isBefore(medication.createdAt.toUtc()) ||
        (medication.archivedAt != null &&
            !snapshot.documentedAt.isBefore(medication.archivedAt!.toUtc())) ||
        snapshot.packQuantity <= 0 ||
        snapshot.packQuantity > MedicationSupplySnapshot.maximumQuantity ||
        snapshot.countedQuantity < 0 ||
        snapshot.countedQuantity > snapshot.packQuantity ||
        snapshot.unitsPerDocumentedIntake <= 0 ||
        snapshot.unitsPerDocumentedIntake > snapshot.packQuantity ||
        (snapshot.reorderAtQuantity != null &&
            (snapshot.reorderAtQuantity! < 0 ||
                snapshot.reorderAtQuantity! > snapshot.packQuantity))) {
      throw ArgumentError.value(
        medication,
        'medication',
        'has no valid documented supply snapshot',
      );
    }
    final documentedDailyIntakes = medication.dailyScheduleSlots.length;
    if (documentedDailyIntakes == 0) {
      throw ArgumentError.value(
        medication,
        'medication',
        'must have at least one documented daily intake',
      );
    }
    final maximumTrackedIntakes =
        (snapshot.countedQuantity + snapshot.unitsPerDocumentedIntake - 1) ~/
        snapshot.unitsPerDocumentedIntake;
    final consumedQuantity = recordedTakenIntakes >= maximumTrackedIntakes
        ? snapshot.countedQuantity
        : recordedTakenIntakes * snapshot.unitsPerDocumentedIntake;
    final remainingQuantity = snapshot.countedQuantity - consumedQuantity;
    final status = remainingQuantity == 0
        ? MedicationSupplyStatus.depleted
        : snapshot.reorderAtQuantity != null &&
              remainingQuantity <= snapshot.reorderAtQuantity!
        ? MedicationSupplyStatus.localThresholdReached
        : MedicationSupplyStatus.tracking;
    return MedicationSupplyEstimate(
      medicationId: medication.id,
      snapshot: snapshot,
      recordedTakenIntakes: recordedTakenIntakes,
      remainingQuantity: remainingQuantity,
      status: status,
      documentedDailyIntakes: documentedDailyIntakes,
    );
  }

  final String medicationId;
  final MedicationSupplySnapshot snapshot;
  final int recordedTakenIntakes;
  final int remainingQuantity;
  final MedicationSupplyStatus status;
  final int documentedDailyIntakes;

  /// Whole later Taken records that the currently estimated count can cover.
  int get remainingDocumentedIntakes =>
      remainingQuantity ~/ snapshot.unitsPerDocumentedIntake;

  /// Whole planned days represented by [remainingDocumentedIntakes]. This is
  /// deliberately a count of complete documented schedule days, not a date or
  /// clinical prediction.
  int get estimatedCompletePlanDays =>
      remainingDocumentedIntakes ~/ documentedDailyIntakes;
}

class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.ingredients,
    required this.scheduleHour,
    required this.scheduleMinute,
    required this.isSupplement,
    required this.createdAt,
    this.dosageForm,
    this.prescriber,
    this.reason,
    this.startDate,
    this.endDate,
    this.archivedAt,
    this.supply,
    this.foodRequirement = MedicationFoodRequirement.unknown,
    this.scheduleSlots,
  });

  final String id;
  final String name;
  final List<MedicationIngredient> ingredients;
  final int scheduleHour;
  final int scheduleMinute;
  final bool isSupplement;
  final DateTime createdAt;
  final String? dosageForm;
  final String? prescriber;
  final String? reason;
  final DateTime? startDate;
  final DateTime? endDate;

  /// The instant at which tracking for this plan was deliberately ended.
  ///
  /// This is separate from [endDate]: a planned course ending today remains
  /// active through today, while an archived plan must stop reminders and
  /// active tracking immediately without deleting its documented history.
  final DateTime? archivedAt;

  /// Optional local package-count baseline. When absent, CarePilot must show
  /// that remaining supply cannot be estimated rather than guessing.
  final MedicationSupplySnapshot? supply;
  final MedicationFoodRequirement foodRequirement;

  /// Explicit daily times stored in metadata. `null` denotes a legacy scalar
  /// plan; use [dailyScheduleSlots] instead of reading this directly.
  final List<MedicationScheduleSlot>? scheduleSlots;

  /// Ordered daily plan times. A legacy scalar schedule remains a single,
  /// stable slot until a multi-time plan is explicitly saved.
  List<MedicationScheduleSlot> get dailyScheduleSlots {
    final slots = scheduleSlots;
    if (slots == null) {
      return List<MedicationScheduleSlot>.unmodifiable([
        MedicationScheduleSlot(
          id: MedicationScheduleSlot.legacyId,
          hour: scheduleHour,
          minute: scheduleMinute,
        ),
      ]);
    }
    final ordered = List<MedicationScheduleSlot>.of(slots)
      ..sort((first, second) {
        final time = first.minutesSinceMidnight.compareTo(
          second.minutesSinceMidnight,
        );
        return time != 0 ? time : first.id.compareTo(second.id);
      });
    return List<MedicationScheduleSlot>.unmodifiable(ordered);
  }

  String get scheduleLabel =>
      dailyScheduleSlots.map((slot) => slot.label).join(', ');

  bool get isArchived => archivedAt != null;

  /// Whether the plan should accept new intake actions on [day].
  ///
  /// An archive stops all remaining actions for its local calendar day. This
  /// intentionally differs from [isHistoricalOccurrenceEligibleAt], which
  /// still recognizes a documented occurrence earlier on that day.
  bool isActiveOn(DateTime day) {
    final date = _calendarDay(day);
    if (!_isWithinConfiguredDateRange(date)) return false;
    final archiveTime = archivedAt?.toLocal();
    final archived = archiveTime == null
        ? null
        : _calendarDay(archiveTime);
    // Archive-today is intentionally inactive for the whole local day: the
    // user chose to stop reminders and open intake actions now.
    return archived == null || date.isBefore(archived);
  }

  /// Whether a scheduled historical occurrence at [scheduledAt] belongs to
  /// this plan's documented course.
  ///
  /// This uses the precise archive instant rather than [isActiveOn]'s
  /// whole-day action boundary. For example, an 08:00 intake remains possible
  /// evidence when the plan is archived at 12:00, while a 20:00 occurrence on
  /// the same day does not enter an adherence denominator.
  bool isHistoricalOccurrenceEligibleAt(DateTime scheduledAt) {
    final localOccurrence = scheduledAt.toLocal();
    if (localOccurrence.isBefore(createdAt.toLocal())) return false;
    if (!_isWithinConfiguredDateRange(localOccurrence)) return false;
    final archiveTime = archivedAt?.toLocal();
    return archiveTime == null || localOccurrence.isBefore(archiveTime);
  }

  /// Whether a retrospective observation can be recorded at [recordedAt].
  ///
  /// Observations may correct a historical record only inside the documented
  /// course: no earlier than its explicit start (or creation when no start was
  /// documented), and strictly before an archive instant or the first local
  /// instant after an inclusive end date. This never reopens intake actions
  /// or reminders.
  bool allowsObservationAt(DateTime recordedAt) {
    final localRecordedAt = recordedAt.toLocal();
    if (localRecordedAt.isAfter(DateTime.now())) return false;
    final start = startDate;
    final firstAllowed = start == null
        ? createdAt.toLocal()
        : DateTime(start.year, start.month, start.day);
    if (localRecordedAt.isBefore(firstAllowed)) return false;
    final archiveTime = archivedAt?.toLocal();
    if (archiveTime != null && !localRecordedAt.isBefore(archiveTime)) {
      return false;
    }
    final end = endDate;
    if (end == null) return true;
    final firstMomentAfterEnd = DateTime(end.year, end.month, end.day + 1);
    return localRecordedAt.isBefore(firstMomentAfterEnd);
  }

  bool _isWithinConfiguredDateRange(DateTime value) {
    final date = _calendarDay(value);
    final start = startDate == null ? null : _calendarDay(startDate!);
    final end = endDate == null ? null : _calendarDay(endDate!);
    return (start == null || !date.isBefore(start)) &&
        (end == null || !date.isAfter(end));
  }

  static DateTime _calendarDay(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Returns the same documented plan with its explicit tracking lifecycle
  /// marker changed. This preserves identifiers, schedule, and history links.
  Medication withArchivedAt(DateTime? value) => Medication(
    id: id,
    name: name,
    ingredients: ingredients,
    scheduleHour: scheduleHour,
    scheduleMinute: scheduleMinute,
    isSupplement: isSupplement,
    createdAt: createdAt,
    dosageForm: dosageForm,
    prescriber: prescriber,
    reason: reason,
    startDate: startDate,
    endDate: endDate,
    archivedAt: value,
    supply: supply,
    foodRequirement: foodRequirement,
    scheduleSlots: scheduleSlots,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'ingredients_json': jsonEncode(
      ingredients.map((ingredient) => ingredient.toJson()).toList(),
    ),
    'schedule_hour': scheduleHour,
    'schedule_minute': scheduleMinute,
    'is_supplement': isSupplement ? 1 : 0,
    'created_at': createdAt.toUtc().toIso8601String(),
    'archived_at': archivedAt?.toUtc().toIso8601String(),
    'metadata_json': jsonEncode({
      'dosageForm': dosageForm,
      'prescriber': prescriber,
      'reason': reason,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'foodRequirement': foodRequirement.name,
      if (supply != null) 'supply': supply!.toJson(),
      if (scheduleSlots != null)
        'scheduleSlots': [for (final slot in dailyScheduleSlots) slot.toJson()],
    }),
  };

  factory Medication.fromMap(Map<String, Object?> map) {
    final metadata = _jsonObject(map['metadata_json'] as String?);
    return Medication(
      id: map['id']! as String,
      name: map['name']! as String,
      ingredients: (jsonDecode(map['ingredients_json']! as String) as List)
          .cast<Map<String, Object?>>()
          .map(MedicationIngredient.fromJson)
          .toList(),
      scheduleHour: map['schedule_hour']! as int,
      scheduleMinute: map['schedule_minute']! as int,
      isSupplement: map['is_supplement'] == 1,
      createdAt: DateTime.parse(map['created_at']! as String),
      dosageForm: metadata['dosageForm'] as String?,
      prescriber: metadata['prescriber'] as String?,
      reason: metadata['reason'] as String?,
      startDate: _optionalDate(metadata['startDate']),
      endDate: _optionalDate(metadata['endDate']),
      archivedAt: _optionalTimestamp(map['archived_at']),
      supply: _medicationSupplySnapshot(metadata['supply']),
      foodRequirement: _foodRequirement(metadata['foodRequirement']),
      scheduleSlots: _medicationScheduleSlots(metadata['scheduleSlots']),
    );
  }
}

/// Raised when a plan with documented intakes would be changed in a way that
/// could reinterpret those records. Presentation maps this typed error to an
/// instruction to archive the plan and create a revised one.
final class MedicationPlanHistoryLocked implements Exception {
  const MedicationPlanHistoryLocked(this.medicationId);

  final String medicationId;

  @override
  String toString() => 'MedicationPlanHistoryLocked($medicationId)';
}

/// Whether a medication save creates a new plan or changes an existing one.
/// Updates must never recreate a plan that was permanently deleted.
enum MedicationSaveIntent { create, update }

/// Raised when an archived plan is submitted for an ordinary save. Archived
/// plans are read-only historical records; create a revised plan instead.
final class MedicationPlanArchived implements Exception {
  const MedicationPlanArchived(this.medicationId);

  final String medicationId;

  @override
  String toString() => 'MedicationPlanArchived($medicationId)';
}

/// Raised when an intake action would document a later planned time before it
/// is due. Keeping this distinct from a plan error lets the interface explain
/// the boundary without turning it into medication-timing advice.
final class MedicationIntakeNotDueYet implements Exception {
  const MedicationIntakeNotDueYet({
    required this.medicationId,
    required this.scheduledAt,
  });

  final String medicationId;
  final DateTime scheduledAt;

  @override
  String toString() =>
      'MedicationIntakeNotDueYet($medicationId, $scheduledAt)';
}

/// Raised when an observation does not belong before the plan's archive or
/// inclusive end boundary.
final class MedicationObservationOutsidePlanWindow implements Exception {
  const MedicationObservationOutsidePlanWindow(this.medicationId);

  final String medicationId;

  @override
  String toString() => 'MedicationObservationOutsidePlanWindow($medicationId)';
}

List<MedicationScheduleSlot>? _medicationScheduleSlots(Object? value) {
  if (value == null) return null;
  if (value is! List) {
    throw const FormatException('Invalid medication schedule slots');
  }
  final slots = <MedicationScheduleSlot>[];
  for (final rawSlot in value) {
    if (rawSlot is! Map) {
      throw const FormatException('Invalid medication schedule slot');
    }
    final slot = <String, Object?>{};
    for (final entry in rawSlot.entries) {
      if (entry.key is! String) {
        throw const FormatException('Invalid medication schedule slot');
      }
      slot[entry.key as String] = entry.value;
    }
    slots.add(MedicationScheduleSlot.fromJson(slot));
  }
  return List<MedicationScheduleSlot>.unmodifiable(slots);
}

MedicationSupplySnapshot? _medicationSupplySnapshot(Object? value) {
  if (value == null) return null;
  if (value is! Map) {
    throw const FormatException('Invalid medication supply snapshot');
  }
  final snapshot = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw const FormatException('Invalid medication supply snapshot');
    }
    snapshot[entry.key as String] = entry.value;
  }
  return MedicationSupplySnapshot.fromJson(snapshot);
}

MedicationFoodRequirement _foodRequirement(Object? value) => value is String
    ? MedicationFoodRequirement.values
              .where((candidate) => candidate.name == value)
              .firstOrNull ??
          MedicationFoodRequirement.unknown
    : MedicationFoodRequirement.unknown;

class MedicationObservation {
  const MedicationObservation({
    required this.id,
    required this.medicationId,
    required this.recordedAt,
    required this.text,
    required this.severity,
  });

  final String id;
  final String medicationId;
  final DateTime recordedAt;
  final String text;
  final int severity;
}

class LabResult {
  const LabResult({
    required this.id,
    required this.testName,
    required this.value,
    required this.unit,
    required this.collectedAt,
    required this.source,
    this.referenceMinimum,
    this.referenceMaximum,
  });

  final String id;
  final String testName;
  final double value;
  final String unit;
  final DateTime collectedAt;
  final String source;
  final double? referenceMinimum;
  final double? referenceMaximum;

  bool? get outsideProvidedRange {
    if (referenceMinimum == null && referenceMaximum == null) return null;
    return (referenceMinimum != null && value < referenceMinimum!) ||
        (referenceMaximum != null && value > referenceMaximum!);
  }
}

class IntakeEvent {
  const IntakeEvent({
    required this.id,
    required this.medicationId,
    required this.scheduledAt,
    required this.recordedAt,
    required this.status,
  });

  final String id;
  final String medicationId;
  final DateTime scheduledAt;
  final DateTime recordedAt;
  final IntakeStatus status;
}

class SafetyRule {
  const SafetyRule({
    required this.id,
    required this.ingredientA,
    required this.ingredientB,
    required this.severity,
    required this.problem,
    required this.action,
    required this.evidenceQuality,
    required this.source,
    required this.reviewedAt,
    this.minimumSpacingHours,
    this.minimumMatchCount,
  });

  final String id;
  final String ingredientA;
  final String ingredientB;
  final SafetySeverity severity;
  final String problem;
  final String action;
  final String evidenceQuality;
  final String source;
  final DateTime reviewedAt;
  final double? minimumSpacingHours;
  final int? minimumMatchCount;
}

class SafetyAssessment {
  const SafetyAssessment({
    required this.severity,
    required this.title,
    required this.problem,
    required this.action,
    required this.evidenceQuality,
    required this.source,
    required this.reviewedAt,
    required this.ruleId,
  });

  final SafetySeverity severity;
  final String title;
  final String problem;
  final String action;
  final String evidenceQuality;
  final String source;
  final DateTime? reviewedAt;
  final String? ruleId;
}

class HealthSample {
  const HealthSample({
    required this.id,
    required this.type,
    required this.value,
    required this.unit,
    required this.start,
    required this.end,
    required this.source,
    required this.importedAt,
    required this.confidence,
    this.externalId,
    this.canonicalId,
  });

  final String id;
  final HealthMetricType type;
  final double value;
  final String unit;
  final DateTime start;
  final DateTime end;
  final String source;
  final DateTime importedAt;
  final DataConfidence confidence;
  final String? externalId;
  final String? canonicalId;
}

enum BodyMeasurementType { waist, hip, chest, upperArm, thigh }

extension BodyMeasurementTypeInfo on BodyMeasurementType {
  String get label => switch (this) {
    BodyMeasurementType.waist => 'Taille',
    BodyMeasurementType.hip => 'Hüfte',
    BodyMeasurementType.chest => 'Brustkorb',
    BodyMeasurementType.upperArm => 'Oberarm',
    BodyMeasurementType.thigh => 'Oberschenkel',
  };
}

class BodyMeasurement {
  BodyMeasurement({
    required this.id,
    required this.type,
    required this.centimeters,
    required this.recordedAt,
  }) {
    if (id.trim().isEmpty || id.length > 160) {
      throw ArgumentError.value(id, 'id', 'must be a non-empty identifier');
    }
    if (!centimeters.isFinite || centimeters < 20 || centimeters > 300) {
      throw ArgumentError.value(
        centimeters,
        'centimeters',
        'must be between 20 and 300',
      );
    }
  }

  final String id;
  final BodyMeasurementType type;
  final double centimeters;
  final DateTime recordedAt;
}

class Recommendation {
  const Recommendation({
    required this.id,
    required this.kind,
    required this.title,
    required this.explanation,
    required this.action,
    required this.priority,
    required this.generatedAt,
    required this.sources,
    required this.limitations,
  });

  final String id;
  final RecommendationKind kind;
  final String title;
  final String explanation;
  final String action;
  final int priority;
  final DateTime generatedAt;
  final List<String> sources;
  final List<String> limitations;
}

class WeeklyReport {
  const WeeklyReport({
    required this.start,
    required this.end,
    required this.averageEnergy,
    required this.averageProtein,
    required this.averageFiber,
    required this.adherencePercent,
    required this.adherenceAssessable,
    required this.mealDays,
    required this.priorities,
    required this.limitations,
    this.averageMicronutrients = const {},
    this.micronutrientDataDays = 0,
    this.foodBackedMealDays = 0,
    this.quickNutritionEntryCount = 0,
    this.incompleteQuickNutritionEntryCount = 0,
    this.hasCompleteEnergyKcalData = true,
    this.hasCompleteProteinData = true,
    this.hasCompleteCarbsData = true,
    this.hasCompleteFatData = true,
  });

  final DateTime start;
  final DateTime end;
  final double averageEnergy;
  final double averageProtein;
  final double averageFiber;
  final double adherencePercent;
  final bool adherenceAssessable;
  final int mealDays;
  final List<String> priorities;
  final List<String> limitations;
  final Map<NutrientType, double> averageMicronutrients;
  final int micronutrientDataDays;

  /// Days with at least one itemized, food-backed meal. This intentionally
  /// differs from [mealDays], which also counts a day that has only a known
  /// nutrition total. The conservative default prevents manually assembled
  /// reports from implying complete food coverage when it was not supplied.
  final int foodBackedMealDays;

  /// Non-itemized nutrition totals in this reporting period. They cannot
  /// establish fibre, micronutrients, ingredients, or food categories.
  final int quickNutritionEntryCount;

  /// Quick totals that omit at least one visible calorie or macronutrient.
  final int incompleteQuickNutritionEntryCount;

  final bool hasCompleteEnergyKcalData;
  final bool hasCompleteProteinData;
  final bool hasCompleteCarbsData;
  final bool hasCompleteFatData;

  bool get hasIncompleteEnergyData => !hasCompleteEnergyKcalData;
  bool get hasIncompleteProteinData => !hasCompleteProteinData;
  bool get hasIncompleteCarbsData => !hasCompleteCarbsData;
  bool get hasIncompleteFatData => !hasCompleteFatData;

  /// Any quick total leaves food-level nutrients, including fibre, unknown.
  bool get hasIncompleteNutrientData => quickNutritionEntryCount > 0;

  bool get hasCompleteFiberData => !hasIncompleteNutrientData;
}

Map<NutrientType, double> _micronutrientsFromJson(String? value) {
  final decoded = _jsonObject(value);
  final result = <NutrientType, double>{};
  for (final entry in decoded.entries) {
    final type = NutrientType.values
        .where((value) => value.name == entry.key)
        .firstOrNull;
    final amount = (entry.value as num?)?.toDouble();
    if (type != null && amount != null && amount.isFinite && amount >= 0) {
      result[type] = amount;
    }
  }
  return result;
}

Map<String, Object?> _jsonObject(String? value) {
  if (value == null || value.isEmpty) return const {};
  try {
    final decoded = jsonDecode(value);
    return decoded is Map ? Map<String, Object?>.from(decoded) : const {};
  } on FormatException {
    return const {};
  }
}

/// Food metadata can influence medication and allergy review. Do not turn a
/// corrupt whole object into an apparently category-free food record.
Map<String, Object?> _strictFoodMetadataObject(String? value) {
  if (value == null) return const {};
  try {
    final decoded = jsonDecode(value);
    if (decoded is Map) return Map<String, Object?>.from(decoded);
  } on FormatException {
    // Converted below so callers can reject a corrupt row/snapshot uniformly.
  }
  throw const FormatException('Invalid food metadata');
}

double? _optionalEnergyTarget(Object? value) {
  final target = (value as num?)?.toDouble();
  return target == null || !target.isFinite || target < 1200 || target > 6000
      ? null
      : target;
}

List<String> _stringList(Object? value) => value is List
    ? value
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty && item.length <= 120)
          .take(100)
          .toList(growable: false)
    : const [];

/// Returns null instead of partially accepting malformed safety metadata.
/// Callers use this to keep an asserted complete allergen state fail-closed.
List<String>? _strictFoodTagList(Object? value) {
  if (value is! List || value.length > 100) return null;
  final tags = <String>{};
  for (final item in value) {
    final tag = _canonicalFoodTag(item);
    if (tag == null || tag != item) return null;
    tags.add(tag);
  }
  return tags.toList(growable: false);
}

/// Retains safe declared terms even when their surrounding source array is
/// incomplete or malformed. Those terms can still identify a conflict, but
/// [_strictFoodTagList] separately prevents the array from supporting a
/// no-listed-allergens result.
List<String> _declaredFoodTagList(Object? value) {
  if (value is! List) return const [];
  final tags = <String>{};
  for (final item in value.take(100)) {
    final tag = _canonicalFoodTag(item);
    if (tag != null) tags.add(tag);
  }
  return tags.toList(growable: false);
}

String? _canonicalFoodTag(Object? value) {
  if (value is! String) return null;
  try {
    return CatalogText.requireDisplayText(
      value,
      field: 'foodTag',
      maximum: 120,
    );
  } on ArgumentError {
    return null;
  }
}

String? _boundedString(Object? value, {required int maximum}) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty || trimmed.length > maximum ? null : trimmed;
}

double? _boundedNumber(
  Object? value, {
  required double minimum,
  required double maximum,
}) {
  final number = (value as num?)?.toDouble();
  return number == null ||
          !number.isFinite ||
          number < minimum ||
          number > maximum
      ? null
      : number;
}

int _allergenDataVersion(Object? value) =>
    value is int && value >= 0 && value <= FoodAllergenMetadata.currentVersion
    ? value
    : 0;

String? _reviewedProductGtin(Object? value) =>
    value is String && value == value.trim() && CatalogText.isValidGtin(value)
    ? value
    : null;

String? _nutriScoreGrade(Object? value) {
  final grade = _boundedString(value, maximum: 1)?.toLowerCase();
  return grade != null && RegExp(r'^[a-e]$').hasMatch(grade) ? grade : null;
}

String? _optionalDisplayNameEn(Object? value) {
  if (value is! String) return null;
  try {
    return CatalogText.requireDisplayText(
      value,
      field: 'displayNameEn',
      maximum: 200,
    );
  } on ArgumentError {
    return null;
  }
}

DateTime? _optionalDate(Object? value) =>
    value is String && value.isNotEmpty ? DateTime.tryParse(value) : null;

DateTime? _optionalTimestamp(Object? value) {
  if (value == null) return null;
  if (value is! String || value.isEmpty) {
    throw const FormatException('Invalid medication archive timestamp');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw const FormatException('Invalid medication archive timestamp');
  }
  return parsed;
}

extension _FirstOrNullModel<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
