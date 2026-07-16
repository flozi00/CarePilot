import 'models.dart';

class SafetyRulesEngine {
  const SafetyRulesEngine({required this.rules, required this.isPackCurrent});

  final List<SafetyRule> rules;
  final bool isPackCurrent;

  List<SafetyAssessment> assess(List<Medication> medications) {
    final normalizedIngredients = medications
        .expand((medication) => medication.ingredients)
        .map((ingredient) => _normalize(ingredient.name))
        .where((ingredient) => ingredient.isNotEmpty)
        .toList(growable: false);
    final ingredientCounts = <String, int>{};
    for (final ingredient in normalizedIngredients) {
      ingredientCounts.update(
        ingredient,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final ingredients = ingredientCounts.keys.toSet();
    final assessments = <SafetyAssessment>[
      for (final entry in ingredientCounts.entries)
        if (entry.value > 1)
          SafetyAssessment(
            severity: SafetySeverity.insufficient,
            title: 'Wirkstoff mehrfach erfasst: ${entry.key}',
            problem:
                'Derselbe normalisierte Wirkstoff ist in mehreren Einträgen enthalten. Daraus wird keine Aussage zur sicheren Gesamtdosis abgeleitet.',
            action:
                'Produkte, Einheiten und Gesamtdosis vor der gemeinsamen Einnahme pharmazeutisch prüfen.',
            evidenceQuality: 'Lokaler exakter Namensabgleich',
            source: 'Lokal erfasste Wirkstofflisten',
            reviewedAt: null,
            ruleId: null,
          ),
    ];
    if (!isPackCurrent || rules.isEmpty) {
      if (ingredients.length >= 2) {
        assessments.add(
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
        );
      }
      return assessments;
    }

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
