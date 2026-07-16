import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';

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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_supplement ? 'Supplement eintragen' : 'Medikament eintragen'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Medikament'),
                  icon: Icon(Icons.medication),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Supplement'),
                  icon: Icon(Icons.spa_outlined),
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
              decoration: const InputDecoration(
                labelText: 'Produkt-/Handelsname',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ingredients,
              maxLength: 2000,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Wirkstoffe und Dosen',
                hintText: 'Ein Wirkstoff pro Zeile: Sertralin | 50 | mg',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _dosageForm,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Darreichungsform (optional)',
                hintText: 'z. B. Tablette',
              ),
            ),
            TextField(
              controller: _prescriber,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Verordnende Praxis/Person (optional)',
              ),
            ),
            TextField(
              controller: _reason,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Dokumentierter Einnahmegrund (optional)',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule),
              label: Text('Täglich um ${_time.format(context)}'),
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: true),
                  icon: const Icon(Icons.play_arrow_outlined),
                  label: Text(
                    _startDate == null
                        ? 'Beginn optional'
                        : 'Beginn ${_dateLabel(_startDate!)}',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: false),
                  icon: const Icon(Icons.stop_outlined),
                  label: Text(
                    _endDate == null
                        ? 'Ende optional'
                        : 'Ende ${_dateLabel(_endDate!)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'CarePilot dokumentiert deinen hinterlegten Plan. Die App verordnet nichts und empfiehlt keine Dosisänderung oder Nachholung.',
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
        child: const Text('Lokal speichern'),
      ),
    ],
  );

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

  String _dateLabel(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}';

  Future<void> _save() async {
    final ingredients = <MedicationIngredient>[];
    final lines = _ingredients.text.split('\n');
    if (lines.length > 20) {
      return _showError('Höchstens 20 Wirkstoffe pro Produkt erfassen.');
    }
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('|').map((value) => value.trim()).toList();
      if (parts.length != 3) {
        return _showError(
          'Bitte jede Zeile als Name | Menge | Einheit eingeben.',
        );
      }
      final amount = double.tryParse(parts[1].replaceAll(',', '.'));
      if (parts[0].isEmpty ||
          parts[0].length > 120 ||
          amount == null ||
          amount <= 0 ||
          amount > 1000000000 ||
          parts[2].isEmpty ||
          parts[2].length > 24) {
        return _showError(
          'Wirkstoff, positive Menge und Einheit müssen eindeutig sein.',
        );
      }
      ingredients.add(
        MedicationIngredient(name: parts[0], amount: amount, unit: parts[2]),
      );
    }
    if (_name.text.trim().isEmpty || ingredients.isEmpty) {
      return _showError(
        'Produktname und mindestens ein Wirkstoff sind erforderlich.',
      );
    }
    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      return _showError('Das Enddatum darf nicht vor dem Beginn liegen.');
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveMedication(
            Medication(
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
            ),
          );
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) _showError('Lokales Speichern nicht möglich.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}
