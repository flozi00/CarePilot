import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/core/domain/shopping_guard_verdict_combiner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ShoppingAssessment barcode(
    ShoppingVerdict verdict, {
    Iterable<String> profiles = const [],
    Iterable<String> terms = const [],
  }) => ShoppingAssessment(
    verdict: verdict,
    matchedProfiles: Set<String>.from(profiles),
    matchedTags: Set<String>.from(terms),
  );

  LabelSafetyAssessment label(
    ShoppingVerdict verdict, {
    Iterable<String> profiles = const [],
    Iterable<String> terms = const [],
    Iterable<LabelCompletenessReason> incompletenessReasons = const [],
  }) => LabelSafetyAssessment(
    verdict: verdict,
    matchedProfiles: Set<String>.from(profiles),
    matchedTerms: Set<String>.from(terms),
    incompletenessReasons: incompletenessReasons,
  );

  const combiner = ShoppingGuardVerdictCombiner();

  test('returns unclear without a barcode or label assessment', () {
    final result = combiner.combine();

    expect(result.verdict, ShoppingVerdict.unclear);
    expect(result.sources, isEmpty);
    expect(result.matchedTerms, isEmpty);
    expect(result.hasBothBases, isFalse);
  });

  test('returns an existing single-source result as an immutable snapshot', () {
    final product = barcode(
      ShoppingVerdict.noListedAllergens,
      profiles: const ['milk'],
      terms: const ['milk'],
    );
    final labelResult = label(
      ShoppingVerdict.conflict,
      profiles: const ['peanuts'],
      terms: const ['trace:peanut'],
    );

    final barcodeOnly = combiner.combine(barcodeProduct: product);
    final labelOnly = combiner.combine(label: labelResult);
    product.matchedTags.add('later mutation');

    expect(barcodeOnly.verdict, product.verdict);
    expect(barcodeOnly.sources.single.basis,
        ShoppingGuardVerdictBasis.barcodeProduct);
    expect(barcodeOnly.sources.single.matchedProfiles, {'milk'});
    expect(barcodeOnly.sources.single.matchedTerms, {'milk'});
    expect(barcodeOnly.matchedTerms, {'milk'});
    expect(
      () => barcodeOnly.matchedTerms.add('change'),
      throwsUnsupportedError,
    );
    expect(labelOnly.verdict, labelResult.verdict);
    expect(labelOnly.sources.single.basis, ShoppingGuardVerdictBasis.label);
    expect(labelOnly.sources.single.matchedProfiles, {'peanuts'});
    expect(labelOnly.sources.single.matchedTerms, {'trace:peanut'});
  });

  test('keeps a conflict when both sources report a conflict', () {
    final result = combiner.combine(
      barcodeProduct: barcode(
        ShoppingVerdict.conflict,
        profiles: const ['gluten'],
        terms: const ['wheat'],
      ),
      label: label(
        ShoppingVerdict.conflict,
        profiles: const ['gluten'],
        terms: const ['trace:malt'],
      ),
    );

    expect(result.verdict, ShoppingVerdict.conflict);
    expect(result.hasVerdictDisagreement, isFalse);
    expect(result.sources, hasLength(2));
    expect(result.sources[0].matchedTerms, {'wheat'});
    expect(result.sources[1].matchedTerms, {'trace:malt'});
    expect(result.matchedProfiles, {'gluten'});
    expect(result.matchedTerms, {'trace:malt', 'wheat'});
  });

  test('turns a red-versus-green disagreement yellow and retains both terms', () {
    for (final pair in <(ShoppingVerdict, ShoppingVerdict)>[
      (ShoppingVerdict.conflict, ShoppingVerdict.noListedAllergens),
      (ShoppingVerdict.noListedAllergens, ShoppingVerdict.conflict),
      (ShoppingVerdict.noListedAllergens, ShoppingVerdict.unclear),
      (ShoppingVerdict.notConfigured, ShoppingVerdict.noListedAllergens),
    ]) {
      final result = combiner.combine(
        barcodeProduct: barcode(pair.$1, terms: const ['barcode-term']),
        label: label(pair.$2, terms: const ['label-term']),
      );

      expect(result.verdict, ShoppingVerdict.unclear, reason: '$pair');
      expect(result.hasVerdictDisagreement, isTrue, reason: '$pair');
      expect(result.matchedTerms, {'barcode-term', 'label-term'});
      expect(result.sources, hasLength(2));
    }

    final contradictoryBarcode = combiner.combine(
      barcodeProduct: barcode(ShoppingVerdict.conflict),
      label: label(ShoppingVerdict.noListedAllergens),
    );
    final contradictoryLabel = combiner.combine(
      barcodeProduct: barcode(ShoppingVerdict.noListedAllergens),
      label: label(ShoppingVerdict.conflict),
    );
    expect(contradictoryBarcode.hasContradictoryEvidence, isTrue);
    expect(contradictoryLabel.hasContradictoryEvidence, isTrue);
  });

  test('retains a conflict alongside unresolved source data', () {
    for (final pair in <(ShoppingVerdict, ShoppingVerdict)>[
      (ShoppingVerdict.conflict, ShoppingVerdict.unclear),
      (ShoppingVerdict.unclear, ShoppingVerdict.conflict),
      (ShoppingVerdict.conflict, ShoppingVerdict.notConfigured),
      (ShoppingVerdict.notConfigured, ShoppingVerdict.conflict),
    ]) {
      final result = combiner.combine(
        barcodeProduct: barcode(
          pair.$1,
          terms: const ['barcode-context'],
        ),
        label: label(pair.$2, terms: const ['label-context']),
      );

      expect(result.verdict, ShoppingVerdict.conflict);
      expect(result.hasVerdictDisagreement, isTrue);
      expect(result.hasContradictoryEvidence, isFalse);
      expect(result.matchedTerms, {'barcode-context', 'label-context'});
    }
  });

  test('keeps green only when both sources already report green', () {
    final result = combiner.combine(
      barcodeProduct: barcode(ShoppingVerdict.noListedAllergens),
      label: label(ShoppingVerdict.noListedAllergens),
    );

    expect(result.verdict, ShoppingVerdict.noListedAllergens);
    expect(result.hasBothBases, isTrue);
    expect(result.hasCrossCheckedAllClear, isTrue);
    expect(result.hasVerdictDisagreement, isFalse);
  });

  test('retains matching non-green states and label uncertainty', () {
    for (final verdict in <ShoppingVerdict>[
      ShoppingVerdict.unclear,
      ShoppingVerdict.notConfigured,
    ]) {
      final result = combiner.combine(
        barcodeProduct: barcode(verdict),
        label: label(
          verdict,
          incompletenessReasons: const [
            LabelCompletenessReason.ambiguousOcrAllergenTerm,
          ],
        ),
      );

      expect(result.verdict, verdict);
      expect(result.hasVerdictDisagreement, isFalse);
      expect(
        result.labelIncompletenessReasons,
        {LabelCompletenessReason.ambiguousOcrAllergenTerm},
      );
      expect(
        result.labelSource!.incompletenessReasons,
        {LabelCompletenessReason.ambiguousOcrAllergenTerm},
      );
    }
  });
}
