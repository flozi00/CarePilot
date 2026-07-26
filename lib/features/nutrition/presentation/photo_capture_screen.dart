import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/ai/food_extraction_service.dart';
import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_search_models.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/label_completeness.dart';
import '../../../core/domain/meal_entry_safety_review.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/shopping_scan.dart';
import '../../../core/domain/shopping_guard_verdict_combiner.dart';
import '../../../l10n/app_localizations.dart';
import '../data/open_food_facts_text_search.dart';
import '../domain/label_ocr_consensus.dart';
import '../domain/live_label_ocr_consensus.dart';
import '../domain/nutrition_label_parser.dart';
import '../domain/shopping_guard_same_package_attestation.dart';
import 'food_display_name.dart';
import 'manual_food_dialog.dart';
import 'meal_entry_safety_confirmation.dart';

typedef PhotoMealLocalFoodSearch = Future<List<Food>> Function(String query);

/// Keeps the general food-photo flow separate from the fail-closed Shopping
/// Guard label-review flow.
enum PhotoCaptureMode { food, shoppingGuardLabel }

/// Keeps the source barcode attached to a Shopping Guard label review when a
/// newly captured image does not contain a readable barcode of its own.
@visibleForTesting
String? barcodeAfterPrimaryCaptureReset({
  required PhotoCaptureMode mode,
  required String? initialBarcode,
}) => mode == PhotoCaptureMode.shoppingGuardLabel ? initialBarcode : null;

/// Retains a Shopping Guard source barcode without associating a label-only
/// check with a barcode incidentally recognized in its label image or text.
/// Generic food capture continues to use the first recognized barcode.
@visibleForTesting
String? barcodeAfterCaptureRecognition({
  required PhotoCaptureMode mode,
  required String? currentBarcode,
  required String? recognizedBarcode,
}) => mode == PhotoCaptureMode.shoppingGuardLabel
    ? currentBarcode
    : currentBarcode ?? recognizedBarcode;

/// Keeps a combined review bound to the exact product resolved for the
/// scanned barcode. A stale product or an incidental barcode from OCR falls
/// back to the label-only path instead of creating a cross-check.
@visibleForTesting
Food? crossCheckedShoppingProduct({
  required Food? product,
  required String? barcode,
}) {
  final normalizedBarcode = barcode?.trim();
  if (product == null ||
      normalizedBarcode == null ||
      !RegExp(r'^\d{8,14}$').hasMatch(normalizedBarcode) ||
      product.barcode != normalizedBarcode) {
    return null;
  }
  return product;
}

/// Keeps the barcode and manual-label fallback separate from a person-entered
/// amount in [PhotoMealReviewDialog]. The provenance is transient and is
/// cleared only by the meal form after its normal amount safeguard runs.
@visibleForTesting
MealItem photoFallbackMealItem(Food food) =>
    MealItem(food: food, grams: 100, hasUnconfirmedPhotoAmount: true);

class PhotoCaptureScreen extends ConsumerStatefulWidget {
  const PhotoCaptureScreen({
    required this.foods,
    this.foodSearchResults = const [],
    this.favoriteFoodIds = const {},
    this.recentFoods = const [],
    this.recentFoodSearchResults = const [],
    this.frequentFoodSearchResults = const [],
    this.recentMealSuggestions = const [],
    super.key,
  }) : initialImageBytes = null,
       initialOcrText = null,
       initialBarcode = null,
       crossCheckedProduct = null,
       mode = PhotoCaptureMode.food;

  /// A focused on-device ingredient-label capture launched from Shopping
  /// Guard. It deliberately omits meal creation, nutrition-label import, and
  /// external AI analysis so the captured text only supports a local
  /// fail-closed label review. When [crossCheckedProduct] is bound to
  /// [barcode], saving uses one authoritative cross-check of that exact
  /// product and label.
  /// Otherwise it remains a label-only check.
  const PhotoCaptureScreen.shoppingGuardLabel({
    String? barcode,
    this.crossCheckedProduct,
    super.key,
  }) : foods = const <Food>[],
       foodSearchResults = const [],
       favoriteFoodIds = const {},
       recentFoods = const [],
       recentFoodSearchResults = const [],
       frequentFoodSearchResults = const [],
       recentMealSuggestions = const [],
       initialImageBytes = null,
       initialOcrText = null,
       initialBarcode = barcode,
       mode = PhotoCaptureMode.shoppingGuardLabel;

  /// Test-only preloaded capture state for exercising save lifecycle paths
  /// without invoking camera and OCR platform plugins.
  @visibleForTesting
  const PhotoCaptureScreen.withInitialCapture({
    required this.foods,
    this.foodSearchResults = const [],
    this.favoriteFoodIds = const {},
    this.recentFoods = const [],
    this.recentFoodSearchResults = const [],
    this.frequentFoodSearchResults = const [],
    this.recentMealSuggestions = const [],
    required this.initialImageBytes,
    required this.initialOcrText,
    this.initialBarcode,
    this.crossCheckedProduct,
    this.mode = PhotoCaptureMode.food,
    super.key,
  });

  final List<Food> foods;
  final List<FoodSearchResult> foodSearchResults;
  final Set<String> favoriteFoodIds;
  final List<Food> recentFoods;
  final List<FoodSearchResult> recentFoodSearchResults;
  final List<FoodSearchResult> frequentFoodSearchResults;
  final List<RecentMealSuggestion> recentMealSuggestions;

  @visibleForTesting
  final Uint8List? initialImageBytes;

  @visibleForTesting
  final String? initialOcrText;

  /// The barcode that led to a focused Shopping Guard label capture.
  ///
  /// It is intentionally retained for the explicitly saved local label
  /// review, even if OCR later finds a second barcode in the label photo.
  final String? initialBarcode;

  /// The exact catalog product resolved for [initialBarcode]. It is optional
  /// so direct/manual label capture remains label-only.
  final Food? crossCheckedProduct;

  final PhotoCaptureMode mode;

  @override
  ConsumerState<PhotoCaptureScreen> createState() => _PhotoCaptureScreenState();
}

/// Returns the exact label-history verdict that may be saved for the currently
/// loaded app state. A missing snapshot means loading or unavailable storage,
/// so no history action is offered. A loaded app without a profile is retained
/// as an explicitly unconfigured local check rather than being mistaken for a
/// loading state.
LabelSafetyAssessment? labelHistoryAssessment(
  AppSnapshot? snapshot,
  String labelText, {
  LiveLabelOcrProof? liveOcrProof,
}) {
  if (snapshot == null) return null;
  final profile = snapshot.profile;
  if (profile == null) {
    return LabelSafetyAssessment(
      verdict: ShoppingVerdict.notConfigured,
      matchedProfiles: {},
      matchedTerms: {},
    );
  }
  return const FoodSafetyScreening().assessLabelText(
    labelText,
    profile,
    liveOcrProof: liveOcrProof,
  );
}

/// Produces a display-only preview of the authoritative combined save.
///
/// It deliberately requires the original product/barcode binding and uses the
/// same conservative combiner as persistence. The repository re-screens both
/// inputs on save, so this preview never acts as evidence or a final verdict.
@visibleForTesting
ShoppingGuardVerdictCombination? crossCheckedShoppingPreview({
  required AppSnapshot? snapshot,
  required Food? product,
  required String? barcode,
  required String labelText,
  LiveLabelOcrProof? liveOcrProof,
  ShoppingGuardSamePackageAttestation? samePackageAttestation,
  Iterable<LabelCompletenessReason> additionalLabelIncompletenessReasons =
      const [],
}) {
  final boundProduct = crossCheckedShoppingProduct(
    product: product,
    barcode: barcode,
  );
  if (snapshot == null || boundProduct == null) return null;
  final profile = snapshot.profile;
  final barcodeContextProof = _proofBoundToCrossCheckedBarcode(
    liveOcrProof: liveOcrProof,
    barcode: barcode,
  );
  final hasSamePackageAttestation =
      barcodeContextProof != null &&
      barcode != null &&
      samePackageAttestation?.confirms(
            proof: barcodeContextProof,
            barcode: barcode,
            labelText: labelText,
          ) ==
          true;
  final productAssessment = profile == null
      ? const ShoppingAssessment(
          verdict: ShoppingVerdict.notConfigured,
          matchedProfiles: <String>{},
          matchedTags: <String>{},
        )
      : const FoodSafetyScreening().assess(boundProduct, profile);
  final assessedLabel = labelHistoryAssessment(
    snapshot,
    labelText,
    liveOcrProof: barcodeContextProof,
  );
  if (assessedLabel == null) return null;
  final attestedLabel =
      !hasSamePackageAttestation &&
          assessedLabel.verdict == ShoppingVerdict.noListedAllergens
      ? LabelSafetyAssessment(
          verdict: ShoppingVerdict.unclear,
          matchedProfiles: assessedLabel.matchedProfiles,
          matchedTerms: assessedLabel.matchedTerms,
          hasUnsupportedEatingProfile:
              assessedLabel.hasUnsupportedEatingProfile,
          incompletenessReasons: {
            ...assessedLabel.incompletenessReasons,
            LabelCompletenessReason.samePackageNotConfirmed,
          },
        )
      : assessedLabel;
  final additionalReasons = additionalLabelIncompletenessReasons.toSet();
  final labelAssessment =
      attestedLabel.verdict == ShoppingVerdict.unclear &&
          additionalReasons.isNotEmpty
      ? LabelSafetyAssessment(
          verdict: attestedLabel.verdict,
          matchedProfiles: attestedLabel.matchedProfiles,
          matchedTerms: attestedLabel.matchedTerms,
          hasUnsupportedEatingProfile:
              attestedLabel.hasUnsupportedEatingProfile,
          incompletenessReasons: {
            ...attestedLabel.incompletenessReasons,
            ...additionalReasons,
          },
        )
      : attestedLabel;
  return const ShoppingGuardVerdictCombiner().combine(
    barcodeProduct: productAssessment,
    label: labelAssessment,
  );
}

/// A product-and-label preview may use a live proof only when the proof was
/// issued with the same original scanned barcode context. That context does
/// not prove physical package identity; persistence also requires a separate
/// explicit same-package attestation before it can retain a label all-clear.
@visibleForTesting
LiveLabelOcrProof? proofBoundToCrossCheckedBarcode({
  required LiveLabelOcrProof? liveOcrProof,
  required String? barcode,
}) => _proofBoundToCrossCheckedBarcode(
  liveOcrProof: liveOcrProof,
  barcode: barcode,
);

LiveLabelOcrProof? _proofBoundToCrossCheckedBarcode({
  required LiveLabelOcrProof? liveOcrProof,
  required String? barcode,
}) {
  if (liveOcrProof == null || barcode == null) return null;
  try {
    return liveOcrProof.matchesCaptureContextBarcode(barcode)
        ? liveOcrProof
        : null;
  } on ArgumentError {
    return null;
  }
}

/// Keeps a domain-issued live OCR proof only while it still describes the
/// exact, fresh text a person can see and has not been combined with another
/// capture or edited locally.
///
/// This screen never creates or repairs [LiveLabelOcrProof]. A static
/// photo, manually entered text, and any mixed OCR session deliberately pass
/// no evidence to [FoodSafetyScreening], which leaves a no-match result
/// unclear.
@visibleForTesting
LiveLabelOcrProof? liveOcrProofForVisibleText({
  required String visibleText,
  required LiveLabelOcrProof? liveOcrProof,
  required bool wasManuallyEdited,
  required bool isMixedCapture,
  DateTime? checkedAt,
}) {
  if (liveOcrProof == null || wasManuallyEdited || isMixedCapture) {
    return null;
  }
  final now = (checkedAt ?? DateTime.now()).toUtc();
  final capturedAt = liveOcrProof.capturedAt.toUtc();
  if (capturedAt.isAfter(now) ||
      now.difference(capturedAt) > ShoppingScan.maximumLiveProofAge) {
    return null;
  }
  return liveOcrProof.matchesText(visibleText) ? liveOcrProof : null;
}

String _consensusGuidance(
  AppLocalizations l10n,
  LabelOcrConsensusResult result,
) {
  final guidance = switch (result.acceptedViewCount) {
    0 => l10n.photoCaptureOcrGuidanceNoText,
    1 => l10n.photoCaptureOcrGuidanceOneView(LabelOcrConsensus.maximumViews),
    _ when result.canAddView => l10n.photoCaptureOcrGuidancePartialViews(
      result.acceptedViewCount,
      LabelOcrConsensus.maximumViews,
    ),
    _ => l10n.photoCaptureOcrGuidanceFullViews(LabelOcrConsensus.maximumViews),
  };
  if (result.omittedLineCount == 0) return guidance;
  return '$guidance ${l10n.photoCaptureOcrCharacterLimit(LabelOcrConsensus.maximumTotalCharacters)}';
}

class _PhotoCaptureScreenState extends ConsumerState<PhotoCaptureScreen> {
  final _picker = ImagePicker();
  final _ocrText = TextEditingController();
  final _ocrConsensus = LabelOcrConsensus();
  final List<String> _ocrViews = [];
  Uint8List? _imageBytes;
  String? _barcode;
  NutritionLabelDraft? _labelDraft;
  LabelOcrConsensusResult? _consensusResult;
  LiveLabelOcrProof? _liveOcrProof;
  Set<LabelCompletenessReason> _liveOcrIncompletenessReasons = const {};
  List<AiFoodEstimate> _estimates = const [];
  var _busy = false;
  var _savingLabelReview = false;
  var _applyingConsensus = false;
  var _ocrTextWasManuallyEdited = false;
  var _isMixedLabelCapture = false;
  ShoppingGuardSamePackageAttestation? _samePackageAttestation;
  String? _error;

  bool get _isShoppingGuardLabelCapture =>
      widget.mode == PhotoCaptureMode.shoppingGuardLabel;

  Food? get _crossCheckedProduct => crossCheckedShoppingProduct(
    product: widget.crossCheckedProduct,
    barcode: _barcode,
  );

  LiveLabelOcrProof? get _visibleLiveOcrProof => liveOcrProofForVisibleText(
    visibleText: _ocrText.text,
    liveOcrProof: _liveOcrProof,
    wasManuallyEdited: _ocrTextWasManuallyEdited,
    isMixedCapture: _isMixedLabelCapture,
  );

  @override
  void initState() {
    super.initState();
    _barcode = widget.initialBarcode;
    final initialImageBytes = widget.initialImageBytes;
    if (initialImageBytes == null) return;
    _imageBytes = initialImageBytes;
    _ocrText.text = widget.initialOcrText ?? '';
    _labelDraft = const NutritionLabelParser().parse(_ocrText.text);
  }

  @override
  void dispose() {
    _ocrText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controllerState = ref.watch(carePilotControllerProvider);
    final snapshot = controllerState.hasValue ? controllerState.value : null;
    final liveOcrProof = _visibleLiveOcrProof;
    final labelSafety = labelHistoryAssessment(
      snapshot,
      _ocrText.text,
      liveOcrProof: liveOcrProof,
    );
    final crossCheckedProduct = _crossCheckedProduct;
    final additionalLabelIncompletenessReasons = liveOcrProof == null
        ? _liveOcrIncompletenessReasons
        : const <LabelCompletenessReason>[];
    final crossCheckedPreview = crossCheckedShoppingPreview(
      snapshot: snapshot,
      product: crossCheckedProduct,
      barcode: _barcode,
      labelText: _ocrText.text,
      liveOcrProof: liveOcrProof,
      samePackageAttestation: _samePackageAttestation,
      additionalLabelIncompletenessReasons:
          additionalLabelIncompletenessReasons,
    );
    final isCrossCheckedCapture = crossCheckedProduct != null;
    final hasSamePackageAttestation =
        liveOcrProof != null &&
        _barcode != null &&
        _samePackageAttestation?.confirms(
              proof: liveOcrProof,
              barcode: _barcode!,
              labelText: _ocrText.text,
            ) ==
            true;
    final inputLocked = _busy || _savingLabelReview;
    return PopScope(
      key: const Key('photo-capture-pop-scope'),
      canPop: !inputLocked,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isShoppingGuardLabelCapture
                ? l10n.shoppingGuardLabelCaptureTitle
                : l10n.photoCaptureTitle,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  _isShoppingGuardLabelCapture
                      ? l10n.shoppingGuardLabelCapturePrivacyNotice
                      : l10n.photoCaptureLocalPrivacyNotice,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: inputLocked
                        ? null
                        : () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(l10n.photoCaptureCamera),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: inputLocked
                        ? null
                        : () => _pick(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(l10n.photoCaptureGallery),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('photo-capture-live-label-scan'),
              onPressed: inputLocked ? null : _scanLabelLive,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(l10n.photoCaptureLiveLabelScan),
            ),
            if (_isShoppingGuardLabelCapture && _barcode != null) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.qr_code),
                  title: Text(l10n.photoCaptureBarcodeTitle(_barcode!)),
                  subtitle: Text(
                    isCrossCheckedCapture
                        ? l10n.shoppingGuardCrossCheckCaptureNotice
                        : l10n.shoppingGuardLabelCaptureBarcodeNotice,
                  ),
                ),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator.adaptive()),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_error!),
                ),
              ),
            ],
            if (_imageBytes != null) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.memory(
                  _imageBytes!,
                  height: 260,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_imageBytes != null || _ocrText.text.isNotEmpty) ...[
              if (!_isShoppingGuardLabelCapture && _barcode != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.qr_code),
                    title: Text(l10n.photoCaptureBarcodeTitle(_barcode!)),
                    subtitle: Text(
                      snapshot?.openFoodFactsEnabled == true
                          ? l10n.photoCaptureBarcodeCacheThenOptionalOnline
                          : l10n.photoCaptureBarcodeLocalOnly,
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: inputLocked ? null : _lookupBarcode,
                      child: Text(l10n.photoCaptureSearchBarcode),
                    ),
                  ),
                ),
              if (_consensusResult != null && liveOcrProof == null) ...[
                const SizedBox(height: 8),
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.photoCaptureLabelViews(
                            _consensusResult!.acceptedViewCount,
                            LabelOcrConsensus.maximumViews,
                          ),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(_consensusGuidance(l10n, _consensusResult!)),
                        if (_consensusResult!.canAddView) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: inputLocked
                                ? null
                                : () => _pick(
                                    ImageSource.camera,
                                    additionalView: true,
                                  ),
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: Text(l10n.photoCaptureAddLabelView),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              TextField(
                controller: _ocrText,
                enabled: !inputLocked,
                minLines: 5,
                maxLines: 12,
                maxLength: LabelOcrConsensus.maximumCharactersPerView,
                onChanged: (_) => _parseEditedOcr(),
                decoration: InputDecoration(
                  labelText: l10n.photoCaptureOcrTextLabel,
                  alignLabelWithHint: true,
                ),
              ),
              if (labelSafety != null) ...[
                const SizedBox(height: 8),
                if (crossCheckedPreview != null)
                  _CrossCheckedLabelReviewCard(combination: crossCheckedPreview)
                else
                  _LabelSafetyCard(
                    assessment: labelSafety,
                    additionalIncompletenessReasons:
                        additionalLabelIncompletenessReasons,
                  ),
                if (isCrossCheckedCapture)
                  ShoppingGuardSamePackageConfirmation(
                    liveOcrProof: liveOcrProof,
                    barcode: _barcode,
                    labelText: _ocrText.text,
                    confirmed: hasSamePackageAttestation,
                    enabled: !inputLocked,
                    onChanged: (attestation) =>
                        setState(() => _samePackageAttestation = attestation),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: inputLocked ? null : _confirmAndSaveLabelReview,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(
                    _savingLabelReview
                        ? l10n.photoCaptureSavingLabelReview
                        : isCrossCheckedCapture
                        ? l10n.photoCaptureSaveCrossCheckedReview
                        : l10n.photoCaptureSaveLabelReview,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    isCrossCheckedCapture
                        ? l10n.photoCaptureSaveCrossCheckedReviewHint
                        : l10n.photoCaptureSaveLabelReviewHint,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
              if (labelSafety == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    l10n.photoCaptureLabelReviewUnavailable,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (!_isShoppingGuardLabelCapture &&
                  (_labelDraft?.recognizedNutrientCount ?? 0) > 0)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(
                      l10n.photoCaptureNutrientCandidates(
                        _labelDraft!.recognizedNutrientCount,
                      ),
                    ),
                    subtitle: Text(l10n.photoCaptureNutrientCandidatesHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: inputLocked ? null : _openLabelReview,
                  ),
                ),
              if (!_isShoppingGuardLabelCapture) ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed:
                      inputLocked ||
                          _imageBytes == null ||
                          snapshot?.externalAiEnabled != true
                      ? null
                      : _confirmAndAnalyze,
                  icon: const Icon(Icons.psychology_outlined),
                  label: Text(l10n.photoCaptureAnalyzeMeal),
                ),
                if (_imageBytes == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l10n.photoCaptureAiNeedsPhoto,
                      style: const TextStyle(fontSize: 12),
                    ),
                  )
                else if (snapshot?.externalAiEnabled != true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l10n.photoCaptureAiDisabled,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ],
            if (!_isShoppingGuardLabelCapture && _estimates.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                l10n.photoCaptureAiCandidates,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              ..._estimates.map(
                (estimate) => Card(
                  child: ListTile(
                    title: Text(estimate.name),
                    subtitle: Text(
                      l10n.photoCaptureEstimateDetails(
                        estimate.minimumGrams.round(),
                        estimate.maximumGrams.round(),
                        (estimate.confidence * 100).round(),
                      ),
                    ),
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: inputLocked ? null : _reviewMeal,
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(l10n.photoCaptureConfirmFoods),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pick(ImageSource source, {bool additionalView = false}) async {
    // Set the gate before invoking the platform picker. The picker itself is
    // asynchronous, so waiting until it returns would allow two rapid taps to
    // start competing capture flows.
    if (_busy || _savingLabelReview) return;
    final l10n = AppLocalizations.of(context)!;
    if (additionalView &&
        (_consensusResult?.canAddView == false ||
            _ocrViews.length >= LabelOcrConsensus.maximumViews)) {
      setState(() => _error = l10n.photoCaptureMaximumLabelViewsReached);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      if (additionalView) _invalidateLiveOcrProofForMixedCapture();
    });
    XFile? image;
    TextRecognizer? recognizer;
    MobileScannerController? scanner;
    try {
      image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty ||
          bytes.length > FoodExtractionService.maximumImageBytes) {
        if (mounted) {
          setState(() => _error = l10n.photoCaptureImageInvalid);
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        if (!additionalView) {
          _imageBytes = bytes;
          _barcode = barcodeAfterPrimaryCaptureReset(
            mode: widget.mode,
            initialBarcode: widget.initialBarcode,
          );
          _labelDraft = null;
          _estimates = const [];
          _ocrViews.clear();
          _consensusResult = null;
          _ocrText.clear();
          _resetLiveOcrProof();
        }
      });
      recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      scanner = MobileScannerController(
        formats: const [
          BarcodeFormat.ean8,
          BarcodeFormat.ean13,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
        ],
      );
      final results = await Future.wait<Object?>([
        recognizer.processImage(InputImage.fromFilePath(image.path)),
        scanner.analyzeImage(image.path).catchError((_) => null),
      ]);
      final recognized = results[0]! as RecognizedText;
      final capture = results[1] as BarcodeCapture?;
      final code = capture?.barcodes
          .map((barcode) => barcode.rawValue)
          .whereType<String>()
          .where((value) => RegExp(r'^\d{8,14}$').hasMatch(value))
          .firstOrNull;
      final result = _ocrConsensus.fuse([..._ocrViews, recognized.text]);
      if (!mounted) return;
      if (result.oversizedViewCount > 0 &&
          recognized.text.trim().length >
              LabelOcrConsensus.maximumCharactersPerView) {
        setState(() => _error = l10n.photoCaptureOcrTextTooLong);
        return;
      }
      if (recognized.text.trim().isEmpty) {
        setState(() => _error = l10n.photoCaptureOcrNoText);
        return;
      }
      _ocrViews.add(recognized.text);
      _applyConsensus(_ocrConsensus.fuse(_ocrViews));
      setState(() {
        _barcode = barcodeAfterCaptureRecognition(
          mode: widget.mode,
          currentBarcode: _barcode,
          recognizedBarcode: code,
        );
        _labelDraft = const NutritionLabelParser().parse(_ocrText.text);
      });
    } on Object catch (_) {
      if (mounted) {
        setState(() {
          _error = l10n.photoCaptureRecognitionFailed;
        });
      }
    } finally {
      if (recognizer != null) await recognizer.close();
      if (scanner != null) await scanner.dispose();
      if (image != null) await _deleteTemporaryFile(image.path);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanLabelLive() async {
    if (_busy || _savingLabelReview) return;
    final l10n = AppLocalizations.of(context)!;
    final currentText = _ocrText.text.trim();
    final additionalView = currentText.isNotEmpty;
    final currentViewCount = _ocrViews.isEmpty && additionalView
        ? 1
        : _ocrViews.length;
    if (additionalView &&
        (currentViewCount >= LabelOcrConsensus.maximumViews ||
            _consensusResult?.canAddView == false)) {
      setState(() => _error = l10n.photoCaptureMaximumLabelViewsReached);
      return;
    }
    if (additionalView) {
      setState(_invalidateLiveOcrProofForMixedCapture);
    }
    final scan = await Navigator.of(context).push<LiveLabelOcrScan>(
      MaterialPageRoute(
        builder: (_) => LiveLabelOcrScannerScreen(
          captureContextBarcode: _isShoppingGuardLabelCapture
              ? widget.initialBarcode
              : null,
        ),
      ),
    );
    if (!mounted || scan == null || scan.text.trim().isEmpty) return;
    setState(() {
      _error = null;
      if (!additionalView) {
        _imageBytes = null;
        _barcode = barcodeAfterPrimaryCaptureReset(
          mode: widget.mode,
          initialBarcode: widget.initialBarcode,
        );
        _labelDraft = null;
        _estimates = const [];
        _ocrViews.clear();
        _consensusResult = null;
        _ocrText.clear();
        _resetLiveOcrProof();
        _ocrViews.add(scan.text);
        _consensusResult = _ocrConsensus.fuse(_ocrViews);
        _applyDirectLiveScan(scan);
      } else {
        if (_ocrViews.isEmpty) _ocrViews.add(currentText);
        _ocrViews.add(scan.text);
        _applyConsensus(_ocrConsensus.fuse(_ocrViews));
      }
      _labelDraft = const NutritionLabelParser().parse(_ocrText.text);
    });
  }

  void _parseEditedOcr() {
    if (!_applyingConsensus) {
      _liveOcrProof = null;
      _liveOcrIncompletenessReasons = const {
        LabelCompletenessReason.manuallyEditedText,
      };
      _ocrTextWasManuallyEdited = true;
      _samePackageAttestation = null;
      final edited = _ocrText.text.trim();
      _ocrViews
        ..clear()
        ..addAll(edited.isEmpty ? const [] : [edited]);
      _consensusResult = _ocrConsensus.fuse(_ocrViews);
    }
    final draft = const NutritionLabelParser().parse(_ocrText.text);
    setState(() {
      _labelDraft = draft;
      _barcode = barcodeAfterCaptureRecognition(
        mode: widget.mode,
        currentBarcode: _barcode,
        recognizedBarcode: draft.barcode,
      );
    });
  }

  void _applyConsensus(LabelOcrConsensusResult result) {
    _liveOcrProof = null;
    _liveOcrIncompletenessReasons = const {};
    _samePackageAttestation = null;
    _applyingConsensus = true;
    _ocrText.text = result.text;
    _applyingConsensus = false;
    _consensusResult = result;
  }

  void _applyDirectLiveScan(LiveLabelOcrScan scan) {
    _applyingConsensus = true;
    _ocrText.text = scan.text;
    _applyingConsensus = false;
    _liveOcrProof = scan.completenessProof;
    _liveOcrIncompletenessReasons = scan.incompletenessReasons;
    _samePackageAttestation = null;
  }

  void _resetLiveOcrProof() {
    _liveOcrProof = null;
    _liveOcrIncompletenessReasons = const {};
    _ocrTextWasManuallyEdited = false;
    _isMixedLabelCapture = false;
    _samePackageAttestation = null;
  }

  void _invalidateLiveOcrProofForMixedCapture() {
    _liveOcrProof = null;
    _liveOcrIncompletenessReasons = const {
      LabelCompletenessReason.noCompletenessEvidence,
    };
    _isMixedLabelCapture = true;
    _samePackageAttestation = null;
  }

  Future<void> _lookupBarcode() async {
    if (_busy || _savingLabelReview) return;
    final l10n = AppLocalizations.of(context)!;
    final code = _barcode;
    if (code == null) return;
    setState(() => _busy = true);
    try {
      final lookup = await ref
          .read(carePilotControllerProvider.notifier)
          .lookupBarcode(code);
      if (!mounted) return;
      if (lookup == null) {
        setState(() => _error = l10n.photoCaptureBarcodeNotFound);
        return;
      }
      final Food? food;
      switch (lookup) {
        case LocalBarcodeFoodLookup(food: final localFood):
          food = localFood;
        case OpenFoodFactsBarcodeLookup(:final candidate):
          food = await showDialog<Food>(
            context: context,
            builder: (dialogContext) =>
                reviewedOpenFoodFactsBarcodeDialog(dialogContext, candidate),
          );
      }
      if (!mounted) return;
      if (food == null) return;
      Navigator.pop(context, [photoFallbackMealItem(food)]);
    } on Object catch (_) {
      if (mounted) {
        setState(() => _error = l10n.photoCaptureBarcodeLookupFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLabelReview() async {
    final food = await showDialog<Food>(
      context: context,
      builder: (_) => ManualFoodDialog(initialDraft: _labelDraft),
    );
    if (food != null && mounted) {
      Navigator.pop(context, [photoFallbackMealItem(food)]);
    }
  }

  Future<void> _confirmAndSaveLabelReview() async {
    if (_savingLabelReview || _busy) return;
    final l10n = AppLocalizations.of(context)!;
    FocusScope.of(context).unfocus();
    final controllerState = ref.read(carePilotControllerProvider);
    final snapshot = controllerState.hasValue ? controllerState.value : null;
    if (snapshot == null) {
      setState(() => _error = l10n.photoCaptureLabelReviewUnavailable);
      return;
    }
    late final String text;
    try {
      text = ShoppingScan.validateCapturedLabelText(_ocrText.text);
    } on ArgumentError {
      setState(() => _error = l10n.photoCaptureLabelTextInvalid);
      return;
    }
    final liveOcrProof = _visibleLiveOcrProof;
    final assessment = labelHistoryAssessment(
      snapshot,
      text,
      liveOcrProof: liveOcrProof,
    );
    if (assessment == null) {
      setState(() => _error = l10n.photoCaptureLabelReviewUnavailable);
      return;
    }
    final crossCheckedProduct = _crossCheckedProduct;
    final crossCheckedBarcode = _barcode;
    final isCrossCheckedCapture =
        crossCheckedProduct != null && crossCheckedBarcode != null;
    setState(() => _savingLabelReview = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            isCrossCheckedCapture
                ? l10n.photoCaptureSaveCrossCheckedReviewTitle
                : l10n.photoCaptureSaveLabelReviewTitle,
          ),
          content: Text(
            isCrossCheckedCapture
                ? l10n.photoCaptureSaveCrossCheckedReviewDetail
                : l10n.photoCaptureSaveLabelReviewDetail,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.photoCaptureDoNotSave),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.saveLocally),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      final exactLiveOcrProof = liveOcrProofForVisibleText(
        visibleText: text,
        liveOcrProof: liveOcrProof,
        wasManuallyEdited: _ocrTextWasManuallyEdited,
        isMixedCapture: _isMixedLabelCapture,
      );
      final controller = ref.read(carePilotControllerProvider.notifier);
      if (crossCheckedProduct != null && crossCheckedBarcode != null) {
        await controller.saveShoppingCrossCheckedScan(
          product: crossCheckedProduct,
          barcode: crossCheckedBarcode,
          capturedLabelText: text,
          liveOcrProof: exactLiveOcrProof,
          samePackageAttestation: _samePackageAttestation,
        );
      } else {
        await controller.saveShoppingLabelScan(
          capturedLabelText: text,
          liveOcrProof: exactLiveOcrProof,
          barcode: _barcode,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCrossCheckedCapture
                  ? l10n.photoCaptureCrossCheckedReviewSaved
                  : l10n.photoCaptureLabelReviewSaved,
            ),
          ),
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _error = l10n.photoCaptureLabelReviewSaveFailed);
      }
    } finally {
      if (mounted) setState(() => _savingLabelReview = false);
    }
  }

  Future<void> _confirmAndAnalyze() async {
    if (_busy || _savingLabelReview) return;
    final bytes = _imageBytes;
    if (bytes == null) return;
    FocusScope.of(context).unfocus();
    final recognizedText = _ocrText.text;
    final ocrLength = recognizedText.trim().length.clamp(
      0,
      LabelOcrConsensus.maximumTotalCharacters,
    );
    final l10n = AppLocalizations.of(context)!;
    final controllerState = ref.read(carePilotControllerProvider);
    final snapshot = controllerState.hasValue ? controllerState.value : null;
    final endpoint = Uri.tryParse(snapshot?.externalAiEndpoint ?? '');
    final usesLocalModel =
        endpoint != null && FoodExtractionService.isLocalEndpoint(endpoint);
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            usesLocalModel
                ? l10n.photoLocalAiPayloadConsentTitle
                : l10n.photoAiPayloadConsentTitle,
          ),
          content: Text(
            usesLocalModel
                ? l10n.photoLocalAiPayloadConsentDetail(
                    (bytes.length / 1024).round(),
                    ocrLength,
                  )
                : l10n.photoAiPayloadConsentDetail(
                    (bytes.length / 1024).round(),
                    ocrLength,
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                usesLocalModel
                    ? l10n.photoLocalAiPayloadConsentDeny
                    : l10n.photoAiPayloadConsentDeny,
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                usesLocalModel
                    ? l10n.photoLocalAiPayloadConsentApprove
                    : l10n.photoAiPayloadConsentApprove,
              ),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      setState(() => _error = null);
      final estimates = await ref
          .read(carePilotControllerProvider.notifier)
          .analyzeFoodPhoto(bytes, recognizedText: recognizedText);
      if (mounted) setState(() => _estimates = estimates);
    } on Object catch (_) {
      if (mounted) {
        setState(() {
          _error = l10n.photoCaptureAnalysisFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewMeal() async {
    final controller = ref.read(carePilotControllerProvider.notifier);
    final items = await showDialog<List<MealItem>>(
      context: context,
      builder: (_) => PhotoMealReviewDialog(
        estimates: _estimates,
        localFoodSearch: controller.searchFoods,
        frequentFoodSearchResults: widget.frequentFoodSearchResults,
        returnItemsToMeal: true,
      ),
    );
    if (mounted && items != null) Navigator.pop(context, items);
  }

  Future<void> _deleteTemporaryFile(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // ImagePicker may already have cleaned its cache entry.
    }
  }
}

class _CrossCheckedLabelReviewCard extends StatelessWidget {
  const _CrossCheckedLabelReviewCard({required this.combination});

  final ShoppingGuardVerdictCombination combination;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final productSource = combination.barcodeProductSource!;
    final labelSource = combination.labelSource!;
    final hasDisagreement = combination.hasVerdictDisagreement;
    final hasUnsupportedEatingProfile = combination.hasUnsupportedEatingProfile;
    final showsUnsupportedEatingProfileAsPrimary =
        hasUnsupportedEatingProfile &&
        !hasDisagreement &&
        combination.verdict != ShoppingVerdict.conflict;
    final (icon, color) = switch (combination.verdict) {
      ShoppingVerdict.conflict => (
        Icons.warning_amber_rounded,
        Theme.of(context).colorScheme.errorContainer,
      ),
      ShoppingVerdict.noListedAllergens => (
        Icons.check_circle_outline,
        Theme.of(context).colorScheme.primaryContainer,
      ),
      _ => (
        Icons.help_outline,
        Theme.of(context).colorScheme.secondaryContainer,
      ),
    };
    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasDisagreement
                        ? l10n.shoppingGuardCrossCheckDisagreementTitle
                        : showsUnsupportedEatingProfileAsPrimary
                        ? l10n.foodSafetyUnsupportedEatingProfileTitle
                        : l10n.shoppingGuardCrossCheckPreviewTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              hasDisagreement
                  ? l10n.shoppingGuardCrossCheckDisagreementDetail
                  : showsUnsupportedEatingProfileAsPrimary
                  ? l10n.foodSafetyUnsupportedEatingProfileDetail
                  : l10n.shoppingGuardCrossCheckPreviewDetail,
            ),
            if (hasUnsupportedEatingProfile &&
                !showsUnsupportedEatingProfileAsPrimary) ...[
              const SizedBox(height: 6),
              Text(l10n.foodSafetyUnsupportedEatingProfileDetail),
            ],
            const SizedBox(height: 12),
            ShoppingGuardCrossCheckSourceBreakdown(
              productVerdict: productSource.verdict,
              productMatchedTerms: productSource.matchedTerms,
              labelVerdict: labelSource.verdict,
              labelMatchedTerms: labelSource.matchedTerms,
              labelIncompletenessReasons: labelSource.incompletenessReasons,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows source-specific evidence without allowing one source to mask another.
class ShoppingGuardCrossCheckSourceBreakdown extends StatelessWidget {
  const ShoppingGuardCrossCheckSourceBreakdown({
    required this.productVerdict,
    required this.productMatchedTerms,
    required this.labelVerdict,
    required this.labelMatchedTerms,
    required this.labelIncompletenessReasons,
    super.key,
  });

  final ShoppingVerdict productVerdict;
  final Iterable<String> productMatchedTerms;
  final ShoppingVerdict labelVerdict;
  final Iterable<String> labelMatchedTerms;
  final Iterable<LabelCompletenessReason> labelIncompletenessReasons;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final productTerms = productMatchedTerms.toList(growable: false);
    final labelTerms = labelMatchedTerms.toList(growable: false);
    final labelReasons = localizedLabelIncompletenessReasons(
      l10n,
      labelIncompletenessReasons,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.shoppingGuardCrossCheckSourceSummary(
            l10n.shoppingGuardCrossCheckProductSource,
            shoppingGuardVerdictLabel(l10n, productVerdict),
          ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (productTerms.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            l10n.shoppingGuardCrossCheckProductTerms(productTerms.join(', ')),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          l10n.shoppingGuardCrossCheckSourceSummary(
            l10n.shoppingGuardCrossCheckLabelSource,
            shoppingGuardVerdictLabel(l10n, labelVerdict),
          ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (labelTerms.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(l10n.shoppingGuardCrossCheckLabelTerms(labelTerms.join(', '))),
        ],
        if (labelReasons.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(l10n.shoppingGuardCrossCheckLabelUncertainty(labelReasons)),
        ],
      ],
    );
  }
}

class _LabelSafetyCard extends StatelessWidget {
  const _LabelSafetyCard({
    required this.assessment,
    this.additionalIncompletenessReasons = const [],
  });

  final LabelSafetyAssessment assessment;
  final Iterable<LabelCompletenessReason> additionalIncompletenessReasons;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final unclearDetail = labelIncompletenessDetail(l10n, {
      ...assessment.incompletenessReasons,
      ...additionalIncompletenessReasons,
    });
    final hasUnsupportedEatingProfile = assessment.hasUnsupportedEatingProfile;
    final (icon, title, detail) =
        hasUnsupportedEatingProfile &&
            assessment.verdict != ShoppingVerdict.conflict
        ? (
            Icons.help_outline,
            l10n.foodSafetyUnsupportedEatingProfileTitle,
            l10n.foodSafetyUnsupportedEatingProfileDetail,
          )
        : switch (assessment.verdict) {
            ShoppingVerdict.conflict => (
              Icons.warning_amber_rounded,
              l10n.photoCaptureSafetyConflictTitle,
              assessment.isTraceMatch
                  ? l10n.photoCaptureSafetyConflictTraceDetail
                  : l10n.photoCaptureSafetyConflictDetail,
            ),
            ShoppingVerdict.notConfigured => (
              Icons.tune_outlined,
              l10n.photoCaptureSafetyProfileNotConfiguredTitle,
              l10n.photoCaptureSafetyProfileNotConfiguredDetail,
            ),
            ShoppingVerdict.noListedAllergens => (
              Icons.check_circle_outline,
              l10n.shoppingGuardHistoryNoListedAllergens,
              l10n.shoppingGuardNoListedAllergensDetail,
            ),
            _ => (
              Icons.help_outline,
              l10n.photoCaptureSafetyUnclearTitle,
              unclearDetail,
            ),
          };
    final color = switch (assessment.verdict) {
      ShoppingVerdict.conflict => Theme.of(context).colorScheme.errorContainer,
      ShoppingVerdict.noListedAllergens => Theme.of(
        context,
      ).colorScheme.primaryContainer,
      _ => Theme.of(context).colorScheme.secondaryContainer,
    };
    return Card(
      color: color,
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(
          hasUnsupportedEatingProfile &&
                  assessment.verdict == ShoppingVerdict.conflict
              ? '$detail\n${l10n.foodSafetyUnsupportedEatingProfileDetail}'
              : detail,
        ),
      ),
    );
  }
}

/// Returns the most actionable explanation for a yellow label result.
///
/// More than one reason can apply. The explicit order avoids exposing the
/// incidental insertion order of a set and keeps a possible OCR allergen
/// ambiguity ahead of generic missing-proof guidance.
@visibleForTesting
String labelIncompletenessDetail(
  AppLocalizations l10n,
  Iterable<LabelCompletenessReason> incompletenessReasons,
) {
  final reasons = incompletenessReasons.toSet();
  if (reasons.isEmpty) {
    return l10n.photoCaptureSafetyUnclearDetail;
  }
  final primaryReason = _mostActionableLabelIncompletenessReason(reasons);
  if (primaryReason == null) return l10n.photoCaptureSafetyUnclearDetail;
  return switch (primaryReason) {
    LabelCompletenessReason.ambiguousOcrAllergenTerm =>
      l10n.photoCaptureOcrAmbiguousAllergenTerm,
    LabelCompletenessReason.noReadableText =>
      l10n.photoCaptureOcrGuidanceNoText,
    LabelCompletenessReason.unreadableOcrView => l10n.photoCaptureOcrNoText,
    LabelCompletenessReason.oversizedOcrView => l10n.photoCaptureOcrTextTooLong,
    LabelCompletenessReason.ocrLineLimitReached =>
      l10n.photoCaptureOcrLineLimit,
    LabelCompletenessReason.ocrCharacterLimitReached =>
      l10n.photoCaptureOcrCharacterLimit(
        LabelOcrConsensus.maximumTotalCharacters,
      ),
    LabelCompletenessReason.ignoredExcessOcrView =>
      l10n.photoCaptureOcrTooManyViews,
    LabelCompletenessReason.ingredientListStartNotDetected =>
      l10n.photoCaptureOcrMissingIngredientStart,
    LabelCompletenessReason.ingredientListEndNotDetected =>
      l10n.photoCaptureOcrMissingIngredientEnd,
    LabelCompletenessReason.disconnectedOcrFrames =>
      l10n.photoCaptureOcrDisconnectedFrames,
    LabelCompletenessReason.insufficientConsensusViews ||
    LabelCompletenessReason.insufficientStableTokens ||
    LabelCompletenessReason.insufficientTokenStability =>
      l10n.photoCaptureOcrNeedSteadierScan,
    LabelCompletenessReason.evidenceTextMismatch =>
      l10n.photoCaptureOcrTextChanged,
    LabelCompletenessReason.samePackageNotConfirmed =>
      l10n.shoppingGuardSamePackageNotConfirmed,
    LabelCompletenessReason.nonPortableCaptureAttestation =>
      l10n.shoppingGuardNonPortableCaptureAttestation,
    LabelCompletenessReason.manuallyEditedText =>
      l10n.photoCaptureOcrEditedText,
    LabelCompletenessReason.noCompletenessEvidence =>
      l10n.photoCaptureOcrNoLiveProof,
  };
}

/// Formats all persisted label uncertainty reasons without dropping their
/// source-specific detail in a product-and-label cross-check.
String localizedLabelIncompletenessReasons(
  AppLocalizations l10n,
  Iterable<LabelCompletenessReason> reasons,
) {
  final orderedReasons = reasons.toSet().toList()
    ..sort((first, second) => first.index.compareTo(second.index));
  return orderedReasons
      .map((reason) => labelIncompletenessDetail(l10n, {reason}))
      .join('\n');
}

String shoppingGuardVerdictLabel(
  AppLocalizations l10n,
  ShoppingVerdict verdict,
) => switch (verdict) {
  ShoppingVerdict.conflict => l10n.shoppingGuardHistoryConflict,
  ShoppingVerdict.noListedAllergens =>
    l10n.shoppingGuardHistoryNoListedAllergens,
  ShoppingVerdict.unclear => l10n.shoppingGuardHistoryUnclear,
  ShoppingVerdict.notConfigured =>
    l10n.shoppingGuardHistoryProfileNotConfigured,
};

LabelCompletenessReason? _mostActionableLabelIncompletenessReason(
  Set<LabelCompletenessReason> reasons,
) {
  for (final reason in _labelIncompletenessPriority) {
    if (reasons.contains(reason)) return reason;
  }
  return reasons.isEmpty ? null : reasons.first;
}

const _labelIncompletenessPriority = <LabelCompletenessReason>[
  LabelCompletenessReason.ambiguousOcrAllergenTerm,
  LabelCompletenessReason.noReadableText,
  LabelCompletenessReason.unreadableOcrView,
  LabelCompletenessReason.oversizedOcrView,
  LabelCompletenessReason.ocrLineLimitReached,
  LabelCompletenessReason.ocrCharacterLimitReached,
  LabelCompletenessReason.ignoredExcessOcrView,
  LabelCompletenessReason.ingredientListStartNotDetected,
  LabelCompletenessReason.ingredientListEndNotDetected,
  LabelCompletenessReason.disconnectedOcrFrames,
  LabelCompletenessReason.insufficientConsensusViews,
  LabelCompletenessReason.insufficientStableTokens,
  LabelCompletenessReason.insufficientTokenStability,
  LabelCompletenessReason.evidenceTextMismatch,
  LabelCompletenessReason.samePackageNotConfirmed,
  LabelCompletenessReason.nonPortableCaptureAttestation,
  LabelCompletenessReason.manuallyEditedText,
  LabelCompletenessReason.noCompletenessEvidence,
];

/// Confirms an AI photo estimate without allowing it to choose a food record.
///
/// [localFoodSearch] must query the on-device food catalog only. It is invoked
/// after a person types at least two characters, and never by a model estimate
/// on its own.
class PhotoMealReviewDialog extends ConsumerStatefulWidget {
  const PhotoMealReviewDialog({
    required this.estimates,
    required this.localFoodSearch,
    this.frequentFoodSearchResults = const [],
    this.returnItemsToMeal = false,
    super.key,
  });

  final List<AiFoodEstimate> estimates;
  final PhotoMealLocalFoodSearch localFoodSearch;

  /// Locally confirmed, repeat-use suggestions. They remain unselected until
  /// the person includes an AI candidate and taps one explicitly.
  final List<FoodSearchResult> frequentFoodSearchResults;

  /// Returns reviewed items to the encompassing meal draft instead of saving
  /// a separate meal when the dialog came from food capture.
  final bool returnItemsToMeal;

  @override
  ConsumerState<PhotoMealReviewDialog> createState() =>
      _PhotoMealReviewDialogState();
}

class _PhotoMealReviewDialogState extends ConsumerState<PhotoMealReviewDialog> {
  static const _maximumSearchResults = 20;

  late final List<Food?> _selected;
  late final List<TextEditingController> _grams;
  late final List<bool> _autoFilledGrams;
  late final List<TextEditingController> _foodQueries;
  late final List<_PhotoMealFoodSearch> _foodSearches;
  late final List<bool> _included;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    // AI candidates are not selections. A person has to include each row and
    // deliberately select a product from the local catalog search results.
    _selected = List<Food?>.filled(widget.estimates.length, null);
    _grams = List.generate(
      widget.estimates.length,
      (_) => TextEditingController(),
    );
    _autoFilledGrams = List<bool>.filled(widget.estimates.length, false);
    _foodQueries = List.generate(
      widget.estimates.length,
      (_) => TextEditingController(),
    );
    _foodSearches = List.generate(
      widget.estimates.length,
      (_) => _PhotoMealFoodSearch(),
    );
    _included = List<bool>.filled(widget.estimates.length, false);
  }

  @override
  void dispose() {
    for (final search in _foodSearches) {
      search.request++;
    }
    for (final controller in _grams) {
      controller.dispose();
    }
    for (final controller in _foodQueries) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      key: const Key('photo-meal-pop-scope'),
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.photoMealReviewTitle),
        content: IgnorePointer(
          key: const Key('photo-meal-editor'),
          ignoring: _saving,
          child: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.photoMealReviewInstructions),
                  const SizedBox(height: 12),
                  for (var index = 0; index < widget.estimates.length; index++)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            CheckboxListTile(
                              key: Key('photo-meal-include-$index'),
                              contentPadding: EdgeInsets.zero,
                              value: _included[index],
                              title: Text(widget.estimates[index].name),
                              subtitle: Text(
                                l10n.photoMealModelRange(
                                  widget.estimates[index].minimumGrams.round(),
                                  widget.estimates[index].maximumGrams.round(),
                                ),
                              ),
                              onChanged: (value) =>
                                  _setIncluded(index, value ?? false),
                            ),
                            if (_included[index]) ...[
                              if (_frequentFoodResults.isNotEmpty) ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    l10n.mealFrequentlyUsed,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelLarge,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: _frequentFoodResults
                                      .map(
                                        (result) => ActionChip(
                                          key: Key(
                                            'photo-meal-frequent-food-$index-${result.food.id}',
                                          ),
                                          avatar: const Icon(
                                            Icons.repeat,
                                            size: 18,
                                          ),
                                          label: Text(
                                            localizedFoodName(
                                              context,
                                              result.food,
                                            ),
                                          ),
                                          onPressed:
                                              _isFoodSelectedElsewhere(
                                                index,
                                                result.food,
                                              )
                                              ? null
                                              : () => _selectFrequentFood(
                                                  index,
                                                  result,
                                                ),
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                                const SizedBox(height: 8),
                              ],
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  key: Key('photo-meal-copy-candidate-$index'),
                                  onPressed: () =>
                                      _copyCandidateToSearch(index),
                                  icon: const Icon(Icons.content_copy_outlined),
                                  label: Text(
                                    l10n.photoMealCopyCandidateToSearch,
                                  ),
                                ),
                              ),
                              TextField(
                                key: Key('photo-meal-local-search-$index'),
                                controller: _foodQueries[index],
                                maxLength: 80,
                                textInputAction: TextInputAction.search,
                                onChanged: (value) =>
                                    _searchLocalFoods(index, value),
                                decoration: InputDecoration(
                                  labelText: l10n.photoMealLocalFoodSearch,
                                  hintText: l10n.photoMealLocalFoodSearchHint,
                                  helperText:
                                      l10n.photoMealLocalFoodSearchHelper,
                                ),
                              ),
                              _buildSelectedFood(index),
                              _buildSearchResults(index),
                            ] else
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  l10n.photoMealSelectToMap,
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            const SizedBox(height: 8),
                            TextField(
                              key: Key('photo-meal-grams-$index'),
                              controller: _grams[index],
                              enabled: _included[index],
                              onChanged: (_) => _autoFilledGrams[index] = false,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: l10n.photoMealConfirmedAmount,
                                hintText: l10n.photoMealConfirmedAmountHint,
                                suffixText: 'g',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('photo-meal-save'),
            onPressed: _saving ? null : _save,
            child: Text(
              widget.returnItemsToMeal
                  ? l10n.mealConfirm
                  : l10n.photoMealSaveAction,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    FocusScope.of(context).unfocus();
    final items = <MealItem>[];
    final selectedFoodIds = <String>{};
    for (var index = 0; index < widget.estimates.length; index++) {
      if (!_included[index]) continue;
      final food = _selected[index];
      final grams = double.tryParse(_grams[index].text.replaceAll(',', '.'));
      if (food == null ||
          grams == null ||
          !grams.isFinite ||
          grams <= 0 ||
          grams > 5000 ||
          !selectedFoodIds.add(food.id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.photoMealInvalidCandidates)),
        );
        return;
      }
      items.add(MealItem(food: food, grams: grams));
    }
    if (items.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.photoMealNoCandidates)));
      return;
    }
    if (widget.returnItemsToMeal) {
      Navigator.pop(context, List<MealItem>.unmodifiable(items));
      return;
    }
    setState(() => _saving = true);
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final saved = await saveMealEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewMealEntry(items),
        persist: (acknowledgement) => controller.addMeal(
          items,
          label: l10n.photoMealConfirmedLabel,
          acknowledgement: acknowledgement,
        ),
      );
      if (saved && mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.photoMealSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _setIncluded(int index, bool included) {
    final search = _foodSearches[index];
    setState(() {
      _included[index] = included;
      if (!included) {
        search
          ..request += 1
          ..isSearching = false
          ..failed = false
          ..results = const [];
      }
    });
  }

  void _copyCandidateToSearch(int index) {
    final name = widget.estimates[index].name.trim();
    _foodQueries[index].text = name;
    _searchLocalFoods(index, name);
  }

  Future<void> _searchLocalFoods(int index, String value) async {
    final query = value.trim();
    final search = _foodSearches[index];
    final request = ++search.request;
    setState(() {
      // Editing the query always removes the prior mapping. Only tapping a
      // local result below can set it again.
      _setSelectedFood(index, null);
      search
        ..failed = false
        ..results = const []
        ..isSearching = query.runes.length >= 2;
    });
    if (query.runes.length < 2) return;

    try {
      final results = await widget.localFoodSearch(query);
      if (!mounted || request != search.request || !_included[index]) return;
      setState(() {
        search
          ..isSearching = false
          ..results = _boundedUniqueFoods(results);
      });
    } on Object {
      if (!mounted || request != search.request || !_included[index]) return;
      setState(() {
        search
          ..isSearching = false
          ..failed = true
          ..results = const [];
      });
    }
  }

  List<Food> _boundedUniqueFoods(List<Food> foods) {
    final ids = <String>{};
    return foods
        .where((food) => food.id.trim().isNotEmpty && ids.add(food.id))
        .take(_maximumSearchResults)
        .toList(growable: false);
  }

  List<FoodSearchResult> get _frequentFoodResults {
    final seenIds = <String>{};
    return widget.frequentFoodSearchResults
        .where(
          (result) =>
              result.food.id.trim().isNotEmpty &&
              result.food.name.trim().isNotEmpty &&
              result.useCount >= 2 &&
              _validFrequentFoodAmount(result) != null &&
              seenIds.add(result.food.id),
        )
        .take(8)
        .toList(growable: false);
  }

  double? _validFrequentFoodAmount(FoodSearchResult result) {
    final amount = result.lastAmount;
    return result.useCount >= 2 &&
            result.lastUsedAt != null &&
            amount != null &&
            isPlausibleMealEntryQuantity(amount)
        ? amount
        : null;
  }

  bool _hasNonConvertibleSourceServingMetadata(Food food) =>
      food.servingPreset == null &&
      (food.servingSize != null || food.servingQuantity != null);

  Widget _buildSelectedFood(int index) {
    final l10n = AppLocalizations.of(context)!;
    final selected = _selected[index];
    if (selected == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          l10n.photoMealNoLocalFoodSelected,
          key: const Key('photo-meal-no-local-selection'),
          style: const TextStyle(fontSize: 12),
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Chip(
        key: Key('photo-meal-selected-food-$index-${selected.id}'),
        label: Text(
          l10n.photoMealSelectedFood(localizedFoodName(context, selected)),
        ),
        onDeleted: () => setState(() {
          _setSelectedFood(index, null);
          _foodQueries[index].clear();
          _foodSearches[index]
            ..request += 1
            ..isSearching = false
            ..failed = false
            ..results = const [];
        }),
      ),
    );
  }

  Widget _buildSearchResults(int index) {
    final l10n = AppLocalizations.of(context)!;
    final search = _foodSearches[index];
    if (search.isSearching) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(top: 8),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator.adaptive(strokeWidth: 2),
          ),
        ),
      );
    }
    if (search.failed) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.photoMealLocalSearchUnavailable,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }
    if (search.results.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          for (final food in search.results)
            ListTile(
              key: Key('photo-meal-local-food-result-$index-${food.id}'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.search_outlined),
              title: Text(localizedFoodName(context, food)),
              subtitle: Text(l10n.foodEnergyPer100g(food.energyKcal.round())),
              onTap: _isFoodSelectedElsewhere(index, food)
                  ? null
                  : () => _selectFood(index, food),
            ),
        ],
      ),
    );
  }

  void _selectFood(int index, Food food) {
    if (_isFoodSelectedElsewhere(index, food)) return;
    setState(() {
      _setSelectedFood(index, food);
      _foodQueries[index].text = localizedFoodName(context, food);
      _foodSearches[index]
        ..request += 1
        ..isSearching = false
        ..failed = false
        ..results = const [];
    });
  }

  void _selectFrequentFood(int index, FoodSearchResult result) {
    final grams = _validFrequentFoodAmount(result);
    if (grams == null || _isFoodSelectedElsewhere(index, result.food)) return;
    setState(() {
      _setSelectedFood(index, result.food);
      _foodQueries[index].text = localizedFoodName(context, result.food);
      if (_grams[index].text.trim().isEmpty &&
          !_hasNonConvertibleSourceServingMetadata(result.food)) {
        _grams[index].text = _formatPhotoMealAmount(grams);
        _autoFilledGrams[index] = true;
      }
      _foodSearches[index]
        ..request += 1
        ..isSearching = false
        ..failed = false
        ..results = const [];
    });
  }

  bool _isFoodSelectedElsewhere(int index, Food food) => _selected.indexed.any(
    (entry) => entry.$1 != index && entry.$2?.id == food.id,
  );

  void _setSelectedFood(int index, Food? food) {
    if (_selected[index]?.id != food?.id && _autoFilledGrams[index]) {
      _grams[index].clear();
      _autoFilledGrams[index] = false;
    }
    _selected[index] = food;
  }
}

String _formatPhotoMealAmount(double amount) => amount == amount.roundToDouble()
    ? amount.round().toString()
    : amount.toStringAsFixed(1);

class _PhotoMealFoodSearch {
  var request = 0;
  var isSearching = false;
  var failed = false;
  List<Food> results = const [];
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
