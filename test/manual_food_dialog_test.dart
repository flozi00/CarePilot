import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_product_metadata.dart';
import 'package:carepilot/features/nutrition/domain/nutrition_label_parser.dart';
import 'package:carepilot/features/nutrition/presentation/manual_food_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'requires review of the current local label values before saving',
    (tester) async {
      await _pumpManualFoodDialog(tester);

      expect(find.textContaining('startet keine Online-Suche'), findsOneWidget);
      expect(find.textContaining('separaten Bestätigung'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);

      await _reviewCurrentValues(tester);
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Haferflocken, zart',
      );
      await tester.pump();

      expect(_saveButton(tester).onPressed, isNull);
      expect(
        find.text(
          'Bestätige die Prüfung, um den lokalen Eintrag zu speichern.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('uses English copy for an online food review', (tester) async {
    await _pumpManualFoodDialog(
      tester,
      locale: const Locale('en'),
      draft: const NutritionLabelDraft(
        name: 'Oat drink',
        barcode: '4001234567891',
        energyKcal: 42,
        proteinG: 1,
        carbsG: 7,
        fatG: 1,
        fiberG: 1,
        servingSize: '250 ml',
        servingQuantity: 250,
        nutriScoreGrade: 'b',
      ),
      source: 'Open Food Facts',
      disclosure: 'Community data; review against the current package.',
      reviewedProductMetadata: _incompleteProductMetadata(),
    );

    expect(find.text('Review online values with package'), findsOneWidget);
    expect(
      find.textContaining('This form does not start another online search'),
      findsOneWidget,
    );
    expect(find.textContaining('Serving: 250 ml'), findsOneWidget);
    expect(
      find.textContaining('Reported serving quantity: 250'),
      findsOneWidget,
    );
    expect(find.textContaining('Nutri-Score: B'), findsOneWidget);
    expect(find.text('Reported online product details'), findsOneWidget);
    expect(find.text('Reported allergens: Not reported'), findsOneWidget);
    expect(find.text('Reported traces: Not reported'), findsOneWidget);
    expect(
      find.text('Reported ingredient analysis: Not reported'),
      findsOneWidget,
    );
    expect(find.text('Reported food categories: Not reported'), findsOneWidget);
    expect(
      find.textContaining('did not provide both allergen and trace fields'),
      findsOneWidget,
    );
    expect(find.text('Save locally'), findsOneWidget);
  });

  testWidgets('uses English base-form labels and validation messages', (
    tester,
  ) async {
    await _pumpManualFoodDialog(tester, locale: const Locale('en'));

    expect(find.text('Product name'), findsOneWidget);
    expect(find.text('Barcode (optional)'), findsOneWidget);
    expect(find.text('Energy (kcal) per 100 g/ml'), findsOneWidget);
    expect(find.text('Carbohydrates (g) per 100 g/ml'), findsOneWidget);

    final micronutrients = find.text('Micronutrients (optional)');
    await tester.ensureVisible(micronutrients);
    await tester.tap(micronutrients);
    await tester.pumpAndSettle();

    final omega3 = find.text(
      'Omega-3 fatty acids (g) per 100 g/ml',
      skipOffstage: false,
    );
    await tester.ensureVisible(omega3);
    expect(omega3, findsOneWidget);

    final calcium = find.byType(TextFormField).at(9);
    await tester.ensureVisible(calcium);
    await tester.enterText(calcium, '1e2');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save locally'));
    await tester.pump();

    expect(
      find.text('Enter a label value from 0 to 100000, or leave it blank.'),
      findsOneWidget,
    );

    await tester.enterText(calcium, '');
    await tester.enterText(find.byType(TextFormField).at(1), '12');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save locally'));
    await tester.pump();

    expect(find.text('Enter 8–14 digits.'), findsOneWidget);
  });

  testWidgets('rejects hidden product-name controls before saving', (
    tester,
  ) async {
    final saved = <Food>[];
    await _pumpManualFoodDialog(
      tester,
      onSave: (food) async {
        saved.add(food);
      },
    );

    await tester.enterText(
      find.byType(TextFormField).first,
      'Haferflocken\u202e',
    );
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pump();

    expect(
      find.text('Produktname enthält nicht sichtbare Steuerzeichen'),
      findsOneWidget,
    );
    expect(saved, isEmpty);
  });

  testWidgets('rejects non-label number formats before saving', (tester) async {
    final saved = <Food>[];
    await _pumpManualFoodDialog(
      tester,
      onSave: (food) async {
        saved.add(food);
      },
    );

    await tester.enterText(find.byType(TextFormField).at(2), '1e2');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pump();

    expect(
      find.text('Etikettwert zwischen 0 und 1000 erforderlich'),
      findsOneWidget,
    );
    expect(saved, isEmpty);
  });

  testWidgets(
    'explains duplicate-barcode persistence failures without closing',
    (tester) async {
      await _pumpManualFoodDialog(
        tester,
        onSave: (_) async {
          throw StateError('duplicate barcode');
        },
      );

      await _reviewCurrentValues(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await tester.pump();
      await tester.pump();

      expect(
        find.textContaining('Der vorhandene Eintrag wurde nicht ersetzt'),
        findsOneWidget,
      );
      expect(find.byType(ManualFoodDialog), findsOneWidget);
    },
  );

  testWidgets('keeps other persistence failures generic', (tester) async {
    await _pumpManualFoodDialog(
      tester,
      onSave: (_) async {
        throw StateError('storage unavailable');
      },
    );

    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Produkt konnte nicht gespeichert werden.'),
      findsOneWidget,
    );
    expect(find.textContaining('wurde nicht ersetzt'), findsNothing);
  });

  testWidgets('saves an explicitly reviewed label with normalized values', (
    tester,
  ) async {
    Food? saved;
    await _pumpManualFoodDialog(
      tester,
      onSave: (food) async {
        saved = food;
      },
    );

    await tester.enterText(find.byType(TextFormField).at(2), '120,5');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.name, 'Haferflocken');
    expect(saved!.barcode, '4001234567891');
    expect(saved!.energyKcal, 120.5);
    expect(saved!.confidence, DataConfidence.manufacturer);
  });

  testWidgets(
    'keeps reviewed package metadata without treating it as safety data',
    (tester) async {
      Food? saved;
      await _pumpManualFoodDialog(
        tester,
        draft: const NutritionLabelDraft(
          name: 'Haferdrink',
          energyKcal: 42,
          proteinG: 1,
          carbsG: 7,
          fatG: 1,
          fiberG: 1,
          servingSize: '250 ml',
          servingQuantity: 250,
          nutriScoreGrade: 'b',
        ),
        source: 'Open Food Facts',
        disclosure: 'Community data; review against the current package.',
        onSave: (food) async {
          saved = food;
        },
      );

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

      await _reviewCurrentValues(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.servingSize, '250 ml');
      expect(saved!.servingQuantity, 250);
      expect(saved!.nutriScoreGrade, 'b');
      expect(saved!.allergenDataAvailable, isFalse);
      expect(saved!.allergenTags, isEmpty);
      expect(saved!.traceTags, isEmpty);
      expect(saved!.ingredientAnalysisTags, isEmpty);
      expect(saved!.safetyCategories, isEmpty);
    },
  );

  testWidgets('saves a manually entered serving label and listed amount', (
    tester,
  ) async {
    Food? saved;
    await _pumpManualFoodDialog(tester, onSave: (food) async => saved = food);
    await _expandServingFields(tester);

    final servingLabel = find.byKey(const Key('manual-food-serving-label'));
    final servingQuantity = find.byKey(
      const Key('manual-food-serving-quantity'),
    );
    await tester.ensureVisible(servingLabel);
    await tester.enterText(servingLabel, '1 slice (30 g)');
    await tester.enterText(servingQuantity, '30');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pumpAndSettle();

    expect(saved?.servingSize, '1 slice (30 g)');
    expect(saved?.servingQuantity, 30);
  });

  testWidgets('requires a serving label and listed amount together', (
    tester,
  ) async {
    final saved = <Food>[];
    await _pumpManualFoodDialog(
      tester,
      onSave: (food) async => saved.add(food),
    );
    await _expandServingFields(tester);

    final servingLabel = find.byKey(const Key('manual-food-serving-label'));
    await tester.ensureVisible(servingLabel);
    await tester.enterText(servingLabel, '1 slice');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pump();

    expect(
      find.text(
        'Gib Portionsbezeichnung und angegebene Menge ein oder lasse beides leer.',
      ),
      findsWidgets,
    );
    expect(saved, isEmpty);
  });

  testWidgets('does not infer grams from a slice label and numeric amount', (
    tester,
  ) async {
    final saved = <Food>[];
    await _pumpManualFoodDialog(
      tester,
      onSave: (food) async => saved.add(food),
    );
    await _expandServingFields(tester);

    final servingLabel = find.byKey(const Key('manual-food-serving-label'));
    final servingQuantity = find.byKey(
      const Key('manual-food-serving-quantity'),
    );
    await tester.ensureVisible(servingLabel);
    await tester.enterText(servingLabel, '1 slice');
    await tester.enterText(servingQuantity, '30');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pump();

    expect(
      find.text(
        'Gib eine ausdrücklich auf der Portionsangabe genannte Grammmenge zwischen 0 und 5000 ein.',
      ),
      findsOneWidget,
    );
    expect(saved, isEmpty);
  });

  testWidgets('does not accept a nutrient line as a serving label', (
    tester,
  ) async {
    final saved = <Food>[];
    await _pumpManualFoodDialog(
      tester,
      onSave: (food) async => saved.add(food),
    );
    await _expandServingFields(tester);

    final servingLabel = find.byKey(const Key('manual-food-serving-label'));
    final servingQuantity = find.byKey(
      const Key('manual-food-serving-quantity'),
    );
    await tester.ensureVisible(servingLabel);
    await tester.enterText(servingLabel, 'Per serving: Eiweiß 30 g');
    await tester.enterText(servingQuantity, '30');
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pump();

    expect(
      find.text(
        'Gib eine ausdrücklich auf der Portionsangabe genannte Grammmenge zwischen 0 und 5000 ein.',
      ),
      findsOneWidget,
    );
    expect(saved, isEmpty);
  });

  testWidgets('serving revisions clear reviewed remote provenance', (
    tester,
  ) async {
    Food? saved;
    await _pumpManualFoodDialog(
      tester,
      draft: const NutritionLabelDraft(
        name: 'Haferdrink',
        barcode: '4001234567891',
        energyKcal: 42,
        proteinG: 1,
        carbsG: 7,
        fatG: 1,
        fiberG: 1,
        servingSize: '250 ml',
        servingQuantity: 250,
        nutriScoreGrade: 'b',
      ),
      reviewedProductMetadata: _reviewedProductMetadata(),
      onSave: (food) async => saved = food,
    );

    expect(
      find.byKey(const Key('manual-food-online-product-metadata')),
      findsOneWidget,
    );
    await _expandServingFields(tester);
    final servingLabel = find.byKey(const Key('manual-food-serving-label'));
    final servingQuantity = find.byKey(
      const Key('manual-food-serving-quantity'),
    );
    await tester.ensureVisible(servingLabel);
    await tester.enterText(servingLabel, '1 slice (30 g)');
    await tester.enterText(servingQuantity, '30');
    await tester.pump();

    expect(
      find.byKey(const Key('manual-food-online-product-metadata')),
      findsNothing,
    );
    await _collapseServingFields(tester);
    await _reviewCurrentValues(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.source, 'Manuell übertragenes Herstelleretikett');
    expect(saved!.servingSize, '1 slice (30 g)');
    expect(saved!.servingQuantity, 30);
    expect(saved!.nutriScoreGrade, isNull);
    expect(saved!.allergenTags, isEmpty);
    expect(saved!.traceTags, isEmpty);
  });

  testWidgets(
    'shows online product metadata and requires its explicit review',
    (tester) async {
      Food? saved;
      await _pumpManualFoodDialog(
        tester,
        source: 'Open Food Facts',
        disclosure: 'Community data; review against the current package.',
        reviewedProductMetadata: _reviewedProductMetadata(),
        onSave: (food) async => saved = food,
      );

      expect(
        find.byKey(const Key('manual-food-online-product-metadata')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Allergene: gluten'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Spurenhinweise: soy'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Zutatenanalyse: vegan'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Lebensmittelkategorien: caffeine'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Ich habe die gemeldeten Allergene, Spuren, Zutatenanalyse und '
          'Lebensmittelkategorien mit der aktuellen Packung abgeglichen.',
        ),
        findsOneWidget,
      );
      await _reviewCurrentValues(tester);
      expect(_saveButton(tester).onPressed, isNull);
      final metadataReview = find.byKey(
        const Key('manual-food-online-product-metadata-review'),
      );
      await tester.ensureVisible(metadataReview);
      await tester.tap(metadataReview);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.allergenDataAvailable, isTrue);
      expect(saved!.allergenDataVersion, FoodAllergenMetadata.currentVersion);
      expect(saved!.allergenDataExplicitlyReviewed, isTrue);
      expect(saved!.allergenDataSourceArraysComplete, isTrue);
      expect(saved!.reviewedProductGtin, '4001234567891');
      expect(saved!.allergenTags, const ['en:gluten']);
      expect(saved!.traceTags, const ['en:soy']);
      expect(saved!.ingredientAnalysisTags, const ['en:vegan']);
      expect(saved!.safetyCategories, const ['caffeine']);
    },
  );

  testWidgets(
    'shows incomplete online allergen metadata and keeps screening fail-closed',
    (tester) async {
      Food? saved;
      await _pumpManualFoodDialog(
        tester,
        source: 'Open Food Facts',
        disclosure: 'Community data; review against the current package.',
        reviewedProductMetadata: _incompleteProductMetadata(),
        onSave: (food) async => saved = food,
      );

      expect(
        find.byKey(const Key('manual-food-online-product-metadata')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Allergene: Nicht angegeben'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Spurenhinweise: Nicht angegeben'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Gemeldete Zutatenanalyse: Nicht angegeben'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Gemeldete Lebensmittelkategorien: Nicht angegeben',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('manual-food-online-product-metadata-note')),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'nicht beide Allergen- und Spurenfelder geliefert',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('manual-food-online-product-metadata-review'),
        ),
        findsNothing,
      );

      expect(_saveButton(tester).onPressed, isNull);
      await _reviewCurrentValues(tester);
      expect(_saveButton(tester).onPressed, isNotNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.allergenDataAvailable, isFalse);
      expect(saved!.allergenDataExplicitlyReviewed, isFalse);
      expect(saved!.allergenDataSourceArraysComplete, isFalse);
      expect(saved!.allergenTags, isEmpty);
      expect(saved!.traceTags, isEmpty);
      expect(saved!.ingredientAnalysisTags, isEmpty);
      expect(saved!.safetyCategories, isEmpty);
    },
  );

  testWidgets(
    'requires explicit review for empty but complete online allergen metadata',
    (tester) async {
      Food? saved;
      await _pumpManualFoodDialog(
        tester,
        source: 'Open Food Facts',
        disclosure: 'Community data; review against the current package.',
        reviewedProductMetadata: _emptyReviewedProductMetadata(),
        onSave: (food) async => saved = food,
      );

      expect(
        find.byKey(const Key('manual-food-online-product-metadata')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('manual-food-online-product-metadata-review'),
        ),
        findsOneWidget,
      );
      await _reviewCurrentValues(tester);
      expect(_saveButton(tester).onPressed, isNull);

      final metadataReview = find.byKey(
        const Key('manual-food-online-product-metadata-review'),
      );
      await tester.ensureVisible(metadataReview);
      await tester.tap(metadataReview);
      await tester.pump();
      expect(_saveButton(tester).onPressed, isNotNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(
        saved!.source,
        FoodAllergenMetadata.reviewedOpenFoodFactsSource,
      );
      expect(saved!.allergenDataAvailable, isTrue);
      expect(saved!.allergenDataVersion, FoodAllergenMetadata.currentVersion);
      expect(saved!.allergenDataExplicitlyReviewed, isTrue);
      expect(saved!.allergenDataSourceArraysComplete, isTrue);
      expect(saved!.reviewedProductGtin, '4001234567891');
      expect(saved!.allergenTags, isEmpty);
      expect(saved!.traceTags, isEmpty);
    },
  );

  testWidgets('drops metadata bound to a different GTIN before saving', (
    tester,
  ) async {
    Food? saved;
    await _pumpManualFoodDialog(
      tester,
      draft: const NutritionLabelDraft(
        name: 'Haferdrink',
        barcode: '4001234567891',
        energyKcal: 42,
        proteinG: 1,
        carbsG: 7,
        fatG: 1,
        fiberG: 1,
        servingSize: '250 ml',
        servingQuantity: 250,
        nutriScoreGrade: 'b',
      ),
      reviewedProductMetadata: _reviewedProductMetadata(
        sourceGtin: '4006381333931',
      ),
      onSave: (food) async => saved = food,
    );

    expect(
      find.byKey(const Key('manual-food-online-product-metadata')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('manual-food-reported-package-details')),
      findsNothing,
    );

    await _reviewCurrentValues(tester);
    expect(_saveButton(tester).onPressed, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Lokal speichern'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.source, 'Manuell übertragenes Herstelleretikett');
    expect(saved!.allergenDataAvailable, isFalse);
    expect(saved!.allergenDataVersion, 0);
    expect(saved!.allergenDataExplicitlyReviewed, isFalse);
    expect(saved!.allergenDataSourceArraysComplete, isFalse);
    expect(saved!.reviewedProductGtin, isNull);
    expect(saved!.allergenTags, isEmpty);
    expect(saved!.traceTags, isEmpty);
    expect(saved!.ingredientAnalysisTags, isEmpty);
    expect(saved!.safetyCategories, isEmpty);
    expect(saved!.servingSize, isNull);
    expect(saved!.servingQuantity, isNull);
    expect(saved!.nutriScoreGrade, isNull);
  });

  testWidgets(
    'does not start a duplicate save or dismiss while the first is pending',
    (tester) async {
      final pendingSave = Completer<void>();
      var saveCalls = 0;
      await _pumpManualFoodDialog(
        tester,
        onSave: (_) {
          saveCalls++;
          return pendingSave.future;
        },
      );

      await _reviewCurrentValues(tester);
      final energyField = find.byType(TextFormField).at(2);
      await tester.ensureVisible(energyField);
      await tester.tap(energyField);
      await tester.pump();
      final energyEditor = tester.widget<EditableText>(
        find.descendant(of: energyField, matching: find.byType(EditableText)),
      );
      expect(energyEditor.focusNode.hasFocus, isTrue);

      final save = find.widgetWithText(FilledButton, 'Lokal speichern');
      await tester.tap(save);
      await tester.tap(save);
      await tester.pump();

      expect(saveCalls, 1);
      expect(
        tester
            .widget<IgnorePointer>(find.byKey(const Key('manual-food-content')))
            .ignoring,
        isTrue,
      );
      expect(energyEditor.focusNode.hasFocus, isFalse);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();

      expect(find.byType(ManualFoodDialog), findsOneWidget);
      expect(saveCalls, 1);
      pendingSave.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    },
  );
}

Future<void> _pumpManualFoodDialog(
  WidgetTester tester, {
  Future<void> Function(Food food)? onSave,
  Locale locale = const Locale('de'),
  String? source,
  String? disclosure,
  NutritionLabelDraft draft = _draft,
  OpenFoodFactsProductMetadata? reviewedProductMetadata,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        carePilotControllerProvider.overrideWith(
          () => _ManualFoodController(onSave ?? (_) async {}),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const Key('open-manual-food-dialog'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => reviewedProductMetadata == null
                      ? ManualFoodDialog(
                          initialDraft: draft,
                          source: source,
                          disclosure: disclosure,
                        )
                      : ManualFoodDialog.reviewedOpenFoodFacts(
                          initialDraft: draft,
                          source: source ?? 'Open Food Facts',
                          confidence: DataConfidence.community,
                          disclosure:
                              disclosure ??
                              'Community data; review against the current package.',
                          productMetadata: reviewedProductMetadata,
                        ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-manual-food-dialog')));
  await tester.pumpAndSettle();
}

FilledButton _saveButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.widgetWithText(FilledButton, 'Lokal speichern'),
);

Future<void> _reviewCurrentValues(WidgetTester tester) async {
  final review = find.byKey(const Key('manual-food-review'));
  await tester.dragUntilVisible(
    review,
    find.byType(SingleChildScrollView),
    const Offset(0, -200),
  );
  await tester.tap(review);
  await tester.pump();
}

Future<void> _expandServingFields(WidgetTester tester) async {
  final section = find.byKey(const Key('manual-food-serving-section'));
  await tester.ensureVisible(section);
  await tester.tap(section);
  await tester.pumpAndSettle();
}

Future<void> _collapseServingFields(WidgetTester tester) async {
  final section = find.byKey(const Key('manual-food-serving-section'));
  await tester.dragUntilVisible(
    section,
    find.byType(SingleChildScrollView),
    const Offset(0, 200),
  );
  await tester.tap(section);
  await tester.pumpAndSettle();
}

const _draft = NutritionLabelDraft(
  name: 'Haferflocken',
  barcode: '4001234567891',
  energyKcal: 120,
  proteinG: 4,
  carbsG: 20,
  fatG: 2,
  fiberG: 3,
);

OpenFoodFactsProductMetadata _reviewedProductMetadata({
  String sourceGtin = '4001234567891',
}) => OpenFoodFactsProductMetadata.parse({
  'code': sourceGtin,
  'allergens_tags': const ['en:gluten'],
  'traces_tags': const ['en:soy'],
  'ingredients_analysis_tags': const ['en:vegan'],
  'categories_tags': const ['en:caffeinated-beverages'],
}, sourceGtin: sourceGtin)!;

OpenFoodFactsProductMetadata _incompleteProductMetadata({
  String sourceGtin = '4001234567891',
}) => OpenFoodFactsProductMetadata.parse({
  'code': sourceGtin,
}, sourceGtin: sourceGtin)!;

OpenFoodFactsProductMetadata _emptyReviewedProductMetadata({
  String sourceGtin = '4001234567891',
}) => OpenFoodFactsProductMetadata.parse({
  'code': sourceGtin,
  'allergens_tags': const <String>[],
  'traces_tags': const <String>[],
  'ingredients_analysis_tags': const <String>[],
  'categories_tags': const <String>[],
}, sourceGtin: sourceGtin)!;

class _ManualFoodController extends CarePilotController {
  _ManualFoodController(this._onSave);

  final Future<void> Function(Food food) _onSave;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<void> saveFood(Food food) => _onSave(food);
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
