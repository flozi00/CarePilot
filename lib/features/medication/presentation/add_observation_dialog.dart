import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';

class AddObservationDialog extends ConsumerStatefulWidget {
  const AddObservationDialog({required this.medication, super.key});

  final Medication medication;

  @override
  ConsumerState<AddObservationDialog> createState() =>
      _AddObservationDialogState();
}

class _AddObservationDialogState extends ConsumerState<AddObservationDialog> {
  final _text = TextEditingController();
  var _severity = 2.0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Befinden dokumentieren'),
    content: SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _text,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Beobachtung oder mögliches Symptom',
            ),
          ),
          Text('Subjektive Belastung: ${_severity.round()} von 5'),
          Slider(
            value: _severity,
            min: 1,
            max: 5,
            divisions: 4,
            onChanged: (value) => setState(() => _severity = value),
          ),
          const Text(
            'Die Zuordnung zu diesem Produkt dokumentiert nur den zeitlichen Kontext und beweist keine Ursache. Bei starken, neuen oder akuten Beschwerden medizinische Hilfe nutzen.',
            style: TextStyle(fontSize: 12),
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

  Future<void> _save() async {
    final value = _text.text.trim();
    if (value.isEmpty) return;
    await ref
        .read(carePilotControllerProvider.notifier)
        .saveMedicationObservation(
          MedicationObservation(
            id: const Uuid().v7(),
            medicationId: widget.medication.id,
            recordedAt: DateTime.now(),
            text: value,
            severity: _severity.round(),
          ),
        );
    if (mounted) Navigator.pop(context);
  }
}
