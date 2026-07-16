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
}
