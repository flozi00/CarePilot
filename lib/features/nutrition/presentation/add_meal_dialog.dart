import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/meal_entry_safety_review.dart';
import '../../../core/domain/models.dart';
import '../domain/food_text_parser.dart';
import 'meal_entry_safety_confirmation.dart';

export 'meal_entry_safety_confirmation.dart';

class AddMealDialog extends ConsumerStatefulWidget {
  const AddMealDialog({
    required this.foods,
    this.favoriteFoodIds = const {},
    this.recentFoods = const [],
    this.initialFood,
    this.initialItems = const [],
    super.key,
  });

  final List<Food> foods;
  final Set<String> favoriteFoodIds;
  final List<Food> recentFoods;
  final Food? initialFood;
  final List<MealItem> initialItems;

  @override
  ConsumerState<AddMealDialog> createState() => _AddMealDialogState();
}

class _AddMealDialogState extends ConsumerState<AddMealDialog> {
  final _text = TextEditingController();
  final _grams = TextEditingController(text: '100');
  final _label = TextEditingController();
  final _speech = SpeechToText();
  Food? _selectedFood;
  List<ParsedFoodCandidate> _parsed = const [];
  var _saving = false;
  var _listening = false;
  late MealSlot _slot;
  late Set<String> _favoriteFoodIds;

  @override
  void initState() {
    super.initState();
    _selectedFood = widget.initialFood ?? widget.foods.firstOrNull;
    _favoriteFoodIds = {...widget.favoriteFoodIds};
    _slot = _defaultSlot(DateTime.now());
    _parsed = widget.initialItems
        .map(
          (item) => ParsedFoodCandidate(
            food: item.food,
            grams: item.grams,
            confidence: 1,
            sourceText: 'Kopierte Mahlzeit',
          ),
        )
        .toList(growable: false);
  }

  @override
  void dispose() {
    _speech.cancel();
    _text.dispose();
    _grams.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mahlzeit erfassen'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _text,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: 'In eigenen Worten',
                  hintText: 'z. B. zwei Scheiben Vollkornbrot',
                  suffixIcon: IconButton(
                    tooltip: _listening
                        ? 'Spracheingabe beenden'
                        : 'Lokal diktieren',
                    onPressed: _toggleSpeech,
                    icon: Icon(_listening ? Icons.stop : Icons.mic_none),
                  ),
                ),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _parse(),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _parse,
                icon: const Icon(Icons.text_snippet_outlined),
                label: const Text('Lokal erkennen'),
              ),
              if (_parsed.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Bitte bestätigen',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                ..._parsed.map(
                  (candidate) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(candidate.food.name),
                    subtitle: Text(
                      '${candidate.grams.round()} g · ${(candidate.confidence * 100).round()} % Erkennungssicherheit',
                    ),
                  ),
                ),
              ],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('oder strukturiert'),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
              ),
              if (_favoriteFoods.isNotEmpty || _recentFoods.isNotEmpty) ...[
                if (_favoriteFoods.isNotEmpty) ...[
                  Text(
                    'Favoriten',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  _FoodQuickChoices(
                    foods: _favoriteFoods,
                    icon: Icons.star_outline,
                    onSelected: _selectFood,
                  ),
                  const SizedBox(height: 10),
                ],
                if (_recentFoods.isNotEmpty) ...[
                  Text(
                    'Zuletzt verwendet',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  _FoodQuickChoices(
                    foods: _recentFoods,
                    icon: Icons.history,
                    onSelected: _selectFood,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<Food>(
                      initialValue: _selectedFood,
                      decoration: const InputDecoration(
                        labelText: 'Lebensmittel',
                      ),
                      items: widget.foods
                          .map(
                            (food) => DropdownMenuItem(
                              value: food,
                              child: Text(food.name),
                            ),
                          )
                          .toList(),
                      onChanged: _selectFood,
                    ),
                  ),
                  IconButton(
                    tooltip:
                        _selectedFood == null ||
                            !_favoriteFoodIds.contains(_selectedFood!.id)
                        ? 'Zu Favoriten hinzufügen'
                        : 'Aus Favoriten entfernen',
                    onPressed: _selectedFood == null ? null : _toggleFavorite,
                    icon: Icon(
                      _selectedFood != null &&
                              _favoriteFoodIds.contains(_selectedFood!.id)
                          ? Icons.star
                          : Icons.star_border,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _grams,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Menge (g/ml)'),
              ),
              if (_portionAmounts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _portionAmounts
                      .map(
                        (amount) => ActionChip(
                          label: Text(_portionLabel(amount)),
                          onPressed: () => setState(
                            () => _grams.text = _formatAmount(amount),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _label,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Bezeichnung (optional)',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MealSlot>(
                initialValue: _slot,
                decoration: const InputDecoration(labelText: 'Mahlzeit-Slot'),
                items: MealSlot.values
                    .map(
                      (slot) => DropdownMenuItem(
                        value: slot,
                        child: Text(_slotLabel(slot)),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (slot) {
                  if (slot != null) setState(() => _slot = slot);
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Einträge werden erst nach dieser Bestätigung gespeichert. Nährwerte bleiben Schätzwerte der sichtbaren Quelle.',
                style: TextStyle(fontSize: 12),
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
          child: const Text('Bestätigen'),
        ),
      ],
    );
  }

  void _parse() {
    final parsed = const FoodTextParser().parse(_text.text, widget.foods);
    setState(() => _parsed = parsed);
    if (parsed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nicht eindeutig erkannt. Bitte strukturiert auswählen.',
          ),
        ),
      );
    }
  }

  List<Food> get _favoriteFoods => widget.foods
      .where((food) => _favoriteFoodIds.contains(food.id))
      .toList(growable: false);

  List<Food> get _recentFoods {
    final byId = {for (final food in widget.foods) food.id: food};
    return widget.recentFoods
        .map((food) => byId[food.id])
        .whereType<Food>()
        .where((food) => !_favoriteFoodIds.contains(food.id))
        .toList(growable: false);
  }

  List<double> get _portionAmounts {
    final serving = _selectedFood?.servingQuantity;
    if (serving == null ||
        !serving.isFinite ||
        serving <= 0 ||
        serving > 5000) {
      return const [];
    }
    return serving == 100 ? const [100] : [serving, 100];
  }

  String _portionLabel(double amount) {
    final serving = _selectedFood?.servingQuantity;
    if (serving != null && amount == serving) {
      return '1 Portion (${_formatAmount(amount)} g)';
    }
    return '${_formatAmount(amount)} g';
  }

  String _formatAmount(double amount) => amount == amount.roundToDouble()
      ? amount.round().toString()
      : amount.toStringAsFixed(1);

  void _selectFood(Food? food) => setState(() {
    _selectedFood = food;
    _parsed = const [];
  });

  Future<void> _toggleFavorite() async {
    final food = _selectedFood;
    if (food == null) return;
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .toggleFoodFavorite(food.id);
      if (!mounted) return;
      setState(() {
        if (!_favoriteFoodIds.add(food.id)) _favoriteFoodIds.remove(food.id);
      });
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Favorit konnte nicht gespeichert werden.'),
          ),
        );
      }
    }
  }

  Future<void> _toggleSpeech() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (mounted && (status == 'notListening' || status == 'done')) {
            setState(() => _listening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (!available) {
        _showSpeechUnavailable();
        return;
      }
      setState(() => _listening = true);
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          _text.value = TextEditingValue(
            text: result.recognizedWords,
            selection: TextSelection.collapsed(
              offset: result.recognizedWords.length,
            ),
          );
          if (result.finalResult) setState(() => _listening = false);
        },
        listenOptions: SpeechListenOptions(
          onDevice: true,
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
      );
    } on Object catch (_) {
      if (mounted) {
        setState(() => _listening = false);
        _showSpeechUnavailable();
      }
    }
  }

  void _showSpeechUnavailable() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lokale Spracherkennung ist auf diesem Gerät nicht verfügbar.',
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final items = _parsed.isNotEmpty
        ? _parsed
              .map(
                (candidate) =>
                    MealItem(food: candidate.food, grams: candidate.grams),
              )
              .toList()
        : [
            if (_selectedFood != null)
              MealItem(
                food: _selectedFood!,
                grams: double.tryParse(_grams.text.replaceAll(',', '.')) ?? 0,
              ),
          ];
    if (items.isEmpty ||
        items.any((item) => !isPlausibleMealEntryQuantity(item.grams))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bitte eine plausible Menge angeben.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final saved = await saveMealEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewMealEntry(items),
        persist: (acknowledgement) => controller.addMeal(
          items,
          label: _label.text.trim().isEmpty ? null : _label.text.trim(),
          slot: _slot,
          acknowledgement: acknowledgement,
        ),
      );
      if (saved && mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lokales Speichern nicht möglich.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  MealSlot _defaultSlot(DateTime time) => switch (time.hour) {
    < 11 => MealSlot.breakfast,
    < 15 => MealSlot.lunch,
    < 20 => MealSlot.dinner,
    _ => MealSlot.snacks,
  };

  String _slotLabel(MealSlot slot) => switch (slot) {
    MealSlot.breakfast => 'Frühstück',
    MealSlot.lunch => 'Mittagessen',
    MealSlot.dinner => 'Abendessen',
    MealSlot.snacks => 'Snacks',
    MealSlot.other => 'Sonstiges',
  };
}

class _FoodQuickChoices extends StatelessWidget {
  const _FoodQuickChoices({
    required this.foods,
    required this.icon,
    required this.onSelected,
  });

  final List<Food> foods;
  final IconData icon;
  final ValueChanged<Food> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: foods
        .take(8)
        .map(
          (food) => ActionChip(
            avatar: Icon(icon, size: 18),
            label: Text(food.name),
            onPressed: () => onSelected(food),
          ),
        )
        .toList(growable: false),
  );
}

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
