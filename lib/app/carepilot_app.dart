import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../core/security/app_lock_gate.dart';
import 'router.dart';
import 'theme.dart';

class CarePilotApp extends ConsumerWidget {
  const CarePilotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'CarePilot',
      debugShowCheckedModeBanner: false,
      theme: buildCarePilotTheme(Brightness.light),
      darkTheme: buildCarePilotTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
