import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';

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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Workout dokumentieren'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<WorkoutType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Aktivität'),
              items: WorkoutType.values
                  .map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(_label(type)),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _type = value ?? _type),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Dauer (Minuten)'),
            ),
            const SizedBox(height: 12),
            Text('Subjektive Anstrengung: ${_effort.round()} von 10'),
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
                decoration: const InputDecoration(
                  labelText: 'Sätze (optional)',
                  hintText: 'Kniebeuge | 8 | 60\nKniebeuge | 8 | 60',
                  helperText:
                      'Eine Zeile pro Satz: Übung | Wiederholungen | kg',
                ),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _notes,
              maxLength: 1000,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Befinden, Beschwerden oder Notiz (optional)',
              ),
            ),
            const Text(
              'Schmerzen oder Beschwerden haben Vorrang vor einer App-Empfehlung. CarePilot diagnostiziert keine Verletzung.',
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

  Future<void> _save() async {
    final duration = int.tryParse(_duration.text);
    if (duration == null || duration < 1 || duration > 1440) {
      return _error('Bitte eine plausible Dauer angeben.');
    }
    final sets = <ExerciseSet>[];
    final lines = _sets.text
        .split('\n')
        .where((line) => line.trim().isNotEmpty);
    if (lines.length > 200) return _error('Höchstens 200 Sätze erfassen.');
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
        return _error('Sätze bitte als Übung | Wiederholungen | kg eingeben.');
      }
      sets.add(
        ExerciseSet(
          exercise: parts[0],
          repetitions: repetitions,
          weightKg: weight,
        ),
      );
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveManualWorkout(
            ManualWorkout(
              id: const Uuid().v7(),
              type: _type,
              startedAt: DateTime.now(),
              durationMinutes: duration,
              perceivedExertion: _effort.round(),
              sets: sets,
              notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            ),
          );
      if (mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) _error('Workout konnte nicht gespeichert werden.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  static String _label(WorkoutType type) => switch (type) {
    WorkoutType.strength => 'Krafttraining',
    WorkoutType.cardio => 'Cardio',
    WorkoutType.mobility => 'Mobility',
    WorkoutType.walk => 'Spaziergang',
    WorkoutType.sport => 'Sportart',
  };
}
