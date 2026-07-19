import 'dart:convert';

import '../domain/substance_catalog.dart';
import 'catalog_content_revision.dart';
import 'catalog_text.dart';

/// Strict loader for the bundled, identity-only Prescribable RxNorm catalog.
///
/// This catalog improves local name lookup only. It intentionally includes no
/// dose, medication class, ATC code, interaction, or safety interpretation.
/// Terms already recognised by [SubstanceCatalog] stay out of this bundle so
/// its broad identity data can never expand the curated safety-rule surface.
class BundledRxNormCatalog {
  const BundledRxNormCatalog._({required this.manifest, required this.entries});

  static const assetPath = 'assets/data/rxnorm_substance_catalog.json';
  static const sourceId = 'rxnorm-prescribable-identity';
  static const idPrefix = 'rxnorm:';
  static const manifestId = 'carepilot-rxnorm-prescribable-identities';
  static const manifestVersion = '2026-07-06-v1';
  static const schemaVersion = 1;
  static const sourceName =
      'National Library of Medicine — Prescribable RxNorm API';
  static const sourceRelease = 'RxNorm 06-Jul-2026';
  static const sourceApiVersion = '3.1.354';
  static const sourceUrl =
      'https://rxnav.nlm.nih.gov/REST/Prescribe/allconcepts.json?tty=IN%20PIN';
  static const license = 'Public domain (U.S. Government work)';
  static const sourceInputSha256 =
      'c9d80461f36c49a35a62bb80b81406b1615c47b1973727f2753cc57a98a68baa';
  static const sourceVersionInputSha256 =
      'ec49ea5916116a33b6a443dcb80a7980d8049271e8dc96b4a2600efeb26811dd';
  static const generatedBy = 'tool/generate_rxnorm_substance_catalog.dart';
  static const selectionPolicy =
      'Pinned public Prescribable RxNorm IN and PIN identity terms; excludes '
      'terms already recognised by the curated safety catalog and values over '
      'the editable-name limit. Identity lookup only: no dose, class, ATC, '
      'interaction, or safety inference.';
  static const expectedSubstanceCount = 7722;
  static const sourceConceptCount = 7744;
  static const overlongExcludedCount = 2;
  static const curatedOverlapExcludedCount = 20;
  static const minimumSubstanceCount = 7000;
  static const maximumSubstanceCount = 8000;
  static const contentRevision = '18e062ffcb4c279f';
  static const _maximumDisplayNameLength = 120;
  static const _invalidCatalog = 'Invalid bundled RxNorm catalog';
  static const _rootKeys = <String>{'manifest', 'substances'};
  static const _manifestKeys = <String>{
    'id',
    'schemaVersion',
    'version',
    'sourceConceptCount',
    'overlongExcludedCount',
    'curatedOverlapExcludedCount',
    'substanceCount',
    'source',
    'selectionPolicy',
    'generatedBy',
    'contentRevision',
  };
  static const _sourceKeys = <String>{
    'name',
    'release',
    'apiVersion',
    'url',
    'license',
    'inputSha256',
    'versionInputSha256',
  };
  static final _rxcuiPattern = RegExp(r'^[1-9]\d{0,11}$');

  final BundledRxNormCatalogManifest manifest;
  final List<BundledRxNormCatalogEntry> entries;

  factory BundledRxNormCatalog.parse(String encoded) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) throw const FormatException(_invalidCatalog);
      final root = Map<Object?, Object?>.from(decoded);
      if (!_hasExactKeys(root, _rootKeys) ||
          root['manifest'] is! Map ||
          root['substances'] is! List) {
        throw const FormatException(_invalidCatalog);
      }

      final manifest = BundledRxNormCatalogManifest._fromJson(
        Map<String, Object?>.from(root['manifest'] as Map),
      );
      final rawSubstances = root['substances'] as List;
      if (rawSubstances.length != manifest.substanceCount ||
          rawSubstances.length != expectedSubstanceCount ||
          rawSubstances.length < minimumSubstanceCount ||
          rawSubstances.length > maximumSubstanceCount) {
        throw const FormatException(_invalidCatalog);
      }

      final rxcuis = <String>{};
      final entries = <BundledRxNormCatalogEntry>[];
      var previousRxcui = 0;
      for (final rawSubstance in rawSubstances) {
        final entry = BundledRxNormCatalogEntry._fromJson(rawSubstance);
        final rxcuiNumber = int.parse(entry.rxcui);
        if (!rxcuis.add(entry.rxcui) || rxcuiNumber <= previousRxcui) {
          throw const FormatException(_invalidCatalog);
        }
        previousRxcui = rxcuiNumber;
        entries.add(entry);
      }
      if (catalogContentRevision(rawSubstances) != contentRevision) {
        throw const FormatException(_invalidCatalog);
      }

      return BundledRxNormCatalog._(
        manifest: manifest,
        entries: List.unmodifiable(entries),
      );
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException(_invalidCatalog);
    }
  }

  static bool _hasExactKeys(
    Map<Object?, Object?> object,
    Set<String> expectedKeys,
  ) =>
      object.length == expectedKeys.length &&
      object.keys.every((key) => key is String && expectedKeys.contains(key));
}

class BundledRxNormCatalogManifest {
  const BundledRxNormCatalogManifest._({
    required this.id,
    required this.schemaVersion,
    required this.version,
    required this.sourceConceptCount,
    required this.overlongExcludedCount,
    required this.curatedOverlapExcludedCount,
    required this.substanceCount,
    required this.sourceName,
    required this.sourceRelease,
    required this.sourceApiVersion,
    required this.sourceUrl,
    required this.license,
    required this.sourceInputSha256,
    required this.sourceVersionInputSha256,
    required this.selectionPolicy,
    required this.generatedBy,
    required this.contentRevision,
  });

  final String id;
  final int schemaVersion;
  final String version;
  final int sourceConceptCount;
  final int overlongExcludedCount;
  final int curatedOverlapExcludedCount;
  final int substanceCount;
  final String sourceName;
  final String sourceRelease;
  final String sourceApiVersion;
  final String sourceUrl;
  final String license;
  final String sourceInputSha256;
  final String sourceVersionInputSha256;
  final String selectionPolicy;
  final String generatedBy;
  final String contentRevision;

  factory BundledRxNormCatalogManifest._fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final schema = json['schemaVersion'];
    final version = json['version'];
    final sourceConceptCount = json['sourceConceptCount'];
    final overlongExcludedCount = json['overlongExcludedCount'];
    final curatedOverlapExcludedCount = json['curatedOverlapExcludedCount'];
    final substanceCount = json['substanceCount'];
    final source = json['source'];
    final selectionPolicy = json['selectionPolicy'];
    final generatedBy = json['generatedBy'];
    final contentRevision = json['contentRevision'];
    if (sourceConceptCount is! int ||
        overlongExcludedCount is! int ||
        curatedOverlapExcludedCount is! int ||
        substanceCount is! int) {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }
    if (!BundledRxNormCatalog._hasExactKeys(
          Map<Object?, Object?>.from(json),
          BundledRxNormCatalog._manifestKeys,
        ) ||
        id != BundledRxNormCatalog.manifestId ||
        schema != BundledRxNormCatalog.schemaVersion ||
        version != BundledRxNormCatalog.manifestVersion ||
        sourceConceptCount != BundledRxNormCatalog.sourceConceptCount ||
        overlongExcludedCount != BundledRxNormCatalog.overlongExcludedCount ||
        curatedOverlapExcludedCount !=
            BundledRxNormCatalog.curatedOverlapExcludedCount ||
        sourceConceptCount !=
            overlongExcludedCount +
                curatedOverlapExcludedCount +
                substanceCount ||
        substanceCount != BundledRxNormCatalog.expectedSubstanceCount ||
        source is! Map ||
        selectionPolicy != BundledRxNormCatalog.selectionPolicy ||
        generatedBy != BundledRxNormCatalog.generatedBy ||
        contentRevision != BundledRxNormCatalog.contentRevision) {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }

    final sourceMap = Map<String, Object?>.from(source);
    final sourceName = sourceMap['name'];
    final sourceRelease = sourceMap['release'];
    final sourceApiVersion = sourceMap['apiVersion'];
    final sourceUrl = sourceMap['url'];
    final license = sourceMap['license'];
    final sourceInputSha256 = sourceMap['inputSha256'];
    final sourceVersionInputSha256 = sourceMap['versionInputSha256'];
    if (!BundledRxNormCatalog._hasExactKeys(
          Map<Object?, Object?>.from(sourceMap),
          BundledRxNormCatalog._sourceKeys,
        ) ||
        sourceName != BundledRxNormCatalog.sourceName ||
        sourceRelease != BundledRxNormCatalog.sourceRelease ||
        sourceApiVersion != BundledRxNormCatalog.sourceApiVersion ||
        sourceUrl != BundledRxNormCatalog.sourceUrl ||
        license != BundledRxNormCatalog.license ||
        sourceInputSha256 != BundledRxNormCatalog.sourceInputSha256 ||
        sourceVersionInputSha256 !=
            BundledRxNormCatalog.sourceVersionInputSha256) {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }

    try {
      return BundledRxNormCatalogManifest._(
        id: CatalogText.requireIdentifier(id as String, field: 'manifestId'),
        schemaVersion: schema as int,
        version: CatalogText.requireDisplayText(
          version as String,
          field: 'manifestVersion',
          maximum: 80,
        ),
        sourceConceptCount: sourceConceptCount,
        overlongExcludedCount: overlongExcludedCount,
        curatedOverlapExcludedCount: curatedOverlapExcludedCount,
        substanceCount: substanceCount,
        sourceName: CatalogText.requireDisplayText(
          sourceName as String,
          field: 'sourceName',
          maximum: 200,
        ),
        sourceRelease: CatalogText.requireDisplayText(
          sourceRelease as String,
          field: 'sourceRelease',
          maximum: 100,
        ),
        sourceApiVersion: CatalogText.requireDisplayText(
          sourceApiVersion as String,
          field: 'sourceApiVersion',
          maximum: 80,
        ),
        sourceUrl: CatalogText.requireDisplayText(
          sourceUrl as String,
          field: 'sourceUrl',
          maximum: 300,
        ),
        license: CatalogText.requireDisplayText(
          license as String,
          field: 'license',
          maximum: 100,
        ),
        sourceInputSha256: CatalogText.requireDisplayText(
          sourceInputSha256 as String,
          field: 'sourceInputSha256',
          maximum: 64,
        ),
        sourceVersionInputSha256: CatalogText.requireDisplayText(
          sourceVersionInputSha256 as String,
          field: 'sourceVersionInputSha256',
          maximum: 64,
        ),
        selectionPolicy: CatalogText.requireDisplayText(
          selectionPolicy as String,
          field: 'selectionPolicy',
          maximum: 500,
        ),
        generatedBy: CatalogText.requireDisplayText(
          generatedBy as String,
          field: 'generatedBy',
          maximum: 200,
        ),
        contentRevision: contentRevision as String,
      );
    } on ArgumentError {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }
  }
}

/// A broad RxNorm identity term, deliberately separate from safety metadata.
class BundledRxNormCatalogEntry {
  const BundledRxNormCatalogEntry._({
    required this.rxcui,
    required this.tty,
    required this.name,
  });

  final String rxcui;
  final String tty;
  final String name;

  String get id => '${BundledRxNormCatalog.idPrefix}$rxcui';

  factory BundledRxNormCatalogEntry._fromJson(Object? json) {
    if (json is! List || json.length != 3) {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }
    final rxcui = json[0];
    final tty = json[1];
    final name = json[2];
    if (rxcui is! String ||
        tty is! String ||
        name is! String ||
        !BundledRxNormCatalog._rxcuiPattern.hasMatch(rxcui) ||
        (tty != 'IN' && tty != 'PIN')) {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }
    try {
      final validatedName = CatalogText.requireDisplayText(
        name,
        field: 'rxnormName',
        maximum: BundledRxNormCatalog._maximumDisplayNameLength,
      );
      if (CatalogText.normalizeSearchTerm(validatedName).isEmpty ||
          SubstanceCatalog.resolve(validatedName) != null) {
        throw ArgumentError('unsafe RxNorm identity term');
      }
      return BundledRxNormCatalogEntry._(
        rxcui: rxcui,
        tty: tty,
        name: validatedName,
      );
    } on ArgumentError {
      throw const FormatException(BundledRxNormCatalog._invalidCatalog);
    }
  }
}
