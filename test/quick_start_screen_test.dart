import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/medication/presentation/add_medication_dialog.dart';
import 'package:carepilot/features/today/presentation/quick_start_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens medication setup directly from the empty quick start', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    final action = find.text('Add medication');
    await tester.dragUntilVisible(
      action,
      find.byType(Scrollable),
      const Offset(0, -400),
    );
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(find.byType(AddMedicationDialog), findsOneWidget);
  });

  testWidgets('hides cycle actions until cycle tracking is enabled', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    expect(find.text('Open cycle tracking'), findsNothing);
  });

  testWidgets('shows cycle actions after cycle tracking is enabled', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(const [], cycleTrackingEnabled: true));
    await tester.pumpAndSettle();

    final action = find.text('Open cycle tracking');
    await tester.dragUntilVisible(
      action,
      find.byType(Scrollable),
      const Offset(0, -400),
    );
    expect(action, findsOneWidget);
  });

  testWidgets(
    'requires an explicit time choice before quick-logging a multi-slot plan',
    (tester) async {
      final medication = Medication(
        id: 'twice-daily',
        name: 'Twice daily plan',
        ingredients: const [
          MedicationIngredient(name: 'Example', amount: 1, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
        ],
        isSupplement: false,
        createdAt: DateTime.utc(2020),
      );

      await tester.pumpWidget(_screen([medication]));
      await tester.pumpAndSettle();
      expect(find.text('Scan or log'), findsOneWidget);
      final recordIntake = find.text('Record intake');
      await tester.dragUntilVisible(
        recordIntake,
        find.byType(Scrollable),
        const Offset(0, -400),
      );
      await tester.ensureVisible(recordIntake);
      await tester.pumpAndSettle();
      await tester.tap(recordIntake);
      await tester.pumpAndSettle();

      expect(find.text('08:00 · Taken'), findsOneWidget);
      expect(find.text('20:00 · Taken'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Taken'), findsNothing);
    },
  );
}

Widget _screen(
  List<Medication> medications, {
  bool cycleTrackingEnabled = false,
}) => ProviderScope(
  overrides: [
    carePilotControllerProvider.overrideWith(
      () => _QuickStartController(
        _snapshot(medications, cycleTrackingEnabled: cycleTrackingEnabled),
      ),
    ),
  ],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const Scaffold(body: QuickStartScreen()),
  ),
);

class _QuickStartController extends CarePilotController {
  _QuickStartController(this.snapshot);

  final AppSnapshot snapshot;

  @override
  Future<AppSnapshot> build() async => snapshot;
}

AppSnapshot _snapshot(
  List<Medication> medications, {
  required bool cycleTrackingEnabled,
}) => AppSnapshot(
  profile: const UserProfile(
    id: 'profile',
    goal: 'wellbeing',
    diet: 'balanced',
    activityLevel: 'moderate',
    caloriesVisible: false,
    completed: true,
  ),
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
  medications: medications,
  medicationObservations: const [],
  labResults: const [],
  intakeStatus: const {},
  safetyAssessments: const [],
  healthSamples: const [],
  weightHistory: const [],
  bodyMeasurements: const [],
  cycleTrackingEnabled: cycleTrackingEnabled,
  shoppingScans: const [],
  manualWorkouts: const [],
  availableHealthSources: const {},
  preferredHealthSources: const {},
  recommendations: const [],
  weeklyReport: WeeklyReport(
    start: DateTime.utc(2026, 7, 12),
    end: DateTime.utc(2026, 7, 19),
    averageEnergy: 0,
    averageProtein: 0,
    averageFiber: 0,
    adherencePercent: 0,
    adherenceAssessable: false,
    mealDays: 0,
    priorities: const [],
    limitations: const [],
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
