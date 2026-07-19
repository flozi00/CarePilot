import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/features/nutrition/presentation/barcode_scanner_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows an English conflict verdict from product data', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localized(
        ShoppingGuardVerdictCard(
          food: _food(allergenTags: const ['en:gluten']),
          profile: _glutenFreeProfile,
          onUseFood: () {},
          onSaveScan: (_) {},
          savingScan: false,
        ),
      ),
    );

    expect(find.text('Does not match your profile'), findsOneWidget);
    expect(
      find.text('A profile-relevant allergen was found in the product data.'),
      findsOneWidget,
    );
    expect(find.text('Save check locally'), findsOneWidget);
  });

  testWidgets('shows an English unclear verdict when allergen data is missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localized(
        ShoppingGuardVerdictCard(
          food: _food(allergenDataAvailable: false),
          profile: _glutenFreeProfile,
          onUseFood: () {},
          onSaveScan: (_) {},
          savingScan: false,
        ),
      ),
    );

    expect(find.text('Allergen details incomplete'), findsOneWidget);
    expect(
      find.text(
        'Usable allergen or trace details are missing for your profile. Check the manufacturer label.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('keeps shopping-history actions out of a meal logging result', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localized(
        ShoppingGuardVerdictCard(
          food: _food(allergenDataAvailable: false),
          profile: _glutenFreeProfile,
          onUseFood: () {},
          onSaveScan: (_) {},
          savingScan: false,
          showSafetyActions: false,
        ),
      ),
    );

    expect(find.text('Use product'), findsOneWidget);
    expect(find.text('Save check locally'), findsNothing);
    expect(find.text('Cross-check product and label'), findsNothing);
  });

  testWidgets('shows an English setup notice when no profile is available', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localized(
        ShoppingGuardVerdictCard(
          food: _food(),
          profile: null,
          onUseFood: () {},
          onSaveScan: (_) {},
          savingScan: false,
        ),
      ),
    );

    expect(find.text('No shopping profile set up'), findsOneWidget);
    expect(
      find.text(
        'Add allergies, intolerances, or a gluten-free dietary profile to receive a personal notice.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'offers product-and-label cross-check for every resolved verdict',
    (tester) async {
      var captureCalls = 0;
      await tester.pumpWidget(
        _localized(
          ShoppingGuardVerdictCard(
            food: _food(allergenDataAvailable: false),
            profile: _glutenFreeProfile,
            onUseFood: () {},
            onSaveScan: (_) {},
            onCaptureLabel: () => captureCalls++,
            savingScan: false,
          ),
        ),
      );

      final captureLabel = find.text('Cross-check product and label');
      expect(captureLabel, findsOneWidget);
      await tester.tap(captureLabel);
      expect(captureCalls, 1);

      await tester.pumpWidget(
        _localized(
          ShoppingGuardVerdictCard(
            food: _food(allergenTags: const ['en:gluten']),
            profile: _glutenFreeProfile,
            onUseFood: () {},
            onSaveScan: (_) {},
            onCaptureLabel: () => captureCalls++,
            savingScan: false,
          ),
        ),
      );

      expect(captureLabel, findsOneWidget);
      await tester.tap(captureLabel);
      expect(captureCalls, 2);
    },
  );

  testWidgets('shows English empty and stored local history states', (
    tester,
  ) async {
    await tester.pumpWidget(_localized(const ShoppingGuardHistoryEmpty()));

    expect(find.text('No checks saved yet'), findsOneWidget);
    expect(
      find.text(
        'A check is saved only when you tap “Save check locally” in the scanner. It does not create a diary entry and stays on this device until you delete it.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(
      _localized(
        ShoppingGuardHistoryCard(
          scan: ShoppingScan(
            id: 'scan-1',
            verdict: ShoppingVerdict.conflict,
            basis: ShoppingScanBasis.productData,
            scannedAt: DateTime.utc(2026, 7, 18, 10),
            productName: 'Oat bar',
            matchedTerms: const ['en:gluten'],
          ),
          onDelete: () {},
        ),
      ),
    );

    expect(find.text('Oat bar'), findsOneWidget);
    expect(
      find.textContaining('Did not match the profile at that time'),
      findsOneWidget,
    );
    expect(find.textContaining('Product data'), findsOneWidget);
    expect(find.text('Recognized notes: en:gluten'), findsOneWidget);
    expect(find.byTooltip('Delete check'), findsOneWidget);
  });

  testWidgets(
    'shows cross-checked source evidence without recomputing history',
    (tester) async {
      final scan = ShoppingScan.reviewedCrossCheckedProductAndLabel(
        id: 'cross-checked-scan',
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        product: _food(
          barcode: '4001234567890',
          allergenTags: const ['en:gluten'],
        ),
        profile: _glutenFreeProfile,
        barcode: '4001234567890',
        capturedLabelText: 'Ingredients: oats',
      );

      await tester.pumpWidget(
        _localized(ShoppingGuardHistoryCard(scan: scan, onDelete: () {})),
      );

      expect(
        find.textContaining('Unclear — check the label'),
        findsWidgets,
      );
      expect(
        find.textContaining('Product data + ingredient label'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Product data: Did not match the profile at that time',
        ),
        findsOneWidget,
      );
      expect(find.text('Product-data notes: en:gluten'), findsOneWidget);
      expect(
        find.text('Ingredient label: Unclear — check the label'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Label uncertainty: This text was not captured as one complete '
          'live scan. It cannot give an all-clear.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'explains a saved yellow result caused by an unsupported eating profile',
    (tester) async {
      final scan = ShoppingScan.reviewedProductData(
        id: 'unsupported-profile-history',
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        product: _food(barcode: '4001234567890'),
        profile: _unsupportedEatingProfile,
        barcode: '4001234567890',
      );

      await tester.pumpWidget(
        _localized(ShoppingGuardHistoryCard(scan: scan, onDelete: () {})),
      );

      expect(
        find.text(
          'CarePilot cannot check the saved dietary profile from the current '
          'local product or label data. The result remains unclear and does '
          'not confirm suitability.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('keeps the optional barcode lookup transparent while searching', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localized(
        Builder(
          builder: (context) =>
              Text(AppLocalizations.of(context)!.shoppingGuardSearchingProduct),
        ),
      ),
    );

    expect(
      find.text(
        'Checking the local catalog first. If there is no match, the barcode '
        'may be sent to Open Food Facts when online lookup is enabled…',
      ),
      findsOneWidget,
    );
  });
}

const _glutenFreeProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'Glutenfrei',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

const _unsupportedEatingProfile = UserProfile(
  id: 'unsupported-profile',
  goal: 'wellbeing',
  diet: 'Vegan',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

Food _food({
  List<String> allergenTags = const [],
  bool allergenDataAvailable = true,
  String? barcode,
}) => Food(
  id: 'food',
  name: 'Test food',
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: 'test',
  barcode: barcode,
  allergenTags: allergenTags,
  allergenDataAvailable: allergenDataAvailable,
);

Widget _localized(Widget child) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);
