import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/carepilot_controller.dart';

class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _authenticating = false;
  bool _attemptedAutomatically = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final service = ref.read(appLockServiceProvider);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      service.lock();
      _attemptedAutomatically = false;
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      _unlock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(carePilotControllerProvider).value;
    final enabled = snapshot?.appLockEnabled == true;
    final service = ref.read(appLockServiceProvider);
    if (!enabled || service.isUnlocked) return widget.child;
    if (!_authenticating && !_attemptedAutomatically) {
      _attemptedAutomatically = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.health_and_safety_outlined,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'CarePilot ist gesperrt',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _message ??
                        'Entsperre die App mit der eingerichteten Gerätesperre.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _authenticating ? null : _unlock,
                    icon: _authenticating
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_open),
                    label: const Text('Entsperren'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unlock() async {
    if (!mounted || _authenticating) return;
    final snapshot = ref.read(carePilotControllerProvider).value;
    if (snapshot?.appLockEnabled != true) return;
    setState(() {
      _authenticating = true;
      _message = null;
    });
    final unlocked = await ref.read(appLockServiceProvider).authenticate();
    if (!mounted) return;
    setState(() {
      _authenticating = false;
      if (!unlocked) {
        _message =
            'Entsperren nicht möglich. Prüfe die Gerätesperre und versuche es erneut.';
      }
    });
  }
}
