import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_product_metadata.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:carepilot/features/nutrition/domain/food_text_segmenter.dart';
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

  testWidgets('starts with optional details and empty-state copy hidden', (
    tester,
  ) async {
    await tester.pumpWidget(_dialog(foods: [apple, bread]));

    expect(find.byKey(const Key('meal-empty-selection')), findsNothing);
    expect(find.byKey(const Key('meal-selected-food-apple')), findsNothing);
    expect(find.byKey(const Key('meal-details')), findsOneWidget);
    expect(find.byKey(const Key('meal-label')), findsNothing);
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets(
    'shows photo or label and barcode capture without an extra menu',
    (tester) async {
      await tester.pumpWidget(
        _dialog(foods: [apple], locale: const Locale('en')),
      );

      expect(find.byKey(const Key('meal-capture-options')), findsNothing);
      expect(find.byKey(const Key('meal-scan-barcode')), findsOneWidget);
      expect(find.byKey(const Key('meal-capture-photo')), findsOneWidget);
      expect(find.byKey(const Key('meal-scan-ingredients')), findsNothing);
      expect(find.text('Photo or label'), findsOneWidget);
    },
  );

  testWidgets('keeps selected-food maintenance in one actions menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dialog(foods: [apple], initialFood: apple, locale: const Locale('en')),
    );

    expect(find.byKey(const Key('meal-item-actions-apple')), findsOneWidget);
    expect(find.byKey(const Key('meal-item-favorite-apple')), findsNothing);
    expect(find.byKey(const Key('meal-item-remove-apple')), findsNothing);
    expect(
      find.byKey(const Key('meal-manage-personal-names-apple')),
      findsNothing,
    );

    final actions = find.byKey(const Key('meal-item-actions-apple'));
    await tester.ensureVisible(actions);
    await tester.tap(actions);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('meal-item-action-favorite-apple')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('meal-item-action-names-apple')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('meal-item-action-remove-apple')),
      findsOneWidget,
    );
  });

  testWidgets(
    'edits a historical meal with its timestamp, label, nullable slot, and duplicate items intact',
    (tester) async {
      final controller = _RecordingMealController();
      final historicalTime = DateTime(2026, 7, 18, 8, 30);
      final meal = Meal(
        id: 'historical-meal',
        eatenAt: historicalTime,
        label: 'Yesterday breakfast',
        items: [
          MealItem(food: bread, grams: 50, mealItemId: 'meal-item-first-bread'),
          MealItem(
            food: bread,
            grams: 25,
            mealItemId: 'meal-item-second-bread',
          ),
        ],
      );
      await tester.pumpWidget(
        _dialog(foods: [bread], controller: controller, mealToEdit: meal),
      );

      expect(find.text('Mahlzeit bearbeiten'), findsOneWidget);
      await _openMealDetails(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('meal-label')))
            .controller!
            .text,
        'Yesterday breakfast',
      );
      expect(
        find.byKey(
          const Key('meal-selected-food-existing-meal-item-first-bread'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('meal-selected-food-existing-meal-item-second-bread'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('meal-slot-clear')), findsNothing);

      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pump();

      expect(controller.updatedMealId, 'historical-meal');
      expect(controller.updatedEatenAt, historicalTime);
      expect(controller.updatedLabel, 'Yesterday breakfast');
      expect(controller.updatedSlot, isNull);
      expect(controller.updatedItems, hasLength(2));
      expect(
        controller.updatedItems!.map((item) => item.grams),
        orderedEquals([50, 25]),
      );
      expect(
        controller.updatedItems!.map((item) => item.mealItemId),
        orderedEquals(['meal-item-first-bread', 'meal-item-second-bread']),
      );
    },
  );

  testWidgets('adds a local result with its typed grams in one tap', (
    tester,
  ) async {
    await tester.pumpWidget(_dialog(foods: [bread]));

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '100 g Vollkornbrot',
    );
    await _pumpLocalSearch(tester);

    expect(find.byKey(const Key('meal-parse')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-bread')), findsOneWidget);

    await tester.tap(find.byKey(const Key('meal-food-result-bread')));
    await tester.pump();

    expect(find.byKey(const Key('meal-selected-food-bread')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-item-quantity-bread')))
          .controller!
          .text,
      '100',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-description')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('uses a safe package phrase for local and online results', (
    tester,
  ) async {
    final proteinBar = _food('protein-bar', 'Protein Riegel');
    final localQueries = <String>[];
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) async {
        requestedTerms.add(query);
        return const [];
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        locale: const Locale('en'),
        localFoodSearch: (query) async {
          localQueries.add(query);
          return query == 'Protein Riegel' ? [proteinBar] : const [];
        },
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '1 Riegel Protein Riegel',
    );
    await _pumpAutomaticSearch(tester);

    expect(localQueries, ['1 Riegel Protein Riegel', 'Protein Riegel']);
    expect(
      find.byKey(const Key('meal-food-result-protein-bar')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('meal-selected-food-protein-bar')),
      findsNothing,
    );
    expect(requestedTerms, ['Protein Riegel']);
    expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
    expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
  });

  testWidgets(
    'falls back automatically without online or manual-entry controls',
    (tester) async {
      final requestedTerms = <String>[];
      final controller = _OnlineFoodController(
        onSearch: (query) async {
          requestedTerms.add(query);
          return const [];
        },
      );
      await tester.pumpWidget(
        _dialog(
          foods: [bread],
          controller: controller,
          locale: const Locale('en'),
          localFoodSearch: (_) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '250 g Protein Pudding',
      );
      await _pumpAutomaticSearch(tester);

      expect(find.byKey(const Key('meal-parse')), findsOneWidget);
      expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
      expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
      expect(requestedTerms, ['Protein Pudding']);
    },
  );

  testWidgets('ignores new-entry seeds while editing a saved meal', (
    tester,
  ) async {
    final controller = _RecordingMealController();
    final historicalTime = DateTime(2026, 7, 18, 8, 30);
    await tester.pumpWidget(
      _dialog(
        foods: [apple, bread],
        controller: controller,
        mealToEdit: Meal(
          id: 'historical-meal',
          eatenAt: historicalTime,
          items: [
            MealItem(food: bread, grams: 50, mealItemId: 'meal-item-bread'),
          ],
        ),
        initialFood: apple,
        initialItems: [MealItem(food: apple, grams: 100)],
        initialEatenAt: DateTime(2026, 7, 19, 9),
      ),
    );

    expect(find.byKey(const Key('meal-selected-food-apple')), findsNothing);
    expect(
      find.byKey(const Key('meal-selected-food-existing-meal-item-bread')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('meal-save')));
    await tester.pump();

    expect(controller.updatedEatenAt, historicalTime);
    expect(controller.updatedItems, hasLength(1));
    expect(controller.updatedItems!.single.food.id, 'bread');
    expect(controller.updatedItems!.single.mealItemId, 'meal-item-bread');
  });

  testWidgets('blank recognition keeps selected foods and skips lookup', (
    tester,
  ) async {
    var localLookups = 0;
    await tester.pumpWidget(
      _dialog(
        foods: [bread],
        initialFood: bread,
        localFoodSearch: (_) async {
          localLookups++;
          return const [];
        },
      ),
    );

    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();

    expect(find.byKey(const Key('meal-selected-food-bread')), findsOneWidget);
    expect(localLookups, 0);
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
      await _openMealDetails(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('meal-label')))
            .controller!
            .text,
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
    'prefills an editable package serving for an amount-free parsed food',
    (tester) async {
      final controller = _RecordingMealController();
      await tester.pumpWidget(
        _dialog(
          foods: [bread],
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        'Vollkornbrot',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      final candidate = find.byKey(const Key('meal-parsed-candidate-bread'));
      expect(candidate, findsOneWidget);
      expect(tester.widget<CheckboxListTile>(candidate).value, isFalse);
      expect(
        find.text(
          'Package serving prefilled: 1 Scheibe (50 g). Change it if you ate '
          'a different amount.',
        ),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNull);
      expect(controller.addedItems, isNull);

      await tester.tap(candidate);
      await tester.pump();

      final quantity = find.byKey(const Key('meal-item-quantity-bread'));
      expect(tester.widget<TextField>(quantity).controller!.text, '50');
      await tester.enterText(quantity, '65');
      await tester.pump();

      expect(tester.widget<TextField>(quantity).controller!.text, '65');
      expect(controller.addedItems, isNull);
    },
  );

  testWidgets('binds grams independently for explicit food-list segments', (
    tester,
  ) async {
    final oats = _food('oats', 'Oats');
    final banana = _food('banana', 'Banana');
    await tester.pumpWidget(
      _dialog(foods: [oats, banana], locale: const Locale('en')),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '100 g oats, 200 g banana',
    );
    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();

    final oatsCandidate = find.byKey(const Key('meal-parsed-candidate-oats'));
    final bananaCandidate = find.byKey(
      const Key('meal-parsed-candidate-banana'),
    );
    expect(oatsCandidate, findsOneWidget);
    expect(bananaCandidate, findsOneWidget);

    await _tapVisible(tester, oatsCandidate);
    await tester.pump();
    await _tapVisible(tester, bananaCandidate);
    await tester.pump();

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-item-quantity-oats')))
          .controller!
          .text,
      '100',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-item-quantity-banana')))
          .controller!
          .text,
      '200',
    );
  });

  testWidgets('parses newline-separated foods from the multiline description', (
    tester,
  ) async {
    final oats = _food('oats', 'Oats');
    final banana = _food('banana', 'Banana');
    await tester.pumpWidget(
      _dialog(foods: [oats, banana], locale: const Locale('en')),
    );

    final description = find.byKey(const Key('meal-description'));
    final field = tester.widget<TextField>(description);
    expect(field.minLines, 1);
    expect(field.maxLines, 3);
    expect(field.textInputAction, TextInputAction.newline);
    expect(field.onSubmitted, isNull);

    await tester.enterText(description, '100 g oats\n200 g banana');
    expect(find.byKey(const Key('meal-parsed-candidate-oats')), findsNothing);
    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();

    expect(find.byKey(const Key('meal-parsed-candidate-oats')), findsOneWidget);
    expect(
      find.byKey(const Key('meal-parsed-candidate-banana')),
      findsOneWidget,
    );
  });

  testWidgets('rejects non-newline controls in a multiline meal description', (
    tester,
  ) async {
    final oats = _food('oats', 'Oats');
    final banana = _food('banana', 'Banana');
    await tester.pumpWidget(
      _dialog(foods: [oats, banana], locale: const Locale('en')),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '100 g oats\t200 g banana',
    );
    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();

    expect(
      find.text(
        'The text contains invisible control characters. Please describe '
        'the meal again.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('meal-parsed-candidate-oats')), findsNothing);
    expect(find.byKey(const Key('meal-parsed-candidate-banana')), findsNothing);
  });

  testWidgets(
    'clears stale parsed candidates for a programmatic dictated description',
    (tester) async {
      final oats = _food('oats', 'Oats');
      final banana = _food('banana', 'Banana');
      await tester.pumpWidget(
        _dialog(foods: [oats, banana], locale: const Locale('en')),
      );

      final description = find.byKey(const Key('meal-description'));
      await tester.enterText(description, '100 g oats');
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      expect(
        find.byKey(const Key('meal-parsed-candidate-oats')),
        findsOneWidget,
      );

      final controller = tester.widget<TextField>(description).controller!;
      controller.value = const TextEditingValue(
        text: '200 g banana',
        selection: TextSelection.collapsed(offset: 12),
      );
      await tester.pump();

      expect(find.byKey(const Key('meal-parsed-candidate-oats')), findsNothing);
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      expect(
        find.byKey(const Key('meal-parsed-candidate-banana')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'keeps repeated parsed foods editable and saves their explicit total once',
    (tester) async {
      final oats = _food('oats', 'Oats');
      final controller = _RecordingMealController();
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '100 g oats, 50 g oats',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      final firstCandidate = find.byKey(
        const Key('meal-parsed-candidate-parsed-0-oats'),
      );
      final secondCandidate = find.byKey(
        const Key('meal-parsed-candidate-parsed-1-oats'),
      );
      expect(firstCandidate, findsOneWidget);
      expect(secondCandidate, findsOneWidget);

      await _tapVisible(tester, firstCandidate);
      await tester.pump();
      await _tapVisible(tester, secondCandidate);
      await tester.pump();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-parsed-0-oats')),
            )
            .controller!
            .text,
        '100',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-parsed-1-oats')),
            )
            .controller!
            .text,
        '50',
      );

      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pump();

      final saved = controller.addedItems;
      final reviewed = controller.reviewedItems;
      expect(saved, hasLength(1));
      expect(saved!.single.food.id, 'oats');
      expect(saved.single.grams, 150);
      expect(reviewed, hasLength(1));
      expect(reviewed!.single.food.id, 'oats');
      expect(reviewed.single.grams, 150);
    },
  );

  testWidgets('adds a parsed amount beside an already selected matching food', (
    tester,
  ) async {
    final oats = _food('oats', 'Oats');
    final controller = _RecordingMealController();
    await tester.pumpWidget(
      _dialog(
        foods: [oats],
        initialFood: oats,
        controller: controller,
        locale: const Locale('en'),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '50 g oats',
    );
    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();

    final candidate = find.byKey(const Key('meal-parsed-candidate-oats'));
    expect(tester.widget<CheckboxListTile>(candidate).value, isFalse);

    await tester.tap(candidate);
    await tester.pump();

    expect(find.byKey(const Key('meal-selected-food-oats')), findsOneWidget);
    expect(_parsedSelectedMealItem('oats'), findsOneWidget);

    await tester.tap(find.byKey(const Key('meal-save')));
    await tester.pump();

    expect(controller.reviewedItems, hasLength(1));
    expect(controller.reviewedItems!.single.food.id, 'oats');
    expect(controller.reviewedItems!.single.grams, 150);
    expect(controller.addedItems, hasLength(1));
    expect(controller.addedItems!.single.grams, 150);
  });

  testWidgets(
    'reparse replaces a selected parsed amount for the same food segment',
    (tester) async {
      final oats = _food('oats', 'Oats');
      final controller = _RecordingMealController();
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      final description = find.byKey(const Key('meal-description'));
      await tester.enterText(description, '100 g oats');
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-parsed-candidate-oats')));
      await tester.pump();

      await tester.enterText(description, '50 g oats');
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      final reparsedCandidate = find.byKey(
        const Key('meal-parsed-candidate-oats'),
      );
      expect(tester.widget<CheckboxListTile>(reparsedCandidate).value, isFalse);

      await tester.tap(reparsedCandidate);
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pump();

      expect(controller.reviewedItems, hasLength(1));
      expect(controller.reviewedItems!.single.food.id, 'oats');
      expect(controller.reviewedItems!.single.grams, 50);
      expect(controller.addedItems, hasLength(1));
      expect(controller.addedItems!.single.grams, 50);
    },
  );

  testWidgets(
    'does not retain parsed selections when duplicate segments are added or removed',
    (tester) async {
      final oats = _food('oats', 'Oats');
      final controller = _RecordingMealController();
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      final description = find.byKey(const Key('meal-description'));
      await tester.enterText(description, '100 g oats');
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-parsed-candidate-oats')));
      await tester.pump();

      await tester.enterText(description, '100 g oats, 50 g oats');
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      final firstDuplicate = find.byKey(
        const Key('meal-parsed-candidate-parsed-0-oats'),
      );
      final secondDuplicate = find.byKey(
        const Key('meal-parsed-candidate-parsed-1-oats'),
      );
      expect(tester.widget<CheckboxListTile>(firstDuplicate).value, isFalse);
      expect(tester.widget<CheckboxListTile>(secondDuplicate).value, isFalse);

      await _tapVisible(tester, firstDuplicate);
      await tester.pump();
      await _tapVisible(tester, secondDuplicate);
      await tester.pump();

      await tester.enterText(description, '75 g oats');
      await _tapVisible(tester, find.byKey(const Key('meal-parse')));
      await tester.pump();

      final singleCandidate = find.byKey(
        const Key('meal-parsed-candidate-oats'),
      );
      expect(tester.widget<CheckboxListTile>(singleCandidate).value, isFalse);

      await _tapVisible(tester, singleCandidate);
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pump();

      expect(controller.reviewedItems, hasLength(1));
      expect(controller.reviewedItems!.single.food.id, 'oats');
      expect(controller.reviewedItems!.single.grams, 75);
      expect(controller.addedItems, hasLength(1));
      expect(controller.addedItems!.single.grams, 75);
    },
  );

  testWidgets(
    'rejects a food list above the quick-resolver limit before parsing',
    (tester) async {
      await tester.pumpWidget(
        _dialog(foods: [apple], locale: const Locale('en')),
      );
      final entry = List.filled(
        FoodTextSegmenter.maximumSegments + 1,
        'oats',
      ).join(', ');

      await tester.enterText(find.byKey(const Key('meal-description')), entry);
      await tester.tap(find.byKey(const Key('meal-parse')));
      await tester.pump();

      expect(
        find.textContaining('You can resolve up to 12 foods at once'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
    },
  );

  testWidgets(
    'requires a manual gram amount for ambiguous or millilitre free-text matches',
    (tester) async {
      final milk = _food('milk', 'Milch');
      final controller = _RecordingMealController();
      await tester.pumpWidget(
        _dialog(foods: [bread, banana, milk], controller: controller),
      );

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
      await _tapVisible(tester, breadCandidate);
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

      await _chooseMealItemAction(tester, 'bread', 'remove');

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '250 ml Milch',
      );
      final search = find.byKey(const Key('meal-parse'));
      await tester.ensureVisible(search);
      await tester.tap(search);
      await tester.pump();

      final milkCandidate = find.byKey(const Key('meal-parsed-candidate-milk'));
      expect(milkCandidate, findsOneWidget);
      tester.widget<CheckboxListTile>(milkCandidate).onChanged!(true);
      await tester.pump();
      final milkAmount = tester.widget<TextField>(
        find.byKey(const Key('meal-item-quantity-milk')),
      );
      expect(milkAmount.controller!.text, isEmpty);
      expect(milkAmount.decoration!.labelText, 'Menge (g)');
      expect(milkAmount.decoration!.suffixText, 'g');
      expect(milkAmount.decoration!.helperText, contains('ml'));
      expect(_saveButton(tester).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('meal-item-quantity-milk')),
        '250',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pump();

      expect(controller.addedItems, hasLength(1));
      expect(controller.addedItems!.single.grams, 250);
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
      await tester.pump();

      final candidate = find.byKey(const Key('meal-parsed-candidate-oats'));
      expect(queries, ['haferflocken']);
      expect(candidate, findsOneWidget);
      expect(tester.widget<CheckboxListTile>(candidate).value, isFalse);
      expect(find.byKey(const Key('meal-selected-food-oats')), findsNothing);
    },
  );

  testWidgets('uses an exact local catalog alias when parsing free text', (
    tester,
  ) async {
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
    final candidate = find.byKey(const Key('meal-parsed-candidate-bread-roll'));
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
  });

  testWidgets('prefers a normalized exact phrase over token fallback noise', (
    tester,
  ) async {
    final proteinPudding = _food('protein-pudding', 'Protein Pudding');
    final proteinDrink = _food('protein-drink', 'Protein Drink');
    final vanillaPudding = _food('vanilla-pudding', 'Pudding Vanille');
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        localFoodSearchResults: (query) async {
          queries.add(query);
          return switch (query) {
            'protein pudding' => [
              FoodSearchResult(
                food: proteinPudding,
                match: FoodSearchMatch.exact,
                isFavorite: false,
                useCount: 0,
              ),
            ],
            'protein' => [
              FoodSearchResult(
                food: proteinDrink,
                match: FoodSearchMatch.token,
                isFavorite: false,
                useCount: 0,
              ),
            ],
            'pudding' => [
              FoodSearchResult(
                food: vanillaPudding,
                match: FoodSearchMatch.token,
                isFavorite: false,
                useCount: 0,
              ),
            ],
            _ => const [],
          };
        },
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '150 g Protein Pudding und',
    );
    await tester.tap(find.byKey(const Key('meal-parse')));
    await tester.pump();
    await tester.pump();

    expect(queries, ['protein pudding', 'protein', 'pudding']);
    final phraseCandidate = find.byKey(
      const Key('meal-parsed-candidate-protein-pudding'),
    );
    final proteinNoise = find.byKey(
      const Key('meal-parsed-candidate-protein-drink'),
    );
    final puddingNoise = find.byKey(
      const Key('meal-parsed-candidate-vanilla-pudding'),
    );
    expect(phraseCandidate, findsOneWidget);
    expect(proteinNoise, findsNothing);
    expect(puddingNoise, findsNothing);
  });

  testWidgets(
    'automatically corrects the known product spelling for the catalog lookup',
    (tester) async {
      final requestedTerms = <String>[];
      final controller = _OnlineFoodController(
        onSearch: (query) async {
          requestedTerms.add(query);
          return const [];
        },
      );
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          controller: controller,
          locale: const Locale('en'),
          localFoodSearch: (_) async => const [],
        ),
      );

      const description = 'Dr Scheer Kaisersemmeln';
      await tester.enterText(
        find.byKey(const Key('meal-description')),
        description,
      );
      await _pumpAutomaticSearch(tester);

      expect(find.byKey(const Key('meal-online-product-query')), findsNothing);
      expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
      expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('meal-description')))
            .controller!
            .text,
        description,
      );
      expect(tester.takeException(), isNull);
      expect(requestedTerms, ['Dr Schaer Kaiser Semmeln']);
    },
  );

  testWidgets(
    'does not send one segment from a multi-food description online',
    (tester) async {
      final oats = _food('oats', 'Oats');
      final requestedTerms = <String>[];
      final controller = _OnlineFoodController(
        onSearch: (query) async {
          requestedTerms.add(query);
          return const [];
        },
      );
      await tester.pumpWidget(
        _dialog(
          foods: [oats],
          controller: controller,
          locale: const Locale('en'),
          localFoodSearch: (query) async => query == 'oats' ? [oats] : const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        '100 g Oats, Mystery Bar',
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await _pumpDialog(tester);

      expect(
        find.byKey(const Key('meal-parsed-candidate-oats')),
        findsOneWidget,
      );
      final onlineFallback = find.byKey(const Key('meal-online-food-search'));
      expect(onlineFallback, findsNothing);
      expect(requestedTerms, isEmpty);
    },
  );

  testWidgets('does not offer online search for a multi-item description', (
    tester,
  ) async {
    final oats = _food('oats', 'Oats');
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
        foods: [apple, oats],
        controller: controller,
        locale: const Locale('en'),
        localFoodSearch: (query) async => query == 'oats' ? [oats] : const [],
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '100 g Oats, 150 g Protein Pudding',
    );
    await tester.tap(find.byKey(const Key('meal-parse')));
    await _pumpDialog(tester);

    final onlineFallback = find.byKey(const Key('meal-online-food-search'));
    expect(onlineFallback, findsNothing);
    expect(requestedTerms, isEmpty);
    expect(find.byKey(const Key('meal-parsed-candidate-oats')), findsOneWidget);
    expect(find.byKey(const Key('meal-selected-food-apple')), findsNothing);
    expect(_saveButton(tester).onPressed, isNull);

    expect(consented, isFalse);
    expect(confirmedRemoteSearches, 0);
  });

  testWidgets('keeps written quantities off the online path', (tester) async {
    final oats = _food('oats', 'Oats');
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) async {
        requestedTerms.add(query);
        return const [];
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [oats],
        controller: controller,
        locale: const Locale('en'),
        localFoodSearch: (query) async => query == 'oats' ? [oats] : const [],
      ),
    );

    for (final description in [
      '100 g Oats, three Mystery Bars',
      '100 g Oats, Fünf Mystery Riegel',
      '100 g Oats, six Mystery Bars',
      '100 g Oats, neun Mystery Riegel',
      '100 g Oats, Couple Mystery Bars',
    ]) {
      await tester.enterText(
        find.byKey(const Key('meal-description')),
        description,
      );
      await tester.tap(find.byKey(const Key('meal-parse')));
      await _pumpDialog(tester);

      expect(
        find.byKey(const Key('meal-parsed-candidate-oats')),
        findsOneWidget,
        reason: description,
      );
      expect(
        find.byKey(const Key('meal-online-food-search')),
        findsNothing,
        reason: description,
      );
    }
    expect(requestedTerms, isEmpty);

    expect(requestedTerms, isEmpty);
  });

  testWidgets(
    'keeps ambiguous, narrative, unsafe, and overlong free text off the '
    'online path',
    (tester) async {
      final requestedTerms = <String>[];
      final controller = _OnlineFoodController(
        onSearch: (query) async {
          requestedTerms.add(query);
          return const [];
        },
      );
      final overlongWord = List.filled(80, 'x').join();
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          controller: controller,
          localFoodSearch: (_) async => const [],
        ),
      );

      for (final description in [
        '75 g Semmel und Croissant',
        'Protein Pudding or Haferdrink',
        'Protein Pudding, Haferdrink',
        'oats yoghurt berries',
        'oats-yoghurt-banana',
        'Habe Protein Pudding',
        'Protein\u202e Pudding',
        'Ultra Protein Pudding Vanilla Chocolate',
        '$overlongWord Pudding',
      ]) {
        await tester.enterText(
          find.byKey(const Key('meal-description')),
          description,
        );
        await tester.tap(find.byKey(const Key('meal-parse')));
        await _pumpDialog(tester);

        expect(
          find.byKey(const Key('meal-online-food-search')),
          findsNothing,
          reason: description,
        );
      }
      expect(requestedTerms, isEmpty);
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
    'falls back to interleaved local token groups after a phrase miss',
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

      expect(queries, [
        'haferflocken banane joghurt brot',
        'haferflocken',
        'banane',
        'joghurt',
        'brot',
      ]);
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

    await tester.enterText(find.byKey(const Key('meal-description')), 'brot');
    await _pumpLocalSearch(tester);

    expect(find.byKey(const Key('meal-food-result-bread')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);
    expect(find.textContaining('Mehrere Lebensmittel mit Komma'), findsNothing);
  });

  testWidgets('shows local and online results together', (tester) async {
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) async {
        requestedTerms.add(query);
        return [_onlineCandidate(name: 'Protein Pudding')];
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [bread],
        controller: controller,
        localFoodSearch: (_) async => [bread],
      ),
    );

    expect(find.byKey(const Key('meal-description')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-search')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      '250 g Protein Pudding',
    );
    await _pumpAutomaticSearch(tester);

    expect(find.byKey(const Key('meal-food-result-bread')), findsOneWidget);
    expect(
      find.byKey(const Key('meal-online-food-result-4001234567891')),
      findsOneWidget,
    );
    final results = find.byKey(const Key('meal-search-results'));
    expect(results, findsOneWidget);
    expect(
      find.descendant(
        of: results,
        matching: find.byKey(const Key('meal-food-result-bread')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: results,
        matching: find.byKey(
          const Key('meal-online-food-result-4001234567891'),
        ),
      ),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(results).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('meal-scan-barcode'))).dy,
      ),
    );
    expect(
      tester.getTopLeft(results).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('meal-parse'))).dy),
    );
    expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
    expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
    expect(requestedTerms, ['Protein Pudding']);
  });

  testWidgets('keeps the result picker compact on a phone-width screen', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    final foods = List.generate(
      8,
      (index) => _food('compact-$index', 'Compact result $index'),
    );
    await tester.pumpWidget(
      _dialog(foods: foods, localFoodSearch: (_) async => foods),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      'compact',
    );
    await _pumpLocalSearch(tester);

    final results = find.byKey(const Key('meal-search-results'));
    expect(
      find.descendant(of: results, matching: find.byType(ListTile)),
      findsNWidgets(3),
    );
    expect(find.byKey(const Key('meal-food-result-compact-2')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-compact-3')), findsNothing);
    expect(
      tester.getBottomLeft(results).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('meal-scan-barcode'))).dy,
      ),
    );
    expect(find.byKey(const Key('meal-parse')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stops a pending online refresh after a local selection', (
    tester,
  ) async {
    var onlineCalls = 0;
    final controller = _OnlineFoodController(
      onSearch: (_) async {
        onlineCalls++;
        return const [];
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        localFoodSearch: (_) async => [apple],
      ),
    );

    await tester.enterText(find.byKey(const Key('meal-description')), 'app');
    await _pumpLocalSearch(tester);
    await tester.tap(find.byKey(const Key('meal-food-result-apple')));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byKey(const Key('meal-selected-food-apple')), findsOneWidget);
    expect(find.byKey(const Key('meal-search-results')), findsNothing);
    expect(onlineCalls, 0);
  });

  testWidgets(
    'does not reveal a manual nutrition form when automatic search misses',
    (tester) async {
      var savedFoods = 0;
      final requestedTerms = <String>[];
      final controller = _OnlineFoodController(
        onSearch: (query) async {
          requestedTerms.add(query);
          return const [];
        },
        onSave: (_) async => savedFoods++,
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
        'MysteryBar',
      );
      await _pumpAutomaticSearch(tester);

      expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
      expect(find.byKey(const Key('manual-food-review')), findsNothing);
      expect(find.byKey(const Key('meal-capture-photo')), findsOneWidget);
      expect(find.byKey(const Key('meal-scan-barcode')), findsOneWidget);
      expect(requestedTerms, ['MysteryBar']);
      expect(savedFoods, 0);
      expect(find.byKey(const Key('meal-selected-food-apple')), findsNothing);
    },
  );

  testWidgets('keeps capture actions available when local search fails', (
    tester,
  ) async {
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) async {
        requestedTerms.add(query);
        return const [];
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        locale: const Locale('en'),
        localFoodSearch: (_) async => throw StateError('unavailable'),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      'Protein Pudding',
    );
    await _pumpAutomaticSearch(tester);

    expect(
      find.byKey(const Key('meal-offline-search-unavailable')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
    expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
    expect(find.byKey(const Key('meal-capture-photo')), findsOneWidget);
    expect(find.byKey(const Key('meal-scan-barcode')), findsOneWidget);
    expect(requestedTerms, ['Protein Pudding']);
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

      await tester.enterText(find.byKey(const Key('meal-description')), 'oat');
      await _pumpLocalSearch(tester);

      expect(find.byKey(const Key('meal-selected-food-oats')), findsNothing);
      await tester.tap(find.byKey(const Key('meal-food-result-oats')));
      await tester.pump();

      final quantity = find.byKey(const Key('meal-item-quantity-oats'));
      expect(tester.widget<TextField>(quantity).controller!.text, '175');
      expect(
        find.textContaining('Last used: 175 g. You can change it.'),
        findsOneWidget,
      );

      await tester.enterText(quantity, '120');
      await tester.pump();
      expect(tester.widget<TextField>(quantity).controller!.text, '120');
    },
  );

  testWidgets(
    'manages personal names for the selected food without changing its meal draft',
    (tester) async {
      final controller = _AliasMealController(
        aliasesByFoodId: {
          apple.id: ['Breakfast fruit'],
        },
      );
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          initialFood: apple,
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      await _chooseMealItemAction(tester, 'apple', 'names');

      expect(find.text('Personal names for Apfel'), findsOneWidget);
      expect(find.text('Food: Apfel'), findsOneWidget);
      expect(find.text('Source: Test data'), findsOneWidget);
      expect(
        find.textContaining('do not change its product name, nutrition'),
        findsOneWidget,
      );
      expect(find.text('Breakfast fruit'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('meal-personal-name-input')),
        'Morning apple',
      );
      await tester.tap(find.byKey(const Key('meal-personal-name-add')));
      await tester.pump();
      await tester.pump();

      expect(controller.added, [(foodId: apple.id, alias: 'Morning apple')]);
      expect(find.text('Morning apple'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-apple')),
            )
            .controller!
            .text,
        '100',
      );
      expect(controller.mealSaveCalls, 0);

      final removeInitialName = find.byKey(
        const Key('meal-personal-name-delete-0'),
      );
      await tester.ensureVisible(removeInitialName);
      await tester.tap(removeInitialName);
      await tester.pump();
      await tester.pump();

      expect(controller.deleted, [
        (foodId: apple.id, alias: 'Breakfast fruit'),
      ]);
      expect(find.text('Breakfast fruit'), findsNothing);
      expect(find.byKey(const Key('meal-save')), findsOneWidget);
      expect(controller.mealSaveCalls, 0);
    },
  );

  testWidgets(
    'refreshes the visible local search after a personal name is removed',
    (tester) async {
      final controller = _AliasMealController(
        aliasesByFoodId: {
          apple.id: ['Breakfast fruit'],
        },
      );
      var searchCalls = 0;
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          initialFood: apple,
          controller: controller,
          locale: const Locale('en'),
          localFoodSearchResults: (query) async {
            searchCalls++;
            return query == 'breakfast fruit' &&
                    (await controller.listFoodUserAliases(apple.id)).isNotEmpty
                ? [
                    FoodSearchResult(
                      food: apple,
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
        'breakfast fruit',
      );
      await _pumpLocalSearch(tester);
      expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);

      await _chooseMealItemAction(tester, 'apple', 'names');
      final removeAlias = find.byKey(const Key('meal-personal-name-delete-0'));
      await tester.ensureVisible(removeAlias);
      await tester.tap(removeAlias);
      await tester.pump();
      await _pumpLocalSearch(tester);

      expect(searchCalls, greaterThanOrEqualTo(2));
      await tester.tap(find.byKey(const Key('meal-personal-names-close')));
      await tester.pump();
      expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);
    },
  );

  testWidgets('cannot dismiss personal names while a write is pending', (
    tester,
  ) async {
    final pendingAdd = Completer<void>();
    final controller = _AliasMealController(pendingAdd: pendingAdd);
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        initialFood: apple,
        controller: controller,
        locale: const Locale('en'),
      ),
    );

    await _chooseMealItemAction(tester, 'apple', 'names');
    await tester.enterText(
      find.byKey(const Key('meal-personal-name-input')),
      'Morning apple',
    );
    await tester.tap(find.byKey(const Key('meal-personal-name-add')));
    await tester.pump();

    final popScope =
        tester.widget(find.byKey(const Key('meal-personal-names-pop-scope')))
            as PopScope<dynamic>;
    expect(popScope.canPop, isFalse);
    expect(controller.added, hasLength(1));

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const Key('meal-personal-name-input')), findsOneWidget);

    await tester.tapAt(const Offset(1, 1));
    await tester.pump();
    expect(find.byKey(const Key('meal-personal-name-input')), findsOneWidget);

    pendingAdd.complete();
    await tester.pump();
    await tester.pump();
    expect(
      (tester.widget(find.byKey(const Key('meal-personal-names-pop-scope')))
              as PopScope<dynamic>)
          .canPop,
      isTrue,
    );
  });

  testWidgets(
    'rejects unsafe or too-short personal names before they reach storage',
    (tester) async {
      final controller = _AliasMealController();
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          initialFood: apple,
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      await _chooseMealItemAction(tester, 'apple', 'names');
      await tester.enterText(
        find.byKey(const Key('meal-personal-name-input')),
        'Morning${String.fromCharCode(0x200b)} apple',
      );
      await tester.tap(find.byKey(const Key('meal-personal-name-add')));
      await tester.pump();

      expect(controller.added, isEmpty);
      expect(
        find.text(
          'Enter a safe personal name with at least 2 searchable characters, up to 120 characters, and 12 words.',
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('meal-personal-name-input')),
        'x',
      );
      await tester.tap(find.byKey(const Key('meal-personal-name-add')));
      await tester.pump();

      expect(controller.added, isEmpty);
      expect(
        find.text(
          'Enter a safe personal name with at least 2 searchable characters, up to 120 characters, and 12 words.',
        ),
        findsOneWidget,
      );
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
        find.textContaining('Last used: 160 g. You can change it.'),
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
    await tester.enterText(find.byKey(const Key('meal-description')), 'ser');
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
    await tester.enterText(find.byKey(const Key('meal-description')), 'pla');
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

      expect(find.text('Quick add'), findsOneWidget);
      expect(find.text('Favorites'), findsNothing);
      expect(find.text('Recently used'), findsNothing);
      expect(find.text('Frequently used'), findsNothing);
      expect(find.text('Invalid frequent'), findsNothing);
      expect(find.text('Undated frequent'), findsNothing);
      expect(find.text('Favorite food · last: 80 g'), findsOneWidget);
      expect(find.text('Recent food · last: 140 g'), findsOneWidget);
      expect(find.text('Frequent food · last: 90 g'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('meal-food-quick-choice-favorite')),
      );
      await tester.pump();
      final recentChoice = find.byKey(
        const Key('meal-food-quick-choice-recent'),
      );
      await tester.ensureVisible(recentChoice);
      await tester.tap(recentChoice);
      await tester.pump();
      final frequentChoice = find.byKey(
        const Key('meal-food-quick-choice-frequent'),
      );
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
      find.byKey(const Key('meal-description')),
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

      await tester.enterText(find.byKey(const Key('meal-description')), 'oat');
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

  testWidgets('debounces the local callback after three characters', (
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

    final search = find.byKey(const Key('meal-description'));
    await tester.enterText(search, 'a');
    await tester.pump();
    expect(queries, isEmpty);

    await tester.enterText(search, 'app');
    await tester.pump();

    expect(queries, isEmpty);
    await _pumpLocalSearch(tester);
    expect(queries, ['app']);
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

    final search = find.byKey(const Key('meal-description'));
    await tester.enterText(search, 'app');
    await tester.pump(const Duration(milliseconds: 60));
    await tester.enterText(search, 'appl');
    await tester.pump(const Duration(milliseconds: 60));

    expect(queries, isEmpty);
    await _pumpLocalSearch(tester, remaining: const Duration(milliseconds: 60));

    expect(queries, ['appl']);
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

    final search = find.byKey(const Key('meal-description'));
    await tester.enterText(search, 'app');
    await _pumpLocalSearch(tester);
    expect(find.byKey(const Key('meal-food-result-apple')), findsOneWidget);

    await tester.enterText(search, 'ap');
    await tester.pump();

    expect(queries, ['app']);
    expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);
    expect(find.byKey(const Key('meal-search-minimum')), findsNothing);
  });

  testWidgets('ignores stale local results and shows six relevant choices', (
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

    final search = find.byKey(const Key('meal-description'));
    await tester.enterText(search, 'app');
    await _pumpLocalSearch(tester);
    await tester.enterText(search, 'ban');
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
    expect(find.byKey(const Key('meal-food-result-extra-4')), findsOneWidget);
    expect(find.byKey(const Key('meal-food-result-extra-5')), findsNothing);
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

  testWidgets('requires a manual gram amount for a millilitre source serving', (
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

    await tester.enterText(find.byKey(const Key('meal-description')), 'dri');
    await _pumpLocalSearch(tester);
    await tester.tap(find.byKey(const Key('meal-food-result-drink')));
    await tester.pump();

    final amount = tester.widget<TextField>(
      find.byKey(const Key('meal-item-quantity-drink')),
    );
    expect(amount.controller!.text, isEmpty);
    expect(
      amount.decoration!.helperText,
      contains('not converted automatically'),
    );
    expect(
      find.byKey(const Key('meal-source-serving-reference-drink')),
      findsOneWidget,
    );
    expect(find.text('Serving: 250 ml'), findsOneWidget);
    expect(find.byKey(const Key('meal-serving-preset-drink')), findsNothing);
    expect(_saveButton(tester).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('meal-item-quantity-drink')),
      '250',
    );
    await tester.pump();

    expect(_saveButton(tester).onPressed, isNotNull);
  });

  testWidgets(
    'requires a manual gram amount for an initial millilitre serving',
    (tester) async {
      final drink = _food(
        'initial-drink',
        'Initial oat drink',
        servingSize: '250 ml',
        servingQuantity: 250,
      );
      await tester.pumpWidget(
        _dialog(foods: [drink], initialFood: drink, locale: const Locale('en')),
      );

      final amount = tester.widget<TextField>(
        find.byKey(const Key('meal-item-quantity-initial-drink')),
      );
      expect(amount.controller!.text, isEmpty);
      expect(
        find.byKey(const Key('meal-source-serving-reference-initial-drink')),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets(
    'requires explicit reuse of a legacy prior gram amount for a millilitre serving',
    (tester) async {
      final drink = _food(
        'repeat-drink',
        'Repeat oat drink',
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
              useCount: 2,
              lastUsedAt: DateTime.utc(2026, 7, 19),
              lastAmount: 100,
            ),
          ],
        ),
      );

      await tester.enterText(find.byKey(const Key('meal-description')), 'rep');
      await _pumpLocalSearch(tester);
      await tester.tap(find.byKey(const Key('meal-food-result-repeat-drink')));
      await tester.pump();

      final amount = tester.widget<TextField>(
        find.byKey(const Key('meal-item-quantity-repeat-drink')),
      );
      expect(amount.controller!.text, isEmpty);
      expect(
        amount.decoration!.helperText,
        contains('not converted automatically'),
      );
      expect(
        find.byKey(const Key('meal-source-serving-reference-repeat-drink')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('meal-reuse-last-grams-repeat-drink')),
        findsOneWidget,
      );
      expect(find.textContaining('Last used: 100 g'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);

      await _tapVisible(
        tester,
        find.byKey(const Key('meal-reuse-last-grams-repeat-drink')),
      );
      await tester.pump();

      expect(amount.controller!.text, '100');
      expect(_saveButton(tester).onPressed, isNotNull);
    },
  );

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

    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('meal-item-quantity-sliced-bread')),
          )
          .controller!
          .text,
      '30',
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

  testWidgets('requires manual grams for a numeric-only source serving', (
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
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('meal-item-quantity-incomplete-serving')),
          )
          .controller!
          .text,
      isEmpty,
    );
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets('requires manual grams for a label-only source serving', (
    tester,
  ) async {
    final incomplete = _food(
      'label-only-serving',
      'Label-only serving',
      servingSize: '1 cup',
    );
    await tester.pumpWidget(
      _dialog(
        foods: [incomplete],
        initialFood: incomplete,
        locale: const Locale('en'),
      ),
    );

    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('meal-item-quantity-label-only-serving')),
          )
          .controller!
          .text,
      isEmpty,
    );
    expect(
      find.byKey(const Key('meal-source-serving-reference-label-only-serving')),
      findsOneWidget,
    );
    expect(find.text('Serving: 1 cup'), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNull);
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
    'routes an unconfirmed photo handoff through the serving safeguard',
    (tester) async {
      final drink = _food(
        'photo-drink',
        'Photo oat drink',
        servingSize: '250 ml',
        servingQuantity: 250,
      );
      await tester.pumpWidget(
        _dialog(
          foods: [drink],
          initialItems: [
            MealItem(food: drink, grams: 100, hasUnconfirmedPhotoAmount: true),
          ],
          locale: const Locale('en'),
        ),
      );

      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('meal-item-quantity-photo-drink')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        find.byKey(const Key('meal-source-serving-reference-photo-drink')),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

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

  testWidgets('waits for a typing pause before refreshing online results', (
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

    await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
    await _pumpLocalSearch(tester);

    expect(requestedTerms, isEmpty);
    expect(find.byKey(const Key('meal-online-food-search')), findsNothing);

    await tester.pump(const Duration(milliseconds: 279));
    expect(requestedTerms, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(requestedTerms, ['hafer']);
  });

  testWidgets(
    'blocks short and unsafe description text before consent or network',
    (tester) async {
      var onlineCalls = 0;
      final controller = _OnlineFoodController(
        onSearch: (_) async {
          onlineCalls++;
          return const [];
        },
      );
      await tester.pumpWidget(
        _dialog(
          foods: [apple],
          controller: controller,
          locale: const Locale('en'),
        ),
      );

      for (final query in ['x', 'xx', 'hafer\u202e']) {
        await tester.enterText(
          find.byKey(const Key('meal-description')),
          query,
        );
        await _pumpAutomaticSearch(tester);
        expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
      }
      expect(onlineCalls, 0);
    },
  );

  testWidgets(
    'queues the newest automatic lookup without overlapping requests',
    (tester) async {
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

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        'hafer',
      );
      await _pumpAutomaticSearch(tester);
      expect(requestedTerms, ['hafer']);

      await tester.enterText(
        find.byKey(const Key('meal-description')),
        'hafermilch',
      );
      await _pumpAutomaticSearch(tester);
      expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
      expect(requestedTerms, ['hafer']);

      firstLookup.complete(const []);
      await _pumpDialog(tester);
      expect(requestedTerms, ['hafer', 'hafermilch']);
    },
  );

  testWidgets('does not duplicate an automatic lookup while it is running', (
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

    await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
    await _pumpAutomaticSearch(tester);
    await tester.pump(const Duration(milliseconds: 600));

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
        return lookupCalls == 1 ? pendingLookup.future : Future.value(const []);
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        locale: const Locale('en'),
        localFoodSearch: (query) async {
          localQueries.add(query);
          return query == 'app' ? [apple] : const [];
        },
      ),
    );

    await tester.enterText(find.byKey(const Key('meal-description')), 'oats');
    await _pumpAutomaticSearch(tester);
    await tester.enterText(
      find.byKey(const Key('meal-description')),
      'hafermilch',
    );
    pendingLookup.completeError(
      const ExternalCatalogRateLimited(
        ExternalCatalogProvider.openFoodFactsTextSearch,
        retryAfter: Duration(seconds: 6),
      ),
    );
    await _pumpDialog(tester);
    await _pumpAutomaticSearch(tester);

    expect(find.byKey(const Key('meal-online-food-search')), findsNothing);
    expect(
      find.byKey(const Key('meal-online-search-rate-limited')),
      findsNothing,
    );
    expect(localQueries, contains('hafermilch'));
    expect(find.byKey(const Key('meal-food-result-apple')), findsNothing);

    await tester.pump(const Duration(seconds: 6));
    await tester.pump();

    expect(lookupCalls, 2);
  });

  testWidgets('replaces automatic catalog results when the query changes', (
    tester,
  ) async {
    final requestedTerms = <String>[];
    final controller = _OnlineFoodController(
      onSearch: (query) async {
        requestedTerms.add(query);
        return [
          _onlineCandidate(
            productCode: requestedTerms.length == 1
                ? '4001234567891'
                : '4006381333931',
            name: requestedTerms.length == 1 ? 'Protein Pudding' : 'Haferdrink',
          ),
        ];
      },
    );
    await tester.pumpWidget(
      _dialog(
        foods: [apple],
        controller: controller,
        locale: const Locale('en'),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('meal-description')),
      'Protein Pudding',
    );
    await _pumpAutomaticSearch(tester);

    final firstResult = find.byKey(
      const Key('meal-online-food-result-4001234567891'),
    );
    expect(firstResult, findsOneWidget);

    await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
    await tester.pump();
    expect(firstResult, findsNothing);
    await _pumpAutomaticSearch(tester);

    expect(requestedTerms, ['Protein Pudding', 'hafer']);
    expect(
      find.byKey(const Key('meal-online-food-result-4006381333931')),
      findsOneWidget,
    );
  });

  testWidgets('deduplicates online products by normalized brand and name', (
    tester,
  ) async {
    final controller = _OnlineFoodController(
      onSearch: (_) async => [
        _onlineCandidate(name: 'Haferdrink'),
        _onlineCandidate(productCode: '4006381333931', name: 'HAFERDRINK'),
      ],
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
    await _pumpAutomaticSearch(tester);

    expect(
      find.byKey(const Key('meal-online-food-result-4001234567891')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('meal-online-food-result-4006381333931')),
      findsNothing,
    );
  });

  testWidgets('hides an online GTIN already present in local results', (
    tester,
  ) async {
    const savedProduct = Food(
      id: 'saved-haferdrink',
      name: 'Haferdrink',
      barcode: '4001234567891',
      energyKcal: 42,
      proteinG: 1,
      carbsG: 7,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.community,
      source: 'Saved product',
    );
    final controller = _OnlineFoodController(
      onSearch: (_) async => [_onlineCandidate(name: 'Haferdrink')],
    );
    await tester.pumpWidget(
      _dialog(foods: const [savedProduct], controller: controller),
    );

    await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
    await _pumpAutomaticSearch(tester);

    expect(
      find.byKey(const Key('meal-food-result-saved-haferdrink')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('meal-online-food-result-4001234567891')),
      findsNothing,
    );
  });

  testWidgets('filters visible online results immediately while typing', (
    tester,
  ) async {
    final refreshedResults =
        Completer<List<OpenFoodFactsTextSearchCandidate>>();
    var calls = 0;
    final controller = _OnlineFoodController(
      onSearch: (_) {
        calls++;
        if (calls > 1) return refreshedResults.future;
        return Future.value([
          _onlineCandidate(name: 'Haferdrink'),
          _onlineCandidate(
            productCode: '4006381333931',
            name: 'Protein Pudding',
          ),
        ]);
      },
    );
    await tester.pumpWidget(_dialog(foods: [apple], controller: controller));

    final search = find.byKey(const Key('meal-description'));
    await tester.enterText(search, 'hafer');
    await _pumpAutomaticSearch(tester);

    final matching = find.byKey(
      const Key('meal-online-food-result-4001234567891'),
    );
    final unrelated = find.byKey(
      const Key('meal-online-food-result-4006381333931'),
    );
    expect(matching, findsOneWidget);
    expect(unrelated, findsOneWidget);

    await tester.enterText(search, 'haferd');
    await tester.pump();

    expect(matching, findsOneWidget);
    expect(unrelated, findsNothing);

    refreshedResults.complete(const []);
    await _pumpAutomaticSearch(tester);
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

    await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
    await _pumpAutomaticSearch(tester);
    expect(
      find.byKey(const Key('meal-online-consent-dismiss')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('meal-online-consent-dismiss')));
    await _pumpDialog(tester);

    expect(consented, isFalse);
    expect(networkLookups, 0);
    expect(find.byKey(const Key('meal-manual-food-fallback')), findsNothing);
    expect(find.byKey(const Key('meal-capture-photo')), findsOneWidget);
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

    await tester.enterText(find.byKey(const Key('meal-description')), 'oats');
    await _pumpAutomaticSearch(tester);

    expect(find.text('Allow Open Food Facts on this device?'), findsOneWidget);
    expect(find.textContaining('searched for “oats”'), findsOneWidget);
    expect(
      find.text(
        'CarePilot never adds your profile, meals, health records, '
        'medications, or intake plans. Only technical connection metadata is '
        'sent in addition to the product name.',
      ),
      findsOneWidget,
    );
    expect(find.text('Don’t allow'), findsOneWidget);
    expect(find.text('Allow and search'), findsOneWidget);
    expect(find.textContaining('at least 3 characters'), findsOneWidget);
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
    expect(find.text('Add foods from description'), findsOneWidget);
    expect(
      find.text('Separate multiple foods with a comma or new line.'),
      findsNothing,
    );

    await tester.enterText(find.byKey(const Key('meal-description')), 'app');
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
        findsNothing,
      );
      expect(find.textContaining('Untrusted English'), findsNothing);

      await tester.tap(candidate);
      await _pumpDialog(tester);

      expect(
        find.textContaining('weltweite Community-Datenbank'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Fehlende Nährwerte bleiben absichtlich leer.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('localizes reviewed Open Food Facts local search sources', (
    tester,
  ) async {
    final reviewedFood = _food(
      'reviewed-oats',
      'Haferdrink',
      source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
    );
    for (final testCase in [
      (
        locale: const Locale('de'),
        source: 'Open Food Facts (Community-Daten); lokal geprüft',
      ),
      (
        locale: const Locale('en'),
        source: 'Open Food Facts (community-contributed); reviewed locally',
      ),
    ]) {
      await tester.pumpWidget(
        _dialog(foods: [reviewedFood], locale: testCase.locale),
      );
      await tester.enterText(
        find.byKey(const Key('meal-description')),
        'hafer',
      );
      await _pumpLocalSearch(tester);

      expect(find.textContaining(testCase.source), findsOneWidget);
      expect(
        find.text(FoodAllergenMetadata.reviewedOpenFoodFactsSource),
        findsNothing,
      );
    }
  });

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

    expect(find.byKey(const Key('meal-search-empty')), findsOneWidget);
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

    expect(find.byKey(const Key('meal-search-empty')), findsOneWidget);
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

    expect(find.byKey(const Key('meal-search-empty')), findsOneWidget);
    expect(
      find.byKey(const Key('meal-online-food-result-12345678')),
      findsNothing,
    );
    expect(find.byKey(const Key('manual-food-review')), findsNothing);
  });

  testWidgets(
    'saves a fully populated text-search result as an unverified manual entry',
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
        findsNothing,
      );
      expect(
        find.byKey(const Key('manual-food-online-product-metadata')),
        findsNothing,
      );
      await tester.enterText(find.byType(TextFormField).at(2), '43');
      final review = find.byKey(const Key('manual-food-review'));
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await _pumpDialog(tester);

      expect(saved, isNotNull);
      expect(saved!.confidence, DataConfidence.manufacturer);
      _expectClearedOnlineProductDetails(saved!);
      expect(saved!.energyKcal, 43);
      expect(controller.reviewedSaveCalls, 0);
      expect(
        const FoodSafetyScreening().assess(saved!, _glutenProfile).verdict,
        ShoppingVerdict.unclear,
      );
      expect(
        find.byKey(Key('meal-selected-food-${saved!.id}')),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNotNull);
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
  Meal? mealToEdit,
  DateTime? initialEatenAt,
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
        mealToEdit: mealToEdit,
        initialEatenAt: initialEatenAt,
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

Future<void> _openMealDetails(WidgetTester tester) async {
  final details = find.byKey(const Key('meal-details'));
  await tester.ensureVisible(details);
  await tester.tap(details);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(
    tester.element(target),
    alignment: 0.5,
    duration: Duration.zero,
  );
  await tester.pump();
  await tester.tap(target);
}

Future<void> _chooseMealItemAction(
  WidgetTester tester,
  String itemId,
  String action,
) async {
  final actions = find.byKey(Key('meal-item-actions-$itemId'));
  await tester.ensureVisible(actions);
  await tester.tap(actions);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('meal-item-action-$action-$itemId')));
  await tester.pumpAndSettle();
}

Finder _parsedSelectedMealItem(String foodId) => find.byWidgetPredicate(
  (widget) =>
      widget is Card &&
      _hasScopedMealItemKey(
        widget.key,
        prefix: 'meal-selected-food-parsed-',
        foodId: foodId,
      ),
);

bool _hasScopedMealItemKey(
  Key? key, {
  required String prefix,
  required String foodId,
}) {
  if (key is! ValueKey<String>) return false;
  return key.value.startsWith(prefix) && key.value.endsWith('-$foodId');
}

Future<void> _requestAndAllowOnlineSearch(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('meal-description')), 'hafer');
  await _pumpAutomaticSearch(tester);
  await tester.tap(find.byKey(const Key('meal-online-consent-allow')));
  await _pumpDialog(tester);
}

Future<void> _pumpDialog(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _pumpLocalSearch(
  WidgetTester tester, {
  Duration remaining = const Duration(milliseconds: 120),
}) async {
  await tester.pump(remaining);
  await tester.pump();
}

Future<void> _pumpAutomaticSearch(WidgetTester tester) async {
  await _pumpLocalSearch(tester);
  await tester.pump(const Duration(milliseconds: 280));
  await tester.pump();
}

Food _food(
  String id,
  String name, {
  String source = 'Test data',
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
  source: source,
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

void _expectClearedOnlineProductDetails(Food food) {
  expect(food.source, 'Manuell übertragenes Herstelleretikett');
  expect(food.barcode, isNull);
  expect(food.allergenDataAvailable, isFalse);
  expect(food.allergenDataVersion, 0);
  expect(food.allergenDataExplicitlyReviewed, isFalse);
  expect(food.allergenDataSourceArraysComplete, isFalse);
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
  var reviewedSaveCalls = 0;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<List<OpenFoodFactsTextSearchCandidate>> searchOnlineFoods(
    OpenFoodFactsProductQuery query,
  ) => onSearch(query.value);

  @override
  Future<void> setOpenFoodFactsTextSearchEnabled(bool enabled) async {
    await onSetConsent?.call(enabled);
  }

  @override
  Future<void> saveFood(Food food) async {
    await onSave?.call(food);
  }

  @override
  Future<Food> saveReviewedOpenFoodFactsFood(
    Food food,
    OpenFoodFactsReviewReceipt receipt,
  ) async {
    reviewedSaveCalls++;
    await onSave?.call(food);
    return food;
  }
}

class _RecordingMealController extends CarePilotController {
  List<MealItem>? addedItems;
  List<MealItem>? reviewedItems;
  String? updatedMealId;
  List<MealItem>? updatedItems;
  DateTime? updatedEatenAt;
  String? updatedLabel;
  MealSlot? updatedSlot;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<MealEntrySafetyReview> reviewMealEntry(List<MealItem> items) async {
    reviewedItems = List<MealItem>.unmodifiable(items);
    return const MealEntrySafetyReview(
      profileAvailable: true,
      profileFingerprint: 'test-profile',
      foods: [],
    );
  }

  @override
  Future<void> addMeal(
    List<MealItem> items, {
    String? label,
    MealSlot? slot,
    DateTime? eatenAt,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    addedItems = List<MealItem>.unmodifiable(items);
  }

  @override
  Future<void> updateMeal(
    String mealId, {
    required List<MealItem> items,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    updatedMealId = mealId;
    updatedItems = List<MealItem>.unmodifiable(items);
    updatedEatenAt = eatenAt;
    updatedLabel = label;
    updatedSlot = slot;
  }
}

class _AliasMealController extends CarePilotController {
  _AliasMealController({
    Map<String, List<String>> aliasesByFoodId = const {},
    this.pendingAdd,
  }) : _aliasesByFoodId = {
         for (final entry in aliasesByFoodId.entries)
           entry.key: [...entry.value],
       };

  final Map<String, List<String>> _aliasesByFoodId;
  final Completer<void>? pendingAdd;
  final List<({String foodId, String alias})> added = [];
  final List<({String foodId, String alias})> deleted = [];
  var mealSaveCalls = 0;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<List<String>> listFoodUserAliases(String foodId) async =>
      List<String>.unmodifiable(_aliasesByFoodId[foodId] ?? const []);

  @override
  Future<void> addFoodUserAlias(String foodId, String alias) async {
    added.add((foodId: foodId, alias: alias));
    final pending = pendingAdd;
    if (pending != null) await pending.future;
    final aliases = _aliasesByFoodId.putIfAbsent(foodId, () => []);
    if (!aliases.contains(alias)) aliases.add(alias);
  }

  @override
  Future<void> deleteFoodUserAlias(String foodId, String alias) async {
    deleted.add((foodId: foodId, alias: alias));
    _aliasesByFoodId[foodId]?.remove(alias);
  }

  @override
  Future<void> addMeal(
    List<MealItem> items, {
    String? label,
    MealSlot? slot,
    DateTime? eatenAt,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    mealSaveCalls++;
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
    DateTime? eatenAt,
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
