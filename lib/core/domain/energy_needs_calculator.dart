class EnergyNeeds {
  const EnergyNeeds({
    required this.minimumBmrKcal,
    required this.maximumBmrKcal,
    required this.minimumTdeeKcal,
    required this.maximumTdeeKcal,
  });

  final double minimumBmrKcal;
  final double maximumBmrKcal;
  final double minimumTdeeKcal;
  final double maximumTdeeKcal;

  double get midpointTdeeKcal => (minimumTdeeKcal + maximumTdeeKcal) / 2;
}

/// Mifflin-St Jeor is a transparent estimate, never a medical prescription.
///
/// The published equation has two fixed offsets that do not represent every
/// body. Returning their complete range avoids asking for or storing gender
/// while keeping that limitation visible. Callers must keep the resulting
/// target editable.
class EnergyNeedsCalculator {
  const EnergyNeedsCalculator();

  EnergyNeeds calculate({
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required String activityLevel,
  }) {
    if (!weightKg.isFinite || weightKg < 30 || weightKg > 350) {
      throw ArgumentError.value(
        weightKg,
        'weightKg',
        'must be between 30 and 350',
      );
    }
    if (!heightCm.isFinite || heightCm < 100 || heightCm > 250) {
      throw ArgumentError.value(
        heightCm,
        'heightCm',
        'must be between 100 and 250',
      );
    }
    if (ageYears < 18 || ageYears > 120) {
      throw ArgumentError.value(
        ageYears,
        'ageYears',
        'must be between 18 and 120',
      );
    }
    final baseBmr = 10 * weightKg + 6.25 * heightCm - 5 * ageYears;
    final minimumBmr = baseBmr - 161;
    final maximumBmr = baseBmr + 5;
    final activityMultiplier = _activityMultiplier(activityLevel);
    return EnergyNeeds(
      minimumBmrKcal: minimumBmr,
      maximumBmrKcal: maximumBmr,
      minimumTdeeKcal: minimumBmr * activityMultiplier,
      maximumTdeeKcal: maximumBmr * activityMultiplier,
    );
  }

  double suggestedTarget(EnergyNeeds needs, {required String goal}) {
    final adjustment = switch (goal) {
      'Gewicht reduzieren' => -300,
      'Muskelaufbau' => 200,
      _ => 0,
    };
    return (needs.midpointTdeeKcal + adjustment).clamp(1200, 6000).toDouble();
  }

  double _activityMultiplier(String activityLevel) => switch (activityLevel) {
    'niedrig' => 1.2,
    'hoch' => 1.725,
    _ => 1.55,
  };
}
