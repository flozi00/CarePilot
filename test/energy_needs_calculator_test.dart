import 'package:carepilot/core/domain/energy_needs_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calculates a transparent Mifflin-St Jeor estimate', () {
    final result = const EnergyNeedsCalculator().calculate(
      weightKg: 70,
      heightCm: 170,
      ageYears: 30,
      sex: EnergyFormulaSex.female,
      activityLevel: 'moderat',
    );

    expect(result.bmrKcal, closeTo(1451.5, 0.01));
    expect(result.tdeeKcal, closeTo(2249.825, 0.01));
  });

  test('bounds suggested targets and rejects implausible inputs', () {
    const calculator = EnergyNeedsCalculator();
    expect(
      () => calculator.calculate(
        weightKg: 10,
        heightCm: 170,
        ageYears: 30,
        sex: EnergyFormulaSex.female,
        activityLevel: 'moderat',
      ),
      throwsArgumentError,
    );
    final needs = calculator.calculate(
      weightKg: 300,
      heightCm: 200,
      ageYears: 20,
      sex: EnergyFormulaSex.male,
      activityLevel: 'hoch',
    );
    expect(calculator.suggestedTarget(needs, goal: 'Muskelaufbau'), 6000);
  });
}
