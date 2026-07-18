import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/meal_planning_service.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/meal_suggestion_engine.dart';
import '../../../core/domain/shopping_list_service.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import 'meal_entry_safety_confirmation.dart';

class NutritionToolsScreen extends ConsumerWidget {
  const NutritionToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Rezepte & Vorrat')),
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
                      'Wochenplan',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mealPlan.isEmpty
                          ? 'Sobald ein sicher nutzbares eigenes Rezept vorliegt, entsteht hier ein lokaler Entwurf.'
                          : 'Ein unverbindlicher Entwurf mit einer Portion pro Tag. Er wird nicht automatisch erfasst oder eingekauft.',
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
                        mealPlan.isEmpty ? 'Hinweis' : '7 Tage ansehen',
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
                      'Passende eigene Rezepte',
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
                                  (suggestion) =>
                                      PlannedRecipe(recipe: suggestion.recipe),
                                )
                                .toList(growable: false),
                            pantry: snapshot.pantryItems,
                          ),
                          pantry: snapshot.pantryItems,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: const Text('Liste'),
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
                      '${suggestion.reasons.join(' · ')}\n${suggestion.limitations.first}',
                    ),
                    isThreeLine: true,
                    trailing: FilledButton.tonal(
                      onPressed: () =>
                          _logRecipe(context, ref, suggestion.recipe),
                      child: const Text('Erfassen'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            _Header(
              title: 'Eigene Rezepte',
              action: 'Rezept',
              icon: Icons.menu_book_outlined,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _RecipeDialog(foods: snapshot.foods),
              ),
            ),
            if (snapshot.recipes.isEmpty)
              const _Empty(text: 'Noch kein lokales Rezept gespeichert.')
            else
              ...snapshot.recipes.map(
                (recipe) => Card(
                  child: ListTile(
                    title: Text(recipe.name),
                    subtitle: Text(
                      '${recipe.items.length} Zutaten · ${recipe.servings} Portionen · ${recipe.prepMinutes} Min.',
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
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'meal',
                          child: Text('Eine Portion erfassen'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Rezept löschen'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            _Header(
              title: 'Vorrat',
              action: 'Bestand',
              icon: Icons.kitchen_outlined,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _PantryDialog(foods: snapshot.foods),
              ),
            ),
            if (snapshot.pantryItems.isEmpty)
              const _Empty(text: 'Noch kein lokaler Vorrat erfasst.')
            else
              ...snapshot.pantryItems.map(
                (item) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text(item.food.name),
                    subtitle: Text(
                      '${item.grams.round()} g${item.expiresOn == null ? '' : ' · bis ${DateFormat.yMd('de').format(item.expiresOn!)}'}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Bestand löschen',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => ref
                          .read(carePilotControllerProvider.notifier)
                          .deletePantryItem(item),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Text(
              'Vorräte werden nicht automatisch durch Mahlzeiten reduziert. So vermeidet CarePilot falsche Bestände; Änderungen bleiben bewusst bestätigt.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _logRecipe(
    BuildContext context,
    WidgetRef ref,
    Recipe recipe,
  ) async {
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
          const SnackBar(content: Text('Rezept konnte nicht erfasst werden.')),
        );
      }
    }
  }
}

Future<void> _showMealPlan(
  BuildContext context, {
  required MealPlan plan,
  required List<PantryItem> pantry,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (sheetContext) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.82,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: plan.isEmpty
            ? const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kein Wochenplan verfügbar'),
                  SizedBox(height: 8),
                  Text(
                    'Speichere mindestens ein eigenes Rezept mit vollständigen, zu deinem Profil passenden Zutaten. Bei ungeklärten Angaben oder wichtigen Sicherheitsmeldungen bleibt der Entwurf leer.',
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '7-Tage-Entwurf',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Eine Portion pro Tag als Planungshilfe. Auswahl, Zubereitung und Erfassen bleiben deine Entscheidung.',
                  ),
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
                              DateFormat('EEEE, d.M.', 'de').format(day.date),
                            ),
                            subtitle: Text(
                              '${recipe.name} · ${recipe.prepMinutes} Min. · ${(day.suggestion.pantryCoverage * 100).round()} % im Vorrat',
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
                      label: const Text('Liste für Entwurf'),
                    ),
                  ),
                ],
              ),
      ),
    ),
  ),
);

class _RecipeDialog extends ConsumerStatefulWidget {
  const _RecipeDialog({required this.foods});

  final List<Food> foods;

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
    _items = [_RecipeItemDraft(widget.foods.firstOrNull)];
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rezept speichern'),
    content: SizedBox(
      width: 620,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'Rezeptname'),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _servings,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Portionen'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Zubereitung (Min.)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < _items.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<Food>(
                        initialValue: _items[index].food,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Zutat'),
                        items: widget.foods
                            .map(
                              (food) => DropdownMenuItem(
                                value: food,
                                child: Text(
                                  food.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (food) => _items[index].food = food,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _items[index].grams,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'g/ml'),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Zutat entfernen',
                      onPressed: _items.length == 1
                          ? null
                          : () => setState(() {
                              _items.removeAt(index).dispose();
                            }),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.foods.isEmpty
                    ? null
                    : () => setState(
                        () => _items.add(_RecipeItemDraft(widget.foods.first)),
                      ),
                icon: const Icon(Icons.add),
                label: const Text('Zutat hinzufügen'),
              ),
            ),
            TextField(
              controller: _notes,
              maxLength: 1000,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notiz (optional)'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: const Text('Speichern'),
      ),
    ],
  );

  Future<void> _save() async {
    final servings = int.tryParse(_servings.text);
    final minutes = int.tryParse(_minutes.text);
    final items = <MealItem>[];
    for (final item in _items) {
      final grams = double.tryParse(item.grams.text.replaceAll(',', '.'));
      if (item.food == null || grams == null || grams <= 0 || grams > 20000) {
        return _error('Bitte alle Zutaten und Mengen prüfen.');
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
      return _error('Name, Portionen und Zubereitungszeit prüfen.');
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveRecipe(
            Recipe(
              id: const Uuid().v7(),
              name: _name.text.trim(),
              items: items,
              servings: servings,
              prepMinutes: minutes,
              notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            ),
          );
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) _error('Rezept konnte nicht gespeichert werden.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _PantryDialog extends ConsumerStatefulWidget {
  const _PantryDialog({required this.foods});

  final List<Food> foods;

  @override
  ConsumerState<_PantryDialog> createState() => _PantryDialogState();
}

class _PantryDialogState extends ConsumerState<_PantryDialog> {
  final _grams = TextEditingController(text: '500');
  Food? _food;
  DateTime? _expiresOn;

  @override
  void initState() {
    super.initState();
    _food = widget.foods.firstOrNull;
  }

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vorrat erfassen'),
    content: SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<Food>(
            initialValue: _food,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Lebensmittel'),
            items: widget.foods
                .map(
                  (food) => DropdownMenuItem(
                    value: food,
                    child: Text(food.name, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (food) => _food = food,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _grams,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Bestand (g/ml)'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              _expiresOn == null
                  ? 'Mindestdatum optional'
                  : DateFormat.yMd('de').format(_expiresOn!),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(onPressed: _save, child: const Text('Speichern')),
    ],
  );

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
    final grams = double.tryParse(_grams.text.replaceAll(',', '.'));
    if (_food == null || grams == null || grams < 0 || grams > 1000000) {
      return;
    }
    await ref
        .read(carePilotControllerProvider.notifier)
        .savePantryItem(
          PantryItem(
            id: const Uuid().v7(),
            food: _food!,
            grams: grams,
            expiresOn: _expiresOn,
            updatedAt: DateTime.now(),
          ),
        );
    if (mounted) Navigator.pop(context);
  }
}

class _RecipeItemDraft {
  _RecipeItemDraft(this.food) : grams = TextEditingController(text: '100');

  Food? food;
  final TextEditingController grams;

  void dispose() => grams.dispose();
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Einkaufsliste')),
    body: widget.items.isEmpty
        ? const _Empty(
            text: 'Für die vorgeschlagenen Rezepte fehlen keine Vorräte.',
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                  'Die Liste ist die Summe der vorgeschlagenen Einzelportionen minus deiner bestätigten Vorräte. „Gekauft“ erhöht den Vorrat nur nach deiner Bestätigung.',
                ),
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
                    title: Text(item.food.name),
                    subtitle: Text(
                      '${item.missingGrams.round()} g fehlen${item.availableGrams > 0 ? ' · ${item.availableGrams.round()} g im Vorrat' : ''}',
                    ),
                    controlAffinity: ListTileControlAffinity.trailing,
                  ),
                ),
            ],
          ),
  );

  Future<void> _markPurchased(ShoppingListItem item, bool purchased) async {
    if (!purchased) return;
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
          const SnackBar(
            content: Text('Vorrat konnte nicht aktualisiert werden.'),
          ),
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

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
