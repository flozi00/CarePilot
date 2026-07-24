import 'dart:convert';

import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'quick nutrition totals preserve unknown fields and reject invalid data',
    () {
      final entry = QuickNutritionEntry(
        energyKcal: 540,
        proteinG: null,
        carbsG: 50,
        fatG: 18,
      );

      expect(entry.energyKcal, 540);
      expect(entry.proteinG, isNull);
      expect(entry.knownMacronutrientCount, 3);
      expect(entry.hasUnknownMacronutrients, isTrue);

      for (final invalid in [
        () => QuickNutritionEntry(),
        () => QuickNutritionEntry(energyKcal: 0),
        () => QuickNutritionEntry(proteinG: -1),
        () => QuickNutritionEntry(carbsG: double.nan),
        () => QuickNutritionEntry(fatG: double.infinity),
        () => QuickNutritionEntry(
          energyKcal: QuickNutritionEntry.maximumEnergyKcal + 1,
        ),
      ]) {
        expect(invalid, throwsArgumentError);
      }
    },
  );

  test(
    'quick nutrition rejects only gross protein/fat energy contradictions',
    () {
      // The 25 kcal floor admits ordinary label rounding. A 75 kcal total with
      // 25 g protein is exactly at that conservative lower boundary.
      expect(
        () => QuickNutritionEntry(energyKcal: 75, proteinG: 25),
        returnsNormally,
      );
      expect(
        () => QuickNutritionEntry(energyKcal: 74, proteinG: 25),
        throwsArgumentError,
      );

      // The tolerance scales for aggregated/rounded entries, but obvious unit
      // or digit mistakes remain invalid.
      expect(
        () => QuickNutritionEntry(energyKcal: 320, proteinG: 100),
        returnsNormally,
      );
      expect(
        () => QuickNutritionEntry(energyKcal: 319, proteinG: 100),
        throwsArgumentError,
      );
      expect(
        () => QuickNutritionEntry(energyKcal: 1, proteinG: 5000),
        throwsArgumentError,
      );
      expect(
        () => QuickNutritionEntry(energyKcal: 1, fatG: 5000),
        throwsArgumentError,
      );

      // Carbohydrate can include fibre/polyols, null values remain unknown, and
      // energy may legitimately exceed the entered macros (for example alcohol).
      expect(
        () => QuickNutritionEntry(energyKcal: 1, carbsG: 5000),
        returnsNormally,
      );
      expect(() => QuickNutritionEntry(proteinG: 5000), returnsNormally);
      expect(
        () => QuickNutritionEntry(energyKcal: 700, proteinG: 10, fatG: 2),
        returnsNormally,
      );
    },
  );

  test('a meal cannot mix itemized food with quick nutrition totals', () {
    const food = Food(
      id: 'food',
      name: 'Food',
      energyKcal: 100,
      proteinG: 1,
      carbsG: 10,
      fatG: 2,
      fiberG: 1,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );
    final quick = QuickNutritionEntry(energyKcal: 300);

    expect(
      () => Meal(
        id: 'meal',
        eatenAt: DateTime.utc(2026, 7, 19),
        items: const [MealItem(food: food, grams: 100)],
        quickNutrition: quick,
      ),
      throwsArgumentError,
    );
  });

  test(
    'nutrition summary exposes quick-total coverage without inventing zero',
    () {
      const summary = NutritionSummary(
        energyKcal: 540,
        proteinG: 0,
        carbsG: 50,
        fatG: 18,
        quickNutritionEntryCount: 1,
        incompleteQuickNutritionEntryCount: 1,
        hasCompleteEnergyKcalData: true,
        hasCompleteProteinData: false,
        hasCompleteCarbsData: true,
        hasCompleteFatData: true,
      );

      expect(summary.hasIncompleteEnergyData, isFalse);
      expect(summary.hasIncompleteProteinData, isTrue);
      expect(summary.hasIncompleteMacronutrientData, isTrue);
      expect(summary.hasIncompleteNutrientData, isTrue);
    },
  );

  test('body measurements require a stable id and plausible finite value', () {
    expect(
      () => BodyMeasurement(
        id: '',
        type: BodyMeasurementType.waist,
        centimeters: 80,
        recordedAt: DateTime.utc(2026, 7, 18),
      ),
      throwsArgumentError,
    );
    expect(
      () => BodyMeasurement(
        id: 'measurement',
        type: BodyMeasurementType.waist,
        centimeters: double.nan,
        recordedAt: DateTime.utc(2026, 7, 18),
      ),
      throwsArgumentError,
    );
    expect(
      () => BodyMeasurement(
        id: 'measurement',
        type: BodyMeasurementType.waist,
        centimeters: 301,
        recordedAt: DateTime.utc(2026, 7, 18),
      ),
      throwsArgumentError,
    );
  });

  test('manual strength volume uses confirmed sets only', () {
    final workout = ManualWorkout(
      id: 'workout',
      type: WorkoutType.strength,
      startedAt: DateTime.utc(2026, 7, 16),
      durationMinutes: 45,
      perceivedExertion: 7,
      sets: const [
        ExerciseSet(exercise: 'Kniebeuge', repetitions: 8, weightKg: 60),
        ExerciseSet(exercise: 'Kniebeuge', repetitions: 8, weightKg: 60),
      ],
    );

    expect(workout.strengthVolume, 960);
  });

  test('medication date range is inclusive', () {
    final medication = Medication(
      id: 'med',
      name: 'Test',
      ingredients: const [
        MedicationIngredient(name: 'Wirkstoff', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026, 7, 1),
      startDate: DateTime(2026, 7, 10),
      endDate: DateTime(2026, 7, 16),
    );

    expect(medication.isActiveOn(DateTime(2026, 7, 10, 23)), isTrue);
    expect(medication.isActiveOn(DateTime(2026, 7, 16, 23)), isTrue);
    expect(medication.isActiveOn(DateTime(2026, 7, 17)), isFalse);
  });

  test(
    'archive stops current actions today but preserves earlier occurrences',
    () {
      final archivedAt = DateTime(2025, 7, 19, 12);
      final medication = Medication(
        id: 'med',
        name: 'Test',
        ingredients: const [
          MedicationIngredient(name: 'Wirkstoff', amount: 1, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2025, 7, 1),
        archivedAt: archivedAt,
      );

      expect(medication.isActiveOn(DateTime(2025, 7, 18)), isTrue);
      expect(medication.isActiveOn(DateTime(2025, 7, 19)), isFalse);
      expect(
        medication.isHistoricalOccurrenceEligibleAt(DateTime(2025, 7, 19, 8)),
        isTrue,
      );
      expect(
        medication.isHistoricalOccurrenceEligibleAt(DateTime(2025, 7, 19, 12)),
        isFalse,
      );
      expect(medication.allowsObservationAt(DateTime(2025, 7, 19, 11)), isTrue);
      expect(
        medication.allowsObservationAt(DateTime(2025, 7, 19, 12)),
        isFalse,
      );

      final restored = Medication.fromMap(medication.toMap());
      expect(restored.archivedAt!.toUtc(), archivedAt.toUtc());
      expect(restored.isActiveOn(DateTime(2025, 7, 19)), isFalse);
    },
  );

  test(
    'historical occurrence eligibility starts at the precise creation time',
    () {
      final medication = Medication(
        id: 'med',
        name: 'Test',
        ingredients: const [
          MedicationIngredient(name: 'Wirkstoff', amount: 1, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime(2026, 7, 19, 12),
      );

      expect(
        medication.isHistoricalOccurrenceEligibleAt(DateTime(2026, 7, 19, 8)),
        isFalse,
      );
      expect(
        medication.isHistoricalOccurrenceEligibleAt(DateTime(2026, 7, 19, 12)),
        isTrue,
      );
    },
  );

  test(
    'ended plans accept observations only through their inclusive end day',
    () {
      final medication = Medication(
        id: 'med',
        name: 'Test',
        ingredients: const [
          MedicationIngredient(name: 'Wirkstoff', amount: 1, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: false,
        createdAt: DateTime.utc(2025, 7, 1),
        startDate: DateTime(2025, 7, 10),
        endDate: DateTime(2025, 7, 18),
      );

      expect(
        medication.allowsObservationAt(DateTime(2025, 7, 9, 23, 59)),
        isFalse,
      );
      expect(
        medication.allowsObservationAt(DateTime(2025, 7, 18, 23, 59)),
        isTrue,
      );
      expect(medication.allowsObservationAt(DateTime(2025, 7, 19)), isFalse);
      expect(
        medication.allowsObservationAt(
          DateTime.now().add(const Duration(minutes: 1)),
        ),
        isFalse,
      );
    },
  );

  test('legacy medication derives one stable daily schedule slot', () {
    final medication = Medication(
      id: 'med',
      name: 'Test',
      ingredients: const [
        MedicationIngredient(name: 'Wirkstoff', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 5,
      isSupplement: false,
      createdAt: DateTime.utc(2026, 7, 1),
    );

    final slots = medication.dailyScheduleSlots;
    expect(medication.scheduleSlots, isNull);
    expect(slots, hasLength(1));
    expect(slots.single.id, MedicationScheduleSlot.legacyId);
    expect(slots.single.minutesSinceMidnight, 485);
    expect(slots.single.label, '08:05');
    expect(medication.scheduleLabel, '08:05');
    expect(() => slots.add(slots.single), throwsUnsupportedError);
  });

  test('medication round-trips ordered multi-time schedule slots', () {
    final medication = Medication(
      id: 'med',
      name: 'Test',
      ingredients: const [
        MedicationIngredient(name: 'Wirkstoff', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 20,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2026, 7, 1),
      scheduleSlots: const [
        MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
        MedicationScheduleSlot(id: 'morning', hour: 8, minute: 15),
      ],
    );

    final restored = Medication.fromMap(medication.toMap());
    expect(restored.scheduleHour, 20);
    expect(restored.scheduleMinute, 0);
    expect(restored.dailyScheduleSlots.map((slot) => (slot.id, slot.label)), [
      ('morning', '08:15'),
      ('evening', '20:00'),
    ]);
    expect(restored.scheduleLabel, '08:15, 20:00');
  });

  test('medication preserves only a recognized food requirement note', () {
    final medication = Medication.fromMap({
      'id': 'med',
      'name': 'Test',
      'ingredients_json': '[{"name":"Wirkstoff","amount":1,"unit":"mg"}]',
      'schedule_hour': 8,
      'schedule_minute': 0,
      'is_supplement': 0,
      'created_at': '2026-07-01T00:00:00.000Z',
      'metadata_json': '{"foodRequirement":"withFood"}',
    });
    final malformed = Medication.fromMap({
      'id': 'other',
      'name': 'Test',
      'ingredients_json': '[{"name":"Wirkstoff","amount":1,"unit":"mg"}]',
      'schedule_hour': 8,
      'schedule_minute': 0,
      'is_supplement': 0,
      'created_at': '2026-07-01T00:00:00.000Z',
      'metadata_json': '{"foodRequirement":"take_more"}',
    });

    expect(medication.foodRequirement, MedicationFoodRequirement.withFood);
    expect(malformed.foodRequirement, MedicationFoodRequirement.unknown);
  });

  test(
    'macro targets use an explicit calorie target and reject unsafe splits',
    () {
      final split = MacroSplit(
        proteinPercent: 30,
        carbsPercent: 40,
        fatPercent: 30,
      );
      final targets = split.targetsFor(2000);

      expect(targets.proteinG, 150);
      expect(targets.carbsG, 200);
      expect(targets.fatG, closeTo(66.67, 0.01));
      expect(
        () => MacroSplit(proteinPercent: 90, carbsPercent: 5, fatPercent: 5),
        throwsArgumentError,
      );
    },
  );

  test(
    'profile uses selected day variants without affecting calorie-free mode',
    () {
      final profile = UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden',
        diet: 'Mischkost',
        activityLevel: 'moderat',
        caloriesVisible: true,
        completed: true,
        calorieTarget: 2000,
        trainingCalorieTarget: 2300,
        restCalorieTarget: 1800,
        macroSplit: MacroSplit(
          proteinPercent: 30,
          carbsPercent: 40,
          fatPercent: 30,
        ),
      );

      expect(profile.calorieTargetFor(NutritionDayType.training), 2300);
      expect(profile.calorieTargetFor(NutritionDayType.rest), 1800);
      expect(
        profile.macroTargetsFor(NutritionDayType.training)!.proteinG,
        172.5,
      );
      expect(
        UserProfile(
          id: 'free',
          goal: 'Wohlbefinden',
          diet: 'Mischkost',
          activityLevel: 'moderat',
          caloriesVisible: false,
          completed: true,
          macroSplit: MacroSplit(
            proteinPercent: 30,
            carbsPercent: 40,
            fatPercent: 30,
          ),
        ).macroTargetsFor(NutritionDayType.regular),
        isNull,
      );
    },
  );

  test('profile round-trips bounded target metadata', () {
    final profile = UserProfile(
      id: 'profile',
      goal: 'Wohlbefinden',
      diet: 'Mischkost',
      activityLevel: 'moderat',
      caloriesVisible: true,
      completed: true,
      trainingCalorieTarget: 2300,
      restCalorieTarget: 1800,
      macroSplit: MacroSplit(
        proteinPercent: 30,
        carbsPercent: 40,
        fatPercent: 30,
      ),
    );

    final restored = UserProfile.fromMap(profile.toMap());

    expect(restored.trainingCalorieTarget, 2300);
    expect(restored.restCalorieTarget, 1800);
    expect(restored.macroSplit!.carbsPercent, 40);
  });

  test('lab result compares only against its provided interval', () {
    final result = LabResult(
      id: 'lab',
      testName: 'Test',
      value: 12,
      unit: 'u',
      collectedAt: DateTime(2026, 7, 16),
      source: 'Labor',
      referenceMinimum: 1,
      referenceMaximum: 10,
    );

    expect(result.outsideProvidedRange, isTrue);
    expect(
      LabResult(
        id: 'unknown',
        testName: 'Test',
        value: 12,
        unit: 'u',
        collectedAt: DateTime(2026, 7, 16),
        source: 'Labor',
      ).outsideProvidedRange,
      isNull,
    );
  });

  test(
    'retains safe declared tags while failing closed malformed food metadata',
    () {
      final food = Food.fromMap({
        'id': 'food',
        'name': 'Test',
        'energy_kcal': 1,
        'protein_g': 1,
        'carbs_g': 1,
        'fat_g': 1,
        'fiber_g': 1,
        'micronutrients_json': '{}',
        'metadata_json':
            '{"allergenTags":["en:gluten", 4],"traceTags":["en:soy", false],"allergenDataAvailable":true,"allergenDataVersion":3,"servingQuantity":-1,"servingSize":"${'x' * 81}","nutriScoreGrade":"unsafe","displayNameEn":"\u202eunsafe"}',
        'confidence': 'manufacturer',
        'source': 'test',
      });

      expect(food.allergenTags, const ['en:gluten']);
      expect(food.traceTags, const ['en:soy']);
      expect(food.allergenDataAvailable, isFalse);
      expect(food.servingQuantity, isNull);
      expect(food.servingSize, isNull);
      expect(food.nutriScoreGrade, isNull);
      expect(food.englishDisplayName, isNull);
    },
  );

  test('food round-trips bounded legacy serving fields independently', () {
    final base = <String, Object?>{
      'name': 'Legacy serving metadata',
      'energy_kcal': 1,
      'protein_g': 1,
      'carbs_g': 1,
      'fat_g': 1,
      'fiber_g': 1,
      'micronutrients_json': '{}',
      'confidence': 'manufacturer',
      'source': 'legacy backup',
    };
    final labelOnly = Food.fromMap({
      ...base,
      'id': 'legacy-serving-label',
      'metadata_json': jsonEncode({'servingSize': '1 scoop'}),
    });
    final quantityOnly = Food.fromMap({
      ...base,
      'id': 'legacy-serving-quantity',
      'metadata_json': jsonEncode({'servingQuantity': 8000}),
    });
    final largePair = Food.fromMap({
      ...base,
      'id': 'legacy-serving-large-pair',
      'metadata_json': jsonEncode({
        'servingSize': '8000 g',
        'servingQuantity': 8000,
      }),
    });

    final restoredLabelOnly = Food.fromMap(labelOnly.toMap());
    final restoredQuantityOnly = Food.fromMap(quantityOnly.toMap());
    final restoredLargePair = Food.fromMap(largePair.toMap());

    expect(restoredLabelOnly.servingSize, '1 scoop');
    expect(restoredLabelOnly.servingQuantity, isNull);
    expect(restoredQuantityOnly.servingSize, isNull);
    expect(restoredQuantityOnly.servingQuantity, 8000);
    expect(restoredLargePair.servingSize, '8000 g');
    expect(restoredLargePair.servingQuantity, 8000);
    expect(restoredLargePair.servingPreset, isNull);
  });

  test('food preserves optional English display metadata', () {
    const food = Food(
      id: 'bread',
      name: 'Vollkornbrot',
      englishDisplayName: 'Whole-grain bread',
      energyKcal: 250,
      proteinG: 9,
      carbsG: 40,
      fatG: 4,
      fiberG: 7,
      confidence: DataConfidence.generic,
      source: 'fixture',
    );

    final restored = Food.fromMap(food.toMap());

    expect(restored.englishDisplayName, 'Whole-grain bread');
    expect(restored.displayNameForLanguageCode('en'), 'Whole-grain bread');
    expect(restored.displayNameForLanguageCode('de'), 'Vollkornbrot');
    expect(food.scaled(50).englishDisplayName, 'Whole-grain bread');
  });

  test(
    'food fails closed when claimed complete allergen metadata is malformed',
    () {
      final food = Food.fromMap({
        'id': 'malformed-allergen-food',
        'name': 'Test',
        'energy_kcal': 1,
        'protein_g': 1,
        'carbs_g': 1,
        'fat_g': 1,
        'fiber_g': 1,
        'micronutrients_json': '{}',
        'metadata_json':
            '{"allergenTags":["en:gluten",4],"traceTags":[],"allergenDataAvailable":true,"allergenDataVersion":2}',
        'confidence': 'manufacturer',
        'source': 'test',
      });

      expect(food.allergenTags, const ['en:gluten']);
      expect(food.traceTags, isEmpty);
      expect(food.allergenDataAvailable, isFalse);
    },
  );

  test('treats reviewed source metadata as portable but non-authoritative', () {
    final base = <String, Object?>{
      'id': 'reviewed-food',
      'name': 'Test',
      'energy_kcal': 1,
      'protein_g': 1,
      'carbs_g': 1,
      'fat_g': 1,
      'fiber_g': 1,
      'micronutrients_json': '{}',
      'confidence': 'manufacturer',
      'source': FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
      'barcode': '4001234567891',
    };
    final missingProof = Food.fromMap({
      ...base,
      'metadata_json':
          '{"allergenTags":[],"traceTags":[],"allergenDataAvailable":true,"allergenDataVersion":4,"allergenDataSourceArraysComplete":true}',
    });
    final unknownTerm = Food.fromMap({
      ...base,
      'metadata_json':
          '{"allergenTags":["en:unmapped-allergen"],"traceTags":[],"allergenDataAvailable":true,"allergenDataVersion":4,"allergenDataExplicitlyReviewed":true,"allergenDataSourceArraysComplete":true,"reviewedProductGtin":"4001234567891"}',
    });
    final legacyV3 = Food.fromMap({
      ...base,
      'metadata_json':
          '{"allergenTags":[],"traceTags":[],"allergenDataAvailable":true,"allergenDataVersion":3,"allergenDataExplicitlyReviewed":true,"allergenDataSourceArraysComplete":true,"reviewedProductGtin":"4001234567891"}',
    });
    final mismatchedGtin = Food.fromMap({
      ...base,
      'metadata_json':
          '{"allergenTags":[],"traceTags":[],"allergenDataAvailable":true,"allergenDataVersion":4,"allergenDataExplicitlyReviewed":true,"allergenDataSourceArraysComplete":true,"reviewedProductGtin":"4001234567884"}',
    });
    final reviewedEmptyLabel = Food.fromMap({
      ...base,
      'metadata_json':
          '{"allergenTags":[],"traceTags":[],"allergenDataAvailable":true,"allergenDataVersion":4,"allergenDataExplicitlyReviewed":true,"allergenDataSourceArraysComplete":true,"reviewedProductGtin":"4001234567891"}',
    });

    expect(missingProof.allergenDataAvailable, isFalse);
    expect(unknownTerm.allergenDataAvailable, isFalse);
    expect(legacyV3.allergenDataAvailable, isFalse);
    expect(mismatchedGtin.allergenDataAvailable, isFalse);
    expect(reviewedEmptyLabel.allergenDataAvailable, isFalse);
  });

  test('never serializes an allergen all-clear without local authority', () {
    const incompleteReview = Food(
      id: 'incomplete-review',
      name: 'Test',
      energyKcal: 1,
      proteinG: 1,
      carbsG: 1,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.manufacturer,
      source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
      barcode: '4001234567891',
      allergenDataAvailable: true,
      allergenDataVersion: FoodAllergenMetadata.currentVersion,
      allergenDataExplicitlyReviewed: true,
    );
    const reviewedComplete = Food(
      id: 'reviewed-complete',
      name: 'Test',
      energyKcal: 1,
      proteinG: 1,
      carbsG: 1,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.manufacturer,
      source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
      barcode: '4001234567891',
      allergenDataAvailable: true,
      allergenDataVersion: FoodAllergenMetadata.currentVersion,
      allergenDataExplicitlyReviewed: true,
      allergenDataSourceArraysComplete: true,
      reviewedProductGtin: '4001234567891',
    );

    final incompleteMetadata =
        jsonDecode(incompleteReview.toMap()['metadata_json']! as String)
            as Map<String, Object?>;

    expect(incompleteMetadata['allergenDataAvailable'], isFalse);
    expect(
      Food.fromMap(incompleteReview.toMap()).allergenDataAvailable,
      isFalse,
    );
    final completeMetadata =
        jsonDecode(reviewedComplete.toMap()['metadata_json']! as String)
            as Map<String, Object?>;
    expect(completeMetadata['allergenDataAvailable'], isFalse);
    expect(
      Food.fromMap(reviewedComplete.toMap()).allergenDataAvailable,
      isFalse,
    );
  });

  test('rejects the former reviewed Open Food Facts source marker', () {
    expect(
      FoodAllergenMetadata.hasValidExplicitReviewMarker(
        source: 'Open Food Facts text search (user-reviewed)',
        version: FoodAllergenMetadata.currentVersion,
        explicitlyReviewed: true,
      ),
      isFalse,
    );
  });

  test('rejects corrupt food metadata that could hide safety categories', () {
    final base = <String, Object?>{
      'id': 'corrupt-food',
      'name': 'Test',
      'energy_kcal': 1,
      'protein_g': 1,
      'carbs_g': 1,
      'fat_g': 1,
      'fiber_g': 1,
      'micronutrients_json': '{}',
      'confidence': 'manufacturer',
      'source': 'test',
    };

    expect(
      () => Food.fromMap({
        ...base,
        'metadata_json': '{"safetyCategories":["grapefruit",7]}',
      }),
      throwsFormatException,
    );
    expect(
      () => Food.fromMap({...base, 'metadata_json': '{not-json'}),
      throwsFormatException,
    );
    expect(
      () => Food.fromMap({...base, 'metadata_json': ''}),
      throwsFormatException,
    );
  });
}
