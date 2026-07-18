import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/substance_catalog.dart';
import '../../../l10n/app_localizations.dart';

class AddMedicationDialog extends ConsumerStatefulWidget {
  const AddMedicationDialog({super.key});

  @override
  ConsumerState<AddMedicationDialog> createState() =>
      _AddMedicationDialogState();
}

class _AddMedicationDialogState extends ConsumerState<AddMedicationDialog> {
  final _name = TextEditingController();
  final _ingredients = TextEditingController();
  final _dosageForm = TextEditingController();
  final _prescriber = TextEditingController();
  final _reason = TextEditingController();
  var _time = const TimeOfDay(hour: 8, minute: 0);
  DateTime? _startDate;
  DateTime? _endDate;
  var _supplement = false;
  var _foodRequirement = MedicationFoodRequirement.unknown;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _ingredients.dispose();
    _dosageForm.dispose();
    _prescriber.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(_supplement ? l10n.addSupplement : l10n.addMedication),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(l10n.medicationType),
                    icon: const Icon(Icons.medication),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(l10n.supplementType),
                    icon: const Icon(Icons.spa_outlined),
                  ),
                ],
                selected: {_supplement},
                onSelectionChanged: (value) =>
                    setState(() => _supplement = value.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                maxLength: 160,
                decoration: InputDecoration(labelText: l10n.productTradeName),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ingredients,
                maxLength: 2000,
                minLines: 2,
                maxLines: 5,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.activeIngredientsAndDoses,
                  hintText: l10n.activeIngredientInputHint,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _presets
                    .where((preset) => preset.isSupplement == _supplement)
                    .map(
                      (preset) => ActionChip(
                        label: Text(preset.name),
                        onPressed: () => _applyPreset(preset),
                      ),
                    )
                    .toList(growable: false),
              ),
              if (_recognizedIngredients.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.recognizedIngredients(
                    _recognizedIngredients
                        .map(
                          (entry) =>
                              '${entry.canonicalName} (${entry.atcCode ?? l10n.noAtcCode})',
                        )
                        .join(', '),
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _dosageForm,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: l10n.dosageFormOptional,
                  hintText: l10n.dosageFormHint,
                ),
              ),
              TextField(
                controller: _prescriber,
                maxLength: 160,
                decoration: InputDecoration(labelText: l10n.prescriberOptional),
              ),
              TextField(
                controller: _reason,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: l10n.medicationReasonOptional,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MedicationFoodRequirement>(
                initialValue: _foodRequirement,
                decoration: InputDecoration(
                  labelText: l10n.foodRelatedIntakeNote,
                  helperText: l10n.foodRelatedIntakeNoteHelp,
                ),
                items: [
                  DropdownMenuItem(
                    value: MedicationFoodRequirement.unknown,
                    child: Text(l10n.foodRequirementUnknown),
                  ),
                  DropdownMenuItem(
                    value: MedicationFoodRequirement.withFood,
                    child: Text(l10n.foodRequirementWithFood),
                  ),
                  DropdownMenuItem(
                    value: MedicationFoodRequirement.independent,
                    child: Text(l10n.foodRequirementIndependent),
                  ),
                ],
                onChanged: (value) => setState(() => _foodRequirement = value!),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule),
                label: Text(l10n.dailyAtTime(_time.format(context))),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(isStart: true),
                    icon: const Icon(Icons.play_arrow_outlined),
                    label: Text(
                      _startDate == null
                          ? l10n.medicationStartOptional
                          : l10n.medicationStartAt(
                              _dateLabel(context, _startDate!),
                            ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(isStart: false),
                    icon: const Icon(Icons.stop_outlined),
                    label: Text(
                      _endDate == null
                          ? l10n.medicationEndOptional
                          : l10n.medicationEndAt(
                              _dateLabel(context, _endDate!),
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.medicationPlanDisclaimer,
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(l10n.saveLocally),
        ),
      ],
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 20),
      initialDate: (isStart ? _startDate : _endDate) ?? now,
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  String _dateLabel(BuildContext context, DateTime value) =>
      MaterialLocalizations.of(context).formatShortDate(value);

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final ingredients = <MedicationIngredient>[];
    final lines = _ingredients.text.split('\n');
    if (lines.length > 20) {
      return _showError(l10n.tooManyIngredients);
    }
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('|').map((value) => value.trim()).toList();
      if (parts.length != 3) {
        return _showError(l10n.ingredientInputFormat);
      }
      final amount = double.tryParse(parts[1].replaceAll(',', '.'));
      if (parts[0].isEmpty ||
          parts[0].length > 120 ||
          amount == null ||
          amount <= 0 ||
          amount > 1000000000 ||
          parts[2].isEmpty ||
          parts[2].length > 24) {
        return _showError(l10n.invalidIngredient);
      }
      ingredients.add(_ingredientFromInput(parts[0], amount, parts[2]));
    }
    if (_name.text.trim().isEmpty || ingredients.isEmpty) {
      return _showError(l10n.medicationNameAndIngredientRequired);
    }
    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      return _showError(l10n.medicationEndBeforeStart);
    }
    setState(() => _saving = true);
    try {
      final medication = Medication(
        id: const Uuid().v7(),
        name: _name.text.trim(),
        ingredients: ingredients,
        scheduleHour: _time.hour,
        scheduleMinute: _time.minute,
        isSupplement: _supplement,
        createdAt: DateTime.now(),
        dosageForm: _dosageForm.text.trim().isEmpty
            ? null
            : _dosageForm.text.trim(),
        prescriber: _prescriber.text.trim().isEmpty
            ? null
            : _prescriber.text.trim(),
        reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        foodRequirement: _foodRequirement,
      );
      final assessments = await ref
          .read(carePilotControllerProvider.notifier)
          .previewMedicationSafety(medication);
      if (!mounted || !(await _confirmSafetyAssessments(assessments))) return;
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveMedication(medication);
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) _showError(l10n.medicationSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  MedicationIngredient _ingredientFromInput(
    String name,
    double amount,
    String unit,
  ) {
    final resolved = SubstanceCatalog.resolve(name);
    return MedicationIngredient(
      name: name,
      amount: amount,
      unit: unit,
      canonicalId: resolved?.id,
      canonicalName: resolved?.canonicalName,
      atcCode: resolved?.atcCode,
      classFlags: resolved?.classFlags.toList(growable: false) ?? const [],
    );
  }

  List<SubstanceDefinition> get _recognizedIngredients => _ingredients.text
      .split('\n')
      .map((line) => line.split('|').first)
      .map(SubstanceCatalog.resolve)
      .whereType<SubstanceDefinition>()
      .toSet()
      .toList(growable: false);

  void _applyPreset(_MedicationPreset preset) {
    setState(() {
      _name.text = preset.name;
      _ingredients.text = preset.ingredients;
    });
  }

  Future<bool> _confirmSafetyAssessments(
    List<SafetyAssessment> assessments,
  ) async {
    if (assessments.isEmpty) return true;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.medicationSafetyCheckBeforeSaving),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.medicationSafetyCheckDetail),
                const SizedBox(height: 12),
                for (final assessment in assessments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          assessment.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(assessment.problem),
                        const SizedBox(height: 4),
                        Text(assessment.action),
                        const SizedBox(height: 4),
                        Text(
                          l10n.sourceLabel(assessment.source),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.backToMedicationEntry),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.saveLocallyAnyway),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

class _MedicationPreset {
  const _MedicationPreset({
    required this.name,
    required this.ingredients,
    required this.isSupplement,
  });

  final String name;
  final String ingredients;
  final bool isSupplement;
}

const _presets = <_MedicationPreset>[
  _MedicationPreset(
    name: 'Sertralin 50 mg',
    ingredients: 'Sertralin | 50 | mg',
    isSupplement: false,
  ),
  _MedicationPreset(
    name: 'Ibuprofen 400 mg',
    ingredients: 'Ibuprofen | 400 | mg',
    isSupplement: false,
  ),
  _MedicationPreset(
    name: 'Magnesium 200 mg',
    ingredients: 'Magnesium | 200 | mg',
    isSupplement: true,
  ),
  _MedicationPreset(
    name: 'Ashwagandha 300 mg',
    ingredients: 'Ashwagandha | 300 | mg',
    isSupplement: true,
  ),
];
