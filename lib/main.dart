import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/carepilot_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['CarePilot'],
      await rootBundle.loadString('LICENSE'),
    );
    yield LicenseEntryWithLineBreaks(
      const ['CarePilot NOTICE'],
      await rootBundle.loadString('NOTICE'),
    );
  });
  runApp(const ProviderScope(child: CarePilotApp()));
}
