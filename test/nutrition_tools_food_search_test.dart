import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/presentation/nutrition_tools_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apple = _food('apple', 'Apfel');
  final oats = _food('oats', 'Haferflocken');
  final snapshotOnlyFood = _food('snapshot-only', 'Alte Auswahlliste');

  testWidgets(
    'recipe ingredients start unmapped and use an explicit local result',
    (tester) async {
      final queries = <String>[];
      final controller = _NutritionToolsController(
        snapshotFoods: [snapshotOnlyFood],
        onSearch: (query) async {
          queries.add(query);
          return [apple];
        },
      );
      await tester.pumpWidget(_screen(controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rezept'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('recipe-ingredient-0-unmapped')),
        findsOneWidget,
      );
      expect(find.byType(DropdownButtonFormField<Food>), findsNothing);

      final search = find.byKey(const Key('recipe-ingredient-0-search'));
      await tester.enterText(search, 'a');
      await tester.pump();
      expect(queries, isEmpty);

      await tester.enterText(search, 'ap');
      await tester.pumpAndSettle();
      expect(queries, ['ap']);
      expect(
        find.byKey(const Key('recipe-ingredient-0-result-apple')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('recipe-ingredient-0-result-snapshot-only')),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('recipe-save')));
      await tester.pump();
      expect(
        find.text('Bitte alle Zutaten und Mengen prüfen.'),
        findsOneWidget,
      );
      expect(controller.savedRecipes, isEmpty);

      await tester.tap(
        find.byKey(const Key('recipe-ingredient-0-result-apple')),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('recipe-ingredient-0-selected-apple')),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(search).controller!.text, isEmpty);
      expect(
        find.text(
          'Keine lokalen Treffer. Dieser Dialog startet keine Online-Suche.',
        ),
        findsNothing,
      );

      await tester.enterText(search, 'app');
      await tester.pumpAndSettle();
      expect(queries, ['ap', 'app']);
      expect(
        find.byKey(const Key('recipe-ingredient-0-unmapped')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('recipe-ingredient-0-result-apple')),
      );
      await tester.pump();

      await tester.enterText(find.byKey(const Key('recipe-name')), 'Apfelbrei');
      await tester.enterText(
        find.byKey(const Key('recipe-ingredient-0-amount')),
        '125',
      );
      await tester.tap(find.byKey(const Key('recipe-save')));
      await tester.pumpAndSettle();

      expect(controller.savedRecipes, hasLength(1));
      expect(controller.savedRecipes.single.items.single.food.id, 'apple');
      expect(controller.savedRecipes.single.items.single.grams, 125);
    },
  );

  testWidgets('recipe search ignores stale results and displays at most 20', (
    tester,
  ) async {
    final first = Completer<List<Food>>();
    final second = Completer<List<Food>>();
    var calls = 0;
    final extraFoods = List.generate(
      21,
      (index) => _food('extra-$index', 'Treffer $index'),
    );
    final controller = _NutritionToolsController(
      onSearch: (_) => ++calls == 1 ? first.future : second.future,
    );
    await tester.pumpWidget(_screen(controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rezept'));
    await tester.pumpAndSettle();

    final search = find.byKey(const Key('recipe-ingredient-0-search'));
    await tester.enterText(search, 'ap');
    await tester.pump();
    await tester.enterText(search, 'ha');
    await tester.pump();

    second.complete([oats, ...extraFoods]);
    await tester.pump();
    first.complete([apple]);
    await tester.pump();

    expect(
      find.byKey(const Key('recipe-ingredient-0-result-oats')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('recipe-ingredient-0-result-apple')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('recipe-ingredient-0-result-extra-18')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('recipe-ingredient-0-result-extra-19')),
      findsNothing,
    );
  });

  testWidgets('each added recipe ingredient starts unmapped', (tester) async {
    final controller = _NutritionToolsController(onSearch: (_) async => []);
    await tester.pumpWidget(_screen(controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rezept'));
    await tester.pumpAndSettle();

    final addIngredient = find.text('Zutat hinzufügen');
    await tester.ensureVisible(addIngredient);
    await tester.tap(addIngredient);
    await tester.pump();

    expect(
      find.byKey(const Key('recipe-ingredient-0-unmapped')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('recipe-ingredient-1-unmapped')),
      findsOneWidget,
    );
  });

  testWidgets(
    'uses English local-search copy and hides results after selection',
    (tester) async {
      final controller = _NutritionToolsController(
        onSearch: (_) async => [apple],
      );
      await tester.pumpWidget(_screen(controller, locale: const Locale('en')));
      await tester.pumpAndSettle();

      expect(find.text('Recipes & pantry'), findsOneWidget);
      expect(find.text('Weekly plan'), findsOneWidget);

      await tester.tap(find.text('Recipe'));
      await tester.pumpAndSettle();

      expect(find.text('Save recipe'), findsOneWidget);
      expect(find.text('Search local ingredient'), findsOneWidget);
      expect(
        find.text(
          'Searches only on this device. No online search or data transfer.',
        ),
        findsOneWidget,
      );

      final search = find.byKey(const Key('recipe-ingredient-0-search'));
      await tester.enterText(search, 'ap');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('recipe-ingredient-0-result-apple')),
      );
      await tester.pump();

      expect(tester.widget<TextField>(search).controller!.text, isEmpty);
      expect(
        find.text(
          'No local results. This dialog does not start an online search.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'recipe save is single-flight and blocks barrier and back dismissal',
    (tester) async {
      final pendingSave = Completer<void>();
      final controller = _NutritionToolsController(
        onSearch: (_) async => [apple],
        onSaveRecipe: (_) => pendingSave.future,
      );
      await tester.pumpWidget(_screen(controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rezept'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('recipe-ingredient-0-search')),
        'ap',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('recipe-ingredient-0-result-apple')),
      );
      await tester.enterText(find.byKey(const Key('recipe-name')), 'Apfelbrei');
      final amount = find.byKey(const Key('recipe-ingredient-0-amount'));
      await tester.enterText(amount, '125');
      await tester.ensureVisible(amount);
      await tester.tap(amount);
      await tester.pump();
      final amountEditor = tester.widget<EditableText>(
        find.descendant(of: amount, matching: find.byType(EditableText)),
      );
      expect(amountEditor.focusNode.hasFocus, isTrue);

      final save = tester.widget<FilledButton>(
        find.byKey(const Key('recipe-save')),
      );
      save.onPressed!();
      save.onPressed!();
      await tester.pump();

      expect(controller.savedRecipes, hasLength(1));
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const Key('recipe-dialog-content')),
            )
            .ignoring,
        isTrue,
      );
      expect(amountEditor.focusNode.hasFocus, isFalse);
      expect(
        (tester.widget(find.byKey(const Key('recipe-dialog-pop-scope')))
                as PopScope<dynamic>)
            .canPop,
        isFalse,
      );

      await tester.tapAt(const Offset(10, 10));
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.text('Rezept speichern'), findsOneWidget);
      expect(controller.savedRecipes, hasLength(1));
      pendingSave.complete();
      await tester.pumpAndSettle();
      expect(find.text('Rezept speichern'), findsNothing);
    },
  );

  testWidgets('pantry item requires a deliberate local mapping before save', (
    tester,
  ) async {
    final queries = <String>[];
    final controller = _NutritionToolsController(
      snapshotFoods: [snapshotOnlyFood],
      onSearch: (query) async {
        queries.add(query);
        return [oats];
      },
    );
    await tester.pumpWidget(_screen(controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bestand'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pantry-food-unmapped')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pantry-save')));
    await tester.pump();
    expect(find.text('Bitte Lebensmittel und Bestand prüfen.'), findsOneWidget);
    expect(controller.savedPantryItems, isEmpty);

    final search = find.byKey(const Key('pantry-food-search'));
    await tester.enterText(search, 'h');
    await tester.pump();
    expect(queries, isEmpty);
    await tester.enterText(search, 'ha');
    await tester.pumpAndSettle();
    expect(queries, ['ha']);
    expect(find.byKey(const Key('pantry-food-result-oats')), findsOneWidget);
    expect(
      find.byKey(const Key('pantry-food-result-snapshot-only')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('pantry-food-result-oats')));
    await tester.enterText(find.byKey(const Key('pantry-amount')), '450');
    await tester.tap(find.byKey(const Key('pantry-save')));
    await tester.pumpAndSettle();

    expect(controller.savedPantryItems, hasLength(1));
    expect(controller.savedPantryItems.single.food.id, 'oats');
    expect(controller.savedPantryItems.single.grams, 450);
  });

  testWidgets(
    'pantry save is single-flight and blocks barrier and back dismissal',
    (tester) async {
      final pendingSave = Completer<void>();
      final controller = _NutritionToolsController(
        onSearch: (_) async => [oats],
        onSavePantryItem: (_) => pendingSave.future,
      );
      await tester.pumpWidget(_screen(controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bestand'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('pantry-food-search')), 'ha');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pantry-food-result-oats')));
      final amount = find.byKey(const Key('pantry-amount'));
      await tester.enterText(amount, '450');
      await tester.tap(amount);
      await tester.pump();
      final amountEditor = tester.widget<EditableText>(
        find.descendant(of: amount, matching: find.byType(EditableText)),
      );
      expect(amountEditor.focusNode.hasFocus, isTrue);

      final save = tester.widget<FilledButton>(
        find.byKey(const Key('pantry-save')),
      );
      save.onPressed!();
      save.onPressed!();
      await tester.pump();

      expect(controller.savedPantryItems, hasLength(1));
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const Key('pantry-dialog-content')),
            )
            .ignoring,
        isTrue,
      );
      expect(amountEditor.focusNode.hasFocus, isFalse);
      expect(
        (tester.widget(find.byKey(const Key('pantry-dialog-pop-scope')))
                as PopScope<dynamic>)
            .canPop,
        isFalse,
      );

      await tester.tapAt(const Offset(10, 10));
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.text('Vorrat erfassen'), findsOneWidget);
      expect(controller.savedPantryItems, hasLength(1));
      pendingSave.complete();
      await tester.pumpAndSettle();
      expect(find.text('Vorrat erfassen'), findsNothing);
    },
  );
}

Widget _screen(
  _NutritionToolsController controller, {
  Locale locale = const Locale('de'),
}) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const NutritionToolsScreen(),
  ),
);

class _NutritionToolsController extends CarePilotController {
  _NutritionToolsController({
    required this.onSearch,
    this.snapshotFoods = const [],
    this.onSaveRecipe,
    this.onSavePantryItem,
  });

  final Future<List<Food>> Function(String query) onSearch;
  final List<Food> snapshotFoods;
  final Future<void> Function(Recipe recipe)? onSaveRecipe;
  final Future<void> Function(PantryItem item)? onSavePantryItem;
  final savedRecipes = <Recipe>[];
  final savedPantryItems = <PantryItem>[];

  @override
  Future<AppSnapshot> build() async => _snapshot(snapshotFoods);

  @override
  Future<List<Food>> searchFoods(String query) => onSearch(query);

  @override
  Future<void> saveRecipe(Recipe recipe) async {
    savedRecipes.add(recipe);
    await onSaveRecipe?.call(recipe);
  }

  @override
  Future<void> savePantryItem(PantryItem item) async {
    savedPantryItems.add(item);
    await onSavePantryItem?.call(item);
  }
}

AppSnapshot _snapshot(List<Food> foods) => AppSnapshot(
  profile: const UserProfile(
    id: 'profile',
    goal: 'general',
    diet: 'omnivore',
    activityLevel: 'moderate',
    caloriesVisible: true,
    completed: true,
  ),
  foods: foods,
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

Food _food(String id, String name) => Food(
  id: id,
  name: name,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.estimated,
  source: 'Local test data',
);
