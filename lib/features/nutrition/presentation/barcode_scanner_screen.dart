import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/shopping_scan.dart';
import '../../../l10n/app_localizations.dart';
import '../data/open_food_facts_text_search.dart';
import 'food_display_name.dart';
import 'manual_food_dialog.dart';
import 'photo_capture_screen.dart';

enum _BarcodeScannerMessage { searching, found, notFound, lookupFailed }

/// The scanner can either save a local shopping safety record or return a
/// selected product to meal logging. The latter must not expose safety-history
/// actions that are unrelated to recording food.
enum BarcodeScannerFlow { shoppingSafety, mealLogging }

class BarcodeScannerScreen extends ConsumerStatefulWidget {
  const BarcodeScannerScreen({
    this.flow = BarcodeScannerFlow.shoppingSafety,
    super.key,
  });

  final BarcodeScannerFlow flow;

  @override
  ConsumerState<BarcodeScannerScreen> createState() =>
      _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends ConsumerState<BarcodeScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean8,
      BarcodeFormat.ean13,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  var _busy = false;
  var _savingScan = false;
  var _labelCaptureOpen = false;
  var _manualEntryAvailable = false;
  String? _barcode;
  _BarcodeScannerMessage? _message;
  Food? _foundFood;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profile = ref
        .watch(carePilotControllerProvider)
        .asData
        ?.value
        .profile;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shoppingGuardScannerTitle),
        actions: [
          if (widget.flow == BarcodeScannerFlow.shoppingSafety)
            IconButton(
              tooltip: l10n.shoppingGuardHistoryTooltip,
              onPressed: _busy || _savingScan || _labelCaptureOpen
                  ? null
                  : _openHistory,
              icon: const Icon(Icons.history_outlined),
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _detected),
          Center(
            child: Container(
              width: 280,
              height: 170,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              color: Colors.black87,
              child: Text(
                _messageText(l10n),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          if (_manualEntryAvailable || (_barcode == null && _foundFood == null))
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 88),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.flow == BarcodeScannerFlow.shoppingSafety)
                      FilledButton.icon(
                        key: const Key('shopping-guard-capture-label'),
                        onPressed: _busy || _savingScan || _labelCaptureOpen
                            ? null
                            : _openLabelCapture,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(l10n.shoppingGuardCaptureLabel),
                      ),
                    if (_manualEntryAvailable) ...[
                      if (widget.flow == BarcodeScannerFlow.shoppingSafety)
                        const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy || _savingScan || _labelCaptureOpen
                            ? null
                            : _openManualEntry,
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: Text(l10n.shoppingGuardEnterLabel),
                      ),
                    ],
                    if (_barcode != null &&
                        widget.flow == BarcodeScannerFlow.shoppingSafety) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _busy || _savingScan || _labelCaptureOpen
                            ? null
                            : _saveUnclearBarcodeScan,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: Text(
                          _savingScan
                              ? l10n.shoppingGuardSavingCheck
                              : l10n.shoppingGuardSaveUnclear,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (_foundFood != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                child: ShoppingGuardVerdictCard(
                  food: _foundFood!,
                  profile: profile,
                  onUseFood: () => Navigator.pop(context, _foundFood),
                  onSaveScan: _saveFoundProductScan,
                  onCaptureLabel: _openLabelCapture,
                  savingScan: _savingScan,
                  showSafetyActions:
                      widget.flow == BarcodeScannerFlow.shoppingSafety,
                ),
              ),
            ),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  Future<void> _detected(BarcodeCapture capture) async {
    if (_busy || _savingScan || _labelCaptureOpen) return;
    final code = capture.barcodes
        .map((value) => value.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (code == null) return;
    setState(() {
      _busy = true;
      _barcode = code;
      _manualEntryAvailable = false;
      _message = _BarcodeScannerMessage.searching;
    });
    await _controller.stop();
    try {
      final lookup = await ref
          .read(carePilotControllerProvider.notifier)
          .lookupBarcode(code);
      if (!mounted) return;
      switch (lookup) {
        case LocalBarcodeFoodLookup(:final food):
          setState(() {
            _busy = false;
            _foundFood = food;
            _message = _BarcodeScannerMessage.found;
          });
        case OpenFoodFactsBarcodeLookup(:final candidate):
          final reviewedFood = await showDialog<Food>(
            context: context,
            builder: (dialogContext) =>
                reviewedOpenFoodFactsBarcodeDialog(dialogContext, candidate),
          );
          if (!mounted) return;
          setState(() {
            _busy = false;
            _foundFood = reviewedFood;
            _manualEntryAvailable = reviewedFood == null;
            _message = reviewedFood == null
                ? null
                : _BarcodeScannerMessage.found;
          });
        case null:
          setState(() {
            _busy = false;
            _manualEntryAvailable = true;
            _message = _BarcodeScannerMessage.notFound;
          });
      }
    } on Object catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _manualEntryAvailable = true;
        _message = _BarcodeScannerMessage.lookupFailed;
      });
    }
  }

  Future<void> _openHistory() async {
    try {
      await _controller.stop();
    } on Object {
      // Opening local history must remain available if the camera is stopping.
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _ShoppingScanHistoryScreen(),
      ),
    );
    if (!mounted || _foundFood != null || _manualEntryAvailable) return;
    try {
      await _controller.start();
    } on Object {
      // The scanner already exposes the normal camera failure state.
    }
  }

  Future<void> _saveFoundProductScan(ShoppingAssessment? _) async {
    final food = _foundFood;
    if (food == null || _savingScan) return;
    setState(() => _savingScan = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveShoppingProductScan(
            barcode: _barcode ?? food.barcode,
            product: food,
          );
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.shoppingGuardCheckSaved)));
      }
    } on Object {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.shoppingGuardCheckSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _savingScan = false);
    }
  }

  Future<void> _saveUnclearBarcodeScan() async {
    final barcode = _barcode;
    if (barcode == null || _savingScan) return;
    setState(() => _savingScan = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveUnresolvedShoppingBarcodeScan(barcode: barcode);
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.shoppingGuardUnclearCheckSaved)),
        );
      }
    } on Object {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.shoppingGuardCheckSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _savingScan = false);
    }
  }

  Future<void> _openManualEntry() async {
    final food = await showDialog<Food>(
      context: context,
      builder: (_) => ManualFoodDialog(initialBarcode: _barcode),
    );
    if (food != null && mounted) Navigator.pop(context, food);
  }

  Future<void> _openLabelCapture() async {
    final barcode = _barcode;
    final product = _foundFood;
    if (_busy || _savingScan || _labelCaptureOpen) return;
    setState(() => _labelCaptureOpen = true);
    try {
      try {
        await _controller.stop();
      } on Object {
        // The local label capture remains available if the scanner is already
        // stopped or the camera cannot be released cleanly.
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PhotoCaptureScreen.shoppingGuardLabel(
            barcode: barcode,
            crossCheckedProduct: product,
          ),
        ),
      );
      if (!mounted ||
          _busy ||
          _savingScan ||
          _foundFood != null ||
          _manualEntryAvailable) {
        return;
      }
      try {
        await _controller.start();
      } on Object {
        // Returning from label capture must not strand the route if the
        // camera cannot be reacquired. The scanner continues to expose its
        // normal platform failure state.
      }
    } finally {
      if (mounted) setState(() => _labelCaptureOpen = false);
    }
  }

  String _messageText(AppLocalizations l10n) => switch (_message) {
    _BarcodeScannerMessage.searching => l10n.shoppingGuardSearchingProduct,
    _BarcodeScannerMessage.found => l10n.shoppingGuardProductFound,
    _BarcodeScannerMessage.notFound => l10n.shoppingGuardProductNotFound,
    _BarcodeScannerMessage.lookupFailed => l10n.shoppingGuardLookupFailed,
    null => l10n.shoppingGuardScannerPrivacyNotice,
  };
}

class ShoppingGuardVerdictCard extends StatelessWidget {
  const ShoppingGuardVerdictCard({
    required this.food,
    required this.profile,
    required this.onUseFood,
    required this.onSaveScan,
    required this.savingScan,
    this.onCaptureLabel,
    this.showSafetyActions = true,
    super.key,
  });

  final Food food;
  final UserProfile? profile;
  final VoidCallback onUseFood;
  final ValueChanged<ShoppingAssessment?> onSaveScan;
  final bool savingScan;
  final VoidCallback? onCaptureLabel;
  final bool showSafetyActions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final assessment = profile == null
        ? null
        : const FoodSafetyScreening().assess(food, profile!);
    final verdict = assessment?.verdict ?? ShoppingVerdict.notConfigured;
    final hasUnsupportedEatingProfile =
        assessment?.hasUnsupportedEatingProfile == true;
    final (
      icon,
      title,
      detail,
    ) = hasUnsupportedEatingProfile && verdict != ShoppingVerdict.conflict
        ? (
            Icons.help_outline,
            l10n.foodSafetyUnsupportedEatingProfileTitle,
            l10n.foodSafetyUnsupportedEatingProfileDetail,
          )
        : switch (verdict) {
            ShoppingVerdict.conflict => (
              Icons.warning_amber_rounded,
              l10n.shoppingGuardConflictTitle,
              assessment!.isTraceMatch
                  ? l10n.shoppingGuardConflictTraceDetail
                  : l10n.shoppingGuardConflictDetail,
            ),
            ShoppingVerdict.noListedAllergens => (
              Icons.check_circle_outline,
              l10n.shoppingGuardNoListedAllergensTitle,
              l10n.shoppingGuardNoListedAllergensDetail,
            ),
            ShoppingVerdict.unclear => (
              Icons.help_outline,
              l10n.shoppingGuardUnclearTitle,
              l10n.shoppingGuardUnclearDetail,
            ),
            ShoppingVerdict.notConfigured => (
              Icons.tune_outlined,
              l10n.shoppingGuardProfileNotConfiguredTitle,
              l10n.shoppingGuardProfileNotConfiguredDetail,
            ),
          };
    final color = switch (verdict) {
      ShoppingVerdict.conflict => Theme.of(context).colorScheme.errorContainer,
      ShoppingVerdict.noListedAllergens => Theme.of(
        context,
      ).colorScheme.primaryContainer,
      _ => Theme.of(context).colorScheme.secondaryContainer,
    };
    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    localizedFoodName(context, food),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(detail),
            if (hasUnsupportedEatingProfile &&
                verdict == ShoppingVerdict.conflict) ...[
              const SizedBox(height: 4),
              Text(l10n.foodSafetyUnsupportedEatingProfileDetail),
            ],
            if (food.servingSize != null || food.nutriScoreGrade != null) ...[
              const SizedBox(height: 8),
              Text(
                [
                  if (food.servingSize != null)
                    l10n.shoppingGuardServingSize(food.servingSize!),
                  if (food.nutriScoreGrade != null)
                    l10n.shoppingGuardNutriScore(
                      food.nutriScoreGrade!.toUpperCase(),
                    ),
                ].join(' · '),
                style: const TextStyle(fontSize: 12),
              ),
            ],
            if (showSafetyActions) ...[
              const SizedBox(height: 12),
              Text(
                l10n.shoppingGuardRecordNotice,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
            ] else
              const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (showSafetyActions && onCaptureLabel != null)
                  OutlinedButton.icon(
                    onPressed: savingScan ? null : onCaptureLabel,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(l10n.shoppingGuardCrossCheckCapture),
                  ),
                if (showSafetyActions)
                  OutlinedButton.icon(
                    onPressed: savingScan ? null : () => onSaveScan(assessment),
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: Text(
                      savingScan
                          ? l10n.shoppingGuardSavingCheck
                          : l10n.shoppingGuardSaveCheck,
                    ),
                  ),
                FilledButton.icon(
                  onPressed: onUseFood,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.shoppingGuardUseProduct),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShoppingScanHistoryScreen extends ConsumerWidget {
  const _ShoppingScanHistoryScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(carePilotControllerProvider);
    final scans = state.asData?.value.shoppingScans;
    if (scans == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.shoppingGuardHistoryTitle)),
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator.adaptive()
              : FilledButton.icon(
                  onPressed: () =>
                      ref.read(carePilotControllerProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.shoppingGuardHistoryReload),
                ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shoppingGuardHistoryTitle),
        actions: [
          if (scans.isNotEmpty)
            IconButton(
              tooltip: l10n.shoppingGuardHistoryClearTooltip,
              onPressed: () => _clear(context, ref, scans.length),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: scans.isEmpty
          ? const ShoppingGuardHistoryEmpty()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.shoppingGuardHistoryNotice),
                  ),
                ),
                const SizedBox(height: 8),
                for (final scan in scans)
                  ShoppingGuardHistoryCard(
                    scan: scan,
                    onDelete: () => _delete(context, ref, scan),
                  ),
              ],
            ),
    );
  }

  Future<void> _clear(BuildContext context, WidgetRef ref, int count) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.shoppingGuardHistoryClearTitle),
        content: Text(l10n.shoppingGuardHistoryClearDetail(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.shoppingGuardKeepHistory),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.shoppingGuardHistoryClear),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final deleted = await ref
          .read(carePilotControllerProvider.notifier)
          .clearShoppingScanHistory();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.shoppingGuardHistoryDeleted(deleted))),
      );
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.shoppingGuardHistoryClearFailed)),
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ShoppingScan scan,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.shoppingGuardHistoryDeleteTitle),
        content: Text(l10n.shoppingGuardHistoryDeleteDetail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.shoppingGuardKeepHistory),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .deleteShoppingScan(scan);
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.shoppingGuardHistoryDeleteFailed)),
      );
    }
  }
}

class ShoppingGuardHistoryEmpty extends StatelessWidget {
  const ShoppingGuardHistoryEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history_outlined, size: 48),
            const SizedBox(height: 12),
            Text(
              l10n.shoppingGuardHistoryEmptyTitle,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.shoppingGuardHistoryEmptyDetail,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class ShoppingGuardHistoryCard extends StatelessWidget {
  const ShoppingGuardHistoryCard({
    required this.scan,
    required this.onDelete,
    super.key,
  });

  final ShoppingScan scan;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final combinedEvidence =
        scan.basis == ShoppingScanBasis.crossCheckedProductAndLabel
        ? scan.combinedEvidence
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_icon(scan.verdict)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    scan.productName ??
                        (scan.barcode == null
                            ? l10n.shoppingGuardStoredLabel
                            : l10n.shoppingGuardBarcodeTitle(scan.barcode!)),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.shoppingGuardHistoryDeleteTooltip,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.shoppingGuardHistorySummary(
                _verdictLabel(l10n, scan.verdict),
                _basisLabel(l10n, scan.basis),
                _formatTimestamp(context, scan.scannedAt),
              ),
            ),
            if (combinedEvidence != null) ...[
              const SizedBox(height: 8),
              ShoppingGuardCrossCheckSourceBreakdown(
                productVerdict: combinedEvidence.productVerdict,
                productMatchedTerms: combinedEvidence.productMatchedTerms,
                labelVerdict: combinedEvidence.labelVerdict,
                labelMatchedTerms: combinedEvidence.labelMatchedTerms,
                labelIncompletenessReasons:
                    combinedEvidence.labelIncompletenessReasons,
              ),
            ] else if (scan.matchedTerms.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                l10n.shoppingGuardHistoryRecognizedNotes(
                  scan.matchedTerms.join(', '),
                ),
              ),
            ],
            if (scan.hasUnsupportedEatingProfile &&
                scan.verdict == ShoppingVerdict.unclear) ...[
              const SizedBox(height: 6),
              Text(l10n.foodSafetyUnsupportedEatingProfileDetail),
            ],
            if (scan.capturedLabelText != null) ...[
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: () => _showLabelText(context),
                icon: const Icon(Icons.visibility_outlined),
                label: Text(l10n.shoppingGuardViewStoredLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showLabelText(BuildContext context) {
    final labelText = scan.capturedLabelText;
    if (labelText == null) return;
    final l10n = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.shoppingGuardStoredLabelTitle),
        content: SingleChildScrollView(child: SelectableText(labelText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }
}

IconData _icon(ShoppingVerdict verdict) => switch (verdict) {
  ShoppingVerdict.conflict => Icons.warning_amber_rounded,
  ShoppingVerdict.noListedAllergens => Icons.check_circle_outline,
  ShoppingVerdict.unclear => Icons.help_outline,
  ShoppingVerdict.notConfigured => Icons.tune_outlined,
};

String _verdictLabel(AppLocalizations l10n, ShoppingVerdict verdict) =>
    shoppingGuardVerdictLabel(l10n, verdict);

String _basisLabel(AppLocalizations l10n, ShoppingScanBasis basis) =>
    switch (basis) {
      ShoppingScanBasis.productData => l10n.shoppingGuardHistoryProductData,
      ShoppingScanBasis.labelText => l10n.shoppingGuardHistoryLabelText,
      ShoppingScanBasis.crossCheckedProductAndLabel =>
        l10n.shoppingGuardHistoryCrossChecked,
    };

String _formatTimestamp(BuildContext context, DateTime value) {
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(value)} ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
