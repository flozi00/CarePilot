import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';

class DailyHealthTrendPoint {
  const DailyHealthTrendPoint(this.day, this.value);

  final DateTime day;
  final double? value;
}

List<DailyHealthTrendPoint> buildDailyHealthTrend(
  Iterable<HealthSample> samples,
  HealthMetricType type, {
  DateTime? endDay,
}) {
  final localEnd = endDay?.toLocal() ?? DateTime.now();
  final lastDay = DateTime(localEnd.year, localEnd.month, localEnd.day);
  final firstDay = lastDay.subtract(const Duration(days: 13));
  final grouped = <DateTime, List<HealthSample>>{};
  for (final sample in samples.where((sample) => sample.type == type)) {
    final local = sample.end.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    if (day.isBefore(firstDay) || day.isAfter(lastDay)) continue;
    grouped.putIfAbsent(day, () => []).add(sample);
  }

  return List.generate(14, (index) {
    final day = firstDay.add(Duration(days: index));
    final daySamples = grouped[day];
    if (daySamples == null || daySamples.isEmpty) {
      return DailyHealthTrendPoint(day, null);
    }
    final value = switch (type) {
      HealthMetricType.steps ||
      HealthMetricType.workout ||
      HealthMetricType.activeEnergy ||
      HealthMetricType.sleep => daySamples.fold<double>(
        0,
        (total, sample) => total + sample.value,
      ),
      HealthMetricType.height ||
      HealthMetricType.weight ||
      HealthMetricType.bodyFat =>
        (daySamples..sort((a, b) => a.end.compareTo(b.end))).last.value,
      _ =>
        daySamples.fold<double>(0, (total, sample) => total + sample.value) /
            daySamples.length,
    };
    return DailyHealthTrendPoint(day, value);
  });
}

class HealthTrendChart extends StatelessWidget {
  const HealthTrendChart({
    required this.samples,
    required this.type,
    required this.metricLabel,
    super.key,
  });

  final List<HealthSample> samples;
  final HealthMetricType type;
  final String metricLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final points = buildDailyHealthTrend(samples, type);
    final values = points.map((point) => point.value).nonNulls.toList();
    if (values.isEmpty) return const SizedBox.shrink();

    final formatter = NumberFormat.decimalPattern(l10n.localeName)
      ..maximumFractionDigits = 1;
    final minimum = values.reduce((a, b) => a < b ? a : b);
    final maximum = values.reduce((a, b) => a > b ? a : b);
    final average =
        values.fold<double>(0, (sum, value) => sum + value) / values.length;
    final unit = samples.first.unit == 'breaths/min'
        ? l10n.healthUnitBreathsPerMinute
        : samples.first.unit;
    final averageText = formatter.format(average);
    final minimumText = formatter.format(minimum);
    final maximumText = formatter.format(maximum);
    final dates = DateFormat.MMMd(l10n.localeName);

    return Semantics(
      container: true,
      label: l10n.healthTrendAccessibility(
        metricLabel,
        averageText,
        unit,
        minimumText,
        maximumText,
      ),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.healthTrend14Days,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                width: double.infinity,
                child: CustomPaint(
                  painter: _HealthTrendPainter(
                    points.map((point) => point.value).toList(),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(dates.format(points.first.day)),
                  const Spacer(),
                  Text(l10n.healthTrendAverage(averageText, unit)),
                  const Spacer(),
                  Text(dates.format(points.last.day)),
                ],
              ),
              const SizedBox(height: 2),
              Text(l10n.healthTrendRange(minimumText, maximumText, unit)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthTrendPainter extends CustomPainter {
  const _HealthTrendPainter(this.values, {required this.color});

  final List<double?> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final available = values.nonNulls.toList();
    if (available.isEmpty || size.isEmpty) return;
    final minimum = available.reduce((a, b) => a < b ? a : b);
    final maximum = available.reduce((a, b) => a > b ? a : b);
    final span = maximum - minimum;
    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (final fraction in const [0.0, 0.5, 1.0]) {
      final y = size.height * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final dotPaint = Paint()..color = color;
    final path = Path();
    var segmentOpen = false;
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value == null) {
        segmentOpen = false;
        continue;
      }
      final x = values.length == 1
          ? size.width / 2
          : size.width * index / (values.length - 1);
      final normalized = span == 0 ? 0.5 : (value - minimum) / span;
      final y = 5 + (size.height - 10) * (1 - normalized);
      final point = Offset(x, y);
      if (segmentOpen) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
        segmentOpen = true;
      }
      canvas.drawCircle(point, 2.8, dotPaint);
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _HealthTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
