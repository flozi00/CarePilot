import 'dart:convert';
import 'dart:io';

import 'package:carepilot/core/catalog/bundled_rxnorm_catalog.dart';
import 'package:carepilot/core/catalog/catalog_text.dart';
import 'package:carepilot/core/domain/substance_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BundledRxNormCatalog readCatalog() => BundledRxNormCatalog.parse(
    File(BundledRxNormCatalog.assetPath).readAsStringSync(),
  );

  test(
    'bundled RxNorm catalog has pinned provenance and auditable coverage',
    () {
      final catalog = readCatalog();

      expect(catalog.manifest.id, BundledRxNormCatalog.manifestId);
      expect(
        catalog.manifest.schemaVersion,
        BundledRxNormCatalog.schemaVersion,
      );
      expect(catalog.manifest.version, BundledRxNormCatalog.manifestVersion);
      expect(catalog.manifest.generatedBy, BundledRxNormCatalog.generatedBy);
      expect(catalog.manifest.sourceName, BundledRxNormCatalog.sourceName);
      expect(
        catalog.manifest.sourceRelease,
        BundledRxNormCatalog.sourceRelease,
      );
      expect(
        catalog.manifest.sourceApiVersion,
        BundledRxNormCatalog.sourceApiVersion,
      );
      expect(catalog.manifest.sourceUrl, BundledRxNormCatalog.sourceUrl);
      expect(catalog.manifest.license, BundledRxNormCatalog.license);
      expect(
        catalog.manifest.sourceInputSha256,
        BundledRxNormCatalog.sourceInputSha256,
      );
      expect(
        catalog.manifest.sourceVersionInputSha256,
        BundledRxNormCatalog.sourceVersionInputSha256,
      );
      expect(
        catalog.manifest.selectionPolicy,
        BundledRxNormCatalog.selectionPolicy,
      );
      expect(
        catalog.manifest.sourceConceptCount,
        BundledRxNormCatalog.sourceConceptCount,
      );
      expect(
        catalog.manifest.overlongExcludedCount,
        BundledRxNormCatalog.overlongExcludedCount,
      );
      expect(
        catalog.manifest.curatedOverlapExcludedCount,
        BundledRxNormCatalog.curatedOverlapExcludedCount,
      );
      expect(
        catalog.manifest.substanceCount,
        BundledRxNormCatalog.expectedSubstanceCount,
      );
      expect(
        catalog.manifest.sourceConceptCount,
        catalog.manifest.overlongExcludedCount +
            catalog.manifest.curatedOverlapExcludedCount +
            catalog.manifest.substanceCount,
      );
      expect(catalog.entries, hasLength(catalog.manifest.substanceCount));
      expect(
        catalog.entries.length,
        inInclusiveRange(
          BundledRxNormCatalog.minimumSubstanceCount,
          BundledRxNormCatalog.maximumSubstanceCount,
        ),
      );

      final ids = <String>{};
      final rxcuis = <String>{};
      var previousRxcui = 0;
      for (final entry in catalog.entries) {
        expect(ids.add(entry.id), isTrue);
        expect(rxcuis.add(entry.rxcui), isTrue);
        expect(entry.id, '${BundledRxNormCatalog.idPrefix}${entry.rxcui}');
        expect(entry.rxcui, matches(RegExp(r'^[1-9]\d{0,11}$')));
        expect(entry.tty, anyOf('IN', 'PIN'));
        expect(entry.name.length, lessThanOrEqualTo(120));
        expect(CatalogText.hasUnsafeText(entry.name), isFalse);
        expect(CatalogText.normalizeSearchTerm(entry.name), isNotEmpty);
        expect(SubstanceCatalog.resolve(entry.name), isNull);
        expect(int.parse(entry.rxcui), greaterThan(previousRxcui));
        previousRxcui = int.parse(entry.rxcui);
      }
    },
  );

  test('normalization-collision names retain distinct RxCUI identities', () {
    final catalog = readCatalog();
    final limonene = catalog.entries
        .where(
          (entry) => CatalogText.normalizeSearchTerm(entry.name) == 'limonene',
        )
        .toList(growable: false);

    expect(
      limonene.map((entry) => entry.rxcui),
      containsAll(const ['1426476', '1426477', '1426777']),
    );
    expect(limonene.map((entry) => entry.name).toSet().length, greaterThan(1));
  });

  test('parser rejects changed provenance, audit counts, and content', () {
    final wrongSourceSha = _assetJson();
    final source = (wrongSourceSha['manifest'] as Map)['source'] as Map;
    source['inputSha256'] = '0' * 64;
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(wrongSourceSha)),
      throwsFormatException,
    );

    final wrongCount = _assetJson();
    (wrongCount['manifest'] as Map)['overlongExcludedCount'] = 3;
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(wrongCount)),
      throwsFormatException,
    );

    final changedContent = _assetJson();
    final substances = changedContent['substances'] as List;
    (substances.first as List)[2] = 'different identity';
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(changedContent)),
      throwsFormatException,
    );
  });

  test('parser requires exact root, manifest, source, and triple schemas', () {
    final unexpectedRoot = _assetJson();
    unexpectedRoot['unexpected'] = true;
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(unexpectedRoot)),
      throwsFormatException,
    );

    final missingManifestKey = _assetJson();
    (missingManifestKey['manifest'] as Map).remove('generatedBy');
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(missingManifestKey)),
      throwsFormatException,
    );

    final unexpectedSource = _assetJson();
    ((unexpectedSource['manifest'] as Map)['source'] as Map)['unexpected'] =
        true;
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(unexpectedSource)),
      throwsFormatException,
    );

    final invalidTriple = _assetJson();
    (invalidTriple['substances'] as List).first.add('unexpected');
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(invalidTriple)),
      throwsFormatException,
    );

    final unsafeText = _assetJson();
    (unsafeText['substances'] as List).first[2] = 'unsafe\u202eidentity';
    expect(
      () => BundledRxNormCatalog.parse(jsonEncode(unsafeText)),
      throwsFormatException,
    );
  });

  test(
    'parser rejects an identity that overlaps the curated safety catalog',
    () {
      final overlappingIdentity = _assetJson();
      final substances = overlappingIdentity['substances'] as List;
      (substances.first as List)[2] = 'sertraline';

      expect(
        () => BundledRxNormCatalog.parse(jsonEncode(overlappingIdentity)),
        throwsFormatException,
      );
    },
  );
}

Map<String, Object?> _assetJson() => Map<String, Object?>.from(
  jsonDecode(File(BundledRxNormCatalog.assetPath).readAsStringSync()) as Map,
);
