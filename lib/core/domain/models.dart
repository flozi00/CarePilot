import 'dart:convert';

enum DataConfidence { manufacturer, verified, community, estimated, generic }

enum IntakeStatus { taken, missed, unknown }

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
}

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
    'allergies_json': jsonEncode(allergies),
    'safety_flags_json': jsonEncode(safetyFlags),
  };

  factory UserProfile.fromMap(Map<String, Object?> map) => UserProfile(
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
    allergies: List<String>.from(
      jsonDecode(map['allergies_json']! as String) as List,
    ),
    safetyFlags: List<String>.from(
      jsonDecode(map['safety_flags_json']! as String) as List,
    ),
  );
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
  });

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
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'barcode': barcode,
    'energy_kcal': energyKcal,
    'protein_g': proteinG,
    'carbs_g': carbsG,
    'fat_g': fatG,
    'fiber_g': fiberG,
    'confidence': confidence.name,
    'source': source,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };

  factory Food.fromMap(Map<String, Object?> map) => Food(
    id: map['id']! as String,
    name: map['name']! as String,
    barcode: map['barcode'] as String?,
    energyKcal: (map['energy_kcal'] as num).toDouble(),
    proteinG: (map['protein_g'] as num).toDouble(),
    carbsG: (map['carbs_g'] as num).toDouble(),
    fatG: (map['fat_g'] as num).toDouble(),
    fiberG: (map['fiber_g'] as num).toDouble(),
    confidence: DataConfidence.values.byName(map['confidence']! as String),
    source: map['source']! as String,
  );
}

class MealItem {
  const MealItem({required this.food, required this.grams});

  final Food food;
  final double grams;
}

class Meal {
  const Meal({
    required this.id,
    required this.eatenAt,
    required this.items,
    this.label,
  });

  final String id;
  final DateTime eatenAt;
  final List<MealItem> items;
  final String? label;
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
  });

  final double energyKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final int mealCount;
  final int estimatedItems;
}

class MedicationIngredient {
  const MedicationIngredient({
    required this.name,
    required this.amount,
    required this.unit,
  });

  final String name;
  final double amount;
  final String unit;

  Map<String, Object?> toJson() => {
    'name': name,
    'amount': amount,
    'unit': unit,
  };

  factory MedicationIngredient.fromJson(Map<String, Object?> json) =>
      MedicationIngredient(
        name: json['name']! as String,
        amount: (json['amount'] as num).toDouble(),
        unit: json['unit']! as String,
      );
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
  });

  final String id;
  final String name;
  final List<MedicationIngredient> ingredients;
  final int scheduleHour;
  final int scheduleMinute;
  final bool isSupplement;
  final DateTime createdAt;

  String get scheduleLabel =>
      '${scheduleHour.toString().padLeft(2, '0')}:${scheduleMinute.toString().padLeft(2, '0')}';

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
  };

  factory Medication.fromMap(Map<String, Object?> map) => Medication(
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
  );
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
    required this.mealDays,
    required this.priorities,
    required this.limitations,
  });

  final DateTime start;
  final DateTime end;
  final double averageEnergy;
  final double averageProtein;
  final double averageFiber;
  final double adherencePercent;
  final int mealDays;
  final List<String> priorities;
  final List<String> limitations;
}
