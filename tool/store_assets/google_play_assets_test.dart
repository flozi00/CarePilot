import 'dart:io';
import 'dart:ui' as ui;

import 'package:carepilot/app/theme.dart';
import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/medication/presentation/medication_screen.dart';
import 'package:carepilot/features/nutrition/presentation/nutrition_screen.dart';
import 'package:carepilot/features/today/presentation/today_screen.dart';
import 'package:carepilot/features/trends/presentation/trends_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _captureKey = Key('google-play-capture');
const _screenshotSize = Size(540, 960);
const _tabletScreenshotSize = Size(960, 540);
const _brandTeal = Color(0xFF216E61);
const _brandDarkTeal = Color(0xFF0D4E47);
const _brandMint = Color(0xFF9DDCCF);
const _brandYellow = Color(0xFFF3C969);
const _brandMist = Color(0xFFE5F2EE);

final _outputDirectory = Directory(
  '${Directory.current.path}/docs/store-assets/google-play/de-DE',
);

void main() {
  setUpAll(() async {
    _outputDirectory.createSync(recursive: true);
    await _loadStoreFonts();
  });

  testWidgets('exports the Google Play app icon', (tester) async {
    _outputDirectory.createSync(recursive: true);
    await _capture(
      tester,
      logicalSize: const Size.square(512),
      pixelRatio: 1,
      fileName: 'app-icon-512.png',
      child: const ColoredBox(
        color: _brandTeal,
        child: Image(
          image: AssetImage('assets/branding/images/app_icon_master.png'),
          fit: BoxFit.cover,
        ),
      ),
    );
  });

  testWidgets('exports the Google Play feature graphic', (tester) async {
    await _capture(
      tester,
      logicalSize: const Size(1024, 500),
      pixelRatio: 1,
      fileName: 'feature-graphic-1024x500.jpg',
      child: const Directionality(
        textDirection: TextDirection.ltr,
        child: _FeatureGraphic(),
      ),
    );
  });

  testWidgets('exports the Today store screenshot', (tester) async {
    await _captureStoreScreenshot(
      tester,
      fileName: '01-heute-1080x1920.jpg',
      title: 'Dein Tag auf einen Blick',
      subtitle: 'Ernährung, Wasser, Medikamente und Aktivität',
      screen: const TodayScreen(),
    );
  });

  testWidgets('exports the Nutrition store screenshot', (tester) async {
    await _captureStoreScreenshot(
      tester,
      fileName: '02-ernaehrung-1080x1920.jpg',
      title: 'Ernährung einfach dokumentieren',
      subtitle: 'Mahlzeiten, Wasser und Nährwerte',
      screen: NutritionScreen(now: () => DateTime(2026, 7, 24, 12)),
    );
  });

  testWidgets('exports the Medication store screenshot', (tester) async {
    await _captureStoreScreenshot(
      tester,
      fileName: '03-medikamente-1080x1920.jpg',
      title: 'Medikamentenpläne im Blick',
      subtitle: 'Erinnern und Einnahmen dokumentieren',
      screen: const MedicationScreen(),
    );
  });

  testWidgets('exports the Trends store screenshot', (tester) async {
    await _captureStoreScreenshot(
      tester,
      fileName: '04-trends-1080x1920.jpg',
      title: 'Trends neutral einordnen',
      subtitle: 'Gewicht, Aktivität und lokale Berichte',
      screen: const TrendsScreen(),
    );
  });

  testWidgets('exports the 7-inch tablet Today screenshot', (tester) async {
    await _captureTabletStoreScreenshot(
      tester,
      fileName: 'tablet-7-heute-1920x1080.jpg',
      title: 'Dein Tag auf einen Blick',
      subtitle: 'Lokale Daten, klare Übersicht',
      screen: const TodayScreen(),
    );
  });

  testWidgets('exports the 10-inch tablet Nutrition screenshot', (
    tester,
  ) async {
    await _captureTabletStoreScreenshot(
      tester,
      fileName: 'tablet-10-ernaehrung-1920x1080.jpg',
      title: 'Ernährung einfach dokumentieren',
      subtitle: 'Mahlzeiten und Nährwerte übersichtlich erfassen',
      screen: NutritionScreen(now: () => DateTime(2026, 7, 24, 12)),
    );
  });
}

Future<void> _loadStoreFonts() async {
  final flutterExecutable = File(
    File(
      (Process.runSync('which', ['flutter']).stdout as String).trim(),
    ).resolveSymbolicLinksSync(),
  );
  final flutterRoot = flutterExecutable.parent.parent.path;
  final fontDirectory = '$flutterRoot/bin/cache/artifacts/material_fonts';

  final roboto = FontLoader('Roboto')
    ..addFont(_fontData('$fontDirectory/Roboto-Regular.ttf'))
    ..addFont(_fontData('$fontDirectory/Roboto-Medium.ttf'))
    ..addFont(_fontData('$fontDirectory/Roboto-Bold.ttf'));
  final materialIcons = FontLoader('MaterialIcons')
    ..addFont(_fontData('$fontDirectory/MaterialIcons-Regular.otf'));
  await Future.wait([roboto.load(), materialIcons.load()]);
}

Future<ByteData> _fontData(String path) async =>
    ByteData.sublistView(File(path).readAsBytesSync());

Future<void> _captureStoreScreenshot(
  WidgetTester tester, {
  required String fileName,
  required String title,
  required String subtitle,
  required Widget screen,
}) => _capture(
  tester,
  logicalSize: _screenshotSize,
  pixelRatio: 2,
  fileName: fileName,
  child: ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(_StoreAssetController.new),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildCarePilotTheme(Brightness.light),
      home: Scaffold(
        body: Column(
          children: [
            _ScreenshotHeader(title: title, subtitle: subtitle),
            Expanded(child: screen),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _captureTabletStoreScreenshot(
  WidgetTester tester, {
  required String fileName,
  required String title,
  required String subtitle,
  required Widget screen,
}) => _capture(
  tester,
  logicalSize: _tabletScreenshotSize,
  pixelRatio: 2,
  fileName: fileName,
  child: ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(_StoreAssetController.new),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildCarePilotTheme(Brightness.light),
      home: Scaffold(
        body: Column(
          children: [
            _TabletScreenshotHeader(title: title, subtitle: subtitle),
            Expanded(child: screen),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _capture(
  WidgetTester tester, {
  required Size logicalSize,
  required double pixelRatio,
  required String fileName,
  required Widget child,
}) async {
  tester.printToConsole('Rendering $fileName');
  await tester.binding.setSurfaceSize(logicalSize);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _captureKey,
      child: SizedBox.fromSize(size: logicalSize, child: child),
    ),
  );
  await tester.pump();
  final context = tester.element(find.byKey(_captureKey));
  await tester.runAsync(() async {
    await Future.wait([
      precacheImage(
        const AssetImage('assets/branding/images/carepilot_mark.png'),
        context,
      ),
      precacheImage(
        const AssetImage('assets/branding/images/app_icon_master.png'),
        context,
      ),
    ]);
  });
  await tester.pump(const Duration(milliseconds: 500));
  tester.printToConsole('Encoding $fileName');

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) {
      throw StateError('Could not encode $fileName as PNG.');
    }
    return data.buffer.asUint8List();
  });
  if (bytes == null) {
    throw StateError('Could not encode $fileName as PNG.');
  }
  final outputPath = '${_outputDirectory.path}/$fileName';
  if (fileName.endsWith('.jpg')) {
    final temporaryPng = '$outputPath.source.png';
    File(temporaryPng).writeAsBytesSync(bytes, flush: true);
    final result = Process.runSync('/usr/bin/sips', [
      '-s',
      'format',
      'jpeg',
      '-s',
      'formatOptions',
      '95',
      temporaryPng,
      '--out',
      outputPath,
    ]);
    File(temporaryPng).deleteSync();
    if (result.exitCode != 0) {
      throw StateError('Could not convert $fileName to opaque JPEG.');
    }
  } else {
    File(outputPath).writeAsBytesSync(bytes, flush: true);
  }
  tester.printToConsole('Wrote $fileName');
}

class _ScreenshotHeader extends StatelessWidget {
  const _ScreenshotHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    height: 148,
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [_brandDarkTeal, _brandTeal],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                maxLines: 2,
                style: const TextStyle(
                  color: _brandMist,
                  fontSize: 14,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TabletScreenshotHeader extends StatelessWidget {
  const _TabletScreenshotHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    height: 100,
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [_brandDarkTeal, _brandTeal],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            height: 1.05,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          maxLines: 1,
          style: const TextStyle(
            color: _brandMist,
            fontSize: 14,
            height: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _FeatureGraphic extends StatelessWidget {
  const _FeatureGraphic();

  @override
  Widget build(BuildContext context) => Material(
    color: _brandTeal,
    child: Stack(
      children: [
        const Positioned(
          left: -110,
          top: -150,
          child: _FeatureCircle(size: 360, color: _brandMint),
        ),
        const Positioned(
          right: -70,
          bottom: -170,
          child: _FeatureCircle(size: 390, color: _brandYellow),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(70, 54, 54, 54),
          child: Row(
            children: [
              const Expanded(
                flex: 6,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dein lokaler\nHealth Copilot',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 52,
                        height: 1.04,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 22),
                    Text(
                      'Ernährung  ·  Medikamente  ·  Aktivität',
                      style: TextStyle(
                        color: _brandMist,
                        fontSize: 21,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 32),
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(72),
                  ),
                  child: const Image(
                    image: AssetImage(
                      'assets/branding/images/carepilot_mark.png',
                    ),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FeatureCircle extends StatelessWidget {
  const _FeatureCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.18),
      shape: BoxShape.circle,
    ),
  );
}

class _StoreAssetController extends CarePilotController {
  @override
  Future<AppSnapshot> build() async => _storeSnapshot;
}

final _profile = UserProfile(
  id: 'store-profile',
  goal: 'Wohlbefinden dokumentieren',
  diet: 'Mischkost',
  activityLevel: 'Moderat',
  caloriesVisible: true,
  completed: true,
  calorieTarget: 2200,
  proteinTarget: 90,
  fiberTarget: 30,
  macroSplit: MacroSplit(proteinPercent: 25, carbsPercent: 45, fatPercent: 30),
);

const _oatmeal = Food(
  id: 'oatmeal',
  name: 'Haferbrei mit Beeren',
  energyKcal: 370,
  proteinG: 12,
  carbsG: 60,
  fatG: 7,
  fiberG: 10,
  confidence: DataConfidence.manufacturer,
  source: 'Herstellerangabe',
);

const _yogurt = Food(
  id: 'yogurt',
  name: 'Naturjoghurt',
  energyKcal: 65,
  proteinG: 4,
  carbsG: 5,
  fatG: 3,
  fiberG: 0,
  confidence: DataConfidence.verified,
  source: 'CarePilot-Katalog',
);

final _morningMedication = Medication(
  id: 'morning',
  name: 'Morgenmedikation',
  ingredients: const [
    MedicationIngredient(name: 'Beispielwirkstoff', amount: 10, unit: 'mg'),
  ],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime.utc(2026, 1, 1),
  prescriber: 'Beispielpraxis',
);

final _eveningSupplement = Medication(
  id: 'evening',
  name: 'Vitamin D',
  ingredients: const [
    MedicationIngredient(name: 'Vitamin D3', amount: 1000, unit: 'I.E.'),
  ],
  scheduleHour: 20,
  scheduleMinute: 0,
  isSupplement: true,
  createdAt: DateTime.utc(2026, 1, 1),
);

final _weight = HealthSample(
  id: 'weight',
  type: HealthMetricType.weight,
  value: 78.4,
  unit: 'kg',
  start: DateTime(2026, 7, 24, 8),
  end: DateTime(2026, 7, 24, 8),
  source: 'manual',
  importedAt: DateTime(2026, 7, 24, 8, 1),
  confidence: DataConfidence.verified,
);

final _weightMiddle = HealthSample(
  id: 'weight-middle',
  type: HealthMetricType.weight,
  value: 78.7,
  unit: 'kg',
  start: DateTime(2026, 7, 21, 8),
  end: DateTime(2026, 7, 21, 8),
  source: 'manual',
  importedAt: DateTime(2026, 7, 21, 8, 1),
  confidence: DataConfidence.verified,
);

final _weightOlder = HealthSample(
  id: 'weight-older',
  type: HealthMetricType.weight,
  value: 79.1,
  unit: 'kg',
  start: DateTime(2026, 7, 18, 8),
  end: DateTime(2026, 7, 18, 8),
  source: 'manual',
  importedAt: DateTime(2026, 7, 18, 8, 1),
  confidence: DataConfidence.verified,
);

final _weightOldest = HealthSample(
  id: 'weight-oldest',
  type: HealthMetricType.weight,
  value: 79.3,
  unit: 'kg',
  start: DateTime(2026, 7, 15, 8),
  end: DateTime(2026, 7, 15, 8),
  source: 'manual',
  importedAt: DateTime(2026, 7, 15, 8, 1),
  confidence: DataConfidence.verified,
);

final _sleep = HealthSample(
  id: 'sleep',
  type: HealthMetricType.sleep,
  value: 7.6,
  unit: 'Stunden',
  start: DateTime(2026, 7, 23, 23),
  end: DateTime(2026, 7, 24, 6, 36),
  source: 'Health Connect',
  importedAt: DateTime(2026, 7, 24, 6, 37),
  confidence: DataConfidence.verified,
);

final _steps = HealthSample(
  id: 'steps',
  type: HealthMetricType.steps,
  value: 6240,
  unit: 'Schritte',
  start: DateTime(2026, 7, 24),
  end: DateTime(2026, 7, 24, 12),
  source: 'Health Connect',
  importedAt: DateTime(2026, 7, 24, 12, 1),
  confidence: DataConfidence.verified,
);

final _measurement = BodyMeasurement(
  id: 'waist',
  type: BodyMeasurementType.waist,
  centimeters: 82,
  recordedAt: DateTime(2026, 7, 24, 8),
);

final _storeSnapshot = AppSnapshot(
  profile: _profile,
  foods: const [_oatmeal, _yogurt],
  favoriteFoodIds: const {'oatmeal'},
  recentFoods: const [_oatmeal, _yogurt],
  meals: [
    Meal(
      id: 'breakfast',
      eatenAt: DateTime(2026, 7, 24, 8),
      label: 'Frühstück',
      items: const [MealItem(food: _oatmeal, grams: 100)],
      slot: MealSlot.breakfast,
    ),
    Meal(
      id: 'lunch',
      eatenAt: DateTime(2026, 7, 24, 12),
      label: 'Mittagessen',
      items: const [MealItem(food: _yogurt, grams: 150)],
      slot: MealSlot.lunch,
    ),
  ],
  nutrition: const NutritionSummary(
    energyKcal: 1260,
    proteinG: 62,
    carbsG: 148,
    fatG: 39,
    fiberG: 24,
    mealCount: 2,
    micronutrients: {
      NutrientType.calcium: 620,
      NutrientType.iron: 10,
      NutrientType.vitaminC: 80,
    },
  ),
  fortnightNutrition: const NutritionSummary(
    micronutrients: {
      NutrientType.calcium: 720,
      NutrientType.iron: 12,
      NutrientType.vitaminC: 92,
    },
  ),
  waterIntakeMl: 1500,
  waterReminderEnabled: true,
  waterReminderHour: 10,
  waterReminderMinute: 0,
  mealLoggingReminderEnabled: true,
  mealLoggingReminderHour: 19,
  mealLoggingReminderMinute: 0,
  weighInReminderEnabled: true,
  weighInReminderWeekday: 1,
  weighInReminderHour: 8,
  weighInReminderMinute: 0,
  fastingPlan: null,
  loggingConsistency: null,
  consistencyOverviewEnabled: false,
  nutritionDayType: NutritionDayType.regular,
  recipes: const [],
  pantryItems: const [],
  medications: [_morningMedication, _eveningSupplement],
  medicationObservations: const [],
  labResults: const [],
  intakeStatus: const {},
  safetyAssessments: const [],
  healthSamples: [_sleep, _steps],
  weightHistory: [_weightOldest, _weightOlder, _weightMiddle, _weight],
  bodyMeasurements: [_measurement],
  shoppingScans: const [],
  manualWorkouts: const [],
  availableHealthSources: const {},
  preferredHealthSources: const {},
  recommendations: [
    Recommendation(
      id: 'quality-store',
      kind: RecommendationKind.dataQuality,
      title: 'Datenbasis vervollständigen',
      explanation: 'Dokumentiere deinen Tag Schritt für Schritt.',
      action: 'Erfasse deine nächste Mahlzeit oder dein Energielevel.',
      priority: 70,
      generatedAt: DateTime(2026, 7, 24, 12),
      sources: const ['Lokale Datenqualitätsprüfung'],
      limitations: const ['Keine Schlussfolgerung aus fehlenden Daten'],
    ),
  ],
  weeklyReport: WeeklyReport(
    start: DateTime(2026, 7, 18),
    end: DateTime(2026, 7, 24),
    averageEnergy: 2050,
    averageProtein: 88,
    averageFiber: 29,
    adherencePercent: 86,
    adherenceAssessable: true,
    mealDays: 6,
    priorities: const ['Proteinversorgung regelmäßig ergänzen'],
    limitations: const ['1 Lebensmittel wurde geschätzt'],
  ),
  openFoodFactsEnabled: false,
  appLockEnabled: true,
  externalAiEnabled: false,
  externalAiEndpoint: '',
  externalAiModel: '',
  hasExternalAiCredential: false,
  safetyPackVerifierConfigured: false,
  safetyPackCurrent: false,
  safetyRuleCount: 0,
  safetyPackVersion: null,
);
