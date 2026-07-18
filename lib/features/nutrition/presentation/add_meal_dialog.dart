import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../domain/food_text_parser.dart';

class AddMealDialog extends ConsumerStatefulWidget {
  const AddMealDialog({
    required this.foods,
    this.initialFood,
    this.initialItems = const [],
    super.key,
  });

  final List<Food> foods;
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

  @override
  void initState() {
    super.initState();
    _selectedFood = widget.initialFood ?? widget.foods.firstOrNull;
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
              DropdownButtonFormField<Food>(
                initialValue: _selectedFood,
                decoration: const InputDecoration(labelText: 'Lebensmittel'),
                items: widget.foods
                    .map(
                      (food) =>
                          DropdownMenuItem(value: food, child: Text(food.name)),
                    )
                    .toList(),
                onChanged: (food) => setState(() {
                  _selectedFood = food;
                  _parsed = const [];
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _grams,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Menge (g/ml)'),
              ),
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
        items.any((item) => item.grams <= 0 || item.grams > 5000)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bitte eine plausible Menge angeben.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .addMeal(
            items,
            label: _label.text.trim().isEmpty ? null : _label.text.trim(),
            slot: _slot,
          );
      if (mounted) Navigator.pop(context);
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

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
