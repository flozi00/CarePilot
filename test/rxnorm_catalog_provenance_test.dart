import 'dart:convert';
import 'dart:io';

import 'package:carepilot/core/catalog/bundled_rxnorm_catalog.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/generate_rxnorm_substance_catalog.dart'
    show generateRxNormSubstanceCatalog;

const _inputDirectory = 'tool/data/rxnorm/2026-07-06';

void main() {
  test('checked-in RxNorm responses reproduce the identity bundle', () async {
    final source = File('$_inputDirectory/allconcepts-IN-PIN.json.gz');
    final version = File('$_inputDirectory/version.json');

    expect(await source.exists(), isTrue);
    expect(await version.exists(), isTrue);
    final sourceBytes = await _readResponseBytes(source);
    final versionBytes = await _readResponseBytes(version);
    expect(await _sha256(sourceBytes), BundledRxNormCatalog.sourceInputSha256);
    expect(
      await _sha256(versionBytes),
      BundledRxNormCatalog.sourceVersionInputSha256,
    );

    final sourceRoot = jsonDecode(utf8.decode(sourceBytes)) as Map;
    final versionRoot = jsonDecode(utf8.decode(versionBytes)) as Map;
    expect(sourceRoot.keys, unorderedEquals(const ['minConceptGroup']));
    expect(
      ((sourceRoot['minConceptGroup'] as Map)['minConcept'] as List),
      hasLength(BundledRxNormCatalog.sourceConceptCount),
    );
    expect(versionRoot, {
      'version': '06-Jul-2026',
      'apiVersion': BundledRxNormCatalog.sourceApiVersion,
    });

    final generated = generateRxNormSubstanceCatalog(
      utf8.decode(sourceBytes),
      utf8.decode(versionBytes),
    );
    expect(
      await File(BundledRxNormCatalog.assetPath).readAsString(),
      generated,
    );
  });
}

Future<List<int>> _readResponseBytes(File file) async {
  final bytes = await file.readAsBytes();
  return file.path.endsWith('.gz') ? gzip.decode(bytes) : bytes;
}

Future<String> _sha256(List<int> bytes) async {
  final hash = await Sha256().hash(bytes);
  return hash.bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
}
