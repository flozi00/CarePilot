import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import 'add_workout_dialog.dart';
import 'health_trend_chart.dart';

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      final healthSamples = snapshot.healthTrendSamples.isEmpty
          ? snapshot.healthSamples
          : snapshot.healthTrendSamples;
      final groups = <HealthMetricType, List<HealthSample>>{};
      for (final sample in healthSamples) {
        groups.putIfAbsent(sample.type, () => []).add(sample);
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.manualWorkouts,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AddWorkoutDialog(),
                ),
                icon: const Icon(Icons.add),
                label: Text(l10n.recordWorkout),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (snapshot.manualWorkouts.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(l10n.noManualWorkouts),
              ),
            )
          else
            ...snapshot.manualWorkouts.map(
                  (workout) => Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.fitness_center),
                      title: Text(_workoutLabel(l10n, workout.type)),
                      subtitle: Text(_workoutSummary(l10n, workout)),
                      children: [
                        if (workout.sets.isNotEmpty)
                          ...workout.sets.map(
                            (set) => ListTile(
                              title: Text(set.exercise),
                              trailing: Text(
                                l10n.workoutSetDetails(
                                  set.repetitions,
                                  NumberFormat(
                                    '0.0',
                                    l10n.localeName,
                                  ).format(set.weightKg),
                                ),
                              ),
                            ),
                          ),
                        if (workout.strengthVolume > 0)
                          ListTile(
                            title: Text(l10n.documentedTrainingVolume),
                            trailing: Text(
                              l10n.workoutTrainingVolumeValue(
                                NumberFormat.decimalPattern(
                                  l10n.localeName,
                                ).format(workout.strengthVolume.round()),
                              ),
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => ref
                                .read(carePilotControllerProvider.notifier)
                                .deleteManualWorkout(workout),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(l10n.deleteWorkout),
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
                    l10n.deviceData,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.healthDataReadOnly),
                  const SizedBox(height: 8),
                  Text(l10n.whoopIndirectData, style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => _sync(context, ref),
                    icon: const Icon(Icons.sync),
                    label: Text(l10n.syncHealthData),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (groups.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(l10n.noHealthData)),
              ),
            )
          else
            ...groups.entries.map((entry) {
              final samples = [...entry.value]
                ..sort((a, b) => b.end.compareTo(a.end));
              final latest = samples.first;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ExpansionTile(
                    leading: Icon(_icon(entry.key)),
                    title: Text(_label(l10n, entry.key)),
                    subtitle: Text(
                      l10n.healthLatestValue(
                        _formatHealthValue(l10n, latest.value),
                        _displayUnit(l10n, latest.unit),
                      ),
                    ),
                    children: [
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: Text(l10n.healthDataDetails),
                        subtitle: Text(
                          l10n.healthMetricDetails(
                            samples.length,
                            samples
                                .map((value) => value.source)
                                .map(_displaySource)
                                .toSet()
                                .join(', '),
                          ),
                        ),
                      ),
                      HealthTrendChart(
                        samples: samples,
                        type: entry.key,
                        metricLabel: _label(l10n, entry.key),
                      ),
                      ...samples
                          .take(20)
                          .map(
                            (sample) => ListTile(
                              dense: true,
                              title: Text(
                                '${_formatHealthValue(l10n, sample.value)} ${_displayUnit(l10n, sample.unit)}',
                              ),
                              subtitle: Text(
                                '${_displaySource(sample.source)} · ${DateFormat.yMMMd(l10n.localeName).add_jm().format(sample.end.toLocal())}',
                              ),
                            ),
                          ),
                      if (samples.length > 20)
                        ListTile(
                          dense: true,
                          title: Text(
                            l10n.healthOlderSamples(samples.length - 20),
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
                            decoration: InputDecoration(
                              labelText: l10n.preferredHealthSource,
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: '',
                                child: Text(l10n.healthSourceAutomatic),
                              ),
                              ...snapshot.availableHealthSources[entry.key]!
                                  .map(
                                    (source) => DropdownMenuItem<String>(
                                      value: source,
                                      child: Text(
                                        _displaySource(source),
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
              );
            }),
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
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.healthSyncImported(count),
            ),
          ),
        );
      }
    } on Object catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.healthSyncUnavailable),
          ),
        );
      }
    }
  }

  static String _label(AppLocalizations l10n, HealthMetricType type) =>
      switch (type) {
        HealthMetricType.steps => l10n.healthMetricSteps,
        HealthMetricType.workout => l10n.healthMetricWorkouts,
        HealthMetricType.activeEnergy => l10n.healthMetricActiveEnergy,
        HealthMetricType.sleep => l10n.healthMetricSleep,
        HealthMetricType.heartRate => l10n.healthMetricHeartRate,
        HealthMetricType.restingHeartRate => l10n.healthMetricRestingHeartRate,
        HealthMetricType.hrv => l10n.healthMetricHrv,
        HealthMetricType.height => l10n.healthMetricHeight,
        HealthMetricType.weight => l10n.healthMetricWeight,
        HealthMetricType.bodyFat => l10n.healthMetricBodyFat,
        HealthMetricType.respiratoryRate => l10n.healthMetricRespiratoryRate,
        HealthMetricType.oxygenSaturation => l10n.healthMetricOxygenSaturation,
      };

  static String _workoutSummary(AppLocalizations l10n, ManualWorkout workout) =>
      l10n.workoutSummary(
        DateFormat.yMMMd(
          l10n.localeName,
        ).add_jm().format(workout.startedAt.toLocal()),
        workout.durationMinutes,
        workout.perceivedExertion,
      );

  static String _formatHealthValue(AppLocalizations l10n, double value) {
    final formatter = NumberFormat.decimalPattern(l10n.localeName)
      ..maximumFractionDigits = 1;
    return formatter.format(value);
  }

  static IconData _icon(HealthMetricType type) => switch (type) {
    HealthMetricType.sleep => Icons.bedtime,
    HealthMetricType.heartRate ||
    HealthMetricType.restingHeartRate ||
    HealthMetricType.hrv => Icons.favorite,
    HealthMetricType.respiratoryRate => Icons.air,
    HealthMetricType.oxygenSaturation => Icons.bloodtype,
    HealthMetricType.weight ||
    HealthMetricType.height ||
    HealthMetricType.bodyFat => Icons.monitor_weight,
    _ => Icons.directions_walk,
  };

  static String _workoutLabel(AppLocalizations l10n, WorkoutType type) =>
      switch (type) {
        WorkoutType.strength => l10n.workoutTypeStrength,
        WorkoutType.cardio => l10n.workoutTypeCardio,
        WorkoutType.mobility => l10n.workoutTypeMobility,
        WorkoutType.walk => l10n.workoutTypeWalk,
        WorkoutType.sport => l10n.workoutTypeSport,
      };

  static String _displaySource(String source) =>
      source.toLowerCase().contains('whoop') ? 'WHOOP' : source;

  static String _displayUnit(AppLocalizations l10n, String unit) =>
      unit == 'breaths/min' ? l10n.healthUnitBreathsPerMinute : unit;
}
