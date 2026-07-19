part of shopping_guard_same_package_attestation;

/// The only UI control allowed to issue a same-package confirmation.
///
/// A new capability is emitted only when a person selects the control while
/// an exact live proof, package barcode, and visible label text are all
/// present. Callers must discard the capability whenever any of those inputs
/// change.
class ShoppingGuardSamePackageConfirmation extends StatelessWidget {
  const ShoppingGuardSamePackageConfirmation({
    required this.liveOcrProof,
    required this.barcode,
    required this.labelText,
    required this.confirmed,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final LiveLabelOcrProof? liveOcrProof;
  final String? barcode;
  final String labelText;
  final bool confirmed;
  final bool enabled;
  final ValueChanged<ShoppingGuardSamePackageAttestation?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final normalizedBarcode = _confirmableBarcodeOrNull(barcode);
    final proof = liveOcrProof;
    final hasMatchingCapture =
        proof != null &&
        normalizedBarcode != null &&
        proof.matchesCaptureContextBarcode(normalizedBarcode) &&
        proof.matchesText(labelText);
    final canConfirm = enabled && hasMatchingCapture;
    return CheckboxListTile(
      key: const Key('photo-capture-same-package-attestation'),
      contentPadding: EdgeInsets.zero,
      // A retained capability can become stale while this widget remains
      // mounted (for example when its live proof ages out). Never present a
      // disabled, stale confirmation as if it were still active.
      value: confirmed && canConfirm,
      onChanged: !canConfirm
          ? null
          : (value) {
              final currentProof = liveOcrProof;
              final currentBarcode = normalizedBarcode;
              if (value != true ||
                  currentProof == null ||
                  currentBarcode == null ||
                  !currentProof.matchesCaptureContextBarcode(currentBarcode) ||
                  !currentProof.matchesText(labelText)) {
                onChanged(null);
                return;
              }
              onChanged(
                ShoppingGuardSamePackageAttestation._(
                  proof: currentProof,
                  barcode: currentBarcode,
                  labelText: labelText,
                ),
              );
            },
      title: Text(l10n.shoppingGuardSamePackageAttestationTitle),
      subtitle: Text(l10n.shoppingGuardSamePackageAttestationDetail),
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}

String? _confirmableBarcodeOrNull(String? value) {
  try {
    return CatalogText.requireBarcode(value);
  } on ArgumentError {
    return null;
  }
}
