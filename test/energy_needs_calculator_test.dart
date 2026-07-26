import 'package:carepilot/core/domain/energy_needs_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calculates a transparent Mifflin-St Jeor estimate', () {
    final result = const EnergyNeedsCalculator().calculate(
      weightKg: 70,
      heightCm: 170,
      ageYears: 30,
      activityLevel: 'moderat',
    );

    expect(result.minimumBmrKcal, closeTo(1451.5, 0.01));
    expect(result.maximumBmrKcal, closeTo(1617.5, 0.01));
    expect(result.minimumTdeeKcal, closeTo(2249.825, 0.01));
    expect(result.maximumTdeeKcal, closeTo(2507.125, 0.01));
  });

  test('bounds suggested targets and rejects implausible inputs', () {
    const calculator = EnergyNeedsCalculator();
    expect(
      () => calculator.calculate(
        weightKg: 10,
        heightCm: 170,
        ageYears: 30,
        activityLevel: 'moderat',
      ),
      throwsArgumentError,
    );
    final needs = calculator.calculate(
      weightKg: 300,
      heightCm: 200,
      ageYears: 20,
      activityLevel: 'hoch',
    );
    expect(calculator.suggestedTarget(needs, goal: 'Muskelaufbau'), 6000);
  });
}
