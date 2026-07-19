import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/quick_nutrition_review.dart';
import 'package:carepilot/features/nutrition/presentation/quick_nutrition_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'requires a current acknowledgement and preserves blank totals as unknown',
    (tester) async {
      final controller = _RecordingQuickNutritionController();
      final historicalTime = DateTime(2026, 7, 18, 8, 30);
      await tester.pumpWidget(
        _dialog(controller, initialEatenAt: historicalTime),
      );

      expect(_saveButton(tester).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('quick-nutrition-energy')),
        '320',
      );
      await tester.pump();
      expect(_saveButton(tester).onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('quick-nutrition-save')));
      await tester.pump();

      expect(find.byKey(const Key('quick-nutrition-review')), findsOneWidget);
      expect(
        find.textContaining('ingredients, allergens, food categories'),
        findsOneWidget,
      );
      expect(_reviewSaveButton(tester).onPressed, isNull);

      await _confirmReview(tester);

      expect(controller.addedEntry?.energyKcal, 320);
      expect(controller.addedEntry?.proteinG, isNull);
      expect(controller.addedEntry?.carbsG, isNull);
      expect(controller.addedEntry?.fatG, isNull);
      expect(controller.addedEatenAt, historicalTime);
      expect(controller.addedSlot, MealSlot.breakfast);
      expect(
        controller.addedAcknowledgement?.confirmationFingerprint,
        isNotEmpty,
      );
    },
  );

  testWidgets('blocks saving when the profile is unavailable', (tester) async {
    final controller = _RecordingQuickNutritionController(profileAvailable: false);
    await tester.pumpWidget(_dialog(controller));
    await tester.enterText(
      find.byKey(const Key('quick-nutrition-protein')),
      '20',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('quick-nutrition-save')));
    await tester.pump();

    expect(find.text('Profile unavailable'), findsOneWidget);
    expect(find.byKey(const Key('quick-nutrition-review-save')), findsNothing);
    expect(controller.addCalls, 0);
  });

  testWidgets('reopens acknowledgement after a stale review', (tester) async {
    final controller = _RecordingQuickNutritionController(
      staleOnFirstWrite: true,
    );
    await tester.pumpWidget(_dialog(controller));
    await tester.enterText(
      find.byKey(const Key('quick-nutrition-fat')),
      '12',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('quick-nutrition-save')));
    await tester.pump();
    await _confirmReview(tester);
    await tester.pump();

    expect(controller.addCalls, 1);
    expect(find.byKey(const Key('quick-nutrition-review')), findsOneWidget);
    expect(
      find.text('The totals, diary details, or profile changed. Review the limitation again.'),
      findsOneWidget,
    );

    await _confirmReview(tester);
    expect(controller.addCalls, 2);
    expect(controller.addedEntry?.fatG, 12);
  });

  testWidgets('edits a quick entry without routing through food logging', (
    tester,
  ) async {
    final controller = _RecordingQuickNutritionController();
    final meal = Meal(
      id: 'quick-entry',
      eatenAt: DateTime(2026, 7, 18, 9),
      label: 'Breakfast total',
      slot: MealSlot.breakfast,
      items: const [],
      quickNutrition: QuickNutritionEntry(energyKcal: 420, proteinG: 21),
    );
    await tester.pumpWidget(_dialog(controller, mealToEdit: meal));

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('quick-nutrition-energy')))
          .controller!
          .text,
      '420.0',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('quick-nutrition-carbs')))
          .controller!
          .text,
      isEmpty,
    );

    await tester.enterText(
      find.byKey(const Key('quick-nutrition-energy')),
      '500',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('quick-nutrition-save')));
    await tester.pump();
    await _confirmReview(tester);

    expect(controller.addCalls, 0);
    expect(controller.updatedMealId, 'quick-entry');
    expect(controller.updatedEntry?.energyKcal, 500);
    expect(controller.updatedEntry?.proteinG, 21);
    expect(controller.updatedEntry?.carbsG, isNull);
  });

  testWidgets('rejects zero, invalid, and out-of-range totals before review', (
    tester,
  ) async {
    final controller = _RecordingQuickNutritionController();
    await tester.pumpWidget(_dialog(controller));

    await tester.enterText(
      find.byKey(const Key('quick-nutrition-energy')),
      '0',
    );
    await tester.pump();
    expect(_saveButton(tester).onPressed, isNull);
    expect(
      find.text('Enter at least one known total greater than zero.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('quick-nutrition-energy')),
      '-1',
    );
    await tester.pump();
    expect(_saveButton(tester).onPressed, isNull);
    expect(
      find.text('Enter finite, non-negative values within the allowed limits.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('quick-nutrition-energy')),
      '20001',
    );
    await tester.pump();
    expect(_saveButton(tester).onPressed, isNull);
    expect(controller.reviewCalls, 0);
    expect(controller.addCalls, 0);
  });
}

Widget _dialog(
  CarePilotController controller, {
  Meal? mealToEdit,
  DateTime? initialEatenAt,
}) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: QuickNutritionDialog(
        mealToEdit: mealToEdit,
        initialEatenAt: initialEatenAt,
      ),
    ),
  ),
);

Future<void> _confirmReview(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const Key('quick-nutrition-review-acknowledgement')),
  );
  await tester.pump();
  await tester.tap(find.byKey(const Key('quick-nutrition-review-save')));
  await tester.pump();
}

FilledButton _saveButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.byKey(const Key('quick-nutrition-save')),
);

FilledButton _reviewSaveButton(WidgetTester tester) =>
    tester.widget<FilledButton>(
      find.byKey(const Key('quick-nutrition-review-save')),
    );

const _profile = UserProfile(
  id: 'quick-profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

const _changedProfile = UserProfile(
  id: 'changed-quick-profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

class _RecordingQuickNutritionController extends CarePilotController {
  _RecordingQuickNutritionController({
    this.profileAvailable = true,
    this.staleOnFirstWrite = false,
  });

  final bool profileAvailable;
  final bool staleOnFirstWrite;
  final _build = Completer<AppSnapshot>();
  var reviewCalls = 0;
  var addCalls = 0;
  QuickNutritionEntry? addedEntry;
  DateTime? addedEatenAt;
  String? addedLabel;
  MealSlot? addedSlot;
  QuickNutritionAcknowledgement? addedAcknowledgement;
  String? updatedMealId;
  QuickNutritionEntry? updatedEntry;

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<QuickNutritionReview> reviewQuickNutritionEntry(
    QuickNutritionEntry entry, {
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
  }) async {
    reviewCalls++;
    return _review(
      entry,
      profile: profileAvailable ? _profile : null,
      eatenAt: eatenAt,
      label: label,
      slot: slot,
    );
  }

  @override
  Future<void> addQuickNutritionEntry(
    QuickNutritionEntry entry, {
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    QuickNutritionAcknowledgement? acknowledgement,
  }) async {
    addCalls++;
    if (staleOnFirstWrite && addCalls == 1) {
      throw QuickNutritionReviewRequired(
        _review(
          entry,
          profile: _changedProfile,
          eatenAt: eatenAt,
          label: label,
          slot: slot,
        ),
      );
    }
    addedEntry = entry;
    addedEatenAt = eatenAt;
    addedLabel = label;
    addedSlot = slot;
    addedAcknowledgement = acknowledgement;
  }

  @override
  Future<void> updateQuickNutritionEntry(
    String mealId, {
    required QuickNutritionEntry entry,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    QuickNutritionAcknowledgement? acknowledgement,
  }) async {
    updatedMealId = mealId;
    updatedEntry = entry;
  }

  QuickNutritionReview _review(
    QuickNutritionEntry entry, {
    required UserProfile? profile,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
  }) => const QuickNutritionReviewService().assess(
    entry: entry,
    profile: profile,
    eatenAt: eatenAt.toUtc(),
    label: label,
    slot: slot,
  );
}
