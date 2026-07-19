import 'models.dart';
import 'substance_catalog.dart';

/// Shared, fail-closed semantic validation for persisted safety rules.
///
/// Rule packs are normally parsed by [SafetyPackService], but repository
/// callers and legacy database rows can bypass that parser. Keeping the ATC
/// checks here gives each boundary the same interpretation of a typed subject.
class SafetyRuleValidation {
  const SafetyRuleValidation._();

  static const supportedPackSchemaVersions = <int>{1, 2};

  // Treat any leading "atc" token followed by punctuation or whitespace as a
  // typed-subject attempt. This prevents malformed selectors such as
  // "atc :N06AB" from degrading into literal free text.
  static final _atcLikeSubjectPattern = RegExp(
    r'^\s*atc(?=$|[^a-z0-9])',
    caseSensitive: false,
  );

  static bool isAtcLikeSubject(Object? value) =>
      value is String && _atcLikeSubjectPattern.hasMatch(value);

  static bool isValidMinimumMatchCount(int? value) =>
      value == null || (value >= 2 && value <= 20);

  /// Canonicalizes a typed ATC subject or rejects an ATC-like malformed value.
  /// Non-ATC subjects are returned unchanged for the existing normalizer.
  static String canonicalizeSubject(
    String value, {
    required int schemaVersion,
  }) {
    if (!isAtcLikeSubject(value)) return value;
    if (schemaVersion != 2) {
      throw const FormatException(
        'ATC-Regelsubjekte benötigen Datenpaket-Schema 2',
      );
    }
    final normalized = SubstanceCatalog.normalizeAtcSubject(value);
    if (normalized == null) {
      throw const FormatException('Ungültiges ATC-Regelsubjekt');
    }
    return normalized;
  }

  /// Returns a human-readable reason when [rule] cannot be assessed safely.
  /// A `null` result means its typed ATC semantics are safe for the schema.
  static String? issueFor(SafetyRule rule, {required int schemaVersion}) {
    if (!supportedPackSchemaVersions.contains(schemaVersion)) {
      return 'Unbekannte Datenpaket-Schemaversion';
    }
    if (!isValidMinimumMatchCount(rule.minimumMatchCount)) {
      return 'Ungültige Mindestanzahl';
    }
    final spacing = rule.minimumSpacingHours;
    if (spacing != null &&
        (!spacing.isFinite || spacing <= 0 || spacing > 48)) {
      return 'Ungültiger Mindestabstand';
    }
    if (rule.severity == SafetySeverity.spacing && spacing == null) {
      return 'Abstandsregel benötigt einen Mindestabstand';
    }

    final atcLikeA = isAtcLikeSubject(rule.ingredientA);
    final atcLikeB = isAtcLikeSubject(rule.ingredientB);
    final atcA = SubstanceCatalog.normalizeAtcSubject(rule.ingredientA);
    final atcB = SubstanceCatalog.normalizeAtcSubject(rule.ingredientB);
    if ((atcLikeA && atcA == null) || (atcLikeB && atcB == null)) {
      return 'Ungültiges ATC-Regelsubjekt';
    }
    if ((atcLikeA || atcLikeB) && schemaVersion != 2) {
      return 'ATC-Regelsubjekte benötigen Datenpaket-Schema 2';
    }
    if (atcA == null && atcB == null) return null;

    if (atcA != null && atcB != null) {
      if (!SubstanceCatalog.atcSubjectsOverlap(atcA, atcB)) return null;
      if (atcA == atcB &&
          rule.minimumMatchCount != null &&
          isValidMinimumMatchCount(rule.minimumMatchCount)) {
        return null;
      }
      return 'Überlappende ATC-Regelsubjekte sind nicht zulässig';
    }

    final otherSubject = atcA == null ? rule.ingredientA : rule.ingredientB;
    if (!_isFoodOrConditionSubject(otherSubject)) {
      return 'ATC-Regelsubjekte dürfen nur mit ATC, Lebensmitteln oder Bedingungen kombiniert werden';
    }
    if (rule.severity == SafetySeverity.spacing) {
      return 'ATC-Regelsubjekte dürfen keine Abstandsregel mit Lebensmitteln oder Bedingungen bilden';
    }
    return null;
  }

  static bool isSemanticallyValid(
    SafetyRule rule, {
    required int schemaVersion,
  }) => issueFor(rule, schemaVersion: schemaVersion) == null;

  static bool _isFoodOrConditionSubject(String subject) {
    final normalized = SubstanceCatalog.normalizeLoose(subject);
    return normalized.startsWith('food ') ||
        normalized.startsWith('condition ');
  }
}
