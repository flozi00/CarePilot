import 'package:carepilot/core/domain/medication_entry_validation.dart';
import 'package:carepilot/core/domain/medication_preset_catalog.dart';
import 'package:carepilot/core/domain/substance_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bundled label-strength templates resolve exact local ingredients', () {
    expect(MedicationPresetCatalog.presets, hasLength(2));

    for (final preset in MedicationPresetCatalog.presets) {
      expect(MedicationPresetCatalog.isValid(preset), isTrue);
      expect(MedicationPresetCatalog.resolve(preset.id), same(preset));
      for (final ingredient in preset.ingredients) {
        final definition = MedicationPresetCatalog.resolveIngredient(
          ingredient,
        );
        expect(definition, isNotNull);
        expect(definition!.id, ingredient.substanceId);
        expect(
          definition.normalizedAliases,
          contains(SubstanceCatalog.normalizeLoose(ingredient.alias)),
        );
      }
    }
  });

  test(
    'invalid templates fail closed instead of becoming a selectable preset',
    () {
      const validIngredient = MedicationPresetIngredient(
        substanceId: 'sertraline',
        alias: 'sertraline',
        amount: 50,
        unit: 'mg',
      );
      final invalidTemplates = [
        _preset(id: 'Sertraline-50-mg-tablet'),
        _preset(id: 'sertraline--50-mg-tablet'),
        _preset(label: 'Sertraline\u202e 50 mg'),
        _preset(productName: ''),
        _preset(dosageForm: 'tablet\n'),
        _preset(
          ingredients: const [
            MedicationPresetIngredient(
              substanceId: 'sertraline',
              alias: 'magnesium',
              amount: 50,
              unit: 'mg',
            ),
          ],
        ),
        _preset(
          ingredients: const [
            MedicationPresetIngredient(
              substanceId: 'sertraline',
              alias: 'sertraline\u202e',
              amount: 50,
              unit: 'mg',
            ),
          ],
        ),
        _preset(
          ingredients: const [
            MedicationPresetIngredient(
              substanceId: 'unknown-substance',
              alias: 'unknown substance',
              amount: 50,
              unit: 'mg',
            ),
          ],
        ),
        _preset(
          ingredients: const [
            MedicationPresetIngredient(
              substanceId: 'sertraline',
              alias: 'sertraline',
              amount: 0,
              unit: 'mg',
            ),
          ],
        ),
        _preset(
          ingredients: const [
            MedicationPresetIngredient(
              substanceId: 'sertraline',
              alias: 'sertraline',
              amount: MedicationEntryValidator.maximumAmount + 1,
              unit: 'mg',
            ),
          ],
        ),
        _preset(
          ingredients: const [
            MedicationPresetIngredient(
              substanceId: 'sertraline',
              alias: 'sertraline',
              amount: 50,
              unit: 'mg ',
            ),
          ],
        ),
        _preset(ingredients: [validIngredient, validIngredient]),
      ];

      for (final preset in invalidTemplates) {
        expect(MedicationPresetCatalog.isValid(preset), isFalse);
      }
      expect(
        MedicationPresetCatalog.resolve('sertraline 50 mg tablet'),
        isNull,
      );
      expect(MedicationPresetCatalog.resolve('unknown-preset'), isNull);
    },
  );
}

MedicationPresetDefinition _preset({
  String id = 'sertraline-50-mg-tablet',
  String label = 'Sertraline 50 mg tablet',
  String productName = 'Sertraline 50 mg',
  String dosageForm = 'tablet',
  List<MedicationPresetIngredient>? ingredients,
}) => MedicationPresetDefinition(
  id: id,
  label: label,
  productName: productName,
  dosageForm: dosageForm,
  isSupplement: false,
  ingredients:
      ingredients ??
      const [
        MedicationPresetIngredient(
          substanceId: 'sertraline',
          alias: 'sertraline',
          amount: 50,
          unit: 'mg',
        ),
      ],
);
