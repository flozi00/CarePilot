enum EnergyFormulaSex { female, male }

class EnergyNeeds {
  const EnergyNeeds({required this.bmrKcal, required this.tdeeKcal});

  final double bmrKcal;
  final double tdeeKcal;
}

/// Mifflin-St Jeor is a transparent estimate, never a medical prescription.
/// Callers must keep the resulting target editable.
class EnergyNeedsCalculator {
  const EnergyNeedsCalculator();

  EnergyNeeds calculate({
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required EnergyFormulaSex sex,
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
    final bmr =
        10 * weightKg +
        6.25 * heightCm -
        5 * ageYears +
        (sex == EnergyFormulaSex.male ? 5 : -161);
    final tdee = bmr * _activityMultiplier(activityLevel);
    return EnergyNeeds(bmrKcal: bmr, tdeeKcal: tdee);
  }

  double suggestedTarget(EnergyNeeds needs, {required String goal}) {
    final adjustment = switch (goal) {
      'Gewicht reduzieren' => -300,
      'Muskelaufbau' => 200,
      _ => 0,
    };
    return (needs.tdeeKcal + adjustment).clamp(1200, 6000).toDouble();
  }

  double _activityMultiplier(String activityLevel) => switch (activityLevel) {
    'niedrig' => 1.2,
    'hoch' => 1.725,
    _ => 1.55,
  };
}
