import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/features/nutrition/presentation/photo_capture_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'loaded no-profile state remains a label-only unconfigured snapshot',
    () {
      expect(labelHistoryAssessment(null, 'Zutaten: Hafer'), isNull);

      final assessment = labelHistoryAssessment(
        _snapshot(profile: null),
        'Zutaten: Hafer',
      );
      expect(assessment, isNotNull);
      expect(assessment!.verdict, ShoppingVerdict.notConfigured);

      final scan = ShoppingScan(
        id: 'label-scan',
        verdict: assessment.verdict,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: 'Zutaten: Hafer',
      );
      expect(scan.productId, isNull);
      expect(scan.productName, isNull);
      expect(scan.capturedLabelText, 'Zutaten: Hafer');
    },
  );
}

AppSnapshot _snapshot({required UserProfile? profile}) => AppSnapshot(
  profile: profile,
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
  labResults: const [],
  intakeStatus: const {},
  safetyAssessments: const [],
  healthSamples: const [],
  weightHistory: const [],
  bodyMeasurements: const [],
  shoppingScans: const [],
  manualWorkouts: const [],
  availableHealthSources: const {},
  preferredHealthSources: const {},
  recommendations: const [],
  weeklyReport: WeeklyReport(
    start: DateTime.utc(2026, 7, 11),
    end: DateTime.utc(2026, 7, 18),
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
