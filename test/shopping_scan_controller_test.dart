import 'dart:async';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:carepilot/features/nutrition/domain/shopping_guard_same_package_attestation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'controller forwards label text/proof only to the authoritative path',
    () async {
      final repository = _ShoppingScanRepository();
      final controller = _controller(repository);

      await controller.saveShoppingLabelScan(
        capturedLabelText: 'Ingredients: oats',
        barcode: '4001234567890',
      );

      expect(repository.labelSaveCalls, 1);
      expect(repository.capturedLabelText, 'Ingredients: oats');
      expect(repository.barcode, '4001234567890');
      expect(repository.liveOcrProof, isNull);
      expect(controller.refreshCalls, 1);
    },
  );

  test(
    'controller rejects a caller-supplied label verdict before repository save',
    () async {
      final repository = _ShoppingScanRepository();
      final controller = _controller(repository);

      await expectLater(
        controller.saveShoppingScan(
          verdict: ShoppingVerdict.unclear,
          basis: ShoppingScanBasis.labelText,
          capturedLabelText: 'Ingredients: oats',
        ),
        throwsArgumentError,
      );

      expect(repository.resolvedProductSaveCalls, 0);
      expect(repository.unresolvedBarcodeSaveCalls, 0);
      expect(repository.labelSaveCalls, 0);
      expect(controller.refreshCalls, 0);
    },
  );

  test(
    'controller keeps unresolved barcode compatibility without raw verdicts',
    () async {
      final repository = _ShoppingScanRepository();
      final controller = _controller(repository);

      await controller.saveShoppingScan(
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.productData,
        barcode: '4001234567890',
      );

      expect(repository.unresolvedBarcodeSaveCalls, 1);
      expect(repository.barcode, '4001234567890');
      expect(controller.refreshCalls, 1);
    },
  );

  test(
    'controller rejects raw product verdicts other than unresolved yellow',
    () async {
      final repository = _ShoppingScanRepository();
      final controller = _controller(repository);

      await expectLater(
        controller.saveShoppingScan(
          verdict: ShoppingVerdict.noListedAllergens,
          basis: ShoppingScanBasis.productData,
          barcode: '4001234567890',
        ),
        throwsArgumentError,
      );

      expect(repository.unresolvedBarcodeSaveCalls, 0);
      expect(repository.resolvedProductSaveCalls, 0);
      expect(controller.refreshCalls, 0);
    },
  );

  test(
    'controller routes resolved product compatibility saves to re-screening',
    () async {
      final repository = _ShoppingScanRepository();
      final controller = _controller(repository);
      final product = _food();

      await controller.saveShoppingScan(
        // This presentation value must not cross the repository boundary.
        verdict: ShoppingVerdict.noListedAllergens,
        basis: ShoppingScanBasis.productData,
        barcode: product.barcode,
        product: product,
        matchedTerms: const ['caller-provided-clearance'],
      );

      expect(repository.resolvedProductSaveCalls, 1);
      expect(repository.product, same(product));
      expect(repository.barcode, product.barcode);
      expect(repository.unresolvedBarcodeSaveCalls, 0);
      expect(controller.refreshCalls, 1);
    },
  );

  test(
    'controller forwards combined inputs only to the authoritative path',
    () async {
      final repository = _ShoppingScanRepository();
      final controller = _controller(repository);
      final product = _food();

      await controller.saveShoppingCrossCheckedScan(
        product: product,
        barcode: product.barcode!,
        capturedLabelText: 'Ingredients: oats, water, salt\nAllergens: none',
      );

      expect(repository.crossCheckedSaveCalls, 1);
      expect(repository.product, same(product));
      expect(repository.barcode, product.barcode);
      expect(
        repository.capturedLabelText,
        'Ingredients: oats, water, salt\nAllergens: none',
      );
      expect(repository.liveOcrProof, isNull);
      expect(repository.samePackageAttestation, isNull);
      expect(repository.resolvedProductSaveCalls, 0);
      expect(repository.unresolvedBarcodeSaveCalls, 0);
      expect(repository.labelSaveCalls, 0);
      expect(controller.refreshCalls, 1);
    },
  );
}

Food _food() => const Food(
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

_ShoppingScanController _controller(_ShoppingScanRepository repository) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      carePilotControllerProvider.overrideWith(_ShoppingScanController.new),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier)
      as _ShoppingScanController;
}

class _ShoppingScanController extends CarePilotController {
  final _build = Completer<AppSnapshot>();
  var refreshCalls = 0;

  @override
  Future<AppSnapshot> build() => _build.future;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }
}

class _ShoppingScanRepository extends CarePilotRepository {
  _ShoppingScanRepository() : super(CarePilotDatabase());

  var resolvedProductSaveCalls = 0;
  var unresolvedBarcodeSaveCalls = 0;
  var labelSaveCalls = 0;
  var crossCheckedSaveCalls = 0;
  Food? product;
  String? capturedLabelText;
  String? barcode;
  LiveLabelOcrProof? liveOcrProof;
  ShoppingGuardSamePackageAttestation? samePackageAttestation;

  @override
  Future<void> saveShoppingProductScan({
    required Food product,
    String? barcode,
  }) async {
    resolvedProductSaveCalls++;
    this.product = product;
    this.barcode = barcode;
  }

  @override
  Future<void> saveUnresolvedShoppingBarcodeScan({
    required String barcode,
  }) async {
    unresolvedBarcodeSaveCalls++;
    this.barcode = barcode;
  }

  @override
  Future<void> saveShoppingLabelScan({
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    String? barcode,
  }) async {
    labelSaveCalls++;
    this.capturedLabelText = capturedLabelText;
    this.liveOcrProof = liveOcrProof;
    this.barcode = barcode;
  }

  @override
  Future<void> saveShoppingCrossCheckedScan({
    required Food product,
    required String barcode,
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    ShoppingGuardSamePackageAttestation? samePackageAttestation,
  }) async {
    crossCheckedSaveCalls++;
    this.product = product;
    this.barcode = barcode;
    this.capturedLabelText = capturedLabelText;
    this.liveOcrProof = liveOcrProof;
    this.samePackageAttestation = samePackageAttestation;
  }
}
