import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_product_metadata.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:carepilot/features/nutrition/presentation/add_meal_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final apple = _food('apple', 'Apfel');
  final bread = _food(
    'bread',
    'Vollkornbrot',
    servingSize: '1 Scheibe (50 g)',
    servingQuantity: 50,
  );
  final banana = _food('banana', 'Banane');

  testWidgets('does not select the first supplied food by default', (
    tester,
  ) async {
    await tester.pumpWidget(_dialog(foods: [apple, bread]));

    expect(find.byKey(const Key('meal-empty-selection')), findsOneWidget);
    expect(find.byKey(const Key('meal-selected-food-apple')), findsNothing);
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets(
    'fills a recent complete meal as an editable draft without saving it',
    (tester) async {
      final pendingSave = Completer<void>();
      final controller = _PendingMealController(pendingSave);
      final suggestion = RecentMealSuggestion(
        items: [
          MealItem(food: apple, grams: 140),
          MealItem(food: bread, grams: 50),
        ],
        label: 'Breakfast bowl',
        slot: MealSlot.breakfast,
      );
      await tester.pumpWidget(
        _dialog(
          foods: [apple, bread],
          locale: const Locale('en'),
          controller: controller,
          recentMealSuggestions: [suggestion],
        ),
      );

      final recentMeal = find.byKey(const Key('meal-recent-complete-0'));
      expect(recentMeal, findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);

      await tester.ensureVisible(recentMeal);
      await tester.tap(recentMeal);
      await tester.pump();

      expect(find.byKey(const Key('meal-selected-food-apple')), findsOneWidget);
      expect(find.byKey(const Key('meal-selected-food-bread')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-apple')),
            )
            .controller!
            .text,
        '140',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-bread')),
            )
            .controller!
            .text,
        '50',
      );
      expect(
        tester.widget<TextField>(find.byKey(const Key('meal-label'))).controller!.text,
        'Breakfast bowl',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<MealSlot>>(
              find.byType(DropdownButtonFormField<MealSlot>),
            )
            .initialValue,
        MealSlot.breakfast,
      );
      expect(controller.addCalls, 0);
      expect(_saveButton(tester).onPressed, isNotNull);
      expect(recentMeal, findsNothing);
    },
  );

  testWidgets('does not offer recent meal shortcuts for a nonempty draft', (
    tester,
  ) async {
    final suggestion = RecentMealSuggestion(
      items: [MealItem(food: bread, grams: 50)],
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple, bread],
        initialItems: [MealItem(food: apple, grams: 100)],
        recentMealSuggestions: [suggestion],
      ),
    );

    expect(find.byKey(const Key('meal-selected-food-apple')), findsOneWidget);
    expect(find.byKey(const Key('meal-recent-complete-0')), findsNothing);
  });

  testWidgets(
    'free-text suggestions are unselected and cannot save by default',
    (tester) async {
      await tester.pumpWidget(_dialog(foods: [bread]));

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '100 g Vollkornbrot',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      final candidate = find.byKey(const Key('meal-parsed-candidate-bread'));
      expect(candidate, findsOneWidget);
      expect(tester.widget<CheckboxListTile>(candidate).value, isFalse);
      expect(_saveButton(tester).onPressed, isNull);

      await tester.tap(candidate);
      await tester.pump();

      expect(find.byKey(const Key('meal-selected-food-bread')), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.tap(candidate);
      await tester.pump();

      expect(find.byKey(const Key('meal-selected-food-bread')), findsNothing);
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets(
    'requires a manual amount for ambiguous or millilitre free-text matches',
    (tester) async {
      final milk = _food('milk', 'Milch');
      await tester.pumpWidget(_dialog(foods: [bread, banana, milk]));

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '100 g Vollkornbrot und 200 g Banane',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      final breadCandidate = find.byKey(
        const Key('meal-parsed-candidate-bread'),
      );
      expect(breadCandidate, findsOneWidget);
      expect(
        find.byKey(const Key('meal-parsed-candidate-banana')),
        findsOneWidget,
      );
      await tester.tap(breadCandidate);
      await tester.pump();

      final breadAmount = tester.widget<TextField>(
        find.byKey(const Key('meal-item-quantity-bread')),
      );
      expect(breadAmount.controller!.text, isEmpty);
      expect(_saveButton(tester).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('meal-item-quantity-bread')),
        '80',
      );
      await tester.pump();
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('meal-item-remove-bread')));
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '250 ml Milch',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      expect(
        find.byKey(const Key('meal-parsed-candidate-milk')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('meal-parsed-candidate-milk')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('meal-item-quantity-milk')))
            .controller!
            .text,
        isEmpty,
      );
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets(
    'uses local catalog search for text suggestions absent from the snapshot',
    (tester) async {
      final oats = _food('oats', 'Haferflocken');
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          localFoodSearch: (query) async {
            queries.add(query);
            return query == 'haferflocken' ? [oats] : const [];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '100 g Haferflocken',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      await tester.pump();

      final candidate = find.byKey(const Key('meal-parsed-candidate-oats'));
      expect(queries, ['haferflocken']);
      expect(candidate, findsOneWidget);
      expect(tester.widget<CheckboxListTile>(candidate).value, isFalse);
      expect(find.byKey(const Key('meal-selected-food-oats')), findsNothing);
    },
  );

  testWidgets(
    'uses an exact local catalog alias when parsing free text',
    (tester) async {
      final breadRoll = _food('bread-roll', 'Brötchen');
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          localFoodSearchResults: (query) async {
            queries.add(query);
            return query == 'semmel'
                ? [
                    FoodSearchResult(
                      food: breadRoll,
                      match: FoodSearchMatch.exact,
                      isFavorite: false,
                      useCount: 0,
                    ),
                  ]
                : const [];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '75 g Semmel',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      await tester.pump();

      expect(queries, ['semmel']);
      final candidate = find.byKey(
        const Key('meal-parsed-candidate-bread-roll'),
      );
      expect(candidate, findsOneWidget);
      await tester.tap(candidate);
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-bread-roll')),
            )
            .controller!
            .text,
        '75',
      );
    },
  );

  testWidgets(
    'offers a consented online search for one unmatched free-text term only',
    (tester) async {
      var consented = false;
      var confirmedRemoteSearches = 0;
      final requestedTerms = <String>[];
      final controller = _OnlineFoodController(
        onSearch: (query) async {
          requestedTerms.add(query);
          if (!consented) {
            throw const ExternalCatalogConsentRequired(
              ExternalCatalogProvider.openFoodFactsTextSearch,
            );
          }
          confirmedRemoteSearches++;
          return const [];
        },
        onSetConsent: (enabled) async => consented = enabled,
      );
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          controller: controller,
          locale: const Locale('en'),
          localFoodSearch: (_) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '75 g Semmel',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await _pumpDialog(tester);

      final onlineFallback = find.byKey(
        const Key('meal-parse-online-food-search'),
      );
      expect(onlineFallback, findsOneWidget);
      expect(requestedTerms, isEmpty);
      expect(find.textContaining('only that term'), findsOneWidget);

      await tester.ensureVisible(onlineFallback);
      await tester.tap(onlineFallback);
      await _pumpDialog(tester);

      expect(requestedTerms, ['Semmel']);
      expect(confirmedRemoteSearches, 0);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('meal-food-search')))
            .controller!
            .text,
        'Semmel',
      );
      await tester.tap(find.byKey(const Key('meal-online-consent-allow')));
      await _pumpDialog(tester);

      expect(consented, isTrue);
      expect(confirmedRemoteSearches, 1);
      expect(requestedTerms, ['Semmel', 'Semmel']);
    },
  );

  testWidgets(
    'does not offer an online lookup for unmatched multi-term free text',
    (tester) async {
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          localFoodSearch: (_) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '75 g Semmel und Croissant',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await _pumpDialog(tester);

      expect(
        find.byKey(const Key('meal-parse-online-food-search')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'keeps a later meaningful text-parse token beyond the normalized prefix',
    (tester) async {
      final oats = _food('oats', 'Haferflocken');
      final queries = <String>[];
      final description =
          '${List.filled(35, 'und').join(' ')} 100 g Haferflocken';
      expect(description.length, greaterThan(120));
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          localFoodSearch: (query) async {
            queries.add(query);
            return query == 'haferflocken' ? [oats] : const [];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        description,
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      await tester.pump();

      expect(queries, ['haferflocken']);
      expect(
        find.byKey(const Key('meal-parsed-candidate-oats')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'interleaves local text-parse groups so later terms are not starved',
    (tester) async {
      final broadMatches = List.generate(
        20,
        (index) => _food('oats-$index', 'Haferflocken Treffer $index'),
      );
      final yogurt = _food('yogurt', 'Joghurt');
      final plainBread = _food('plain-bread', 'Brot');
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          localFoodSearch: (query) async {
            queries.add(query);
            return switch (query) {
              'haferflocken' => broadMatches,
              'banane' => [banana],
              'joghurt' => [yogurt],
              'brot' => [plainBread],
              _ => const [],
            };
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '100 g Haferflocken Banane Joghurt Brot',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      await tester.pump();

      expect(queries, ['haferflocken', 'banane', 'joghurt', 'brot']);
      expect(
        find.byKey(const Key('meal-parsed-candidate-banana')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('meal-parsed-candidate-yogurt')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('meal-parsed-candidate-plain-bread')),
        findsOneWidget,
      );
    },
  );

  testWidgets('ignores stale local text-parse results after editing', (
    tester,
  ) async {
    final oats = _food('oats', 'Haferflocken');
    final firstLookup = Completer<List<Food>>();
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        localFoodSearch: (query) => switch (query) {
          'haferflocken' => firstLookup.future,
          'vollkornbrot' => Future.value([bread]),
          _ => Future.value(const []),
        },
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '100 g Haferflocken',
    );
    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '100 g Vollkornbrot',
    );
    await tester.pump();
    firstLookup.complete([oats]);
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('meal-parsed-candidate-oats')), findsNothing);

    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const Key('meal-parsed-candidate-bread')),
      findsOneWidget,
    );
  });

  testWidgets('uses the provided list as a local fallback search', (
    tester,
  ) async {
    await tester.pumpWidget(_dialog(foods: [apple, bread, banana]));

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'brot');
    await _pumpLocalSearch(tester);

    expect(find.byKey(const Key('meal-food-result-bread')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);
    expect(find.textContaining('Keine Online-Suche'), findsWidgets);
  });

  testWidgets(
    'uses a deliberately selected local result’s valid last amount and keeps it editable',
    (tester) async {
      final oats = _food(
        'oats',
        'Oats',
        servingSize: '40 g',
        servingQuantity: 40,
      );
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          locale: const Locale('en'),
          localFoodSearchResults: (_) async => [
            FoodSearchResult(
              food: oats,
              match: FoodSearchMatch.exact,
              isFavorite: false,
              useCount: 3,
              lastUsedAt: DateTime.utc(2026, 7, 19),
              lastAmount: 175,
            ),
          ],
        ),
      );

      await tester.enterText(find.byKey(const Key('meal-food-search')), 'oa');
      await _pumpLocalSearch(tester);

      expect(find.byKey(const Key('meal-selected-food-oats')), findsNothing);
      await tester.tap(find.byKey(const Key('meal-food-result-oats')));
      await tester.pump();

      final quantity = find.byKey(const Key('meal-item-quantity-oats'));
      expect(tester.widget<TextField>(quantity).controller!.text, '175');
      expect(
        find.text('Last used: 175 g/ml. You can change it.'),
        findsOneWidget,
      );

      await tester.enterText(quantity, '120');
      await tester.pump();
      expect(tester.widget<TextField>(quantity).controller!.text, '120');
    },
  );

  testWidgets(
    'uses matching metadata for an intentionally supplied food only',
    (tester) async {
      final oats = _food('initial-oats', 'Initial oats');
      final usedAt = DateTime.utc(2026, 7, 19);
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          locale: const Locale('en'),
          initialFood: oats,
          initialFoodSearchResult: FoodSearchResult(
            food: oats,
            match: FoodSearchMatch.browse,
            isFavorite: false,
            useCount: 2,
            lastUsedAt: usedAt,
            lastAmount: 160,
          ),
        ),
      );

      final quantity = find.byKey(const Key('meal-item-quantity-initial-oats'));
      expect(tester.widget<TextField>(quantity).controller!.text, '160');
      expect(
        find.text('Last used: 160 g/ml. You can change it.'),
        findsOneWidget,
      );

      final other = _food('other', 'Other');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          locale: const Locale('en'),
          initialFood: oats,
          initialFoodSearchResult: FoodSearchResult(
            food: other,
            match: FoodSearchMatch.browse,
            isFavorite: false,
            useCount: 1,
            lastUsedAt: usedAt,
            lastAmount: 999,
          ),
        ),
      );

      expect(tester.widget<TextField>(quantity).controller!.text, '100');
      expect(find.textContaining('Last used:'), findsNothing);
    },
  );

  testWidgets('falls back from stale or invalid last amounts', (tester) async {
    final servingFood = _food(
      'serving',
      'Serving food',
      servingSize: '45 g',
      servingQuantity: 45,
    );
    await tester.pumpWidget(
      _dialog(
        foods: [servingFood],
        locale: const Locale('en'),
        localFoodSearchResults: (_) async => [
          FoodSearchResult(
            food: servingFood,
            match: FoodSearchMatch.exact,
            isFavorite: false,
            useCount: 1,
            lastAmount: 180,
          ),
        ],
      ),
    );
    await tester.enterText(find.byKey(const Key('meal-food-search')), 'se');
    await _pumpLocalSearch(tester);
    await tester.tap(find.byKey(const Key('meal-food-result-serving')));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('meal-item-quantity-serving')),
          )
          .controller!
          .text,
      '45',
    );
    expect(find.textContaining('Last used:'), findsNothing);

    final plainFood = _food('plain', 'Plain food');
    await tester.pumpWidget(
      _dialog(
        foods: [plainFood],
        locale: const Locale('en'),
        localFoodSearchResults: (_) async => [
          FoodSearchResult(
            food: plainFood,
            match: FoodSearchMatch.exact,
            isFavorite: false,
            useCount: 1,
            lastUsedAt: DateTime.utc(2026, 7, 19),
            lastAmount: 5000.1,
          ),
        ],
      ),
    );
    await tester.enterText(find.byKey(const Key('meal-food-search')), 'pl');
    await _pumpLocalSearch(tester);
    final plainResult = find.byKey(const Key('meal-food-result-plain'));
    await tester.ensureVisible(plainResult);
    await tester.tap(plainResult);
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-item-quantity-plain')))
          .controller!
          .text,
      '100',
    );
  });

  testWidgets(
    'uses supplied preference metadata for favorite, recent, and frequent choices',
    (tester) async {
      final favorite = _food('favorite', 'Favorite food');
      final recent = _food('recent', 'Recent food');
      final frequent = _food('frequent', 'Frequent food');
      final invalidFrequent = _food('invalid-frequent', 'Invalid frequent');
      final undatedFrequent = _food('undated-frequent', 'Undated frequent');
      final usedAt = DateTime.utc(2026, 7, 19);
      await tester.pumpWidget(
        _dialog(
          foods: [favorite],
          locale: const Locale('en'),
          foodSearchResults: [
            FoodSearchResult(
              food: favorite,
              match: FoodSearchMatch.browse,
              isFavorite: true,
              useCount: 2,
              lastUsedAt: usedAt,
              lastAmount: 80,
            ),
          ],
          favoriteFoodIds: {favorite.id},
          recentFoods: [recent],
          recentFoodSearchResults: [
            FoodSearchResult(
              food: recent,
              match: FoodSearchMatch.browse,
              isFavorite: false,
              useCount: 1,
              lastUsedAt: usedAt,
              lastAmount: 140,
            ),
          ],
          frequentFoodSearchResults: [
            FoodSearchResult(
              food: favorite,
              match: FoodSearchMatch.browse,
              isFavorite: true,
              useCount: 6,
              lastUsedAt: usedAt,
              lastAmount: 80,
            ),
            FoodSearchResult(
              food: recent,
              match: FoodSearchMatch.browse,
              isFavorite: false,
              useCount: 4,
              lastUsedAt: usedAt,
              lastAmount: 140,
            ),
            FoodSearchResult(
              food: frequent,
              match: FoodSearchMatch.browse,
              isFavorite: false,
              useCount: 3,
              lastUsedAt: usedAt,
              lastAmount: 90,
            ),
            FoodSearchResult(
              food: invalidFrequent,
              match: FoodSearchMatch.browse,
              isFavorite: false,
              useCount: 8,
              lastUsedAt: usedAt,
            ),
            FoodSearchResult(
              food: undatedFrequent,
              match: FoodSearchMatch.browse,
              isFavorite: false,
              useCount: 8,
              lastAmount: 120,
            ),
          ],
        ),
      );

      expect(find.text('Frequently used'), findsOneWidget);
      expect(find.text('Invalid frequent'), findsNothing);
      expect(find.text('Undated frequent'), findsNothing);
      await tester.tap(find.text('Favorite food'));
      await tester.pump();
      final recentChoice = find.text('Recent food');
      await tester.ensureVisible(recentChoice);
      await tester.tap(recentChoice);
      await tester.pump();
      final frequentChoice = find.text('Frequent food');
      await tester.ensureVisible(frequentChoice);
      await tester.tap(frequentChoice);
      await tester.pump();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-favorite')),
            )
            .controller!
            .text,
        '80',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-recent')),
            )
            .controller!
            .text,
        '140',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-frequent')),
            )
            .controller!
            .text,
        '90',
      );
    },
  );

  testWidgets('falls back to English catalog names without a local index', (
    tester,
  ) async {
    final oats = _food(
      'oats',
      'Haferflocken',
      englishDisplayName: 'Rolled oats',
    );
    await tester.pumpWidget(_dialog(foods: [oats], locale: const Locale('en')));

    await tester.enterText(
      find.byKey(const Key('meal-food-search')),
      'rolled oats',
    );
    await _pumpLocalSearch(tester);

    expect(find.byKey(const Key('meal-food-result-oats')), findsOneWidget);
    expect(find.text('Rolled oats'), findsOneWidget);
  });

  testWidgets(
    'uses the English catalog display name in local search and selection',
    (tester) async {
      final oats = _food(
        'oats',
        'Haferflocken',
        englishDisplayName: 'Rolled oats',
      );
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          locale: const Locale('en'),
          localFoodSearch: (_) async => [oats],
        ),
      );

      await tester.enterText(find.byKey(const Key('meal-food-search')), 'oa');
      await _pumpLocalSearch(tester);

      final result = find.byKey(const Key('meal-food-result-oats'));
      expect(result, findsOneWidget);
      expect(find.text('Rolled oats'), findsOneWidget);
      expect(find.text('Haferflocken'), findsNothing);

      await tester.tap(result);
      await tester.pump();

      final selected = find.byKey(const Key('meal-selected-food-oats'));
      expect(selected, findsOneWidget);
      expect(
        find.descendant(of: selected, matching: find.text('Rolled oats')),
        findsOneWidget,
      );
    },
  );

  testWidgets('debounces the local callback after two characters', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        localFoodSearch: (query) async {
          queries.add(query);
          return [apple];
        },
      ),
    );

    final search = find.byKey(const Key('meal-food-search'));
    await tester.enterText(search, 'a');
    await tester.pump();
    expect(queries, isEmpty);

    await tester.enterText(search, 'ap');
    await tester.pump();

    expect(queries, isEmpty);
    await _pumpLocalSearch(tester);
    expect(queries, ['ap']);
    expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);
  });

  testWidgets('keeps only the latest local search within the debounce window', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        localFoodSearch: (query) async {
          queries.add(query);
          return [apple];
        },
      ),
    );

    final search = find.byKey(const Key('meal-food-search'));
    await tester.enterText(search, 'ap');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(search, 'app');
    await tester.pump(const Duration(milliseconds: 100));

    expect(queries, isEmpty);
    await _pumpLocalSearch(
      tester,
      remaining: const Duration(milliseconds: 100),
    );

    expect(queries, ['app']);
    expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);
  });

  testWidgets('clears local results immediately for a short query', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        localFoodSearch: (query) async {
          queries.add(query);
          return [apple];
        },
      ),
    );

    final search = find.byKey(const Key('meal-food-search'));
    await tester.enterText(search, 'ap');
    await _pumpLocalSearch(tester);
    expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);

    await tester.enterText(search, 'a');
    await tester.pump();

    expect(queries, ['ap']);
    expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);
    expect(find.byKey(const Key('meal-search-minimum')), findsOneWidget);
  });

  testWidgets('ignores stale local search results and caps the display at 20', (
    tester,
  ) async {
    final first = Completer<List<FoodSearchResult>>();
    final second = Completer<List<FoodSearchResult>>();
    var calls = 0;
    final extraFoods = List.generate(
      21,
      (index) => _food('extra-$index', 'Treffer $index'),
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple, banana],
        localFoodSearchResults: (_) =>
            ++calls == 1 ? first.future : second.future,
      ),
    );

    final search = find.byKey(const Key('meal-food-search'));
    await tester.enterText(search, 'ap');
    await _pumpLocalSearch(tester);
    await tester.enterText(search, 'ba');
    await _pumpLocalSearch(tester);

    second.complete([
      FoodSearchResult(
        food: banana,
        match: FoodSearchMatch.exact,
        isFavorite: false,
        useCount: 0,
      ),
      ...extraFoods.map(
        (food) => FoodSearchResult(
          food: food,
          match: FoodSearchMatch.token,
          isFavorite: false,
          useCount: 0,
        ),
      ),
    ]);
    await tester.pump();
    first.complete([
      FoodSearchResult(
        food: apple,
        match: FoodSearchMatch.exact,
        isFavorite: false,
        useCount: 0,
      ),
    ]);
    await tester.pump();

    expect(find.byKey(const Key('meal-food-result-banana')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);
    expect(find.byKey(const Key('meal-food-result-extra-18')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-extra-19')), findsNothing);
  });

  testWidgets(
    'keeps intentionally supplied food selected and validates quantity',
    (tester) async {
      await tester.pumpWidget(_dialog(foods: [bread], initialFood: bread));

      expect(find.byKey(const Key('meal-selected-food-bread')), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.enterText(
        find.byKey(const Key('meal-item-quantity-bread')),
        '0',
      );
      await tester.pump();

      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets('keeps a millilitre serving out of grams-based shortcuts', (
    tester,
  ) async {
    final drink = _food(
      'drink',
      'Oat drink',
      servingSize: '250 ml',
      servingQuantity: 250,
    );
    await tester.pumpWidget(
      _dialog(
        foods: [drink],
        locale: const Locale('en'),
        localFoodSearchResults: (_) async => [
          FoodSearchResult(
            food: drink,
            match: FoodSearchMatch.exact,
            isFavorite: false,
            useCount: 0,
          ),
        ],
      ),
    );

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'dr');
    await _pumpLocalSearch(tester);
    await tester.tap(find.byKey(const Key('meal-food-result-drink')));
    await tester.pump();

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-item-quantity-drink')))
          .controller!
          .text,
      '100',
    );
    expect(find.byKey(const Key('meal-serving-preset-drink')), findsNothing);
  });

  testWidgets('applies a source-listed amount for a slice preset', (
    tester,
  ) async {
    final slicedBread = _food(
      'sliced-bread',
      'Sliced bread',
      servingSize: '1 slice (30 g)',
      servingQuantity: 30,
    );
    await tester.pumpWidget(
      _dialog(
        foods: [slicedBread],
        initialFood: slicedBread,
        locale: const Locale('en'),
      ),
    );

    expect(find.text('Serving: 1 slice (30 g)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('meal-serving-preset-sliced-bread')));
    await tester.pump();

    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('meal-item-quantity-sliced-bread')),
          )
          .controller!
          .text,
      '30',
    );
  });

  testWidgets('does not expose a numeric-only serving as a preset', (
    tester,
  ) async {
    final incomplete = _food(
      'incomplete-serving',
      'Incomplete serving',
      servingQuantity: 30,
    );
    await tester.pumpWidget(
      _dialog(
        foods: [incomplete],
        initialFood: incomplete,
        locale: const Locale('en'),
      ),
    );

    expect(
      find.byKey(const Key('meal-serving-preset-incomplete-serving')),
      findsNothing,
    );
  });

  testWidgets('keeps copied meal items intentionally selected', (tester) async {
    await tester.pumpWidget(
      _dialog(
        foods: [apple, bread],
        initialItems: [MealItem(food: bread, grams: 75)],
      ),
    );

    expect(find.byKey(const Key('meal-selected-food-bread')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-item-quantity-bread')))
          .controller!
          .text,
      '75',
    );
    expect(_saveButton(tester).onPressed, isNotNull);
  });

  testWidgets(
    'keeps the meal dialog mounted and releases focused input while saving',
    (tester) async {
      final pendingSave = Completer<void>();
      final controller = _PendingMealController(pendingSave);
      await tester.pumpWidget(
        _mealDialogRoute(food: bread, controller: controller),
      );

      await tester.tap(find.byKey(const Key('open-meal-dialog')));
      await tester.pumpAndSettle();
      final quantity = find.byKey(const Key('meal-item-quantity-bread'));
      await tester.ensureVisible(quantity);
      await tester.tap(quantity);
      await tester.pump();
      final quantityEditor = tester.widget<EditableText>(
        find.descendant(of: quantity, matching: find.byType(EditableText)),
      );
      expect(quantityEditor.focusNode.hasFocus, isTrue);

      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pump();

      expect(controller.addCalls, 1);
      expect(
        tester
            .widget<IgnorePointer>(find.byKey(const Key('meal-dialog-content')))
            .ignoring,
        isTrue,
      );
      expect(quantityEditor.focusNode.hasFocus, isFalse);

      await tester.tapAt(const Offset(10, 10));
      await tester.pump();

      expect(find.byType(AddMealDialog), findsOneWidget);
      expect(controller.addCalls, 1);
      pendingSave.complete();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('never starts an online food lookup while typing', (
    tester,
  ) async {
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) async {
        requestedTerms.add(query);
        return const [];
      },
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'hafer');
    await tester.pumpAndSettle();

    expect(requestedTerms, isEmpty);
    expect(find.byKey(const Key('meal-online-food-search')), findsOneWidget);
  });

  testWidgets('blocks unsafe online query text before consent or network', (
    tester,
  ) async {
    var onlineCalls = 0;
    final controller = _OnlineFoodController(
      onSearch: (_) async {
        onlineCalls++;
        return const [];
      },
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    for (final query in ['hafer\u202e']) {
      await tester.enterText(find.byKey(const Key('meal-food-search')), query);
      await tester.pump();

      expect(
        find.textContaining('akzeptiert nur sichtbaren Text'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('meal-online-food-search')),
            )
            .onPressed,
        isNull,
      );
    }
    expect(onlineCalls, 0);
  });

  testWidgets('does not overlap explicit online lookups after query changes', (
    tester,
  ) async {
    final firstLookup = Completer<List<OpenFoodFactsTextSearchCandidate>>();
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) {
        requestedTerms.add(query);
        return requestedTerms.length == 1
            ? firstLookup.future
            : Future.value(const []);
      },
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'hafer');
    await tester.pump();
    final onlineButton = find.byKey(const Key('meal-online-food-search'));
    await tester.ensureVisible(onlineButton);
    await tester.tap(onlineButton);
    await tester.pump();
    expect(requestedTerms, ['hafer']);

    await tester.enterText(
      find.byKey(const Key('meal-food-search')),
      'hafermilch',
    );
    await tester.pump();
    expect(tester.widget<OutlinedButton>(onlineButton).onPressed, isNull);
    expect(
      find.textContaining('zuvor angeforderte Online-Suche'),
      findsOneWidget,
    );
    expect(requestedTerms, ['hafer']);

    firstLookup.complete(const []);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<OutlinedButton>(onlineButton).onPressed, isNotNull);

    await tester.ensureVisible(onlineButton);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(onlineButton);
    await tester.pump();
    expect(requestedTerms, ['hafer', 'hafermilch']);
  });

  testWidgets('does not start duplicate online lookups on rapid activation', (
    tester,
  ) async {
    final pendingLookup = Completer<List<OpenFoodFactsTextSearchCandidate>>();
    var lookupCalls = 0;
    final controller = _OnlineFoodController(
      onSearch: (_) {
        lookupCalls++;
        return pendingLookup.future;
      },
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'hafer');
    await tester.pump();
    final onlineButton = find.byKey(const Key('meal-online-food-search'));
    await tester.ensureVisible(onlineButton);
    await tester.tap(onlineButton);
    await tester.tap(onlineButton);
    await tester.pump();

    expect(lookupCalls, 1);
    pendingLookup.complete(const []);
    await tester.pump();
    await tester.pump();
  });

  testWidgets('keeps an Open Food Facts cooldown through a query edit', (
    tester,
  ) async {
    final pendingLookup = Completer<List<OpenFoodFactsTextSearchCandidate>>();
    var lookupCalls = 0;
    final localQueries = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (_) {
        lookupCalls++;
        return pendingLookup.future;
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        locale: const Locale('en'),
        localFoodSearch: (query) async {
          localQueries.add(query);
          return query == 'ap' ? [apple] : const [];
        },
      ),
    );

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'oats');
    await tester.pump();
    final onlineButton = find.byKey(const Key('meal-online-food-search'));
    await tester.ensureVisible(onlineButton);
    await tester.tap(onlineButton);
    await tester.enterText(find.byKey(const Key('meal-food-search')), 'ap');
    pendingLookup.completeError(
      const ExternalCatalogRateLimited(
        ExternalCatalogProvider.openFoodFactsTextSearch,
        retryAfter: Duration(seconds: 6),
      ),
    );
    await _pumpDialog(tester);
    await _pumpLocalSearch(tester);

    expect(
      find.byKey(const Key('meal-online-search-rate-limited')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Please wait about 6 seconds before searching Open Food Facts again. '
        'Local search remains available.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<OutlinedButton>(onlineButton).onPressed, isNull);
    expect(localQueries, contains('ap'));
    expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pump();

    expect(tester.widget<OutlinedButton>(onlineButton).onPressed, isNotNull);
    expect(lookupCalls, 1);
  });

  testWidgets('does not issue an online lookup when consent is dismissed', (
    tester,
  ) async {
    var consented = false;
    var networkLookups = 0;
    final controller = _OnlineFoodController(
      onSearch: (_) async {
        if (!consented) {
          throw const ExternalCatalogConsentRequired(
            ExternalCatalogProvider.openFoodFactsTextSearch,
          );
        }
        networkLookups++;
        return const [];
      },
      onSetConsent: (enabled) async => consented = enabled,
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'hafer');
    await tester.pump();
    final onlineButton = find.byKey(const Key('meal-online-food-search'));
    await tester.ensureVisible(onlineButton);
    await tester.tap(onlineButton);
    await _pumpDialog(tester);
    expect(
      find.byKey(const Key('meal-online-consent-dismiss')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('meal-online-consent-dismiss')));
    await _pumpDialog(tester);

    expect(consented, isFalse);
    expect(networkLookups, 0);
    expect(
      find.byKey(const Key('meal-online-food-result-4001234567891')),
      findsNothing,
    );
  });

  testWidgets('shows English just-in-time Open Food Facts consent', (
    tester,
  ) async {
    final controller = _OnlineFoodController(
      onSearch: (_) async => throw const ExternalCatalogConsentRequired(
        ExternalCatalogProvider.openFoodFactsTextSearch,
      ),
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        locale: const Locale('en'),
      ),
    );

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'oats');
    await tester.pump();
    final onlineButton = find.byKey(const Key('meal-online-food-search'));
    await tester.ensureVisible(onlineButton);
    await tester.tap(onlineButton);
    await _pumpDialog(tester);

    expect(find.text('Allow Open Food Facts on this device?'), findsOneWidget);
    expect(
      find.textContaining('only the typed food term will be sent'),
      findsOneWidget,
    );
    expect(find.text('Don’t allow'), findsOneWidget);
    expect(find.text('Allow and search'), findsOneWidget);
  });

  testWidgets('uses English free-text and local database-search copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        locale: const Locale('en'),
        localFoodSearch: (_) async => [apple],
      ),
    );

    expect(find.text('Record meal'), findsOneWidget);
    expect(find.text('Find local suggestions'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Local food search. No online search.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Searches only on this device. No online search or data transfer.',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('meal-food-search')), 'ap');
    await _pumpLocalSearch(tester);

    expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);
  });

  testWidgets(
    'uses localized Open Food Facts provenance rather than candidate copy',
    (tester) async {
      var consented = false;
      final controller = _OnlineFoodController(
        onSearch: (_) async {
          if (!consented) {
            throw const ExternalCatalogConsentRequired(
              ExternalCatalogProvider.openFoodFactsTextSearch,
            );
          }
          return [
            _onlineCandidate(
              source: 'Untrusted English provider source',
              regionDisclosure: 'Untrusted English region copy',
              uncertaintyNote: 'Untrusted English uncertainty copy',
              lookupRationale: 'Untrusted English rationale copy',
            ),
          ];
        },
        onSetConsent: (enabled) async => consented = enabled,
      );
      await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

      await _requestAndAllowOnlineSearch(tester);
      final candidate = find.byKey(
        const Key('meal-online-food-result-4001234567891'),
      );
      await tester.ensureVisible(candidate);

      expect(
        find.textContaining('Open Food Facts (Community-Daten)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('weltweite Community-Datenbank'),
        findsOneWidget,
      );
      expect(find.textContaining('Untrusted English'), findsNothing);

      await tester.tap(candidate);
      await _pumpDialog(tester);

      expect(
        find.textContaining('Fehlende Nährwerte bleiben absichtlich leer.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'requires completion and review for incomplete online nutrients',
    (tester) async {
      var consented = false;
      final controller = _OnlineFoodController(
        onSearch: (_) async {
          if (!consented) {
            throw const ExternalCatalogConsentRequired(
              ExternalCatalogProvider.openFoodFactsTextSearch,
            );
          }
          return [
            _onlineCandidate(
              energyKcal: 42,
              proteinG: null,
              carbsG: null,
              fatG: null,
              fiberG: null,
            ),
          ];
        },
        onSetConsent: (enabled) async => consented = enabled,
      );
      await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

      await _requestAndAllowOnlineSearch(tester);
      final candidate = find.byKey(
        const Key('meal-online-food-result-4001234567891'),
      );
      await tester.ensureVisible(candidate);
      await tester.tap(candidate);
      await _pumpDialog(tester);

      expect(
        find.byKey(const Key('manual-food-source-disclosure')),
        findsOneWidget,
      );
      final fields = tester.widgetList<TextFormField>(
        find.byType(TextFormField),
      );
      expect(fields.elementAt(2).controller!.text, '42.0');
      expect(fields.elementAt(3).controller!.text, isEmpty);
      expect(_manualSaveButton(tester).onPressed, isNull);

      final review = find.byKey(const Key('manual-food-review'));
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await tester.pump();

      expect(
        find.text('Etikettwert zwischen 0 und 100 erforderlich'),
        findsNWidgets(4),
      );
    },
  );

  testWidgets('drops unsafe online candidate text before it is displayed', (
    tester,
  ) async {
    var consented = false;
    final controller = _OnlineFoodController(
      onSearch: (_) async {
        if (!consented) {
          throw const ExternalCatalogConsentRequired(
            ExternalCatalogProvider.openFoodFactsTextSearch,
          );
        }
        return [_onlineCandidate(name: 'Hafer\u00adddrink')];
      },
      onSetConsent: (enabled) async => consented = enabled,
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await _requestAndAllowOnlineSearch(tester);

    expect(find.byKey(const Key('meal-online-search-empty')), findsOneWidget);
    expect(
      find.byKey(const Key('meal-online-food-result-4001234567891')),
      findsNothing,
    );
  });

  testWidgets('drops invalid online serving metadata before it is displayed', (
    tester,
  ) async {
    var consented = false;
    final controller = _OnlineFoodController(
      onSearch: (_) async {
        if (!consented) {
          throw const ExternalCatalogConsentRequired(
            ExternalCatalogProvider.openFoodFactsTextSearch,
          );
        }
        return [
          _onlineCandidate(
            servingSize: ['250', String.fromCharCode(0x00ad), ' ml'].join(),
          ),
          _onlineCandidate(servingSize: ' 250 ml '),
        ];
      },
      onSetConsent: (enabled) async => consented = enabled,
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await _requestAndAllowOnlineSearch(tester);

    expect(find.byKey(const Key('meal-online-search-empty')), findsOneWidget);
    expect(
      find.byKey(const Key('meal-online-food-result-4001234567891')),
      findsNothing,
    );
  });

  testWidgets('drops an invalid provider code before remote review', (
    tester,
  ) async {
    var consented = false;
    final controller = _OnlineFoodController(
      onSearch: (_) async {
        if (!consented) {
          throw const ExternalCatalogConsentRequired(
            ExternalCatalogProvider.openFoodFactsTextSearch,
          );
        }
        return [
          _onlineCandidate(
            productCode: '12345678',
            servingSize: '250 ml',
            servingQuantity: 250,
            nutriScoreGrade: 'b',
            productMetadata: _reviewedProductMetadata(),
          ),
        ];
      },
      onSetConsent: (enabled) async => consented = enabled,
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await _requestAndAllowOnlineSearch(tester);

    expect(find.byKey(const Key('meal-online-search-empty')), findsOneWidget);
    expect(
      find.byKey(const Key('meal-online-food-result-12345678')),
      findsNothing,
    );
    expect(find.byKey(const Key('manual-food-review')), findsNothing);
  });

  testWidgets(
    'saves unchanged reviewed online product metadata as community data',
    (tester) async {
      var consented = false;
      Food? saved;
      final controller = _OnlineFoodController(
        onSearch: (_) async {
          if (!consented) {
            throw const ExternalCatalogConsentRequired(
              ExternalCatalogProvider.openFoodFactsTextSearch,
            );
          }
          return [
            _onlineCandidate(
              servingSize: '250 ml',
              servingQuantity: 250,
              nutriScoreGrade: 'b',
              productMetadata: _reviewedProductMetadata(),
            ),
          ];
        },
        onSetConsent: (enabled) async => consented = enabled,
        onSave: (food) async => saved = food,
      );
      await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

      await _requestAndAllowOnlineSearch(tester);
      final candidate = find.byKey(
        const Key('meal-online-food-result-4001234567891'),
      );
      await tester.ensureVisible(candidate);
      await tester.tap(candidate);
      await _pumpDialog(tester);
      expect(
        find.byKey(const Key('manual-food-reported-package-details')),
        findsOneWidget,
      );
      expect(find.textContaining('Portion: 250 ml'), findsOneWidget);
      expect(
        find.textContaining('Gemeldete Portionsmenge: 250'),
        findsOneWidget,
      );
      expect(find.textContaining('Nutri-Score: B'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(2), '43');
      final review = find.byKey(const Key('manual-food-review'));
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Lokal speichern'),
            )
            .onPressed,
        isNull,
      );
      final metadataReview = find.byKey(
        const Key('manual-food-online-product-metadata-review'),
      );
      await tester.ensureVisible(metadataReview);
      await tester.tap(metadataReview);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await _pumpDialog(tester);

      expect(saved, isNotNull);
      expect(saved!.confidence, DataConfidence.community);
      expect(
        saved!.source,
        OpenFoodFactsTextSearchCandidate.reviewedFoodSource,
      );
      expect(saved!.barcode, '4001234567891');
      expect(saved!.energyKcal, 43);
      expect(saved!.servingSize, '250 ml');
      expect(saved!.servingQuantity, 250);
      expect(saved!.nutriScoreGrade, 'b');
      expect(saved!.allergenDataAvailable, isTrue);
      expect(saved!.allergenDataVersion, FoodAllergenMetadata.currentVersion);
      expect(saved!.allergenDataExplicitlyReviewed, isTrue);
      expect(saved!.allergenDataSourceArraysComplete, isTrue);
      expect(saved!.reviewedProductGtin, '4001234567891');
      expect(saved!.allergenTags, const ['en:gluten']);
      expect(saved!.traceTags, const ['en:soy']);
      expect(saved!.ingredientAnalysisTags, const ['en:vegan']);
      expect(saved!.safetyCategories, const ['caffeine']);
      expect(
        const FoodSafetyScreening().assess(saved!, _glutenProfile).verdict,
        ShoppingVerdict.conflict,
      );
      expect(
        find.byKey(Key('meal-selected-food-${saved!.id}')),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNotNull);
    },
  );

  testWidgets('clears online product details when the reviewed name changes', (
    tester,
  ) async {
    final saved = await _saveChangedOnlineProductIdentity(
      tester,
      editIdentity: (tester) => tester.enterText(
        find.byType(TextFormField).at(0),
        'Anderer Haferdrink',
      ),
    );

    _expectClearedOnlineProductDetails(saved);
    expect(
      const FoodSafetyScreening().assess(saved, _glutenProfile).verdict,
      ShoppingVerdict.unclear,
    );
  });

  testWidgets(
    'clears online product details when the reviewed barcode changes',
    (tester) async {
      final saved = await _saveChangedOnlineProductIdentity(
        tester,
        editIdentity: (tester) =>
            tester.enterText(find.byType(TextFormField).at(1), '4012345678901'),
      );

      _expectClearedOnlineProductDetails(saved);
    },
  );
}

Widget _dialog({
  required List<Food> foods,
  List<FoodSearchResult> foodSearchResults = const [],
  Set<String> favoriteFoodIds = const {},
  List<Food> recentFoods = const [],
  List<FoodSearchResult> recentFoodSearchResults = const [],
  List<FoodSearchResult> frequentFoodSearchResults = const [],
  List<RecentMealSuggestion> recentMealSuggestions = const [],
  Food? initialFood,
  FoodSearchResult? initialFoodSearchResult,
  List<MealItem> initialItems = const [],
  LocalFoodSearch? localFoodSearch,
  LocalFoodSearchResults? localFoodSearchResults,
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
      body: AddMealDialog(
        foods: foods,
        foodSearchResults: foodSearchResults,
        favoriteFoodIds: favoriteFoodIds,
        recentFoods: recentFoods,
        recentFoodSearchResults: recentFoodSearchResults,
        frequentFoodSearchResults: frequentFoodSearchResults,
        recentMealSuggestions: recentMealSuggestions,
        initialFood: initialFood,
        initialFoodSearchResult: initialFoodSearchResult,
        initialItems: initialItems,
        localFoodSearch: localFoodSearch,
        localFoodSearchResults: localFoodSearchResults,
      ),
    ),
  ),
);

Widget _mealDialogRoute({
  required Food food,
  required CarePilotController controller,
}) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            key: const Key('open-meal-dialog'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AddMealDialog(foods: [food], initialFood: food),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ),
);

FilledButton _saveButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(const Key('meal-save')));

FilledButton _manualSaveButton(WidgetTester tester) => tester
    .widget<FilledButton>(find.widgetWithText(FilledButton, 'Lokal speichern'));

Future<void> _requestAndAllowOnlineSearch(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('meal-food-search')), 'hafer');
  await tester.pump();
  final onlineButton = find.byKey(const Key('meal-online-food-search'));
  await tester.ensureVisible(onlineButton);
  await tester.tap(onlineButton);
  await _pumpDialog(tester);
  await tester.tap(find.byKey(const Key('meal-online-consent-allow')));
  await _pumpDialog(tester);
}

Future<void> _pumpDialog(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _pumpLocalSearch(
  WidgetTester tester, {
  Duration remaining = const Duration(milliseconds: 200),
}) async {
  await tester.pump(remaining);
  await tester.pump();
}

Food _food(
  String id,
  String name, {
  String? servingSize,
  double? servingQuantity,
  String? englishDisplayName,
}) => Food(
  id: id,
  name: name,
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.estimated,
  source: 'Test data',
  servingSize: servingSize,
  servingQuantity: servingQuantity,
  englishDisplayName: englishDisplayName,
);

OpenFoodFactsTextSearchCandidate _onlineCandidate({
  String productCode = '4001234567891',
  String name = 'Haferdrink',
  String source = OpenFoodFactsTextSearchCandidate.sourceDisclosure,
  String regionDisclosure =
      OpenFoodFactsTextSearchCandidate.defaultRegionDisclosure,
  String uncertaintyNote =
      OpenFoodFactsTextSearchCandidate.defaultUncertaintyNote,
  String lookupRationale =
      OpenFoodFactsTextSearchCandidate.legacyEndpointRationale,
  String? servingSize,
  double? servingQuantity,
  String? nutriScoreGrade,
  double? energyKcal = 42,
  double? proteinG = 1,
  double? carbsG = 7,
  double? fatG = 1,
  double? fiberG = 1,
  OpenFoodFactsProductMetadata productMetadata =
      const OpenFoodFactsProductMetadata.empty(),
}) => OpenFoodFactsTextSearchCandidate(
  productCode: productCode,
  name: name,
  brand: 'Beispielmarke',
  servingSize: servingSize,
  servingQuantity: servingQuantity,
  nutriScoreGrade: nutriScoreGrade,
  nutritionPer100g: OpenFoodFactsPer100gNutrition(
    energyKcal: energyKcal,
    proteinG: proteinG,
    carbsG: carbsG,
    fatG: fatG,
    fiberG: fiberG,
  ),
  source: source,
  regionDisclosure: regionDisclosure,
  uncertaintyNote: uncertaintyNote,
  lookupRationale: lookupRationale,
  productMetadata: productMetadata,
);

const _glutenProfile = UserProfile(
  id: 'gluten-profile',
  goal: 'wellbeing',
  diet: 'Glutenfrei',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

Future<Food> _saveChangedOnlineProductIdentity(
  WidgetTester tester, {
  required Future<void> Function(WidgetTester tester) editIdentity,
}) async {
  var consented = false;
  Food? saved;
  final controller = _OnlineFoodController(
    onSearch: (_) async {
      if (!consented) {
        throw const ExternalCatalogConsentRequired(
          ExternalCatalogProvider.openFoodFactsTextSearch,
        );
      }
      return [
        _onlineCandidate(
          servingSize: '250 ml',
          servingQuantity: 250,
          nutriScoreGrade: 'b',
          productMetadata: _reviewedProductMetadata(),
        ),
      ];
    },
    onSetConsent: (enabled) async => consented = enabled,
    onSave: (food) async => saved = food,
  );
  await tester.pumpWidget(
    _dialog(foods: [_food('apple', 'Apfel')], controller: controller),
  );

  await _requestAndAllowOnlineSearch(tester);
  final candidate = find.byKey(
    const Key('meal-online-food-result-4001234567891'),
  );
  await tester.ensureVisible(candidate);
  await tester.tap(candidate);
  await _pumpDialog(tester);

  await editIdentity(tester);
  await tester.pump();
  expect(
    find.byKey(const Key('manual-food-online-product-metadata-cleared')),
    findsOneWidget,
  );
  expect(
    find.byKey(const Key('manual-food-reported-package-details')),
    findsNothing,
  );

  final review = find.byKey(const Key('manual-food-review'));
  await tester.ensureVisible(review);
  await tester.tap(review);
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
  await _pumpDialog(tester);

  return saved!;
}

void _expectClearedOnlineProductDetails(Food food) {
  expect(food.source, 'Manuell übertragenes Herstelleretikett');
  expect(food.allergenDataAvailable, isFalse);
  expect(food.allergenDataVersion, 0);
  expect(food.reviewedProductGtin, isNull);
  expect(food.allergenTags, isEmpty);
  expect(food.traceTags, isEmpty);
  expect(food.ingredientAnalysisTags, isEmpty);
  expect(food.safetyCategories, isEmpty);
  expect(food.servingSize, isNull);
  expect(food.servingQuantity, isNull);
  expect(food.nutriScoreGrade, isNull);
}

OpenFoodFactsProductMetadata _reviewedProductMetadata({
  String sourceGtin = '4001234567891',
  List<String> allergenTags = const ['en:gluten'],
  List<String> traceTags = const ['en:soy'],
  List<String> ingredientAnalysisTags = const ['en:vegan'],
  List<String> categoryTags = const ['en:caffeinated-beverages'],
}) => OpenFoodFactsProductMetadata.parse({
  'code': sourceGtin,
  'allergens_tags': allergenTags,
  'traces_tags': traceTags,
  'ingredients_analysis_tags': ingredientAnalysisTags,
  'categories_tags': categoryTags,
}, sourceGtin: sourceGtin)!;

class _OnlineFoodController extends CarePilotController {
  _OnlineFoodController({
    required this.onSearch,
    this.onSetConsent,
    this.onSave,
  });

  final Future<List<OpenFoodFactsTextSearchCandidate>> Function(String query)
  onSearch;
  final Future<void> Function(bool enabled)? onSetConsent;
  final Future<void> Function(Food food)? onSave;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<List<OpenFoodFactsTextSearchCandidate>> searchOnlineFoods(
    String query,
  ) => onSearch(query);

  @override
  Future<void> setOpenFoodFactsTextSearchEnabled(bool enabled) async {
    await onSetConsent?.call(enabled);
  }

  @override
  Future<void> saveFood(Food food) async {
    await onSave?.call(food);
  }
}

class _PendingMealController extends CarePilotController {
  _PendingMealController(this._pendingSave);

  final Completer<void> _pendingSave;
  var addCalls = 0;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<MealEntrySafetyReview> reviewMealEntry(List<MealItem> items) async =>
      const MealEntrySafetyReview(
        profileAvailable: true,
        profileFingerprint: 'test-profile',
        foods: [],
      );

  @override
  Future<void> addMeal(
    List<MealItem> items, {
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) {
    addCalls++;
    return _pendingSave.future;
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
