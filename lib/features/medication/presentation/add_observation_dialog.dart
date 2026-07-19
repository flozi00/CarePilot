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
  final _textFocusNode = FocusNode();
  var _severity = 2.0;
  var _recordedAt = DateTime.now();
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _recordedAt = _latestAllowedObservationAt(DateTime.now());
  }

  @override
  void dispose() {
    _text.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final suggestions = _observationSuggestions(
      ref.watch(carePilotControllerProvider).value?.medicationObservations ??
          const [],
    );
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
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    key: const Key('observation-recorded-at'),
                    onPressed: _saving ? null : _pickRecordedAt,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      l10n.observationRecordedAt(_recordedAtLabel(context)),
                    ),
                  ),
                  Text(
                    l10n.observationRecordedAtHelp,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Autocomplete<String>(
                    textEditingController: _text,
                    focusNode: _textFocusNode,
                    optionsBuilder: (value) {
                      final query = value.text.trim().toLowerCase();
                      return suggestions.where(
                        (suggestion) =>
                            query.isEmpty ||
                            suggestion.toLowerCase().contains(query),
                      );
                    },
                    onSelected: (suggestion) => _text.text = suggestion,
                    fieldViewBuilder: (_, controller, focusNode, _) =>
                        TextField(
                          controller: controller,
                          focusNode: focusNode,
                          maxLength: 1000,
                          minLines: 3,
                          maxLines: 6,
                          decoration: InputDecoration(
                            labelText: l10n.observationOrPossibleSymptom,
                          ),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.observationBurdenLow,
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        l10n.observationBurdenHigh,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  Text(
                    l10n.observationSafetyNote,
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
    if (!widget.medication.allowsObservationAt(_recordedAt)) {
      _showError(l10n.observationOutsidePlanWindow);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveMedicationObservation(
            MedicationObservation(
              id: const Uuid().v7(),
              medicationId: widget.medication.id,
              recordedAt: _recordedAt,
              text: value,
              severity: severity,
            ),
          );
      if (mounted) Navigator.pop(context);
    } on MedicationObservationOutsidePlanWindow {
      if (mounted) _showError(l10n.observationOutsidePlanWindow);
    } on Object catch (_) {
      if (mounted) {
        _showError(l10n.medicationSaveFailed);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _recordedAtLabel(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    return '${material.formatMediumDate(_recordedAt)} · '
        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(_recordedAt))}';
  }

  Future<void> _pickRecordedAt() async {
    if (_saving) return;
    final now = DateTime.now();
    final firstDate = _firstObservationDate();
    final lastDate = _lastObservationDate(now);
    if (firstDate.isAfter(lastDate)) {
      _showError(AppLocalizations.of(context)!.observationOutsidePlanWindow);
      return;
    }
    final initialDate = _recordedAt.isBefore(firstDate)
        ? firstDate
        : _recordedAt.isAfter(lastDate)
        ? lastDate
        : _recordedAt;
    final date = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: initialDate,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recordedAt),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final l10n = AppLocalizations.of(context)!;
    if (selected.isAfter(now)) {
      _showError(l10n.observationRecordedAtFutureError);
      return;
    }
    if (!widget.medication.allowsObservationAt(selected)) {
      _showError(l10n.observationOutsidePlanWindow);
      return;
    }
    setState(() => _recordedAt = selected);
  }

  DateTime _lastObservationDate(DateTime now) {
    final latest = _latestAllowedObservationAt(now);
    return DateTime(latest.year, latest.month, latest.day);
  }

  DateTime _latestAllowedObservationAt(DateTime now) {
    var latest = now;
    final archive = widget.medication.archivedAt?.toLocal();
    if (archive != null && !archive.isAfter(latest)) {
      // The picker has minute precision, so choose the preceding minute to
      // remain strictly before the archive instant.
      latest = archive.subtract(const Duration(minutes: 1));
    }
    final end = widget.medication.endDate;
    if (end != null) {
      final endOfDay = DateTime(end.year, end.month, end.day, 23, 59);
      if (endOfDay.isBefore(latest)) latest = endOfDay;
    }
    return latest;
  }

  DateTime _firstObservationDate() {
    final start = widget.medication.startDate;
    final first = start == null
        ? widget.medication.createdAt.toLocal()
        : DateTime(start.year, start.month, start.day);
    return DateTime(first.year, first.month, first.day);
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  List<String> _observationSuggestions(
    Iterable<MedicationObservation> observations,
  ) {
    final recent =
        observations
            .where(
              (observation) => observation.medicationId == widget.medication.id,
            )
            .toList()
          ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    final seen = <String>{};
    final suggestions = <String>[];
    for (final observation in recent) {
      final text = observation.text.trim();
      if (text.isEmpty || !seen.add(text.toLowerCase())) continue;
      suggestions.add(text);
      if (suggestions.length == 8) break;
    }
    return suggestions;
  }
}
