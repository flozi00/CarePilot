import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/cycle_tracking.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';

class CycleTrackingScreen extends ConsumerWidget {
  const CycleTrackingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cycleTrackingTitle)),
      body: AsyncSnapshotView(
        builder: (context, snapshot) {
          if (!snapshot.cycleTrackingEnabled) {
            return _CycleTrackingActivation(
              onEnable: () => ref
                  .read(carePilotControllerProvider.notifier)
                  .setCycleTrackingEnabled(true),
            );
          }
          final entries = snapshot.cycleEntries;
          final overview = CycleOverview.fromEntries(entries);
          final todayKey = cycleDateKey(DateTime.now());
          final today = entries
              .where((entry) => cycleDateKey(entry.date) == todayKey)
              .firstOrNull;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.cycleTrackingSubtitle,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.cyclePrivacyNotice,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _OverviewCard(overview: overview),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => CycleEntryDialog(initial: today),
                ),
                icon: Icon(today == null ? Icons.add : Icons.edit_outlined),
                label: Text(
                  today == null ? l10n.cycleLogToday : l10n.cycleEditToday,
                ),
              ),
              const SizedBox(height: 12),
              _CorrelationCard(summary: snapshot.cycleCorrelations),
              const SizedBox(height: 20),
              Text(
                l10n.cycleHistory,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(l10n.cycleNoEntries),
                  ),
                )
              else
                ...entries.map(
                  (entry) => Card(
                    child: ListTile(
                      leading: Icon(
                        entry.hasBleeding
                            ? Icons.water_drop
                            : Icons.calendar_today_outlined,
                      ),
                      title: Text(
                        l10n.cycleEntryDetails(
                          DateFormat.yMMMd(l10n.localeName).format(entry.date),
                          cycleFlowLabel(l10n, entry.flow),
                        ),
                      ),
                      subtitle: entry.symptoms.isEmpty && entry.notes == null
                          ? null
                          : Text(
                              [
                                if (entry.symptoms.isNotEmpty)
                                  (entry.symptoms
                                          .map(
                                            (symptom) => cycleSymptomLabel(
                                              l10n,
                                              symptom,
                                            ),
                                          )
                                          .toList()
                                        ..sort())
                                      .join(', '),
                                if (entry.symptomIntensity case final value?)
                                  l10n.cycleSymptomIntensitySummary(value),
                                ?entry.notes,
                              ].join('\n'),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => CycleEntryDialog(initial: entry),
                      ),
                      trailing: IconButton(
                        tooltip: l10n.delete,
                        onPressed: () => _delete(context, ref, entry),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CycleEntry entry,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.cycleDeleteTitle),
        content: Text(l10n.cycleDeleteBody),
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
    if (confirmed == true && context.mounted) {
      await ref
          .read(carePilotControllerProvider.notifier)
          .deleteCycleEntry(entry);
    }
  }
}

class _CycleTrackingActivation extends StatelessWidget {
  const _CycleTrackingActivation({required this.onEnable});

  final Future<void> Function() onEnable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.cycleTrackingDisabledTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(l10n.cycleTrackingDisabledBody),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onEnable,
                  child: Text(l10n.cycleTrackingEnableAction),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.overview});

  final CycleOverview overview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final average = overview.averageCycleLengthDays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (overview.currentCycleDay case final day?)
              Text(
                l10n.cycleCurrentDay(day),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            if (average != null) ...[
              if (overview.currentCycleDay != null) const SizedBox(height: 6),
              Text(
                l10n.cycleAverageLength(
                  NumberFormat('0.#', l10n.localeName).format(average),
                ),
              ),
            ],
            if (overview.currentCycleDay == null && average == null)
              Text(l10n.cycleRecordedStarts(overview.recordedPeriodStarts))
            else ...[
              const SizedBox(height: 6),
              Text(l10n.cycleRecordedStarts(overview.recordedPeriodStarts)),
            ],
          ],
        ),
      ),
    );
  }
}

class _CorrelationCard extends StatelessWidget {
  const _CorrelationCard({required this.summary});

  final CycleCorrelationSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final formatter = NumberFormat('0.#', l10n.localeName);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.cycleInsightsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(l10n.cycleInsightsSubtitle),
            const SizedBox(height: 10),
            Text(
              l10n.cycleCoverage(
                summary.trackedDays,
                summary.mealMatchedDays,
                summary.workoutMatchedDays,
                summary.healthMatchedDays,
              ),
            ),
            const SizedBox(height: 10),
            if (summary.comparisons.isEmpty)
              Text(l10n.cycleInsightsNotReady)
            else
              ...summary.comparisons.map(
                (comparison) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cycleMetricLabel(l10n, comparison.metric),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        l10n.cycleComparison(
                          formatter.format(comparison.bleedingAverage),
                          comparison.unit,
                          comparison.bleedingDays,
                          formatter.format(comparison.otherAverage),
                          comparison.otherDays,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              l10n.cycleAssociationDisclaimer,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class CycleEntryDialog extends ConsumerStatefulWidget {
  const CycleEntryDialog({this.initial, super.key});

  final CycleEntry? initial;

  @override
  ConsumerState<CycleEntryDialog> createState() => _CycleEntryDialogState();
}

class _CycleEntryDialogState extends ConsumerState<CycleEntryDialog> {
  late DateTime _date;
  late MenstrualFlow _flow;
  late Set<CycleSymptom> _symptoms;
  late int? _symptomIntensity;
  late TextEditingController _notes;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _date = initial?.date ?? DateTime.now();
    _flow = initial?.flow ?? MenstrualFlow.none;
    _symptoms = {...?initial?.symptoms};
    _symptomIntensity = initial?.symptomIntensity;
    _notes = TextEditingController(text: initial?.notes);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.initial == null
              ? l10n.cycleAddEntryTitle
              : l10n.cycleEditEntryTitle,
        ),
        content: IgnorePointer(
          ignoring: _saving,
          child: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.initial == null ? _pickDate : null,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      '${l10n.cycleDate}: '
                      '${DateFormat.yMMMd(l10n.localeName).format(_date)}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MenstrualFlow>(
                    initialValue: _flow,
                    decoration: InputDecoration(labelText: l10n.cycleFlow),
                    items: [
                      for (final flow in MenstrualFlow.values)
                        DropdownMenuItem(
                          value: flow,
                          child: Text(cycleFlowLabel(l10n, flow)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _flow = value);
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.cycleNoBleedingHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.cycleSymptoms,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final symptom in CycleSymptom.values)
                        FilterChip(
                          label: Text(cycleSymptomLabel(l10n, symptom)),
                          selected: _symptoms.contains(symptom),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _symptoms.add(symptom);
                              _symptomIntensity ??= 3;
                            } else {
                              _symptoms.remove(symptom);
                              if (_symptoms.isEmpty) {
                                _symptomIntensity = null;
                              }
                            }
                          }),
                        ),
                    ],
                  ),
                  if (_symptoms.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _symptomIntensity,
                      decoration: InputDecoration(
                        labelText: l10n.cycleSymptomIntensity,
                        helperText: l10n.cycleSymptomIntensityHelp,
                      ),
                      items: [
                        for (
                          var value = CycleEntry.minimumSymptomIntensity;
                          value <= CycleEntry.maximumSymptomIntensity;
                          value++
                        )
                          DropdownMenuItem(
                            value: value,
                            child: Text(
                              cycleSymptomIntensityLabel(l10n, value),
                            ),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _symptomIntensity = value),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notes,
                    maxLength: CycleEntry.maximumNotesLength,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(labelText: l10n.cycleNotes),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(l10n.saveLocally),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveCycleEntry(
            id: widget.initial?.id,
            date: _date,
            flow: _flow,
            symptoms: _symptoms,
            symptomIntensity: _symptomIntensity,
            notes: _notes.text,
          );
      if (mounted) Navigator.pop(context);
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.cycleSaveFailed)),
      );
    }
  }
}

String cycleFlowLabel(AppLocalizations l10n, MenstrualFlow flow) =>
    switch (flow) {
      MenstrualFlow.none => l10n.cycleFlowNone,
      MenstrualFlow.spotting => l10n.cycleFlowSpotting,
      MenstrualFlow.light => l10n.cycleFlowLight,
      MenstrualFlow.medium => l10n.cycleFlowMedium,
      MenstrualFlow.heavy => l10n.cycleFlowHeavy,
    };

String cycleSymptomLabel(AppLocalizations l10n, CycleSymptom symptom) =>
    switch (symptom) {
      CycleSymptom.cramps => l10n.cycleSymptomCramps,
      CycleSymptom.headache => l10n.cycleSymptomHeadache,
      CycleSymptom.bloating => l10n.cycleSymptomBloating,
      CycleSymptom.fatigue => l10n.cycleSymptomFatigue,
      CycleSymptom.moodChanges => l10n.cycleSymptomMoodChanges,
      CycleSymptom.breastTenderness => l10n.cycleSymptomBreastTenderness,
      CycleSymptom.acne => l10n.cycleSymptomAcne,
      CycleSymptom.cravings => l10n.cycleSymptomCravings,
    };

String cycleSymptomIntensityLabel(AppLocalizations l10n, int intensity) =>
    switch (intensity) {
      1 => l10n.cycleSymptomIntensityVeryMild,
      2 => l10n.cycleSymptomIntensityMild,
      3 => l10n.cycleSymptomIntensityModerate,
      4 => l10n.cycleSymptomIntensityStrong,
      5 => l10n.cycleSymptomIntensityVeryStrong,
      _ => throw ArgumentError.value(intensity, 'intensity'),
    };

String cycleMetricLabel(
  AppLocalizations l10n,
  CycleCorrelationMetric metric,
) => switch (metric) {
  CycleCorrelationMetric.mealEnergy => l10n.cycleMetricMealEnergy,
  CycleCorrelationMetric.manualWorkoutMinutes => l10n.cycleMetricWorkoutMinutes,
  CycleCorrelationMetric.sleepHours => l10n.cycleMetricSleep,
  CycleCorrelationMetric.restingHeartRate => l10n.cycleMetricRestingHeartRate,
};
