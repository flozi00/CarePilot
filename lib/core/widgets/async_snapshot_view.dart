import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/carepilot_controller.dart';
import '../storage/carepilot_database.dart';

class AsyncSnapshotView extends ConsumerWidget {
  const AsyncSnapshotView({required this.builder, super.key});

  final Widget Function(BuildContext context, AppSnapshot snapshot) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(carePilotControllerProvider);
    return state.when(
      data: (snapshot) => builder(context, snapshot),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 16),
              Text(
                error is StorageOpenException
                    ? 'Der verschlüsselte Datenspeicher konnte nicht geöffnet werden.'
                    : 'CarePilot konnte nicht vollständig gestartet werden.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Für den internen App-Speicher ist keine separate Speicherfreigabe nötig. Die Daten bleiben unverändert.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Fehlercode: ${error is StorageOpenException ? error.diagnosticCode : 'CP-STARTUP'}',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(carePilotControllerProvider),
                child: const Text('Erneut versuchen'),
              ),
              if (_canResetStorage(error)) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _resetStorage(context, ref),
                  child: const Text('Lokalen Speicher zurücksetzen'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  bool _canResetStorage(Object error) =>
      error is StorageOpenException &&
      (error.stage == StorageFailureStage.databaseOpen ||
          error.stage == StorageFailureStage.encryptionCheck);

  Future<void> _resetStorage(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lokalen Speicher zurücksetzen?'),
        content: const Text(
          'Dadurch werden der nicht lesbare Datenspeicher und alle lokalen '
          'CarePilot-Daten dauerhaft gelöscht. Nutze dies nur, wenn kein '
          'wiederherstellbares Backup vorhanden ist.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Daten löschen und neu starten'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(carePilotControllerProvider.notifier).resetAllData();
    }
  }
}
