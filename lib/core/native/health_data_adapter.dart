import 'package:uuid/uuid.dart';

import '../domain/health_deduplicator.dart';
import '../domain/models.dart';
import 'health_data_api.g.dart';

enum HealthAvailability { available, unavailable, needsInstall }

abstract interface class HealthDataAdapter {
  Future<HealthAvailability> availability();

  Future<List<HealthMetricType>> requestReadAuthorization(
    List<HealthMetricType> metrics,
  );

  Future<List<HealthSample>> read(
    List<HealthMetricType> metrics,
    DateTime start,
    DateTime end,
  );
}

class NativeHealthDataAdapter implements HealthDataAdapter {
  NativeHealthDataAdapter({HealthDataHostApi? api, Uuid? uuid})
    : _api = api ?? HealthDataHostApi(),
      _uuid = uuid ?? const Uuid();

  final HealthDataHostApi _api;
  final Uuid _uuid;

  @override
  Future<HealthAvailability> availability() async => switch (await _api
      .availability()) {
    HealthBridgeAvailability.available => HealthAvailability.available,
    HealthBridgeAvailability.unavailable => HealthAvailability.unavailable,
    HealthBridgeAvailability.needsInstall => HealthAvailability.needsInstall,
  };

  @override
  Future<List<HealthMetricType>> requestReadAuthorization(
    List<HealthMetricType> metrics,
  ) async => (await _api.requestReadAuthorization(
    metrics.map(_toBridge).toList(),
  )).map(_fromBridge).toList();

  @override
  Future<List<HealthSample>> read(
    List<HealthMetricType> metrics,
    DateTime start,
    DateTime end,
  ) async {
    final importedAt = DateTime.now();
    final records = await _api.readRecords(
      metrics.map(_toBridge).toList(),
      start.millisecondsSinceEpoch,
      end.millisecondsSinceEpoch,
    );
    return records
        .map(
          (record) => healthSampleFromBridgeRecord(
            record,
            id: _uuid.v7(),
            importedAt: importedAt,
          ),
        )
        .nonNulls
        .toList(growable: false);
  }
}

HealthSample? healthSampleFromBridgeRecord(
  HealthBridgeRecord record, {
  required String id,
  required DateTime importedAt,
}) {
  const maximumDateMilliseconds = 8640000000000000;
  if (record.startMillis.abs() > maximumDateMilliseconds ||
      record.endMillis.abs() > maximumDateMilliseconds) {
    return null;
  }
  final type = _fromBridge(record.metric);
  final start = DateTime.fromMillisecondsSinceEpoch(record.startMillis);
  final end = DateTime.fromMillisecondsSinceEpoch(record.endMillis);
  final externalId = record.externalId;
  if (!record.value.isFinite ||
      record.value < 0 ||
      record.value > _maximumValue(type) ||
      record.unit != _expectedUnit(type) ||
      end.isBefore(start) ||
      record.source.trim().isEmpty ||
      record.source.length > 255 ||
      externalId.length > 512) {
    return null;
  }
  return HealthSample(
    id: id,
    type: type,
    value: record.value,
    unit: record.unit,
    start: start,
    end: end,
    source: record.source,
    importedAt: importedAt,
    confidence: DataConfidence.verified,
    externalId: externalId,
  );
}

HealthBridgeMetric _toBridge(HealthMetricType value) =>
    HealthBridgeMetric.values.byName(value.name);

HealthMetricType _fromBridge(HealthBridgeMetric value) =>
    HealthMetricType.values.byName(value.name);

String _expectedUnit(HealthMetricType type) => switch (type) {
  HealthMetricType.steps => 'count',
  HealthMetricType.workout => 'min',
  HealthMetricType.activeEnergy => 'kcal',
  HealthMetricType.sleep => 'h',
  HealthMetricType.heartRate || HealthMetricType.restingHeartRate => 'bpm',
  HealthMetricType.hrv => 'ms',
  HealthMetricType.height => 'cm',
  HealthMetricType.weight => 'kg',
  HealthMetricType.bodyFat || HealthMetricType.oxygenSaturation => '%',
  HealthMetricType.respiratoryRate => 'breaths/min',
};

double _maximumValue(HealthMetricType type) => switch (type) {
  HealthMetricType.steps => 10000000,
  HealthMetricType.workout => 10080,
  HealthMetricType.activeEnergy => 100000,
  HealthMetricType.sleep => 48,
  HealthMetricType.heartRate || HealthMetricType.restingHeartRate => 500,
  HealthMetricType.hrv => 10000,
  HealthMetricType.height => 300,
  HealthMetricType.weight => 1000,
  HealthMetricType.bodyFat || HealthMetricType.oxygenSaturation => 100,
  HealthMetricType.respiratoryRate => 1000,
};

List<HealthSample> assignCanonicalHealthIds(
  List<HealthSample> existing,
  List<HealthSample> incoming, {
  Map<HealthMetricType, String> preferredSources = const {},
}) {
  const deduplicator = HealthDeduplicator();
  final merged = [...existing];
  for (final sample in incoming) {
    final existingIndex = sample.externalId == null
        ? -1
        : merged.indexWhere(
            (candidate) =>
                candidate.source == sample.source &&
                candidate.externalId == sample.externalId,
          );
    if (existingIndex < 0) {
      merged.add(sample);
    } else {
      merged[existingIndex] = _copyHealthSample(
        sample,
        id: merged[existingIndex].id,
      );
    }
  }
  final canonical = deduplicator.deduplicate(
    merged,
    preferredSources: preferredSources,
  );
  return merged
      .map((sample) {
        final match = canonical.firstWhere(
          (candidate) => deduplicator.areDuplicates(candidate, sample),
          orElse: () => sample,
        );
        return _copyHealthSample(sample, canonicalId: match.id);
      })
      .toList(growable: false);
}

HealthSample _copyHealthSample(
  HealthSample sample, {
  String? id,
  String? canonicalId,
}) => HealthSample(
  id: id ?? sample.id,
  type: sample.type,
  value: sample.value,
  unit: sample.unit,
  start: sample.start,
  end: sample.end,
  source: sample.source,
  importedAt: sample.importedAt,
  confidence: sample.confidence,
  externalId: sample.externalId,
  canonicalId: canonicalId ?? sample.canonicalId,
);
