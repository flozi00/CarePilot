import 'dart:async';
import 'dart:convert';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/catalog/external_catalog_http.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/features/medication/data/dsld_supplement_label_lookup.dart';
import 'package:carepilot/features/medication/data/rxnorm_identity_lookup.dart';
import 'package:carepilot/features/medication/domain/product_barcode.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

OpenFoodFactsProductQuery _productQuery(
  CarePilotController controller,
  String value,
) =>
    controller.createOpenFoodFactsProductQuery(value) ??
    (throw ArgumentError.value(value, 'value', 'must be a product phrase'));

void main() {
  test(
    'all external catalog methods fail before their own client is called',
    () async {
      final repository = _ConsentRepository();
      final food = _FoodSearchClient();
      final rxNorm = _RxNormClient();
      final dsld = _DsldClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: rxNorm,
        dsld: dsld,
      );

      await expectLater(
        controller.searchOnlineFoods(_productQuery(controller, 'oats')),
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.openFoodFactsTextSearch),
        ),
      );
      await expectLater(
        controller.searchRxNormIdentity('sertraline'),
        throwsA(_requiresConsentFor(ExternalCatalogProvider.rxNormIdentity)),
      );
      await expectLater(
        controller.searchRxNormApproximateIdentity('sertralne'),
        throwsA(_requiresConsentFor(ExternalCatalogProvider.rxNormIdentity)),
      );
      await expectLater(
        controller.searchDsldSupplementLabels('magnesium'),
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.dsldSupplementLabel),
        ),
      );
      await expectLater(
        controller.lookupDsldSupplementLabel('123'),
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.dsldSupplementLabel),
        ),
      );
      await expectLater(
        controller.lookupRxNormMedicationBarcode(_medicationBarcode),
        throwsA(_requiresConsentFor(ExternalCatalogProvider.rxNormIdentity)),
      );
      await expectLater(
        controller.lookupDsldSupplementBarcode(_supplementBarcode),
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.dsldSupplementLabel),
        ),
      );

      expect(food.queries, isEmpty);
      expect(rxNorm.queries, isEmpty);
      expect(rxNorm.approximateQueries, isEmpty);
      expect(rxNorm.barcodes, isEmpty);
      expect(dsld.queries, isEmpty);
      expect(dsld.labelIds, isEmpty);
      expect(dsld.barcodes, isEmpty);
      expect(dsld.requestGateCalls, 0);
      expect(repository.audits, isEmpty);
    },
  );

  test(
    'enabled requests audit only provider, action, and result count',
    () async {
      final repository = _ConsentRepository()
        ..settings.addAll({
          ExternalCatalogProvider.openFoodFactsTextSearch.settingKey: 'true',
          ExternalCatalogProvider.rxNormIdentity.settingKey: 'true',
          ExternalCatalogProvider.dsldSupplementLabel.settingKey: 'true',
        });
      final food = _FoodSearchClient();
      final rxNorm = _RxNormClient();
      final dsld = _DsldClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: rxNorm,
        dsld: dsld,
      );

      await controller.searchOnlineFoods(_productQuery(controller, 'oats'));
      await controller.searchRxNormIdentity('sertraline');
      await controller.searchRxNormApproximateIdentity('sertralne');
      await controller.searchDsldSupplementLabels('magnesium');
      await controller.lookupDsldSupplementLabel('123');
      await controller.lookupRxNormMedicationBarcode(_medicationBarcode);
      await controller.lookupDsldSupplementBarcode(_supplementBarcode);

      expect(food.queries, ['oats']);
      expect(rxNorm.queries, ['sertraline']);
      expect(rxNorm.approximateQueries, ['sertralne']);
      expect(rxNorm.barcodes, [_medicationBarcode.gtin]);
      expect(dsld.queries, ['magnesium']);
      expect(dsld.labelIds, ['123']);
      expect(dsld.barcodes, [_supplementBarcode.gtin]);
      expect(dsld.requestGateCalls, 3);
      expect(repository.audits, hasLength(7));

      final expected = [
        ('open_food_facts_text_search', 'search'),
        ('rxnorm_identity', 'search_identity'),
        ('rxnorm_identity', 'search_approximate_identity'),
        ('dsld_supplement_label', 'search_labels'),
        ('dsld_supplement_label', 'lookup_selected_label'),
        ('rxnorm_identity', 'lookup_medication_barcode'),
        ('dsld_supplement_label', 'lookup_supplement_barcode'),
      ];
      for (var index = 0; index < repository.audits.length; index++) {
        final audit = repository.audits[index];
        expect(audit.category, 'external_catalog');
        expect(audit.action, 'lookup_completed');
        expect(audit.metadata, {
          'provider': expected[index].$1,
          'action': expected[index].$2,
          'result_count': 0,
        });
      }
      final serializedMetadata = jsonEncode(
        repository.audits.map((audit) => audit.metadata).toList(),
      );
      for (final query in [
        'oats',
        'sertraline',
        'sertralne',
        'magnesium',
        '123',
        _medicationBarcode.gtin,
        _supplementBarcode.gtin,
      ]) {
        expect(serializedMetadata, isNot(contains(query)));
      }
    },
  );

  test(
    'an Open Food Facts lookup releases after failure but keeps its rate gate',
    () async {
      final repository = _ConsentRepository()
        ..settings[ExternalCatalogProvider.openFoodFactsTextSearch.settingKey] =
            'true';
      final food = _BlockingFoodSearchClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
      );

      final first = controller.searchOnlineFoods(
        _productQuery(controller, 'oats'),
      );
      await food.firstRequestStarted;
      await expectLater(
        controller.searchOnlineFoods(_productQuery(controller, 'lentils')),
        throwsA(
          isA<ExternalCatalogLookupInProgress>().having(
            (error) => error.provider,
            'provider',
            ExternalCatalogProvider.openFoodFactsTextSearch,
          ),
        ),
      );
      expect(food.queries, ['oats']);

      food.failFirst();
      await expectLater(first, throwsStateError);

      await expectLater(
        controller.searchOnlineFoods(_productQuery(controller, 'lentils')),
        throwsA(
          isA<ExternalCatalogRateLimited>().having(
            (error) => error.provider,
            'provider',
            ExternalCatalogProvider.openFoodFactsTextSearch,
          ),
        ),
      );
      expect(food.queries, ['oats']);
      expect(repository.audits, isEmpty);
    },
  );

  test(
    'revoking food-search consent while a response is pending drops it',
    () async {
      final repository = _ConsentRepository()
        ..settings[ExternalCatalogProvider.openFoodFactsTextSearch.settingKey] =
            'true';
      final food = _BlockingFoodSearchClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
      );

      final lookup = controller.searchOnlineFoods(
        _productQuery(controller, 'oats'),
      );
      await food.firstRequestStarted;
      await controller.setOpenFoodFactsTextSearchEnabled(false);
      food.completeFirst();

      await expectLater(
        lookup,
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.openFoodFactsTextSearch),
        ),
      );
      expect(food.queries, ['oats']);
      expect(repository.audits, isEmpty);
    },
  );

  test(
    're-enabling food-search consent does not release an earlier response',
    () async {
      final repository = _ConsentRepository()
        ..settings[ExternalCatalogProvider.openFoodFactsTextSearch.settingKey] =
            'true';
      final food = _BlockingFoodSearchClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
      );

      final lookup = controller.searchOnlineFoods(
        _productQuery(controller, 'oats'),
      );
      await food.firstRequestStarted;
      await controller.setOpenFoodFactsTextSearchEnabled(false);
      await controller.setOpenFoodFactsTextSearchEnabled(true);
      food.completeFirst();

      await expectLater(
        lookup,
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.openFoodFactsTextSearch),
        ),
      );
      expect(food.queries, ['oats']);
      expect(repository.audits, isEmpty);
    },
  );

  test(
    'rapid sequential Open Food Facts searches stay behind the local rate gate',
    () async {
      final repository = _ConsentRepository()
        ..settings.addAll({
          ExternalCatalogProvider.openFoodFactsTextSearch.settingKey: 'true',
          ExternalCatalogProvider.rxNormIdentity.settingKey: 'true',
        });
      final food = _FoodSearchClient();
      final rxNorm = _RxNormClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: rxNorm,
        dsld: _DsldClient(),
      );

      await controller.searchOnlineFoods(_productQuery(controller, 'oats'));
      await expectLater(
        controller.searchOnlineFoods(_productQuery(controller, 'lentils')),
        throwsA(
          isA<ExternalCatalogRateLimited>()
              .having(
                (error) => error.provider,
                'provider',
                ExternalCatalogProvider.openFoodFactsTextSearch,
              )
              .having(
                (error) => error.retryAfter,
                'retryAfter',
                greaterThan(Duration.zero),
              ),
        ),
      );

      // The cooldown is deliberately specific to Open Food Facts text search.
      await controller.searchRxNormIdentity('sertraline');
      expect(food.queries, ['oats']);
      expect(rxNorm.queries, ['sertraline']);
      expect(repository.audits, hasLength(2));
    },
  );

  test(
    'explicit RxNorm and DSLD actions have independent local cooldowns',
    () async {
      final repository = _ConsentRepository()
        ..settings.addAll({
          ExternalCatalogProvider.rxNormIdentity.settingKey: 'true',
          ExternalCatalogProvider.dsldSupplementLabel.settingKey: 'true',
        });
      final rxNorm = _RxNormClient(requestGatesPerLookup: 2);
      final dsld = _DsldClient();
      final controller = _controller(
        repository: repository,
        food: _FoodSearchClient(),
        rxNorm: rxNorm,
        dsld: dsld,
      );

      // RxNorm can legitimately re-check the request gate for its bounded
      // property follow-ups. One explicit action must not rate-limit itself.
      await controller.searchRxNormIdentity('sertraline');
      await expectLater(
        controller.searchRxNormIdentity(
          'fluoxetine',
          includeApproximateCandidates: true,
        ),
        throwsA(
          isA<ExternalCatalogRateLimited>()
              .having(
                (error) => error.provider,
                'provider',
                ExternalCatalogProvider.rxNormIdentity,
              )
              .having((error) => error.action, 'action', 'search_identity')
              .having(
                (error) => error.retryAfter,
                'retryAfter',
                greaterThan(Duration.zero),
              ),
        ),
      );
      expect(rxNorm.queries, ['sertraline']);

      // A deliberately separate close-name action is not a delayed retry of
      // the exact action and remains available for explicit selection.
      await controller.searchRxNormApproximateIdentity('sertralne');
      expect(rxNorm.approximateQueries, ['sertralne']);

      await controller.searchDsldSupplementLabels('magnesium');
      await expectLater(
        controller.searchDsldSupplementLabels('zinc'),
        throwsA(
          isA<ExternalCatalogRateLimited>()
              .having(
                (error) => error.provider,
                'provider',
                ExternalCatalogProvider.dsldSupplementLabel,
              )
              .having((error) => error.action, 'action', 'search_labels'),
        ),
      );
      expect(dsld.queries, ['magnesium']);

      // A selected-label request is a separate user action, not a hidden
      // retry of the search. Its own immediate repeat is still rejected.
      await controller.lookupDsldSupplementLabel('123');
      await expectLater(
        controller.lookupDsldSupplementLabel('456'),
        throwsA(
          isA<ExternalCatalogRateLimited>().having(
            (error) => error.action,
            'action',
            'lookup_selected_label',
          ),
        ),
      );
      expect(dsld.labelIds, ['123']);
      expect(repository.audits, hasLength(4));
    },
  );

  test(
    'an invalid Open Food Facts term does not consume the local rate interval',
    () async {
      final repository = _ConsentRepository()
        ..settings[ExternalCatalogProvider.openFoodFactsTextSearch.settingKey] =
            'true';
      final food = _FoodSearchClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
      );

      expect(controller.createOpenFoodFactsProductQuery('x'), isNull);
      await controller.searchOnlineFoods(_productQuery(controller, 'oats'));

      expect(food.queries, ['oats']);
      expect(repository.audits, hasLength(1));
    },
  );

  test(
    'the controller creates product-only queries before any remote action',
    () {
      final controller = _controller(
        repository: _ConsentRepository(),
        food: _FoodSearchClient(),
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
      );

      expect(
        controller.createOpenFoodFactsProductQuery('Protein Cereal')?.value,
        'Protein Cereal',
      );
      expect(
        controller.createOpenFoodFactsProductQuery('gluten-free bread')?.value,
        'gluten free bread',
      );
      expect(
        controller.createOpenFoodFactsProductQuery('lactose-free milk')?.value,
        'lactose free milk',
      );
      expect(
        controller
            .createOpenFoodFactsProductQuery('Dr Scheer Kaisersemmeln')
            ?.value,
        'Dr Schaer Kaiser Semmeln',
      );
      expect(
        controller
            .createOpenFoodFactsProductQuery('Dr. Schär Kaisersemmeln')
            ?.value,
        'Dr Schaer Kaiser Semmeln',
      );
      expect(
        controller.createOpenFoodFactsProductQuery('celiac friendly oat milk'),
        isNull,
      );
      expect(
        controller.createOpenFoodFactsProductQuery('pregnant safe cereal'),
        isNull,
      );
      expect(
        controller.createOpenFoodFactsProductQuery('I ate oat cereal'),
        isNull,
      );
      expect(
        controller.createOpenFoodFactsProductQuery('My celiac diagnosis'),
        isNull,
      );
      expect(controller.createOpenFoodFactsProductQuery('250 ml oats'), isNull);
    },
  );

  test(
    'a hung initial consent read times out before a lookup can start',
    () async {
      final setting = Completer<String?>();
      final repository =
          _ConsentRepository(
              onSettingRead: (key, readCount) {
                if (key ==
                        ExternalCatalogProvider
                            .openFoodFactsTextSearch
                            .settingKey &&
                    readCount == 1) {
                  return setting.future;
                }
                return null;
              },
            )
            ..settings[ExternalCatalogProvider
                    .openFoodFactsTextSearch
                    .settingKey] =
                'true';
      final food = _FoodSearchClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
        consentReadTimeout: const Duration(milliseconds: 25),
      );

      await expectLater(
        controller.searchOnlineFoods(_productQuery(controller, 'oats')),
        throwsA(isA<TimeoutException>()),
      );
      expect(food.queries, isEmpty);
      expect(repository.audits, isEmpty);

      setting.completeError(StateError('late setting failure'));
      await Future<void>.delayed(Duration.zero);
    },
  );

  test(
    'a hung preflight consent read blocks the send and releases its lookup slot',
    () async {
      final setting = Completer<String?>();
      final repository =
          _ConsentRepository(
              onSettingRead: (key, readCount) {
                if (key ==
                        ExternalCatalogProvider
                            .openFoodFactsTextSearch
                            .settingKey &&
                    readCount == 2) {
                  return setting.future;
                }
                return null;
              },
            )
            ..settings[ExternalCatalogProvider
                    .openFoodFactsTextSearch
                    .settingKey] =
                'true';
      final food = _FoodSearchClient();
      final controller = _controller(
        repository: repository,
        food: food,
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
        consentReadTimeout: const Duration(milliseconds: 25),
      );

      await expectLater(
        controller.searchOnlineFoods(_productQuery(controller, 'oats')),
        throwsA(isA<TimeoutException>()),
      );
      expect(food.queries, isEmpty);

      setting.completeError(StateError('late setting failure'));
      await Future<void>.delayed(Duration.zero);
      await controller.searchOnlineFoods(_productQuery(controller, 'lentils'));

      expect(food.queries, ['lentils']);
      expect(repository.audits, hasLength(1));
    },
  );

  test(
    'a later opt-out stays blocked while an earlier enable write finishes',
    () async {
      final enableStarted = Completer<void>();
      final finishEnable = Completer<void>();
      final disableStarted = Completer<void>();
      final finishDisable = Completer<void>();
      final repository = _ConsentRepository(
        onSettingWrite: (key, value) {
          if (key != ExternalCatalogProvider.rxNormIdentity.settingKey) {
            return null;
          }
          if (value == 'true') {
            if (!enableStarted.isCompleted) enableStarted.complete();
            return finishEnable.future;
          }
          if (!disableStarted.isCompleted) disableStarted.complete();
          return finishDisable.future;
        },
      )..settings[ExternalCatalogProvider.rxNormIdentity.settingKey] = 'true';
      final rxNorm = _RxNormClient();
      final controller = _controller(
        repository: repository,
        food: _FoodSearchClient(),
        rxNorm: rxNorm,
        dsld: _DsldClient(),
      );

      final enable = controller.setRxNormLookupEnabled(true);
      await enableStarted.future;
      final disable = controller.setRxNormLookupEnabled(false);

      finishEnable.complete();
      await disableStarted.future;
      await expectLater(
        controller.searchRxNormIdentity('sertraline'),
        throwsA(_requiresConsentFor(ExternalCatalogProvider.rxNormIdentity)),
      );
      expect(rxNorm.queries, isEmpty);

      finishDisable.complete();
      await enable;
      await disable;
      expect(
        repository.settings[ExternalCatalogProvider.rxNormIdentity.settingKey],
        'false',
      );
    },
  );

  test(
    'revoking consent blocks an RxNorm follow-up before it reaches the network',
    () async {
      final repository = _ConsentRepository()
        ..settings[ExternalCatalogProvider.rxNormIdentity.settingKey] = 'true';
      late final CarePilotController controller;
      final rxNorm = _RevokingRxNormTransport(
        onInitialRequest: () => controller.setRxNormLookupEnabled(false),
      );
      controller = _controller(
        repository: repository,
        food: _FoodSearchClient(),
        rxNorm: rxNorm,
        dsld: _DsldClient(),
      );

      await expectLater(
        controller.searchRxNormIdentity('sertraline'),
        throwsA(_requiresConsentFor(ExternalCatalogProvider.rxNormIdentity)),
      );

      expect(rxNorm.paths, const ['/REST/rxcui.json']);
      expect(
        repository.settings[ExternalCatalogProvider.rxNormIdentity.settingKey],
        'false',
      );
      expect(repository.audits, isEmpty);
    },
  );

  test(
    'revoking DSLD consent before its request gate blocks the transport',
    () async {
      final repository = _ConsentRepository()
        ..settings[ExternalCatalogProvider.dsldSupplementLabel.settingKey] =
            'true';
      late final CarePilotController controller;
      final dsld = _RevokingDsldTransport(
        onBeforeRequest: () => controller.setDsldSupplementLookupEnabled(false),
      );
      controller = _controller(
        repository: repository,
        food: _FoodSearchClient(),
        rxNorm: _RxNormClient(),
        dsld: dsld,
      );

      await expectLater(
        controller.searchDsldSupplementLabels('magnesium'),
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.dsldSupplementLabel),
        ),
      );

      expect(dsld.paths, isEmpty);
      expect(
        repository.settings[ExternalCatalogProvider
            .dsldSupplementLabel
            .settingKey],
        'false',
      );
      expect(repository.audits, isEmpty);
    },
  );

  test(
    'revoking barcode consent before its request gate blocks the HTTP send',
    () async {
      late final CarePilotController controller;
      final repository =
          _ConsentRepository(
              onInitialBarcodeConsentRead: () =>
                  controller.setOpenFoodFactsEnabled(false),
            )
            ..settings[ExternalCatalogProvider
                    .openFoodFactsBarcode
                    .settingKey] =
                'true';
      final client = _FailingBarcodeClient();
      final barcodeCatalog = OpenFoodFactsCatalog(repository, client: client);
      controller = _controller(
        repository: repository,
        food: _FoodSearchClient(),
        rxNorm: _RxNormClient(),
        dsld: _DsldClient(),
        barcodeCatalog: barcodeCatalog,
      );

      await expectLater(
        controller.lookupBarcode('4001234567891'),
        throwsA(
          _requiresConsentFor(ExternalCatalogProvider.openFoodFactsBarcode),
        ),
      );

      expect(client.requests, isEmpty);
      expect(
        repository.settings[ExternalCatalogProvider
            .openFoodFactsBarcode
            .settingKey],
        'false',
      );
      expect(repository.audits, isEmpty);
    },
  );
}

Matcher _requiresConsentFor(ExternalCatalogProvider provider) =>
    isA<ExternalCatalogConsentRequired>().having(
      (error) => error.provider,
      'provider',
      provider,
    );

final ProductBarcode _medicationBarcode = ProductBarcode.tryParse(
  '00361414567894',
)!;
final ProductBarcode _supplementBarcode = ProductBarcode.tryParse(
  '074312021008',
)!;

CarePilotController _controller({
  required _ConsentRepository repository,
  required OpenFoodFactsTextSearchTransport food,
  required RxNormIdentityTransport rxNorm,
  required DsldSupplementLabelTransport dsld,
  OpenFoodFactsCatalog? barcodeCatalog,
  Duration? consentReadTimeout,
}) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      if (barcodeCatalog != null)
        foodCatalogProvider.overrideWithValue(barcodeCatalog),
      carePilotControllerProvider.overrideWith(
        () => _ConsentController(
          food: food,
          rxNorm: rxNorm,
          dsld: dsld,
          consentReadTimeout: consentReadTimeout,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container.read(carePilotControllerProvider.notifier);
}

class _ConsentController extends CarePilotController {
  _ConsentController({
    required OpenFoodFactsTextSearchTransport food,
    required RxNormIdentityTransport rxNorm,
    required DsldSupplementLabelTransport dsld,
    this.consentReadTimeout,
  }) : super(
         openFoodFactsTextSearchTransport: food,
         rxNormIdentityTransport: rxNorm,
         dsldSupplementLabelTransport: dsld,
       );

  final Duration? consentReadTimeout;

  @override
  Duration get externalCatalogConsentReadTimeout =>
      consentReadTimeout ?? super.externalCatalogConsentReadTimeout;

  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<void> refresh() async {}
}

class _ConsentRepository extends CarePilotRepository {
  _ConsentRepository({
    this.onInitialBarcodeConsentRead,
    this.onSettingRead,
    this.onSettingWrite,
  }) : super(CarePilotDatabase());

  final settings = <String, String>{};
  final audits = <_Audit>[];
  final Future<void> Function()? onInitialBarcodeConsentRead;
  final Future<String?>? Function(String key, int readCount)? onSettingRead;
  final Future<void>? Function(String key, String value)? onSettingWrite;
  final settingReadCounts = <String, int>{};
  var _readInitialBarcodeConsent = false;

  @override
  Future<Food?> findFoodByBarcode(String barcode) async => null;

  @override
  Future<String?> getSetting(String key) async {
    final readCount = (settingReadCounts[key] ?? 0) + 1;
    settingReadCounts[key] = readCount;
    final delayed = onSettingRead?.call(key, readCount);
    if (delayed != null) return delayed;
    final value = settings[key];
    if (key == ExternalCatalogProvider.openFoodFactsBarcode.settingKey &&
        !_readInitialBarcodeConsent &&
        onInitialBarcodeConsentRead != null) {
      _readInitialBarcodeConsent = true;
      await onInitialBarcodeConsentRead!();
    }
    return value;
  }

  @override
  Future<void> setSetting(String key, String value) async {
    final delayed = onSettingWrite?.call(key, value);
    if (delayed != null) await delayed;
    settings[key] = value;
  }

  @override
  Future<void> audit(
    String category,
    String action, [
    Map<String, Object?> metadata = const {},
  ]) async {
    audits.add(_Audit(category, action, Map.of(metadata)));
  }
}

class _Audit {
  const _Audit(this.category, this.action, this.metadata);

  final String category;
  final String action;
  final Map<String, Object?> metadata;
}

class _FoodSearchClient implements OpenFoodFactsTextSearchTransport {
  final queries = <String>[];

  @override
  Future<List<OpenFoodFactsTextSearchCandidate>> searchExplicitly(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    final normalizedQuery = OpenFoodFactsTextSearch.normalizeQuery(query);
    await beforeRequest();
    queries.add(normalizedQuery);
    return const [];
  }
}

class _BlockingFoodSearchClient extends _FoodSearchClient {
  final _firstRequestStarted = Completer<void>();
  final _firstResult = Completer<List<OpenFoodFactsTextSearchCandidate>>();
  var _requestCount = 0;

  Future<void> get firstRequestStarted => _firstRequestStarted.future;

  @override
  Future<List<OpenFoodFactsTextSearchCandidate>> searchExplicitly(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    await beforeRequest();
    queries.add(query);
    if (_requestCount++ == 0) {
      _firstRequestStarted.complete();
      return _firstResult.future;
    }
    return Future.value(const []);
  }

  void failFirst() => _firstResult.completeError(StateError('network failed'));

  void completeFirst() => _firstResult.complete(const []);
}

class _RxNormClient implements RxNormIdentityTransport {
  _RxNormClient({this.requestGatesPerLookup = 1})
    : assert(requestGatesPerLookup > 0);

  final queries = <String>[];
  final approximateQueries = <String>[];
  final barcodes = <String>[];
  final int requestGatesPerLookup;

  @override
  Future<List<RxNormIdentityCandidate>> searchIdentity(
    String query, {
    bool includeApproximateCandidates = false,
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    for (var index = 0; index < requestGatesPerLookup; index++) {
      await beforeRequest();
    }
    queries.add(query);
    return const [];
  }

  @override
  Future<List<RxNormIdentityCandidate>> searchApproximateIdentity(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    for (var index = 0; index < requestGatesPerLookup; index++) {
      await beforeRequest();
    }
    approximateQueries.add(query);
    return const [];
  }

  @override
  Future<List<RxNormProductBarcodeCandidate>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    await beforeRequest();
    barcodes.add(barcode.gtin);
    return const [];
  }
}

class _DsldClient implements DsldSupplementLabelTransport {
  final queries = <String>[];
  final labelIds = <String>[];
  final barcodes = <String>[];
  var requestGateCalls = 0;

  @override
  Future<List<DsldLabelSearchCandidate>> searchLabels(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    requestGateCalls++;
    await beforeRequest();
    queries.add(query);
    return const [];
  }

  @override
  Future<DsldSupplementLabel?> lookupLabel(
    String labelId, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    requestGateCalls++;
    await beforeRequest();
    labelIds.add(labelId);
    return null;
  }

  @override
  Future<List<DsldSupplementLabel>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    requestGateCalls++;
    await beforeRequest();
    barcodes.add(barcode.gtin);
    return const [];
  }
}

class _RevokingDsldTransport implements DsldSupplementLabelTransport {
  _RevokingDsldTransport({required this.onBeforeRequest});

  final Future<void> Function() onBeforeRequest;
  final paths = <String>[];

  @override
  Future<List<DsldLabelSearchCandidate>> searchLabels(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    await onBeforeRequest();
    await beforeRequest();
    paths.add('/dsld/v9/search-filter');
    return const [];
  }

  @override
  Future<DsldSupplementLabel?> lookupLabel(
    String labelId, {
    required ExternalCatalogRequestGate beforeRequest,
  }) => throw UnsupportedError('Not used by this test.');

  @override
  Future<List<DsldSupplementLabel>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) => throw UnsupportedError('Not used by this test.');
}

class _RevokingRxNormTransport implements RxNormIdentityTransport {
  _RevokingRxNormTransport({required this.onInitialRequest});

  final Future<void> Function() onInitialRequest;
  final paths = <String>[];

  @override
  Future<List<RxNormIdentityCandidate>> searchIdentity(
    String query, {
    bool includeApproximateCandidates = false,
    required ExternalCatalogRequestGate beforeRequest,
  }) async {
    await beforeRequest();
    paths.add('/REST/rxcui.json');
    await onInitialRequest();
    await beforeRequest();
    paths.add('/REST/rxcui/617314/properties.json');
    throw StateError('A revoked RxNorm follow-up reached the transport.');
  }

  @override
  Future<List<RxNormIdentityCandidate>> searchApproximateIdentity(
    String query, {
    required ExternalCatalogRequestGate beforeRequest,
  }) => throw UnsupportedError('Not used by this test.');

  @override
  Future<List<RxNormProductBarcodeCandidate>> lookupBarcode(
    ProductBarcode barcode, {
    required ExternalCatalogRequestGate beforeRequest,
  }) => throw UnsupportedError('Not used by this test.');
}

class _FailingBarcodeClient extends http.BaseClient {
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    throw StateError('A revoked barcode lookup reached the HTTP client.');
  }
}

AppSnapshot _emptySnapshot() => AppSnapshot(
  profile: null,
  foods: const [],
  favoriteFoodIds: const {},
  recentFoods: const [],
  meals: const [],
  nutrition: const NutritionSummary(),
  fortnightNutrition: const NutritionSummary(),
  waterIntakeMl: 0,
  waterReminderEnabled: false,
  waterReminderHour: 9,
  waterReminderMinute: 0,
  mealLoggingReminderEnabled: false,
  mealLoggingReminderHour: 19,
  mealLoggingReminderMinute: 0,
  weighInReminderEnabled: false,
  weighInReminderWeekday: 1,
  weighInReminderHour: 8,
  weighInReminderMinute: 0,
  fastingPlan: null,
  loggingConsistency: null,
  consistencyOverviewEnabled: false,
  nutritionDayType: NutritionDayType.regular,
  recipes: const [],
  pantryItems: const [],
  medications: const [],
  medicationObservations: const [],
  labResults: const [],
  intakeStatus: const {},
  safetyAssessments: const [],
  healthSamples: const [],
  weightHistory: const [],
  bodyMeasurements: const [],
  shoppingScans: const [],
  manualWorkouts: const [],
  availableHealthSources: const {},
  preferredHealthSources: const {},
  recommendations: const [],
  weeklyReport: WeeklyReport(
    start: DateTime.utc(2026, 7, 11),
    end: DateTime.utc(2026, 7, 18),
    averageEnergy: 0,
    averageProtein: 0,
    averageFiber: 0,
    adherencePercent: 0,
    adherenceAssessable: false,
    mealDays: 0,
    priorities: const [],
    limitations: const [],
  ),
  openFoodFactsEnabled: false,
  appLockEnabled: false,
  externalAiEnabled: false,
  externalAiEndpoint: '',
  externalAiModel: '',
  hasExternalAiCredential: false,
  safetyPackVerifierConfigured: false,
  safetyPackCurrent: false,
  safetyRuleCount: 0,
  safetyPackVersion: null,
);
