// Generates the checked-in RxNorm identity-only bundle from pinned public
// Prescribable RxNorm API responses. The exact response bodies are checked in
// under tool/data/rxnorm so a clean checkout can reproduce the bundle. Run:
//
// dart run tool/generate_rxnorm_substance_catalog.dart --check
//
// Or regenerate from the pinned source snapshots explicitly:
//
// dart run tool/generate_rxnorm_substance_catalog.dart \
//   --source tool/data/rxnorm/2026-07-06/allconcepts-IN-PIN.json.gz \
//   --version-source tool/data/rxnorm/2026-07-06/version.json \
//   --output assets/data/rxnorm_substance_catalog.json
//
// Add --check to verify instead of writing.

import 'dart:convert';
import 'dart:io';

import 'package:carepilot/core/catalog/catalog_content_revision.dart';
import 'package:carepilot/core/catalog/catalog_text.dart';
import 'package:carepilot/core/domain/substance_catalog.dart';
import 'package:cryptography/cryptography.dart';

const _manifestId = 'carepilot-rxnorm-prescribable-identities';
const _manifestVersion = '2026-07-06-v1';
const _sourceRelease = 'RxNorm 06-Jul-2026';
const _sourceApiVersion = '3.1.354';
const _sourceUrl =
    'https://rxnav.nlm.nih.gov/REST/Prescribe/allconcepts.json?tty=IN%20PIN';
const _sourceInputSha256 =
    'c9d80461f36c49a35a62bb80b81406b1615c47b1973727f2753cc57a98a68baa';
const _versionInputSha256 =
    'ec49ea5916116a33b6a443dcb80a7980d8049271e8dc96b4a2600efeb26811dd';
const _bundledInputDirectory = 'tool/data/rxnorm/2026-07-06';
const _bundledSourcePath = '$_bundledInputDirectory/allconcepts-IN-PIN.json.gz';
const _bundledVersionSourcePath = '$_bundledInputDirectory/version.json';
const _bundledOutputPath = 'assets/data/rxnorm_substance_catalog.json';
const _sourceConceptCount = 7744;
const _expectedSubstanceCount = 7722;
const _maximumDisplayNameLength = 120;
const _expectedOverlongRxcuis = <String>{'1807340', '2641594'};
const _expectedCuratedRxcuis = <String>{
  '161',
  '1895',
  '1897',
  '2418',
  '5640',
  '4511',
  '6574',
  '6582',
  '8591',
  '10582',
  '11289',
  '24947',
  '36437',
  '52356',
  '54993',
  '58300',
  '90176',
  '155137',
  '36761',
  '39954',
};
const _selectionPolicy =
    'Pinned public Prescribable RxNorm IN and PIN identity terms; excludes '
    'terms already recognised by the curated safety catalog and values over '
    'the editable-name limit. Identity lookup only: no dose, class, ATC, '
    'interaction, or safety inference.';
final _rxcuiPattern = RegExp(r'^[1-9]\d{0,11}$');

Future<void> main(List<String> arguments) async {
  final options = _parseOptions(arguments);
  final useBundledInputs =
      options.sourcePath == null &&
      options.versionSourcePath == null &&
      options.outputPath == null;
  if (useBundledInputs && !options.checkOnly) _usage();
  if (!useBundledInputs &&
      (options.sourcePath == null ||
          options.versionSourcePath == null ||
          options.outputPath == null)) {
    _usage();
  }

  final sourcePath = options.sourcePath ?? _bundledSourcePath;
  final versionSourcePath =
      options.versionSourcePath ?? _bundledVersionSourcePath;
  final outputPath = options.outputPath ?? _bundledOutputPath;

  final source = File(sourcePath);
  final versionSource = File(versionSourcePath);
  if (!await source.exists()) {
    stderr.writeln('RxNorm source file does not exist: $sourcePath');
    exitCode = 64;
    return;
  }
  if (!await versionSource.exists()) {
    stderr.writeln(
      'RxNorm version source file does not exist: $versionSourcePath',
    );
    exitCode = 64;
    return;
  }

  final sourceBytes = await _readResponseBytes(source);
  final versionSourceBytes = await versionSource.readAsBytes();
  await _verifySha256(
    sourceBytes,
    expected: _sourceInputSha256,
    label: 'RxNorm allconcepts source',
  );
  await _verifySha256(
    versionSourceBytes,
    expected: _versionInputSha256,
    label: 'RxNorm version source',
  );
  final generated = generateRxNormSubstanceCatalog(
    utf8.decode(sourceBytes),
    utf8.decode(versionSourceBytes),
  );
  final output = File(outputPath);
  if (options.checkOnly) {
    if (!await output.exists() || await output.readAsString() != generated) {
      stderr.writeln(
        'Bundled RxNorm catalog is not reproducible from these sources.',
      );
      exitCode = 1;
    }
    return;
  }
  await output.writeAsString(generated);
}

Future<List<int>> _readResponseBytes(File file) async {
  final bytes = await file.readAsBytes();
  if (!file.path.endsWith('.gz')) return bytes;
  try {
    return gzip.decode(bytes);
  } on Object {
    throw FormatException(
      'Invalid gzip-compressed RxNorm source: ${file.path}',
    );
  }
}

_GenerationOptions _parseOptions(List<String> arguments) {
  var checkOnly = false;
  String? sourcePath;
  String? versionSourcePath;
  String? outputPath;
  for (var index = 0; index < arguments.length; index++) {
    switch (arguments[index]) {
      case '--check':
        if (checkOnly) _usage();
        checkOnly = true;
        break;
      case '--source':
        sourcePath = _nextOptionValue(arguments, ++index, sourcePath);
        break;
      case '--version-source':
        versionSourcePath = _nextOptionValue(
          arguments,
          ++index,
          versionSourcePath,
        );
        break;
      case '--output':
        outputPath = _nextOptionValue(arguments, ++index, outputPath);
        break;
      default:
        _usage();
    }
  }
  return _GenerationOptions(
    checkOnly: checkOnly,
    sourcePath: sourcePath,
    versionSourcePath: versionSourcePath,
    outputPath: outputPath,
  );
}

String _nextOptionValue(List<String> arguments, int index, String? existing) {
  if (existing != null ||
      index >= arguments.length ||
      arguments[index].startsWith('--')) {
    _usage();
  }
  return arguments[index];
}

Never _usage() {
  stderr.writeln(
    'Usage: dart run tool/generate_rxnorm_substance_catalog.dart '
    '--check\n'
    '   or: dart run tool/generate_rxnorm_substance_catalog.dart '
    '--source <allconcepts.json> --version-source <version.json> '
    '--output <rxnorm_substance_catalog.json> [--check]',
  );
  exit(64);
}

class _GenerationOptions {
  const _GenerationOptions({
    required this.checkOnly,
    required this.sourcePath,
    required this.versionSourcePath,
    required this.outputPath,
  });

  final bool checkOnly;
  final String? sourcePath;
  final String? versionSourcePath;
  final String? outputPath;
}

Future<void> _verifySha256(
  List<int> sourceBytes, {
  required String expected,
  required String label,
}) async {
  final hash = await Sha256().hash(sourceBytes);
  final actual = hash.bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  if (actual != expected) {
    throw FormatException(
      'Unexpected $label SHA-256: $actual. Refusing to generate.',
    );
  }
}

/// Generates the pinned bundle text from verified, decoded RxNorm responses.
///
/// Kept public so the provenance test can validate deterministic generation
/// without spawning a second Dart build process.
String generateRxNormSubstanceCatalog(
  String rawSource,
  String rawVersionSource,
) {
  final sourceRoot = _requireExactMap(
    jsonDecode(rawSource),
    expectedKeys: const {'minConceptGroup'},
    label: 'RxNorm source root',
  );
  final conceptGroup = _requireExactMap(
    sourceRoot['minConceptGroup'],
    expectedKeys: const {'minConcept'},
    label: 'RxNorm concept group',
  );
  final rawConcepts = conceptGroup['minConcept'];
  if (rawConcepts is! List || rawConcepts.length != _sourceConceptCount) {
    throw const FormatException('Unexpected RxNorm concept count');
  }

  final versionRoot = _requireExactMap(
    jsonDecode(rawVersionSource),
    expectedKeys: const {'version', 'apiVersion'},
    label: 'RxNorm version source',
  );
  if (versionRoot['version'] != '06-Jul-2026' ||
      versionRoot['apiVersion'] != _sourceApiVersion) {
    throw const FormatException('Unexpected RxNorm version metadata');
  }

  final rxcuis = <String>{};
  final excludedOverlong = <String>{};
  final excludedCurated = <String>{};
  final entries = <List<String>>[];
  for (final rawConcept in rawConcepts) {
    final concept = _requireExactMap(
      rawConcept,
      expectedKeys: const {'rxcui', 'tty', 'name'},
      label: 'RxNorm concept',
    );
    final rxcui = concept['rxcui'];
    final tty = concept['tty'];
    final rawName = concept['name'];
    if (rxcui is! String ||
        tty is! String ||
        rawName is! String ||
        !_rxcuiPattern.hasMatch(rxcui) ||
        (tty != 'IN' && tty != 'PIN') ||
        !rxcuis.add(rxcui)) {
      throw const FormatException('Invalid or duplicate RxNorm concept');
    }

    final name = rawName.trim();
    if (name != rawName) {
      throw const FormatException('Unexpected RxNorm name whitespace');
    }
    if (name.length > _maximumDisplayNameLength) {
      excludedOverlong.add(rxcui);
      continue;
    }
    try {
      CatalogText.requireDisplayText(
        name,
        field: 'rxnormName',
        maximum: _maximumDisplayNameLength,
      );
    } on ArgumentError {
      throw FormatException('Invalid RxNorm name: $rxcui');
    }
    if (CatalogText.normalizeSearchTerm(name).isEmpty) {
      throw FormatException('Unsearchable RxNorm name: $rxcui');
    }
    if (SubstanceCatalog.resolve(name) != null) {
      excludedCurated.add(rxcui);
      continue;
    }

    // Do not de-duplicate names or normalized names: RxCUI identity matters.
    entries.add([rxcui, tty, name]);
  }
  if (!_sameSet(excludedOverlong, _expectedOverlongRxcuis) ||
      !_sameSet(excludedCurated, _expectedCuratedRxcuis)) {
    throw FormatException(
      'Unexpected RxNorm exclusions: overlong=$excludedOverlong '
      'curated=$excludedCurated',
    );
  }
  if (entries.length != _expectedSubstanceCount) {
    throw FormatException('Unexpected RxNorm catalog count: ${entries.length}');
  }
  entries.sort(
    (left, right) => int.parse(left.first).compareTo(int.parse(right.first)),
  );
  final contentRevision = catalogContentRevision(entries);

  return '${const JsonEncoder.withIndent('  ').convert({
    'manifest': {
      'id': _manifestId,
      'schemaVersion': 1,
      'version': _manifestVersion,
      'sourceConceptCount': _sourceConceptCount,
      'overlongExcludedCount': _expectedOverlongRxcuis.length,
      'curatedOverlapExcludedCount': _expectedCuratedRxcuis.length,
      'substanceCount': entries.length,
      'source': {'name': 'National Library of Medicine — Prescribable RxNorm API', 'release': _sourceRelease, 'apiVersion': _sourceApiVersion, 'url': _sourceUrl, 'license': 'Public domain (U.S. Government work)', 'inputSha256': _sourceInputSha256, 'versionInputSha256': _versionInputSha256},
      'selectionPolicy': _selectionPolicy,
      'generatedBy': 'tool/generate_rxnorm_substance_catalog.dart',
      'contentRevision': contentRevision,
    },
    'substances': entries,
  })}\n';
}

Map<String, Object?> _requireExactMap(
  Object? value, {
  required Set<String> expectedKeys,
  required String label,
}) {
  if (value is! Map) throw FormatException('Invalid $label');
  final map = Map<String, Object?>.from(value);
  if (map.length != expectedKeys.length ||
      !map.keys.every(expectedKeys.contains)) {
    throw FormatException('Unexpected $label schema');
  }
  return map;
}

bool _sameSet(Set<String> left, Set<String> right) =>
    left.length == right.length && left.containsAll(right);
