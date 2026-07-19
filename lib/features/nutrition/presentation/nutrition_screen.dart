import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import 'add_meal_dialog.dart';
import 'food_display_name.dart';
import 'nutrition_tools_screen.dart';

class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final profile = snapshot.profile!;
      final macroTargets = profile.macroTargetsFor(snapshot.nutritionDayType);
      final calorieTarget = profile.calorieTargetFor(snapshot.nutritionDayType);
      final proteinTarget =
          macroTargets?.proteinG ??
          profile.proteinTargetFor(snapshot.nutritionDayType);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (profile.caloriesVisible) ...[
            _DayTypePicker(selected: snapshot.nutritionDayType),
            const SizedBox(height: 10),
          ],
          _NutrientProgress(
            label: 'Protein',
            value: snapshot.nutrition.proteinG,
            target: proteinTarget,
            unit: 'g',
          ),
          if (macroTargets != null) ...[
            const SizedBox(height: 10),
            _NutrientProgress(
              label: 'Kohlenhydrate',
              value: snapshot.nutrition.carbsG,
              target: macroTargets.carbsG,
              unit: 'g',
            ),
            const SizedBox(height: 10),
            _NutrientProgress(
              label: 'Fett',
              value: snapshot.nutrition.fatG,
              target: macroTargets.fatG,
              unit: 'g',
            ),
          ],
          const SizedBox(height: 10),
          _NutrientProgress(
            label: 'Ballaststoffe',
            value: snapshot.nutrition.fiberG,
            target: profile.fiberTarget,
            unit: 'g',
          ),
          if (profile.caloriesVisible) ...[
            const SizedBox(height: 10),
            _NutrientProgress(
              label: 'Energie',
              value: snapshot.nutrition.energyKcal,
              target: calorieTarget,
              unit: 'kcal',
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Planung',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NutritionToolsScreen(),
                  ),
                ),
                icon: const Icon(Icons.kitchen_outlined),
                label: const Text('Rezepte & Vorrat'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              title: const Text('Mikronährstoffe über 14 Tage'),
              subtitle: Text(
                snapshot.fortnightNutrition.micronutrients.isEmpty
                    ? 'Noch keine bestätigten Mikronährstoffdaten'
                    : '${snapshot.fortnightNutrition.micronutrients.length} Nährstoffe mit Quellenwerten',
              ),
              children: snapshot.fortnightNutrition.micronutrients.isEmpty
                  ? const [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          'Fehlende Etikettwerte werden nicht als null angenommen. Erfasse Herstellerwerte, bevor ein Trend angezeigt wird.',
                        ),
                      ),
                    ]
                  : [
                      for (final entry
                          in snapshot.fortnightNutrition.micronutrients.entries)
                        ListTile(
                          title: Text(entry.key.label),
                          trailing: Text(
                            '${(entry.value / 14).toStringAsFixed(1)} ${entry.key.unit}/Tag',
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          'Dies ist ein Quellenmittelwert, keine Diagnose. Ohne persönliche fachliche Zielwerte wird kein Mangel behauptet.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Heutige Mahlzeiten',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Nicht vorhandene Mahlzeiten von gestern übernehmen',
                onPressed: () => _copyYesterday(context, ref),
                icon: const Icon(Icons.content_copy_outlined),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AddMealDialog(
                    foods: snapshot.foods,
                    foodSearchResults: snapshot.foodSearchResults,
                    favoriteFoodIds: snapshot.favoriteFoodIds,
                    recentFoods: snapshot.recentFoods,
                    recentFoodSearchResults: snapshot.recentFoodSearchResults,
                    localFoodSearchResults: ref
                        .read(carePilotControllerProvider.notifier)
                        .searchFoodResults,
                  ),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Erfassen'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (snapshot.meals.isEmpty)
            const _EmptyCard(text: 'Noch keine bestätigte Mahlzeit erfasst.')
          else
            ..._groupedMeals(context, ref, snapshot.meals),
        ],
      );
    },
  );

  String _confidence(String value) => switch (value) {
    'manufacturer' => 'Etikett',
    'verified' => 'Verifiziert',
    'community' => 'Community',
    'estimated' => 'Geschätzt',
    _ => 'Allgemein',
  };

  List<Widget> _groupedMeals(
    BuildContext context,
    WidgetRef ref,
    List<Meal> meals,
  ) {
    final result = <Widget>[];
    final slots = <MealSlot?>[...MealSlot.values, null];
    for (final slot in slots) {
      final grouped = meals.where((meal) => meal.slot == slot).toList();
      if (grouped.isEmpty) continue;
      result.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(
            _slotLabel(slot),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      );
      result.addAll(
        grouped.map(
          (meal) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ExpansionTile(
                title: Text(
                  meal.label ??
                      meal.items
                          .map((item) => localizedFoodName(context, item.food))
                          .join(', '),
                ),
                subtitle: Text(DateFormat.Hm().format(meal.eatenAt)),
                children: meal.items
                    .map<Widget>(
                      (item) => ListTile(
                        title: Text(localizedFoodName(context, item.food)),
                        subtitle: Text(
                          '${item.grams.round()} g · Quelle: ${item.food.source}',
                        ),
                        trailing: Chip(
                          label: Text(_confidence(item.food.confidence.name)),
                        ),
                      ),
                    )
                    .followedBy([
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: TextButton.icon(
                            onPressed: () => _confirmDelete(context, ref, meal),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Mahlzeit löschen'),
                          ),
                        ),
                      ),
                    ])
                    .toList(),
              ),
            ),
          ),
        ),
      );
    }
    return result;
  }

  String _slotLabel(MealSlot? slot) => switch (slot) {
    MealSlot.breakfast => 'Frühstück',
    MealSlot.lunch => 'Mittagessen',
    MealSlot.dinner => 'Abendessen',
    MealSlot.snacks => 'Snacks',
    MealSlot.other => 'Sonstiges',
    null => 'Ohne Slot',
  };

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Meal meal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mahlzeit löschen?'),
        content: const Text(
          'Der Eintrag wird entfernt und Tages- sowie Wochenwerte werden neu berechnet.',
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
      await ref.read(carePilotControllerProvider.notifier).deleteMeal(meal);
    }
  }

  Future<void> _copyYesterday(BuildContext context, WidgetRef ref) async {
    try {
      final l10n = AppLocalizations.of(context)!;
      final controller = ref.read(carePilotControllerProvider.notifier);
      var copied = 0;
      final saved = await saveMealEntryWithCurrentReview(
        context,
        loadReview: controller.reviewYesterdayMealsForCopy,
        persist: (acknowledgement) async {
          copied = await controller.copyYesterdayMeals(
            acknowledgement: acknowledgement,
          );
        },
        reviewScopeDescription: l10n.mealEntryCopyYesterdayScopeDescription,
      );
      if (!saved) return;
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copied == 0
                ? 'Keine neuen Mahlzeiten von gestern gefunden.'
                : '$copied Mahlzeit${copied == 1 ? '' : 'en'} von gestern übernommen.',
          ),
        ),
      );
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mahlzeiten konnten nicht übernommen werden.'),
          ),
        );
      }
    }
  }
}

class _DayTypePicker extends ConsumerWidget {
  const _DayTypePicker({required this.selected});

  final NutritionDayType selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Heutige Energieansicht',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SegmentedButton<NutritionDayType>(
            segments: const [
              ButtonSegment(
                value: NutritionDayType.regular,
                label: Text('Basis'),
              ),
              ButtonSegment(
                value: NutritionDayType.training,
                label: Text('Training'),
              ),
              ButtonSegment(value: NutritionDayType.rest, label: Text('Ruhe')),
            ],
            selected: {selected},
            onSelectionChanged: (values) => ref
                .read(carePilotControllerProvider.notifier)
                .setNutritionDayType(values.first),
          ),
          const SizedBox(height: 6),
          const Text(
            'Gilt nur für heute und ändert weder deine Mahlzeiten noch deinen Grundwert.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _NutrientProgress extends StatelessWidget {
  const _NutrientProgress({
    required this.label,
    required this.value,
    required this.target,
    required this.unit,
  });

  final String label;
  final double value;
  final double target;
  final String unit;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text('${value.round()} / ${target.round()} $unit'),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: (value / target).clamp(0, 1),
            minHeight: 10,
            borderRadius: BorderRadius.circular(10),
          ),
        ],
      ),
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: Text(text)),
    ),
  );
}
