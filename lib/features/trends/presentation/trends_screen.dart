import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import 'lab_results_screen.dart';

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final report = snapshot.weeklyReport;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            '${DateFormat.MMMd('de').format(report.start)} – ${DateFormat.MMMd('de').format(report.end)}',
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
          FilledButton.tonalIcon(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const LabResultsScreen()),
            ),
            icon: const Icon(Icons.science_outlined),
            label: Text(
              snapshot.labResults.isEmpty
                  ? 'Laborwerte dokumentieren'
                  : '${snapshot.labResults.length} Laborwerte anzeigen',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: 'Protein',
                  value: '${report.averageProtein.round()} g/Tag',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  label: 'Ballaststoffe',
                  value: '${report.averageFiber.round()} g/Tag',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: 'Erfasste Tage',
                  value: '${report.mealDays} von 7',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  label: 'Adhärenz',
                  value: report.adherenceAssessable
                      ? '${report.adherencePercent.round()} %'
                      : 'nicht beurteilbar',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Prioritäten', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...report.priorities.indexed.map(
            (entry) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${entry.$1 + 1}')),
                title: Text(entry.$2),
              ),
            ),
          ),
          if (report.limitations.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nicht ausreichend beurteilbar',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...report.limitations.map((value) => Text('• $value')),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Trends zeigen Zusammenhänge, keine medizinischen Ursachen.',
          ),
        ],
      );
    },
  );

  Future<void> _addWeight(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gewicht dokumentieren'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Gewicht in kg'),
          onSubmitted: (text) => Navigator.pop(
            context,
            double.tryParse(text.replaceAll(',', '.')),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(controller.text.replaceAll(',', '.')),
            ),
            child: const Text('Lokal speichern'),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bitte einen Wert zwischen 20 und 500 kg eingeben.'),
          ),
        );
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
          const SnackBar(
            content: Text('Bitte einen Wert zwischen 20 und 300 cm eingeben.'),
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

class _WeightCard extends StatelessWidget {
  const _WeightCard({required this.weights, required this.onAdd});

  final List<HealthSample> weights;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final manual = weights
        .where((weight) => weight.source == 'manual')
        .toList();
    final latest = manual.isEmpty ? null : manual.first;
    final recent = manual.take(7).toList(growable: false);
    final movingAverage = recent.isEmpty
        ? null
        : recent.fold<double>(0, (sum, weight) => sum + weight.value) /
              recent.length;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.monitor_weight_outlined),
        title: const Text('Gewicht & Körperdaten'),
        subtitle: Text(
          latest == null
              ? 'Noch kein manuell bestätigter Wert.'
              : '${latest.value.toStringAsFixed(1)} kg am ${DateFormat.MMMd('de').format(latest.start)}${movingAverage == null ? '' : ' · letzter Mittelwert ${movingAverage.toStringAsFixed(1)} kg'}',
        ),
        trailing: FilledButton.tonal(
          onPressed: onAdd,
          child: const Text('Eintragen'),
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
    final latestByType = <BodyMeasurementType, BodyMeasurement>{};
    for (final measurement in measurements) {
      latestByType.putIfAbsent(measurement.type, () => measurement);
    }
    final summary = latestByType.values
        .map(
          (measurement) =>
              '${measurement.type.label}: ${measurement.centimeters.toStringAsFixed(1)} cm',
        )
        .join(' · ');
    return Card(
      child: ListTile(
        onTap: measurements.isEmpty ? null : onReview,
        leading: const Icon(Icons.straighten_outlined),
        title: const Text('Körpermaße (optional)'),
        subtitle: Text(
          summary.isEmpty
              ? 'Noch keine Maße dokumentiert. Werte bleiben neutral und lokal.'
              : summary,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: FilledButton.tonal(
          onPressed: onAdd,
          child: const Text('Messen'),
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Dokumentierte Körpermaße'),
    content: _measurements.isEmpty
        ? const Text('Keine Messungen vorhanden.')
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
                    '${measurement.type.label}: ${measurement.centimeters.toStringAsFixed(1)} cm',
                  ),
                  subtitle: Text(_date(measurement.recordedAt)),
                  trailing: IconButton(
                    tooltip: 'Messung löschen',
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
        child: const Text('Schließen'),
      ),
    ],
  );

  Future<void> _delete(BodyMeasurement measurement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Messung löschen?'),
        content: const Text('Diese lokale Messung wird dauerhaft entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Löschen'),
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
        setState(() => _error = 'Die Messung konnte nicht gelöscht werden.');
      }
    }
  }

  String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}.${local.year}';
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Körpermaß dokumentieren'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Optionaler lokaler Verlauf, keine Bewertung deines Körpers oder Gesundheitszustands.',
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<BodyMeasurementType>(
          initialValue: _type,
          decoration: const InputDecoration(labelText: 'Messstelle'),
          items: [
            for (final type in BodyMeasurementType.values)
              DropdownMenuItem(value: type, child: Text(type.label)),
          ],
          onChanged: (value) => setState(() => _type = value!),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _centimeters,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Umfang in cm'),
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
        child: const Text('Abbrechen'),
      ),
      FilledButton(onPressed: _save, child: const Text('Lokal speichern')),
    ],
  );

  void _save() {
    final centimeters = double.tryParse(_centimeters.text.replaceAll(',', '.'));
    if (centimeters == null ||
        !centimeters.isFinite ||
        centimeters < 20 ||
        centimeters > 300) {
      setState(
        () => _error = 'Bitte einen Wert zwischen 20 und 300 cm eingeben.',
      );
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
