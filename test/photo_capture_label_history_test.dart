import 'dart:async';
import 'dart:typed_data';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:carepilot/features/nutrition/domain/label_ocr_consensus.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:carepilot/features/nutrition/domain/shopping_guard_same_package_attestation.dart';
import 'package:carepilot/features/nutrition/presentation/barcode_scanner_screen.dart';
import 'package:carepilot/features/nutrition/presentation/photo_capture_screen.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:carepilot/l10n/app_localizations_de.dart';
import 'package:carepilot/l10n/app_localizations_en.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  testWidgets(
    'scanner offers local label capture before any barcode is detected',
    (tester) async {
      MobileScannerController.resetPlatformSessionOwner();
      final originalPlatform = MobileScannerPlatform.instance;
      final platform = _FakeMobileScannerPlatform();
      MobileScannerPlatform.instance = platform;
      try {
        await tester.pumpWidget(
          _scannerRoute(_PendingLabelReviewController(Completer<void>())),
        );
        await tester.pumpAndSettle();

        final captureLabel = find.byKey(
          const Key('shopping-guard-capture-label'),
        );
        expect(captureLabel, findsOneWidget);
        await tester.tap(captureLabel);
        await tester.tap(captureLabel);
        await tester.pumpAndSettle();

        expect(find.byType(PhotoCaptureScreen), findsOneWidget);
        expect(find.text('Barcode 4001234567890'), findsNothing);
        expect(platform.startCalls, 1);

        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.byType(BarcodeScannerScreen), findsOneWidget);
        expect(platform.startCalls, 2);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        MobileScannerPlatform.instance = originalPlatform;
        MobileScannerController.resetPlatformSessionOwner();
      }
    },
  );

  testWidgets(
    'ignores a delayed barcode callback while opening label capture',
    (tester) async {
      MobileScannerController.resetPlatformSessionOwner();
      final originalPlatform = MobileScannerPlatform.instance;
      final pendingStop = Completer<void>();
      final platform = _FakeMobileScannerPlatform(pendingStop: pendingStop);
      MobileScannerPlatform.instance = platform;
      final controller = _PendingLabelReviewController(Completer<void>());
      try {
        await tester.pumpWidget(_scannerRoute(controller));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('shopping-guard-capture-label')));
        await tester.pump();
        platform.emitBarcode('4001234567890');
        await tester.pump();

        expect(controller.lookupCalls, 0);

        pendingStop.complete();
        await tester.pumpAndSettle();

        expect(find.byType(PhotoCaptureScreen), findsOneWidget);
        expect(find.text('Barcode 4001234567890'), findsNothing);
      } finally {
        if (!pendingStop.isCompleted) pendingStop.complete();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        MobileScannerPlatform.instance = originalPlatform;
        MobileScannerController.resetPlatformSessionOwner();
      }
    },
  );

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
    'keeps a label-only Shopping Guard check barcode-free after recognition',
    () {
      expect(
        barcodeAfterCaptureRecognition(
          mode: PhotoCaptureMode.shoppingGuardLabel,
          currentBarcode: null,
          recognizedBarcode: '4001234567890',
        ),
        isNull,
      );
      expect(
        barcodeAfterCaptureRecognition(
          mode: PhotoCaptureMode.shoppingGuardLabel,
          currentBarcode: '4001234567890',
          recognizedBarcode: '12345670',
        ),
        '4001234567890',
      );
      expect(
        barcodeAfterCaptureRecognition(
          mode: PhotoCaptureMode.food,
          currentBarcode: null,
          recognizedBarcode: '4001234567890',
        ),
        '4001234567890',
      );
    },
  );

  test('uses only an exact barcode-bound product for a cross-check', () {
    final product = _crossCheckedFood();

    expect(
      crossCheckedShoppingProduct(product: product, barcode: product.barcode),
      same(product),
    );
    expect(
      crossCheckedShoppingProduct(product: product, barcode: '4001234567891'),
      isNull,
    );
    expect(
      crossCheckedShoppingProduct(product: product, barcode: 'not-a-barcode'),
      isNull,
    );
  });

  test('maps every label incompleteness reason to localized guidance', () {
    final expectedDetail =
        <LabelCompletenessReason, String Function(AppLocalizations)>{
          LabelCompletenessReason.noCompletenessEvidence: (l10n) =>
              l10n.photoCaptureOcrNoLiveProof,
          LabelCompletenessReason.evidenceTextMismatch: (l10n) =>
              l10n.photoCaptureOcrTextChanged,
          LabelCompletenessReason.samePackageNotConfirmed: (l10n) =>
              l10n.shoppingGuardSamePackageNotConfirmed,
          LabelCompletenessReason.nonPortableCaptureAttestation: (l10n) =>
              l10n.shoppingGuardNonPortableCaptureAttestation,
          LabelCompletenessReason.noReadableText: (l10n) =>
              l10n.photoCaptureOcrGuidanceNoText,
          LabelCompletenessReason.ingredientListStartNotDetected: (l10n) =>
              l10n.photoCaptureOcrMissingIngredientStart,
          LabelCompletenessReason.ingredientListEndNotDetected: (l10n) =>
              l10n.photoCaptureOcrMissingIngredientEnd,
          LabelCompletenessReason.insufficientConsensusViews: (l10n) =>
              l10n.photoCaptureOcrNeedSteadierScan,
          LabelCompletenessReason.insufficientStableTokens: (l10n) =>
              l10n.photoCaptureOcrNeedSteadierScan,
          LabelCompletenessReason.insufficientTokenStability: (l10n) =>
              l10n.photoCaptureOcrNeedSteadierScan,
          LabelCompletenessReason.disconnectedOcrFrames: (l10n) =>
              l10n.photoCaptureOcrDisconnectedFrames,
          LabelCompletenessReason.ambiguousOcrAllergenTerm: (l10n) =>
              l10n.photoCaptureOcrAmbiguousAllergenTerm,
          LabelCompletenessReason.manuallyEditedText: (l10n) =>
              l10n.photoCaptureOcrEditedText,
          LabelCompletenessReason.unreadableOcrView: (l10n) =>
              l10n.photoCaptureOcrNoText,
          LabelCompletenessReason.oversizedOcrView: (l10n) =>
              l10n.photoCaptureOcrTextTooLong,
          LabelCompletenessReason.ignoredExcessOcrView: (l10n) =>
              l10n.photoCaptureOcrTooManyViews,
          LabelCompletenessReason.ocrLineLimitReached: (l10n) =>
              l10n.photoCaptureOcrLineLimit,
          LabelCompletenessReason.ocrCharacterLimitReached: (l10n) =>
              l10n.photoCaptureOcrCharacterLimit(
                LabelOcrConsensus.maximumTotalCharacters,
              ),
        };

    expect(
      expectedDetail.keys,
      hasLength(LabelCompletenessReason.values.length),
    );
    expect(expectedDetail.keys, containsAll(LabelCompletenessReason.values));
    for (final l10n in <AppLocalizations>[
      AppLocalizationsEn(),
      AppLocalizationsDe(),
    ]) {
      for (final entry in expectedDetail.entries) {
        expect(
          labelIncompletenessDetail(l10n, {entry.key}),
          entry.value(l10n),
          reason: entry.key.name,
        );
      }
    }
  });

  test(
    'prioritizes a potential OCR allergen ambiguity over generic guidance',
    () {
      final l10n = AppLocalizationsEn();

      expect(
        labelIncompletenessDetail(l10n, {
          LabelCompletenessReason.noCompletenessEvidence,
          LabelCompletenessReason.ambiguousOcrAllergenTerm,
        }),
        l10n.photoCaptureOcrAmbiguousAllergenTerm,
      );
    },
  );

  test('distinguishes stable OCR text from a proof-backed label review', () {
    for (final l10n in <AppLocalizations>[
      AppLocalizationsEn(),
      AppLocalizationsDe(),
    ]) {
      expect(
        liveLabelScanStatus(
          l10n,
          hasStableText: false,
          canReportNoListedAllergens: false,
        ),
        l10n.liveLabelScanWaiting,
      );
      expect(
        liveLabelScanStatus(
          l10n,
          hasStableText: true,
          canReportNoListedAllergens: false,
        ),
        l10n.liveLabelScanIncomplete,
      );
      expect(
        liveLabelScanStatus(
          l10n,
          hasStableText: true,
          canReportNoListedAllergens: true,
        ),
        l10n.liveLabelScanReady,
      );
    }
  });

  test('preserves incomplete live scan reasons for yellow guidance', () {
    final sourceReasons = <LabelCompletenessReason>{
      LabelCompletenessReason.ingredientListEndNotDetected,
    };
    final scan = LiveLabelOcrScan(
      text: 'Ingredients: oats',
      incompletenessReasons: sourceReasons,
    );
    sourceReasons.clear();
    final l10n = AppLocalizationsEn();

    expect(scan.incompletenessReasons, {
      LabelCompletenessReason.ingredientListEndNotDetected,
    });
    expect(
      labelIncompletenessDetail(l10n, scan.incompletenessReasons),
      l10n.photoCaptureOcrMissingIngredientEnd,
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

  test('scannerless label text remains yellow', () {
    const label =
        'Ingredients: rice, water, salt, sugar, olive oil\n'
        'Nutrition information: per 100 g';
    final snapshot = _snapshot(profile: _glutenFreeProfile);

    expect(
      labelHistoryAssessment(snapshot, label)!.verdict,
      ShoppingVerdict.unclear,
    );
    expect(
      proofBoundToCrossCheckedBarcode(
        liveOcrProof: null,
        barcode: '4001234567890',
      ),
      isNull,
    );
  });

  test('failed live OCR and label conflicts cannot clear a label', () {
    const noMatchLabel =
        'Ingredients: rice, water, salt, sugar, olive oil\n'
        'Nutrition information: per 100 g';
    const conflictLabel =
        'Ingredients: wheat flour, water, salt, sugar, olive oil\n'
        'Nutrition information: per 100 g';
    const traceConflictLabel =
        'Ingredients: oats, water, salt, sugar, olive oil\n'
        'May contain traces of wheat\n'
        'Nutrition information: per 100 g';
    final failedConsensus = LiveLabelOcrConsensus(sessionId: 'failed-proof')
      ..addFrame(noMatchLabel)
      ..recordUnreadableFrame();
    final snapshot = _snapshot(profile: _glutenFreeProfile);

    expect(failedConsensus.result.completenessProof, isNull);
    expect(
      labelHistoryAssessment(
        snapshot,
        noMatchLabel,
        liveOcrProof: failedConsensus.result.completenessProof,
      )!.verdict,
      ShoppingVerdict.unclear,
    );
    expect(
      labelHistoryAssessment(snapshot, conflictLabel)!.verdict,
      ShoppingVerdict.conflict,
    );
    final traceAssessment = labelHistoryAssessment(
      snapshot,
      traceConflictLabel,
    )!;
    expect(traceAssessment.verdict, ShoppingVerdict.conflict);
    expect(traceAssessment.isTraceMatch, isTrue);
  });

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
        'This photo stays in the active capture flow for barcode and text '
        'recognition. A configured local or external vision model receives it '
        'only after your separate confirmation.',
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
    'saves a barcode-free local label review as a yellow label-text record',
    (tester) async {
      final controller = _RecordingLabelReviewController(_glutenFreeProfile);
      await tester.pumpWidget(
        _shoppingGuardLabelCaptureRoute(
          controller,
          initialBarcode: null,
          initialOcrText: 'Ingredients: rice',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Barcode 4001234567890'), findsNothing);

      final saveLabelReview = find.text('Save label review locally');
      await tester.scrollUntilVisible(
        saveLabelReview,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('OCR text is not enough for an all-clear'),
        findsOneWidget,
      );
      await tester.tap(saveLabelReview);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Save locally'),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.basis, ShoppingScanBasis.labelText);
      expect(controller.barcode, isNull);
      expect(controller.verdict, ShoppingVerdict.unclear);
      expect(controller.capturedLabelText, 'Ingredients: rice');
    },
  );

  testWidgets(
    'keeps a product-and-label disagreement yellow and saves the exact binding',
    (tester) async {
      final product = _crossCheckedFood();
      final controller = _RecordingLabelReviewController(_glutenFreeProfile);
      final preview = crossCheckedShoppingPreview(
        snapshot: _snapshot(profile: _glutenFreeProfile),
        product: product,
        barcode: product.barcode,
        labelText: 'Ingredients: rice',
      );
      expect(preview?.barcodeProductSource?.verdict, ShoppingVerdict.conflict);
      expect(preview?.labelSource?.verdict, ShoppingVerdict.unclear);
      expect(preview?.hasVerdictDisagreement, isTrue);

      await tester.pumpWidget(
        _shoppingGuardLabelCaptureRoute(
          controller,
          initialOcrText: 'Ingredients: rice',
          crossCheckedProduct: product,
        ),
      );
      await tester.pumpAndSettle();

      final disagreement = find.text(
        'Sources disagree — result remains unclear',
      );
      await tester.scrollUntilVisible(
        disagreement,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(disagreement, findsOneWidget);
      expect(
        find.text('Product data: Did not match the profile at that time'),
        findsOneWidget,
      );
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

      final saveCrossCheckedReview = find.text(
        'Save product and label check locally',
      );
      await tester.scrollUntilVisible(
        saveCrossCheckedReview,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(saveCrossCheckedReview);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Save locally'),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.crossCheckedSaveCalls, 1);
      expect(controller.labelSaveCalls, 0);
      expect(controller.crossCheckedProduct, same(product));
      expect(controller.barcode, '4001234567890');
      expect(controller.capturedLabelText, 'Ingredients: rice');
      expect(controller.basis, ShoppingScanBasis.crossCheckedProductAndLabel);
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

Widget _scannerRoute(CarePilotController controller) => ProviderScope(
  overrides: [carePilotControllerProvider.overrideWith(() => controller)],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const BarcodeScannerScreen(),
  ),
);

class _PendingLabelReviewController extends CarePilotController {
  _PendingLabelReviewController(this._pendingSave);

  final Completer<void> _pendingSave;
  var saveCalls = 0;
  var lookupCalls = 0;

  @override
  Future<AppSnapshot> build() async => _snapshot(profile: null);

  @override
  Future<BarcodeFoodLookup?> lookupBarcode(String barcode) async {
    lookupCalls++;
    return null;
  }

  @override
  Future<void> saveShoppingLabelScan({
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    String? barcode,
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
  Food? crossCheckedProduct;
  var labelSaveCalls = 0;
  var crossCheckedSaveCalls = 0;

  @override
  Future<AppSnapshot> build() async => _snapshot(profile: _profile);

  @override
  Future<void> saveShoppingLabelScan({
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    String? barcode,
  }) async {
    labelSaveCalls++;
    final assessment = const FoodSafetyScreening().assessLabelText(
      capturedLabelText,
      _profile,
      liveOcrProof: liveOcrProof,
    );
    verdict = assessment.verdict;
    basis = ShoppingScanBasis.labelText;
    this.barcode = assessment.verdict == ShoppingVerdict.noListedAllergens
        ? null
        : barcode;
    this.capturedLabelText = capturedLabelText;
  }

  @override
  Future<void> saveShoppingCrossCheckedScan({
    required Food product,
    required String barcode,
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    ShoppingGuardSamePackageAttestation? samePackageAttestation,
  }) async {
    crossCheckedSaveCalls++;
    crossCheckedProduct = product;
    this.barcode = barcode;
    this.capturedLabelText = capturedLabelText;
    basis = ShoppingScanBasis.crossCheckedProductAndLabel;
  }
}

Widget _shoppingGuardLabelCaptureRoute(
  CarePilotController controller, {
  String initialOcrText = 'Ingredients: wheat',
  String? initialBarcode = '4001234567890',
  Food? crossCheckedProduct,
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
      initialBarcode: initialBarcode,
      crossCheckedProduct: crossCheckedProduct,
      mode: PhotoCaptureMode.shoppingGuardLabel,
    ),
  ),
);

class _FakeMobileScannerPlatform extends MobileScannerPlatform {
  _FakeMobileScannerPlatform({this.pendingStop});

  final Completer<void>? pendingStop;
  final _barcodes = StreamController<BarcodeCapture?>.broadcast();
  var startCalls = 0;

  @override
  Stream<BarcodeCapture?> get barcodesStream => _barcodes.stream;

  void emitBarcode(String barcode) =>
      _barcodes.add(BarcodeCapture(barcodes: [Barcode(rawValue: barcode)]));

  @override
  Stream<TorchState> get torchStateStream =>
      Stream.value(TorchState.unavailable);

  @override
  Stream<double> get zoomScaleStateStream => Stream.value(1);

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    startCalls++;
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.unavailable,
      size: Size(200, 200),
      numberOfCameras: 1,
    );
  }

  @override
  Widget buildCameraView() => const SizedBox.square(dimension: 100);

  @override
  Future<void> stop() => pendingStop?.future ?? Future.value();

  @override
  Future<void> dispose() async {
    if (!_barcodes.isClosed) await _barcodes.close();
  }
}

const _glutenFreeProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'Glutenfrei',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

Food _crossCheckedFood() => const Food(
  id: 'cross-checked-food',
  name: 'Cross-checked food',
  energyKcal: 100,
  proteinG: 1,
  carbsG: 1,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: 'test',
  barcode: '4001234567890',
  allergenTags: ['en:gluten'],
  allergenDataAvailable: true,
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
