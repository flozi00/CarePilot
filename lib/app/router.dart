import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/application/carepilot_controller.dart';
import '../core/widgets/async_snapshot_view.dart';
import '../features/activity/presentation/activity_screen.dart';
import '../features/capture/presentation/capture_screen.dart';
import '../features/medication/presentation/medication_screen.dart';
import '../features/nutrition/presentation/nutrition_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/today/presentation/today_screen.dart';
import '../features/trends/presentation/trends_screen.dart';
import 'shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/boot',
    redirect: (context, state) {
      final appState = ref.read(carePilotControllerProvider);
      if (appState.isLoading || appState.hasError) return null;
      final completed = appState.value?.profile?.completed == true;
      final booting = state.matchedLocation == '/boot';
      final onboarding = state.matchedLocation == '/onboarding';
      if (!completed && !onboarding) return '/onboarding';
      if (completed && (onboarding || booting)) return '/home/0';
      return null;
    },
    routes: [
      GoRoute(
        path: '/boot',
        builder: (_, _) => Scaffold(
          body: AsyncSnapshotView(
            builder: (_, _) =>
                const Center(child: CircularProgressIndicator.adaptive()),
          ),
        ),
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/home/:index',
        builder: (context, state) {
          final index = int.tryParse(state.pathParameters['index'] ?? '') ?? 0;
          return AppShell(index: index.clamp(0, 5), child: _screen(index));
        },
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    ],
    errorBuilder: (_, _) => const Scaffold(
      body: Center(child: Text('Navigation ist derzeit nicht verfügbar.')),
    ),
  );
  ref.listen(carePilotControllerProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

Widget _screen(int index) => switch (index) {
  0 => const TodayScreen(),
  1 => const CaptureScreen(),
  2 => const NutritionScreen(),
  3 => const MedicationScreen(),
  4 => const ActivityScreen(),
  5 => const TrendsScreen(),
  _ => const TodayScreen(),
};
