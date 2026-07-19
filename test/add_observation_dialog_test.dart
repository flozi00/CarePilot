import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/medication/presentation/add_observation_dialog.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'observation save is single-flight and cannot be dismissed while pending',
    (tester) async {
      final persisted = Completer<void>();
      final controller = _ObservationSaveController(persisted);
      await tester.pumpWidget(_dialog(controller));

      await tester.tap(find.byKey(const Key('open-observation-dialog')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Nausea after breakfast');

      final save = tester.widget<FilledButton>(
        find.byKey(const Key('observation-save')),
      );
      save.onPressed!();
      save.onPressed!();
      await tester.pump();

      expect(controller.saveCalls, 1);
      expect(controller.saved.single.text, 'Nausea after breakfast');
      expect(
        tester
            .widget<IgnorePointer>(find.byKey(const Key('observation-editor')))
            .ignoring,
        isTrue,
      );
      final popScope =
          tester.widget(find.byKey(const Key('observation-pop-scope')))
              as PopScope<dynamic>;
      expect(popScope.canPop, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AddObservationDialog), findsOneWidget);

      await tester.tapAt(const Offset(1, 1));
      await tester.pump();
      expect(find.byType(AddObservationDialog), findsOneWidget);
      expect(controller.saveCalls, 1);

      persisted.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AddObservationDialog), findsNothing);
    },
  );

  testWidgets('observation save failure keeps the entry open and editable', (
    tester,
  ) async {
    final persisted = Completer<void>();
    final controller = _ObservationSaveController(persisted);
    await tester.pumpWidget(_dialog(controller));

    await tester.tap(find.byKey(const Key('open-observation-dialog')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dizziness');
    await tester.tap(find.byKey(const Key('observation-save')));
    await tester.pump();

    persisted.completeError(StateError('storage unavailable'));
    await tester.pump();

    expect(find.byType(AddObservationDialog), findsOneWidget);
    expect(
      tester
          .widget<IgnorePointer>(find.byKey(const Key('observation-editor')))
          .ignoring,
      isFalse,
    );
    expect(find.text('Could not save locally.'), findsOneWidget);
  });

  testWidgets('observation entry suggests recent local wording', (
    tester,
  ) async {
    final controller = _ObservationSaveController(
      Completer<void>(),
      observations: [
        MedicationObservation(
          id: 'previous-observation',
          medicationId: _medication.id,
          recordedAt: DateTime.now().subtract(const Duration(days: 1)),
          text: 'Nausea after breakfast',
          severity: 2,
        ),
      ],
    );
    await tester.pumpWidget(_dialog(controller));

    await tester.tap(find.byKey(const Key('open-observation-dialog')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nau');
    await tester.pumpAndSettle();

    expect(find.text('Nausea after breakfast'), findsOneWidget);
  });

  testWidgets('saves the timestamp explicitly selected for a historical note', (
    tester,
  ) async {
    final persisted = Completer<void>()..complete();
    final controller = _ObservationSaveController(persisted);
    await tester.pumpWidget(_dialog(controller));

    await tester.tap(find.byKey(const Key('open-observation-dialog')));
    await tester.pumpAndSettle();
    final selectedDay = DateTime.now().subtract(const Duration(days: 1));
    await tester.tap(find.byKey(const Key('observation-recorded-at')));
    await tester.pumpAndSettle();
    tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(selectedDay);
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'OK').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'OK').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Historical note');
    await tester.tap(find.byKey(const Key('observation-save')));
    await tester.pumpAndSettle();

    final recordedAt = controller.saved.single.recordedAt;
    expect(recordedAt.year, selectedDay.year);
    expect(recordedAt.month, selectedDay.month);
    expect(recordedAt.day, selectedDay.day);
  });
}

Widget _dialog(CarePilotController controller) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            key: const Key('open-observation-dialog'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AddObservationDialog(medication: _medication),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ),
);

final _medication = Medication(
  id: 'medication',
  name: 'Medication',
  ingredients: const [],
  scheduleHour: 8,
  scheduleMinute: 0,
  isSupplement: false,
  createdAt: DateTime(2026),
);

class _ObservationSaveController extends CarePilotController {
  _ObservationSaveController(this._persisted, {this.observations = const []});

  final Completer<void> _persisted;
  final List<MedicationObservation> observations;
  final saved = <MedicationObservation>[];
  var saveCalls = 0;

  @override
  Future<AppSnapshot> build() async =>
      _emptySnapshot(medicationObservations: observations);

  @override
  Future<void> saveMedicationObservation(MedicationObservation observation) {
    saveCalls++;
    saved.add(observation);
    return _persisted.future;
  }
}

AppSnapshot _emptySnapshot({
  List<MedicationObservation> medicationObservations = const [],
}) => AppSnapshot(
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
  medicationObservations: medicationObservations,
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
