import 'package:carepilot/features/nutrition/data/open_food_facts_catalog.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_product_metadata.dart';
import 'package:carepilot/features/nutrition/presentation/manual_food_dialog.dart';
import 'package:carepilot/features/nutrition/presentation/reviewed_open_food_facts_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows remote barcode data in the reviewed local-save form', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) =>
                reviewedOpenFoodFactsBarcodeDialog(context, _candidate),
          ),
        ),
      ),
    );

    expect(find.byType(ManualFoodDialog), findsOneWidget);
    expect(find.text('Review online values with package'), findsOneWidget);
    expect(
      find.byKey(const Key('manual-food-source-disclosure')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const Key('manual-food-online-product-metadata'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const Key('manual-food-online-product-metadata-review'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
      reason: 'remote data cannot save until the visible reviews are confirmed',
    );
  });
}

final _candidate = OpenFoodFactsBarcodeCandidate(
  barcode: '4001234567891',
  name: 'Oat drink',
  energyKcal: 42,
  proteinG: 1,
  carbsG: 7,
  fatG: 1,
  fiberG: 1,
  servingSize: '250 ml',
  servingQuantity: 250,
  nutriScoreGrade: 'b',
  productMetadata: OpenFoodFactsProductMetadata.parse({
    'code': '4001234567891',
    'allergens_tags': ['en:milk'],
    'traces_tags': ['en:soy'],
    'ingredients_analysis_tags': ['en:vegan'],
    'categories_tags': ['en:plant-based-foods'],
  }, sourceGtin: '4001234567891')!,
);
