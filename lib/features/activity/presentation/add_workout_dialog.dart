import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';

class AddWorkoutDialog extends ConsumerStatefulWidget {
  const AddWorkoutDialog({super.key});

  @override
  ConsumerState<AddWorkoutDialog> createState() => _AddWorkoutDialogState();
}

class _AddWorkoutDialogState extends ConsumerState<AddWorkoutDialog> {
  final _duration = TextEditingController(text: '30');
  final _sets = TextEditingController();
  final _notes = TextEditingController();
  WorkoutType _type = WorkoutType.strength;
  var _effort = 5.0;
  var _saving = false;

  @override
  void dispose() {
    _duration.dispose();
    _sets.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      key: const Key('workout-dialog-pop-scope'),
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.workoutDialogTitle),
        content: IgnorePointer(
          key: const Key('workout-dialog-content'),
          ignoring: _saving,
          child: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<WorkoutType>(
                    initialValue: _type,
                    decoration: InputDecoration(
                      labelText: l10n.workoutActivity,
                    ),
                    items: WorkoutType.values
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(_label(l10n, type)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _type = value ?? _type),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.workoutDurationMinutes,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.workoutSubjectiveEffort(_effort.round())),
                  Slider(
                    value: _effort,
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '${_effort.round()}',
                    onChanged: (value) => setState(() => _effort = value),
                  ),
                  if (_type == WorkoutType.strength) ...[
                    TextField(
                      controller: _sets,
                      maxLength: 4000,
                      minLines: 3,
                      maxLines: 8,
                      decoration: InputDecoration(
                        labelText: l10n.workoutSetsOptional,
                        hintText: l10n.workoutSetsHint,
                        helperText: l10n.workoutSetsHelp,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: _notes,
                    maxLength: 1000,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: l10n.workoutNotesOptional,
                    ),
                  ),
                  Text(l10n.workoutSafetyNote, style: TextStyle(fontSize: 12)),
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
            onPressed: _saving ? null : _save,
            child: Text(l10n.saveLocally),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    final duration = int.tryParse(_duration.text);
    if (duration == null || duration < 1 || duration > 1440) {
      return _error(l10n.workoutDurationInvalid);
    }
    final sets = <ExerciseSet>[];
    final lines = _sets.text
        .split('\n')
        .where((line) => line.trim().isNotEmpty);
    if (lines.length > 200) return _error(l10n.workoutTooManySets);
    for (final line in lines) {
      final parts = line.split('|').map((part) => part.trim()).toList();
      final repetitions = parts.length == 3 ? int.tryParse(parts[1]) : null;
      final weight = parts.length == 3
          ? double.tryParse(parts[2].replaceAll(',', '.'))
          : null;
      if (parts.length != 3 ||
          parts[0].isEmpty ||
          parts[0].length > 120 ||
          repetitions == null ||
          repetitions < 1 ||
          repetitions > 1000 ||
          weight == null ||
          weight < 0 ||
          weight > 2000) {
        return _error(l10n.workoutSetsInvalid);
      }
      sets.add(
        ExerciseSet(
          exercise: parts[0],
          repetitions: repetitions,
          weightKg: weight,
        ),
      );
    }
    FocusScope.of(context).unfocus();
    final workout = ManualWorkout(
      id: const Uuid().v7(),
      type: _type,
      startedAt: DateTime.now(),
      durationMinutes: duration,
      perceivedExertion: _effort.round(),
      sets: sets,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveManualWorkout(workout);
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) _error(l10n.workoutSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  static String _label(AppLocalizations l10n, WorkoutType type) =>
      switch (type) {
        WorkoutType.strength => l10n.workoutTypeStrength,
        WorkoutType.cardio => l10n.workoutTypeCardio,
        WorkoutType.mobility => l10n.workoutTypeMobility,
        WorkoutType.walk => l10n.workoutTypeWalk,
        WorkoutType.sport => l10n.workoutTypeSport,
      };
}
