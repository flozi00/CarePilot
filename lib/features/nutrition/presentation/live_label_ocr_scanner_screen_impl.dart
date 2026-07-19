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

  /// UI-only explanations for why this text remains yellow. They never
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
  });

  final LiveLabelScanSafetyVerdict verdict;
  final Set<String> matchedTerms;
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
  static const _minimumFrameInterval = Duration(milliseconds: 350);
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
  DateTime? _lastFrameStartedAt;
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
        ResolutionPreset.medium,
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
    final inputImage = _inputImageFromCameraImage(image);
    if (inputImage == null) {
      _lastFrameStartedAt = now;
      _recordUnreadableFrame();
      return;
    }
    _isRecognizing = true;
    _lastFrameStartedAt = now;
    unawaited(_recognizeFrame(inputImage));
  }

  Future<void> _recognizeFrame(InputImage inputImage) async {
    try {
      final recognized = await _recognizer.processImage(inputImage);
      if (!mounted || _isStopping) return;
      setState(() => _result = _consensus.addFrame(recognized.text));
    } on Object {
      // A dropped or malformed frame never supports a no-listed-allergens
      // proof, but it must not stop the live preview.
      _recordUnreadableFrame();
    } finally {
      _isRecognizing = false;
    }
  }

  void _recordUnreadableFrame() {
    if (!mounted || _isStopping) return;
    setState(() => _result = _consensus.recordUnreadableFrame());
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    final camera = _camera;
    if (camera == null || image.planes.length != 1) return null;
    final rotation = _rotationFor(camera);
    if (rotation == null) return null;
    final expectedGroup = Platform.isIOS
        ? ImageFormatGroup.bgra8888
        : ImageFormatGroup.nv21;
    if (image.format.group != expectedGroup) return null;
    final plane = image.planes.single;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: Platform.isIOS
            ? InputImageFormat.bgra8888
            : InputImageFormat.nv21,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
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

  Future<void> _useStableText() async {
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
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(camera),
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
                          child: Text(
                            _safetyMessage(l10n, safety),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: result.hasStableText ? _useStableText : null,
                        icon: const Icon(Icons.check),
                        label: Text(l10n.liveLabelScanUseStableText),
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
    return switch (safety?.verdict) {
      LiveLabelScanSafetyVerdict.conflict => colors.error,
      LiveLabelScanSafetyVerdict.noListedAllergens => colors.primary,
      LiveLabelScanSafetyVerdict.unclear => colors.tertiary,
      LiveLabelScanSafetyVerdict.notConfigured => colors.outline,
      null => Colors.white,
    };
  }

  String _safetyMessage(AppLocalizations l10n, LiveLabelScanSafety safety) =>
      switch (safety.verdict) {
        LiveLabelScanSafetyVerdict.conflict => l10n.liveLabelScanConflict(
          safety.matchedTerms.join(', '),
        ),
        LiveLabelScanSafetyVerdict.noListedAllergens => l10n.liveLabelScanClear,
        LiveLabelScanSafetyVerdict.unclear => l10n.liveLabelScanUnclear,
        LiveLabelScanSafetyVerdict.notConfigured =>
          l10n.liveLabelScanNotConfigured,
      };
}
