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
      final l10n = AppLocalizations.of(context)!;
      final micronutrientFormatter = NumberFormat('0.0', l10n.localeName);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (profile.caloriesVisible) ...[
            _DayTypePicker(selected: snapshot.nutritionDayType),
            const SizedBox(height: 10),
          ],
          _NutrientProgress(
            label: l10n.trendProtein,
            value: snapshot.nutrition.proteinG,
            target: proteinTarget,
            unit: 'g',
          ),
          if (macroTargets != null) ...[
            const SizedBox(height: 10),
            _NutrientProgress(
              label: l10n.nutritionNutrientCarbohydrates,
              value: snapshot.nutrition.carbsG,
              target: macroTargets.carbsG,
              unit: 'g',
            ),
            const SizedBox(height: 10),
            _NutrientProgress(
              label: l10n.nutritionNutrientFat,
              value: snapshot.nutrition.fatG,
              target: macroTargets.fatG,
              unit: 'g',
            ),
          ],
          const SizedBox(height: 10),
          _NutrientProgress(
            label: l10n.trendFiber,
            value: snapshot.nutrition.fiberG,
            target: profile.fiberTarget,
            unit: 'g',
          ),
          if (profile.caloriesVisible) ...[
            const SizedBox(height: 10),
            _NutrientProgress(
              label: l10n.nutritionNutrientEnergy,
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
                  l10n.nutritionDiaryPlanning,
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
                label: Text(l10n.nutritionToolsTitle),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              title: Text(l10n.nutritionMicronutrientsFourteenDays),
              subtitle: Text(
                snapshot.fortnightNutrition.micronutrients.isEmpty
                    ? l10n.nutritionMicronutrientsNoConfirmedData
                    : l10n.nutritionMicronutrientsWithSourceValues(
                        snapshot.fortnightNutrition.micronutrients.length,
                      ),
              ),
              children: snapshot.fortnightNutrition.micronutrients.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          l10n.nutritionMicronutrientsMissingLabelValues,
                        ),
                      ),
                    ]
                  : [
                      for (final entry
                          in snapshot.fortnightNutrition.micronutrients.entries)
                        ListTile(
                          title: Text(_nutrientLabel(l10n, entry.key)),
                          trailing: Text(
                            l10n.nutritionMicronutrientDailyValue(
                              micronutrientFormatter.format(entry.value / 14),
                              entry.key.unit,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          l10n.nutritionMicronutrientSourceAverageNotice,
                          style: const TextStyle(fontSize: 12),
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
                  l10n.nutritionTodayMeals,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: l10n.nutritionCopyYesterdayTooltip,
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
                    frequentFoodSearchResults:
                        snapshot.frequentFoodSearchResults,
                    recentMealSuggestions: snapshot.recentMealSuggestions,
                    localFoodSearchResults: ref
                        .read(carePilotControllerProvider.notifier)
                        .searchFoodResults,
                  ),
                ),
                icon: const Icon(Icons.add),
                label: Text(l10n.nutritionToolsLog),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (snapshot.meals.isEmpty)
            _EmptyCard(text: l10n.nutritionNoConfirmedMeals)
          else
            ..._groupedMeals(context, ref, snapshot.meals),
        ],
      );
    },
  );

  String _confidence(AppLocalizations l10n, DataConfidence value) =>
      switch (value) {
        DataConfidence.manufacturer => l10n.manualFoodConfidenceManufacturer,
        DataConfidence.verified => l10n.manualFoodConfidenceVerified,
        DataConfidence.community => l10n.manualFoodConfidenceCommunity,
        DataConfidence.estimated => l10n.manualFoodConfidenceEstimated,
        DataConfidence.generic => l10n.manualFoodConfidenceGeneric,
      };

  String _nutrientLabel(AppLocalizations l10n, NutrientType nutrient) =>
      switch (nutrient) {
        NutrientType.calcium => l10n.manualFoodMicronutrientCalcium,
        NutrientType.magnesium => l10n.manualFoodMicronutrientMagnesium,
        NutrientType.iron => l10n.manualFoodMicronutrientIron,
        NutrientType.potassium => l10n.manualFoodMicronutrientPotassium,
        NutrientType.zinc => l10n.manualFoodMicronutrientZinc,
        NutrientType.sodium => l10n.manualFoodMicronutrientSodium,
        NutrientType.vitaminC => l10n.manualFoodMicronutrientVitaminC,
        NutrientType.vitaminD => l10n.manualFoodMicronutrientVitaminD,
        NutrientType.vitaminB12 => l10n.manualFoodMicronutrientVitaminB12,
        NutrientType.folate => l10n.manualFoodMicronutrientFolate,
        NutrientType.omega3 => l10n.manualFoodMicronutrientOmega3,
      };

  List<Widget> _groupedMeals(
    BuildContext context,
    WidgetRef ref,
    List<Meal> meals,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final result = <Widget>[];
    final slots = <MealSlot?>[...MealSlot.values, null];
    for (final slot in slots) {
      final grouped = meals.where((meal) => meal.slot == slot).toList();
      if (grouped.isEmpty) continue;
      result.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text(
            _slotLabel(l10n, slot),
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
                subtitle: Text(
                  DateFormat.Hm(
                    Localizations.localeOf(context).toLanguageTag(),
                  ).format(meal.eatenAt),
                ),
                children: meal.items
                    .map<Widget>(
                      (item) => ListTile(
                        title: Text(localizedFoodName(context, item.food)),
                        subtitle: Text(
                          l10n.nutritionMealItemDetails(
                            item.grams.round(),
                            item.food.source,
                          ),
                        ),
                        trailing: Chip(
                          label: Text(_confidence(l10n, item.food.confidence)),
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
                            label: Text(l10n.nutritionDeleteMeal),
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

  String _slotLabel(AppLocalizations l10n, MealSlot? slot) => switch (slot) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snacks => l10n.mealSlotSnacks,
    MealSlot.other => l10n.mealSlotOther,
    null => l10n.nutritionMealSlotUnassigned,
  };

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Meal meal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext)!;
        return AlertDialog(
          title: Text(l10n.nutritionDeleteMealQuestion),
          content: Text(l10n.nutritionDeleteMealDetails),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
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
                ? l10n.nutritionCopyYesterdayNoNewMeals
                : l10n.nutritionCopyYesterdaySuccess(copied),
          ),
        ),
      );
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.nutritionCopyYesterdayFailed,
            ),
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.nutritionDayTypeTitle,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<NutritionDayType>(
              segments: [
                ButtonSegment(
                  value: NutritionDayType.regular,
                  label: Text(l10n.nutritionDayTypeRegular),
                ),
                ButtonSegment(
                  value: NutritionDayType.training,
                  label: Text(l10n.nutritionDayTypeTraining),
                ),
                ButtonSegment(
                  value: NutritionDayType.rest,
                  label: Text(l10n.nutritionDayTypeRest),
                ),
              ],
              selected: {selected},
              onSelectionChanged: (values) => ref
                  .read(carePilotControllerProvider.notifier)
                  .setNutritionDayType(values.first),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.nutritionDayTypeExplanation,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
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
