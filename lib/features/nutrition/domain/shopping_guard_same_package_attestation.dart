library shopping_guard_same_package_attestation;

import 'dart:convert';

import 'package:cryptography/dart.dart';
import 'package:flutter/material.dart';

import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/label_completeness.dart';
import '../../../l10n/app_localizations.dart';
import 'live_label_ocr_consensus.dart';

part '../presentation/photo_capture_same_package_attestation.dart';

/// Opaque confirmation that the person identified a captured label as the
/// same physical package as the barcode product under review.
///
/// Only the confirmation control in this library can issue this capability.
/// It is bound to the exact in-memory live proof, barcode, and visible label
/// text. It has no storage representation and cannot be deserialized or
/// constructed by ordinary application callers.
final class ShoppingGuardSamePackageAttestation {
  ShoppingGuardSamePackageAttestation._({
    required LiveLabelOcrProof proof,
    required String barcode,
    required String labelText,
  }) : _proof = proof,
       _barcode = _requireBarcode(barcode),
       _canonicalLabelText = LabelCompletenessEvidence.canonicalizeText(
         labelText,
       ),
       persistenceFingerprint = _fingerprint(
         proof: proof,
         barcode: barcode,
         labelText: labelText,
       );

  final LiveLabelOcrProof _proof;
  final String _barcode;
  final String _canonicalLabelText;

  /// Non-secret audit fingerprint for the explicit same-package confirmation.
  /// It is historical context only and never a portable authorization.
  final String persistenceFingerprint;

  /// Whether this capability belongs to the exact proof, barcode, and label
  /// text supplied to the authoritative cross-check save.
  bool confirms({
    required LiveLabelOcrProof proof,
    required String barcode,
    required String labelText,
  }) {
    try {
      final normalizedBarcode = CatalogText.requireBarcode(barcode);
      return normalizedBarcode != null &&
          identical(_proof, proof) &&
          _barcode == normalizedBarcode &&
          _canonicalLabelText ==
              LabelCompletenessEvidence.canonicalizeText(labelText);
    } on ArgumentError {
      return false;
    }
  }

  static String _fingerprint({
    required LiveLabelOcrProof proof,
    required String barcode,
    required String labelText,
  }) => const DartSha256()
      .hashSync(
        utf8.encode(
          'carepilot.shopping-guard.same-package-v1\u0000'
          '${proof.persistenceFingerprint}\u0000'
          '${_requireBarcode(barcode)}\u0000'
          '${LabelCompletenessEvidence.canonicalizeText(labelText)}',
        ),
      )
      .bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
}

String _requireBarcode(String value) {
  final normalized = CatalogText.requireBarcode(value);
  if (normalized == null) {
    throw ArgumentError.value(value, 'barcode', 'must be a package barcode');
  }
  return normalized;
}
