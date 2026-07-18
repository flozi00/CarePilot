import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';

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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.recordWellbeing),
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
              decoration: InputDecoration(
                labelText: l10n.observationOrPossibleSymptom,
              ),
            ),
            Text(l10n.subjectiveBurden(_severity.round())),
            Slider(
              value: _severity,
              min: 1,
              max: 5,
              divisions: 4,
              onChanged: (value) => setState(() => _severity = value),
            ),
            Text(l10n.observationSafetyNote, style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }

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
