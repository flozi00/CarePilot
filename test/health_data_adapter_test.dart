import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/native/health_data_adapter.dart';
import 'package:carepilot/core/native/health_data_api.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final importedAt = DateTime.utc(2026, 7, 16, 10);

  HealthBridgeRecord record({
    double value = 72,
    String unit = 'bpm',
    int startMillis = 1000,
    int endMillis = 2000,
    String source = 'com.example.watch',
    String externalId = 'sample-1',
  }) => HealthBridgeRecord(
    metric: HealthBridgeMetric.heartRate,
    value: value,
    unit: unit,
    startMillis: startMillis,
    endMillis: endMillis,
    source: source,
    externalId: externalId,
  );

  test('maps a valid native record without changing provenance', () {
    final sample = healthSampleFromBridgeRecord(
      record(),
      id: 'local-1',
      importedAt: importedAt,
    );

    expect(sample, isNotNull);
    expect(sample!.type, HealthMetricType.heartRate);
    expect(sample.value, 72);
    expect(sample.source, 'com.example.watch');
    expect(sample.externalId, 'sample-1');
    expect(sample.confidence, DataConfidence.verified);
  });

  test('drops records with an unexpected unit or implausible value', () {
    expect(
      healthSampleFromBridgeRecord(
        record(unit: 'kg'),
        id: 'local-1',
        importedAt: importedAt,
      ),
      isNull,
    );
    expect(
      healthSampleFromBridgeRecord(
        record(value: double.nan),
        id: 'local-2',
        importedAt: importedAt,
      ),
      isNull,
    );
    expect(
      healthSampleFromBridgeRecord(
        record(value: 501),
        id: 'local-3',
        importedAt: importedAt,
      ),
      isNull,
    );
  });

  test('drops invalid time ranges and oversized untrusted metadata', () {
    expect(
      healthSampleFromBridgeRecord(
        record(startMillis: 2000, endMillis: 1000),
        id: 'local-1',
        importedAt: importedAt,
      ),
      isNull,
    );
    expect(
      healthSampleFromBridgeRecord(
        record(source: 'x' * 256),
        id: 'local-2',
        importedAt: importedAt,
      ),
      isNull,
    );
    expect(
      healthSampleFromBridgeRecord(
        record(externalId: 'x' * 513),
        id: 'local-3',
        importedAt: importedAt,
      ),
      isNull,
    );
  });

  test('accepts WHOOP vitals with their canonical units', () {
    final respiratoryRate = healthSampleFromBridgeRecord(
      HealthBridgeRecord(
        metric: HealthBridgeMetric.respiratoryRate,
        value: 14.5,
        unit: 'breaths/min',
        startMillis: 1000,
        endMillis: 1000,
        source: 'com.whoop.android',
        externalId: 'respiratory-rate',
      ),
      id: 'local-respiratory-rate',
      importedAt: importedAt,
    );
    final oxygenSaturation = healthSampleFromBridgeRecord(
      HealthBridgeRecord(
        metric: HealthBridgeMetric.oxygenSaturation,
        value: 97,
        unit: '%',
        startMillis: 1000,
        endMillis: 1000,
        source: 'com.whoop.android',
        externalId: 'oxygen-saturation',
      ),
      id: 'local-oxygen-saturation',
      importedAt: importedAt,
    );

    expect(respiratoryRate?.type, HealthMetricType.respiratoryRate);
    expect(oxygenSaturation?.type, HealthMetricType.oxygenSaturation);
    expect(
      healthSampleFromBridgeRecord(
        HealthBridgeRecord(
          metric: HealthBridgeMetric.oxygenSaturation,
          value: 101,
          unit: '%',
          startMillis: 1000,
          endMillis: 1000,
          source: 'com.whoop.android',
          externalId: 'invalid-oxygen-saturation',
        ),
        id: 'invalid-oxygen-saturation',
        importedAt: importedAt,
      ),
      isNull,
    );
  });
}
