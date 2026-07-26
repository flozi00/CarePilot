import 'package:carepilot/core/domain/cycle_tracking.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/security/csv_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quotes fields and neutralizes spreadsheet formulas', () {
    final food = Food(
      id: 'food',
      name: '=HYPERLINK("https://unexpected.example")',
      energyKcal: 100,
      proteinG: 1,
      carbsG: 2,
      fatG: 3,
      fiberG: 4,
      confidence: DataConfidence.manufacturer,
      source: '"label"',
    );
    final export = const CsvExportService().build(
      meals: [
        Meal(
          id: 'meal',
          eatenAt: DateTime.utc(2026, 1, 1),
          items: [MealItem(food: food, grams: 100)],
        ),
      ],
      weights: const [],
      labs: const [],
      bodyMeasurements: [
        BodyMeasurement(
          id: 'measurement',
          type: BodyMeasurementType.waist,
          centimeters: 81.5,
          recordedAt: DateTime.utc(2026, 1, 2),
        ),
      ],
      cycleEntries: [
        CycleEntry(
          id: 'cycle',
          date: DateTime(2026, 1, 2),
          flow: MenstrualFlow.light,
          symptoms: const {CycleSymptom.cramps, CycleSymptom.fatigue},
          symptomIntensity: 4,
          notes: '=private note',
        ),
      ],
    );

    final csv = export.files['carepilot_meals.csv']!;
    expect(csv, contains('"\'=HYPERLINK(""https://unexpected.example"")"'));
    expect(csv, contains('"""label"""'));
    expect(csv.endsWith('\r\n'), isTrue);
    expect(
      export.files['carepilot_body_measurements.csv'],
      '"recorded_at","measurement_type","centimeters"\r\n'
      '"2026-01-02T00:00:00.000Z","waist","81.5"\r\n',
    );
    expect(
      export.files['carepilot_cycle.csv'],
      '"local_date","flow","symptoms","symptom_intensity","notes"\r\n'
      '"2026-01-02","light","cramps|fatigue","4","\'=private note"\r\n',
    );
  });

  test('exports quick nutrition totals separately without a fake food row', () {
    final export = const CsvExportService().build(
      meals: [
        Meal(
          id: 'quick',
          eatenAt: DateTime.utc(2026, 1, 3, 12),
          slot: MealSlot.lunch,
          label: '=Imported total',
          items: const [],
          quickNutrition: QuickNutritionEntry(energyKcal: 640, carbsG: 79.5),
        ),
      ],
      weights: const [],
      labs: const [],
    );

    expect(
      export.files['carepilot_quick_nutrition.csv'],
      '"eaten_at","meal_slot","meal_label","energy_kcal","protein_g","carbs_g","fat_g"\r\n'
      '"2026-01-03T12:00:00.000Z","lunch","\'=Imported total","640.0","","79.5",""\r\n',
    );
    expect(
      export.files['carepilot_meals.csv'],
      isNot(contains('Imported total')),
    );
  });
}
