import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/label_completeness.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../cycle/presentation/cycle_tracking_screen.dart';
import '../../medication/presentation/add_medication_dialog.dart';
import '../../nutrition/presentation/add_meal_dialog.dart';
import '../../nutrition/presentation/barcode_scanner_screen.dart';
import '../../nutrition/presentation/live_label_ocr_scanner_screen.dart';
import '../../nutrition/presentation/photo_capture_screen.dart';

/// The opening surface is deliberately limited to actions someone can finish
/// now. Planning, workouts, reports, and settings stay in their own areas.
class QuickStartScreen extends ConsumerWidget {
  const QuickStartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      final activeMedications = snapshot.medications
          .where((medication) => medication.isActiveOn(DateTime.now()))
          .toList(growable: false);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            l10n.quickStartTitle,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(l10n.quickStartSubtitle),
          const SizedBox(height: 12),
          _IngredientScanCard(
            onPressed: () => _openIngredientScan(context, snapshot.profile!),
          ),
          const SizedBox(height: 12),
          _QuickActionCard(
            icon: Icons.restaurant_outlined,
            title: l10n.quickStartFoodTitle,
            subtitle: l10n.quickStartFoodSubtitle,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _openBarcode(context, ref, snapshot),
                  icon: const Icon(Icons.qr_code_scanner_outlined),
                  label: Text(l10n.quickStartBarcode),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _openMealEditor(context, ref, snapshot),
                  icon: const Icon(Icons.search_outlined),
                  label: Text(l10n.quickStartText),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _openPhoto(context, ref, snapshot),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(l10n.quickStartPhoto),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _QuickActionCard(
            icon: Icons.water_drop_outlined,
            title: l10n.quickStartWaterTitle,
            subtitle: l10n.quickStartWaterSubtitle,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final amount in const [150, 250, 500])
                  OutlinedButton(
                    onPressed: () => _addWater(context, ref, amount),
                    child: Text(l10n.quickStartWaterAmount(amount)),
                  ),
              ],
            ),
          ),
          if (snapshot.cycleTrackingEnabled) ...[
            const SizedBox(height: 12),
            _QuickActionCard(
              icon: Icons.calendar_month_outlined,
              title: l10n.quickStartCycleTitle,
              subtitle: l10n.quickStartCycleSubtitle,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const CycleTrackingScreen(),
                  ),
                ),
                icon: const Icon(Icons.edit_calendar_outlined),
                label: Text(l10n.quickStartCycleAction),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _QuickActionCard(
            icon: Icons.medication_outlined,
            title: l10n.quickStartMedicationTitle,
            subtitle: activeMedications.isEmpty
                ? l10n.quickStartMedicationEmpty
                : l10n.quickStartMedicationSubtitle,
            child: OutlinedButton.icon(
              onPressed: activeMedications.isEmpty
                  ? () => showDialog<void>(
                      context: context,
                      builder: (_) => const AddMedicationDialog(),
                    )
                  : () =>
                        _showMedicationActions(context, ref, activeMedications),
              icon: Icon(
                activeMedications.isEmpty
                    ? Icons.add
                    : Icons.check_circle_outline,
              ),
              label: Text(
                activeMedications.isEmpty
                    ? l10n.addMedication
                    : l10n.quickStartMedicationAction,
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _openIngredientScan(
    BuildContext context,
    UserProfile profile,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LiveLabelOcrScannerScreen(
          safetyEvaluator: (text, proof) {
            final assessment = const FoodSafetyScreening().assessLabelText(
              text,
              profile,
              liveOcrProof: proof,
            );
            return LiveLabelScanSafety(
              verdict: switch (assessment.verdict) {
                ShoppingVerdict.conflict => LiveLabelScanSafetyVerdict.conflict,
                ShoppingVerdict.noListedAllergens =>
                  LiveLabelScanSafetyVerdict.noListedAllergens,
                ShoppingVerdict.notConfigured =>
                  LiveLabelScanSafetyVerdict.notConfigured,
                ShoppingVerdict.unclear => LiveLabelScanSafetyVerdict.unclear,
              },
              matchedTerms: assessment.matchedTerms,
              hasPotentialMatch: assessment.incompletenessReasons.contains(
                LabelCompletenessReason.ambiguousOcrAllergenTerm,
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openBarcode(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot,
  ) async {
    final food = await Navigator.of(context).push<Food>(
      MaterialPageRoute(
        builder: (_) =>
            const BarcodeScannerScreen(flow: BarcodeScannerFlow.mealLogging),
      ),
    );
    if (!context.mounted || food == null) return;
    await _openMealEditor(context, ref, snapshot, initialFood: food);
  }

  Future<void> _openPhoto(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot,
  ) async {
    final items = await Navigator.of(context).push<List<MealItem>>(
      MaterialPageRoute(
        builder: (_) => PhotoCaptureScreen(
          foods: snapshot.foods,
          foodSearchResults: snapshot.foodSearchResults,
          favoriteFoodIds: snapshot.favoriteFoodIds,
          recentFoods: snapshot.recentFoods,
          recentFoodSearchResults: snapshot.recentFoodSearchResults,
          frequentFoodSearchResults: snapshot.frequentFoodSearchResults,
          recentMealSuggestions: snapshot.recentMealSuggestions,
        ),
      ),
    );
    if (!context.mounted || items == null) return;
    // Keep each immutable item, including an unconfirmed photo fallback,
    // intact for AddMealDialog's amount-confirmation safeguard.
    final initialItems = List<MealItem>.unmodifiable(items);
    await _openMealEditor(context, ref, snapshot, initialItems: initialItems);
  }

  Future<void> _openMealEditor(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot, {
    Food? initialFood,
    List<MealItem> initialItems = const [],
  }) => showDialog<void>(
    context: context,
    builder: (_) => AddMealDialog(
      foods: initialFood == null
          ? snapshot.foods
          : [...snapshot.foods, initialFood],
      foodSearchResults: snapshot.foodSearchResults,
      favoriteFoodIds: snapshot.favoriteFoodIds,
      recentFoods: snapshot.recentFoods,
      recentFoodSearchResults: snapshot.recentFoodSearchResults,
      frequentFoodSearchResults: snapshot.frequentFoodSearchResults,
      recentMealSuggestions: snapshot.recentMealSuggestions,
      initialFood: initialFood,
      initialItems: initialItems,
      localFoodSearchResults: ref
          .read(carePilotControllerProvider.notifier)
          .searchFoodResults,
    ),
  );

  Future<void> _addWater(
    BuildContext context,
    WidgetRef ref,
    int amount,
  ) async {
    try {
      await ref.read(carePilotControllerProvider.notifier).addWater(amount);
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.todayWaterSaveFailed),
          ),
        );
      }
    }
  }

  Future<void> _showMedicationActions(
    BuildContext context,
    WidgetRef ref,
    List<Medication> medications,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext)!;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                l10n.quickStartMedicationSheetTitle,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              for (final medication in medications)
                _MedicationActionRow(medication: medication),
            ],
          ),
        );
      },
    );
  }
}

class _IngredientScanCard extends StatelessWidget {
  const _IngredientScanCard({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 104,
        contentPadding: const EdgeInsets.all(16),
        textColor: colors.onPrimaryContainer,
        iconColor: colors.onPrimaryContainer,
        leading: CircleAvatar(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          child: const Icon(Icons.document_scanner_outlined),
        ),
        title: Text(
          l10n.quickStartScanTitle,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(l10n.quickStartScanSubtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onPressed,
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(child: Icon(icon)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

class _MedicationActionRow extends ConsumerWidget {
  const _MedicationActionRow({required this.medication});

  final Medication medication;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final slots = medication.dailyScheduleSlots;
    final hasOneSlot = slots.length == 1;
    final unavailableSlots = [
      for (final slot in slots)
        if (!slot.isDueOnLocalDay(now, now)) slot,
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        medication.isSupplement
            ? Icons.spa_outlined
            : Icons.medication_outlined,
      ),
      title: Text(medication.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(hasOneSlot ? slots.single.label : medication.scheduleLabel),
          if (!hasOneSlot) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final slot in slots)
                  OutlinedButton(
                    onPressed: slot.isDueOnLocalDay(now, now)
                        ? () => _record(context, ref, slot)
                        : null,
                    child: Text('${slot.label} · ${l10n.intakeTaken}'),
                  ),
              ],
            ),
          ],
          for (final slot in unavailableSlots) ...[
            const SizedBox(height: 4),
            Text(
              l10n.medicationIntakeAvailableAt(slot.label),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
      trailing: hasOneSlot
          ? FilledButton(
              onPressed: slots.single.isDueOnLocalDay(now, now)
                  ? () => _record(context, ref, slots.single)
                  : null,
              child: Text(l10n.intakeTaken),
            )
          : null,
    );
  }

  Future<void> _record(
    BuildContext context,
    WidgetRef ref,
    MedicationScheduleSlot slot,
  ) async {
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .recordIntake(medication, IntakeStatus.taken, slot: slot);
      if (context.mounted) Navigator.pop(context);
    } on MedicationIntakeNotDueYet {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.medicationIntakeNotDueYet,
            ),
          ),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.medicationIntakeSaveFailed,
            ),
          ),
        );
      }
    }
  }
}
