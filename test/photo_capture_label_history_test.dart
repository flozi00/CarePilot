import 'dart:async';
import 'dart:typed_data';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/features/nutrition/presentation/photo_capture_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the scanned barcode when a Shopping Guard capture resets', () {
    expect(
      barcodeAfterPrimaryCaptureReset(
        mode: PhotoCaptureMode.shoppingGuardLabel,
        initialBarcode: '4001234567890',
      ),
      '4001234567890',
    );
    expect(
      barcodeAfterPrimaryCaptureReset(
        mode: PhotoCaptureMode.food,
        initialBarcode: '4001234567890',
      ),
      isNull,
    );
  });

  test(
    'loaded no-profile state remains a label-only unconfigured snapshot',
    () {
      expect(labelHistoryAssessment(null, 'Zutaten: Hafer'), isNull);

      final assessment = labelHistoryAssessment(
        _snapshot(profile: null),
        'Zutaten: Hafer',
      );
      expect(assessment, isNotNull);
      expect(assessment!.verdict, ShoppingVerdict.notConfigured);

      final scan = ShoppingScan(
        id: 'label-scan',
        verdict: assessment.verdict,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: 'Zutaten: Hafer',
      );
      expect(scan.productId, isNull);
      expect(scan.productName, isNull);
      expect(scan.capturedLabelText, 'Zutaten: Hafer');
    },
  );

  testWidgets(
    'keeps the photo route mounted while a held label-review save persists',
    (tester) async {
      final pendingSave = Completer<void>();
      final controller = _PendingLabelReviewController(pendingSave);
      await tester.pumpWidget(_photoCaptureRoute(controller));

      await tester.tap(find.byKey(const Key('open-photo-capture')));
      await tester.pumpAndSettle();
      final saveLabelReview = find.text('Etikettprüfung lokal speichern');
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(saveLabelReview);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Lokal speichern'),
        ),
      );
      await tester.pump();

      expect(controller.saveCalls, 1);
      expect(
        tester
            .widget<PopScope<dynamic>>(
              find.byKey(const Key('photo-capture-pop-scope')),
            )
            .canPop,
        isFalse,
      );

      await tester.tap(find.byType(BackButton));
      await tester.pump();
      expect(find.byType(PhotoCaptureScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.byType(PhotoCaptureScreen), findsOneWidget);
      expect(controller.saveCalls, 1);

      pendingSave.complete();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(PhotoCaptureScreen), findsNothing);
    },
  );

  testWidgets('uses English copy for the main photo capture UI', (
    tester,
  ) async {
    await tester.pumpWidget(
      _photoCaptureRoute(
        _PendingLabelReviewController(Completer<void>()),
        locale: const Locale('en'),
      ),
    );

    await tester.tap(find.byKey(const Key('open-photo-capture')));
    await tester.pumpAndSettle();

    expect(find.text('Food photo'), findsOneWidget);
    expect(
      find.text(
        'This photo stays on this device for barcode and text recognition. '
        'An AI analysis is sent only after your separate confirmation.',
      ),
      findsOneWidget,
    );
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    expect(
      find.text('Locally recognized text — review and correct it'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Shopping Guard label capture keeps the barcode local and hides meal actions',
    (tester) async {
      final controller = _RecordingLabelReviewController(_glutenFreeProfile);
      await tester.pumpWidget(_shoppingGuardLabelCaptureRoute(controller));
      await tester.pumpAndSettle();

      expect(find.text('Capture ingredient label'), findsOneWidget);
      expect(find.text('Barcode 4001234567890'), findsOneWidget);
      expect(
        find.text(
          'This local label review will be linked to the scanned barcode when '
          'you explicitly save it.',
        ),
        findsOneWidget,
      );
      expect(find.text('Food photo'), findsNothing);
      expect(find.text('Search barcode'), findsNothing);
      expect(find.text('Analyze meal with AI'), findsNothing);

      final saveLabelReview = find.text('Save label review locally');
      await tester.scrollUntilVisible(
        saveLabelReview,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Profile-relevant note in OCR text'), findsOneWidget);
      await tester.tap(saveLabelReview);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Save locally'),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.barcode, '4001234567890');
      expect(controller.basis, ShoppingScanBasis.labelText);
      expect(controller.verdict, ShoppingVerdict.conflict);
      expect(controller.capturedLabelText, 'Ingredients: wheat');
    },
  );

  testWidgets(
    'static Shopping Guard OCR stays yellow and explains missing readable text',
    (tester) async {
      await tester.pumpWidget(
        _shoppingGuardLabelCaptureRoute(
          _RecordingLabelReviewController(_glutenFreeProfile),
          initialOcrText: '',
        ),
      );
      await tester.pumpAndSettle();

      final detail = find.text(
        'No readable OCR text. Check the label directly or photograph it again.',
      );
      await tester.scrollUntilVisible(
        detail,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('OCR text is not enough for an all-clear'),
        findsOneWidget,
      );
      expect(detail, findsOneWidget);
    },
  );
}

Widget _photoCaptureRoute(
  CarePilotController controller, {
  Locale locale = const Locale('de'),
}) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            key: const Key('open-photo-capture'),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => PhotoCaptureScreen.withInitialCapture(
                  foods: const [],
                  initialImageBytes: Uint8List.fromList(_transparentPng),
                  initialOcrText: 'Zutaten: Haferflocken',
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  ),
);

class _PendingLabelReviewController extends CarePilotController {
  _PendingLabelReviewController(this._pendingSave);

  final Completer<void> _pendingSave;
  var saveCalls = 0;

  @override
  Future<AppSnapshot> build() async => _snapshot(profile: null);

  @override
  Future<void> saveShoppingScan({
    required ShoppingVerdict verdict,
    required ShoppingScanBasis basis,
    String? barcode,
    Food? product,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
  }) {
    saveCalls++;
    return _pendingSave.future;
  }
}

class _RecordingLabelReviewController extends CarePilotController {
  _RecordingLabelReviewController(this._profile);

  final UserProfile _profile;
  String? barcode;
  ShoppingScanBasis? basis;
  ShoppingVerdict? verdict;
  String? capturedLabelText;

  @override
  Future<AppSnapshot> build() async => _snapshot(profile: _profile);

  @override
  Future<void> saveShoppingScan({
    required ShoppingVerdict verdict,
    required ShoppingScanBasis basis,
    String? barcode,
    Food? product,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
  }) async {
    this.verdict = verdict;
    this.basis = basis;
    this.barcode = barcode;
    this.capturedLabelText = capturedLabelText;
  }
}

Widget _shoppingGuardLabelCaptureRoute(
  CarePilotController controller, {
  String initialOcrText = 'Ingredients: wheat',
}) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: PhotoCaptureScreen.withInitialCapture(
      foods: const [],
      initialImageBytes: Uint8List.fromList(_transparentPng),
      initialOcrText: initialOcrText,
      initialBarcode: '4001234567890',
      mode: PhotoCaptureMode.shoppingGuardLabel,
    ),
  ),
);

const _glutenFreeProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'Glutenfrei',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

const _transparentPng = <int>[
  0x89,
  0x50,
  0x4e,
  0x47,
  0x0d,
  0x0a,
  0x1a,
  0x0a,
  0x00,
  0x00,
  0x00,
  0x0d,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1f,
  0x15,
  0xc4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0d,
  0x49,
  0x44,
  0x41,
  0x54,
  0x08,
  0xd7,
  0x63,
  0xf8,
  0xcf,
  0xc0,
  0xf0,
  0x1f,
  0x00,
  0x05,
  0x00,
  0x01,
  0xff,
  0x89,
  0x99,
  0x3d,
  0x1d,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4e,
  0x44,
  0xae,
  0x42,
  0x60,
  0x82,
];

AppSnapshot _snapshot({required UserProfile? profile}) => AppSnapshot(
  profile: profile,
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
