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
  final _notes = TextEditingController();
  final _sets = <_ExerciseSetDraft>[];
  WorkoutType _type = WorkoutType.strength;
  var _effort = 5.0;
  var _saving = false;

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    for (final set in _sets) {
      set.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final exerciseSuggestions = _exerciseSuggestions(
      ref.watch(carePilotControllerProvider).value?.manualWorkouts ?? const [],
    );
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.workoutEffortEasy,
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        l10n.workoutEffortMaximum,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  if (_type == WorkoutType.strength) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.workoutSetsOptional,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.workoutSetsHelp,
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (_sets.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      for (final (index, set) in _sets.indexed)
                        _SetEditorRow(
                          key: ValueKey(set),
                          index: index,
                          set: set,
                          exerciseSuggestions: exerciseSuggestions,
                          l10n: l10n,
                          onRemove: () => setState(() {
                            final removed = _sets.removeAt(index);
                            removed.dispose();
                          }),
                        ),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('workout-add-set'),
                        onPressed: _sets.length >= 200
                            ? null
                            : () => setState(
                                () => _sets.add(_ExerciseSetDraft()),
                              ),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.workoutAddSet),
                      ),
                    ),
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
    final sets = _type == WorkoutType.strength
        ? _parseSets(l10n)
        : const <ExerciseSet>[];
    if (sets == null) return;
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

  List<ExerciseSet>? _parseSets(AppLocalizations l10n) {
    final sets = <ExerciseSet>[];
    for (final draft in _sets) {
      final exercise = draft.exercise.text.trim();
      final repetitionsText = draft.repetitions.text.trim();
      final weightText = draft.weight.text.trim();
      if (exercise.isEmpty && repetitionsText.isEmpty && weightText.isEmpty) {
        continue;
      }
      final repetitions = int.tryParse(repetitionsText);
      final weight = double.tryParse(weightText.replaceAll(',', '.'));
      if (exercise.isEmpty ||
          exercise.length > 120 ||
          repetitions == null ||
          repetitions < 1 ||
          repetitions > 1000 ||
          weight == null ||
          weight < 0 ||
          weight > 2000) {
        _error(l10n.workoutSetsInvalid);
        return null;
      }
      sets.add(
        ExerciseSet(
          exercise: exercise,
          repetitions: repetitions,
          weightKg: weight,
        ),
      );
    }
    if (sets.length > 200) {
      _error(l10n.workoutTooManySets);
      return null;
    }
    return sets;
  }

  static String _label(AppLocalizations l10n, WorkoutType type) =>
      switch (type) {
        WorkoutType.strength => l10n.workoutTypeStrength,
        WorkoutType.cardio => l10n.workoutTypeCardio,
        WorkoutType.mobility => l10n.workoutTypeMobility,
        WorkoutType.walk => l10n.workoutTypeWalk,
        WorkoutType.sport => l10n.workoutTypeSport,
      };

  static List<String> _exerciseSuggestions(Iterable<ManualWorkout> workouts) {
    final exercises = <String>{
      for (final workout in workouts)
        for (final set in workout.sets)
          if (set.exercise.trim().isNotEmpty) set.exercise.trim(),
    }.toList();
    exercises.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return exercises;
  }
}

class _ExerciseSetDraft {
  final exercise = TextEditingController();
  final exerciseFocusNode = FocusNode();
  final repetitions = TextEditingController();
  final weight = TextEditingController();

  void dispose() {
    exercise.dispose();
    exerciseFocusNode.dispose();
    repetitions.dispose();
    weight.dispose();
  }
}

class _SetEditorRow extends StatelessWidget {
  const _SetEditorRow({
    required this.index,
    required this.set,
    required this.exerciseSuggestions,
    required this.l10n,
    required this.onRemove,
    super.key,
  });

  final int index;
  final _ExerciseSetDraft set;
  final List<String> exerciseSuggestions;
  final AppLocalizations l10n;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Autocomplete<String>(
            textEditingController: set.exercise,
            focusNode: set.exerciseFocusNode,
            optionsBuilder: (value) {
              final query = value.text.trim().toLowerCase();
              if (query.isEmpty) return const Iterable<String>.empty();
              return exerciseSuggestions.where(
                (exercise) => exercise.toLowerCase().contains(query),
              );
            },
            onSelected: (exercise) => set.exercise.text = exercise,
            fieldViewBuilder: (_, controller, focusNode, _) => TextField(
              key: Key('workout-set-exercise-$index'),
              controller: controller,
              focusNode: focusNode,
              maxLength: 120,
              decoration: InputDecoration(labelText: l10n.workoutSetExercise),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: TextField(
            key: Key('workout-set-repetitions-$index'),
            controller: set.repetitions,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l10n.workoutSetRepetitions),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: TextField(
            key: Key('workout-set-weight-$index'),
            controller: set.weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.workoutSetWeightKg),
          ),
        ),
        IconButton(
          key: Key('workout-remove-set-$index'),
          tooltip: l10n.workoutRemoveSet,
          onPressed: onRemove,
          icon: const Icon(Icons.remove_circle_outline),
        ),
      ],
    ),
  );
}
