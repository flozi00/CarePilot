import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';

class LabResultsScreen extends ConsumerWidget {
  const LabResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.labResultsTitle)),
      body: AsyncSnapshotView(
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(l10n.labResultsDisclosure),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const _AddLabResultDialog(),
              ),
              icon: const Icon(Icons.add),
              label: Text(l10n.transferLabValue),
            ),
            const SizedBox(height: 16),
            if (snapshot.labResults.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(l10n.noLabResults),
                ),
              )
            else
              ...snapshot.labResults.map(
                (result) => Card(
                  child: ListTile(
                    leading: Icon(
                      result.outsideProvidedRange == true
                          ? Icons.info_outline
                          : Icons.science_outlined,
                    ),
                    title: Text(result.testName),
                    subtitle: Text(
                      l10n.labResultDetails(
                        DateFormat.yMd(
                          l10n.localeName,
                        ).format(result.collectedAt.toLocal()),
                        result.source,
                        _range(l10n, result),
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.labResultValue(
                            _formatNumber(l10n, result.value),
                            result.unit,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.deleteLabResult,
                          onPressed: () => ref
                              .read(carePilotControllerProvider.notifier)
                              .deleteLabResult(result),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text(l10n.labResultOutsideNote, style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  static String _range(AppLocalizations l10n, LabResult result) {
    if (result.referenceMinimum == null && result.referenceMaximum == null) {
      return '';
    }
    final minimum = result.referenceMinimum == null
        ? '–∞'
        : _formatNumber(l10n, result.referenceMinimum!);
    final maximum = result.referenceMaximum == null
        ? '∞'
        : _formatNumber(l10n, result.referenceMaximum!);
    return l10n.labResultRange(minimum, maximum, result.unit);
  }

  static String _formatNumber(AppLocalizations l10n, num value) {
    final formatter = NumberFormat.decimalPattern(l10n.localeName)
      ..maximumFractionDigits = 12;
    return formatter.format(value);
  }
}

class _AddLabResultDialog extends ConsumerStatefulWidget {
  const _AddLabResultDialog();

  @override
  ConsumerState<_AddLabResultDialog> createState() =>
      _AddLabResultDialogState();
}

class _AddLabResultDialogState extends ConsumerState<_AddLabResultDialog> {
  final _name = TextEditingController();
  final _value = TextEditingController();
  final _unit = TextEditingController();
  final _minimum = TextEditingController();
  final _maximum = TextEditingController();
  final _source = TextEditingController();
  var _collectedAt = DateTime.now();
  var _sourceInitialized = false;
  var _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_sourceInitialized) {
      _source.text = AppLocalizations.of(context)!.labResultDefaultSource;
      _sourceInitialized = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    _unit.dispose();
    _minimum.dispose();
    _maximum.dispose();
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.transferLabValueTitle),
        content: IgnorePointer(
          key: const Key('lab-result-form-lock'),
          ignoring: _saving,
          child: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _name,
                    maxLength: 160,
                    decoration: InputDecoration(labelText: l10n.labResultName),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _value,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.labResultValueLabel,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _unit,
                          maxLength: 40,
                          decoration: InputDecoration(
                            labelText: l10n.labResultUnit,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _minimum,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.labResultMinimumOptional,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _maximum,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.labResultMaximumOptional,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: _source,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: l10n.labResultSource,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      DateFormat.yMd(
                        l10n.localeName,
                      ).format(_collectedAt.toLocal()),
                    ),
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
            onPressed: _saving ? null : _save,
            child: Text(l10n.saveLocally),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    if (_saving) return;
    final value = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialDate: _collectedAt,
    );
    if (!mounted || _saving || value == null) return;
    setState(() => _collectedAt = value);
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context)!;
    double? number(String text) =>
        double.tryParse(text.trim().replaceAll(',', '.'));
    final name = _name.text.trim();
    final unit = _unit.text.trim();
    final source = _source.text.trim();
    final value = number(_value.text);
    final minimumText = _minimum.text.trim();
    final maximumText = _maximum.text.trim();
    final minimum = minimumText.isEmpty ? null : number(minimumText);
    final maximum = maximumText.isEmpty ? null : number(maximumText);
    final collectedAt = _collectedAt;
    if (name.isEmpty ||
        unit.isEmpty ||
        source.isEmpty ||
        value == null ||
        !value.isFinite ||
        (minimum != null && !minimum.isFinite) ||
        (maximum != null && !maximum.isFinite) ||
        (minimum != null && maximum != null && minimum > maximum)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.labResultInvalid)));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveLabResult(
            LabResult(
              id: const Uuid().v7(),
              testName: name,
              value: value,
              unit: unit,
              collectedAt: collectedAt,
              source: source,
              referenceMinimum: minimum,
              referenceMaximum: maximum,
            ),
          );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
