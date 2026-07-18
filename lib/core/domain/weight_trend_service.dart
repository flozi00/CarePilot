import 'models.dart';

/// A compact, descriptive view of manually recorded body weight.
///
/// This service deliberately does not infer health outcomes or recommend a
/// target. It only compares a small, valid subset of locally confirmed data.
class WeightTrendService {
  const WeightTrendService();

  static const _movingAverageWindow = 7;
  static const _directionWindow = 6;
  static const _minimumDirectionRecords = 4;
  static const _directionThresholdKg = 0.5;

  WeightTrendSummary summarize(Iterable<HealthSample> samples) {
    final candidates =
        samples.where(_isValidManualWeight).toList(growable: false)
          ..sort(_newestFirst);

    final seenIds = <String>{};
    final seenCanonicalIds = <String>{};
    final records = <HealthSample>[];
    for (final sample in candidates) {
      final id = sample.id.trim();
      final canonicalId = _canonicalIdentifier(sample);
      if (seenIds.contains(id) || seenCanonicalIds.contains(canonicalId)) {
        continue;
      }
      seenIds.add(id);
      seenCanonicalIds.add(canonicalId);
      records.add(sample);
    }

    final recent = records.take(_movingAverageWindow).toList(growable: false);
    final movingAverageKg = recent.isEmpty
        ? null
        : recent.fold<double>(0, (sum, sample) => sum + sample.value) /
              recent.length;
    final direction = _directionFor(records);

    return WeightTrendSummary(
      records: List.unmodifiable(records),
      movingAverageKg: movingAverageKg,
      averagingRecordCount: recent.length,
      direction: direction,
    );
  }

  bool _isValidManualWeight(HealthSample sample) =>
      sample.id.trim().isNotEmpty &&
      sample.type == HealthMetricType.weight &&
      sample.source.trim().toLowerCase() == 'manual' &&
      sample.unit.trim().toLowerCase() == 'kg' &&
      sample.value.isFinite &&
      sample.value >= 20 &&
      sample.value <= 500 &&
      !sample.end.isBefore(sample.start);

  String _canonicalIdentifier(HealthSample sample) {
    final canonicalId = sample.canonicalId?.trim();
    return canonicalId == null || canonicalId.isEmpty
        ? sample.id.trim()
        : canonicalId;
  }

  int _newestFirst(HealthSample first, HealthSample second) {
    final startOrder = second.start.compareTo(first.start);
    if (startOrder != 0) return startOrder;
    final importOrder = second.importedAt.compareTo(first.importedAt);
    if (importOrder != 0) return importOrder;
    final valueOrder = second.value.compareTo(first.value);
    if (valueOrder != 0) return valueOrder;
    return first.id.compareTo(second.id);
  }

  WeightTrendDirection _directionFor(List<HealthSample> records) {
    if (records.length < _minimumDirectionRecords) {
      return WeightTrendDirection.insufficientData;
    }
    final samples = records.take(_directionWindow).toList(growable: false);
    final comparableLength = samples.length.isEven
        ? samples.length
        : samples.length - 1;
    final comparable = samples.take(comparableLength);
    final segmentLength = comparableLength ~/ 2;
    final newer = _average(comparable.take(segmentLength));
    final older = _average(comparable.skip(segmentLength));
    final difference = newer - older;
    if (difference >= _directionThresholdKg) {
      return WeightTrendDirection.higher;
    }
    if (difference <= -_directionThresholdKg) {
      return WeightTrendDirection.lower;
    }
    return WeightTrendDirection.stable;
  }

  double _average(Iterable<HealthSample> samples) {
    var total = 0.0;
    var count = 0;
    for (final sample in samples) {
      total += sample.value;
      count += 1;
    }
    return total / count;
  }
}

enum WeightTrendDirection { insufficientData, lower, stable, higher }

extension WeightTrendDirectionText on WeightTrendDirection {
  String get description => switch (this) {
    WeightTrendDirection.insufficientData =>
      'Für eine ruhige Verlaufseinordnung fehlen noch manuelle Werte.',
    WeightTrendDirection.lower =>
      'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt niedriger.',
    WeightTrendDirection.stable =>
      'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt ähnlich.',
    WeightTrendDirection.higher =>
      'Die jüngeren manuellen Werte liegen im kleinen Ausschnitt höher.',
  };
}

class WeightTrendSummary {
  const WeightTrendSummary({
    required this.records,
    required this.movingAverageKg,
    required this.averagingRecordCount,
    required this.direction,
  });

  final List<HealthSample> records;
  final double? movingAverageKg;
  final int averagingRecordCount;
  final WeightTrendDirection direction;

  HealthSample? get latest => records.isEmpty ? null : records.first;
}
