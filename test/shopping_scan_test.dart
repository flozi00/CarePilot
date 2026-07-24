import 'dart:convert';

import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_guard_verdict_combiner.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'raw reviewed product metadata cannot create a green scan without local authority',
    () {
      const product = Food(
        id: 'food-1',
        name: 'Haferdrink',
        barcode: '4001234567891',
        energyKcal: 45,
        proteinG: 1,
        carbsG: 6,
        fatG: 1,
        fiberG: 1,
        confidence: DataConfidence.manufacturer,
        source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
        allergenDataAvailable: true,
        allergenDataVersion: FoodAllergenMetadata.currentVersion,
        allergenDataExplicitlyReviewed: true,
        allergenDataSourceArraysComplete: true,
        reviewedProductGtin: '4001234567891',
      );
      final scan = ShoppingScan.reviewedProductData(
        id: 'scan-1',
        scannedAt: DateTime.utc(2026, 7, 18, 10),
        product: product,
        profile: _glutenProfile,
        barcode: product.barcode!,
      );

      final restored = ShoppingScan.fromStorageMap(scan.toStorageMap());

      expect(restored.verdict, ShoppingVerdict.unclear);
      expect(restored.basis, ShoppingScanBasis.productData);
      expect(restored.matchedTerms, isEmpty);
      expect(restored.capturedLabelText, isNull);
      expect(restored.productProvenance, isNull);
      expect(restored.productReviewFingerprint, isNull);
      expect(restored.productProfileFingerprint, isNull);
      expect(restored.productMatcherVersion, isNull);
      expect(restored.hasVerifiedCurrentProductProvenance, isFalse);
    },
  );

  test('label text needs an explicit label-text basis', () {
    expect(
      () => ShoppingScan(
        id: 'scan-1',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18),
        barcode: '4001234567890',
        capturedLabelText: 'Zutaten: Hafer',
      ),
      throwsArgumentError,
    );

    final scan = ShoppingScan(
      id: 'scan-2',
      verdict: ShoppingVerdict.unclear,
      basis: ShoppingScanBasis.labelText,
      scannedAt: DateTime.utc(2026, 7, 18),
      capturedLabelText: 'Zutaten:\nHafer',
    );

    expect(scan.capturedLabelText, 'Zutaten:\nHafer');
  });

  test('raw callers cannot construct a green label-text history record', () {
    expect(
      () => ShoppingScan(
        id: 'forged-green-label',
        verdict: ShoppingVerdict.noListedAllergens,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        capturedLabelText: 'Ingredients: oats\nAllergens: none',
      ),
      throwsArgumentError,
    );
  });

  test('raw callers cannot construct a green product-data history record', () {
    expect(
      () => ShoppingScan(
        id: 'forged-green-product',
        verdict: ShoppingVerdict.noListedAllergens,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        barcode: '4001234567890',
        productId: 'oat-drink',
        productName: 'Forged all-clear',
      ),
      throwsArgumentError,
    );
  });

  test('raw callers cannot construct a combined history record', () {
    expect(
      () => ShoppingScan(
        id: 'forged-combined-review',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.crossCheckedProductAndLabel,
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        barcode: '4001234567890',
        productId: 'oat-drink',
        productName: 'Forged result',
        capturedLabelText: 'Ingredients: oats, water, salt\nAllergens: none',
      ),
      throwsArgumentError,
    );
  });

  test(
    'persists an unsupported eating-profile explanation without its text',
    () {
      const profile = UserProfile(
        id: 'vegan-profile',
        goal: 'wellbeing',
        diet: 'Vegan',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      const product = Food(
        id: 'oat-drink',
        name: 'Oat drink',
        barcode: '4001234567890',
        energyKcal: 45,
        proteinG: 1,
        carbsG: 6,
        fatG: 1,
        fiberG: 1,
        confidence: DataConfidence.manufacturer,
        source: 'Manual catalog',
      );

      final scan = ShoppingScan.reviewedProductData(
        id: 'unsupported-profile-scan',
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        product: product,
        profile: profile,
        barcode: product.barcode!,
      );
      final storage = scan.toStorageMap();
      final restored = ShoppingScan.fromStorageMap(storage);

      expect(scan.verdict, ShoppingVerdict.unclear);
      expect(scan.hasUnsupportedEatingProfile, isTrue);
      expect(storage['unsupported_eating_profile'], 1);
      expect(restored.hasUnsupportedEatingProfile, isTrue);
      expect(storage.values.join(), isNot(contains(profile.diet)));

      final legacyStorage = Map<String, Object?>.of(storage)
        ..remove('unsupported_eating_profile');
      expect(
        ShoppingScan.fromStorageMap(legacyStorage).hasUnsupportedEatingProfile,
        isFalse,
      );

      final malformedStorage = Map<String, Object?>.of(storage)
        ..['unsupported_eating_profile'] = 2;
      expect(
        () => ShoppingScan.fromStorageMap(malformedStorage),
        throwsFormatException,
      );
    },
  );

  test('combined evidence caps explanations without changing a conflict', () {
    final productTerms = {
      for (var index = 0; index < 11; index++)
        'product-term-${index.toString().padLeft(2, '0')}',
    };
    final combination = const ShoppingGuardVerdictCombiner().combine(
      barcodeProduct: ShoppingAssessment(
        verdict: ShoppingVerdict.conflict,
        matchedProfiles: const {},
        matchedTags: productTerms,
      ),
      label: LabelSafetyAssessment(
        verdict: ShoppingVerdict.conflict,
        matchedProfiles: const {},
        matchedTerms: const {'label-term'},
      ),
    );

    final evidence = ShoppingScanCombinedEvidence.fromCombination(combination);

    expect(evidence.persistedVerdict, ShoppingVerdict.conflict);
    expect(evidence.productMatchedTerms, [
      for (var index = 0; index < 10; index++)
        'product-term-${index.toString().padLeft(2, '0')}',
    ]);
    expect(evidence.labelMatchedTerms, ['label-term']);
  });

  test('cross-checked review fails closed without a live capture proof', () {
    const product = Food(
      id: 'wheat-oat-drink',
      name: 'Wheat oat drink',
      barcode: '4001234567890',
      energyKcal: 45,
      proteinG: 1,
      carbsG: 6,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.manufacturer,
      source: 'Manual catalog',
      allergenTags: ['en:gluten'],
    );
    final now = DateTime.utc(2026, 7, 19, 12);
    const text = 'Ingredients: oats, water, salt\nAllergens: none';

    final scan = ShoppingScan.reviewedCrossCheckedProductAndLabel(
      id: 'cross-checked-disagreement',
      scannedAt: now,
      product: product,
      profile: _glutenProfile,
      barcode: product.barcode!,
      capturedLabelText: text,
    );

    expect(scan.verdict, ShoppingVerdict.unclear);
    expect(scan.combinedEvidence!.productVerdict, ShoppingVerdict.conflict);
    expect(scan.combinedEvidence!.labelVerdict, ShoppingVerdict.unclear);
    expect(scan.combinedEvidence!.productMatchedTerms, ['en:gluten']);
    expect(scan.combinedEvidence!.labelMatchedTerms, isEmpty);
    expect(
      scan.combinedEvidence!.labelIncompletenessReasons,
      contains(LabelCompletenessReason.noCompletenessEvidence),
    );
    expect(scan.matchedTerms, ['en:gluten']);
    expect(scan.hasVerifiedCurrentProductProvenance, isFalse);
    expect(scan.hasVerifiedLiveLabelProvenance, isFalse);
    expect(scan.hasVerifiedCrossCheckedProvenance, isFalse);
    expect(
      scan.combinedProvenance,
      ShoppingScanCombinedProvenance.transactionallyReScreened,
    );
    expect(scan.combinedCaptureBinding, isNull);
    expect(scan.combinedCaptureAttestationFingerprint, isNull);

    final restored = ShoppingScan.fromStorageMap(scan.toStorageMap());
    expect(restored.verdict, ShoppingVerdict.unclear);
    expect(restored.combinedEvidence!.productVerdict, ShoppingVerdict.conflict);
    expect(restored.combinedEvidence!.labelVerdict, ShoppingVerdict.unclear);
  });

  test('stored combined label all-clear rejects provenance tampering', () {
    final stored = _storedCombinedLabelAllClear();
    final restored = ShoppingScan.fromStorageMap(stored);
    expect(restored.hasVerifiedLiveLabelProvenance, isTrue);
    expect(restored.combinedCaptureAttestationFingerprint, hasLength(64));

    final forged = Map<String, Object?>.of(stored)
      ..['verdict'] = ShoppingVerdict.conflict.name;
    final oversizedEvidence = Map<String, Object?>.of(stored)
      ..['combined_product_terms_json'] = jsonEncode([
        for (var index = 0; index < 11; index++)
          'product-term-${index.toString().padLeft(2, '0')}',
      ]);
    final missingCaptureBinding = Map<String, Object?>.of(stored)
      ..['combined_capture_binding'] = null;
    final missingAttestation = Map<String, Object?>.of(stored)
      ..['combined_capture_attestation_fingerprint'] = null;

    expect(() => ShoppingScan.fromStorageMap(forged), throwsFormatException);
    expect(
      () => ShoppingScan.fromStorageMap(oversizedEvidence),
      throwsFormatException,
    );
    expect(
      () => ShoppingScan.fromStorageMap(missingCaptureBinding),
      throwsFormatException,
    );
    expect(
      () => ShoppingScan.fromStorageMap(missingAttestation),
      throwsFormatException,
    );
  });

  test(
    'stored yellow combined review still requires provenance for a green label source',
    () {
      expect(
        () => ShoppingScan.fromStorageMap({
          'id': 'combined-missing-label-proof',
          'verdict': ShoppingVerdict.unclear.name,
          'basis': ShoppingScanBasis.crossCheckedProductAndLabel.name,
          'scanned_at': '2026-07-19T12:00:00.000Z',
          'barcode': '4001234567890',
          'product_id': 'oat-drink',
          'product_name': 'Oat drink',
          'matched_terms_json': '[]',
          'label_text': 'Ingredients: oats, water, salt\nAllergens: none',
          'combined_product_verdict': ShoppingVerdict.conflict.name,
          'combined_label_verdict': ShoppingVerdict.noListedAllergens.name,
          'combined_product_terms_json': '[]',
          'combined_label_terms_json': '[]',
          'combined_label_incompleteness_json': '[]',
          'combined_provenance': null,
          'combined_review_fingerprint': null,
        }),
        throwsFormatException,
      );
    },
  );

  test('stored green product data rejects missing review provenance', () {
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'legacy-product-green',
        'verdict': ShoppingVerdict.noListedAllergens.name,
        'basis': ShoppingScanBasis.productData.name,
        'scanned_at': '2026-07-19T12:00:00.000Z',
        'barcode': '4001234567890',
        'product_id': 'oat-drink',
        'product_name': 'Legacy oat drink',
        'matched_terms_json': '[]',
        'label_text': null,
      }),
      throwsFormatException,
    );
  });

  test('a label review without a scanner-issued proof saves yellow', () {
    final capturedAt = DateTime.utc(2026, 7, 19, 12);
    const text = 'Ingredients: oats, water, salt\nAllergens: none';

    final saved = ShoppingScan.reviewedLiveLabelText(
      id: 'unproven-live-label',
      scannedAt: capturedAt,
      capturedLabelText: text,
      profile: _glutenProfile,
      barcode: '4001234567890',
    );

    expect(saved.verdict, ShoppingVerdict.unclear);
    expect(saved.hasVerifiedLiveLabelProvenance, isFalse);
    expect(saved.labelProofFingerprint, isNull);
    expect(saved.barcode, '4001234567890');
  });

  test('stored label all-clear rejects missing provenance fields', () {
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'legacy-label-green',
        'verdict': 'noListedAllergens',
        'basis': 'labelText',
        'scanned_at': '2026-07-19T12:00:00.000Z',
        'barcode': null,
        'product_id': null,
        'product_name': null,
        'matched_terms_json': '[]',
        'label_text': 'Ingredients: oats, water, salt\nAllergens: none',
      }),
      throwsFormatException,
    );
  });

  test('rejects text controls that could spoof a stored review', () {
    expect(
      () => ShoppingScan(
        id: 'scan-1',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: 'Zutaten\u202e: Milch',
      ),
      throwsArgumentError,
    );
    expect(
      () => ShoppingScan(
        id: 'scan-2',
        verdict: ShoppingVerdict.conflict,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18),
        barcode: '4001234567890',
        productName: 'Hafer\u202eMilch',
      ),
      throwsArgumentError,
    );
    expect(
      () => ShoppingScan(
        id: 'scan-c1',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: 'Zutaten\u0085Milch',
      ),
      throwsArgumentError,
    );
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'scan-3',
        'verdict': 'conflict',
        'basis': 'productData',
        'scanned_at': '2026-07-18T00:00:00.000Z',
        'barcode': '4001234567890',
        'product_id': null,
        'product_name': null,
        'matched_terms_json': '["milk\\u202e"]',
        'label_text': null,
      }),
      throwsFormatException,
    );
  });

  test('rejects malformed or unbounded persisted scan history', () {
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'scan-4',
        'verdict': 'noListedAllergens',
        'basis': 'productData',
        'scanned_at': '2026-07-18T00:00:00.000Z',
        'barcode': '4001234567890',
        'product_id': null,
        'product_name': null,
        'matched_terms_json': '{"not":"a list"}',
        'label_text': null,
      }),
      throwsFormatException,
    );
    expect(
      () => ShoppingScan(
        id: 'scan-5',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: List.filled(
          ShoppingScan.maximumLabelCharacters + 1,
          'x',
        ).join(),
      ),
      throwsArgumentError,
    );
  });

  test('normalizes storage rows to a canonical identifier', () {
    final scan = ShoppingScan.fromStorageMap({
      'id': ' scan-6 ',
      'verdict': 'unclear',
      'basis': 'productData',
      'scanned_at': '2026-07-18T00:00:00.000Z',
      'barcode': ' 4001234567890 ',
      'product_id': null,
      'product_name': ' Haferdrink ',
      'matched_terms_json': '[]',
      'label_text': null,
    });

    final storage = scan.toStorageMap();

    expect(storage['id'], 'scan-6');
    expect(storage['barcode'], '4001234567890');
    expect(storage['product_name'], 'Haferdrink');
    expect(() => ShoppingScan.validateId('scan\u202e-6'), throwsArgumentError);
  });

  test('history exposes more than the legacy 50-entry window before clear', () {
    final scans = List.generate(
      51,
      (index) => ShoppingScan(
        id: 'scan-$index',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18).add(Duration(minutes: index)),
        barcode: '4001234567$index',
      ),
    );

    final visible = ShoppingScanHistory.newestFirst(scans);

    expect(visible, hasLength(51));
    expect(visible.first.id, 'scan-50');
  });
}

const _glutenProfile = UserProfile(
  id: 'gluten-profile',
  goal: 'wellbeing',
  diet: 'gluten-free',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

Map<String, Object?> _storedCombinedLabelAllClear() => {
  'id': 'combined-label-all-clear',
  'verdict': ShoppingVerdict.unclear.name,
  'basis': ShoppingScanBasis.crossCheckedProductAndLabel.name,
  'scanned_at': '2026-07-19T12:00:00.000Z',
  'barcode': '4001234567890',
  'product_id': 'oat-drink',
  'product_name': 'Oat drink',
  'matched_terms_json': '["en:gluten"]',
  'label_text': 'Ingredients: oats, water, salt\nAllergens: none',
  'label_provenance': ShoppingScanLabelProvenance.liveOcrProof.name,
  'label_proof_fingerprint': _sha256Fixture('a'),
  'label_profile_fingerprint': _sha256Fixture('b'),
  'label_matcher_version': ShoppingScan.liveLabelMatcherVersion,
  'product_provenance': null,
  'product_review_fingerprint': null,
  'product_profile_fingerprint': null,
  'product_matcher_version': null,
  'combined_product_verdict': ShoppingVerdict.conflict.name,
  'combined_label_verdict': ShoppingVerdict.noListedAllergens.name,
  'combined_product_terms_json': '["en:gluten"]',
  'combined_label_terms_json': '[]',
  'combined_label_incompleteness_json': '[]',
  'combined_provenance':
      ShoppingScanCombinedProvenance.transactionallyReScreened.name,
  'combined_capture_binding':
      ShoppingScanCombinedCaptureBinding.userAttestedSamePackage.name,
  'combined_capture_attestation_fingerprint': _sha256Fixture('c'),
  'combined_review_fingerprint': _sha256Fixture('d'),
};

String _sha256Fixture(String character) => List.filled(64, character).join();
