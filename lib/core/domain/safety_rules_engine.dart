import 'models.dart';

class SafetyRulesEngine {
  const SafetyRulesEngine({required this.rules, required this.isPackCurrent});

  final List<SafetyRule> rules;
  final bool isPackCurrent;

  List<SafetyAssessment> assess(List<Medication> medications) {
    final ingredients = medications
        .expand((medication) => medication.ingredients)
        .map((ingredient) => _normalize(ingredient.name))
        .where((ingredient) => ingredient.isNotEmpty)
        .toSet();
    if (!isPackCurrent || rules.isEmpty) {
      if (ingredients.length < 2) return const [];
      return [
        SafetyAssessment(
          severity: SafetySeverity.insufficient,
          title: 'Kombination prüfen: ${ingredients.take(3).join(' + ')}',
          problem:
              'Für diese Kombination ist kein aktuelles, fachlich geprüftes Offline-Regelwerk verfügbar.',
          action:
              'Vor der gemeinsamen Einnahme ärztlich oder pharmazeutisch prüfen.',
          evidenceQuality: 'Nicht verfügbar',
          source: 'Keine lizenzierte klinische Datenquelle installiert',
          reviewedAt: null,
          ruleId: null,
        ),
      ];
    }

    final assessments = <SafetyAssessment>[];
    for (final rule in rules) {
      if (ingredients.contains(_normalize(rule.ingredientA)) &&
          ingredients.contains(_normalize(rule.ingredientB))) {
        assessments.add(
          SafetyAssessment(
            severity: rule.severity,
            title: '${rule.ingredientA} + ${rule.ingredientB}',
            problem: rule.problem,
            action: rule.action,
            evidenceQuality: rule.evidenceQuality,
            source: rule.source,
            reviewedAt: rule.reviewedAt,
            ruleId: rule.id,
          ),
        );
      }
    }
    assessments.sort(
      (a, b) => _weight(b.severity).compareTo(_weight(a.severity)),
    );
    return assessments;
  }

  static int _weight(SafetySeverity severity) => switch (severity) {
    SafetySeverity.critical => 5,
    SafetySeverity.major => 4,
    SafetySeverity.spacing => 3,
    SafetySeverity.monitor => 2,
    SafetySeverity.insufficient => 1,
  };

  static String _normalize(String value) => value.trim().toLowerCase();
}
