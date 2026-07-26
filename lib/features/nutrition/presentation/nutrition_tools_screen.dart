import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/food_catalog_source.dart';
import '../../../core/domain/meal_planning_service.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/meal_suggestion_engine.dart';
import '../../../core/domain/shopping_list_service.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';
import 'food_display_name.dart';
import 'meal_entry_safety_confirmation.dart';

class NutritionToolsScreen extends ConsumerWidget {
  const NutritionToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.nutritionToolsTitle)),
      body: AsyncSnapshotView(
        builder: (context, snapshot) {
          final suggestions = const MealSuggestionEngine().rank(
            profile: snapshot.profile!,
            nutrition: snapshot.nutrition,
            recipes: snapshot.recipes,
            pantry: snapshot.pantryItems,
            safetyAssessments: snapshot.safetyAssessments,
            dayType: snapshot.nutritionDayType,
          );
          final mealPlan = const MealPlanningService().build(
            profile: snapshot.profile!,
            nutrition: snapshot.nutrition,
            recipes: snapshot.recipes,
            pantry: snapshot.pantryItems,
            safetyAssessments: snapshot.safetyAssessments,
            startDate: DateTime.now(),
            dayType: snapshot.nutritionDayType,
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.nutritionToolsWeeklyPlan,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        mealPlan.isEmpty
                            ? l10n.nutritionToolsNoWeeklyPlanTeaser
                            : l10n.nutritionToolsWeeklyPlanTeaser,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: () => _showMealPlan(
                          context,
                          plan: mealPlan,
                          pantry: snapshot.pantryItems,
                        ),
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(
                          mealPlan.isEmpty
                              ? l10n.nutritionToolsPlanHint
                              : l10n.nutritionToolsViewSevenDays,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (suggestions.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.nutritionToolsSuitableRecipes,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _ShoppingListScreen(
                            items: ShoppingListService().build(
                              plan: suggestions
                                  .map(
                                    (suggestion) => PlannedRecipe(
                                      recipe: suggestion.recipe,
                                    ),
                                  )
                                  .toList(growable: false),
                              pantry: snapshot.pantryItems,
                            ),
                            pantry: snapshot.pantryItems,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.shopping_cart_outlined),
                      label: Text(l10n.nutritionToolsShoppingList),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...suggestions.map(
                  (suggestion) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.auto_awesome_outlined),
                      title: Text(suggestion.recipe.name),
                      subtitle: Text(
                        '${l10n.nutritionSuggestionWhy}: ${suggestion.reasons.map((reason) => localizedSuggestionReason(l10n, reason)).join(' · ')}',
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () =>
                            _logRecipe(context, ref, suggestion.recipe),
                        child: Text(l10n.nutritionToolsLog),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              _Header(
                title: l10n.nutritionToolsRecipes,
                action: l10n.nutritionToolsRecipe,
                icon: Icons.menu_book_outlined,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const _RecipeDialog(),
                ),
              ),
              if (snapshot.recipes.isEmpty)
                _Empty(text: l10n.nutritionToolsNoRecipes)
              else
                ...snapshot.recipes.map(
                  (recipe) => Card(
                    child: ListTile(
                      title: Text(recipe.name),
                      subtitle: Text(
                        l10n.nutritionToolsRecipeSummary(
                          recipe.items.length,
                          recipe.servings,
                          recipe.prepMinutes,
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          switch (action) {
                            case 'meal':
                              await _logRecipe(context, ref, recipe);
                            case 'delete':
                              await ref
                                  .read(carePilotControllerProvider.notifier)
                                  .deleteRecipe(recipe);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'meal',
                            child: Text(l10n.nutritionToolsRecordOneServing),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(l10n.nutritionToolsDeleteRecipe),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              _Header(
                title: l10n.nutritionToolsPantry,
                action: l10n.nutritionToolsStock,
                icon: Icons.kitchen_outlined,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const _PantryDialog(),
                ),
              ),
              if (snapshot.pantryItems.isEmpty)
                _Empty(text: l10n.nutritionToolsNoPantry)
              else
                ...snapshot.pantryItems.map(
                  (item) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: Text(localizedFoodName(context, item.food)),
                      subtitle: Text(
                        item.expiresOn == null
                            ? l10n.nutritionToolsPantryAmount(
                                item.grams.round(),
                              )
                            : l10n.nutritionToolsPantryAmountWithExpiry(
                                item.grams.round(),
                                DateFormat.yMd(
                                  Localizations.localeOf(context).languageCode,
                                ).format(item.expiresOn!),
                              ),
                      ),
                      trailing: IconButton(
                        tooltip: l10n.nutritionToolsDeletePantry,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => ref
                            .read(carePilotControllerProvider.notifier)
                            .deletePantryItem(item),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                l10n.nutritionToolsPantryFootnote,
                style: TextStyle(fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _logRecipe(
    BuildContext context,
    WidgetRef ref,
    Recipe recipe,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = ref.read(carePilotControllerProvider.notifier);
    try {
      await saveMealEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewRecipeAsMeal(recipe),
        persist: (acknowledgement) => controller.addRecipeAsMeal(
          recipe,
          acknowledgement: acknowledgement,
        ),
      );
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.nutritionToolsRecipeLogFailed)),
        );
      }
    }
  }
}

String localizedSuggestionReason(
  AppLocalizations l10n,
  RecipeSuggestionReason reason,
) {
  final amount = NumberFormat.decimalPattern(l10n.localeName)
    ..maximumFractionDigits = 0;
  return switch (reason.kind) {
    RecipeSuggestionReasonKind.protein => l10n.nutritionSuggestionProtein(
      amount.format(reason.value),
    ),
    RecipeSuggestionReasonKind.fiber => l10n.nutritionSuggestionFiber(
      amount.format(reason.value),
    ),
    RecipeSuggestionReasonKind.pantry => l10n.nutritionSuggestionPantry(
      amount.format(reason.value),
    ),
    RecipeSuggestionReasonKind.savedRecipe =>
      l10n.nutritionSuggestionSavedRecipe,
  };
}

Future<void> _showMealPlan(
  BuildContext context, {
  required MealPlan plan,
  required List<PantryItem> pantry,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (sheetContext) {
    final l10n = AppLocalizations.of(sheetContext)!;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.82,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: plan.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.nutritionToolsNoWeeklyPlanTitle),
                    const SizedBox(height: 8),
                    Text(l10n.nutritionToolsNoWeeklyPlanDetails),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.nutritionToolsSevenDayDraft,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(l10n.nutritionToolsWeeklyPlanDetails),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: plan.days.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final day = plan.days[index];
                          final recipe = day.suggestion.recipe;
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.restaurant_outlined),
                              title: Text(
                                DateFormat(
                                  'EEEE, d.M.',
                                  Localizations.localeOf(
                                    sheetContext,
                                  ).languageCode,
                                ).format(day.date),
                              ),
                              subtitle: Text(
                                l10n.nutritionToolsPlanDaySummary(
                                  recipe.name,
                                  recipe.prepMinutes,
                                  (day.suggestion.pantryCoverage * 100).round(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => _ShoppingListScreen(
                                items: ShoppingListService().build(
                                  plan: plan.days
                                      .map(
                                        (day) => PlannedRecipe(
                                          recipe: day.suggestion.recipe,
                                        ),
                                      )
                                      .toList(growable: false),
                                  pantry: pantry,
                                ),
                                pantry: pantry,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.shopping_cart_outlined),
                        label: Text(l10n.nutritionToolsListForPlan),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  },
);

class _RecipeDialog extends ConsumerStatefulWidget {
  const _RecipeDialog();

  @override
  ConsumerState<_RecipeDialog> createState() => _RecipeDialogState();
}

class _RecipeDialogState extends ConsumerState<_RecipeDialog> {
  final _name = TextEditingController();
  final _servings = TextEditingController(text: '2');
  final _minutes = TextEditingController(text: '20');
  final _notes = TextEditingController();
  late final List<_RecipeItemDraft> _items;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _items = [_RecipeItemDraft()];
  }

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    _minutes.dispose();
    _notes.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      key: const Key('recipe-dialog-pop-scope'),
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.nutritionToolsSaveRecipe),
        content: IgnorePointer(
          key: const Key('recipe-dialog-content'),
          ignoring: _saving,
          child: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('recipe-name'),
                    controller: _name,
                    maxLength: 160,
                    decoration: InputDecoration(
                      labelText: l10n.nutritionToolsRecipeName,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('recipe-servings'),
                          controller: _servings,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l10n.nutritionToolsServings,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const Key('recipe-minutes'),
                          controller: _minutes,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l10n.nutritionToolsPreparationMinutes,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var index = 0; index < _items.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _LocalFoodPicker(
                                key: ValueKey(_items[index]),
                                keyPrefix: 'recipe-ingredient-$index',
                                label: l10n.nutritionToolsSearchLocalIngredient,
                                selectedFood: _items[index].food,
                                onFoodChanged: (food) =>
                                    setState(() => _items[index].food = food),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: Key(
                                        'recipe-ingredient-$index-amount',
                                      ),
                                      controller: _items[index].grams,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: InputDecoration(
                                        labelText: l10n
                                            .nutritionToolsAmountGramsMilliliters,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip:
                                        l10n.nutritionToolsRemoveIngredient,
                                    onPressed: _items.length == 1
                                        ? null
                                        : () => setState(() {
                                            _items.removeAt(index).dispose();
                                          }),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () =>
                          setState(() => _items.add(_RecipeItemDraft())),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.nutritionToolsAddIngredient),
                    ),
                  ),
                  TextField(
                    controller: _notes,
                    maxLength: 1000,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: l10n.nutritionToolsNotesOptional,
                    ),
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
            key: const Key('recipe-save'),
            onPressed: _saving ? null : _save,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    FocusScope.of(context).unfocus();
    final servings = int.tryParse(_servings.text);
    final minutes = int.tryParse(_minutes.text);
    final items = <MealItem>[];
    for (final item in _items) {
      final grams = double.tryParse(item.grams.text.replaceAll(',', '.'));
      if (item.food == null || grams == null || grams <= 0 || grams > 20000) {
        return _error(l10n.nutritionToolsRecipeItemsInvalid);
      }
      items.add(MealItem(food: item.food!, grams: grams));
    }
    if (_name.text.trim().isEmpty ||
        servings == null ||
        servings < 1 ||
        servings > 100 ||
        minutes == null ||
        minutes < 0 ||
        minutes > 1440) {
      return _error(l10n.nutritionToolsRecipeDetailsInvalid);
    }
    final recipe = Recipe(
      id: const Uuid().v7(),
      name: _name.text.trim(),
      items: items,
      servings: servings,
      prepMinutes: minutes,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    setState(() => _saving = true);
    try {
      await ref.read(carePilotControllerProvider.notifier).saveRecipe(recipe);
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) _error(l10n.nutritionToolsRecipeSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _PantryDialog extends ConsumerStatefulWidget {
  const _PantryDialog();

  @override
  ConsumerState<_PantryDialog> createState() => _PantryDialogState();
}

class _PantryDialogState extends ConsumerState<_PantryDialog> {
  final _grams = TextEditingController();
  Food? _food;
  DateTime? _expiresOn;
  var _saving = false;

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      key: const Key('pantry-dialog-pop-scope'),
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.nutritionToolsRecordPantry),
        content: IgnorePointer(
          key: const Key('pantry-dialog-content'),
          ignoring: _saving,
          child: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LocalFoodPicker(
                    keyPrefix: 'pantry-food',
                    label: l10n.nutritionToolsSearchLocalFood,
                    selectedFood: _food,
                    onFoodChanged: (food) => setState(() => _food = food),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('pantry-amount'),
                    controller: _grams,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          l10n.nutritionToolsPantryAmountGramsMilliliters,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      _expiresOn == null
                          ? l10n.nutritionToolsExpiryOptional
                          : DateFormat.yMd(
                              Localizations.localeOf(context).languageCode,
                            ).format(_expiresOn!),
                    ),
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
            key: const Key('pantry-save'),
            onPressed: _saving ? null : _save,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
      initialDate: _expiresOn ?? now,
    );
    if (selected != null) setState(() => _expiresOn = selected);
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    FocusScope.of(context).unfocus();
    final grams = double.tryParse(_grams.text.replaceAll(',', '.'));
    final food = _food;
    if (food == null || grams == null || grams < 0 || grams > 1000000) {
      return _error(l10n.nutritionToolsPantryInvalid);
    }
    final item = PantryItem(
      id: const Uuid().v7(),
      food: food,
      grams: grams,
      expiresOn: _expiresOn,
      updatedAt: DateTime.now(),
    );
    setState(() => _saving = true);
    try {
      await ref.read(carePilotControllerProvider.notifier).savePantryItem(item);
      if (mounted) Navigator.pop(context);
    } on Object {
      if (mounted) _error(l10n.nutritionToolsPantrySaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _RecipeItemDraft {
  _RecipeItemDraft() : grams = TextEditingController();

  Food? food;
  final TextEditingController grams;

  void dispose() => grams.dispose();
}

/// A bounded, on-device picker for a deliberate food mapping.
///
/// Editing the query clears an existing selection. A food is associated with a
/// recipe ingredient or pantry item only after the person taps a visible local
/// result; neither the current app snapshot nor a network lookup is used.
class _LocalFoodPicker extends ConsumerStatefulWidget {
  const _LocalFoodPicker({
    required this.keyPrefix,
    required this.label,
    required this.selectedFood,
    required this.onFoodChanged,
    super.key,
  });

  final String keyPrefix;
  final String label;
  final Food? selectedFood;
  final ValueChanged<Food?> onFoodChanged;

  @override
  ConsumerState<_LocalFoodPicker> createState() => _LocalFoodPickerState();
}

class _LocalFoodPickerState extends ConsumerState<_LocalFoodPicker> {
  static const _maximumResults = 20;

  final _query = TextEditingController();
  List<Food> _results = const [];
  var _searching = false;
  var _searchFailed = false;
  var _request = 0;

  @override
  void dispose() {
    _request++;
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: l10n.nutritionToolsLocalSearchSemantics(widget.label),
          textField: true,
          child: TextField(
            key: Key('${widget.keyPrefix}-search'),
            controller: _query,
            maxLength: 120,
            textInputAction: TextInputAction.search,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: l10n.nutritionToolsLocalSearchHint,
              helperText: l10n.nutritionToolsLocalSearchHelper,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        ),
        _buildSelectedFood(l10n),
        _buildResults(l10n),
      ],
    );
  }

  Widget _buildSelectedFood(AppLocalizations l10n) {
    final food = widget.selectedFood;
    if (food == null) {
      return Text(
        l10n.nutritionToolsNoFoodSelected,
        key: Key('${widget.keyPrefix}-unmapped'),
        style: const TextStyle(fontSize: 12),
      );
    }
    return ListTile(
      key: Key('${widget.keyPrefix}-selected-${food.id}'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.check_circle_outline),
      title: Text(localizedFoodName(context, food)),
      subtitle: Text(l10n.nutritionToolsSelectedFromLocalCatalog),
      trailing: IconButton(
        key: Key('${widget.keyPrefix}-clear'),
        tooltip: l10n.nutritionToolsClearSelection,
        icon: const Icon(Icons.close),
        onPressed: _clearSelection,
      ),
    );
  }

  Widget _buildResults(AppLocalizations l10n) {
    if (widget.selectedFood != null) return const SizedBox.shrink();
    final query = _query.text.trim();
    if (query.runes.length < 2) {
      return Text(
        l10n.nutritionToolsLocalSearchMinimum,
        style: const TextStyle(fontSize: 12),
      );
    }
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (_searchFailed) {
      return Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          l10n.nutritionToolsLocalSearchUnavailable,
          style: const TextStyle(fontSize: 12),
        ),
      );
    }
    if (_results.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text(
          l10n.nutritionToolsNoLocalResults,
          style: const TextStyle(fontSize: 12),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        children: _results
            .map(
              (food) => ListTile(
                key: Key('${widget.keyPrefix}-result-${food.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(localizedFoodName(context, food)),
                subtitle: Text(FoodCatalogSources.publicLabel(food.source)),
                trailing: const Icon(Icons.add_circle_outline),
                onTap: () => _selectFood(food),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  void _onQueryChanged(String value) {
    if (widget.selectedFood != null) widget.onFoodChanged(null);
    _search(value);
  }

  Future<void> _search(String value) async {
    final query = value.trim();
    final request = ++_request;
    if (query.runes.length < 2) {
      setState(() {
        _searching = false;
        _searchFailed = false;
        _results = const [];
      });
      return;
    }

    setState(() {
      _searching = true;
      _searchFailed = false;
      _results = const [];
    });
    try {
      final results = await ref
          .read(carePilotControllerProvider.notifier)
          .searchFoods(query);
      if (!mounted || request != _request) return;
      setState(() {
        _searching = false;
        _results = _boundedUniqueFoods(results);
      });
    } on Object {
      if (!mounted || request != _request) return;
      setState(() {
        _searching = false;
        _searchFailed = true;
        _results = const [];
      });
    }
  }

  void _selectFood(Food food) {
    _request++;
    _query.clear();
    widget.onFoodChanged(food);
    setState(() {
      _searchFailed = false;
      _results = const [];
    });
  }

  void _clearSelection() {
    _request++;
    _query.clear();
    widget.onFoodChanged(null);
    setState(() {
      _searching = false;
      _searchFailed = false;
      _results = const [];
    });
  }

  List<Food> _boundedUniqueFoods(Iterable<Food> foods) {
    final seenIds = <String>{};
    return foods
        .where(
          (food) =>
              food.id.trim().isNotEmpty &&
              food.name.trim().isNotEmpty &&
              seenIds.add(food.id),
        )
        .take(_maximumResults)
        .toList(growable: false);
  }
}

class _ShoppingListScreen extends ConsumerStatefulWidget {
  const _ShoppingListScreen({required this.items, required this.pantry});

  final List<ShoppingListItem> items;
  final List<PantryItem> pantry;

  @override
  ConsumerState<_ShoppingListScreen> createState() =>
      _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<_ShoppingListScreen> {
  late final Map<String, PantryItem> _pantry;
  final _checked = <String>{};
  final _saving = <String>{};

  @override
  void initState() {
    super.initState();
    _pantry = {for (final item in widget.pantry) item.food.id: item};
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.nutritionToolsShoppingListTitle)),
      body: widget.items.isEmpty
          ? _Empty(text: l10n.nutritionToolsShoppingListEmpty)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: Text(l10n.nutritionToolsShoppingListDetails),
                ),
                for (final item in widget.items)
                  Card(
                    child: CheckboxListTile(
                      value: _checked.contains(item.food.id),
                      onChanged:
                          _saving.contains(item.food.id) ||
                              _checked.contains(item.food.id)
                          ? null
                          : (checked) => _markPurchased(item, checked == true),
                      title: Text(localizedFoodName(context, item.food)),
                      subtitle: Text(
                        item.availableGrams > 0
                            ? l10n.nutritionToolsShoppingListItem(
                                item.missingGrams.round(),
                                item.availableGrams.round(),
                              )
                            : l10n.nutritionToolsShoppingListItemNoPantry(
                                item.missingGrams.round(),
                              ),
                      ),
                      controlAffinity: ListTileControlAffinity.trailing,
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _markPurchased(ShoppingListItem item, bool purchased) async {
    if (!purchased) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _saving.add(item.food.id));
    try {
      final current = _pantry[item.food.id];
      final updated = PantryItem(
        id: current?.id ?? const Uuid().v7(),
        food: item.food,
        grams: (current?.grams ?? 0) + item.missingGrams,
        expiresOn: current?.expiresOn,
        updatedAt: DateTime.now(),
      );
      await ref
          .read(carePilotControllerProvider.notifier)
          .savePantryItem(updated);
      if (!mounted) return;
      setState(() {
        _pantry[item.food.id] = updated;
        _checked.add(item.food.id);
      });
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.nutritionToolsPantryUpdateFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(item.food.id));
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.action,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final String action;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(action),
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Center(child: Text(text)),
    ),
  );
}
