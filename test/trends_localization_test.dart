import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/trends/presentation/lab_results_screen.dart';
import 'package:carepilot/features/trends/presentation/trends_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

void main() {
  test('trend and laboratory messages provide DE and EN plural forms', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    expect(german.labResultsAction(1), '1 Laborwert anzeigen');
    expect(english.labResultsAction(2), 'Show 2 laboratory values');
    expect(english.cycleTrackingAction(2), 'Cycle tracking (2)');
    expect(german.trendEstimatedFoods(2), '2 Lebensmittel wurden geschätzt');
    expect(english.trendEstimatedFoods(1), '1 food was estimated');
    expect(german.bodyMeasurementNeutralNote, contains('keine Bewertung'));
    expect(english.bodyMeasurementNeutralNote, contains('not an evaluation'));
    expect(english.labResultOutsideNote, contains('professional assessment'));
  });

  testWidgets(
    'trends use English labels, numbers, and neutral measurement UI',
    (tester) async {
      await tester.pumpWidget(_localizedTrends(const Locale('en')));
      await tester.pumpAndSettle();

      expect(find.text('Weight & body data'), findsOneWidget);
      expect(find.text('Body measurements (optional)'), findsOneWidget);
      expect(find.text('Waist: 80.5 cm'), findsOneWidget);
      expect(find.text('Show 1 laboratory value'), findsOneWidget);
      expect(find.text('Priorities'), findsOneWidget);
      expect(find.text('Regularly include a protein source'), findsOneWidget);

      await tester.tap(find.text('Measure'));
      await tester.pumpAndSettle();
      expect(find.text('Record body measurement'), findsOneWidget);
      expect(find.text('Measurement site'), findsOneWidget);
      expect(
        find.textContaining('not an evaluation of your body'),
        findsOneWidget,
      );

      await tester.tap(find.text('Save locally'));
      await tester.pump();
      expect(find.text('Enter a value between 20 and 300 cm.'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Body measurements (optional)'));
      await tester.pumpAndSettle();
      expect(find.text('Recorded body measurements'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete measurement'));
      await tester.pumpAndSettle();
      expect(find.text('Delete measurement?'), findsOneWidget);
      expect(
        find.text('This local measurement will be permanently removed.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('trends use German labels and locale-aware decimal formatting', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedTrends(const Locale('de')));
    await tester.pumpAndSettle();

    expect(find.text('Gewicht & Körperdaten'), findsOneWidget);
    expect(find.text('Körpermaße (optional)'), findsOneWidget);
    expect(find.text('Taille: 80,5 cm'), findsOneWidget);
    expect(find.text('1 Laborwert anzeigen'), findsOneWidget);
    expect(find.text('Prioritäten'), findsOneWidget);
    expect(find.text('Proteinversorgung regelmäßig ergänzen'), findsOneWidget);
  });

  testWidgets('trends opens the private cycle tracking surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localizedTrends(
        const Locale('en'),
        createController: () => _TrendsController(cycleTrackingEnabled: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cycle tracking (0)'));
    await tester.pumpAndSettle();

    expect(find.text('Cycle tracking'), findsOneWidget);
    expect(
      find.textContaining('Cycle data is encrypted on this device'),
      findsOneWidget,
    );
    expect(find.text('Cross-data comparisons'), findsOneWidget);
  });

  testWidgets('trends hides cycle tracking until it is enabled', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedTrends(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Cycle tracking'), findsNothing);
    expect(find.text('Show 1 laboratory value'), findsOneWidget);
  });

  testWidgets(
    'trends disclose quick totals and mark incomplete nutrients unassessable',
    (tester) async {
      final report = WeeklyReport(
        start: DateTime.utc(2026, 7, 11),
        end: DateTime.utc(2026, 7, 18),
        averageEnergy: 0,
        averageProtein: 0,
        averageFiber: 0,
        adherencePercent: 100,
        adherenceAssessable: true,
        mealDays: 7,
        priorities: const ['Mahlzeiten an mehr Tagen vollständig erfassen'],
        limitations: const [
          'Nicht alle Tage enthalten vollständige Mahlzeiten',
        ],
        quickNutritionEntryCount: 1,
        incompleteQuickNutritionEntryCount: 1,
        hasCompleteEnergyKcalData: true,
        hasCompleteProteinData: false,
        hasCompleteCarbsData: true,
        hasCompleteFatData: true,
      );
      await tester.pumpWidget(
        _localizedTrends(
          const Locale('en'),
          createController: () => _TrendsController(weeklyReport: report),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.notAssessable), findsNWidgets(2));
      await tester.drag(find.byType(Scrollable), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(
        find.text('• ${l10n.trendLimitationQuickNutritionTotals(1)}'),
        findsOneWidget,
      );
      expect(find.text('Record complete meals on more days'), findsOneWidget);
      expect(find.text('0 g/day'), findsNothing);
    },
  );

  testWidgets('priority actions open their relevant logging surface', (
    tester,
  ) async {
    await tester.pumpWidget(_trendsRouter());
    await tester.pumpAndSettle();

    final priority = find.text('Regularly include a protein source');
    await tester.ensureVisible(priority);
    await tester.pumpAndSettle();
    await tester.tap(priority);
    await tester.pumpAndSettle();

    expect(find.text('Nutrition destination'), findsOneWidget);
  });

  testWidgets('laboratory values use English entry labels and validation', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedLabResults(const Locale('en')));
    await tester.pumpAndSettle();

    final date = DateFormat.yMd('en').format(_labResult.collectedAt.toLocal());
    expect(find.text('Record laboratory values'), findsOneWidget);
    expect(find.text('42.5 mg/dL'), findsOneWidget);
    expect(
      find.text(
        '$date · Source: Example laboratory · Laboratory range 20–60 mg/dL',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Delete value'), findsOneWidget);

    await tester.tap(find.text('Enter a laboratory value manually'));
    await tester.pumpAndSettle();
    expect(find.text('Enter laboratory value'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Value'), findsOneWidget);
    expect(find.text('Unit'), findsOneWidget);
    expect(
      find.text('Manually transcribed from laboratory report'),
      findsOneWidget,
    );

    await tester.tap(find.text('Save locally'));
    await tester.pump();
    expect(
      find.text('Check the value, unit, and laboratory range.'),
      findsOneWidget,
    );
  });

  testWidgets('laboratory values use German number and source labels', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedLabResults(const Locale('de')));
    await tester.pumpAndSettle();

    final date = DateFormat.yMd('de').format(_labResult.collectedAt.toLocal());
    expect(find.text('Laborwerte dokumentieren'), findsOneWidget);
    expect(find.text('42,5 mg/dL'), findsOneWidget);
    expect(
      find.text(
        '$date · Quelle: Example laboratory · Laborbereich 20–60 mg/dL',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Wert löschen'), findsOneWidget);
  });

  testWidgets(
    'laboratory save is single-flight and cannot be dismissed while pending',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      final persisted = Completer<void>();
      final controller = _PendingLabController(persisted);
      await tester.pumpWidget(
        _localizedLabResults(
          const Locale('en'),
          createController: () => controller,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enter a laboratory value manually'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'CRP');
      await tester.enterText(fields.at(1), '3.2');
      await tester.enterText(fields.at(2), 'mg/L');

      final save = tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save locally'),
          )
          .onPressed;
      expect(save, isNotNull);
      save!();
      save();
      await tester.pump();

      expect(controller.saveCalls, 1);
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const Key('lab-result-form-lock')),
            )
            .ignoring,
        isTrue,
      );
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Enter laboratory value'), findsOneWidget);

      await tester.tapAt(const Offset(8, 1190));
      await tester.pump();
      expect(find.text('Enter laboratory value'), findsOneWidget);
      expect(controller.saveCalls, 1);

      persisted.complete();
      await tester.pumpAndSettle();
      expect(find.text('Enter laboratory value'), findsNothing);
    },
  );
}

Widget _localizedTrends(
  Locale locale, {
  CarePilotController Function()? createController,
}) {
  return ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(
        createController ?? _TrendsController.new,
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: TrendsScreen()),
    ),
  );
}

Widget _localizedLabResults(
  Locale locale, {
  CarePilotController Function()? createController,
}) {
  return ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(
        createController ?? _TrendsController.new,
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LabResultsScreen(),
    ),
  );
}

Widget _trendsRouter() {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: TrendsScreen()),
      ),
      GoRoute(
        path: '/home/1',
        builder: (_, _) => const Scaffold(body: Text('Nutrition destination')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      carePilotControllerProvider.overrideWith(_TrendsController.new),
    ],
    child: MaterialApp.router(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

class _TrendsController extends CarePilotController {
  _TrendsController({this.cycleTrackingEnabled = false, this._weeklyReport});

  final bool cycleTrackingEnabled;
  final WeeklyReport? _weeklyReport;

  @override
  Future<AppSnapshot> build() async => AppSnapshot(
    profile: null,
    foods: const [],
    favoriteFoodIds: const {},
    recentFoods: const [],
    meals: const [],
    nutrition: const NutritionSummary(),
    fortnightNutrition: const NutritionSummary(),
    waterIntakeMl: 0,
    waterReminderEnabled: false,
    waterReminderHour: 9,
    waterReminderMinute: 0,
    mealLoggingReminderEnabled: false,
    mealLoggingReminderHour: 19,
    mealLoggingReminderMinute: 0,
    weighInReminderEnabled: false,
    weighInReminderWeekday: 1,
    weighInReminderHour: 8,
    weighInReminderMinute: 0,
    fastingPlan: null,
    loggingConsistency: null,
    consistencyOverviewEnabled: false,
    nutritionDayType: NutritionDayType.regular,
    recipes: const [],
    pantryItems: const [],
    medications: const [],
    medicationObservations: const [],
    labResults: [_labResult],
    intakeStatus: const {},
    safetyAssessments: const [],
    healthSamples: const [],
    weightHistory: [_weight],
    bodyMeasurements: [_measurement],
    cycleTrackingEnabled: cycleTrackingEnabled,
    shoppingScans: const [],
    manualWorkouts: const [],
    availableHealthSources: const {},
    preferredHealthSources: const {},
    recommendations: const [],
    weeklyReport:
        _weeklyReport ??
        WeeklyReport(
          start: DateTime.utc(2026, 7, 11),
          end: DateTime.utc(2026, 7, 18),
          averageEnergy: 0,
          averageProtein: 83,
          averageFiber: 27,
          adherencePercent: 75,
          adherenceAssessable: true,
          mealDays: 6,
          priorities: const ['Proteinversorgung regelmäßig ergänzen'],
          limitations: const ['2 Lebensmittel wurden geschätzt'],
        ),
    openFoodFactsEnabled: false,
    appLockEnabled: false,
    externalAiEnabled: false,
    externalAiEndpoint: '',
    externalAiModel: '',
    hasExternalAiCredential: false,
    safetyPackVerifierConfigured: false,
    safetyPackCurrent: false,
    safetyRuleCount: 0,
    safetyPackVersion: null,
  );
}

class _PendingLabController extends _TrendsController {
  _PendingLabController(this._persisted);

  final Completer<void> _persisted;
  var saveCalls = 0;

  @override
  Future<void> saveLabResult(LabResult result) {
    saveCalls++;
    return _persisted.future;
  }
}

final _weight = HealthSample(
  id: 'weight',
  type: HealthMetricType.weight,
  value: 80.5,
  unit: 'kg',
  start: DateTime.utc(2026, 7, 18, 8),
  end: DateTime.utc(2026, 7, 18, 8),
  source: 'manual',
  importedAt: DateTime.utc(2026, 7, 18, 8, 1),
  confidence: DataConfidence.verified,
);

final _measurement = BodyMeasurement(
  id: 'measurement',
  type: BodyMeasurementType.waist,
  centimeters: 80.5,
  recordedAt: DateTime.utc(2026, 7, 18, 8),
);

final _labResult = LabResult(
  id: 'lab',
  testName: 'Example test',
  value: 42.5,
  unit: 'mg/dL',
  collectedAt: DateTime.utc(2026, 7, 18),
  source: 'Example laboratory',
  referenceMinimum: 20,
  referenceMaximum: 60,
);
