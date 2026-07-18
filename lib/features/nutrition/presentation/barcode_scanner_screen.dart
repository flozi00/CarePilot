import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/models.dart';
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
      appBar: AppBar(title: const Text('Barcode scannen')),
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
                child: FilledButton.icon(
                  onPressed: _openManualEntry,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Etikett manuell eingeben'),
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
  });

  final Food food;
  final UserProfile? profile;
  final VoidCallback onUseFood;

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
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onUseFood,
                icon: const Icon(Icons.add),
                label: const Text('Produkt übernehmen'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
