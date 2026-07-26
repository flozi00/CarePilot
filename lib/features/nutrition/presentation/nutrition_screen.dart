import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/food_catalog_source.dart';
import '../../../core/domain/meal_suggestion_engine.dart';
import '../../../core/domain/models.dart';
import '../../../core/time/local_calendar.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import 'add_meal_dialog.dart';
import 'food_display_name.dart';
import 'nutrition_tools_screen.dart';
import 'quick_nutrition_dialog.dart';

final _minimumMealDiaryDay = DateTime(2000);

class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({this.now, super.key});

  /// Optional clock injection keeps calendar-boundary behavior deterministic.
  final DateTime Function()? now;

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  late DateTime _selectedMealDiaryDay;
  var _mealDiaryRefreshRevision = 0;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  DateTime get _today => localDayStart(_now.toLocal());

  DateTime _clampMealDiaryDay(DateTime day) {
    final localDay = localDayStart(day.toLocal());
    if (localDay.isBefore(_minimumMealDiaryDay)) {
      return _minimumMealDiaryDay;
    }
    if (localDay.isAfter(_today)) return _today;
    return localDay;
  }

  @override
  void initState() {
    super.initState();
    _selectedMealDiaryDay = _today;
  }

  @override
  Widget build(BuildContext context) => AsyncSnapshotView(
    builder: (context, snapshot) {
      final profile = snapshot.profile!;
      final macroTargets = profile.macroTargetsFor(snapshot.nutritionDayType);
      final calorieTarget = profile.calorieTargetFor(snapshot.nutritionDayType);
      final proteinTarget =
          macroTargets?.proteinG ??
          profile.proteinTargetFor(snapshot.nutritionDayType);
      final l10n = AppLocalizations.of(context)!;
      final micronutrientFormatter = NumberFormat('0.0', l10n.localeName);
      final suggestions = const MealSuggestionEngine().rank(
        profile: profile,
        nutrition: snapshot.nutrition,
        recipes: snapshot.recipes,
        pantry: snapshot.pantryItems,
        safetyAssessments: snapshot.safetyAssessments,
        dayType: snapshot.nutritionDayType,
      );
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _MealDiary(
            snapshot: snapshot,
            selectedDay: _selectedMealDiaryDay,
            refreshRevision: _mealDiaryRefreshRevision,
            now: () => _now,
            onSelectedDayChanged: (day) =>
                setState(() => _selectedMealDiaryDay = _clampMealDiaryDay(day)),
            groupedMeals: (meals) =>
                _groupedMeals(context, ref, snapshot, meals),
            copyYesterday: () => _copyYesterday(context, ref),
          ),
          const SizedBox(height: 20),
          if (profile.caloriesVisible) ...[
            _DayTypePicker(selected: snapshot.nutritionDayType),
            const SizedBox(height: 10),
          ],
          if (suggestions.isNotEmpty) ...[
            _MealSuggestionsCard(
              suggestions: suggestions,
              onOpenTools: () => Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => const NutritionToolsScreen()),
              ),
            ),
            const SizedBox(height: 16),
          ],
          _NutrientProgress(
            label: l10n.trendProtein,
            value: snapshot.nutrition.proteinG,
            target: proteinTarget,
            unit: 'g',
            dataIsComplete: snapshot.nutrition.hasCompleteProteinData,
            incompleteNotice: l10n.quickNutritionPartialDataNotice,
          ),
          if (macroTargets != null) ...[
            const SizedBox(height: 10),
            _NutrientProgress(
              label: l10n.nutritionNutrientCarbohydrates,
              value: snapshot.nutrition.carbsG,
              target: macroTargets.carbsG,
              unit: 'g',
              dataIsComplete: snapshot.nutrition.hasCompleteCarbsData,
              incompleteNotice: l10n.quickNutritionPartialDataNotice,
            ),
            const SizedBox(height: 10),
            _NutrientProgress(
              label: l10n.nutritionNutrientFat,
              value: snapshot.nutrition.fatG,
              target: macroTargets.fatG,
              unit: 'g',
              dataIsComplete: snapshot.nutrition.hasCompleteFatData,
              incompleteNotice: l10n.quickNutritionPartialDataNotice,
            ),
          ],
          const SizedBox(height: 10),
          _NutrientProgress(
            label: l10n.trendFiber,
            value: snapshot.nutrition.fiberG,
            target: profile.fiberTarget,
            unit: 'g',
            dataIsComplete: !snapshot.nutrition.hasIncompleteNutrientData,
            incompleteNotice: l10n.quickNutritionPartialDataNotice,
          ),
          if (profile.caloriesVisible) ...[
            const SizedBox(height: 10),
            _NutrientProgress(
              label: l10n.nutritionNutrientEnergy,
              value: snapshot.nutrition.energyKcal,
              target: calorieTarget,
              unit: 'kcal',
              dataIsComplete: snapshot.nutrition.hasCompleteEnergyKcalData,
              incompleteNotice: l10n.quickNutritionPartialDataNotice,
            ),
          ],
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final action = FilledButton.tonalIcon(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NutritionToolsScreen(),
                  ),
                ),
                icon: const Icon(Icons.kitchen_outlined),
                label: Text(l10n.nutritionToolsTitle),
              );
              final title = Text(
                l10n.nutritionDiaryPlanning,
                style: Theme.of(context).textTheme.titleLarge,
              );
              return constraints.maxWidth < 360
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        const SizedBox(height: 8),
                        Align(alignment: Alignment.centerRight, child: action),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: title),
                        action,
                      ],
                    );
            },
          ),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              title: Text(l10n.nutritionMicronutrientsFourteenDays),
              subtitle: Text(
                snapshot.fortnightNutrition.hasIncompleteNutrientData
                    ? l10n.quickNutritionPartialDataNotice
                    : snapshot.fortnightNutrition.micronutrients.isEmpty
                    ? l10n.nutritionMicronutrientsNoConfirmedData
                    : l10n.nutritionMicronutrientsWithSourceValues(
                        snapshot.fortnightNutrition.micronutrients.length,
                      ),
              ),
              children: snapshot.fortnightNutrition.hasIncompleteNutrientData
                  ? [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(l10n.quickNutritionPartialDataNotice),
                      ),
                    ]
                  : snapshot.fortnightNutrition.micronutrients.isEmpty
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
    AppSnapshot snapshot,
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
            child: meal.isQuickNutrition
                ? _quickNutritionCard(context, ref, meal)
                : _itemizedMealCard(context, ref, snapshot, meal),
          ),
        ),
      );
    }
    return result;
  }

  Widget _itemizedMealCard(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot,
    Meal meal,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: ExpansionTile(
        title: Text(
          meal.label ??
              meal.items
                  .map((item) => localizedFoodName(context, item.food))
                  .join(', '),
        ),
        subtitle: Text(_mealTimeLabel(context, meal)),
        children: meal.items
            .map<Widget>(
              (item) => ListTile(
                title: Text(localizedFoodName(context, item.food)),
                subtitle: Text(
                  l10n.nutritionMealItemDetails(
                    item.grams.round(),
                    FoodCatalogSources.publicLabel(item.food.source),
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
                  child: Wrap(
                    spacing: 4,
                    children: [
                      TextButton.icon(
                        key: Key('meal-edit-${meal.id}'),
                        onPressed: () =>
                            _editMeal(context, ref, snapshot, meal),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(l10n.mealEditAction),
                      ),
                      TextButton.icon(
                        onPressed: () => _confirmDelete(context, ref, meal),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(l10n.nutritionDeleteMeal),
                      ),
                    ],
                  ),
                ),
              ),
            ])
            .toList(),
      ),
    );
  }

  Widget _quickNutritionCard(BuildContext context, WidgetRef ref, Meal meal) {
    final entry = meal.quickNutrition;
    if (entry == null) {
      // [Meal.isQuickNutrition] normally makes this unreachable. Hide an
      // malformed in-memory row rather than rendering it as a food meal.
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    return Card(
      key: Key('quick-nutrition-entry-${meal.id}'),
      child: ExpansionTile(
        title: Text(
          meal.label ?? l10n.nutritionDiaryQuickNutritionRecordedTotal,
        ),
        subtitle: Text(
          '${_mealTimeLabel(context, meal)} · '
          '${l10n.todayQuickNutritionRecordedTotal}',
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.quickNutritionUnknownDataNotice,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.quickNutritionPartialDataNotice,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          if (entry.energyKcal != null)
            _quickNutritionValueTile(
              l10n.quickNutritionEnergyLabel,
              _formattedQuickNutritionValue(context, entry.energyKcal!, 'kcal'),
            ),
          if (entry.proteinG != null)
            _quickNutritionValueTile(
              l10n.quickNutritionProteinLabel,
              _formattedQuickNutritionValue(context, entry.proteinG!, 'g'),
            ),
          if (entry.carbsG != null)
            _quickNutritionValueTile(
              l10n.quickNutritionCarbsLabel,
              _formattedQuickNutritionValue(context, entry.carbsG!, 'g'),
            ),
          if (entry.fatG != null)
            _quickNutritionValueTile(
              l10n.quickNutritionFatLabel,
              _formattedQuickNutritionValue(context, entry.fatG!, 'g'),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Wrap(
                spacing: 4,
                children: [
                  TextButton.icon(
                    key: Key('quick-nutrition-edit-${meal.id}'),
                    onPressed: () => _editQuickNutrition(context, meal),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(l10n.mealEditAction),
                  ),
                  TextButton.icon(
                    key: Key('quick-nutrition-delete-${meal.id}'),
                    onPressed: () =>
                        _confirmDeleteQuickNutrition(context, ref, meal),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l10n.quickNutritionDeleteAction),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ListTile _quickNutritionValueTile(String label, String value) =>
      ListTile(dense: true, title: Text(label), trailing: Text(value));

  String _formattedQuickNutritionValue(
    BuildContext context,
    double value,
    String unit,
  ) =>
      '${NumberFormat.decimalPattern(Localizations.localeOf(context).toLanguageTag()).format(value)} $unit';

  String _mealTimeLabel(BuildContext context, Meal meal) => DateFormat.Hm(
    Localizations.localeOf(context).toLanguageTag(),
  ).format(meal.eatenAt);

  String _slotLabel(AppLocalizations l10n, MealSlot? slot) => switch (slot) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snacks => l10n.mealSlotSnacks,
    MealSlot.other => l10n.mealSlotOther,
    null => l10n.nutritionMealSlotUnassigned,
  };

  Future<void> _editMeal(
    BuildContext context,
    WidgetRef ref,
    AppSnapshot snapshot,
    Meal meal,
  ) => showDialog<void>(
    context: context,
    builder: (_) => AddMealDialog(
      foods: snapshot.foods,
      foodSearchResults: snapshot.foodSearchResults,
      favoriteFoodIds: snapshot.favoriteFoodIds,
      recentFoods: snapshot.recentFoods,
      recentFoodSearchResults: snapshot.recentFoodSearchResults,
      frequentFoodSearchResults: snapshot.frequentFoodSearchResults,
      mealToEdit: meal,
      localFoodSearchResults: ref
          .read(carePilotControllerProvider.notifier)
          .searchFoodResults,
    ),
  );

  Future<void> _editQuickNutrition(BuildContext context, Meal meal) =>
      showDialog<void>(
        context: context,
        builder: (_) => QuickNutritionDialog(mealToEdit: meal),
      );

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
      if (mounted) setState(() => _mealDiaryRefreshRevision++);
    }
  }

  Future<void> _confirmDeleteQuickNutrition(
    BuildContext context,
    WidgetRef ref,
    Meal meal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext)!;
        return AlertDialog(
          title: Text(l10n.quickNutritionDeleteQuestion),
          content: Text(l10n.quickNutritionDeleteDetails),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.quickNutritionDeleteAction),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref.read(carePilotControllerProvider.notifier).deleteMeal(meal);
      if (mounted) setState(() => _mealDiaryRefreshRevision++);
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

/// Keeps the main snapshot focused on today while making prior local calendar
/// days discoverable. Historical meals are always re-read through the
/// controller, so moving an edited meal to another day removes it here as
/// soon as the normal controller refresh completes.
class _MealDiary extends ConsumerStatefulWidget {
  const _MealDiary({
    required this.snapshot,
    required this.selectedDay,
    required this.refreshRevision,
    required this.now,
    required this.onSelectedDayChanged,
    required this.groupedMeals,
    required this.copyYesterday,
  });

  final AppSnapshot snapshot;
  final DateTime selectedDay;
  final int refreshRevision;
  final DateTime Function() now;
  final ValueChanged<DateTime> onSelectedDayChanged;
  final List<Widget> Function(List<Meal> meals) groupedMeals;
  final Future<void> Function() copyYesterday;

  @override
  ConsumerState<_MealDiary> createState() => _MealDiaryState();
}

class _MealDiaryState extends ConsumerState<_MealDiary> {
  late DateTime _selectedDay;
  Future<List<Meal>>? _historyMeals;
  var _historyRequest = 0;

  @override
  void initState() {
    super.initState();
    _selectedDay = _clampDay(widget.selectedDay);
    if (!_showsToday) {
      _historyRequest++;
      _historyMeals = ref
          .read(carePilotControllerProvider.notifier)
          .loadMealsForLocalDay(_selectedDay);
    }
  }

  @override
  void didUpdateWidget(covariant _MealDiary oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requestedDay = _clampDay(widget.selectedDay);
    if (!_sameLocalDay(requestedDay, _selectedDay)) {
      _selectedDay = requestedDay;
      _historyMeals = null;
      if (!_showsToday) _reloadSelectedDay();
      return;
    }
    // A saved edit/delete triggers the controller's usual refresh. Do not
    // copy history into AppSnapshot; just re-read the selected local day.
    if (!_showsToday &&
        (oldWidget.refreshRevision != widget.refreshRevision ||
            oldWidget.snapshot != widget.snapshot)) {
      _reloadSelectedDay();
    }
  }

  DateTime get _today => localDayStart(widget.now().toLocal());

  DateTime _clampDay(DateTime day) {
    final localDay = localDayStart(day.toLocal());
    if (localDay.isBefore(_minimumMealDiaryDay)) {
      return _minimumMealDiaryDay;
    }
    if (localDay.isAfter(_today)) return _today;
    return localDay;
  }

  bool get _showsToday => _sameLocalDay(_selectedDay, _today);

  bool _sameLocalDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  void _selectDay(DateTime day) {
    final selected = _clampDay(day);
    if (_sameLocalDay(selected, _selectedDay)) {
      return;
    }
    setState(() {
      _selectedDay = selected;
      _historyMeals = null;
    });
    widget.onSelectedDayChanged(selected);
    if (!_showsToday) _reloadSelectedDay();
  }

  void _reloadSelectedDay() {
    if (_showsToday) return;
    final request = ++_historyRequest;
    final day = _selectedDay;
    final history = ref
        .read(carePilotControllerProvider.notifier)
        .loadMealsForLocalDay(day);
    setState(() {
      // Replacing the Future and key avoids showing an obsolete date's meal
      // list while the selected local day is being re-read.
      _historyMeals = history;
      _historyRequest = request;
    });
  }

  Future<void> _pickDay() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: _minimumMealDiaryDay,
      lastDate: _today,
    );
    if (selected != null && mounted) _selectDay(selected);
  }

  DateTime? _initialEatenAtForNewEntry() {
    final now = widget.now().toLocal();
    return _showsToday
        ? null
        : DateTime(
            _selectedDay.year,
            _selectedDay.month,
            _selectedDay.day,
            now.hour,
            now.minute,
          );
  }

  Future<void> _addMeal() {
    final initialEatenAt = _initialEatenAtForNewEntry();
    return showDialog<void>(
      context: context,
      builder: (_) => AddMealDialog(
        foods: widget.snapshot.foods,
        foodSearchResults: widget.snapshot.foodSearchResults,
        favoriteFoodIds: widget.snapshot.favoriteFoodIds,
        recentFoods: widget.snapshot.recentFoods,
        recentFoodSearchResults: widget.snapshot.recentFoodSearchResults,
        frequentFoodSearchResults: widget.snapshot.frequentFoodSearchResults,
        recentMealSuggestions: widget.snapshot.recentMealSuggestions,
        initialEatenAt: initialEatenAt,
        localFoodSearchResults: ref
            .read(carePilotControllerProvider.notifier)
            .searchFoodResults,
      ),
    );
  }

  Future<void> _addQuickNutrition() => showDialog<void>(
    context: context,
    builder: (_) =>
        QuickNutritionDialog(initialEatenAt: _initialEatenAtForNewEntry()),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isToday = _showsToday;
    final canMoveBack = _selectedDay.isAfter(_minimumMealDiaryDay);
    final canMoveForward = !isToday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isToday
                    ? l10n.nutritionTodayMeals
                    : l10n.nutritionMealDiaryTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (isToday)
              IconButton(
                tooltip: l10n.nutritionCopyYesterdayTooltip,
                onPressed: widget.copyYesterday,
                icon: const Icon(Icons.content_copy_outlined),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _addMeal,
              icon: const Icon(Icons.add),
              label: Text(l10n.nutritionToolsLog),
            ),
            OutlinedButton.icon(
              key: const Key('quick-nutrition-add'),
              onPressed: _addQuickNutrition,
              icon: const Icon(Icons.calculate_outlined),
              label: Text(l10n.quickNutritionAction),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      key: const Key('meal-diary-previous-day'),
                      tooltip: l10n.nutritionMealDiaryPreviousDay,
                      onPressed: canMoveBack
                          ? () => _selectDay(localDayOffset(_selectedDay, -1))
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('meal-diary-date'),
                        onPressed: _pickDay,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(_selectedDay),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('meal-diary-next-day'),
                      tooltip: l10n.nutritionMealDiaryNextDay,
                      onPressed: canMoveForward
                          ? () => _selectDay(localDayOffset(_selectedDay, 1))
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                  child: Text(
                    l10n.nutritionMealDiaryLocalDateHelp,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildMeals(l10n),
      ],
    );
  }

  Widget _buildMeals(AppLocalizations l10n) {
    if (_showsToday) return _mealList(l10n, widget.snapshot.meals);
    return FutureBuilder<List<Meal>>(
      key: ValueKey(_historyRequest),
      future: _historyMeals,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _EmptyCard(text: l10n.nutritionMealDiaryLoadFailed);
        }
        return _mealList(l10n, snapshot.data ?? const []);
      },
    );
  }

  Widget _mealList(AppLocalizations l10n, List<Meal> meals) => meals.isEmpty
      ? _EmptyCard(
          text: _showsToday
              ? l10n.nutritionNoConfirmedMeals
              : l10n.nutritionMealDiaryNoMeals,
        )
      : Column(children: widget.groupedMeals(meals));
}

class _MealSuggestionsCard extends StatelessWidget {
  const _MealSuggestionsCard({
    required this.suggestions,
    required this.onOpenTools,
  });

  final List<RecipeSuggestion> suggestions;
  final VoidCallback onOpenTools;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.nutritionToolsSuitableRecipes,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: onOpenTools,
                  child: Text(l10n.nutritionToolsTitle),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.nutritionSuggestionReviewNotice,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            for (final suggestion in suggestions.take(2))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(suggestion.recipe.name),
                subtitle: Text(
                  '${l10n.nutritionSuggestionWhy}: '
                  '${suggestion.reasons.map((reason) => localizedSuggestionReason(l10n, reason)).join(' · ')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: onOpenTools,
              ),
          ],
        ),
      ),
    );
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
    this.dataIsComplete = true,
    this.incompleteNotice,
  });

  final String label;
  final double value;
  final double target;
  final String unit;
  final bool dataIsComplete;
  final String? incompleteNotice;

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
              if (dataIsComplete)
                Text('${value.round()} / ${target.round()} $unit'),
            ],
          ),
          const SizedBox(height: 10),
          if (dataIsComplete)
            LinearProgressIndicator(
              value: (value / target).clamp(0, 1),
              minHeight: 10,
              borderRadius: BorderRadius.circular(10),
            )
          else
            Text(incompleteNotice ?? '', style: const TextStyle(fontSize: 12)),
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
