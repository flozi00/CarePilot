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
