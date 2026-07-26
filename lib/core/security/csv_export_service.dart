import '../domain/cycle_tracking.dart';
import '../domain/models.dart';
import '../catalog/food_catalog_source.dart';

class CsvExportBundle {
  const CsvExportBundle(this.files);

  final Map<String, String> files;
}

/// Produces RFC 4180-compatible, spreadsheet-safe local exports.
///
/// Values that spreadsheets can interpret as formulas are prefixed with an
/// apostrophe so sharing a CSV never turns a product name or note into code.
class CsvExportService {
  const CsvExportService();

  CsvExportBundle build({
    required List<Meal> meals,
    required List<HealthSample> weights,
    required List<LabResult> labs,
    List<BodyMeasurement> bodyMeasurements = const [],
    List<CycleEntry> cycleEntries = const [],
  }) => CsvExportBundle({
    'capi_meals.csv': _meals(meals),
    'capi_quick_nutrition.csv': _quickNutrition(meals),
    'capi_weight.csv': _weights(weights),
    'capi_labs.csv': _labs(labs),
    'capi_body_measurements.csv': _bodyMeasurements(bodyMeasurements),
    'capi_cycle.csv': _cycleEntries(cycleEntries),
  });

  String _meals(List<Meal> meals) {
    final rows = <List<Object?>>[
      [
        'eaten_at',
        'meal_slot',
        'meal_label',
        'food_name',
        'grams',
        'energy_kcal',
        'protein_g',
        'carbs_g',
        'fat_g',
        'fiber_g',
        'source',
      ],
      for (final meal in meals)
        for (final item in meal.items)
          [
            meal.eatenAt.toUtc().toIso8601String(),
            meal.slot?.name,
            meal.label,
            item.food.name,
            item.grams,
            item.food.scaled(item.grams).energyKcal,
            item.food.scaled(item.grams).proteinG,
            item.food.scaled(item.grams).carbsG,
            item.food.scaled(item.grams).fatG,
            item.food.scaled(item.grams).fiberG,
            FoodCatalogSources.publicLabel(item.food.source),
          ],
    ];
    return _encode(rows);
  }

  /// Exports aggregate totals separately so an identity-free quick entry is
  /// never represented as a food row. Empty cells retain unknown values.
  String _quickNutrition(List<Meal> meals) {
    final rows = <List<Object?>>[
      [
        'eaten_at',
        'meal_slot',
        'meal_label',
        'energy_kcal',
        'protein_g',
        'carbs_g',
        'fat_g',
      ],
    ];
    for (final meal in meals) {
      final entry = meal.quickNutrition;
      if (entry == null) continue;
      rows.add([
        meal.eatenAt.toUtc().toIso8601String(),
        meal.slot?.name,
        meal.label,
        entry.energyKcal,
        entry.proteinG,
        entry.carbsG,
        entry.fatG,
      ]);
    }
    return _encode(rows);
  }

  String _weights(List<HealthSample> weights) => _encode([
    ['recorded_at', 'weight_kg', 'source', 'confidence'],
    for (final weight in weights)
      [
        weight.start.toUtc().toIso8601String(),
        weight.value,
        weight.source,
        weight.confidence.name,
      ],
  ]);

  String _labs(List<LabResult> labs) => _encode([
    [
      'collected_at',
      'test_name',
      'value',
      'unit',
      'reference_minimum',
      'reference_maximum',
      'source',
    ],
    for (final lab in labs)
      [
        lab.collectedAt.toUtc().toIso8601String(),
        lab.testName,
        lab.value,
        lab.unit,
        lab.referenceMinimum,
        lab.referenceMaximum,
        lab.source,
      ],
  ]);

  String _bodyMeasurements(List<BodyMeasurement> measurements) => _encode([
    ['recorded_at', 'measurement_type', 'centimeters'],
    for (final measurement in measurements)
      [
        measurement.recordedAt.toUtc().toIso8601String(),
        measurement.type.name,
        measurement.centimeters,
      ],
  ]);

  String _cycleEntries(List<CycleEntry> entries) => _encode([
    ['local_date', 'flow', 'symptoms', 'symptom_intensity', 'notes'],
    for (final entry in entries)
      [
        cycleDateKey(entry.date),
        entry.flow.name,
        (entry.symptoms.map((symptom) => symptom.name).toList()..sort()).join(
          '|',
        ),
        entry.symptomIntensity,
        entry.notes,
      ],
  ]);

  String _encode(List<List<Object?>> rows) =>
      '${rows.map((row) => row.map(_field).join(',')).join('\r\n')}\r\n';

  String _field(Object? value) {
    var text = switch (value) {
      null => '',
      double number => number.isFinite ? number.toString() : '',
      _ => value.toString(),
    };
    if (text.startsWith(RegExp(r'[=+\-@]'))) text = "'$text";
    return '"${text.replaceAll('"', '""')}"';
  }
}
