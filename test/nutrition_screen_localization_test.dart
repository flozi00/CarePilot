import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/presentation/nutrition_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nutrition diary messages provide English and German plural forms', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));

    expect(
      german.nutritionMicronutrientsWithSourceValues(2),
      '2 Nährstoffe mit Quellenwerten',
    );
    expect(
      english.nutritionMicronutrientsWithSourceValues(1),
      '1 nutrient with source values',
    );
    expect(
      english.nutritionCopyYesterdaySuccess(2),
      '2 meals copied from yesterday.',
    );
    expect(german.nutritionCopyYesterdayNoNewMeals, contains('gestern'));
    expect(german.mealFrequentlyUsed, 'Häufig verwendet');
    expect(
      german.nutritionMicronutrientsNoConfirmedData,
      'Noch keine bestätigten Mikronährstoffdaten',
    );
    expect(english.nutritionCopyYesterdayFailed, 'Meals could not be copied.');
    expect(
      english.nutritionMealItemDetails(100, 'Manufacturer label'),
      '100 g · Source: Manufacturer label',
    );
  });

  testWidgets('nutrition diary uses English labels across its meal flow', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    await tester.pumpWidget(_localizedNutrition(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Protein'), findsOneWidget);
    expect(find.text('Carbohydrates'), findsOneWidget);
    expect(find.text('Fat'), findsOneWidget);
    expect(find.text('Fiber'), findsOneWidget);
    expect(find.text('Energy'), findsOneWidget);
    expect(find.text('Planning'), findsOneWidget);
    expect(find.text('Recipes & pantry'), findsOneWidget);
    expect(find.text('Micronutrients over 14 days'), findsOneWidget);
    expect(find.text('2 nutrients with source values'), findsOneWidget);

    await tester.tap(find.text('Micronutrients over 14 days'));
    await tester.pumpAndSettle();

    expect(find.text('Calcium'), findsOneWidget);
    expect(find.text('20.0 mg/day'), findsOneWidget);
    expect(
      find.textContaining('source average, not a diagnosis'),
      findsOneWidget,
    );
    expect(find.text("Today's meals"), findsOneWidget);
    expect(find.text("Today's energy view"), findsOneWidget);
    expect(find.text('Baseline'), findsOneWidget);
    expect(find.text('Training'), findsOneWidget);
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('Breakfast'), findsOneWidget);
    expect(find.text('No meal slot'), findsOneWidget);

    await tester.ensureVisible(find.text('Oatmeal'));
    await tester.tap(find.text('Oatmeal'));
    await tester.pumpAndSettle();

    expect(find.text('Oatmeal'), findsNWidgets(2));
    expect(find.text('100 g · Source: Manufacturer label'), findsOneWidget);
    expect(find.text('manufacturer label'), findsOneWidget);
    expect(find.text('Delete meal'), findsOneWidget);

    await tester.tap(find.text('Delete meal'));
    await tester.pumpAndSettle();

    expect(find.text('Delete meal?'), findsOneWidget);
    expect(
      find.text(
        'The entry will be removed and daily and weekly values will be recalculated.',
      ),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('nutrition diary renders German labels and numbers', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    await tester.pumpWidget(_localizedNutrition(const Locale('de')));
    await tester.pumpAndSettle();

    expect(find.text('Planung'), findsOneWidget);
    expect(find.text('Rezepte & Vorrat'), findsOneWidget);
    expect(find.text('Mikronährstoffe über 14 Tage'), findsOneWidget);
    expect(find.text('2 Nährstoffe mit Quellenwerten'), findsOneWidget);
    expect(find.text('Heutige Mahlzeiten'), findsOneWidget);
    expect(find.text('Frühstück'), findsOneWidget);
    expect(find.text('Ohne Slot'), findsOneWidget);

    await tester.tap(find.text('Mikronährstoffe über 14 Tage'));
    await tester.pumpAndSettle();

    expect(find.text('Calcium'), findsOneWidget);
    expect(find.text('20,0 mg/Tag'), findsOneWidget);
    expect(
      find.textContaining('Quellenmittelwert, keine Diagnose'),
      findsOneWidget,
    );
    expect(find.text('Heutige Energieansicht'), findsOneWidget);
    expect(find.text('Basis'), findsOneWidget);
    expect(find.text('Training'), findsOneWidget);
    expect(find.text('Ruhe'), findsOneWidget);

    final oatmeal = find.text('Haferbrei');
    await tester.ensureVisible(oatmeal);
    await tester.tap(oatmeal);
    await tester.pumpAndSettle();

    expect(find.text('100 g · Quelle: Manufacturer label'), findsOneWidget);
    expect(find.text('Herstelleretikett'), findsOneWidget);
    expect(find.text('Mahlzeit löschen'), findsOneWidget);

    await tester.tap(find.text('Mahlzeit löschen'));
    await tester.pumpAndSettle();

    expect(find.text('Mahlzeit löschen?'), findsOneWidget);
    expect(
      find.text(
        'Der Eintrag wird entfernt und Tages- sowie Wochenwerte werden neu berechnet.',
      ),
      findsOneWidget,
    );
    expect(find.text('Abbrechen'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
  });

  testWidgets('nutrition diary loads a selected past local day', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    final now = DateTime(2026, 7, 19, 12);
    final previousDay = DateTime(now.year, now.month, now.day - 1);
    final controller = _NutritionHistoryController();
    await tester.pumpWidget(
      _localizedNutrition(
        const Locale('en'),
        controller: controller,
        now: () => now,
      ),
    );
    await tester.pumpAndSettle();

    final nextDay = find.byKey(const Key('meal-diary-next-day'));
    expect(tester.widget<IconButton>(nextDay).onPressed, isNull);

    await tester.tap(find.byKey(const Key('meal-diary-previous-day')));
    await tester.pump();
    await tester.pump();

    expect(controller.requestedDays, hasLength(1));
    expect(controller.requestedDays.single, previousDay);
    expect(find.text('Historical oatmeal'), findsOneWidget);
    expect(tester.widget<IconButton>(nextDay).onPressed, isNotNull);
  });

  testWidgets('historical deletion keeps the selected day through refresh', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    final now = DateTime(2026, 7, 19, 12);
    final previousDay = DateTime(now.year, now.month, now.day - 1);
    final controller = _NutritionHistoryController();
    await tester.pumpWidget(
      _localizedNutrition(
        const Locale('en'),
        controller: controller,
        now: () => now,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('meal-diary-previous-day')));
    await tester.pumpAndSettle();

    final historicalMeal = find.text('Historical oatmeal');
    await tester.ensureVisible(historicalMeal);
    await tester.tap(historicalMeal);
    await tester.pumpAndSettle();
    final delete = find.text('Delete meal');
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(controller.deletedMealIds, ['historical-oatmeal']);
    expect(
      controller.requestedDays.where((day) => day == previousDay).length,
      greaterThanOrEqualTo(2),
    );
    expect(find.text('Meal diary'), findsOneWidget);
    expect(find.text("Today's meals"), findsNothing);
    expect(find.text('Historical oatmeal'), findsNothing);
    expect(
      find.text('No confirmed meals recorded for this day.'),
      findsOneWidget,
    );
  });

  testWidgets('quick totals have distinct diary UI and a narrow-safe action', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(320, 1800));
    final quickMeal = Meal(
      id: 'quick-total',
      eatenAt: DateTime.utc(2026, 7, 19, 16),
      items: const [],
      slot: MealSlot.snacks,
      quickNutrition: QuickNutritionEntry(energyKcal: 275, proteinG: 18),
    );
    _snapshot.meals.add(quickMeal);
    addTearDown(() => _snapshot.meals.remove(quickMeal));

    await tester.pumpWidget(_localizedNutrition(const Locale('en')));
    await tester.pumpAndSettle();

    final addQuick = find.byKey(const Key('quick-nutrition-add'));
    await tester.ensureVisible(addQuick);
    expect(tester.getRect(addQuick).right, lessThanOrEqualTo(320));
    await tester.tap(addQuick);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quick-nutrition-energy')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final quickCard = find.byKey(
      const Key('quick-nutrition-entry-quick-total'),
    );
    await tester.ensureVisible(quickCard);
    await tester.tap(find.text('Recorded known total'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No foods, ingredients, fibre, micronutrients, allergen data, or medication–food safety check are recorded for this entry.',
      ),
      findsOneWidget,
    );
    expect(find.text('275 kcal'), findsOneWidget);
    expect(find.text('18 g'), findsOneWidget);
    expect(
      find.descendant(of: quickCard, matching: find.textContaining('Source:')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('quick-nutrition-edit-quick-total')),
      findsOneWidget,
    );

    final delete = find.byKey(const Key('quick-nutrition-delete-quick-total'));
    tester.widget<TextButton>(delete).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('Delete these known nutrition totals?'), findsOneWidget);
    expect(find.text('Delete meal?'), findsNothing);
  });

  testWidgets('diary disables navigation before the supported first day', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(900, 1800));
    await tester.pumpWidget(
      _localizedNutrition(
        const Locale('en'),
        now: () => DateTime(2000, 1, 1, 12),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('meal-diary-previous-day')))
          .onPressed,
      isNull,
    );
  });
}

Widget _localizedNutrition(
  Locale locale, {
  CarePilotController? controller,
  DateTime Function()? now,
}) => ProviderScope(
  overrides: [
    carePilotControllerProvider.overrideWith(
      () => controller ?? _NutritionController(),
    ),
  ],
  child: MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: NutritionScreen(now: now)),
  ),
);

class _NutritionController extends CarePilotController {
  @override
  Future<AppSnapshot> build() async => _snapshot;
}

class _NutritionHistoryController extends _NutritionController {
  final requestedDays = <DateTime>[];
  final deletedMealIds = <String>[];

  @override
  Future<List<Meal>> loadMealsForLocalDay(DateTime day) async {
    requestedDays.add(day);
    if (deletedMealIds.isNotEmpty) return const [];
    return [
      Meal(
        id: 'historical-oatmeal',
        eatenAt: DateTime(day.year, day.month, day.day, 8),
        label: 'Historical oatmeal',
        items: const [MealItem(food: _oatmeal, grams: 100)],
        slot: MealSlot.breakfast,
      ),
    ];
  }

  @override
  Future<void> deleteMeal(Meal meal) async {
    deletedMealIds.add(meal.id);
    state = const AsyncLoading<AppSnapshot>();
    await Future<void>.delayed(const Duration(milliseconds: 1));
    state = AsyncData(_snapshot);
  }
}

final _profile = UserProfile(
  id: 'profile',
  goal: 'Maintain health',
  diet: 'Omnivore',
  activityLevel: 'Moderate',
  caloriesVisible: true,
  completed: true,
  calorieTarget: 2200,
  proteinTarget: 80,
  fiberTarget: 30,
  macroSplit: MacroSplit(proteinPercent: 25, carbsPercent: 45, fatPercent: 30),
);

const _oatmeal = Food(
  id: 'oatmeal',
  name: 'Haferbrei',
  englishDisplayName: 'Oatmeal',
  energyKcal: 370,
  proteinG: 12,
  carbsG: 60,
  fatG: 7,
  fiberG: 10,
  confidence: DataConfidence.manufacturer,
  source: 'Manufacturer label',
);

const _yogurt = Food(
  id: 'yogurt',
  name: 'Joghurt',
  englishDisplayName: 'Yogurt',
  energyKcal: 65,
  proteinG: 4,
  carbsG: 5,
  fatG: 3,
  fiberG: 0,
  confidence: DataConfidence.verified,
  source: 'CarePilot catalog',
);

final _snapshot = AppSnapshot(
  profile: _profile,
  foods: const [_oatmeal, _yogurt],
  favoriteFoodIds: const {},
  recentFoods: const [],
  meals: [
    Meal(
      id: 'breakfast',
      eatenAt: DateTime.utc(2026, 7, 19, 8),
      items: const [MealItem(food: _oatmeal, grams: 100)],
      slot: MealSlot.breakfast,
    ),
    Meal(
      id: 'unslotted',
      eatenAt: DateTime.utc(2026, 7, 19, 13),
      items: const [MealItem(food: _yogurt, grams: 150)],
    ),
  ],
  nutrition: const NutritionSummary(
    energyKcal: 800,
    proteinG: 24,
    carbsG: 78,
    fatG: 16,
    fiberG: 10,
    mealCount: 2,
  ),
  fortnightNutrition: const NutritionSummary(
    micronutrients: {NutrientType.calcium: 280, NutrientType.iron: 7},
  ),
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
