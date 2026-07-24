import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/polypharmacy_dashboard_service.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import 'add_medication_dialog.dart';
import 'add_observation_dialog.dart';

enum _MedicationPlanAction { archive, delete }

class MedicationScreen extends ConsumerStatefulWidget {
  const MedicationScreen({super.key});

  @override
  ConsumerState<MedicationScreen> createState() => _MedicationScreenState();
}

class _MedicationScreenState extends ConsumerState<MedicationScreen> {
  static const _intakeUndoDuration = Duration(seconds: 8);

  final _intakeActionsInFlight = <({String medicationId, String slotId})>{};

  @override
  Widget build(BuildContext context) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      final now = DateTime.now();
      final dashboard = const PolypharmacyDashboardService().build(
        snapshot.medications,
        asOf: now,
      );
      Future<void> openPlanDialog({
        Medication? initialMedication,
        Medication? draftFromMedication,
        bool initialSupplement = false,
      }) => showDialog<void>(
        context: context,
        builder: (_) => AddMedicationDialog(
          initialMedication: initialMedication,
          draftFromMedication: draftFromMedication,
          initialSupplement: initialSupplement,
        ),
      );
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionHeading(title: l10n.medicationPlans),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                key: const Key('medication-add-medication'),
                onPressed: () => openPlanDialog(),
                icon: const Icon(Icons.medication_outlined),
                label: Text(l10n.addMedication),
              ),
              FilledButton.tonalIcon(
                key: const Key('medication-add-supplement'),
                onPressed: () => openPlanDialog(initialSupplement: true),
                icon: const Icon(Icons.spa_outlined),
                label: Text(l10n.addSupplement),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionHeading(title: l10n.medicationSafetySection),
          const SizedBox(height: 8),
          Card(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                snapshot.safetyPackCurrent
                    ? l10n.medicationSafetyPackActive(
                        snapshot.safetyPackVersion ?? '—',
                      )
                    : l10n.medicationSafetyPackUnavailable,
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
                        l10n.medicationEvidenceSource(
                          assessment.evidenceQuality,
                          assessment.source,
                        ),
                      ),
                    ),
                    if (assessment.reviewedAt != null) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          l10n.medicationReviewedAt(
                            DateFormat.yMd(
                              l10n.localeName,
                            ).format(assessment.reviewedAt!.toLocal()),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _SectionHeading(title: l10n.medicationReconciliationSection),
          const SizedBox(height: 8),
          _MedicationListDashboard(dashboard: dashboard),
          const SizedBox(height: 20),
          if (snapshot.medications.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(l10n.noMedicationPlans)),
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
                      l10n.medicationScheduleStatus(
                        medication.scheduleLabel,
                        _status(l10n, _planStatus(snapshot, medication)),
                      ),
                    ),
                    trailing:
                        medication.isActiveOn(now) &&
                            _allSlotsTaken(snapshot, medication)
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
                          title: Text(l10n.documentedMedicationContext),
                          subtitle: Text(
                            [
                              medication.dosageForm,
                              medication.reason,
                              medication.prescriber,
                            ].whereType<String>().join(' · '),
                          ),
                        ),
                      _MedicationSupplyTile(
                        estimate:
                            snapshot.medicationSupplyEstimates[medication.id],
                      ),
                      if (!medication.isActiveOn(now))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event_busy_outlined),
                          title: Text(
                            _inactivePlanTitle(l10n, medication, now),
                          ),
                          subtitle: Text(
                            medication.isArchived
                                ? l10n.medicationPlanArchivedDetail
                                : _startsLater(medication, now)
                                ? l10n.medicationPlanFutureDetail
                                : l10n.medicationPlanEndedDetail,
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
                                l10n.medicationObservationDetails(
                                  DateFormat.yMd(
                                    l10n.localeName,
                                  ).add_Hm().format(observation.recordedAt),
                                  observation.severity,
                                ),
                              ),
                            ),
                          ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.medicationDocumentedDailyTimes,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      for (final slot in medication.dailyScheduleSlots)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.medicationScheduleStatus(
                                  slot.label,
                                  _status(
                                    l10n,
                                    _slotStatus(snapshot, medication, slot),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.tonalIcon(
                                    key: Key(
                                      'medication-slot-taken-${medication.id}-${slot.id}',
                                    ),
                                    onPressed:
                                        medication.isActiveOn(now) &&
                                            slot.isDueOnLocalDay(now, now) &&
                                            !_isIntakeActionInFlight(
                                              medication,
                                              slot,
                                            )
                                        ? () => _recordIntakeWithUndo(
                                            medication,
                                            slot,
                                            IntakeStatus.taken,
                                          )
                                        : null,
                                    icon: const Icon(Icons.check),
                                    label: Text(l10n.intakeTaken),
                                  ),
                                  OutlinedButton(
                                    key: Key(
                                      'medication-slot-missed-${medication.id}-${slot.id}',
                                    ),
                                    onPressed:
                                        medication.isActiveOn(now) &&
                                            slot.isDueOnLocalDay(now, now) &&
                                            !_isIntakeActionInFlight(
                                              medication,
                                              slot,
                                            )
                                        ? () => _recordIntakeWithUndo(
                                            medication,
                                            slot,
                                            IntakeStatus.missed,
                                          )
                                        : null,
                                    child: Text(l10n.intakeMissed),
                                  ),
                                ],
                              ),
                              if (medication.isActiveOn(now) &&
                                  !slot.isDueOnLocalDay(now, now)) ...[
                                const SizedBox(height: 4),
                                Text(
                                  l10n.medicationIntakeAvailableAt(slot.label),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!medication.isArchived)
                            TextButton.icon(
                              key: Key('medication-edit-${medication.id}'),
                              onPressed: () =>
                                  openPlanDialog(initialMedication: medication),
                              icon: const Icon(Icons.edit_outlined),
                              label: Text(l10n.editMedicationPlan),
                            ),
                          if (medication.isArchived)
                            Tooltip(
                              message: l10n.startNewPlanFromThisPlanDetail,
                              child: TextButton.icon(
                                key: Key(
                                  'medication-start-new-from-${medication.id}',
                                ),
                                onPressed: () => openPlanDialog(
                                  draftFromMedication: medication,
                                ),
                                icon: const Icon(Icons.content_copy_outlined),
                                label: Text(l10n.startNewPlanFromThisPlan),
                              ),
                            ),
                          TextButton.icon(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  AddObservationDialog(medication: medication),
                            ),
                            icon: const Icon(Icons.add_comment_outlined),
                            label: Text(l10n.medicationWellbeing),
                          ),
                          PopupMenuButton<_MedicationPlanAction>(
                            key: Key('medication-manage-${medication.id}'),
                            tooltip: l10n.medicationPlanActions,
                            onSelected: (action) {
                              switch (action) {
                                case _MedicationPlanAction.archive:
                                  unawaited(
                                    _confirmArchive(context, ref, medication),
                                  );
                                  return;
                                case _MedicationPlanAction.delete:
                                  unawaited(
                                    _confirmPermanentDelete(
                                      context,
                                      ref,
                                      medication,
                                    ),
                                  );
                                  return;
                              }
                            },
                            itemBuilder: (menuContext) {
                              final colorScheme = Theme.of(
                                menuContext,
                              ).colorScheme;
                              return [
                                if (!medication.isArchived)
                                  PopupMenuItem(
                                    key: Key(
                                      'medication-archive-${medication.id}',
                                    ),
                                    value: _MedicationPlanAction.archive,
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.archive_outlined,
                                      ),
                                      title: Text(l10n.archiveMedicationPlan),
                                    ),
                                  ),
                                PopupMenuItem(
                                  value: _MedicationPlanAction.delete,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      Icons.delete_forever_outlined,
                                      color: colorScheme.error,
                                    ),
                                    title: Text(
                                      l10n.permanentlyDeleteMedicationPlan,
                                      style: TextStyle(
                                        color: colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ),
                              ];
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.missedMedicationSafetyNote,
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  bool _isIntakeActionInFlight(
    Medication medication,
    MedicationScheduleSlot slot,
  ) => _intakeActionsInFlight.contains(_intakeActionKey(medication, slot));

  Future<void> _recordIntakeWithUndo(
    Medication medication,
    MedicationScheduleSlot slot,
    IntakeStatus status,
  ) async {
    final actionKey = _intakeActionKey(medication, slot);
    if (!_intakeActionsInFlight.add(actionKey)) return;
    setState(() {});
    final l10n = AppLocalizations.of(context)!;
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final receipt = await controller.recordIntake(
        medication,
        status,
        slot: slot,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.medicationIntakeRecorded(_intakeActionLabel(l10n, status)),
          ),
          duration: _intakeUndoDuration,
          action: SnackBarAction(
            label: l10n.medicationIntakeUndo,
            // The app-shell messenger can keep this action visible after this
            // tab is replaced. Keep the write controller with the receipt so
            // Undo remains useful without accessing a disposed widget state.
            onPressed: () => unawaited(_restoreIntake(receipt, controller)),
          ),
        ),
      );
    } on MedicationIntakeNotDueYet {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.medicationIntakeNotDueYet)));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.medicationIntakeSaveFailed)),
        );
      }
    } finally {
      _intakeActionsInFlight.remove(actionKey);
      if (mounted) setState(() {});
    }
  }

  Future<void> _restoreIntake(
    MedicationIntakeReceipt receipt,
    CarePilotController controller,
  ) async {
    final actionKey = _intakeActionKey(receipt.medication, receipt.slot);
    if (!_intakeActionsInFlight.add(actionKey)) return;
    if (mounted) setState(() {});
    try {
      await controller.restoreIntake(receipt);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            receipt.restoresPreviousStatus
                ? l10n.medicationIntakeRestored
                : l10n.medicationIntakeRemoved,
          ),
        ),
      );
    } on Object {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.medicationIntakeUndoFailed)),
        );
      }
    } finally {
      _intakeActionsInFlight.remove(actionKey);
      if (mounted) setState(() {});
    }
  }

  ({String medicationId, String slotId}) _intakeActionKey(
    Medication medication,
    MedicationScheduleSlot slot,
  ) => (medicationId: medication.id, slotId: slot.id);

  static String _intakeActionLabel(
    AppLocalizations l10n,
    IntakeStatus status,
  ) => switch (status) {
    IntakeStatus.taken => l10n.intakeTaken,
    IntakeStatus.missed => l10n.intakeMissed,
    IntakeStatus.unknown => l10n.intakeStatusUnknown,
  };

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

  static String _status(AppLocalizations l10n, IntakeStatus? status) =>
      switch (status) {
        IntakeStatus.taken => l10n.intakeStatusTaken,
        IntakeStatus.missed => l10n.intakeStatusMissed,
        IntakeStatus.unknown => l10n.intakeStatusUnknown,
        null => l10n.intakeStatusOpen,
      };

  static IntakeStatus? _slotStatus(
    AppSnapshot snapshot,
    Medication medication,
    MedicationScheduleSlot slot,
  ) =>
      snapshot.intakeStatusBySlot[medication.id]?[slot.id] ??
      (medication.scheduleSlots == null
          ? snapshot.intakeStatus[medication.id]
          : null);

  static bool _allSlotsTaken(AppSnapshot snapshot, Medication medication) {
    final slots = medication.dailyScheduleSlots;
    return slots.isNotEmpty &&
        slots.every(
          (slot) =>
              _slotStatus(snapshot, medication, slot) == IntakeStatus.taken,
        );
  }

  static IntakeStatus? _planStatus(
    AppSnapshot snapshot,
    Medication medication,
  ) {
    final statuses = [
      for (final slot in medication.dailyScheduleSlots)
        _slotStatus(snapshot, medication, slot),
    ];
    if (statuses.isNotEmpty &&
        statuses.every((status) => status == IntakeStatus.taken)) {
      return IntakeStatus.taken;
    }
    if (statuses.every((status) => status != null) &&
        statuses.any((status) => status == IntakeStatus.missed)) {
      return IntakeStatus.missed;
    }
    return null;
  }

  static bool _startsLater(Medication medication, DateTime day) {
    final start = medication.startDate;
    if (start == null) return false;
    return DateTime(
      day.year,
      day.month,
      day.day,
    ).isBefore(DateTime(start.year, start.month, start.day));
  }

  static String _inactivePlanTitle(
    AppLocalizations l10n,
    Medication medication,
    DateTime day,
  ) {
    final dateFormat = DateFormat.yMd(l10n.localeName);
    final archivedAt = medication.archivedAt;
    if (archivedAt != null) {
      return l10n.medicationPlanArchivedOn(dateFormat.format(archivedAt));
    }
    if (_startsLater(medication, day)) {
      return l10n.medicationPlanStartsOn(
        dateFormat.format(medication.startDate!),
      );
    }
    return l10n.medicationPlanEndedOn(dateFormat.format(medication.endDate!));
  }

  Future<void> _confirmArchive(
    BuildContext context,
    WidgetRef ref,
    Medication medication,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.archiveMedicationPlanQuestion),
        content: Text(l10n.archiveMedicationPlanDetail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.archiveMedicationPlan),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(carePilotControllerProvider.notifier)
          .archiveMedication(medication);
    }
  }

  Future<void> _confirmPermanentDelete(
    BuildContext context,
    WidgetRef ref,
    Medication medication,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.permanentlyDeleteMedicationPlanQuestion),
        content: Text(l10n.permanentlyDeleteMedicationPlanDetail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deletePermanently),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(carePilotControllerProvider.notifier)
          .permanentlyDeleteMedication(medication);
    }
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) =>
      Text(title, style: Theme.of(context).textTheme.titleLarge);
}

class _MedicationSupplyTile extends StatelessWidget {
  const _MedicationSupplyTile({required this.estimate});

  final MedicationSupplyEstimate? estimate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localEstimate = estimate;
    if (localEstimate == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.inventory_2_outlined),
        title: Text(l10n.medicationSupplyNotSet),
        subtitle: Text(l10n.medicationSupplyNotSetDetail),
      );
    }
    final statusText = switch (localEstimate.status) {
      MedicationSupplyStatus.tracking => null,
      MedicationSupplyStatus.localThresholdReached =>
        l10n.medicationSupplyLocalThresholdReached(
          localEstimate.snapshot.reorderAtQuantity!,
        ),
      MedicationSupplyStatus.depleted => l10n.medicationSupplyDepleted,
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.inventory_2_outlined),
      title: Text(
        l10n.medicationSupplyEstimatedRemaining(
          localEstimate.remainingQuantity,
        ),
      ),
      subtitle: Text(
        [
          l10n.medicationSupplyTakenSinceCount(
            localEstimate.recordedTakenIntakes,
          ),
          localEstimate.estimatedCompletePlanDays > 0
              ? l10n.medicationSupplyCompletePlanDays(
                  localEstimate.estimatedCompletePlanDays,
                )
              : l10n.medicationSupplyFewerThanOneCompletePlanDay,
          ?statusText,
        ].join(' · '),
      ),
    );
  }
}

class _MedicationListDashboard extends StatelessWidget {
  const _MedicationListDashboard({required this.dashboard});

  final PolypharmacyDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: ExpansionTile(
        title: Text(l10n.polypharmacyDashboardTitle),
        subtitle: Text(
          dashboard.isEmpty
              ? l10n.polypharmacyDashboardEmpty
              : '${l10n.polypharmacyActivePlans(dashboard.activeMedicationCount)} · '
                    '${l10n.polypharmacyActiveIngredientEntries(dashboard.activeIngredientEntryCount)}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(l10n.polypharmacyDashboardBoundary),
          ),
          if (!dashboard.isEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text(
                    l10n.polypharmacyActivePlans(
                      dashboard.activeMedicationCount,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    l10n.polypharmacyActiveIngredientEntries(
                      dashboard.activeIngredientEntryCount,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    l10n.polypharmacyUniqueIngredientNames(
                      dashboard.uniqueActiveIngredientCount,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.polypharmacyByPrescriber,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 4),
            ...dashboard.prescriberGroups.map(
              (group) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.account_tree_outlined),
                title: Text(
                  group.prescriber ?? l10n.polypharmacyPrescriberUndocumented,
                ),
                subtitle: Text(
                  group.medications
                      .map((medication) => medication.name.trim())
                      .join(', '),
                ),
              ),
            ),
            if (dashboard.observations.isNotEmpty) ...[
              const Divider(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.polypharmacyReconciliationList,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 4),
              ...dashboard.observations.map(
                (observation) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.fact_check_outlined),
                  title: Text(_observationDescription(l10n, observation)),
                ),
              ),
            ],
            if (dashboard.reviewQuestions.isNotEmpty) ...[
              const Divider(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.polypharmacyReviewQuestions,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 4),
              ...dashboard.reviewQuestions.map(
                (question) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.forum_outlined),
                  title: Text(_reviewQuestion(l10n, question)),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  static String _observationDescription(
    AppLocalizations l10n,
    MedicationListObservation observation,
  ) => switch (observation.kind) {
    MedicationListObservationKind.duplicateIngredient =>
      l10n.polypharmacyDuplicateIngredient(
        observation.subject,
        _shortList(l10n, observation.medicationNames),
      ),
    MedicationListObservationKind.sharedClass => l10n.polypharmacySharedClass(
      observation.subject,
      _shortList(l10n, observation.ingredientNames),
    ),
  };

  static String _shortList(AppLocalizations l10n, List<String> values) {
    const maximumNames = 3;
    if (values.length <= maximumNames) return values.join(', ');
    return l10n.polypharmacyListAndMore(
      values.take(maximumNames).join(', '),
      values.length - maximumNames,
    );
  }

  static String _reviewQuestion(
    AppLocalizations l10n,
    String question,
  ) => switch (question) {
    'Ist meine aktuelle Medikamentenliste vollständig und aktuell dokumentiert?' =>
      l10n.polypharmacyQuestionCurrentList,
    'Können wir die Einträge aus verschiedenen verordnenden Stellen gemeinsam abgleichen?' =>
      l10n.polypharmacyQuestionMultiplePrescribers,
    'Bei welchen Einträgen sollte ich die verordnende Stelle noch ergänzen?' =>
      l10n.polypharmacyQuestionMissingPrescriber,
    'Können wir die mehrfach dokumentierten Wirkstoffnamen auf meiner Liste gemeinsam abgleichen?' =>
      l10n.polypharmacyQuestionDuplicateIngredients,
    'Können wir die dokumentierten Kategorien auf meiner Liste gemeinsam durchgehen?' =>
      l10n.polypharmacyQuestionSharedClasses,
    _ => question,
  };
}
