import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/medication/data/dsld_supplement_label_lookup.dart';
import 'package:carepilot/features/medication/data/rxnorm_identity_lookup.dart';
import 'package:carepilot/features/medication/domain/product_barcode.dart';
import 'package:carepilot/features/medication/presentation/add_medication_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sertraline = SubstanceSearchResult(
    id: 'sertraline',
    canonicalName: 'sertraline',
    matchedAlias: 'Sertralin',
    classFlags: {'ssri'},
    atcCode: 'N06AB06',
    isCarePilotCurated: true,
  );

  testWidgets(
    'medication barcode lookup fills only the selected exact product name',
    (tester) async {
      await _useTallSurface(tester);
      final barcode = ProductBarcode.tryParse('00361414567894')!;
      ProductBarcode? lookedUp;
      await tester.pumpWidget(
        _dialog(
          localSearch: (_, {limit = 12}) async => const [],
          barcodeScan: () async => barcode,
          rxNormBarcodeLookup: (value) async {
            lookedUp = value;
            return const [
              RxNormProductBarcodeCandidate(
                rxcui: '617320',
                ndc11: '61414567809',
                productName: 'atorvastatin 40 MG Oral Tablet [Lipitor]',
              ),
            ];
          },
        ),
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-barcode-scan')),
      );
      await tester.pumpAndSettle();

      expect(lookedUp?.gtin, barcode.gtin);
      expect(find.text('Medication barcode matches (U.S.)'), findsOneWidget);
      expect(
        find.text('atorvastatin 40 MG Oral Tablet [Lipitor]'),
        findsOneWidget,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-barcode-candidate-0')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'atorvastatin 40 MG Oral Tablet [Lipitor]',
      );
      expect(
        find.byKey(const Key('medication-ingredient-row-0')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'supplement barcode review replaces a stale name and copies label names',
    (tester) async {
      await _useTallSurface(tester);
      final barcode = ProductBarcode.tryParse('074312021008')!;
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          barcodeScan: () async => barcode,
          dsldBarcodeLookup: (_) async => [
            DsldSupplementLabel(
              labelId: '17131',
              productName: 'Vitamins For The Hair',
              brandName: "Nature's Bounty",
              marketStatus: DsldMarketStatus.onMarket,
              entryDate: DateTime.utc(2013, 1, 25),
              barcode: barcode.displayValue,
              ingredients: const [
                DsldDeclaredIngredient(
                  name: 'Pantothenic Acid',
                  declaredPerServingAmounts: [
                    DsldDeclaredAmount(amount: 100, unit: 'mg'),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        'Old supplement',
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-barcode-scan')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Supplement barcode matches (U.S.)'), findsOneWidget);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('supplement-barcode-candidate-0')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Review U.S. supplement label'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('medication-dsld-copy-label-facts')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Vitamins For The Hair',
      );
      expect(find.text('Pantothenic Acid'), findsWidgets);
    },
  );

  testWidgets('replaces pipe syntax with guided local ingredient entry', (
    tester,
  ) async {
    await tester.pumpWidget(_dialog());

    expect(find.text('Search on-device ingredient catalog'), findsOneWidget);
    expect(find.textContaining('One active ingredient per line'), findsNothing);
    expect(find.textContaining('|'), findsNothing);
    expect(
      find.textContaining('does not recommend changing a dose'),
      findsOneWidget,
    );
  });

  testWidgets('keeps type and optional sections out of the primary form', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(360, 640));
    await tester.pumpWidget(_dialog());

    expect(find.byType(SegmentedButton<bool>), findsNothing);
    expect(find.text('Plan details (optional)'), findsOneWidget);
    expect(find.text('Local package count (optional)'), findsOneWidget);
    expect(find.byKey(const Key('medication-dosage-form')), findsNothing);
    expect(
      find.byKey(const Key('medication-supply-pack-quantity')),
      findsNothing,
    );

    await _expandPlanDetails(tester);

    expect(find.byKey(const Key('medication-dosage-form')), findsOneWidget);
    expect(
      find.byKey(const Key('medication-supply-pack-quantity')),
      findsNothing,
    );
  });

  testWidgets(
    'a label-strength template fills only its reviewed product fields',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(_dialog(initialSupplement: true));

      expect(find.text('Quick add'), findsOneWidget);
      expect(
        find.textContaining('this is not dosing or schedule advice'),
        findsOneWidget,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-preset-magnesium-300-mg-capsule')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quick add'), findsNothing);
      await _expandPlanDetails(tester);

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Magnesium 300 mg',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-dosage-form')))
            .controller!
            .text,
        'capsule',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-name-0')),
            )
            .controller!
            .text,
        'magnesium',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        '300',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        'mg',
      );
      expect(find.text('CarePilot catalog match: magnesium'), findsOneWidget);
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(
        tester
            .widget<DropdownButtonFormField<MedicationFoodRequirement>>(
              find.byType(DropdownButtonFormField<MedicationFoodRequirement>),
            )
            .initialValue,
        isNull,
      );
      expect(find.text('Choose documented daily time'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets('separate entry routes show only their relevant quick add', (
    tester,
  ) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(_dialog());

    expect(
      find.byKey(const Key('medication-preset-sertraline-50-mg-tablet')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('medication-preset-magnesium-300-mg-capsule')),
      findsNothing,
    );

    expect(find.byType(SegmentedButton<bool>), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_dialog(initialSupplement: true));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('medication-preset-sertraline-50-mg-tablet')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('medication-preset-magnesium-300-mg-capsule')),
      findsOneWidget,
    );
  });

  testWidgets(
    'documented supplement products are local, supplement-only, and name-only',
    (tester) async {
      await _useTallSurface(tester);
      var localSearchCalls = 0;
      var dsldSearchCalls = 0;
      await tester.pumpWidget(
        _dialog(
          documentedSupplementProductNames: const [
            'Morning vitamin D drops',
            'morning Vitamin D drops',
            'Zinc complex',
          ],
          localSearch: (_, {int limit = 12}) async {
            localSearchCalls++;
            return const [];
          },
          dsldSearch: (_) async {
            dsldSearchCalls++;
            return const [];
          },
        ),
      );

      final productName = find.byKey(const Key('medication-product-name'));
      await tester.enterText(productName, 'vit');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('medication-documented-supplement-product-0')),
        findsNothing,
      );
      expect(dsldSearchCalls, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          documentedSupplementProductNames: const [
            'Morning vitamin D drops',
            'morning Vitamin D drops',
            'Zinc complex',
          ],
          localSearch: (_, {int limit = 12}) async {
            localSearchCalls++;
            return const [];
          },
          dsldSearch: (_) async {
            dsldSearchCalls++;
            return const [];
          },
        ),
      );
      await tester.pumpAndSettle();
      final supplementProductName = find.byKey(
        const Key('medication-product-name'),
      );
      await tester.enterText(supplementProductName, 'vit');
      await tester.pumpAndSettle();

      final suggestion = find.byKey(
        const Key('medication-documented-supplement-product-0'),
      );
      expect(suggestion, findsOneWidget);
      expect(
        find.byKey(const Key('medication-documented-supplement-product-1')),
        findsNothing,
        reason: 'normalized duplicate names should be shown once',
      );

      final callsBeforeSelection = localSearchCalls;
      await _tapWhenVisible(tester, suggestion);
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(supplementProductName).controller!.text,
        'Morning vitamin D drops',
      );
      expect(localSearchCalls, callsBeforeSelection);
      expect(dsldSearchCalls, 0);
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );

      await tester.enterText(supplementProductName, 'Morning vitamin D drops');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('medication-documented-supplement-product-0')),
        findsNothing,
        reason: 'the already typed product is not a useful suggestion',
      );
    },
  );

  testWidgets(
    'a documented-plan draft creates a fresh manually reviewed plan only after fresh confirmations',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      final source = Medication(
        id: 'archived-source',
        name: 'Earlier magnesium plan',
        ingredients: const [
          MedicationIngredient(
            name: 'magnesium',
            amount: 300,
            unit: 'mg',
            canonicalId: 'old-external-id',
            canonicalName: 'Old external magnesium',
          ),
        ],
        scheduleHour: 10,
        scheduleMinute: 15,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'source-morning', hour: 10, minute: 15),
        ],
        isSupplement: true,
        createdAt: DateTime.utc(2024, 1, 2),
        dosageForm: 'capsule',
        prescriber: 'Dr. Source',
        reason: 'Old reason',
        startDate: DateTime.utc(2024, 1, 3),
        endDate: DateTime.utc(2024, 4, 3),
        archivedAt: DateTime.utc(2024, 4, 4),
        foodRequirement: MedicationFoodRequirement.withFood,
      );
      final sourceMap = source.toMap();

      await tester.pumpWidget(
        _dialog(draftFromMedication: source, controller: controller),
      );

      expect(find.text('New plan from documented plan'), findsOneWidget);
      expect(
        find.textContaining('editable starting point, not a recommendation'),
        findsOneWidget,
      );
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        source.name,
      );
      await _expandPlanDetails(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-dosage-form')))
            .controller!
            .text,
        'capsule',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-prescriber')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-reason')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        '300.0',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        'mg',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<MedicationFoodRequirement>>(
              find.byType(DropdownButtonFormField<MedicationFoodRequirement>),
            )
            .initialValue,
        isNull,
      );
      expect(find.text('Choose documented daily time'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-schedule-time-source-morning')),
        findsNothing,
      );
      expect(find.text('Confirm documented ingredient'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
      expect(controller.previewCalls, 0);
      expect(controller.saveCalls, 0);

      final foodRequirement = find.byType(
        DropdownButtonFormField<MedicationFoodRequirement>,
      );
      await _tapWhenVisible(tester, foodRequirement);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not specified').last);
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.widgetWithText(OutlinedButton, 'Choose documented daily time'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK').last);
      await tester.pumpAndSettle();

      // A prior raw identity cannot become trusted merely because its old
      // amount and unit are visible in the fresh local draft.
      expect(_saveButton(tester).onPressed, isNull);
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm documented ingredient'), findsWidgets);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(
            FilledButton,
            'Confirm documented ingredient',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final save = _saveButton(tester).onPressed;
      expect(save, isNotNull);
      save!();
      await tester.pump();
      preview.complete(const []);
      await tester.pumpAndSettle();

      final saved = controller.savedMedication;
      expect(controller.previewCalls, 1);
      expect(controller.saveCalls, 1);
      expect(controller.savedIntent, MedicationSaveIntent.create);
      expect(saved, isNotNull);
      expect(saved!.id, isNot(source.id));
      expect(saved.createdAt, isNot(source.createdAt));
      expect(saved.isSupplement, isTrue);
      expect(saved.dosageForm, 'capsule');
      expect(saved.prescriber, isNull);
      expect(saved.reason, isNull);
      expect(saved.startDate, isNull);
      expect(saved.endDate, isNull);
      expect(saved.archivedAt, isNull);
      expect(saved.foodRequirement, MedicationFoodRequirement.unknown);
      expect(saved.dailyScheduleSlots, hasLength(1));
      expect(saved.dailyScheduleSlots.single.id, isNot('source-morning'));
      expect(saved.dailyScheduleSlots.single.hour, 10);
      expect(saved.dailyScheduleSlots.single.minute, 15);
      expect(saved.ingredients.single.name, 'magnesium');
      expect(saved.ingredients.single.amount, 300);
      expect(saved.ingredients.single.unit, 'mg');
      expect(saved.ingredients.single.requiresManualIdentityReview, isTrue);
      expect(saved.ingredients.single.canonicalId, isNull);

      // The source model remains the archived history it was before opening
      // the dialog; opening and saving a new plan never edits it in place.
      expect(source.toMap(), sourceMap);
    },
  );

  testWidgets('initial supplement mode is selected without a lookup or save', (
    tester,
  ) async {
    var dsldSearchCalls = 0;
    await tester.pumpWidget(
      _dialog(
        initialSupplement: true,
        dsldSearch: (_) async {
          dsldSearchCalls++;
          return const [];
        },
      ),
    );

    expect(find.text('Add supplement'), findsOneWidget);
    expect(find.byType(SegmentedButton<bool>), findsNothing);
    expect(dsldSearchCalls, 0);
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets(
    'documented supplement search finds a matching local name beyond 120 entries',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          documentedSupplementProductNames: [
            for (var index = 0; index < 120; index++) 'Other product $index',
            'Needle vitamin drops',
          ],
          localSearch: (_, {int limit = 12}) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        'needle',
      );
      await tester.pumpAndSettle();

      expect(find.text('Needle vitamin drops'), findsOneWidget);
    },
  );

  testWidgets('initial supplement mode saves the shared plan as a supplement', (
    tester,
  ) async {
    final preview = Completer<List<SafetyAssessment>>()..complete(const []);
    final controller = _MedicationSaveController(preview);
    await tester.pumpWidget(
      _dialog(
        initialSupplement: true,
        controller: controller,
        localSearch: (_, {int limit = 12}) async => const [sertraline],
      ),
    );

    await _completeRequiredMedicationFields(tester);
    final save = _saveButton(tester).onPressed;
    expect(save, isNotNull);
    save!();
    await tester.pumpAndSettle();

    expect(controller.previewCalls, 1);
    expect(controller.saveCalls, 1);
    expect(controller.savedIntent, MedicationSaveIntent.create);
    expect(controller.savedMedication!.isSupplement, isTrue);
  });

  testWidgets('a malformed archived source fails closed to an empty new plan', (
    tester,
  ) async {
    final invalidIngredientSource = Medication(
      id: 'invalid-ingredient-source',
      name: 'Archived product',
      ingredients: const [
        MedicationIngredient(name: 'bad\nname', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2024),
      archivedAt: DateTime.utc(2024, 2, 1),
    );
    final invalidScheduleSource = Medication(
      id: 'invalid-schedule-source',
      name: 'Archived product',
      ingredients: const [
        MedicationIngredient(name: 'magnesium', amount: 1, unit: 'mg'),
      ],
      scheduleHour: 24,
      scheduleMinute: 0,
      scheduleSlots: const [
        MedicationScheduleSlot(id: 'invalid-hour', hour: 24, minute: 0),
      ],
      isSupplement: false,
      createdAt: DateTime.utc(2024),
      archivedAt: DateTime.utc(2024, 2, 1),
    );

    for (final source in [invalidIngredientSource, invalidScheduleSource]) {
      await tester.pumpWidget(_dialog(draftFromMedication: source));

      expect(find.text('Add medication'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );
    }
  });

  testWidgets('editing hides quick add and preserves documented plan details', (
    tester,
  ) async {
    await _useTallSurface(tester);
    final preview = Completer<List<SafetyAssessment>>()..complete(const []);
    final controller = _MedicationSaveController(preview);
    final initialMedication = Medication(
      id: 'existing-medication',
      name: 'Previous product',
      ingredients: const [
        MedicationIngredient(name: 'magnesium', amount: 100, unit: 'mg'),
      ],
      scheduleHour: 10,
      scheduleMinute: 15,
      isSupplement: true,
      createdAt: DateTime.utc(2025, 1, 2),
      dosageForm: 'powder',
      prescriber: 'Dr. Example',
      reason: 'Documented reason',
      startDate: DateTime.utc(2025, 1, 3),
      endDate: DateTime.utc(2025, 2, 3),
      foodRequirement: MedicationFoodRequirement.withFood,
      scheduleSlots: const [
        MedicationScheduleSlot(id: 'morning', hour: 10, minute: 15),
      ],
    );
    var localSearchCalls = 0;
    var rxNormSearchCalls = 0;
    var dsldSearchCalls = 0;
    var rxNormConsentCalls = 0;
    var dsldConsentCalls = 0;

    await tester.pumpWidget(
      _dialog(
        initialMedication: initialMedication,
        controller: controller,
        localSearch: (query, {int limit = 12}) async {
          localSearchCalls++;
          return const [];
        },
        rxNormSearch: (query) async {
          rxNormSearchCalls++;
          return const [];
        },
        dsldSearch: (query) async {
          dsldSearchCalls++;
          return const [];
        },
        setRxNormEnabled: (enabled) async {
          rxNormConsentCalls++;
        },
        setDsldEnabled: (enabled) async {
          dsldConsentCalls++;
        },
      ),
    );

    expect(
      find.byKey(const Key('medication-preset-sertraline-50-mg-tablet')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('medication-preset-magnesium-300-mg-capsule')),
      findsNothing,
    );

    expect(localSearchCalls, 0);
    expect(rxNormSearchCalls, 0);
    expect(dsldSearchCalls, 0);
    expect(rxNormConsentCalls, 0);
    expect(dsldConsentCalls, 0);
    expect(_saveButton(tester).onPressed, isNotNull);

    await _tapWhenVisible(tester, find.byKey(const Key('medication-save')));
    await tester.pumpAndSettle();

    final saved = controller.savedMedication;
    expect(controller.previewCalls, 1);
    expect(controller.saveCalls, 1);
    expect(saved, isNotNull);
    expect(saved!.id, initialMedication.id);
    expect(saved.createdAt, initialMedication.createdAt);
    expect(saved.name, initialMedication.name);
    expect(saved.isSupplement, isTrue);
    expect(saved.dosageForm, initialMedication.dosageForm);
    expect(saved.ingredients, hasLength(1));
    expect(saved.ingredients.single.name, 'magnesium');
    expect(saved.ingredients.single.amount, 100);
    expect(saved.ingredients.single.unit, 'mg');
    expect(saved.prescriber, initialMedication.prescriber);
    expect(saved.reason, initialMedication.reason);
    expect(saved.startDate, initialMedication.startDate);
    expect(saved.endDate, initialMedication.endDate);
    expect(saved.foodRequirement, initialMedication.foodRequirement);
    expect(
      saved.dailyScheduleSlots
          .map((slot) => '${slot.id}:${slot.hour}:${slot.minute}')
          .toList(),
      ['morning:10:15'],
    );
  });

  testWidgets('unresolved text needs an explicit confirmation before a row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dialog(localSearch: (_, {int limit = 12}) async => const []),
    );

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-search')),
      'My herbal blend',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('medication-ingredient-0')), findsNothing);
    expect(find.byKey(const Key('medication-add-unresolved')), findsOneWidget);

    final unresolvedButton = find.byKey(const Key('medication-add-unresolved'));
    await tester.ensureVisible(unresolvedButton);
    await tester.tap(unresolvedButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('medication-ingredient-0')), findsNothing);
    expect(
      find.textContaining('cannot be reliably safety-checked'),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.widgetWithText(
          FilledButton,
          'Add as unresolved ingredient',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('medication-ingredient-0')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Unresolved — cannot be reliably safety-checked. This is not a safety result.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'a curated CarePilot candidate still requires a positive amount and unit',
    (tester) async {
      await tester.pumpWidget(
        _dialog(localSearch: (query, {int limit = 12}) async => [sertraline]),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'se',
      );
      await tester.pumpAndSettle();

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-local-candidate-0')),
      );
      await tester.pumpAndSettle();

      expect(find.text('CarePilot catalog match: sertraline'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsNothing,
      );
      expect(
        find.text(
          'Enter a positive amount and select a unit for every ingredient.',
        ),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets('default local autocomplete uses the controller-owned catalog', (
    tester,
  ) async {
    final controller = _LocalCatalogSearchController();
    await tester.pumpWidget(_dialog(controller: controller));

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-search')),
      'se',
    );
    await tester.pumpAndSettle();

    expect(controller.queries, ['se']);
    expect(controller.limits, [12]);
    expect(
      find.byKey(const Key('medication-local-candidate-0')),
      findsOneWidget,
    );
  });

  testWidgets('a documented local ingredient suggestion reuses only its name', (
    tester,
  ) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(
      _dialog(
        documentedIngredientNames: const [
          'Mystery botanical',
          'mystery botanical',
        ],
        localSearch: (query, {int limit = 12}) async => const [],
      ),
    );

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-search')),
      'mystery',
    );
    await tester.pumpAndSettle();

    expect(find.text('Previously documented locally'), findsOneWidget);
    expect(
      find.textContaining(
        'Re-enter and confirm the current amount, unit, and schedule',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('medication-documented-ingredient-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('medication-documented-ingredient-1')),
      findsNothing,
    );

    await _tapWhenVisible(
      tester,
      find.byKey(const Key('medication-documented-ingredient-0')),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('medication-ingredient-name-0')),
          )
          .controller!
          .text,
      'Mystery botanical',
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('medication-ingredient-amount-0')),
          )
          .controller!
          .text,
      isEmpty,
    );
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const Key('medication-ingredient-unit-0')),
          )
          .initialValue,
      isNull,
    );
    expect(
      find.byKey(const Key('medication-confirm-edited-unresolved-0')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('medication-product-name')))
          .controller!
          .text,
      isEmpty,
    );
    expect(find.text('Choose documented daily time'), findsOneWidget);
    expect(
      find.byKey(const Key('medication-documented-ingredient-0')),
      findsNothing,
      reason: 'an ingredient already added as a draft is not suggested again',
    );
  });

  testWidgets(
    'documented ingredient search finds a matching local name beyond 120 entries',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(
        _dialog(
          documentedIngredientNames: [
            for (var index = 0; index < 120; index++) 'Other ingredient $index',
            'Needle botanical',
          ],
          localSearch: (_, {int limit = 12}) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'needle',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('medication-documented-ingredient-0')),
        findsOneWidget,
      );
      expect(find.text('Needle botanical'), findsOneWidget);
    },
  );

  testWidgets(
    'a documented curated ingredient requires explicit trusted resolution',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(
        _dialog(
          documentedIngredientNames: const ['Sertralin'],
          localSearch: (query, {int limit = 12}) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'sertralin',
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-documented-ingredient-0')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('medication-resolve-trusted-local-0')),
        findsOneWidget,
      );
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-resolve-trusted-local-0')),
      );
      await tester.pumpAndSettle();

      expect(find.text('CarePilot catalog match: sertraline'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsNothing,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'a pasted package term retries local identity search without adopting its strength',
    (tester) async {
      final queries = <String>[];
      const packageText = 'Zoloft 50 mg film-coated tablet';
      await tester.pumpWidget(
        _dialog(
          localSearch: (query, {int limit = 12}) async {
            queries.add(query);
            return query == 'Zoloft'
                ? const [
                    SubstanceSearchResult(
                      id: 'sertraline',
                      canonicalName: 'sertraline',
                      matchedAlias: 'Zoloft',
                      classFlags: {'ssri', 'serotonergic'},
                      atcCode: 'N06AB06',
                      isCarePilotCurated: true,
                    ),
                  ]
                : const [];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        packageText,
      );
      await tester.pumpAndSettle();

      expect(queries, [packageText, 'Zoloft']);
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-local-candidate-0')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        packageText,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-name-0')),
            )
            .controller!
            .text,
        'Zoloft',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'a product/trade name finds a local ingredient without adopting package details',
    (tester) async {
      await _useTallSurface(tester);
      final queries = <String>[];
      var rxNormSearchCalls = 0;
      var dsldSearchCalls = 0;
      const packageText = 'Zoloft 50 mg film-coated tablet';
      await tester.pumpWidget(
        _dialog(
          localSearch: (query, {int limit = 12}) async {
            queries.add(query);
            return query == 'Zoloft'
                ? const [
                    SubstanceSearchResult(
                      id: 'sertraline',
                      canonicalName: 'sertraline',
                      matchedAlias: 'Zoloft',
                      classFlags: {'ssri', 'serotonergic'},
                      atcCode: 'N06AB06',
                      isCarePilotCurated: true,
                    ),
                  ]
                : const [];
          },
          rxNormSearch: (_) async {
            rxNormSearchCalls++;
            return const [];
          },
          dsldSearch: (_) async {
            dsldSearchCalls++;
            return const [];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        packageText,
      );
      await tester.pumpAndSettle();

      expect(queries, [packageText, 'Zoloft']);
      expect(find.text('On-device ingredient matches'), findsOneWidget);
      expect(rxNormSearchCalls, 0);
      expect(dsldSearchCalls, 0);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-local-candidate-0')),
      );
      await tester.pumpAndSettle();
      await _expandPlanDetails(tester);

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        packageText,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-name-0')),
            )
            .controller!
            .text,
        'Zoloft',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-dosage-form')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsNothing,
      );
    },
  );

  testWidgets('a product-name identity-only match stays unresolved', (
    tester,
  ) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(
      _dialog(
        localSearch: (_, {int limit = 12}) async => const [
          SubstanceSearchResult(
            id: 'rxnorm:123',
            canonicalName: 'limonene',
            matchedAlias: 'limonene',
            classFlags: {},
            isBundledRxNormIdentity: true,
          ),
        ],
      ),
    );

    await tester.enterText(
      find.byKey(const Key('medication-product-name')),
      'Limonene',
    );
    await tester.pumpAndSettle();
    await _tapWhenVisible(
      tester,
      find.byKey(const Key('medication-product-local-candidate-0')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('medication-confirm-edited-unresolved-0')),
      findsOneWidget,
    );
    expect(find.textContaining('Offline U.S. RxNorm identity'), findsWidgets);
  });

  testWidgets(
    'an explicit product RxNorm lookup keeps the product and adds only an unresolved review name',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      final queries = <String>[];
      const productName = 'ExampleBrand 50 mg tablet';
      await tester.pumpWidget(
        _dialog(
          controller: controller,
          localSearch: (_, {int limit = 12}) async => const [],
          rxNormSearch: (query) async {
            queries.add(query);
            return const [
              RxNormIdentityCandidate(
                rxcui: '12345',
                displayName: 'ExampleBrand 50 MG Oral Tablet',
                matchKind: RxNormMatchKind.exactOrNormalized,
              ),
            ];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        productName,
      );
      await tester.pumpAndSettle();

      expect(queries, isEmpty);
      expect(
        find.byKey(const Key('medication-product-rxnorm-search')),
        findsOneWidget,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-rxnorm-search')),
      );
      await tester.pumpAndSettle();

      expect(queries, [productName]);
      expect(
        find.text(
          'Product-name suggestion — add only for manual ingredient review; '
          'no dose, schedule, or safety result.',
        ),
        findsOneWidget,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-rxnorm-candidate-0')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        productName,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-name-0')),
            )
            .controller!
            .text,
        'ExampleBrand 50 MG Oral Tablet',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNull);
      expect(controller.previewCalls, 0);
      expect(controller.saveCalls, 0);
    },
  );

  testWidgets(
    'an explicit supplement product lookup forwards only its product text and needs label-detail confirmation',
    (tester) async {
      await _useTallSurface(tester);
      final queries = <String>[];
      var detailCalls = 0;
      const productName = 'Example magnesium blend';
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          localSearch: (_, {int limit = 12}) async => const [],
          dsldSearch: (query) async {
            queries.add(query);
            return const [
              DsldLabelSearchCandidate(
                labelId: '1234',
                productName: 'Example Magnesium Blend',
                brandName: 'Example Brand',
              ),
            ];
          },
          dsldLabelLookup: (labelId) async {
            detailCalls++;
            return null;
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        productName,
      );
      await tester.pumpAndSettle();

      expect(queries, isEmpty);
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-dsld-search')),
      );
      await tester.pumpAndSettle();

      expect(queries, [productName]);
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-dsld-candidate-0')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retrieve this U.S. label?'), findsOneWidget);
      expect(detailCalls, 0);
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );
      expect(_saveButton(tester).onPressed, isNull);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(TextButton, 'Cancel'),
        ),
      );
      await tester.pumpAndSettle();

      expect(detailCalls, 0);
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'drops a stale product-origin RxNorm result after product text changes',
    (tester) async {
      await _useTallSurface(tester);
      final pending = Completer<List<RxNormIdentityCandidate>>();
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          localSearch: (_, {int limit = 12}) async => const [],
          rxNormSearch: (query) {
            queries.add(query);
            return pending.future;
          },
        ),
      );

      final productName = find.byKey(const Key('medication-product-name'));
      await tester.enterText(productName, 'First product');
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-product-rxnorm-search')),
      );
      await tester.pump();

      expect(queries, ['First product']);
      await tester.enterText(productName, 'Second product');
      await tester.pump();
      pending.complete(const [
        RxNormIdentityCandidate(
          rxcui: '12345',
          displayName: 'First product 50 MG Oral Tablet',
          matchKind: RxNormMatchKind.exactOrNormalized,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('medication-product-rxnorm-candidate-0')),
        findsNothing,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('medication-product-rxnorm-search')),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'an overlong product name stays local and cannot start an online lookup',
    (tester) async {
      await _useTallSurface(tester);
      final localQueries = <String>[];
      var rxNormCalls = 0;
      final productName = List.filled(121, 'a').join();
      await tester.pumpWidget(
        _dialog(
          localSearch: (query, {int limit = 12}) async {
            localQueries.add(query);
            return const [];
          },
          rxNormSearch: (_) async {
            rxNormCalls++;
            return const [];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        productName,
      );
      await tester.pumpAndSettle();

      expect(localQueries, [productName]);
      expect(rxNormCalls, 0);
      expect(
        find.byKey(const Key('medication-product-rxnorm-search')),
        findsNothing,
      );
      expect(
        find.text(
          'Online product lookup needs a safe 2–120-character product name. '
          'Your local product text stays unchanged.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('ignores stale product-name local matches', (tester) async {
    await _useTallSurface(tester);
    final first = Completer<List<SubstanceSearchResult>>();
    final second = Completer<List<SubstanceSearchResult>>();
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        localSearch: (query, {int limit = 12}) {
          queries.add(query);
          return queries.length == 1 ? first.future : second.future;
        },
      ),
    );

    final productName = find.byKey(const Key('medication-product-name'));
    await tester.enterText(productName, 'se');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(productName, 'ma');
    await tester.pump(const Duration(milliseconds: 200));

    second.complete([_result('magnesium')]);
    await tester.pumpAndSettle();
    first.complete([sertraline]);
    await tester.pumpAndSettle();

    expect(queries, ['se', 'ma']);
    expect(
      find.byKey(const Key('medication-product-local-candidate-0')),
      findsOneWidget,
    );
    expect(find.text('magnesium'), findsOneWidget);
    expect(find.text('sertraline'), findsNothing);
  });

  testWidgets('a callback cannot forge a curated local candidate', (
    tester,
  ) async {
    await _useTallSurface(tester);
    const forged = SubstanceSearchResult(
      id: 'forged-local-substance',
      canonicalName: 'Forged herbal blend',
      matchedAlias: 'Forged herbal blend',
      atcCode: 'N06AB06',
      classFlags: {'ssri', 'serotonergic'},
      isCarePilotCurated: true,
    );
    await tester.pumpWidget(
      _dialog(localSearch: (query, {int limit = 12}) async => [forged]),
    );

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-search')),
      'fo',
    );
    await tester.pumpAndSettle();

    final localCandidate = find.byKey(
      const Key('medication-local-candidate-0'),
    );
    await tester.ensureVisible(localCandidate);
    await tester.pump();
    expect(
      find.text(
        'On-device identity-only match: Forged herbal blend — '
        'not safety-checked.',
      ),
      findsOneWidget,
    );
    await tester.tap(localCandidate);
    await tester.pumpAndSettle();

    expect(find.text('Unresolved — not safety-checked'), findsOneWidget);
    expect(
      find.text(
        'Unresolved — cannot be reliably safety-checked. This is not a '
        'safety result.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('CarePilot catalog match: Forged herbal blend'),
      findsNothing,
    );

    await _completeRequiredMedicationDetails(tester);
    expect(_saveButton(tester).onPressed, isNull);

    await _confirmUnresolvedIngredient(tester);
    expect(_saveButton(tester).onPressed, isNotNull);
  });

  testWidgets(
    'offline RxNorm local identities stay unresolved and save no catalog metadata',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      const unverifiedRxNormLikeId = SubstanceSearchResult(
        id: 'rxnorm:190521',
        canonicalName: 'abacavir',
        matchedAlias: 'abacavir',
        classFlags: {},
      );
      const identityOnly = SubstanceSearchResult(
        id: 'rxnorm:190521',
        canonicalName: 'abacavir',
        matchedAlias: 'abacavir',
        classFlags: {},
        isBundledRxNormIdentity: true,
      );
      expect(unverifiedRxNormLikeId.isBundledRxNormIdentity, isFalse);
      expect(unverifiedRxNormLikeId.isOfflineRxNormIdentity, isFalse);
      expect(identityOnly.isCarePilotCurated, isFalse);
      expect(identityOnly.isOfflineRxNormIdentity, isTrue);
      await tester.pumpWidget(
        _dialog(
          controller: controller,
          localSearch: (query, {int limit = 12}) async => [identityOnly],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'ab',
      );
      await tester.pumpAndSettle();

      final localCandidate = find.byKey(
        const Key('medication-local-candidate-0'),
      );
      await tester.ensureVisible(localCandidate);
      await tester.pump();
      expect(
        find.text(
          'Offline U.S. RxNorm identity match: abacavir — may be a '
          'constituent; verify package label; not safety-checked.',
        ),
        findsOneWidget,
      );
      await tester.tap(localCandidate);
      await tester.pumpAndSettle();

      expect(
        find.text('Offline U.S. RxNorm identity — not safety-checked'),
        findsOneWidget,
      );
      expect(
        find.text(
          'This offline U.S. RxNorm match is an identity suggestion only. '
          'It may be a constituent rather than the medication\'s active '
          'ingredient. Verify the package label, then check the ingredient '
          'name and enter your actual dose; it is not a dose, schedule, or '
          'safety result.',
        ),
        findsOneWidget,
      );

      await _completeRequiredMedicationDetails(tester);
      expect(_saveButton(tester).onPressed, isNull);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.textContaining(
            'may be a constituent rather than the medication',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(
            FilledButton,
            'Confirm RxNorm identity ingredient',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final save = _saveButton(tester).onPressed;
      expect(save, isNotNull);
      save!();
      await tester.pump();
      preview.complete(const []);
      await tester.pumpAndSettle();

      final ingredient = controller.savedMedication!.ingredients.single;
      expect(ingredient.name, 'abacavir');
      expect(ingredient.amount, 1);
      expect(ingredient.unit, 'mg');
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
    },
  );

  testWidgets(
    'does not automatically resolve fuzzy text into a safety identity',
    (tester) async {
      final queries = <String>[];
      await tester.pumpWidget(
        _dialog(
          localSearch: (query, {int limit = 12}) async {
            queries.add(query);
            return [
              const SubstanceSearchResult(
                id: 'sertraline',
                canonicalName: 'sertraline',
                matchedAlias: 'Sertraline-like herbal mix',
                classFlags: {'ssri'},
                atcCode: 'N06AB06',
                isCarePilotCurated: true,
              ),
            ];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'Sertraline-like herbal mix',
      );
      await tester.pumpAndSettle();

      expect(queries, ['Sertraline-like herbal mix']);
      expect(
        find.byKey(const Key('medication-local-candidate-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );
      expect(find.text('CarePilot catalog match: sertraline'), findsNothing);

      final unresolvedButton = find.byKey(
        const Key('medication-add-unresolved'),
      );
      await tester.ensureVisible(unresolvedButton);
      await tester.tap(unresolvedButton);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(
            FilledButton,
            'Add as unresolved ingredient',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unresolved — not safety-checked'), findsOneWidget);
      expect(find.text('CarePilot catalog match: sertraline'), findsNothing);
    },
  );

  testWidgets(
    'an explicitly unresolved curated alias stays manual until locally resolved',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>()..complete(const []);
      final controller = _MedicationSaveController(preview);
      await tester.pumpWidget(
        _dialog(
          controller: controller,
          localSearch: (_, {int limit = 12}) async => const [],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'sertraline',
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-add-unresolved')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(
            FilledButton,
            'Add as unresolved ingredient',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _completeRequiredMedicationDetails(tester);
      expect(
        find.byKey(const Key('medication-resolve-trusted-local-0')),
        findsOneWidget,
      );

      _saveButton(tester).onPressed!();
      await tester.pumpAndSettle();

      final ingredient = _validatedSingleIngredient(
        controller.savedMedication!,
      );
      expect(ingredient.name, 'sertraline');
      expect(ingredient.requiresManualIdentityReview, isTrue);
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
    },
  );

  testWidgets(
    'an edited curated candidate stays manual until locally resolved',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>()..complete(const []);
      final controller = _MedicationSaveController(preview);
      const magnesium = SubstanceSearchResult(
        id: 'magnesium',
        canonicalName: 'magnesium',
        matchedAlias: 'magnesium',
        classFlags: {'mineral'},
        isCarePilotCurated: true,
      );
      await tester.pumpWidget(
        _dialog(
          controller: controller,
          localSearch: (_, {int limit = 12}) async => [magnesium],
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'ma',
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-local-candidate-0')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('medication-ingredient-name-0')),
        'sertraline',
      );

      await _completeRequiredMedicationDetails(tester);
      await _confirmUnresolvedIngredient(tester);
      expect(
        find.byKey(const Key('medication-resolve-trusted-local-0')),
        findsOneWidget,
      );

      _saveButton(tester).onPressed!();
      await tester.pumpAndSettle();

      final ingredient = _validatedSingleIngredient(
        controller.savedMedication!,
      );
      expect(ingredient.name, 'sertraline');
      expect(ingredient.requiresManualIdentityReview, isTrue);
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
    },
  );

  testWidgets('an uncurated local candidate cannot regain a curated identity', (
    tester,
  ) async {
    await _useTallSurface(tester);
    final preview = Completer<List<SafetyAssessment>>()..complete(const []);
    final controller = _MedicationSaveController(preview);
    const uncuratedSertraline = SubstanceSearchResult(
      id: 'unreviewed-sertraline',
      canonicalName: 'sertraline',
      matchedAlias: 'sertraline',
      classFlags: <String>{},
    );
    await tester.pumpWidget(
      _dialog(
        controller: controller,
        localSearch: (_, {int limit = 12}) async => [uncuratedSertraline],
      ),
    );

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-search')),
      'se',
    );
    await tester.pumpAndSettle();
    await _tapWhenVisible(
      tester,
      find.byKey(const Key('medication-local-candidate-0')),
    );
    await tester.pumpAndSettle();

    await _completeRequiredMedicationDetails(tester);
    await _confirmUnresolvedIngredient(tester);
    expect(
      find.byKey(const Key('medication-resolve-trusted-local-0')),
      findsOneWidget,
    );

    _saveButton(tester).onPressed!();
    await tester.pumpAndSettle();

    final ingredient = _validatedSingleIngredient(controller.savedMedication!);
    expect(ingredient.name, 'sertraline');
    expect(ingredient.requiresManualIdentityReview, isTrue);
    expect(ingredient.canonicalId, isNull);
    expect(ingredient.canonicalName, isNull);
    expect(ingredient.atcCode, isNull);
    expect(ingredient.classFlags, isEmpty);
  });

  testWidgets('editing a local candidate needs a new unresolved confirmation', (
    tester,
  ) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(
      _dialog(localSearch: (query, {int limit = 12}) async => [sertraline]),
    );

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-search')),
      'se',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('medication-local-candidate-0')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('medication-ingredient-name-0')),
      'Edited ingredient',
    );
    await tester.enterText(
      find.byKey(const Key('medication-ingredient-amount-0')),
      '1',
    );
    await _tapWhenVisible(
      tester,
      find.byKey(const Key('medication-ingredient-unit-0')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('mg').last);
    await tester.pumpAndSettle();

    final confirm = find.byKey(
      const Key('medication-confirm-edited-unresolved-0'),
    );
    expect(confirm, findsOneWidget);
    expect(
      find.text(
        'Enter a positive amount and select a unit for every ingredient.',
      ),
      findsOneWidget,
    );

    await _tapWhenVisible(tester, confirm);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('The edited candidate is now unresolved.'),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.widgetWithText(
          FilledButton,
          'Confirm edited unresolved ingredient',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(confirm, findsNothing);
    expect(
      find.text(
        'Enter a positive amount and select a unit for every ingredient.',
      ),
      findsNothing,
    );
  });

  testWidgets(
    'editing a supplement plan pre-fills the documented data and preserves its identity',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      final original = Medication(
        id: 'existing-plan',
        name: 'Evening magnesium',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 21,
        scheduleMinute: 30,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 12, 1, 9),
        dosageForm: 'tablet',
        prescriber: 'Dr Example',
        reason: 'Documented reason',
        startDate: DateTime(2026, 1, 2),
        endDate: DateTime(2026, 12, 31),
        foodRequirement: MedicationFoodRequirement.withFood,
      );

      await tester.pumpWidget(
        _dialog(initialMedication: original, controller: controller),
      );

      expect(find.text('Edit medication plan'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Evening magnesium',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        '50.0',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        'mg',
      );
      await _expandPlanDetails(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-dosage-form')))
            .controller!
            .text,
        'tablet',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-prescriber')))
            .controller!
            .text,
        'Dr Example',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-reason')))
            .controller!
            .text,
        'Documented reason',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<MedicationFoodRequirement>>(
              find.byType(DropdownButtonFormField<MedicationFoodRequirement>),
            )
            .initialValue,
        MedicationFoodRequirement.withFood,
      );
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(find.textContaining('Daily at'), findsOneWidget);
      expect(
        find.textContaining('next 30 reminder times within device limits'),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNotNull);

      _saveButton(tester).onPressed!();
      await tester.pump();
      preview.complete(const []);
      await tester.pumpAndSettle();

      final saved = controller.savedMedication!;
      expect(saved.id, original.id);
      expect(saved.createdAt, original.createdAt);
      expect(saved.name, original.name);
      expect(saved.scheduleHour, original.scheduleHour);
      expect(saved.scheduleMinute, original.scheduleMinute);
      expect(saved.isSupplement, isTrue);
      expect(saved.ingredients.single.name, 'magnesium');
      expect(saved.ingredients.single.amount, 50);
      expect(saved.ingredients.single.unit, 'mg');
      expect(saved.dosageForm, original.dosageForm);
      expect(saved.prescriber, original.prescriber);
      expect(saved.reason, original.reason);
      expect(saved.startDate, original.startDate);
      expect(saved.endDate, original.endDate);
      expect(saved.foodRequirement, original.foodRequirement);
    },
  );

  testWidgets(
    'editing retains every documented daily time and its stable slot identity',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      final original = Medication(
        id: 'twice-daily-plan',
        name: 'Twice daily supplement',
        ingredients: const [
          MedicationIngredient(name: 'magnesium', amount: 50, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
        ],
        isSupplement: true,
        createdAt: DateTime.utc(2025, 12, 1, 9),
        foodRequirement: MedicationFoodRequirement.withFood,
      );

      await tester.pumpWidget(
        _dialog(initialMedication: original, controller: controller),
      );

      expect(
        find.byKey(const Key('medication-schedule-time-morning')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('medication-schedule-time-evening')),
        findsOneWidget,
      );
      expect(find.text('Daily at 8:00 AM'), findsOneWidget);
      expect(find.text('Daily at 8:30 PM'), findsOneWidget);

      _saveButton(tester).onPressed!();
      await tester.pump();
      preview.complete(const []);
      await tester.pumpAndSettle();

      expect(
        controller.savedMedication!.dailyScheduleSlots.map(
          (slot) => (slot.id, slot.hour, slot.minute),
        ),
        orderedEquals([('morning', 8, 0), ('evening', 20, 30)]),
      );
      expect(controller.savedMedication!.scheduleHour, 8);
      expect(controller.savedMedication!.scheduleMinute, 0);
    },
  );

  testWidgets('does not add a duplicate documented daily time', (tester) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(_dialog());

    // The generated slot ID is intentionally opaque; locate its one time
    // button through the visible initial prompt instead.
    await _tapWhenVisible(
      tester,
      find.widgetWithText(OutlinedButton, 'Choose documented daily time'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();

    await _tapWhenVisible(
      tester,
      find.byKey(const Key('medication-add-daily-time')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();

    expect(
      find.text('Each documented daily time must be different.'),
      findsOneWidget,
    );
    expect(find.text('Daily at 8:00 AM'), findsOneWidget);
    expect(find.byIcon(Icons.remove_circle_outline), findsNothing);
  });

  testWidgets('closing an edit leaves the existing plan untouched', (
    tester,
  ) async {
    final preview = Completer<List<SafetyAssessment>>();
    final controller = _MedicationSaveController(preview);
    final original = Medication(
      id: 'existing-plan',
      name: 'Existing plan',
      ingredients: const [
        MedicationIngredient(name: 'sertraline', amount: 50, unit: 'mg'),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime.utc(2025, 12, 1),
      foodRequirement: MedicationFoodRequirement.unknown,
    );
    await tester.pumpWidget(
      _dialog(initialMedication: original, controller: controller),
    );

    await tester.enterText(
      find.byKey(const Key('medication-product-name')),
      'Changed only in the form',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(controller.previewCalls, 0);
    expect(controller.saveCalls, 0);
    expect(controller.savedMedication, isNull);
  });

  testWidgets(
    'editing a restored compatibility unit keeps it visible until replaced',
    (tester) async {
      await _useTallSurface(tester);
      const legacyUnit = 'custom serving unit';
      final original = Medication(
        id: 'legacy-plan',
        name: 'Legacy plan',
        ingredients: const [
          MedicationIngredient(
            name: 'Legacy blend',
            amount: 1,
            unit: legacyUnit,
            isCompatibilityUnresolved: true,
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 12, 1),
        foodRequirement: MedicationFoodRequirement.unknown,
      );

      await tester.pumpWidget(_dialog(initialMedication: original));

      final unitField = tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const Key('medication-ingredient-unit-0')),
      );
      expect(unitField.initialValue, legacyUnit);
      final dropdown = tester.widget<DropdownButton<String>>(
        find.descendant(
          of: find.byKey(const Key('medication-ingredient-unit-0')),
          matching: find.byWidgetPredicate(
            (widget) => widget is DropdownButton<String>,
          ),
        ),
      );
      expect(dropdown.items!.map((item) => item.value), contains(legacyUnit));
      expect(
        dropdown.items!.where((item) => item.value == 'mg').single.enabled,
        isTrue,
      );
      expect(_saveButton(tester).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-amount-0')),
        '2',
      );
      await tester.pump();

      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        legacyUnit,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-ingredient-unit-0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('mg').last);
      await tester.pumpAndSettle();

      expect(_saveButton(tester).onPressed, isNotNull);
      final strictDropdown = tester.widget<DropdownButton<String>>(
        find.descendant(
          of: find.byKey(const Key('medication-ingredient-unit-0')),
          matching: find.byWidgetPredicate(
            (widget) => widget is DropdownButton<String>,
          ),
        ),
      );
      expect(
        strictDropdown.items!.any((item) => item.value == legacyUnit),
        isFalse,
      );
    },
  );

  testWidgets(
    'editing retains an unresolved ingredient until its raw name changes',
    (tester) async {
      await _useTallSurface(tester);
      final original = Medication(
        id: 'unresolved-plan',
        name: 'Herbal blend',
        ingredients: const [
          MedicationIngredient(
            name: 'My herbal blend',
            amount: 1,
            unit: 'capsule',
          ),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 12, 1),
        foodRequirement: MedicationFoodRequirement.unknown,
      );
      await tester.pumpWidget(_dialog(initialMedication: original));

      expect(find.text('Unresolved — not safety-checked'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsNothing,
      );
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-name-0')),
        'Changed herbal blend',
      );
      await tester.pump();

      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );
      expect(_saveButton(tester).onPressed, isNull);
    },
  );

  testWidgets('debounces local search to the latest query', (tester) async {
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        localSearch: (query, {int limit = 12}) async {
          queries.add(query);
          return const [];
        },
      ),
    );

    final search = find.byKey(const Key('medication-ingredient-search'));
    await tester.enterText(search, 'se');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(search, 'ma');
    await tester.pump(const Duration(milliseconds: 199));

    expect(queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(queries, ['ma']);
  });

  testWidgets('waits for two characters and ignores stale capped results', (
    tester,
  ) async {
    final first = Completer<List<SubstanceSearchResult>>();
    final second = Completer<List<SubstanceSearchResult>>();
    final queries = <String>[];
    await tester.pumpWidget(
      _dialog(
        localSearch: (query, {int limit = 12}) {
          queries.add(query);
          return queries.length == 1 ? first.future : second.future;
        },
      ),
    );

    final search = find.byKey(const Key('medication-ingredient-search'));
    await tester.enterText(search, 's');
    await tester.pump();
    expect(queries, isEmpty);

    await tester.enterText(search, 'se');
    await tester.pump(const Duration(milliseconds: 200));
    expect(queries, ['se']);
    await tester.enterText(search, 'ma');
    await tester.pump(const Duration(milliseconds: 200));

    second.complete([
      for (var index = 0; index < 13; index++) _result('magnesium-$index'),
    ]);
    await tester.pumpAndSettle();
    first.complete([sertraline]);
    await tester.pumpAndSettle();

    expect(queries, ['se', 'ma']);
    expect(
      find.byKey(const Key('medication-local-candidate-11')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('medication-local-candidate-12')),
      findsNothing,
    );
    expect(find.text('sertraline'), findsNothing);
  });

  testWidgets('adding an ingredient invalidates a pending local search', (
    tester,
  ) async {
    final pending = Completer<List<SubstanceSearchResult>>();
    await tester.pumpWidget(
      _dialog(localSearch: (_, {int limit = 12}) => pending.future),
    );

    final search = find.byKey(const Key('medication-ingredient-search'));
    await tester.enterText(search, 'My herbal blend');
    await tester.pump(const Duration(milliseconds: 200));

    final addUnresolved = find.byKey(const Key('medication-add-unresolved'));
    await tester.ensureVisible(addUnresolved);
    await tester.tap(addUnresolved);
    await _pumpForDialog(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.widgetWithText(
          FilledButton,
          'Add as unresolved ingredient',
        ),
      ),
    );
    await _pumpForDialog(tester);

    expect(
      find.byKey(const ValueKey('medication-ingredient-0')),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    pending.complete([sertraline]);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('medication-local-candidate-0')), findsNothing);
    expect(
      find.byKey(const ValueKey('medication-ingredient-0')),
      findsOneWidget,
    );
  });

  testWidgets('saving locks the form and starts one safety preview only', (
    tester,
  ) async {
    await _useTallSurface(tester);
    final preview = Completer<List<SafetyAssessment>>();
    final controller = _MedicationSaveController(preview);
    await tester.pumpWidget(
      _dialog(
        controller: controller,
        localSearch: (query, {int limit = 12}) async => [sertraline],
      ),
    );
    await _completeRequiredMedicationFields(tester);

    final save = _saveButton(tester).onPressed;
    expect(save, isNotNull);
    save!();
    save();
    await tester.pump();

    expect(controller.previewCalls, 1);
    expect(controller.saveCalls, 0);
    expect(
      tester
          .widget<IgnorePointer>(find.byKey(const Key('medication-form-lock')))
          .ignoring,
      isTrue,
    );
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);

    preview.complete(const []);
    await tester.pumpAndSettle();
    expect(controller.saveCalls, 1);
  });

  testWidgets(
    'RxNorm never runs while typing and a dismissed consent sends no request',
    (tester) async {
      await _useTallSurface(tester);
      var controllerCalls = 0;
      var consentWrites = 0;
      await tester.pumpWidget(
        _dialog(
          rxNormSearch: (query) async {
            controllerCalls++;
            throw const ExternalCatalogConsentRequired(
              ExternalCatalogProvider.rxNormIdentity,
            );
          },
          setRxNormEnabled: (enabled) async => consentWrites++,
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'sertraline',
      );
      await tester.pumpAndSettle();

      expect(controllerCalls, 0);
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-search')),
      );
      await _pumpForDialog(tester);
      expect(controllerCalls, 1);
      expect(find.text('Enable RxNorm identity lookup?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(TextButton, 'Cancel'),
        ),
      );
      await tester.pumpAndSettle();

      expect(controllerCalls, 1);
      expect(consentWrites, 0);
      expect(
        find.byKey(const Key('medication-rxnorm-candidate-0')),
        findsNothing,
      );
      expect(
        find.text(
          'RxNorm returned no identity suggestions for the typed term. '
          'Nothing was saved; check the current package label.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'an exact remote Sertraline name remains untrusted after generic confirmation',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>()..complete(const []);
      final controller = _MedicationSaveController(preview);
      var enabled = false;
      var calls = 0;
      await tester.pumpWidget(
        _dialog(
          controller: controller,
          rxNormSearch: (query) async {
            calls++;
            if (!enabled) {
              throw const ExternalCatalogConsentRequired(
                ExternalCatalogProvider.rxNormIdentity,
              );
            }
            return const [
              RxNormIdentityCandidate(
                rxcui: '1049630',
                displayName: 'Sertraline',
                matchKind: RxNormMatchKind.exactOrNormalized,
              ),
            ];
          },
          setRxNormEnabled: (value) async => enabled = value,
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'sertraline',
      );
      await tester.pumpAndSettle();
      expect(calls, 0);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-search')),
      );
      await _pumpForDialog(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(FilledButton, 'Enable RxNorm lookup'),
        ),
      );
      await tester.pumpAndSettle();

      expect(enabled, isTrue);
      expect(calls, 2);
      expect(
        find.byKey(const Key('medication-rxnorm-candidate-0')),
        findsOneWidget,
      );
      expect(find.text('1049630'), findsNothing);

      await tester.tap(find.byKey(const Key('medication-rxnorm-candidate-0')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Sertraline',
      );
      expect(find.text('Choose documented daily time'), findsOneWidget);
      expect(
        find.text('Select the note from your leaflet or existing plan.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );

      await _completeRequiredMedicationDetails(tester);
      expect(_saveButton(tester).onPressed, isNull);

      await _confirmUnresolvedIngredient(tester);
      expect(_saveButton(tester).onPressed, isNotNull);
      expect(
        find.byKey(const Key('medication-resolve-trusted-local-0')),
        findsOneWidget,
      );

      final save = _saveButton(tester).onPressed;
      expect(save, isNotNull);
      save!();
      await tester.pumpAndSettle();

      expect(controller.previewCalls, 1);
      expect(controller.saveCalls, 1);
      final ingredient = _validatedSingleIngredient(
        controller.savedMedication!,
      );
      expect(ingredient.name, 'Sertraline');
      expect(ingredient.requiresManualIdentityReview, isTrue);
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
    },
  );

  testWidgets(
    'DSLD is supplement-only and needs a second confirmation for label detail',
    (tester) async {
      await _useTallSurface(tester);
      var searchCalls = 0;
      var detailCalls = 0;
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          localSearch: (query, {int limit = 12}) async => const [],
          dsldSearch: (query) async {
            searchCalls++;
            return const [
              DsldLabelSearchCandidate(
                labelId: '1234',
                productName: 'Magnesium Complex',
                brandName: 'Example Brand',
              ),
            ];
          },
          dsldLabelLookup: (labelId) async {
            detailCalls++;
            return DsldSupplementLabel(
              labelId: labelId,
              productName: 'Magnesium Complex',
              brandName: 'Example Brand',
              marketStatus: DsldMarketStatus.onMarket,
              entryDate: DateTime.utc(2025, 1, 2),
              ingredients: const [
                DsldDeclaredIngredient(
                  name: 'Magnesium citrate',
                  declaredPerServingAmounts: [
                    DsldDeclaredAmount(amount: 250, unit: 'mg'),
                  ],
                ),
              ],
            );
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'magnesium',
      );
      await tester.pumpAndSettle();
      expect(searchCalls, 0);
      expect(find.byKey(const Key('medication-dsld-search')), findsOneWidget);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-search')),
      );
      await tester.pumpAndSettle();
      expect(searchCalls, 1);
      expect(detailCalls, 0);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-candidate-0')),
      );
      tester
          .widget<ListTile>(
            find.byKey(const Key('medication-dsld-candidate-0')),
          )
          .onTap!();
      await tester.pumpAndSettle();
      expect(find.text('Retrieve this U.S. label?'), findsOneWidget);
      expect(detailCalls, 0);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(TextButton, 'Cancel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(detailCalls, 0);

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-candidate-0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(FilledButton, 'Retrieve label details'),
        ),
      );
      await tester.pumpAndSettle();

      expect(detailCalls, 1);
      expect(
        find.text('Declared per serving (reference only): 250 mg'),
        findsOneWidget,
      );
      expect(
        find.textContaining('They are not your actual dose, schedule'),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('medication-dsld-add-Magnesium citrate')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      expect(find.text('Choose documented daily time'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );

      await _completeRequiredMedicationDetails(tester);
      expect(_saveButton(tester).onPressed, isNull);

      await _confirmUnresolvedIngredient(tester);
      expect(_saveButton(tester).onPressed, isNotNull);
    },
  );

  testWidgets(
    'copying DSLD label facts transfers names only and keeps safety identity manual',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          controller: controller,
          localSearch: (query, {int limit = 12}) async => const [],
          dsldSearch: (query) async => const [
            DsldLabelSearchCandidate(
              labelId: '1234',
              productName: 'Magnesium Complex',
              brandName: 'Example Brand',
            ),
          ],
          dsldLabelLookup: (labelId) async => DsldSupplementLabel(
            labelId: labelId,
            productName: 'Magnesium Complex',
            brandName: 'Example Brand',
            marketStatus: DsldMarketStatus.onMarket,
            entryDate: DateTime.utc(2025, 1, 2),
            ingredients: const [
              DsldDeclaredIngredient(
                name: 'Magnesium citrate',
                declaredPerServingAmounts: [
                  DsldDeclaredAmount(amount: 250, unit: 'mg'),
                ],
              ),
            ],
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'magnesium',
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-search')),
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-candidate-0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog).last,
          matching: find.widgetWithText(FilledButton, 'Retrieve label details'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('medication-dsld-copy-label-facts')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Declared amounts, units, schedule, and safety'),
        findsOneWidget,
      );
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-copy-label-facts')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Magnesium Complex',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-name-0')),
            )
            .controller!
            .text,
        'Magnesium citrate',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(find.text('Choose documented daily time'), findsOneWidget);
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('medication-resolve-trusted-local-0')),
        findsOneWidget,
      );

      await _completeRequiredMedicationDetails(tester, productName: null);
      expect(_saveButton(tester).onPressed, isNull);
      await _confirmUnresolvedIngredient(tester);
      final save = _saveButton(tester).onPressed;
      expect(save, isNotNull);
      save!();
      await tester.pump();
      preview.complete(const []);
      await tester.pumpAndSettle();

      final ingredient = controller.savedMedication!.ingredients.single;
      expect(ingredient.name, 'Magnesium citrate');
      expect(ingredient.amount, 1);
      expect(ingredient.unit, 'mg');
      expect(ingredient.requiresManualIdentityReview, isTrue);
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.classFlags, isEmpty);
    },
  );

  testWidgets(
    'RxNorm close-name fallback is explicit, filtered, and stays unresolved',
    (tester) async {
      await _useTallSurface(tester);
      final preview = Completer<List<SafetyAssessment>>();
      final controller = _MedicationSaveController(preview);
      var exactCalls = 0;
      var approximateCalls = 0;
      await tester.pumpWidget(
        _dialog(
          controller: controller,
          rxNormSearch: (query) async {
            exactCalls++;
            return const [];
          },
          rxNormApproximateSearch: (query) async {
            approximateCalls++;
            return const [
              RxNormIdentityCandidate(
                rxcui: '1049630',
                displayName: 'Exact result must not appear here',
                matchKind: RxNormMatchKind.exactOrNormalized,
              ),
              RxNormIdentityCandidate(
                rxcui: '36567',
                displayName: 'Near-term raw ingredient',
                matchKind: RxNormMatchKind.approximate,
              ),
            ];
          },
        ),
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'near term',
      );
      await tester.pumpAndSettle();

      expect(exactCalls, 0);
      expect(approximateCalls, 0);
      expect(
        find.byKey(const Key('medication-rxnorm-approximate-search')),
        findsNothing,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-search')),
      );
      await tester.pumpAndSettle();

      expect(exactCalls, 1);
      expect(approximateCalls, 0);
      expect(
        find.byKey(const Key('medication-rxnorm-approximate-search')),
        findsOneWidget,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-approximate-search')),
      );
      await tester.pumpAndSettle();

      expect(approximateCalls, 1);
      expect(
        find.text('Approximate RxNorm suggestions (U.S.)'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Approximate match — review manually; no dose, schedule, or safety result.',
        ),
        findsOneWidget,
      );
      expect(find.text('Exact result must not appear here'), findsNothing);
      expect(
        find.byKey(const Key('medication-rxnorm-candidate-0')),
        findsNothing,
      );
      final approximateCandidate = find.byKey(
        const Key('medication-rxnorm-approximate-candidate-0'),
      );
      expect(approximateCandidate, findsOneWidget);

      await tester.tap(approximateCandidate);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('medication-ingredient-amount-0')),
            )
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('medication-ingredient-unit-0')),
            )
            .initialValue,
        isNull,
      );
      expect(
        find.byKey(const Key('medication-confirm-edited-unresolved-0')),
        findsOneWidget,
      );

      await _completeRequiredMedicationDetails(tester);
      expect(_saveButton(tester).onPressed, isNull);
      await _confirmUnresolvedIngredient(tester);
      final save = _saveButton(tester).onPressed;
      expect(save, isNotNull);
      save!();
      await tester.pump();
      preview.complete(const []);
      await tester.pumpAndSettle();

      final ingredient = controller.savedMedication!.ingredients.single;
      expect(ingredient.name, 'Near-term raw ingredient');
      expect(ingredient.canonicalId, isNull);
      expect(ingredient.canonicalName, isNull);
      expect(ingredient.atcCode, isNull);
      expect(ingredient.classFlags, isEmpty);
      expect(ingredient.requiresManualIdentityReview, isTrue);
    },
  );

  testWidgets('drops a stale RxNorm result after the query changes', (
    tester,
  ) async {
    await _useTallSurface(tester);
    final pending = Completer<List<RxNormIdentityCandidate>>();
    var calls = 0;
    await tester.pumpWidget(
      _dialog(
        rxNormSearch: (query) {
          calls++;
          return pending.future;
        },
      ),
    );

    final search = find.byKey(const Key('medication-ingredient-search'));
    await tester.enterText(search, 'sertraline');
    await tester.pumpAndSettle();
    await _tapWhenVisible(
      tester,
      find.byKey(const Key('medication-rxnorm-search')),
    );
    await tester.pump();
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const Key('medication-rxnorm-search')),
          )
          .onPressed,
      isNull,
    );
    expect(calls, 1);

    await tester.enterText(search, 'magnesium');
    await tester.pump();
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const Key('medication-rxnorm-search')),
          )
          .onPressed,
      isNull,
    );
    expect(calls, 1);
    pending.complete(const [
      RxNormIdentityCandidate(
        rxcui: '1049630',
        displayName: 'Sertraline 50 MG Oral Tablet',
        matchKind: RxNormMatchKind.exactOrNormalized,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('medication-rxnorm-candidate-0')),
      findsNothing,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const Key('medication-rxnorm-search')),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'drops a stale RxNorm close-name fallback after the query changes',
    (tester) async {
      await _useTallSurface(tester);
      final pending = Completer<List<RxNormIdentityCandidate>>();
      await tester.pumpWidget(
        _dialog(
          rxNormSearch: (query) async => const [],
          rxNormApproximateSearch: (query) => pending.future,
        ),
      );

      final search = find.byKey(const Key('medication-ingredient-search'));
      await tester.enterText(search, 'sertralne');
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-search')),
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-approximate-search')),
      );
      await tester.pump();

      await tester.enterText(search, 'magnesium');
      await tester.pump();
      pending.complete(const [
        RxNormIdentityCandidate(
          rxcui: '36567',
          displayName: 'Near-term raw ingredient',
          matchKind: RxNormMatchKind.approximate,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('medication-rxnorm-approximate-candidate-0')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('medication-rxnorm-approximate-search')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'explains completed local and RxNorm empty results without changing the draft',
    (tester) async {
      await _useTallSurface(tester);
      var rxNormCalls = 0;
      await tester.pumpWidget(
        _dialog(
          localSearch: (_, {int limit = 12}) async => const [],
          rxNormSearch: (_) async {
            rxNormCalls++;
            return const [];
          },
        ),
      );

      final productField = tester.widget<TextField>(
        find.byKey(const Key('medication-product-name')),
      );
      expect(productField.decoration?.helperText, isNull);
      expect(productField.decoration?.counterText, isEmpty);
      await tester.enterText(
        find.byKey(const Key('medication-product-name')),
        'Unknown product',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No on-device ingredient identity match for this product name. '
          'Your product name stays unchanged; check the current package label '
          'before adding an ingredient.',
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('medication-ingredient-search')),
        'unknown ingredient',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No on-device identity match. Check the current package label, '
          'search online only if you choose to, or add a clearly marked '
          'unresolved ingredient.',
        ),
        findsOneWidget,
      );

      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-search')),
      );
      await tester.pumpAndSettle();

      expect(rxNormCalls, 1);
      expect(
        find.text(
          'RxNorm returned no identity suggestions for the typed term. '
          'Nothing was saved; check the current package label.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('medication-product-name')))
            .controller!
            .text,
        'Unknown product',
      );
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'explains empty close-name and supplement-label searches only after explicit actions',
    (tester) async {
      await _useTallSurface(tester);
      var exactCalls = 0;
      var approximateCalls = 0;
      var dsldCalls = 0;
      await tester.pumpWidget(
        _dialog(
          initialSupplement: true,
          localSearch: (_, {int limit = 12}) async => const [],
          rxNormSearch: (_) async {
            exactCalls++;
            return const [];
          },
          rxNormApproximateSearch: (_) async {
            approximateCalls++;
            return const [];
          },
          dsldSearch: (_) async {
            dsldCalls++;
            return const [];
          },
        ),
      );

      final ingredientSearch = find.byKey(
        const Key('medication-ingredient-search'),
      );
      await tester.enterText(ingredientSearch, 'x');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Online identity or supplement-label lookup needs a safe '
          '2–120-character term. Your text remains local.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('medication-dsld-search')), findsNothing);
      expect(exactCalls, 0);
      expect(approximateCalls, 0);
      expect(dsldCalls, 0);

      await tester.enterText(ingredientSearch, 'unknown supplement');
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-search')),
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-rxnorm-approximate-search')),
      );
      await tester.pumpAndSettle();
      await _tapWhenVisible(
        tester,
        find.byKey(const Key('medication-dsld-search')),
      );
      await tester.pumpAndSettle();

      expect(exactCalls, 1);
      expect(approximateCalls, 1);
      expect(dsldCalls, 1);
      expect(
        find.text(
          'RxNorm returned no close-name suggestions for the typed term. '
          'Nothing was saved; check the spelling and current package label.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'No U.S. supplement-label candidates were returned for the typed '
          'term. Nothing was saved; check the current package label.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('medication-ingredient-0')),
        findsNothing,
      );
    },
  );
}

Future<void> _completeRequiredMedicationFields(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'Test medication');
  await tester.enterText(
    find.byKey(const Key('medication-ingredient-search')),
    'se',
  );
  await tester.pumpAndSettle();
  await _tapWhenVisible(
    tester,
    find.byKey(const Key('medication-local-candidate-0')),
  );
  await tester.pumpAndSettle();

  await _completeRequiredMedicationDetails(tester, productName: null);
}

Future<void> _completeRequiredMedicationDetails(
  WidgetTester tester, {
  String? productName = 'Test medication',
}) async {
  if (productName != null) {
    await tester.enterText(find.byType(TextField).first, productName);
  }
  await tester.enterText(
    find.byKey(const Key('medication-ingredient-amount-0')),
    '1',
  );
  await _tapWhenVisible(
    tester,
    find.byKey(const Key('medication-ingredient-unit-0')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('mg').last);
  await tester.pumpAndSettle();

  final foodRequirement = find.byType(
    DropdownButtonFormField<MedicationFoodRequirement>,
  );
  await _tapWhenVisible(tester, foodRequirement);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Not specified').last);
  await tester.pumpAndSettle();

  await _tapWhenVisible(
    tester,
    find.widgetWithText(OutlinedButton, 'Choose documented daily time'),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK').last);
  await tester.pumpAndSettle();
}

Future<void> _confirmUnresolvedIngredient(WidgetTester tester) async {
  await _tapWhenVisible(
    tester,
    find.byKey(const Key('medication-confirm-edited-unresolved-0')),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog).last,
      matching: find.widgetWithText(
        FilledButton,
        'Confirm edited unresolved ingredient',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

MedicationIngredient _validatedSingleIngredient(Medication medication) {
  final result = const MedicationEntryValidator().validate(medication);
  expect(result, isA<ValidMedicationEntry>());
  return result.normalizedMedicationOrNull!.ingredients.single;
}

Widget _dialog({
  Medication? initialMedication,
  Medication? draftFromMedication,
  bool initialSupplement = false,
  LocalSubstanceSearch? localSearch,
  List<String> documentedIngredientNames = const [],
  List<String> documentedSupplementProductNames = const [],
  PersonalMedicationNameSearch? personalMedicationNameSearch,
  RxNormIdentitySearch? rxNormSearch,
  RxNormIdentitySearch? rxNormApproximateSearch,
  DsldSupplementLabelSearch? dsldSearch,
  DsldSupplementLabelDetailLookup? dsldLabelLookup,
  ProductBarcodeScan? barcodeScan,
  RxNormBarcodeLookup? rxNormBarcodeLookup,
  DsldBarcodeLookup? dsldBarcodeLookup,
  ExternalCatalogConsentSetter? setRxNormEnabled,
  ExternalCatalogConsentSetter? setDsldEnabled,
  CarePilotController? controller,
}) => ProviderScope(
  overrides: [
    if (controller != null)
      carePilotControllerProvider.overrideWith(() => controller),
  ],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: AddMedicationDialog(
        initialMedication: initialMedication,
        draftFromMedication: draftFromMedication,
        initialSupplement: initialSupplement,
        localSubstanceSearch: localSearch,
        personalMedicationNameSearch:
            personalMedicationNameSearch ??
            _documentedNameSearch(
              ingredientNames: documentedIngredientNames,
              supplementProductNames: documentedSupplementProductNames,
            ),
        rxNormIdentitySearch: rxNormSearch,
        rxNormApproximateIdentitySearch: rxNormApproximateSearch,
        dsldSupplementLabelSearch: dsldSearch,
        dsldSupplementLabelDetailLookup: dsldLabelLookup,
        productBarcodeScan: barcodeScan,
        rxNormBarcodeLookup: rxNormBarcodeLookup,
        dsldBarcodeLookup: dsldBarcodeLookup,
        setRxNormLookupEnabled: setRxNormEnabled,
        setDsldSupplementLookupEnabled: setDsldEnabled,
      ),
    ),
  ),
);

PersonalMedicationNameSearch? _documentedNameSearch({
  required List<String> ingredientNames,
  required List<String> supplementProductNames,
}) {
  if (ingredientNames.isEmpty && supplementProductNames.isEmpty) return null;
  return (
    String query, {
    required PersonalMedicationSearchKind kind,
    int limit = 6,
  }) async {
    final normalizedQuery = query.trim().toLowerCase();
    final names = kind == PersonalMedicationSearchKind.ingredient
        ? ingredientNames
        : supplementProductNames;
    return [
      for (final name in names)
        if (_matchesPersonalNameQuery(name, normalizedQuery)) name,
    ].take(limit).toList(growable: false);
  };
}

bool _matchesPersonalNameQuery(String value, String normalizedQuery) {
  final normalizedName = value.trim().toLowerCase();
  return normalizedName == normalizedQuery ||
      normalizedName.startsWith(normalizedQuery) ||
      normalizedName
          .split(RegExp(r'\s+'))
          .any((token) => token.startsWith(normalizedQuery));
}

FilledButton _saveButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(const Key('medication-save')));

Future<void> _expandPlanDetails(WidgetTester tester) async {
  await _tapWhenVisible(tester, find.byKey(const Key('medication-details')));
  await tester.pumpAndSettle();
}

Future<void> _tapWhenVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

Future<void> _useTallSurface(WidgetTester tester) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(const Size(800, 1200));
}

Future<void> _pumpForDialog(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

class _MedicationSaveController extends CarePilotController {
  _MedicationSaveController(this._preview);

  final Completer<List<SafetyAssessment>> _preview;
  var previewCalls = 0;
  var saveCalls = 0;
  Medication? savedMedication;
  MedicationSaveIntent? savedIntent;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<List<SafetyAssessment>> previewMedicationSafety(
    Medication medication,
  ) {
    previewCalls++;
    return _preview.future;
  }

  @override
  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) async {
    saveCalls++;
    savedMedication = medication;
    savedIntent = intent;
  }
}

class _LocalCatalogSearchController extends CarePilotController {
  final queries = <String>[];
  final limits = <int>[];

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<List<SubstanceSearchResult>> searchSubstances(
    String query, {
    int limit = 12,
  }) async {
    queries.add(query);
    limits.add(limit);
    return const [
      SubstanceSearchResult(
        id: 'sertraline',
        canonicalName: 'sertraline',
        matchedAlias: 'Sertralin',
        classFlags: {'ssri'},
        atcCode: 'N06AB06',
        isCarePilotCurated: true,
      ),
    ];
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

SubstanceSearchResult _result(String suffix) => SubstanceSearchResult(
  id: suffix,
  canonicalName: suffix,
  matchedAlias: suffix,
  classFlags: const {},
);
