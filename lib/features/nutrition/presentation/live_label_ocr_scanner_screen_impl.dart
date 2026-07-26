part of '../domain/live_label_ocr_consensus.dart';

/// A confirmed, on-device OCR result from a sequence of camera frames.
class LiveLabelOcrScan {
  LiveLabelOcrScan({
    required this.text,
    this.completenessProof,
    Iterable<LabelCompletenessReason> incompletenessReasons = const [],
  }) : incompletenessReasons = Set.unmodifiable(incompletenessReasons);

  final String text;

  /// Opaque evidence issued only by the current live OCR session.
  final LiveLabelOcrProof? completenessProof;

  /// UI-only explanations for why this text remains incomplete. They never
  /// affect the verdict or create a completeness proof.
  final Set<LabelCompletenessReason> incompletenessReasons;
}

/// The caller can attach its own profile-specific label assessment without
/// giving the live OCR feature authority to infer a medical rule itself.
enum LiveLabelScanSafetyVerdict {
  conflict,
  noListedAllergens,
  unclear,
  notConfigured,
}

class LiveLabelScanSafety {
  const LiveLabelScanSafety({
    required this.verdict,
    this.matchedTerms = const {},
    this.hasPotentialMatch = false,
  });

  final LiveLabelScanSafetyVerdict verdict;
  final Set<String> matchedTerms;

  /// Whether OCR found an ambiguous term that should keep the live tracking
  /// state yellow instead of presenting a green "no match so far" state.
  final bool hasPotentialMatch;
}

typedef LiveLabelSafetyEvaluator =
    LiveLabelScanSafety Function(String text, LiveLabelOcrProof? proof);

/// Keeps stable OCR progress distinct from a proof-backed label review.
@visibleForTesting
String liveLabelScanStatus(
  AppLocalizations l10n, {
  required bool hasStableText,
  required bool canReportNoListedAllergens,
}) {
  if (canReportNoListedAllergens) return l10n.liveLabelScanReady;
  return hasStableText
      ? l10n.liveLabelScanIncomplete
      : l10n.liveLabelScanWaiting;
}

/// Only a confirmed conflict or proof-backed no-match gets a full-screen
/// result frame. Incomplete and unconfigured scans remain visually neutral.
@visibleForTesting
LiveLabelScanSafetyVerdict? liveLabelScanResultFrameVerdict(
  LiveLabelScanSafety? safety,
) => switch (safety?.verdict) {
  LiveLabelScanSafetyVerdict.conflict => LiveLabelScanSafetyVerdict.conflict,
  LiveLabelScanSafetyVerdict.noListedAllergens =>
    LiveLabelScanSafetyVerdict.noListedAllergens,
  LiveLabelScanSafetyVerdict.unclear ||
  LiveLabelScanSafetyVerdict.notConfigured ||
  null => null,
};

/// Green is a live tracking state whenever the configured screening has not
/// found a definite or potential match. It does not mint completeness proof;
/// only [liveLabelScanResultFrameVerdict] can show the proof-backed all-clear.
@visibleForTesting
bool liveLabelScanShowsNoMatchSoFar(LiveLabelScanSafety? safety) =>
    switch (safety?.verdict) {
      LiveLabelScanSafetyVerdict.noListedAllergens => true,
      LiveLabelScanSafetyVerdict.unclear =>
        safety!.matchedTerms.isEmpty && !safety.hasPotentialMatch,
      LiveLabelScanSafetyVerdict.conflict ||
      LiveLabelScanSafetyVerdict.notConfigured ||
      null => false,
    };

/// Streams camera frames through on-device OCR and returns only text that
/// overlaps across recent frames.
class LiveLabelOcrScannerScreen extends StatefulWidget {
  const LiveLabelOcrScannerScreen({
    this.captureContextBarcode,
    this.safetyEvaluator,
    super.key,
  });

  /// The original barcode context when this capture belongs to a Shopping
  /// Guard cross-check. The consensus includes it in any proof it issues, but
  /// this context is not physical package identity verification.
  final String? captureContextBarcode;

  /// Optional, profile-aware assessment rendered as the scanner receives
  /// stable text. A green state still requires the scanner's own live proof.
  final LiveLabelSafetyEvaluator? safetyEvaluator;

  @override
  State<LiveLabelOcrScannerScreen> createState() =>
      _LiveLabelOcrScannerScreenState();
}

class _LiveLabelOcrScannerScreenState extends State<LiveLabelOcrScannerScreen> {
  static const _minimumFrameInterval = Duration(milliseconds: 250);
  static const _defaultFocusPoint = Offset(.5, .45);
  static const _deviceOrientations = <DeviceOrientation, int>{
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  late final LiveLabelOcrConsensus _consensus;
  final _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  CameraController? _camera;
  LiveLabelOcrConsensusResult? _result;
  _LiveOcrOverlay? _overlay;
  DateTime? _lastFrameStartedAt;
  Timer? _focusIndicatorTimer;
  Offset? _visibleFocusPoint;
  var _isRecognizing = false;
  var _isInitializing = true;
  var _isStopping = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _consensus = LiveLabelOcrConsensus._forLiveCamera(
      captureContextBarcode: widget.captureContextBarcode,
    );
    unawaited(_initializeCamera());
  }

  @override
  void dispose() {
    _isStopping = true;
    _focusIndicatorTimer?.cancel();
    unawaited(_camera?.dispose() ?? Future<void>.value());
    unawaited(_recognizer.close());
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    CameraController? camera;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('no-camera', '');
      final backCamera = cameras.firstWhere(
        (description) => description.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      camera = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await camera.initialize();
      if (!mounted || _isStopping) {
        await camera.dispose();
        return;
      }
      _camera = camera;
      await _configureAutoFocus(camera);
      await camera.startImageStream(_onCameraImage);
      if (!mounted || _isStopping) {
        await camera.dispose();
        return;
      }
      setState(() => _isInitializing = false);
    } on Object {
      await camera?.dispose();
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _error = AppLocalizations.of(context)!.liveLabelScanCameraUnavailable;
        });
      }
    }
  }

  void _onCameraImage(CameraImage image) {
    if (_isStopping || _isRecognizing) return;
    final now = DateTime.now();
    final lastFrameStartedAt = _lastFrameStartedAt;
    if (lastFrameStartedAt != null &&
        now.difference(lastFrameStartedAt) < _minimumFrameInterval) {
      return;
    }
    final frame = _inputImageFromCameraImage(image);
    if (frame == null) {
      _lastFrameStartedAt = now;
      _recordUnreadableFrame(clearOverlay: true);
      return;
    }
    _isRecognizing = true;
    _lastFrameStartedAt = now;
    unawaited(_recognizeFrame(frame));
  }

  Future<void> _recognizeFrame(_LiveOcrCameraFrame frame) async {
    try {
      final recognized = await _recognizer.processImage(frame.inputImage);
      if (!mounted || _isStopping) return;
      final result = _consensus.addFrame(recognized.text);
      final overlay = _LiveOcrOverlay.fromRecognizedText(
        recognized,
        imageSize: frame.imageSize,
        rotation: frame.rotation,
        lensDirection: frame.lensDirection,
      );
      setState(() {
        _result = result;
        _overlay = overlay;
      });
    } on Object {
      // A dropped or malformed frame never supports a no-listed-allergens
      // proof, but it must not stop the live preview.
      _recordUnreadableFrame(clearOverlay: true);
    } finally {
      _isRecognizing = false;
    }
  }

  void _recordUnreadableFrame({bool clearOverlay = false}) {
    if (!mounted || _isStopping) return;
    setState(() {
      _result = _consensus.recordUnreadableFrame();
      if (clearOverlay) _overlay = null;
    });
  }

  _LiveOcrCameraFrame? _inputImageFromCameraImage(CameraImage image) {
    final camera = _camera;
    if (camera == null || image.planes.length != 1) return null;
    final rotation = _rotationFor(camera);
    if (rotation == null) return null;
    final expectedGroup = Platform.isIOS
        ? ImageFormatGroup.bgra8888
        : ImageFormatGroup.nv21;
    if (image.format.group != expectedGroup) return null;
    final plane = image.planes.single;
    final imageSize = Size(image.width.toDouble(), image.height.toDouble());
    return _LiveOcrCameraFrame(
      inputImage: InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: imageSize,
          rotation: rotation,
          format: Platform.isIOS
              ? InputImageFormat.bgra8888
              : InputImageFormat.nv21,
          bytesPerRow: plane.bytesPerRow,
        ),
      ),
      imageSize: imageSize,
      rotation: rotation,
      lensDirection: camera.description.lensDirection,
    );
  }

  Future<void> _configureAutoFocus(CameraController camera) async {
    try {
      await camera.setFocusMode(FocusMode.auto);
    } on CameraException {
      // Some fixed-focus cameras expose no configurable focus mode.
    }
    try {
      await camera.setExposureMode(ExposureMode.auto);
    } on CameraException {
      // Automatic exposure is already the platform default where unsupported.
    }
    await _setMeteringPoint(camera, _defaultFocusPoint);
  }

  Future<void> _setMeteringPoint(CameraController camera, Offset point) async {
    if (camera.value.focusPointSupported) {
      try {
        await camera.setFocusPoint(point);
      } on CameraException {
        // Keep the continuous autofocus mode when point metering is unavailable.
      }
    }
    if (camera.value.exposurePointSupported) {
      try {
        await camera.setExposurePoint(point);
      } on CameraException {
        // A metering failure must never interrupt the camera stream.
      }
    }
  }

  void _focusAt(Offset point) {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _isStopping) return;
    final normalized = Offset(
      point.dx.clamp(0.0, 1.0).toDouble(),
      point.dy.clamp(0.0, 1.0).toDouble(),
    );
    _focusIndicatorTimer?.cancel();
    setState(() => _visibleFocusPoint = normalized);
    _focusIndicatorTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && !_isStopping) {
        setState(() => _visibleFocusPoint = null);
      }
    });
    unawaited(_setMeteringPoint(camera, normalized));
  }

  InputImageRotation? _rotationFor(CameraController camera) {
    final sensorOrientation = camera.description.sensorOrientation;
    if (Platform.isIOS) {
      return InputImageRotationValue.fromRawValue(sensorOrientation);
    }
    final deviceRotation = _deviceOrientations[camera.value.deviceOrientation];
    if (deviceRotation == null) return null;
    final rotation =
        camera.description.lensDirection == CameraLensDirection.front
        ? (sensorOrientation + deviceRotation) % 360
        : (sensorOrientation - deviceRotation + 360) % 360;
    return InputImageRotationValue.fromRawValue(rotation);
  }

  Future<void> _endScanning() async {
    final result = _result;
    if (result == null || !result.hasStableText || _isStopping) return;
    final proof = result.completenessProof;
    _isStopping = true;
    final camera = _camera;
    try {
      if (camera?.value.isStreamingImages == true) {
        await camera!.stopImageStream();
      }
    } on CameraException {
      // Disposing the route below still releases the camera.
    }
    if (mounted) {
      Navigator.pop(
        context,
        LiveLabelOcrScan(
          text: result.text,
          completenessProof: proof,
          incompletenessReasons: result.incompletenessReasons,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final camera = _camera;
    if (_isInitializing) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.liveLabelScanTitle)),
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_error != null || camera == null || !camera.value.isInitialized) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.liveLabelScanTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off_outlined, size: 40),
                const SizedBox(height: 12),
                Text(_error ?? l10n.liveLabelScanCameraUnavailable),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final result = _result ?? _consensus.result;
    final safety = widget.safetyEvaluator?.call(
      result.text,
      result.completenessProof,
    );
    final safetyColor = _safetyColor(context, safety);
    final resultFrameColor = _resultFrameColor(safety);
    final showsNoMatchSoFar = liveLabelScanShowsNoMatchSoFar(safety);
    final stableWordKeys = _stableWordKeys(result.text);
    final alertWordKeys = _alertWordKeys(safety?.matchedTerms ?? const {});
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(
            camera,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => _focusAt(
                  Offset(
                    details.localPosition.dx / constraints.maxWidth,
                    details.localPosition.dy / constraints.maxHeight,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_overlay case final overlay?)
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _LiveOcrOverlayPainter(
                            overlay: overlay,
                            stableWordKeys: stableWordKeys,
                            alertWordKeys: alertWordKeys,
                          ),
                        ),
                      ),
                    if (_visibleFocusPoint case final focusPoint?)
                      IgnorePointer(
                        child: Align(
                          alignment: Alignment(
                            focusPoint.dx * 2 - 1,
                            focusPoint.dy * 2 - 1,
                          ),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (resultFrameColor case final frameColor?)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    border: Border.all(color: frameColor, width: 8),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: frameColor.withValues(alpha: .55),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton.filledTonal(
                tooltip: l10n.cancel,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
          ),
          Center(
            child: IgnorePointer(
              child: Container(
                width: MediaQuery.sizeOf(context).width * .82,
                height: MediaQuery.sizeOf(context).height * .55,
                decoration: BoxDecoration(
                  border: Border.all(color: safetyColor, width: 4),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.liveLabelScanTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(l10n.liveLabelScanInstructions),
                      const SizedBox(height: 12),
                      Text(
                        l10n.liveLabelScanProgress(
                          result.processedFrameCount,
                          result.stableLineCount,
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        liveLabelScanStatus(
                          l10n,
                          hasStableText: result.hasStableText,
                          canReportNoListedAllergens:
                              result.canReportNoListedAllergens,
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (safety != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: safetyColor.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: safetyColor),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                safety.verdict ==
                                        LiveLabelScanSafetyVerdict.conflict
                                    ? Icons.warning_rounded
                                    : safety.verdict ==
                                          LiveLabelScanSafetyVerdict
                                              .noListedAllergens
                                    ? Icons.check_circle_rounded
                                    : showsNoMatchSoFar
                                    ? Icons.search_rounded
                                    : Icons.help_rounded,
                                color: safetyColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _safetyMessage(l10n, safety),
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: result.hasStableText ? _endScanning : null,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: Text(l10n.liveLabelScanEnd),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _safetyColor(BuildContext context, LiveLabelScanSafety? safety) {
    final colors = Theme.of(context).colorScheme;
    if (liveLabelScanShowsNoMatchSoFar(safety)) {
      return const Color(0xFF00A86B);
    }
    return switch (safety?.verdict) {
      LiveLabelScanSafetyVerdict.conflict => const Color(0xFFFF3B30),
      LiveLabelScanSafetyVerdict.noListedAllergens => const Color(0xFF00A86B),
      LiveLabelScanSafetyVerdict.unclear => colors.tertiary,
      LiveLabelScanSafetyVerdict.notConfigured => colors.outline,
      null => Colors.white,
    };
  }

  Color? _resultFrameColor(LiveLabelScanSafety? safety) =>
      switch (liveLabelScanResultFrameVerdict(safety)) {
        LiveLabelScanSafetyVerdict.conflict => const Color(0xFFFF3B30),
        LiveLabelScanSafetyVerdict.noListedAllergens => const Color(0xFF00A86B),
        LiveLabelScanSafetyVerdict.unclear ||
        LiveLabelScanSafetyVerdict.notConfigured ||
        null => null,
      };

  String _safetyMessage(AppLocalizations l10n, LiveLabelScanSafety safety) =>
      switch (safety.verdict) {
        LiveLabelScanSafetyVerdict.conflict => l10n.liveLabelScanConflict(
          safety.matchedTerms.join(', '),
        ),
        LiveLabelScanSafetyVerdict.noListedAllergens => l10n.liveLabelScanClear,
        LiveLabelScanSafetyVerdict.unclear =>
          liveLabelScanShowsNoMatchSoFar(safety)
              ? l10n.liveLabelScanNoMatchSoFar
              : l10n.liveLabelScanUnclear,
        LiveLabelScanSafetyVerdict.notConfigured =>
          l10n.liveLabelScanNotConfigured,
      };
}

class _LiveOcrCameraFrame {
  const _LiveOcrCameraFrame({
    required this.inputImage,
    required this.imageSize,
    required this.rotation,
    required this.lensDirection,
  });

  final InputImage inputImage;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection lensDirection;
}

class _LiveOcrOverlay {
  const _LiveOcrOverlay({
    required this.words,
    required this.imageSize,
    required this.rotation,
    required this.lensDirection,
  });

  static const _maximumWords = 320;
  static const _maximumCharacters = 640;

  factory _LiveOcrOverlay.fromRecognizedText(
    RecognizedText recognized, {
    required Size imageSize,
    required InputImageRotation rotation,
    required CameraLensDirection lensDirection,
  }) {
    final words = <_LiveOcrWordBox>[];
    var characterCount = 0;
    blocks:
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        for (final element in line.elements) {
          if (words.length == _maximumWords) break blocks;
          final characters = <Rect>[];
          for (final symbol in element.symbols) {
            if (characterCount == _maximumCharacters) break;
            characters.add(symbol.boundingBox);
            characterCount++;
          }
          words.add(
            _LiveOcrWordBox(
              key: _liveOcrWordKey(element.text),
              bounds: element.boundingBox,
              characterBounds: characters,
            ),
          );
        }
      }
    }
    return _LiveOcrOverlay(
      words: words,
      imageSize: imageSize,
      rotation: rotation,
      lensDirection: lensDirection,
    );
  }

  final List<_LiveOcrWordBox> words;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection lensDirection;
}

class _LiveOcrWordBox {
  const _LiveOcrWordBox({
    required this.key,
    required this.bounds,
    required this.characterBounds,
  });

  final String key;
  final Rect bounds;
  final List<Rect> characterBounds;
}

Set<String> _stableWordKeys(String text) => {
  for (final word in text.split(RegExp(r'\s+')))
    if (_liveOcrWordKey(word).isNotEmpty) _liveOcrWordKey(word),
};

Set<String> _alertWordKeys(Iterable<String> matchedTerms) => {
  for (final term in matchedTerms)
    for (final word in term.replaceFirst('trace:', '').split(RegExp(r'\s+')))
      if (_liveOcrWordKey(word).isNotEmpty &&
          !_alertWordStopKeys.contains(_liveOcrWordKey(word)))
        _liveOcrWordKey(word),
};

const _alertWordStopKeys = <String>{'a', 'de', 'di', 'du', 'of'};

String _liveOcrWordKey(String word) => _normalizedLiveOcrLineKey(
  FoodSafetyVocabulary.normalizeForMatching(word),
).replaceAll(RegExp(r'''[()\[\]{}'"!?]+'''), '');

class _LiveOcrOverlayPainter extends CustomPainter {
  const _LiveOcrOverlayPainter({
    required this.overlay,
    required this.stableWordKeys,
    required this.alertWordKeys,
  });

  static const _stableColor = Color(0xFF4DD0E1);
  static const _alertColor = Color(0xFFFF3B30);

  final _LiveOcrOverlay overlay;
  final Set<String> stableWordKeys;
  final Set<String> alertWordKeys;

  @override
  void paint(Canvas canvas, Size size) {
    final pendingFill = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.black.withValues(alpha: .2);
    final pendingStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: .82);
    final stableFill = Paint()
      ..style = PaintingStyle.fill
      ..color = _stableColor.withValues(alpha: .22);
    final stableStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = _stableColor;
    final alertFill = Paint()
      ..style = PaintingStyle.fill
      ..color = _alertColor.withValues(alpha: .32);
    final alertStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = _alertColor;
    final characterStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;

    for (final word in overlay.words) {
      final bounds = _translateRect(word.bounds, size);
      if (bounds.isEmpty || bounds.width < 2 || bounds.height < 2) continue;
      final isStable = stableWordKeys.contains(word.key);
      final isAlert = alertWordKeys.contains(word.key);
      final radius = Radius.circular(
        (bounds.shortestSide * .16).clamp(2, 6).toDouble(),
      );
      final roundedBounds = RRect.fromRectAndRadius(bounds, radius);
      canvas.drawRRect(
        roundedBounds,
        isAlert
            ? alertFill
            : isStable
            ? stableFill
            : pendingFill,
      );
      canvas.drawRRect(
        roundedBounds,
        isAlert
            ? alertStroke
            : isStable
            ? stableStroke
            : pendingStroke,
      );

      characterStroke.color =
          (isAlert
                  ? _alertColor
                  : isStable
                  ? _stableColor
                  : Colors.white)
              .withValues(alpha: .68);
      for (final character in word.characterBounds) {
        final characterBounds = _translateRect(character, size);
        if (characterBounds.width >= 1.5 && characterBounds.height >= 2) {
          canvas.drawRect(characterBounds, characterStroke);
        }
      }
    }
  }

  Rect _translateRect(Rect source, Size canvasSize) {
    final left = _translateX(source.left, canvasSize);
    final right = _translateX(source.right, canvasSize);
    final top = _translateY(source.top, canvasSize);
    final bottom = _translateY(source.bottom, canvasSize);
    final translated = Rect.fromLTRB(
      left < right ? left : right,
      top < bottom ? top : bottom,
      left > right ? left : right,
      top > bottom ? top : bottom,
    );
    return translated.intersect(Offset.zero & canvasSize);
  }

  double _translateX(double x, Size canvasSize) => switch (overlay.rotation) {
    InputImageRotation.rotation90deg =>
      x *
          canvasSize.width /
          (Platform.isIOS ? overlay.imageSize.width : overlay.imageSize.height),
    InputImageRotation.rotation270deg =>
      canvasSize.width -
          x *
              canvasSize.width /
              (Platform.isIOS
                  ? overlay.imageSize.width
                  : overlay.imageSize.height),
    InputImageRotation.rotation0deg || InputImageRotation.rotation180deg =>
      overlay.lensDirection == CameraLensDirection.back
          ? x * canvasSize.width / overlay.imageSize.width
          : canvasSize.width - x * canvasSize.width / overlay.imageSize.width,
  };

  double _translateY(double y, Size canvasSize) => switch (overlay.rotation) {
    InputImageRotation.rotation90deg || InputImageRotation.rotation270deg =>
      y *
          canvasSize.height /
          (Platform.isIOS ? overlay.imageSize.height : overlay.imageSize.width),
    InputImageRotation.rotation0deg || InputImageRotation.rotation180deg =>
      y * canvasSize.height / overlay.imageSize.height,
  };

  @override
  bool shouldRepaint(covariant _LiveOcrOverlayPainter oldDelegate) =>
      oldDelegate.overlay != overlay ||
      oldDelegate.stableWordKeys.length != stableWordKeys.length ||
      !oldDelegate.stableWordKeys.containsAll(stableWordKeys) ||
      oldDelegate.alertWordKeys.length != alertWordKeys.length ||
      !oldDelegate.alertWordKeys.containsAll(alertWordKeys);
}
