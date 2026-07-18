import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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

  test('drops malformed food metadata rather than trusting imported values', () {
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
          '{"allergenTags":["en:gluten", 4],"servingQuantity":-1,"servingSize":"${'x' * 81}","nutriScoreGrade":"unsafe"}',
      'confidence': 'manufacturer',
      'source': 'test',
    });

    expect(food.allergenTags, const ['en:gluten']);
    expect(food.servingQuantity, isNull);
    expect(food.servingSize, isNull);
    expect(food.nutriScoreGrade, isNull);
  });
}
