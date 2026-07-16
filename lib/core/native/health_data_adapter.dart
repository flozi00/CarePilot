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
    return (await _api.readRecords(
      metrics.map(_toBridge).toList(),
      start.millisecondsSinceEpoch,
      end.millisecondsSinceEpoch,
    )).map((record) {
      return HealthSample(
        id: _uuid.v7(),
        type: _fromBridge(record.metric),
        value: record.value,
        unit: record.unit,
        start: DateTime.fromMillisecondsSinceEpoch(record.startMillis),
        end: DateTime.fromMillisecondsSinceEpoch(record.endMillis),
        source: record.source,
        importedAt: importedAt,
        confidence: DataConfidence.verified,
        externalId: record.externalId,
      );
    }).toList();
  }
}

HealthBridgeMetric _toBridge(HealthMetricType value) =>
    HealthBridgeMetric.values.byName(value.name);

HealthMetricType _fromBridge(HealthBridgeMetric value) =>
    HealthMetricType.values.byName(value.name);

List<HealthSample> assignCanonicalHealthIds(
  List<HealthSample> existing,
  List<HealthSample> incoming,
) {
  const deduplicator = HealthDeduplicator();
  final canonical = deduplicator.deduplicate([...existing, ...incoming]);
  return incoming.map((sample) {
    final match = canonical.firstWhere(
      (candidate) => deduplicator.areDuplicates(candidate, sample),
      orElse: () => sample,
    );
    return HealthSample(
      id: sample.id,
      type: sample.type,
      value: sample.value,
      unit: sample.unit,
      start: sample.start,
      end: sample.end,
      source: sample.source,
      importedAt: sample.importedAt,
      confidence: sample.confidence,
      externalId: sample.externalId,
      canonicalId: match.id,
    );
  }).toList();
}
