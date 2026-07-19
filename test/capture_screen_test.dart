import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/capture/presentation/capture_screen.dart';
import 'package:carepilot/features/nutrition/presentation/add_meal_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'keeps food favorites, recents, and amount hints in Capture meal entry',
    (tester) async {
      final favorite = _food('favorite', 'Lieblingsessen');
      final recent = _food('recent', 'Zuletzt gegessen');
      final favoriteResults = [
        FoodSearchResult(
          food: favorite,
          match: FoodSearchMatch.browse,
          isFavorite: true,
          lastUsedAt: DateTime.utc(2026, 7, 19),
          useCount: 2,
          lastAmount: 80,
        ),
      ];
      final recentResults = [
        FoodSearchResult(
          food: recent,
          match: FoodSearchMatch.browse,
          isFavorite: false,
          lastUsedAt: DateTime.utc(2026, 7, 18),
          useCount: 1,
          lastAmount: 140,
        ),
      ];
      final favoriteIds = {favorite.id};
      final snapshot = _snapshot(
        foods: [favorite],
        foodSearchResults: favoriteResults,
        favoriteFoodIds: favoriteIds,
        recentFoods: [recent],
        recentFoodSearchResults: recentResults,
      );

      await tester.pumpWidget(_screen(snapshot));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mahlzeit per Text oder Auswahl'));
      await tester.pumpAndSettle();

      final dialog = tester.widget<AddMealDialog>(find.byType(AddMealDialog));
      expect(dialog.foodSearchResults, same(favoriteResults));
      expect(dialog.favoriteFoodIds, same(favoriteIds));
      expect(dialog.recentFoods, same(snapshot.recentFoods));
      expect(dialog.recentFoodSearchResults, same(recentResults));
      expect(find.text('Favoriten'), findsOneWidget);
      expect(find.text('Zuletzt verwendet'), findsOneWidget);
      expect(find.text('Lieblingsessen'), findsOneWidget);
      expect(find.text('Zuletzt gegessen'), findsOneWidget);
    },
  );
}

Widget _screen(AppSnapshot snapshot) => ProviderScope(
  overrides: [
    carePilotControllerProvider.overrideWith(
      () => _CaptureController(snapshot),
    ),
  ],
  child: MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const Scaffold(body: CaptureScreen()),
  ),
);

class _CaptureController extends CarePilotController {
  _CaptureController(this.snapshot);

  final AppSnapshot snapshot;

  @override
  Future<AppSnapshot> build() async => snapshot;
}

Food _food(String id, String name) => Food(
  id: id,
  name: name,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.estimated,
  source: 'test',
);

AppSnapshot _snapshot({
  required List<Food> foods,
  required List<FoodSearchResult> foodSearchResults,
  required Set<String> favoriteFoodIds,
  required List<Food> recentFoods,
  required List<FoodSearchResult> recentFoodSearchResults,
}) => AppSnapshot(
  profile: null,
  foods: foods,
  foodSearchResults: foodSearchResults,
  favoriteFoodIds: favoriteFoodIds,
  recentFoods: recentFoods,
  recentFoodSearchResults: recentFoodSearchResults,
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
