import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/presentation/add_meal_dialog.dart';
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
        source: 'test',
        allergenTags: allergens,
        allergenDataAvailable: dataAvailable,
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

    expect(find.text('Profilhinweise im Eintrag'), findsOneWidget);
    expect(
      find.textContaining('bestätigt nicht, ob ein Lebensmittel'),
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

    expect(find.text('Profil nicht verfügbar'), findsOneWidget);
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
    expect(find.text('Profilhinweise im Eintrag'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('meal-entry-safety-acknowledgement')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('meal-entry-safety-save')));
    await tester.pumpAndSettle();
    expect(find.text('Allergenangaben unvollständig'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('meal-entry-safety-acknowledgement')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('meal-entry-safety-save')));
    await tester.pumpAndSettle();

    expect(find.text('Saved: true'), findsOneWidget);
  });
}

class _ReviewHarness extends StatefulWidget {
  const _ReviewHarness({required this.review});

  final MealEntrySafetyReview review;

  @override
  State<_ReviewHarness> createState() => _ReviewHarnessState();
}

class _ReviewHarnessState extends State<_ReviewHarness> {
  bool? _result;

  @override
  Widget build(BuildContext context) => MaterialApp(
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
