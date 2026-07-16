import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';

class LabResultsScreen extends ConsumerWidget {
  const LabResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Laborwerte dokumentieren')),
    body: AsyncSnapshotView(
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'CarePilot speichert den abgelesenen Wert und den Referenzbereich des konkreten Labors. Die App interpretiert keine Diagnose, überträgt keine Bereiche zwischen Laboren und empfiehlt keine Therapieänderung.',
              ),
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddLabResultDialog(),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Wert manuell übertragen'),
          ),
          const SizedBox(height: 16),
          if (snapshot.labResults.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('Noch keine Laborwerte lokal dokumentiert.'),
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
                    '${DateFormat.yMd('de').format(result.collectedAt)} · Quelle: ${result.source}${_range(result)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${result.value} ${result.unit}'),
                      IconButton(
                        tooltip: 'Wert löschen',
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
          const Text(
            '„Außerhalb“ bedeutet nur: außerhalb des von dir eingetragenen Laborbereichs. Ursachen und Handlungsbedarf müssen fachlich beurteilt werden.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    ),
  );

  static String _range(LabResult result) {
    if (result.referenceMinimum == null && result.referenceMaximum == null) {
      return '';
    }
    final minimum = result.referenceMinimum?.toString() ?? '–∞';
    final maximum = result.referenceMaximum?.toString() ?? '∞';
    return ' · Laborbereich $minimum–$maximum ${result.unit}';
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
  final _source = TextEditingController(text: 'Manuell vom Laborbefund');
  var _collectedAt = DateTime.now();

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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Laborwert übertragen'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'Bezeichnung'),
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
                    decoration: const InputDecoration(labelText: 'Wert'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'Einheit'),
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
                    decoration: const InputDecoration(
                      labelText: 'Labor-Minimum (optional)',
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
                    decoration: const InputDecoration(
                      labelText: 'Labor-Maximum (optional)',
                    ),
                  ),
                ),
              ],
            ),
            TextField(
              controller: _source,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Quelle/Labor'),
            ),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(DateFormat.yMd('de').format(_collectedAt)),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(onPressed: _save, child: const Text('Lokal speichern')),
    ],
  );

  Future<void> _pickDate() async {
    final value = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialDate: _collectedAt,
    );
    if (value != null) setState(() => _collectedAt = value);
  }

  Future<void> _save() async {
    double? number(String text) =>
        double.tryParse(text.trim().replaceAll(',', '.'));
    final value = number(_value.text);
    final minimum = _minimum.text.trim().isEmpty ? null : number(_minimum.text);
    final maximum = _maximum.text.trim().isEmpty ? null : number(_maximum.text);
    if (_name.text.trim().isEmpty ||
        _unit.text.trim().isEmpty ||
        _source.text.trim().isEmpty ||
        value == null ||
        !value.isFinite ||
        (minimum != null && !minimum.isFinite) ||
        (maximum != null && !maximum.isFinite) ||
        (minimum != null && maximum != null && minimum > maximum)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wert, Einheit und Laborbereich prüfen.')),
      );
      return;
    }
    await ref
        .read(carePilotControllerProvider.notifier)
        .saveLabResult(
          LabResult(
            id: const Uuid().v7(),
            testName: _name.text.trim(),
            value: value,
            unit: _unit.text.trim(),
            collectedAt: _collectedAt,
            source: _source.text.trim(),
            referenceMinimum: minimum,
            referenceMaximum: maximum,
          ),
        );
    if (mounted) Navigator.pop(context);
  }
}
