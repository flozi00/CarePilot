import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/application/carepilot_controller.dart';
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
        if (_busy) const Center(child: CircularProgressIndicator()),
      ],
    ),
  );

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
        Navigator.pop(context, food);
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

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
