import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/capture/presentation/capture_screen.dart';
import 'package:carepilot/features/medication/presentation/add_medication_dialog.dart';
import 'package:carepilot/features/nutrition/presentation/add_meal_dialog.dart';
import 'package:carepilot/features/nutrition/presentation/photo_capture_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'keeps food favorites, recents, frequent choices, and amount hints in Capture meal entry',
    (tester) async {
      final favorite = _food('favorite', 'Lieblingsessen');
      final recent = _food('recent', 'Zuletzt gegessen');
      final frequent = _food('frequent', 'Häufig gegessen');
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
      final frequentResults = [
        FoodSearchResult(
          food: frequent,
          match: FoodSearchMatch.browse,
          isFavorite: false,
          lastUsedAt: DateTime.utc(2026, 7, 17),
          useCount: 3,
          lastAmount: 90,
        ),
      ];
      final snapshot = _snapshot(
        foods: [favorite],
        foodSearchResults: favoriteResults,
        favoriteFoodIds: favoriteIds,
        recentFoods: [recent],
        recentFoodSearchResults: recentResults,
        frequentFoodSearchResults: frequentResults,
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
      expect(dialog.frequentFoodSearchResults, same(frequentResults));
      expect(find.text('Favoriten'), findsOneWidget);
      expect(find.text('Zuletzt verwendet'), findsOneWidget);
      expect(find.text('Häufig verwendet'), findsOneWidget);
      expect(find.text('Lieblingsessen'), findsOneWidget);
      expect(find.text('Zuletzt gegessen'), findsOneWidget);
      expect(find.text('Häufig gegessen'), findsOneWidget);
    },
  );

  testWidgets('uses localized guidance in English', (tester) async {
    final snapshot = _snapshot(
      foods: const [],
      foodSearchResults: const [],
      favoriteFoodIds: const {},
      recentFoods: const [],
      recentFoodSearchResults: const [],
    );

    await tester.pumpWidget(_screen(snapshot, locale: const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('What would you like to log?'), findsOneWidget);
    expect(find.text('Log a meal'), findsOneWidget);
    expect(
      find.text('Search your local catalog or confirm the details'),
      findsOneWidget,
    );
    expect(find.text('Gluten & allergen scan'), findsOneWidget);
    expect(
      find.text(
        'Photograph the ingredient label; on-device OCR flags possible matches',
      ),
      findsOneWidget,
    );
  });

  testWidgets('opens the direct gluten and allergen label scan', (
    tester,
  ) async {
    final snapshot = _snapshot(
      foods: const [],
      foodSearchResults: const [],
      favoriteFoodIds: const {},
      recentFoods: const [],
      recentFoodSearchResults: const [],
    );

    await tester.pumpWidget(_screen(snapshot, locale: const Locale('en')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gluten & allergen scan'));
    await tester.pumpAndSettle();

    final photoCapture = tester.widget<PhotoCaptureScreen>(
      find.byType(PhotoCaptureScreen),
    );
    expect(photoCapture.mode, PhotoCaptureMode.shoppingGuardLabel);
    expect(photoCapture.foods, isEmpty);
  });

  testWidgets(
    'passes names-only medication history into Capture medication entry',
    (tester) async {
      const documentedIngredient = MedicationIngredient(
        name: 'Magnesium citrate',
        amount: 300,
        unit: 'mg',
      );
      final snapshot = _snapshot(
        foods: const [],
        foodSearchResults: const [],
        favoriteFoodIds: const {},
        recentFoods: const [],
        recentFoodSearchResults: const [],
        medications: [
          Medication(
            id: 'documented-supplement',
            name: 'Magnesium complex',
            ingredients: const [documentedIngredient],
            scheduleHour: 8,
            scheduleMinute: 0,
            isSupplement: true,
            createdAt: DateTime.utc(2026, 7, 19),
          ),
        ],
      );

      await tester.pumpWidget(_screen(snapshot));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Medikament oder Supplement'));
      await tester.pumpAndSettle();

      final dialog = tester.widget<AddMedicationDialog>(
        find.byType(AddMedicationDialog),
      );
      expect(dialog.documentedIngredientNames, const ['Magnesium citrate']);
    },
  );

  testWidgets('opens photo meal capture from meal tracking', (tester) async {
    final food = _food('photo-food', 'Fotoessen');
    final recent = _food('photo-recent', 'Foto zuletzt');
    final frequent = _food('photo-frequent', 'Foto häufig');
    final foodSearchResults = [
      FoodSearchResult(
        food: food,
        match: FoodSearchMatch.browse,
        isFavorite: true,
        lastUsedAt: DateTime.utc(2026, 7, 19),
        useCount: 4,
        lastAmount: 80,
      ),
    ];
    final recentFoodSearchResults = [
      FoodSearchResult(
        food: recent,
        match: FoodSearchMatch.browse,
        isFavorite: false,
        lastUsedAt: DateTime.utc(2026, 7, 18),
        useCount: 2,
        lastAmount: 140,
      ),
    ];
    final frequentFoodSearchResults = [
      FoodSearchResult(
        food: frequent,
        match: FoodSearchMatch.browse,
        isFavorite: false,
        lastUsedAt: DateTime.utc(2026, 7, 17),
        useCount: 3,
        lastAmount: 90,
      ),
    ];
    final snapshot = _snapshot(
      foods: [food],
      foodSearchResults: foodSearchResults,
      favoriteFoodIds: {food.id},
      recentFoods: [recent],
      recentFoodSearchResults: recentFoodSearchResults,
      frequentFoodSearchResults: frequentFoodSearchResults,
    );

    await tester.pumpWidget(_screen(snapshot));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mahlzeit per Text oder Auswahl'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('meal-capture-options')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('meal-scan-barcode')), findsOneWidget);
    await tester.tap(find.byKey(const Key('meal-capture-photo')));
    await tester.pumpAndSettle();

    final photoCapture = tester.widget<PhotoCaptureScreen>(
      find.byType(PhotoCaptureScreen),
    );
    expect(photoCapture.foods, same(snapshot.foods));
    expect(photoCapture.foodSearchResults, same(foodSearchResults));
    expect(photoCapture.favoriteFoodIds, same(snapshot.favoriteFoodIds));
    expect(photoCapture.recentFoods, same(snapshot.recentFoods));
    expect(photoCapture.recentFoodSearchResults, same(recentFoodSearchResults));
    expect(
      photoCapture.frequentFoodSearchResults,
      same(frequentFoodSearchResults),
    );
  });

  testWidgets('copies the newest food-backed meal after quick nutrition', (
    tester,
  ) async {
    final copiedFood = _food('copied-food', 'Copy this meal');
    final olderFood = _food('older-food', 'Do not copy this meal');
    final snapshot = _snapshot(
      foods: [copiedFood, olderFood],
      foodSearchResults: const [],
      favoriteFoodIds: const {},
      recentFoods: const [],
      recentFoodSearchResults: const [],
      meals: [
        Meal(
          id: 'newer-quick-total',
          eatenAt: DateTime.utc(2026, 7, 19, 13),
          items: const [],
          quickNutrition: QuickNutritionEntry(energyKcal: 600),
        ),
        Meal(
          id: 'older-food-backed',
          eatenAt: DateTime.utc(2026, 7, 19, 11),
          items: [MealItem(food: olderFood, grams: 80)],
        ),
        Meal(
          id: 'newest-food-backed',
          eatenAt: DateTime.utc(2026, 7, 19, 12),
          items: [MealItem(food: copiedFood, grams: 80)],
        ),
      ],
    );

    await tester.pumpWidget(_screen(snapshot));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Letzte Mahlzeit kopieren'));
    await tester.pumpAndSettle();

    final dialog = tester.widget<AddMealDialog>(find.byType(AddMealDialog));
    expect(dialog.initialItems, hasLength(1));
    expect(dialog.initialItems.single.food.id, copiedFood.id);
  });

  testWidgets('does not offer copy last meal for quick nutrition only', (
    tester,
  ) async {
    final snapshot = _snapshot(
      foods: const [],
      foodSearchResults: const [],
      favoriteFoodIds: const {},
      recentFoods: const [],
      recentFoodSearchResults: const [],
      meals: [
        Meal(
          id: 'quick-total',
          eatenAt: DateTime.utc(2026, 7, 19, 13),
          items: const [],
          quickNutrition: QuickNutritionEntry(proteinG: 25),
        ),
        Meal(
          id: 'empty-legacy-meal',
          eatenAt: DateTime.utc(2026, 7, 19, 12),
          items: const [],
        ),
      ],
    );

    await tester.pumpWidget(_screen(snapshot));
    await tester.pumpAndSettle();

    expect(find.text('Letzte Mahlzeit kopieren'), findsNothing);
  });
}

Widget _screen(AppSnapshot snapshot, {Locale locale = const Locale('de')}) =>
    ProviderScope(
      overrides: [
        carePilotControllerProvider.overrideWith(
          () => _CaptureController(snapshot),
        ),
      ],
      child: MaterialApp(
        locale: locale,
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
  List<FoodSearchResult> frequentFoodSearchResults = const [],
  List<Medication> medications = const [],
  List<Meal> meals = const [],
}) => AppSnapshot(
  profile: null,
  foods: foods,
  foodSearchResults: foodSearchResults,
  favoriteFoodIds: favoriteFoodIds,
  recentFoods: recentFoods,
  recentFoodSearchResults: recentFoodSearchResults,
  frequentFoodSearchResults: frequentFoodSearchResults,
  meals: meals,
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
