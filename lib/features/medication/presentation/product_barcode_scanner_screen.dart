import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/product_barcode.dart';

/// Captures one validated medication or supplement product barcode.
///
/// No network request or local save occurs here. The calling form owns the
/// provider-specific consent and lookup after this route returns.
class ProductBarcodeScannerScreen extends StatefulWidget {
  const ProductBarcodeScannerScreen({required this.isSupplement, super.key});

  final bool isSupplement;

  @override
  State<ProductBarcodeScannerScreen> createState() =>
      _ProductBarcodeScannerScreenState();
}

class _ProductBarcodeScannerScreenState
    extends State<ProductBarcodeScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean8,
      BarcodeFormat.ean13,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.dataMatrix,
      BarcodeFormat.code128,
    ],
  );
  var _returningResult = false;
  var _invalidScan = false;
  String? _lastRejectedValue;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isSupplement
              ? l10n.supplementBarcodeScannerTitle
              : l10n.medicationBarcodeScannerTitle,
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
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
                _invalidScan
                    ? widget.isSupplement
                          ? l10n.supplementBarcodeNotSupported
                          : l10n.medicationBarcodeNotSupported
                    : l10n.productBarcodeScannerInstructions,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (_returningResult) return;
    for (final detected in capture.barcodes) {
      final rawValue = detected.rawValue;
      final barcode = ProductBarcode.tryParse(
        rawValue,
        isUpcE: detected.format == BarcodeFormat.upcE,
      );
      final supported =
          barcode != null &&
          (widget.isSupplement || barcode.ndc11Candidates.isNotEmpty);
      if (supported) {
        _returningResult = true;
        if (mounted) Navigator.of(context).pop(barcode);
        return;
      }
      if (rawValue != null && rawValue != _lastRejectedValue && mounted) {
        _lastRejectedValue = rawValue;
        setState(() => _invalidScan = true);
      }
    }
  }
}
