import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/ai/food_extraction_service.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/presentation/photo_capture_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tomato = _food('tomato', 'Tomate');
  final rice = _food('rice', 'Reis');

  testWidgets(
    'starts every AI candidate unchecked and without a local food mapping',
    (tester) async {
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          localFoodSearch: (query) async {
            queries.add(query);
            return [tomato];
          },
        ),
      );

      final include = find.byKey(const Key('photo-meal-include-0'));
      expect(tester.widget<CheckboxListTile>(include).value, isFalse);
      expect(find.byKey(const Key('photo-meal-local-search-0')), findsNothing);
      expect(
        find.byKey(const Key('photo-meal-selected-food-0-tomato')),
        findsNothing,
      );
      final grams = tester.widget<TextField>(
        find.byKey(const Key('photo-meal-grams-0')),
      );
      expect(grams.enabled, isFalse);
      expect(grams.controller!.text, isEmpty);

      await tester.tap(find.byKey(const Key('photo-meal-save')));
      await tester.pump();

      expect(
        find.textContaining('Wähle mindestens einen Kandidaten bewusst aus'),
        findsOneWidget,
      );
      expect(queries, isEmpty);
    },
  );

  testWidgets('uses English copy for the photo meal review', (tester) async {
    await tester.pumpWidget(
      _dialog(
        locale: const Locale('en'),
        localFoodSearch: (_) async => [tomato],
      ),
    );

    expect(find.text('Confirm meal'), findsOneWidget);
    expect(find.textContaining('AI candidates are only hints'), findsOneWidget);
    expect(find.text('Save confirmed'), findsOneWidget);

    await tester.tap(find.byKey(const Key('photo-meal-include-0')));
    await tester.pump();
    expect(find.text('Search local food'), findsOneWidget);
    expect(
      find.textContaining('Searches only your local food catalog'),
      findsOneWidget,
    );
  });

  testWidgets(
    'uses copied model text only as a local search query, never a selection',
    (tester) async {
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          localFoodSearch: (query) async {
            queries.add(query);
            return [tomato];
          },
        ),
      );

      await tester.tap(find.byKey(const Key('photo-meal-include-0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('photo-meal-copy-candidate-0')));
      await tester.pump();

      expect(queries, ['Tomate']);
      expect(
        find.byKey(const Key('photo-meal-local-food-result-0-tomato')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('photo-meal-selected-food-0-tomato')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'waits for two characters, ignores stale results, caps them, and requires a tap to map',
    (tester) async {
      final first = Completer<List<Food>>();
      final second = Completer<List<Food>>();
      final queries = <String>[];
      final extraFoods = List.generate(
        21,
        (index) => _food('extra-$index', 'Treffer $index'),
      );
      await tester.pumpWidget(
        _dialog(
          localFoodSearch: (query) {
            queries.add(query);
            return queries.length == 1 ? first.future : second.future;
          },
        ),
      );

      await tester.tap(find.byKey(const Key('photo-meal-include-0')));
      await tester.pump();

      final search = find.byKey(const Key('photo-meal-local-search-0'));
      await tester.enterText(search, 'r');
      await tester.pump();
      expect(queries, isEmpty);

      await tester.enterText(search, 're');
      await tester.pump();
      await tester.enterText(search, 'ri');
      await tester.pump();

      second.complete([rice, ...extraFoods]);
      await tester.pump();
      first.complete([tomato]);
      await tester.pump();

      expect(queries, ['re', 'ri']);
      expect(
        find.byKey(const Key('photo-meal-local-food-result-0-rice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('photo-meal-local-food-result-0-tomato')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('photo-meal-local-food-result-0-extra-18')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('photo-meal-local-food-result-0-extra-19')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('photo-meal-selected-food-0-rice')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const Key('photo-meal-local-food-result-0-rice')),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('photo-meal-selected-food-0-rice')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('photo-meal-save')));
      await tester.pump();

      expect(
        find.textContaining('Lebensmittel und plausible Menge angeben'),
        findsOneWidget,
      );
    },
  );

  testWidgets('persists a confirmed photo meal at most once on rapid taps', (
    tester,
  ) async {
    final persisted = Completer<void>();
    final controller = _PhotoMealController(persisted);
    await tester.pumpWidget(
      _dialog(controller: controller, localFoodSearch: (_) async => [rice]),
    );

    await tester.tap(find.byKey(const Key('photo-meal-include-0')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('photo-meal-local-search-0')),
      'ri',
    );
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('photo-meal-local-food-result-0-rice')),
    );
    await tester.enterText(find.byKey(const Key('photo-meal-grams-0')), '100');

    final save = tester.widget<FilledButton>(
      find.byKey(const Key('photo-meal-save')),
    );
    save.onPressed!();
    save.onPressed!();
    await tester.pump();

    expect(controller.addMealCalls, 1);
    expect(
      tester
          .widget<IgnorePointer>(find.byKey(const Key('photo-meal-editor')))
          .ignoring,
      isTrue,
    );
    final popScope =
        tester.widget(find.byKey(const Key('photo-meal-pop-scope')))
            as PopScope<dynamic>;
    expect(popScope.canPop, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(PhotoMealReviewDialog), findsOneWidget);
    expect(controller.addMealCalls, 1);

    persisted.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PhotoMealReviewDialog), findsNothing);
  });
}

Widget _dialog({
  required Future<List<Food>> Function(String) localFoodSearch,
  CarePilotController? controller,
  Locale locale = const Locale('de'),
}) => ProviderScope(
  overrides: [
    if (controller != null)
      carePilotControllerProvider.overrideWith(() => controller),
  ],
  child: MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: PhotoMealReviewDialog(
        estimates: const [
          AiFoodEstimate(
            name: 'Tomate',
            grams: 120,
            minimumGrams: 80,
            maximumGrams: 180,
            confidence: 0.7,
          ),
        ],
        localFoodSearch: localFoodSearch,
      ),
    ),
  ),
);

Food _food(String id, String name) => Food(
  id: id,
  name: name,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.estimated,
  source: 'Test data',
);

class _PhotoMealController extends CarePilotController {
  _PhotoMealController(this._persisted);

  final Completer<void> _persisted;
  var addMealCalls = 0;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<MealEntrySafetyReview> reviewMealEntry(List<MealItem> items) async =>
      MealEntrySafetyReview(
        profileAvailable: true,
        profileFingerprint: 'test-profile',
        foods: [
          for (final item in items)
            MealEntryFoodReview(
              food: item.food,
              status: MealEntrySafetyStatus.noListedConflict,
              totalGrams: item.grams,
            ),
        ],
      );

  @override
  Future<void> addMeal(
    List<MealItem> items, {
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) {
    addMealCalls++;
    return _persisted.future;
  }
}

AppSnapshot _emptySnapshot() => AppSnapshot(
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
