import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../domain/nutrition_label_parser.dart';

class ManualFoodDialog extends ConsumerStatefulWidget {
  const ManualFoodDialog({this.initialBarcode, this.initialDraft, super.key});

  final String? initialBarcode;
  final NutritionLabelDraft? initialDraft;

  @override
  ConsumerState<ManualFoodDialog> createState() => _ManualFoodDialogState();
}

class _ManualFoodDialogState extends ConsumerState<ManualFoodDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _barcode;
  late final TextEditingController _energy;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  late final TextEditingController _fiber;
  late final Map<NutrientType, TextEditingController> _micronutrients;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    _name = TextEditingController(text: draft?.name);
    _barcode = TextEditingController(
      text: widget.initialBarcode ?? draft?.barcode,
    );
    _energy = TextEditingController(text: _format(draft?.energyKcal));
    _protein = TextEditingController(text: _format(draft?.proteinG));
    _carbs = TextEditingController(text: _format(draft?.carbsG));
    _fat = TextEditingController(text: _format(draft?.fatG));
    _fiber = TextEditingController(text: _format(draft?.fiberG));
    _micronutrients = {
      for (final type in NutrientType.values)
        type: TextEditingController(
          text: _format(draft?.micronutrients[type.name]),
        ),
    };
  }

  @override
  void dispose() {
    _name.dispose();
    _barcode.dispose();
    _energy.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _fiber.dispose();
    for (final controller in _micronutrients.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nährwertetikett übertragen'),
    content: SizedBox(
      width: 520,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Trage die Angaben pro 100 g beziehungsweise 100 ml direkt vom Herstelleretikett ein.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Produktname'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Produktname erforderlich'
                    : null,
              ),
              TextFormField(
                controller: _barcode,
                maxLength: 14,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Barcode (optional)',
                ),
                validator: (value) {
                  final normalized = value?.trim() ?? '';
                  if (normalized.isEmpty) return null;
                  return RegExp(r'^\d{8,14}$').hasMatch(normalized)
                      ? null
                      : '8–14 Ziffern erforderlich';
                },
              ),
              const SizedBox(height: 8),
              _numberField(_energy, 'Energie (kcal)', 1000),
              _numberField(_protein, 'Protein (g)', 100),
              _numberField(_carbs, 'Kohlenhydrate (g)', 100),
              _numberField(_fat, 'Fett (g)', 100),
              _numberField(_fiber, 'Ballaststoffe (g)', 100),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Mikronährstoffe (optional)'),
                subtitle: const Text(
                  'Nur Werte eintragen, die auf dem Etikett stehen',
                ),
                children: [
                  for (final type in NutrientType.values)
                    _optionalNumberField(
                      _micronutrients[type]!,
                      '${type.label} (${type.unit})',
                      type == NutrientType.omega3 ? 100 : 100000,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Vertrauensstufe: Herstelleretikett · Bitte Werte vor dem Speichern prüfen.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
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
        child: const Text('Lokal speichern'),
      ),
    ],
  );

  TextFormField _numberField(
    TextEditingController controller,
    String label,
    double maximum,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: '$label pro 100 g/ml'),
    validator: (value) {
      final parsed = _parse(value);
      return parsed == null ||
              !parsed.isFinite ||
              parsed < 0 ||
              parsed > maximum
          ? 'Wert zwischen 0 und ${maximum.round()}'
          : null;
    },
  );

  double? _parse(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  String _format(double? value) => value == null ? '' : '$value';

  TextFormField _optionalNumberField(
    TextEditingController controller,
    String label,
    double maximum,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: '$label pro 100 g/ml'),
    validator: (value) {
      if (value == null || value.trim().isEmpty) return null;
      final parsed = _parse(value);
      return parsed == null ||
              !parsed.isFinite ||
              parsed < 0 ||
              parsed > maximum
          ? 'Bitte Etikettwert prüfen'
          : null;
    },
  );

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final micronutrients = <NutrientType, double>{};
    for (final entry in _micronutrients.entries) {
      final amount = _parse(entry.value.text);
      if (amount != null) micronutrients[entry.key] = amount;
    }
    final food = Food(
      id: const Uuid().v7(),
      name: _name.text.trim(),
      barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
      energyKcal: _parse(_energy.text)!,
      proteinG: _parse(_protein.text)!,
      carbsG: _parse(_carbs.text)!,
      fatG: _parse(_fat.text)!,
      fiberG: _parse(_fiber.text)!,
      confidence: DataConfidence.manufacturer,
      source: 'Manuell übertragenes Herstelleretikett',
      micronutrients: micronutrients,
    );
    try {
      await ref.read(carePilotControllerProvider.notifier).saveFood(food);
      if (mounted) Navigator.pop(context, food);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Produkt konnte nicht gespeichert werden.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
