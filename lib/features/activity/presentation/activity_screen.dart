import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import 'add_workout_dialog.dart';

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final groups = <HealthMetricType, List<HealthSample>>{};
      for (final sample in snapshot.healthSamples) {
        groups.putIfAbsent(sample.type, () => []).add(sample);
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Eigene Workouts',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AddWorkoutDialog(),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Erfassen'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (snapshot.manualWorkouts.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Noch kein manuelles Workout in den letzten 14 Tagen.',
                ),
              ),
            )
          else
            ...snapshot.manualWorkouts
                .take(6)
                .map(
                  (workout) => Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.fitness_center),
                      title: Text(_workoutLabel(workout.type)),
                      subtitle: Text(
                        '${DateFormat.MMMd('de').add_Hm().format(workout.startedAt)} · ${workout.durationMinutes} Min. · RPE ${workout.perceivedExertion}',
                      ),
                      children: [
                        if (workout.sets.isNotEmpty)
                          ...workout.sets.map(
                            (set) => ListTile(
                              title: Text(set.exercise),
                              trailing: Text(
                                '${set.repetitions} × ${set.weightKg.toStringAsFixed(1)} kg',
                              ),
                            ),
                          ),
                        if (workout.strengthVolume > 0)
                          ListTile(
                            title: const Text(
                              'Dokumentiertes Trainingsvolumen',
                            ),
                            trailing: Text(
                              '${workout.strengthVolume.round()} kg',
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => ref
                                .read(carePilotControllerProvider.notifier)
                                .deleteManualWorkout(workout),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Löschen'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gerätedaten',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'HealthKit und Health Connect werden nur lesend und pro Datentyp freigegeben. CarePilot verspricht keine Echtzeit- oder Notfallüberwachung.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'WHOOP-Daten können indirekt erscheinen, wenn WHOOP sie an HealthKit oder Health Connect freigibt. Eine direkte WHOOP-Anmeldung ist in der vollständig serverlosen App nicht eingebaut.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => _sync(context, ref),
                    icon: const Icon(Icons.sync),
                    label: const Text('Health-Daten synchronisieren'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (groups.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Noch keine freigegebenen Gesundheitsdaten importiert.',
                  ),
                ),
              ),
            )
          else
            ...groups.entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(_icon(entry.key)),
                        title: Text(_label(entry.key)),
                        subtitle: Text(
                          '${entry.value.length} kanonische Werte · ${entry.value.map((value) => value.source).toSet().join(', ')}',
                        ),
                        trailing: Text(
                          DateFormat.Hm().format(entry.value.first.start),
                        ),
                      ),
                      if ((snapshot.availableHealthSources[entry.key]?.length ??
                              0) >
                          1)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: DropdownButtonFormField<String>(
                            initialValue:
                                snapshot.availableHealthSources[entry.key]!
                                    .contains(
                                      snapshot.preferredHealthSources[entry
                                          .key],
                                    )
                                ? snapshot.preferredHealthSources[entry.key]!
                                : '',
                            decoration: const InputDecoration(
                              labelText: 'Bevorzugte Quelle',
                            ),
                            items: [
                              const DropdownMenuItem<String>(
                                value: '',
                                child: Text('Automatisch'),
                              ),
                              ...snapshot.availableHealthSources[entry.key]!
                                  .map(
                                    (source) => DropdownMenuItem<String>(
                                      value: source,
                                      child: Text(
                                        source,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                            ],
                            onChanged: (source) => ref
                                .read(carePilotControllerProvider.notifier)
                                .setPreferredHealthSource(
                                  entry.key,
                                  source == null || source.isEmpty
                                      ? null
                                      : source,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Wearable-Energie wird im MVP angezeigt, aber nicht auf das Ernährungslimit aufgeschlagen.',
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _sync(BuildContext context, WidgetRef ref) async {
    try {
      final count = await ref
          .read(carePilotControllerProvider.notifier)
          .syncHealthData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$count Datensätze lokal importiert.')),
        );
      }
    } on Object catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Synchronisierung nicht möglich. Bitte Verfügbarkeit und Berechtigungen prüfen.',
            ),
          ),
        );
      }
    }
  }

  static String _label(HealthMetricType type) => switch (type) {
    HealthMetricType.steps => 'Schritte',
    HealthMetricType.workout => 'Workouts',
    HealthMetricType.activeEnergy => 'Aktive Energie',
    HealthMetricType.sleep => 'Schlaf',
    HealthMetricType.heartRate => 'Herzfrequenz',
    HealthMetricType.restingHeartRate => 'Ruhepuls',
    HealthMetricType.hrv => 'HRV',
    HealthMetricType.height => 'Größe',
    HealthMetricType.weight => 'Gewicht',
    HealthMetricType.bodyFat => 'Körperfett',
  };

  static IconData _icon(HealthMetricType type) => switch (type) {
    HealthMetricType.sleep => Icons.bedtime,
    HealthMetricType.heartRate ||
    HealthMetricType.restingHeartRate ||
    HealthMetricType.hrv => Icons.favorite,
    HealthMetricType.weight ||
    HealthMetricType.height ||
    HealthMetricType.bodyFat => Icons.monitor_weight,
    _ => Icons.directions_walk,
  };

  static String _workoutLabel(WorkoutType type) => switch (type) {
    WorkoutType.strength => 'Krafttraining',
    WorkoutType.cardio => 'Cardio',
    WorkoutType.mobility => 'Mobility',
    WorkoutType.walk => 'Spaziergang',
    WorkoutType.sport => 'Sportart',
  };
}
