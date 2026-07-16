import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/async_snapshot_view.dart';
import 'lab_results_screen.dart';

class TrendsScreen extends StatelessWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context) => AsyncSnapshotView(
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
