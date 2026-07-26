import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/weight_trend_service.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../cycle/presentation/cycle_tracking_screen.dart';
import 'lab_results_screen.dart';

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      final report = snapshot.weeklyReport;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            l10n.trendsDateRange(
              _formatMonthDay(l10n, report.start),
              _formatMonthDay(l10n, report.end),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _WeightCard(
            weights: snapshot.weightHistory,
            onAdd: () => _addWeight(context, ref),
          ),
          const SizedBox(height: 12),
          _BodyMeasurementCard(
            measurements: snapshot.bodyMeasurements,
            onAdd: () => _addBodyMeasurement(context, ref),
            onReview: () => _reviewBodyMeasurements(
              context,
              ref,
              snapshot.bodyMeasurements,
            ),
          ),
          const SizedBox(height: 12),
          _DataDestinationButtons(
            labCount: snapshot.labResults.length,
            cycleCount: snapshot.cycleEntries.length,
            cycleTrackingEnabled: snapshot.cycleTrackingEnabled,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: l10n.trendProtein,
                  value: report.hasCompleteProteinData
                      ? l10n.trendGramsPerDay(
                          _formatNumber(l10n, report.averageProtein.round()),
                        )
                      : l10n.notAssessable,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  label: l10n.trendFiber,
                  value: report.hasCompleteFiberData
                      ? l10n.trendGramsPerDay(
                          _formatNumber(l10n, report.averageFiber.round()),
                        )
                      : l10n.notAssessable,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: l10n.trendCapturedDays,
                  value: l10n.trendDaysOfSeven(report.mealDays),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  label: l10n.trendAdherence,
                  value: report.adherenceAssessable
                      ? l10n.trendPercent(
                          _formatNumber(l10n, report.adherencePercent.round()),
                        )
                      : l10n.notAssessable,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            l10n.trendPriorities,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ...report.priorities.indexed.map((entry) {
            final destination = _priorityDestination(entry.$2);
            return Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${entry.$1 + 1}')),
                title: Text(_reportPriority(l10n, entry.$2)),
                trailing: destination == null
                    ? null
                    : const Icon(Icons.arrow_forward),
                onTap: destination == null
                    ? null
                    : () => context.go('/home/$destination'),
              ),
            );
          }),
          if (report.quickNutritionEntryCount > 0 ||
              report.limitations.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.trendInsufficientData,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (report.quickNutritionEntryCount > 0)
                      Text(
                        '• ${l10n.trendLimitationQuickNutritionTotals(report.quickNutritionEntryCount)}',
                      ),
                    ...report.limitations.map(
                      (value) => Text('• ${_reportLimitation(l10n, value)}'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(l10n.trendsDisclaimer),
        ],
      );
    },
  );

  Future<void> _addWeight(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.recordWeight),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: l10n.weightInKilograms),
          onSubmitted: (text) => Navigator.pop(
            context,
            double.tryParse(text.replaceAll(',', '.')),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(controller.text.replaceAll(',', '.')),
            ),
            child: Text(l10n.saveLocally),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !context.mounted) return;
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveManualWeight(value);
    } on ArgumentError {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.weightInvalid)));
      }
    }
  }

  Future<void> _addBodyMeasurement(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<_BodyMeasurementDraft>(
      context: context,
      builder: (_) => const _BodyMeasurementDialog(),
    );
    if (result == null || !context.mounted) return;
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveBodyMeasurement(result.type, result.centimeters);
    } on ArgumentError {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.bodyMeasurementInvalid),
          ),
        );
      }
    }
  }

  Future<void> _reviewBodyMeasurements(
    BuildContext context,
    WidgetRef ref,
    List<BodyMeasurement> measurements,
  ) async {
    if (measurements.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _BodyMeasurementHistoryDialog(
        measurements: measurements,
        onDelete: (measurement) async {
          await ref
              .read(carePilotControllerProvider.notifier)
              .deleteBodyMeasurement(measurement);
        },
      ),
    );
  }
}

class _DataDestinationButtons extends StatelessWidget {
  const _DataDestinationButtons({
    required this.labCount,
    required this.cycleCount,
    required this.cycleTrackingEnabled,
  });

  final int labCount;
  final int cycleCount;
  final bool cycleTrackingEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labs = FilledButton.tonalIcon(
      onPressed: () => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const LabResultsScreen()),
      ),
      icon: const Icon(Icons.science_outlined),
      label: Text(l10n.labResultsAction(labCount)),
    );
    if (!cycleTrackingEnabled) return labs;
    final cycle = FilledButton.tonalIcon(
      onPressed: () => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const CycleTrackingScreen()),
      ),
      icon: const Icon(Icons.calendar_month_outlined),
      label: Text(l10n.cycleTrackingAction(cycleCount)),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [labs, const SizedBox(height: 8), cycle],
          );
        }
        return Row(
          children: [
            Expanded(child: labs),
            const SizedBox(width: 8),
            Expanded(child: cycle),
          ],
        );
      },
    );
  }
}

String _formatNumber(AppLocalizations l10n, num value) {
  final formatter = NumberFormat.decimalPattern(l10n.localeName)
    ..maximumFractionDigits = 12;
  return formatter.format(value);
}

String _formatOneDecimal(AppLocalizations l10n, num value) =>
    NumberFormat('0.0', l10n.localeName).format(value);

String _formatMonthDay(AppLocalizations l10n, DateTime value) =>
    DateFormat.MMMd(l10n.localeName).format(value.toLocal());

String _formatDate(AppLocalizations l10n, DateTime value) =>
    DateFormat.yMMMd(l10n.localeName).format(value.toLocal());

String _weightTrendDescription(
  AppLocalizations l10n,
  WeightTrendDirection direction,
) => switch (direction) {
  WeightTrendDirection.insufficientData => l10n.weightTrendInsufficient,
  WeightTrendDirection.lower => l10n.weightTrendLower,
  WeightTrendDirection.stable => l10n.weightTrendStable,
  WeightTrendDirection.higher => l10n.weightTrendHigher,
};

String _bodyMeasurementLabel(AppLocalizations l10n, BodyMeasurementType type) =>
    switch (type) {
      BodyMeasurementType.waist => l10n.bodyMeasurementWaist,
      BodyMeasurementType.hip => l10n.bodyMeasurementHip,
      BodyMeasurementType.chest => l10n.bodyMeasurementChest,
      BodyMeasurementType.upperArm => l10n.bodyMeasurementUpperArm,
      BodyMeasurementType.thigh => l10n.bodyMeasurementThigh,
    };

String _reportPriority(AppLocalizations l10n, String value) => switch (value) {
  'Mahlzeiten an mehr Tagen vollständig erfassen' =>
    l10n.trendPriorityMoreMealDays,
  'Proteinversorgung regelmäßig ergänzen' => l10n.trendPriorityProtein,
  'Ballaststoff- und Gemüsevielfalt erhöhen' => l10n.trendPriorityFiber,
  'Einnahmen konsistenter dokumentieren' => l10n.trendPriorityMedication,
  'Bestehende Routinen beibehalten' => l10n.trendPriorityKeepRoutines,
  _ => value,
};

int? _priorityDestination(String value) => switch (value) {
  'Mahlzeiten an mehr Tagen vollständig erfassen' ||
  'Proteinversorgung regelmäßig ergänzen' ||
  'Ballaststoff- und Gemüsevielfalt erhöhen' => 1,
  'Einnahmen konsistenter dokumentieren' => 2,
  'Bestehende Routinen beibehalten' => 0,
  _ => null,
};

String _reportLimitation(AppLocalizations l10n, String value) {
  if (value == 'Nicht alle Tage enthalten vollständige Mahlzeiten') {
    return l10n.trendLimitationIncompleteMeals;
  }
  if (value == 'Keine Einnahmepläne für eine Adhärenzbewertung vorhanden') {
    return l10n.trendLimitationNoMedicationPlans;
  }
  if (value == 'Einnahmeplan wurde im Berichtszeitraum geändert') {
    return l10n.trendLimitationMedicationScheduleChanged;
  }
  final estimatedFoods = RegExp(
    r'^(\d+) Lebensmittel wurden geschätzt$',
  ).firstMatch(value);
  final count = int.tryParse(estimatedFoods?.group(1) ?? '');
  return count == null ? value : l10n.trendEstimatedFoods(count);
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({required this.weights, required this.onAdd});

  final List<HealthSample> weights;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final trend = const WeightTrendService().summarize(weights);
    final latest = trend.latest;
    final subtitle = latest == null
        ? l10n.noReliableManualWeight
        : [
            l10n.weightLatestSummary(
              _formatOneDecimal(l10n, latest.value),
              _formatMonthDay(l10n, latest.start),
            ),
            if (trend.movingAverageKg != null)
              l10n.weightMovingAverage(
                trend.averagingRecordCount,
                _formatOneDecimal(l10n, trend.movingAverageKg!),
              ),
            _weightTrendDescription(l10n, trend.direction),
          ].join('\n');
    return Card(
      child: ListTile(
        leading: const Icon(Icons.monitor_weight_outlined),
        title: Text(l10n.weightAndBodyData),
        subtitle: Text(subtitle),
        isThreeLine: latest != null,
        trailing: FilledButton.tonal(
          onPressed: onAdd,
          child: Text(l10n.addWeight),
        ),
      ),
    );
  }
}

class _BodyMeasurementCard extends StatelessWidget {
  const _BodyMeasurementCard({
    required this.measurements,
    required this.onAdd,
    required this.onReview,
  });

  final List<BodyMeasurement> measurements;
  final VoidCallback onAdd;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final latestByType = <BodyMeasurementType, BodyMeasurement>{};
    for (final measurement in measurements) {
      latestByType.putIfAbsent(measurement.type, () => measurement);
    }
    final summary = latestByType.values
        .map(
          (measurement) => l10n.bodyMeasurementSummary(
            _bodyMeasurementLabel(l10n, measurement.type),
            _formatOneDecimal(l10n, measurement.centimeters),
          ),
        )
        .join(' · ');
    return Card(
      child: ListTile(
        onTap: measurements.isEmpty ? null : onReview,
        leading: const Icon(Icons.straighten_outlined),
        title: Text(l10n.bodyMeasurementsOptional),
        subtitle: Text(
          summary.isEmpty ? l10n.noBodyMeasurements : summary,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: FilledButton.tonal(
          onPressed: onAdd,
          child: Text(l10n.recordMeasurement),
        ),
      ),
    );
  }
}

class _BodyMeasurementHistoryDialog extends StatefulWidget {
  const _BodyMeasurementHistoryDialog({
    required this.measurements,
    required this.onDelete,
  });

  final List<BodyMeasurement> measurements;
  final Future<void> Function(BodyMeasurement measurement) onDelete;

  @override
  State<_BodyMeasurementHistoryDialog> createState() =>
      _BodyMeasurementHistoryDialogState();
}

class _BodyMeasurementHistoryDialogState
    extends State<_BodyMeasurementHistoryDialog> {
  late final List<BodyMeasurement> _measurements = List.of(widget.measurements);
  String? _error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.documentedBodyMeasurements),
      content: _measurements.isEmpty
          ? Text(l10n.noBodyMeasurementsRecorded)
          : SizedBox(
              width: 360,
              height: 360,
              child: ListView.separated(
                itemCount: _measurements.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final measurement = _measurements[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.bodyMeasurementSummary(
                        _bodyMeasurementLabel(l10n, measurement.type),
                        _formatOneDecimal(l10n, measurement.centimeters),
                      ),
                    ),
                    subtitle: Text(_formatDate(l10n, measurement.recordedAt)),
                    trailing: IconButton(
                      tooltip: l10n.deleteMeasurement,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(measurement),
                    ),
                  );
                },
              ),
            ),
      contentTextStyle: Theme.of(context).textTheme.bodyMedium,
      actions: [
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    );
  }

  Future<void> _delete(BodyMeasurement measurement) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteMeasurementQuestion),
        content: Text(l10n.deleteMeasurementDetail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.onDelete(measurement);
      if (!mounted) return;
      setState(() => _measurements.remove(measurement));
    } on Object {
      if (mounted) {
        setState(() => _error = l10n.measurementDeleteFailed);
      }
    }
  }
}

class _BodyMeasurementDialog extends StatefulWidget {
  const _BodyMeasurementDialog();

  @override
  State<_BodyMeasurementDialog> createState() => _BodyMeasurementDialogState();
}

class _BodyMeasurementDialogState extends State<_BodyMeasurementDialog> {
  final _centimeters = TextEditingController();
  var _type = BodyMeasurementType.waist;
  String? _error;

  @override
  void dispose() {
    _centimeters.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.recordBodyMeasurement),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.bodyMeasurementNeutralNote),
          const SizedBox(height: 12),
          DropdownButtonFormField<BodyMeasurementType>(
            initialValue: _type,
            decoration: InputDecoration(labelText: l10n.measurementSite),
            items: [
              for (final type in BodyMeasurementType.values)
                DropdownMenuItem(
                  value: type,
                  child: Text(_bodyMeasurementLabel(l10n, type)),
                ),
            ],
            onChanged: (value) => setState(() => _type = value!),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _centimeters,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.circumferenceInCentimeters,
            ),
            onSubmitted: (_) => _save(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.saveLocally)),
      ],
    );
  }

  void _save() {
    final l10n = AppLocalizations.of(context)!;
    final centimeters = double.tryParse(_centimeters.text.replaceAll(',', '.'));
    if (centimeters == null ||
        !centimeters.isFinite ||
        centimeters < 20 ||
        centimeters > 300) {
      setState(() => _error = l10n.bodyMeasurementInvalid);
      return;
    }
    Navigator.pop(
      context,
      _BodyMeasurementDraft(type: _type, centimeters: centimeters),
    );
  }
}

class _BodyMeasurementDraft {
  const _BodyMeasurementDraft({required this.type, required this.centimeters});

  final BodyMeasurementType type;
  final double centimeters;
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    ),
  );
}
