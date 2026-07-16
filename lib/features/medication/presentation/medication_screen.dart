import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import 'add_medication_dialog.dart';
import 'add_observation_dialog.dart';

class MedicationScreen extends ConsumerWidget {
  const MedicationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Card(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              snapshot.safetyPackCurrent
                  ? 'Signiertes Regelpaket ${snapshot.safetyPackVersion} aktiv. Warnungen bleiben fachliche Hinweise und ändern keine Verordnung.'
                  : 'Diese Entwicklungsversion enthält noch keine aktuelle lizenzierte klinische Interaktionsdatenbank. Kombinationen werden deshalb nicht als sicher freigegeben.',
            ),
          ),
        ),
        if (snapshot.safetyAssessments.isNotEmpty) ...[
          const SizedBox(height: 12),
          ...snapshot.safetyAssessments.map(
            (assessment) => Card(
              color: _warningColor(context, assessment.severity),
              child: ExpansionTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: Text(assessment.title),
                subtitle: Text(assessment.action),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(assessment.problem),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Evidenz: ${assessment.evidenceQuality} · Quelle: ${assessment.source}',
                    ),
                  ),
                  if (assessment.reviewedAt != null) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Fachlich geprüft: ${DateFormat.yMd('de').format(assessment.reviewedAt!.toLocal())}',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Einnahmepläne',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const AddMedicationDialog(),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Neu'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (snapshot.medications.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Noch kein Einnahmeplan angelegt.')),
            ),
          )
        else
          ...snapshot.medications.map(
            (medication) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ExpansionTile(
                  leading: Icon(
                    medication.isSupplement
                        ? Icons.spa_outlined
                        : Icons.medication,
                  ),
                  title: Text(medication.name),
                  subtitle: Text(
                    '${medication.scheduleLabel} · ${_status(snapshot.intakeStatus[medication.id])}',
                  ),
                  trailing:
                      snapshot.intakeStatus[medication.id] == IntakeStatus.taken
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : null,
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    ...medication.ingredients.map(
                      (ingredient) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(ingredient.name),
                        trailing: Text(
                          '${ingredient.amount} ${ingredient.unit}',
                        ),
                      ),
                    ),
                    if (medication.dosageForm != null ||
                        medication.prescriber != null ||
                        medication.reason != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Dokumentierter Kontext'),
                        subtitle: Text(
                          [
                            medication.dosageForm,
                            medication.reason,
                            medication.prescriber,
                          ].whereType<String>().join(' · '),
                        ),
                      ),
                    if (!medication.isActiveOn(DateTime.now()))
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.event_busy_outlined),
                        title: Text(
                          'Plan außerhalb des dokumentierten Zeitraums',
                        ),
                        subtitle: Text(
                          'Für diesen Plan werden keine neuen Erinnerungen geplant.',
                        ),
                      ),
                    ...snapshot.medicationObservations
                        .where(
                          (observation) =>
                              observation.medicationId == medication.id,
                        )
                        .take(3)
                        .map(
                          (observation) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.notes_outlined),
                            title: Text(observation.text),
                            subtitle: Text(
                              '${DateFormat.yMd('de').add_Hm().format(observation.recordedAt)} · Belastung ${observation.severity}/5 · keine Kausalitätsaussage',
                            ),
                          ),
                        ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: medication.isActiveOn(DateTime.now())
                              ? () => ref
                                    .read(carePilotControllerProvider.notifier)
                                    .recordIntake(
                                      medication,
                                      IntakeStatus.taken,
                                    )
                              : null,
                          icon: const Icon(Icons.check),
                          label: const Text('Eingenommen'),
                        ),
                        OutlinedButton(
                          onPressed: medication.isActiveOn(DateTime.now())
                              ? () => ref
                                    .read(carePilotControllerProvider.notifier)
                                    .recordIntake(
                                      medication,
                                      IntakeStatus.missed,
                                    )
                              : null,
                          child: const Text('Ausgelassen'),
                        ),
                        TextButton.icon(
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) =>
                                AddObservationDialog(medication: medication),
                          ),
                          icon: const Icon(Icons.add_comment_outlined),
                          label: const Text('Befinden'),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _confirmDelete(context, ref, medication),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Plan löschen'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ausgelassene Einnahmen niemals ohne Packungsangabe oder fachliche Rücksprache nachholen.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  static Color _warningColor(
    BuildContext context,
    SafetySeverity severity,
  ) => switch (severity) {
    SafetySeverity.critical => Theme.of(context).colorScheme.errorContainer,
    SafetySeverity.major => Theme.of(context).colorScheme.tertiaryContainer,
    SafetySeverity.spacing => Theme.of(context).colorScheme.secondaryContainer,
    SafetySeverity.monitor => Theme.of(context).colorScheme.primaryContainer,
    SafetySeverity.insufficient => Theme.of(
      context,
    ).colorScheme.surfaceContainerHighest,
  };

  static String _status(IntakeStatus? status) => switch (status) {
    IntakeStatus.taken => 'dokumentiert',
    IntakeStatus.missed => 'ausgelassen',
    IntakeStatus.unknown => 'unklar',
    null => 'offen',
  };

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Medication medication,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Einnahmeplan löschen?'),
        content: const Text(
          'Zugehörige Einnahmeereignisse werden ebenfalls entfernt.',
        ),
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
    if (confirmed == true) {
      await ref
          .read(carePilotControllerProvider.notifier)
          .deleteMedication(medication);
    }
  }
}
