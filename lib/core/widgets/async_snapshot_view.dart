import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/carepilot_controller.dart';

class AsyncSnapshotView extends ConsumerWidget {
  const AsyncSnapshotView({required this.builder, super.key});

  final Widget Function(BuildContext context, AppSnapshot snapshot) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(carePilotControllerProvider);
    return state.when(
      data: (snapshot) => builder(context, snapshot),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 16),
              const Text(
                'Der lokale Datenspeicher konnte nicht geöffnet werden.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Die Daten bleiben unverändert. Bitte entsperre das Gerät und versuche es erneut.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(carePilotControllerProvider),
                child: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
