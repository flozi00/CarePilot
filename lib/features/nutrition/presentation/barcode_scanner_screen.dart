import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/shopping_scan.dart';
import 'manual_food_dialog.dart';

class BarcodeScannerScreen extends ConsumerStatefulWidget {
  const BarcodeScannerScreen({super.key});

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
  var _manualEntryAvailable = false;
  String? _barcode;
  String? _message;
  Food? _foundFood;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref
        .watch(carePilotControllerProvider)
        .asData
        ?.value
        .profile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Barcode scannen'),
        actions: [
          IconButton(
            tooltip: 'Lokaler Prüfverlauf',
            onPressed: _busy || _savingScan ? null : _openHistory,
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
                _message ??
                    'Nur der Barcode wird bei aktivierter Online-Abfrage an Open Food Facts gesendet.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          if (_manualEntryAvailable)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 88),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: _savingScan ? null : _openManualEntry,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Etikett manuell eingeben'),
                    ),
                    if (_barcode != null) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _savingScan ? null : _saveUnclearBarcodeScan,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: Text(
                          _savingScan
                              ? 'Prüfung wird gespeichert …'
                              : 'Ohne Etikett als unklar speichern',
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
                child: _ShoppingVerdictCard(
                  food: _foundFood!,
                  profile: profile,
                  onUseFood: () => Navigator.pop(context, _foundFood),
                  onSaveScan: _saveFoundProductScan,
                  savingScan: _savingScan,
                ),
              ),
            ),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  Future<void> _detected(BarcodeCapture capture) async {
    if (_busy) return;
    final code = capture.barcodes
        .map((value) => value.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (code == null) return;
    setState(() {
      _busy = true;
      _barcode = code;
      _manualEntryAvailable = false;
      _message = 'Produkt wird lokal gesucht …';
    });
    await _controller.stop();
    try {
      final Food? food = await ref
          .read(carePilotControllerProvider.notifier)
          .lookupBarcode(code);
      if (!mounted) return;
      if (food != null) {
        setState(() {
          _busy = false;
          _foundFood = food;
          _message =
              'Produkt gefunden. Sicherheitsangaben vor dem Übernehmen prüfen.';
        });
      } else {
        setState(() {
          _busy = false;
          _manualEntryAvailable = true;
          _message =
              'Kein Treffer. Du kannst das Herstelleretikett jetzt lokal übertragen.';
        });
      }
    } on Object catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _manualEntryAvailable = true;
        _message =
            'Abfrage fehlgeschlagen. Bitte Verbindung prüfen oder das Etikett manuell erfassen.';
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

  Future<void> _saveFoundProductScan(ShoppingAssessment? assessment) async {
    final food = _foundFood;
    if (food == null || _savingScan) return;
    setState(() => _savingScan = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveShoppingScan(
            verdict: assessment?.verdict ?? ShoppingVerdict.notConfigured,
            basis: ShoppingScanBasis.productData,
            barcode: _barcode ?? food.barcode,
            product: food,
            matchedTerms: assessment?.matchedTags ?? const [],
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Prüfung lokal gespeichert. Es wurde kein Tagebucheintrag angelegt.',
            ),
          ),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prüfung konnte nicht gespeichert werden.'),
          ),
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
          .saveShoppingScan(
            verdict: ShoppingVerdict.unclear,
            basis: ShoppingScanBasis.productData,
            barcode: barcode,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unklare Prüfung lokal gespeichert. Bitte das Etikett weiterhin prüfen.',
            ),
          ),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prüfung konnte nicht gespeichert werden.'),
          ),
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
}

class _ShoppingVerdictCard extends StatelessWidget {
  const _ShoppingVerdictCard({
    required this.food,
    required this.profile,
    required this.onUseFood,
    required this.onSaveScan,
    required this.savingScan,
  });

  final Food food;
  final UserProfile? profile;
  final VoidCallback onUseFood;
  final ValueChanged<ShoppingAssessment?> onSaveScan;
  final bool savingScan;

  @override
  Widget build(BuildContext context) {
    final assessment = profile == null
        ? null
        : const FoodSafetyScreening().assess(food, profile!);
    final verdict = assessment?.verdict ?? ShoppingVerdict.notConfigured;
    final (icon, title, detail) = switch (verdict) {
      ShoppingVerdict.conflict => (
        Icons.warning_amber_rounded,
        'Nicht passend zu deinem Profil',
        assessment!.isTraceMatch
            ? 'Ein profilrelevanter Spurenhinweis wurde in den Produktdaten gefunden.'
            : 'Ein profilrelevantes Allergen wurde in den Produktdaten gefunden.',
      ),
      ShoppingVerdict.noListedAllergens => (
        Icons.check_circle_outline,
        'Keine passenden Allergene in den Produktdaten',
        'Das ist eine Aussage über die gelisteten Daten, keine Sicherheitsgarantie. Etikett bei Unsicherheit prüfen.',
      ),
      ShoppingVerdict.unclear => (
        Icons.help_outline,
        'Allergenangaben unvollständig',
        'Für dein Profil fehlen verwertbare Allergen- oder Spurenangaben. Herstelleretikett prüfen.',
      ),
      ShoppingVerdict.notConfigured => (
        Icons.tune_outlined,
        'Kein Einkaufsprofil eingerichtet',
        'Lege Allergien, Unverträglichkeiten oder eine glutenfreie Ernährungsform im Profil an, um einen persönlichen Hinweis zu erhalten.',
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
                    food.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(detail),
            if (food.servingSize != null || food.nutriScoreGrade != null) ...[
              const SizedBox(height: 8),
              Text(
                [
                  if (food.servingSize != null) 'Portion: ${food.servingSize}',
                  if (food.nutriScoreGrade != null)
                    'Nutri-Score: ${food.nutriScoreGrade!.toUpperCase()}',
                ].join(' · '),
                style: const TextStyle(fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Der Verlauf speichert diese angezeigte Prüfung nur nach deinem Tippen. Er legt keinen Tagebucheintrag an.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: savingScan ? null : () => onSaveScan(assessment),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(
                    savingScan
                        ? 'Prüfung wird gespeichert …'
                        : 'Prüfung lokal speichern',
                  ),
                ),
                FilledButton.icon(
                  onPressed: onUseFood,
                  icon: const Icon(Icons.add),
                  label: const Text('Produkt übernehmen'),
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
    final state = ref.watch(carePilotControllerProvider);
    final scans = state.asData?.value.shoppingScans;
    if (scans == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lokaler Prüfverlauf')),
        body: Center(
          child: state.isLoading
              ? const CircularProgressIndicator.adaptive()
              : FilledButton.icon(
                  onPressed: () =>
                      ref.read(carePilotControllerProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Erneut laden'),
                ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lokaler Prüfverlauf'),
        actions: [
          if (scans.isNotEmpty)
            IconButton(
              tooltip: 'Prüfverlauf leeren',
              onPressed: () => _clear(context, ref, scans.length),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: scans.isEmpty
          ? const _ShoppingScanHistoryEmpty()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Der Verlauf ist eine Momentaufnahme der damals angezeigten Prüfung. Bei geändertem Profil, neuer Rezeptur oder Unsicherheit bitte erneut prüfen. Einträge bleiben lokal und erscheinen nur in einem von dir erstellten verschlüsselten Backup.',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final scan in scans) _ScanHistoryCard(scan: scan),
              ],
            ),
    );
  }

  Future<void> _clear(BuildContext context, WidgetRef ref, int count) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Prüfverlauf leeren?'),
        content: Text(
          '$count gespeicherte Prüfungen werden von diesem Gerät entfernt. Tagebuch und Lebensmittel bleiben unverändert.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Behalten'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Verlauf leeren'),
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
        SnackBar(
          content: Text(
            deleted == 1
                ? 'Eine Prüfung wurde entfernt.'
                : '$deleted Prüfungen wurden entfernt.',
          ),
        ),
      );
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prüfverlauf konnte nicht geleert werden.'),
        ),
      );
    }
  }
}

class _ShoppingScanHistoryEmpty extends StatelessWidget {
  const _ShoppingScanHistoryEmpty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.history_outlined, size: 48),
          const SizedBox(height: 12),
          Text(
            'Noch keine Prüfungen gespeichert',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Eine Prüfung wird nur gespeichert, wenn du im Scanner auf „Prüfung lokal speichern“ tippst. Sie erstellt keinen Tagebucheintrag und bleibt auf diesem Gerät, bis du sie löschst.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _ScanHistoryCard extends ConsumerWidget {
  const _ScanHistoryCard({required this.scan});

  final ShoppingScan scan;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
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
                          ? 'Gespeichertes Etikett'
                          : 'Barcode ${scan.barcode}'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Prüfung löschen',
                onPressed: () => _delete(context, ref),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${_verdictLabel(scan.verdict)} · ${_basisLabel(scan.basis)} · ${_formatTimestamp(context, scan.scannedAt)}',
          ),
          if (scan.matchedTerms.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Erkannte Hinweise: ${scan.matchedTerms.join(', ')}'),
          ],
          if (scan.capturedLabelText != null) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => _showLabelText(context),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Gespeicherten Etiketttext ansehen'),
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Prüfung löschen?'),
        content: const Text(
          'Diese lokale Verlaufsprüfung wird entfernt. Tagebuch und Lebensmittel bleiben unverändert.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Behalten'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Löschen'),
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
        const SnackBar(content: Text('Prüfung konnte nicht gelöscht werden.')),
      );
    }
  }

  void _showLabelText(BuildContext context) {
    final labelText = scan.capturedLabelText;
    if (labelText == null) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Gespeicherter Etiketttext'),
        content: SingleChildScrollView(child: SelectableText(labelText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Schließen'),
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

String _verdictLabel(ShoppingVerdict verdict) => switch (verdict) {
  ShoppingVerdict.conflict => 'Nicht passend zum damaligen Profil',
  ShoppingVerdict.noListedAllergens => 'Keine passenden Allergene gelistet',
  ShoppingVerdict.unclear => 'Unklar – Etikett prüfen',
  ShoppingVerdict.notConfigured => 'Kein Einkaufsprofil eingerichtet',
};

String _basisLabel(ShoppingScanBasis basis) => switch (basis) {
  ShoppingScanBasis.productData => 'Produktdaten',
  ShoppingScanBasis.labelText => 'Etiketttext',
};

String _formatTimestamp(BuildContext context, DateTime value) {
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(value)} ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value))}';
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
