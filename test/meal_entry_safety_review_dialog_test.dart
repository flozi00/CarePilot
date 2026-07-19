import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/presentation/add_meal_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const profile = UserProfile(
    id: 'profile',
    goal: 'wellbeing',
    diet: 'Glutenfrei',
    activityLevel: 'moderate',
    caloriesVisible: false,
    completed: true,
  );

  Food food({bool dataAvailable = true, List<String> allergens = const []}) =>
      Food(
        id: 'food',
        name: 'Test food',
        energyKcal: 100,
        proteinG: 1,
        carbsG: 1,
        fatG: 1,
        fiberG: 1,
        confidence: DataConfidence.manufacturer,
        source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
        barcode: '4001234567891',
        allergenTags: allergens,
        allergenDataAvailable: dataAvailable,
        allergenDataVersion: dataAvailable
            ? FoodAllergenMetadata.currentVersion
            : 0,
        allergenDataExplicitlyReviewed: dataAvailable,
        allergenDataSourceArraysComplete: dataAvailable,
        reviewedProductGtin: dataAvailable ? '4001234567891' : null,
      );

  MealEntrySafetyReview review({
    bool profileAvailable = true,
    bool dataAvailable = true,
    List<String> allergens = const [],
  }) => const MealEntrySafetyReviewService().assess(
    items: [
      MealItem(
        food: food(dataAvailable: dataAvailable, allergens: allergens),
        grams: 100,
      ),
    ],
    profile: profileAvailable ? profile : null,
  );

  testWidgets('requires acknowledgement before local-only confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _ReviewHarness(review: review(allergens: const ['en:gluten'])),
    );

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('Profile notices in this entry'), findsOneWidget);
    expect(
      find.textContaining('does not confirm whether a food'),
      findsOneWidget,
    );
    final save = find.byKey(const Key('meal-entry-safety-save'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.tap(
      find.byKey(const Key('meal-entry-safety-acknowledgement')),
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);

    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Result: true'), findsOneWidget);
  });

  testWidgets('unavailable profile offers return instead of a save action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _ReviewHarness(review: review(profileAvailable: false)),
    );

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('Profile unavailable'), findsOneWidget);
    expect(find.byKey(const Key('meal-entry-safety-save')), findsNothing);

    await tester.tap(find.byKey(const Key('meal-entry-safety-back')));
    await tester.pumpAndSettle();

    expect(find.text('Result: false'), findsOneWidget);
  });

  testWidgets('reopens the shared review when persistence rejects stale data', (
    tester,
  ) async {
    final initial = review(allergens: const ['en:gluten']);
    final changed = review(dataAvailable: false);
    await tester.pumpWidget(_SaveHarness(initial: initial, changed: changed));

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Profile notices in this entry'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('meal-entry-safety-acknowledgement')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('meal-entry-safety-save')));
    await tester.pumpAndSettle();
    expect(find.text('Allergen details incomplete'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('meal-entry-safety-acknowledgement')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('meal-entry-safety-save')));
    await tester.pumpAndSettle();

    expect(find.text('Saved: true'), findsOneWidget);
  });

  testWidgets('uses German safety labels for a German locale', (tester) async {
    await tester.pumpWidget(
      _ReviewHarness(
        locale: const Locale('de'),
        review: review(allergens: const ['en:gluten']),
      ),
    );

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('Profilhinweise im Eintrag'), findsOneWidget);
    expect(find.text('Hinweise gelesen'), findsOneWidget);
    expect(find.text('Zurück zum Bearbeiten'), findsOneWidget);
  });

  testWidgets(
    'uses a dedicated acknowledgement for an unsupported eating profile',
    (tester) async {
      const unsupportedDietProfile = UserProfile(
        id: 'vegan-profile',
        goal: 'wellbeing',
        diet: 'Vegan',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      final unsupportedReview = const MealEntrySafetyReviewService().assess(
        items: [MealItem(food: food(), grams: 100)],
        profile: unsupportedDietProfile,
      );
      await tester.pumpWidget(_ReviewHarness(review: unsupportedReview));

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();

      expect(find.text('Dietary profile cannot be checked'), findsOneWidget);
      expect(
        find.textContaining('cannot check this saved dietary profile'),
        findsOneWidget,
      );
      expect(
        find.text('I understand this dietary profile is not checked'),
        findsOneWidget,
      );
      final save = find.byKey(const Key('meal-entry-safety-save'));
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.tap(
        find.byKey(const Key('meal-entry-safety-acknowledgement')),
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    },
  );

  testWidgets(
    'localizes the unsupported eating-profile acknowledgement in German',
    (tester) async {
      const unsupportedDietProfile = UserProfile(
        id: 'tyramine-profile',
        goal: 'wellbeing',
        diet: 'Tyraminarm',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      final unsupportedReview = const MealEntrySafetyReviewService().assess(
        items: [MealItem(food: food(), grams: 100)],
        profile: unsupportedDietProfile,
      );
      await tester.pumpWidget(
        _ReviewHarness(
          locale: const Locale('de'),
          review: unsupportedReview,
        ),
      );

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();

      expect(
        find.text('Ernährungsprofil kann nicht geprüft werden'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Ich verstehe, dass dieses Ernährungsprofil nicht geprüft wird',
        ),
        findsOneWidget,
      );
    },
  );
}

class _ReviewHarness extends StatefulWidget {
  const _ReviewHarness({
    required this.review,
    this.locale = const Locale('en'),
  });

  final MealEntrySafetyReview review;
  final Locale locale;

  @override
  State<_ReviewHarness> createState() => _ReviewHarnessState();
}

class _ReviewHarnessState extends State<_ReviewHarness> {
  bool? _result;

  @override
  Widget build(BuildContext context) => MaterialApp(
    locale: widget.locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (dialogContext) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: () async {
                  final result = await showDialog<bool>(
                    context: dialogContext,
                    builder: (_) =>
                        MealEntrySafetyReviewDialog(review: widget.review),
                  );
                  if (mounted) setState(() => _result = result);
                },
                child: const Text('Review'),
              ),
              Text('Result: ${_result ?? 'pending'}'),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SaveHarness extends StatefulWidget {
  const _SaveHarness({required this.initial, required this.changed});

  final MealEntrySafetyReview initial;
  final MealEntrySafetyReview changed;

  @override
  State<_SaveHarness> createState() => _SaveHarnessState();
}

class _SaveHarnessState extends State<_SaveHarness> {
  var _attempts = 0;
  bool? _saved;

  @override
  Widget build(BuildContext context) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (dialogContext) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: () async {
                  final saved = await saveMealEntryWithCurrentReview(
                    dialogContext,
                    loadReview: () async => widget.initial,
                    persist: (_) async {
                      if (_attempts++ == 0) {
                        throw MealEntryReviewRequired(widget.changed);
                      }
                    },
                  );
                  if (mounted) setState(() => _saved = saved);
                },
                child: const Text('Save'),
              ),
              Text('Saved: ${_saved ?? 'pending'}'),
            ],
          ),
        ),
      ),
    ),
  );
}
