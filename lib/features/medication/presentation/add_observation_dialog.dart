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
  var _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      key: const Key('observation-pop-scope'),
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.recordWellbeing),
        content: IgnorePointer(
          key: const Key('observation-editor'),
          ignoring: _saving,
          child: SizedBox(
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
                Text(
                  l10n.observationSafetyNote,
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
            key: const Key('observation-save'),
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
    final value = _text.text.trim();
    final severity = _severity.round();
    if (value.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveMedicationObservation(
            MedicationObservation(
              id: const Uuid().v7(),
              medicationId: widget.medication.id,
              recordedAt: DateTime.now(),
              text: value,
              severity: severity,
            ),
          );
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.medicationSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
