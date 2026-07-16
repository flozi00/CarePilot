import 'models.dart';

class HealthDeduplicator {
  const HealthDeduplicator();

  List<HealthSample> deduplicate(
    List<HealthSample> samples, {
    Map<HealthMetricType, String> preferredSources = const {},
  }) {
    final sorted = [...samples]
      ..sort((a, b) {
        final preferred = preferredSources[a.type];
        final aPreferred = a.source == preferred ? 1 : 0;
        final bPreferred = b.source == preferred ? 1 : 0;
        final sourceOrder = bPreferred.compareTo(aPreferred);
        return sourceOrder != 0 ? sourceOrder : a.start.compareTo(b.start);
      });
    final canonical = <HealthSample>[];
    for (final sample in sorted) {
      final duplicate = canonical.any(
        (existing) => areDuplicates(existing, sample),
      );
      if (!duplicate) canonical.add(sample);
    }
    return canonical;
  }

  bool areDuplicates(HealthSample a, HealthSample b) {
    if (a.type != b.type || a.unit != b.unit) return false;
    if (a.externalId != null &&
        b.externalId != null &&
        a.source == b.source &&
        a.externalId == b.externalId) {
      return true;
    }
    final overlapStart = a.start.isAfter(b.start) ? a.start : b.start;
    final overlapEnd = a.end.isBefore(b.end) ? a.end : b.end;
    if (!overlapEnd.isAfter(overlapStart) && overlapEnd != overlapStart) {
      return false;
    }
    final aDuration = a.end.difference(a.start).inSeconds.abs();
    final bDuration = b.end.difference(b.start).inSeconds.abs();
    final durationTolerance =
        (aDuration > bDuration ? aDuration : bDuration) * 0.1;
    final durationDifference = (aDuration - bDuration).abs();
    final largestValue = a.value.abs() > b.value.abs()
        ? a.value.abs()
        : b.value.abs();
    final valueTolerance = (largestValue * 0.05).clamp(0.1, double.infinity);
    return durationDifference <= durationTolerance + 60 &&
        (a.value - b.value).abs() <= valueTolerance;
  }
}
