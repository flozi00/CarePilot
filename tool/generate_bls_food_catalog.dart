// Generates the checked-in German food catalog from the official BLS 4.0
// workbook's UTF-8 CSV export. Export the workbook's only data sheet with
// LibreOffice's default "Text - txt - csv (StarCalc)" filter, then run:
//
// dart run tool/generate_bls_food_catalog.dart \
//   --source /path/to/BLS_4_0_Daten_2025_DE.csv \
//   --output assets/data/bls_food_catalog.json
//
// Add --check to verify an existing asset. The official XLSX has SHA-256
// 524bbefe25b691f5cb3de7a9f3e27fa2967aebfeabf217d99414ba7806e78c60.
// The expected CSV export has SHA-256:
// 3c135ad747133ed3f2e37c83ee8e469827f893cf4710a9ce9fcd216dc2f899a2.

import 'dart:convert';
import 'dart:io';

import 'package:carepilot/core/catalog/catalog_content_revision.dart';
import 'package:carepilot/core/catalog/catalog_text.dart';
import 'package:cryptography/cryptography.dart';

const _manifestId = 'carepilot-mri-bls4-generic-foods';
const _manifestVersion = '4.0-2025-v1';
const _sourceName = 'Max Rubner-Institut — Bundeslebensmittelschlüssel';
const _sourceRelease = 'BLS 4.0 (2025)';
const _sourceUrl = 'https://blsdb.de/download';
const _license = 'CC-BY-4.0';
const _sourceWorkbookSha256 =
    '524bbefe25b691f5cb3de7a9f3e27fa2967aebfeabf217d99414ba7806e78c60';
const _generatorInputSha256 =
    '3c135ad747133ed3f2e37c83ee8e469827f893cf4710a9ce9fcd216dc2f899a2';
const _selectionPolicy =
    'Pinned BLS 4.0 foods with German and English source names and complete '
    'core nutrients; excludes infant, medical, enteral, supplement, and '
    'meal-replacement records. Optional supported micronutrients are kept '
    'only when the source reports a numeric value. No barcode, allergen, '
    'ingredient, or clinical safety inference is added.';
const _minimumFoodCount = 6000;
const _maximumFoodCount = 7500;
const _blockedSelectionPolicyText =
    r'(?:\b(?:baby|toddler|infant|formula|human milk|medical|enteral|'
    r'supplement|meal(?:[- ]replacement| bar))\b|'
    r'(?:säugling|saeugling|kleinkind|babynahrung|milchnahrung|'
    r'anfangsnahrung|folgemilch|muttermilch|medizinisch|enteral|'
    r'nahrungsergänzung|nahrungsergaenzung|ergänzungsmittel|'
    r'ergaenzungsmittel|mahlzeitenersatz|mahlzeit(?:en)?ersatz))';
final _blockedSelectionPolicyPattern = RegExp(
  _blockedSelectionPolicyText,
  caseSensitive: false,
);
const _coreNutrientColumns = <String, String>{
  'energyKcal': 'ENERCC',
  'proteinG': 'PROT625',
  'carbsG': 'CHO',
  'fatG': 'FAT',
  'fiberG': 'FIBT',
};
const _coreNutrientMaximums = <String, double>{
  'energyKcal': 1000,
  'proteinG': 100,
  'carbsG': 100,
  'fatG': 100,
  'fiberG': 100,
};
const _micronutrientColumns = <String, String>{
  'calcium': 'CA',
  'magnesium': 'MG',
  'iron': 'FE',
  'potassium': 'K',
  'zinc': 'ZN',
  'sodium': 'NA',
  'vitaminC': 'VITC',
  'vitaminD': 'VITD',
  'vitaminB12': 'VITB12',
  'folate': 'FOL',
  'omega3': 'FAPUN3',
};
const _micronutrientMaximums = <String, double>{
  'calcium': 100000,
  'magnesium': 100000,
  'iron': 100000,
  'potassium': 100000,
  'zinc': 100000,
  'sodium': 100000,
  'vitaminC': 100000,
  'vitaminD': 100000,
  'vitaminB12': 100000,
  'folate': 100000,
  'omega3': 100,
};

Future<void> main(List<String> arguments) async {
  final sourcePath = _option(arguments, '--source');
  final outputPath = _option(arguments, '--output');
  final checkOnly = arguments.contains('--check');
  if (arguments.length != (checkOnly ? 5 : 4) ||
      arguments.where((argument) => argument == '--source').length != 1 ||
      arguments.where((argument) => argument == '--output').length != 1 ||
      arguments.where((argument) => argument == '--check').length !=
          (checkOnly ? 1 : 0) ||
      sourcePath.startsWith('--') ||
      outputPath.startsWith('--')) {
    _usage();
  }

  final source = File(sourcePath);
  if (!await source.exists()) {
    stderr.writeln('BLS CSV source does not exist: $sourcePath');
    exitCode = 64;
    return;
  }
  final sourceBytes = await source.readAsBytes();
  await _verifySourceSha256(sourceBytes);
  final generated = _generate(utf8.decode(sourceBytes));
  final output = File(outputPath);
  if (checkOnly) {
    if (!await output.exists() || await output.readAsString() != generated) {
      stderr.writeln(
        'Bundled BLS food catalog is not reproducible from this source.',
      );
      exitCode = 1;
    }
    return;
  }
  await output.writeAsString(generated);
}

Future<void> _verifySourceSha256(List<int> sourceBytes) async {
  final hash = await Sha256().hash(sourceBytes);
  final actual = hash.bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  if (actual != _generatorInputSha256) {
    throw FormatException(
      'Unexpected BLS CSV SHA-256: $actual. Refusing to generate.',
    );
  }
}

String _option(List<String> arguments, String name) {
  final index = arguments.indexOf(name);
  if (index < 0 || index + 1 >= arguments.length) _usage();
  return arguments[index + 1];
}

Never _usage() {
  stderr.writeln(
    'Usage: dart run tool/generate_bls_food_catalog.dart '
    '--source <BLS_4_0_Daten_2025_DE.csv> '
    '--output <bls_food_catalog.json> [--check]',
  );
  exit(64);
}

String _generate(String rawSource) {
  final csv = _CsvReader(rawSource);
  final header = csv.readRow();
  if (header == null) throw const FormatException('Missing BLS CSV header');
  final codeIndex = _exactColumn(header, 'BLS Code');
  final nameDeIndex = _exactColumn(header, 'Lebensmittelbezeichnung');
  final nameEnIndex = _exactColumn(header, 'Food name');
  final coreIndexes = {
    for (final entry in _coreNutrientColumns.entries)
      entry.key: _nutrientColumn(header, entry.value),
  };
  final micronutrientIndexes = {
    for (final entry in _micronutrientColumns.entries)
      entry.key: _nutrientColumn(header, entry.value),
  };

  final entries = <Map<String, Object?>>[];
  final codes = <String>{};
  while (true) {
    final row = csv.readRow();
    if (row == null) break;
    if (row.length == 1 && row.single.isEmpty) continue;
    if (row.length != header.length) {
      throw FormatException('Unexpected BLS CSV column count: ${row.length}');
    }
    final code = row[codeIndex].trim();
    final nameDe = row[nameDeIndex].trim();
    final nameEn = row[nameEnIndex].trim();
    if (!RegExp(r'^[A-Z][A-Z0-9]{6}$').hasMatch(code) ||
        !codes.add(code) ||
        !_validName(nameDe) ||
        !_validName(nameEn)) {
      throw FormatException('Invalid BLS identity row: $code');
    }
    if (_blockedSelectionPolicyPattern.hasMatch(nameDe) ||
        _blockedSelectionPolicyPattern.hasMatch(nameEn)) {
      continue;
    }
    final per100 = <String, double>{};
    var hasCompleteCore = true;
    for (final entry in coreIndexes.entries) {
      final amount = _sourceNumber(row[entry.value]);
      final maximum = _coreNutrientMaximums[entry.key]!;
      if (amount == null || amount < 0 || amount > maximum) {
        hasCompleteCore = false;
        break;
      }
      per100[entry.key] = amount;
    }
    if (!hasCompleteCore) continue;

    final micronutrients = <String, double>{};
    for (final entry in micronutrientIndexes.entries) {
      final amount = _sourceNumber(row[entry.value]);
      final maximum = _micronutrientMaximums[entry.key]!;
      if (amount == null) continue;
      if (amount < 0 || amount > maximum) {
        throw FormatException(
          'Invalid BLS ${entry.key} value for $code: $amount',
        );
      }
      micronutrients[entry.key] = amount;
    }
    entries.add({
      'id': 'bls4-${code.toLowerCase()}',
      'blsCode': code,
      'nameDe': nameDe,
      'nameEn': nameEn,
      'per100': per100,
      'micronutrients': micronutrients,
    });
  }
  if (entries.length < _minimumFoodCount ||
      entries.length > _maximumFoodCount) {
    throw StateError(
      'BLS food count must stay between '
      '$_minimumFoodCount and $_maximumFoodCount; got ${entries.length}',
    );
  }
  entries.sort(
    (left, right) =>
        (left['blsCode']! as String).compareTo(right['blsCode']! as String),
  );
  final contentRevision = catalogContentRevision(entries);
  return '${const JsonEncoder.withIndent('  ').convert({
    'manifest': {
      'id': _manifestId,
      'schemaVersion': 1,
      'version': _manifestVersion,
      'foodCount': entries.length,
      'source': {'name': _sourceName, 'release': _sourceRelease, 'url': _sourceUrl, 'license': _license, 'workbookSha256': _sourceWorkbookSha256, 'generatorInputSha256': _generatorInputSha256},
      'selectionPolicy': _selectionPolicy,
      'generatedBy': 'tool/generate_bls_food_catalog.dart',
      'contentRevision': contentRevision,
    },
    'foods': entries,
  })}\n';
}

int _exactColumn(List<String> header, String name) {
  final index = header.indexOf(name);
  if (index < 0) throw FormatException('Missing BLS column: $name');
  return index;
}

int _nutrientColumn(List<String> header, String code) {
  final indexes = <int>[
    for (var index = 0; index < header.length; index++)
      if (header[index].startsWith('$code ') && header[index].endsWith(']'))
        index,
  ];
  if (indexes.length != 1) {
    throw FormatException('Expected one BLS nutrient column: $code');
  }
  return indexes.single;
}

bool _validName(String value) =>
    value.isNotEmpty &&
    value.length <= 200 &&
    !CatalogText.hasUnsafeText(value);

double? _sourceNumber(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty || normalized == '-' || normalized.startsWith('<')) {
    return null;
  }
  return double.tryParse(normalized.replaceAll(',', '.'));
}

/// Small RFC 4180 reader that yields one row at a time and bounds memory to
/// the source string plus one BLS row.
class _CsvReader {
  _CsvReader(this._source);

  final String _source;
  var _offset = 0;

  List<String>? readRow() {
    if (_offset >= _source.length) return null;
    final row = <String>[];
    while (true) {
      row.add(_readField());
      if (_offset >= _source.length) return row;
      final delimiter = _source.codeUnitAt(_offset++);
      if (delimiter == 0x2c) continue;
      if (delimiter == 0x0d) {
        if (_offset < _source.length && _source.codeUnitAt(_offset) == 0x0a) {
          _offset++;
        }
        return row;
      }
      if (delimiter == 0x0a) return row;
      throw const FormatException('Invalid BLS CSV delimiter');
    }
  }

  String _readField() {
    if (_offset < _source.length && _source.codeUnitAt(_offset) == 0x22) {
      _offset++;
      final value = StringBuffer();
      while (_offset < _source.length) {
        final character = _source.codeUnitAt(_offset++);
        if (character != 0x22) {
          value.writeCharCode(character);
          continue;
        }
        if (_offset < _source.length && _source.codeUnitAt(_offset) == 0x22) {
          value.writeCharCode(0x22);
          _offset++;
          continue;
        }
        if (_offset < _source.length) {
          final next = _source.codeUnitAt(_offset);
          if (next != 0x2c && next != 0x0d && next != 0x0a) {
            throw const FormatException('Invalid quoted BLS CSV field');
          }
        }
        return value.toString();
      }
      throw const FormatException('Unterminated quoted BLS CSV field');
    }
    final start = _offset;
    while (_offset < _source.length) {
      final character = _source.codeUnitAt(_offset);
      if (character == 0x2c || character == 0x0d || character == 0x0a) {
        break;
      }
      if (character == 0x22) {
        throw const FormatException('Invalid quote in BLS CSV field');
      }
      _offset++;
    }
    return _source.substring(start, _offset);
  }
}
