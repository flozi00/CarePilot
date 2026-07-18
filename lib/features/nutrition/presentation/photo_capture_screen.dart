import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/ai/food_extraction_service.dart';
import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/shopping_scan.dart';
import '../domain/label_ocr_consensus.dart';
import '../domain/nutrition_label_parser.dart';
import 'add_meal_dialog.dart';
import 'manual_food_dialog.dart';

class PhotoCaptureScreen extends ConsumerStatefulWidget {
  const PhotoCaptureScreen({required this.foods, super.key});

  final List<Food> foods;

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
  String labelText,
) {
  if (snapshot == null) return null;
  final profile = snapshot.profile;
  if (profile == null) {
    return const LabelSafetyAssessment(
      verdict: ShoppingVerdict.notConfigured,
      matchedProfiles: {},
      matchedTerms: {},
    );
  }
  return const FoodSafetyScreening().assessLabelText(labelText, profile);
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
  List<AiFoodEstimate> _estimates = const [];
  var _busy = false;
  var _savingLabelReview = false;
  var _applyingConsensus = false;
  String? _error;

  @override
  void dispose() {
    _ocrText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controllerState = ref.watch(carePilotControllerProvider);
    final snapshot = controllerState.hasValue ? controllerState.value : null;
    final labelSafety = labelHistoryAssessment(snapshot, _ocrText.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Foto lokal prüfen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Das Foto bleibt für OCR und Barcode-Erkennung auf dem Gerät. Nichts wird automatisch gespeichert. Eine optionale KI-Anfrage erfolgt erst nach einer separaten Payload-Vorschau.',
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Kamera'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galerie'),
                ),
              ),
            ],
          ),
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
            if (_barcode != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.qr_code),
                  title: Text('Barcode $_barcode'),
                  subtitle: Text(
                    snapshot?.openFoodFactsEnabled == true
                        ? 'Lokaler Cache, danach optional Open Food Facts'
                        : 'Nur lokaler Cache; Online-Abfrage ist deaktiviert',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: _busy ? null : _lookupBarcode,
                    child: const Text('Suchen'),
                  ),
                ),
              ),
            if (_consensusResult != null) ...[
              const SizedBox(height: 8),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Etikettansichten: ${_consensusResult!.acceptedViewCount}/${LabelOcrConsensus.maximumViews}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(_consensusResult!.guidance),
                      if (_consensusResult!.canAddView) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _pick(
                                  ImageSource.camera,
                                  additionalView: true,
                                ),
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Weitere Etikettansicht aufnehmen'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            TextField(
              controller: _ocrText,
              minLines: 5,
              maxLines: 12,
              maxLength: LabelOcrConsensus.maximumCharactersPerView,
              onChanged: (_) => _parseEditedOcr(),
              decoration: const InputDecoration(
                labelText: 'Lokal erkannter Text – bitte korrigieren',
                alignLabelWithHint: true,
              ),
            ),
            if (labelSafety != null) ...[
              const SizedBox(height: 8),
              _LabelSafetyCard(assessment: labelSafety),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy || _savingLabelReview
                    ? null
                    : _confirmAndSaveLabelReview,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(
                  _savingLabelReview
                      ? 'Prüfung wird gespeichert …'
                      : 'Etikettprüfung lokal speichern',
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Speichert die angezeigte Textprüfung nur nach Bestätigung. Es entsteht kein Tagebucheintrag.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            if (labelSafety == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Die lokale Textprüfung wird erst mit einem geladenen Profil gespeichert. Es wird bis dahin kein Verlaufseintrag angelegt.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            if ((_labelDraft?.recognizedNutrientCount ?? 0) > 0)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text(
                    '${_labelDraft!.recognizedNutrientCount} Nährwertkandidaten erkannt',
                  ),
                  subtitle: const Text(
                    'Fehlende Werte bleiben leer und müssen vom Etikett ergänzt werden.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openLabelReview,
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy || snapshot?.externalAiEnabled != true
                  ? null
                  : _confirmAndAnalyze,
              icon: const Icon(Icons.psychology_outlined),
              label: const Text('Foto als Mahlzeit analysieren'),
            ),
            if (snapshot?.externalAiEnabled != true)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Optionaler BYOK-KI-Modus ist in den Einstellungen deaktiviert. OCR und Barcode funktionieren vollständig lokal.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
          if (_estimates.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Unbestätigte KI-Kandidaten',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            ..._estimates.map(
              (estimate) => Card(
                child: ListTile(
                  title: Text(estimate.name),
                  subtitle: Text(
                    '${estimate.minimumGrams.round()}–${estimate.maximumGrams.round()} g · ${(estimate.confidence * 100).round()} % Modellkonfidenz',
                  ),
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: _reviewMeal,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Lebensmittel und Mengen bestätigen'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pick(ImageSource source, {bool additionalView = false}) async {
    if (additionalView &&
        (_consensusResult?.canAddView == false ||
            _ocrViews.length >= LabelOcrConsensus.maximumViews)) {
      setState(
        () => _error =
            'Es sind bereits drei Etikettansichten erfasst. Prüfe das Originaletikett.',
      );
      return;
    }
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
          setState(
            () =>
                _error = 'Das ausgewählte Bild ist leer oder größer als 8 MB.',
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = true;
        _error = null;
        if (!additionalView) {
          _imageBytes = bytes;
          _barcode = null;
          _labelDraft = null;
          _estimates = const [];
          _ocrViews.clear();
          _consensusResult = null;
          _ocrText.clear();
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
        setState(
          () => _error =
              'Diese Ansicht enthält zu viel OCR-Text. Bitte näher und nur das Etikett fotografieren.',
        );
        return;
      }
      if (recognized.text.trim().isEmpty) {
        setState(
          () => _error =
              'Auf dieser Ansicht wurde kein Text erkannt. Bitte das Etikett direkt prüfen oder erneut fotografieren.',
        );
        return;
      }
      _ocrViews.add(recognized.text);
      _applyConsensus(_ocrConsensus.fuse(_ocrViews));
      setState(() {
        _barcode ??= code;
        _labelDraft = const NutritionLabelParser().parse(_ocrText.text);
      });
    } on Object catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Lokale Bilderkennung fehlgeschlagen. Du kannst ein anderes Foto wählen.';
        });
      }
    } finally {
      if (recognizer != null) await recognizer.close();
      if (scanner != null) await scanner.dispose();
      if (image != null) await _deleteTemporaryFile(image.path);
      if (mounted) setState(() => _busy = false);
    }
  }

  void _parseEditedOcr() {
    if (!_applyingConsensus) {
      final edited = _ocrText.text.trim();
      _ocrViews
        ..clear()
        ..addAll(edited.isEmpty ? const [] : [edited]);
      _consensusResult = _ocrConsensus.fuse(_ocrViews);
    }
    final draft = const NutritionLabelParser().parse(_ocrText.text);
    setState(() {
      _labelDraft = draft;
      _barcode ??= draft.barcode;
    });
  }

  void _applyConsensus(LabelOcrConsensusResult result) {
    _applyingConsensus = true;
    _ocrText.text = result.text;
    _applyingConsensus = false;
    _consensusResult = result;
  }

  Future<void> _lookupBarcode() async {
    final code = _barcode;
    if (code == null) return;
    setState(() => _busy = true);
    try {
      final food = await ref
          .read(carePilotControllerProvider.notifier)
          .lookupBarcode(code);
      if (!mounted) return;
      if (food == null) {
        setState(() => _error = 'Kein Produkt gefunden. Bitte Etikett prüfen.');
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (_) =>
            AddMealDialog(foods: [...widget.foods, food], initialFood: food),
      );
    } on Object catch (_) {
      if (mounted) {
        setState(() => _error = 'Barcode-Abfrage fehlgeschlagen.');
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
      await showDialog<void>(
        context: context,
        builder: (_) =>
            AddMealDialog(foods: [...widget.foods, food], initialFood: food),
      );
    }
  }

  Future<void> _confirmAndSaveLabelReview() async {
    final controllerState = ref.read(carePilotControllerProvider);
    final snapshot = controllerState.hasValue ? controllerState.value : null;
    if (snapshot == null) {
      setState(
        () => _error =
            'Die lokale Prüfung ist noch nicht verfügbar. Die Etikettprüfung wurde nicht gespeichert.',
      );
      return;
    }
    late final String text;
    try {
      text = ShoppingScan.validateCapturedLabelText(_ocrText.text);
    } on ArgumentError {
      setState(
        () => _error =
            'Der Etiketttext ist nicht speicherbar. Bitte sichtbaren Text prüfen.',
      );
      return;
    }
    final assessment = labelHistoryAssessment(snapshot, text);
    if (assessment == null) {
      setState(
        () => _error =
            'Die lokale Prüfung ist noch nicht verfügbar. Die Etikettprüfung wurde nicht gespeichert.',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Etikettprüfung speichern?'),
        content: const Text(
          'Gespeichert werden der aktuell angezeigte lokale Etiketttext und diese Textprüfung im verschlüsselten Prüfverlauf. Es wird kein Lebensmittel und kein Tagebucheintrag erstellt. Der Eintrag kann später einzeln oder vollständig gelöscht werden.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Nicht speichern'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Lokal speichern'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _savingLabelReview = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveShoppingScan(
            verdict: assessment.verdict,
            basis: ShoppingScanBasis.labelText,
            barcode: _barcode,
            matchedTerms: assessment.matchedTerms,
            capturedLabelText: text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Etikettprüfung lokal gespeichert. Es wurde kein Tagebucheintrag angelegt.',
            ),
          ),
        );
      }
    } on Object {
      if (mounted) {
        setState(
          () => _error = 'Etikettprüfung konnte nicht gespeichert werden.',
        );
      }
    } finally {
      if (mounted) setState(() => _savingLabelReview = false);
    }
  }

  Future<void> _confirmAndAnalyze() async {
    final bytes = _imageBytes;
    if (bytes == null) return;
    final ocrLength = _ocrText.text.trim().length.clamp(
      0,
      LabelOcrConsensus.maximumTotalCharacters,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Externe Payload bestätigen'),
        content: Text(
          'Gesendet werden:\n\n• dieses komprimierte Foto (${(bytes.length / 1024).round()} KB)\n• bis zu $ocrLength Zeichen lokal erkannten OCR-Texts\n• eine technische Extraktionsanweisung\n\nDer OCR-Text kann aus bis zu drei lokalen Etikettansichten zusammengeführt sein. Gesendet wird aber nur dieses primäre Foto; weitere Ansichten bleiben auf dem Gerät.\n\nNicht gesendet werden Profil, Medikamente, Gesundheitsdaten, frühere Mahlzeiten oder Gerätekennungen. Der konfigurierte Anbieter kann die Anfrage gemäß seinen eigenen Bedingungen verarbeiten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Nicht senden'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Einmalig senden'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final estimates = await ref
          .read(carePilotControllerProvider.notifier)
          .analyzeFoodPhoto(bytes, recognizedText: _ocrText.text);
      if (mounted) setState(() => _estimates = estimates);
    } on Object catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Analyse fehlgeschlagen. Endpunkt, Modell, Schlüssel und Netzwerk prüfen.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewMeal() => showDialog<void>(
    context: context,
    builder: (_) => _PhotoMealReviewDialog(
      estimates: _estimates,
      foods: ref.read(carePilotControllerProvider).value?.foods ?? widget.foods,
    ),
  );

  Future<void> _deleteTemporaryFile(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // ImagePicker may already have cleaned its cache entry.
    }
  }
}

class _LabelSafetyCard extends StatelessWidget {
  const _LabelSafetyCard({required this.assessment});

  final LabelSafetyAssessment assessment;

  @override
  Widget build(BuildContext context) {
    final (icon, title, detail) = switch (assessment.verdict) {
      ShoppingVerdict.conflict => (
        Icons.warning_amber_rounded,
        'Profilrelevanter Hinweis im OCR-Text',
        assessment.isTraceMatch
            ? 'Ein möglicher Spurenhinweis wurde erkannt. Bitte das Etikett kontrollieren.'
            : 'Ein profilrelevanter Begriff wurde erkannt. Bitte das Etikett kontrollieren.',
      ),
      ShoppingVerdict.notConfigured => (
        Icons.tune_outlined,
        'Kein Einkaufsprofil eingerichtet',
        'Lege Allergien, Unverträglichkeiten oder Ernährungsprofile an, um OCR-Hinweise einzuordnen.',
      ),
      _ => (
        Icons.help_outline,
        'OCR-Text nicht ausreichend für Entwarnung',
        'Kein passender Begriff erkannt. Ein Foto kann aber unvollständig oder falsch gelesen sein; daher gibt es keine grüne Freigabe.',
      ),
    };
    final color = assessment.verdict == ShoppingVerdict.conflict
        ? Theme.of(context).colorScheme.errorContainer
        : Theme.of(context).colorScheme.secondaryContainer;
    return Card(
      color: color,
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(detail),
      ),
    );
  }
}

class _PhotoMealReviewDialog extends ConsumerStatefulWidget {
  const _PhotoMealReviewDialog({required this.estimates, required this.foods});

  final List<AiFoodEstimate> estimates;
  final List<Food> foods;

  @override
  ConsumerState<_PhotoMealReviewDialog> createState() =>
      _PhotoMealReviewDialogState();
}

class _PhotoMealReviewDialogState
    extends ConsumerState<_PhotoMealReviewDialog> {
  late final List<Food?> _selected;
  late final List<TextEditingController> _grams;
  late final List<bool> _included;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.estimates
        .map((estimate) => _bestMatch(estimate.name, widget.foods))
        .toList();
    _grams = widget.estimates
        .map(
          (estimate) =>
              TextEditingController(text: '${estimate.grams.round()}'),
        )
        .toList();
    _included = List<bool>.filled(widget.estimates.length, true);
  }

  @override
  void dispose() {
    for (final controller in _grams) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Mahlzeit bestätigen'),
    content: SizedBox(
      width: 620,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Ordne jeden Kandidaten einem lokalen Lebensmittel zu, korrigiere die Menge oder schließe ihn aus. Erst danach wird gespeichert.',
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < widget.estimates.length; index++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _included[index],
                        title: Text(widget.estimates[index].name),
                        subtitle: Text(
                          'Modellbereich: ${widget.estimates[index].minimumGrams.round()}–${widget.estimates[index].maximumGrams.round()} g',
                        ),
                        onChanged: (value) =>
                            setState(() => _included[index] = value ?? false),
                      ),
                      DropdownButtonFormField<Food>(
                        initialValue: _selected[index],
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Lokales Lebensmittel',
                        ),
                        items: widget.foods
                            .map(
                              (food) => DropdownMenuItem(
                                value: food,
                                child: Text(
                                  food.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (food) => _selected[index] = food,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _grams[index],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Bestätigte Menge (g/ml)',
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
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: const Text('Bestätigt speichern'),
      ),
    ],
  );

  Future<void> _save() async {
    final items = <MealItem>[];
    for (var index = 0; index < widget.estimates.length; index++) {
      if (!_included[index]) continue;
      final food = _selected[index];
      final grams = double.tryParse(_grams[index].text.replaceAll(',', '.'));
      if (food == null ||
          grams == null ||
          !grams.isFinite ||
          grams <= 0 ||
          grams > 5000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Für alle eingeschlossenen Kandidaten Lebensmittel und plausible Menge angeben.',
            ),
          ),
        );
        return;
      }
      items.add(MealItem(food: food, grams: grams));
    }
    if (items.isEmpty) return;
    setState(() => _saving = true);
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final saved = await saveMealEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewMealEntry(items),
        persist: (acknowledgement) => controller.addMeal(
          items,
          label: 'Bestätigte Foto-Mahlzeit',
          acknowledgement: acknowledgement,
        ),
      );
      if (saved && mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mahlzeit konnte nicht gespeichert werden.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static Food? _bestMatch(String name, List<Food> foods) {
    final query = _tokens(name);
    if (query.isEmpty) return null;
    Food? best;
    var bestScore = 0.0;
    for (final food in foods) {
      final candidate = _tokens(food.name);
      final overlap = query.intersection(candidate).length;
      if (overlap == 0) continue;
      final score = overlap / query.union(candidate).length;
      if (score > bestScore) {
        best = food;
        bestScore = score;
      }
    }
    return bestScore >= 0.3 ? best : null;
  }

  static Set<String> _tokens(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-zäöüß0-9]+'), ' ')
      .split(' ')
      .where((token) => token.length > 2)
      .toSet();
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
