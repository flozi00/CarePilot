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
  });
}
