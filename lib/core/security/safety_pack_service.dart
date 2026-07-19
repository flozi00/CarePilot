import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../domain/models.dart';
import '../domain/safety_rule_validation.dart';
import '../domain/substance_catalog.dart';
import 'data_pack_verifier.dart';

class SafetyPackService {
  const SafetyPackService();

  static const _encodedPublicKey = String.fromEnvironment(
    'CARE_PILOT_RULE_PUBLIC_KEY',
  );

  bool get isVerifierConfigured {
    try {
      return base64Decode(_encodedPublicKey).length == 32;
    } on FormatException {
      return false;
    }
  }

  Future<({Map<String, Object?> manifest, List<SafetyRule> rules})> verify(
    Uint8List bytes,
  ) async {
    if (!isVerifierConfigured) {
      throw StateError(
        'Kein vertrauenswürdiger Regelpaket-Schlüssel in diesem Build',
      );
    }
    final verified = await DataPackVerifier(
      publicKey: SimplePublicKey(
        base64Decode(_encodedPublicKey),
        type: KeyPairType.ed25519,
      ),
    ).verify(bytes);
    final rawRules = verified.payload['rules']! as List;
    return (
      manifest: verified.manifest,
      rules: parseVerifiedRules(
        rawRules,
        schemaVersion: verified.schemaVersion,
      ),
    );
  }

  /// Parses rule records only after the envelope has been signature-verified.
  /// Keeping this structural validation separate makes semantic edge cases
  /// testable without a production signing key.
  static List<SafetyRule> parseVerifiedRules(
    List rawRules, {
    int schemaVersion = 1,
  }) {
    if (!DataPackVerifier.supportedSchemaVersions.contains(schemaVersion)) {
      throw const FormatException('Unbekannte Datenpaket-Schemaversion');
    }
    if (rawRules.isEmpty || rawRules.length > 50000) {
      throw const FormatException('Ungültige Anzahl Sicherheitsregeln');
    }
    final rules = rawRules
        .map((raw) {
          if (raw is! Map || raw.keys.any((key) => key is! String)) {
            throw const FormatException('Ungültige Sicherheitsregel');
          }
          final value = Map<String, Object?>.from(raw);
          String field(String name, {int maximum = 2000}) {
            final text = value[name];
            if (text is! String ||
                text.trim().isEmpty ||
                text.length > maximum) {
              throw FormatException('Ungültiges Regelfeld: $name');
            }
            return text.trim();
          }

          final severityName = field('severity', maximum: 20);
          final severity = SafetySeverity.values
              .where((value) => value.name == severityName)
              .firstOrNull;
          if (severity == null) {
            throw const FormatException('Unbekannte Warnstufe');
          }
          final rawIngredientA = field('ingredientA', maximum: 160);
          final rawIngredientB = field('ingredientB', maximum: 160);
          final matchCount = value['minimumMatchCount'];
          final minimumMatchCount =
              matchCount is num &&
                  matchCount.isFinite &&
                  matchCount == matchCount.roundToDouble() &&
                  matchCount >= 2 &&
                  matchCount <= 20
              ? matchCount.toInt()
              : null;
          if (matchCount != null && minimumMatchCount == null) {
            throw const FormatException('Ungültige Mindestanzahl');
          }
          final ingredientA = SafetyRuleValidation.canonicalizeSubject(
            rawIngredientA,
            schemaVersion: schemaVersion,
          );
          final ingredientB = SafetyRuleValidation.canonicalizeSubject(
            rawIngredientB,
            schemaVersion: schemaVersion,
          );
          final reviewedAt = DateTime.tryParse(
            field('reviewedAt', maximum: 40),
          );
          if (reviewedAt == null) {
            throw const FormatException('Ungültiges fachliches Prüfdatum');
          }
          final spacingHours = value['minimumSpacingHours'];
          final minimumSpacingHours = spacingHours is num
              ? spacingHours.toDouble()
              : null;
          if (minimumSpacingHours != null &&
              (!minimumSpacingHours.isFinite ||
                  minimumSpacingHours <= 0 ||
                  minimumSpacingHours > 48)) {
            throw const FormatException('Ungültiger Mindestabstand');
          }
          if (severity == SafetySeverity.spacing &&
              minimumSpacingHours == null) {
            throw const FormatException(
              'Abstandsregel benötigt einen Mindestabstand',
            );
          }
          final rule = SafetyRule(
            id: field('id', maximum: 160),
            ingredientA: ingredientA,
            ingredientB: ingredientB,
            severity: severity,
            problem: field('problem'),
            action: field('action'),
            evidenceQuality: field('evidenceQuality', maximum: 300),
            source: field('source', maximum: 1000),
            reviewedAt: reviewedAt.toUtc(),
            minimumSpacingHours: minimumSpacingHours,
            minimumMatchCount: minimumMatchCount,
          );
          final issue = SafetyRuleValidation.issueFor(
            rule,
            schemaVersion: schemaVersion,
          );
          if (issue != null) throw FormatException(issue);
          if (SubstanceCatalog.normalizeSafetySubject(ingredientA) ==
                  SubstanceCatalog.normalizeSafetySubject(ingredientB) &&
              minimumMatchCount == null) {
            throw const FormatException('Selbstinteraktion ist nicht zulässig');
          }
          return rule;
        })
        .toList(growable: false);
    if (rules.map((rule) => rule.id).toSet().length != rules.length) {
      throw const FormatException('Doppelte Regel-ID');
    }
    return rules;
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
