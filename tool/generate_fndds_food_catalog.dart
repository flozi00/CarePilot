// Generates the checked-in survey-food catalog from an official USDA FNDDS
// 2021–2023 JSON download. The upstream archive is intentionally not kept in
// this repository. Every source row with complete core nutrients that passes
// the exclusion policy is included. Run:
//
// dart run tool/generate_fndds_food_catalog.dart \
//   --source /path/to/surveyDownload.json \
//   --output assets/data/food_catalog.json
//
// Add --check to verify a checked-in bundle without writing it. The extracted,
// uncompressed surveyDownload.json input has SHA-256:
// 2e7eb9fda92adf1d4d784dba5eaa3a7fd4418cd86ccff383c7c9294d79e9b808

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

import 'package:carepilot/core/catalog/catalog_content_revision.dart';

const _manifestId = 'carepilot-usda-fndds-generic-foods';
const _manifestVersion = '2021-2023-2024-10-v4';
const _sourceUrl = 'https://fdc.nal.usda.gov/download-datasets/';
const _inputSha256 =
    '2e7eb9fda92adf1d4d784dba5eaa3a7fd4418cd86ccff383c7c9294d79e9b808';
const _selectionPolicy =
    'Pinned repository catalog of FNDDS survey foods with complete core '
    'nutrients; excludes infant, medical, nutrition or meal-replacement, '
    'restaurant, fast-food, and school-meal records. Some source descriptions '
    'retain named products; they are nutrition-only survey entries, not '
    'verified barcode products. Not clinically or nutrition reviewed, and not '
    'a complete DACH/FDDB or branded-product catalog.';
const _blockedSelectionPolicyText =
    r'(?:\b(?:baby|toddler|infant|formula|human milk|medical|enteral|'
    r'supplement|nutrition(?:al)?|meal(?:[- ]replacement| bar)|restaurant|'
    r'fast[- ]food|'
    r"mcdonald(?:'?s)?|burger king|similac|enfamil|gerber|school|"
    r'commercial|branded|brand[- ]specific)\b|'
    r'(?:säugling|saeugling|kleinkind|babynahrung|milchnahrung|'
    r'anfangsnahrung|folgemilch|muttermilch|medizinisch|enteral|'
    r'nahrungsergänzung|nahrungsergaenzung|ergänzungsmittel|'
    r'ergaenzungsmittel|mahlzeitenersatz|mahlzeit(?:en)?ersatz|'
    r'schnellimbiss|schnellrestaurant|restaurant|fast[- ]food|imbiss|'
    r'markenprodukt|markenspezifisch|handelsmarke)|'
    r'for use (?:with|on)|guideline amount|quantity not specified)';
final _blockedSelectionPolicyPattern = RegExp(
  _blockedSelectionPolicyText,
  caseSensitive: false,
);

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
    stderr.writeln('FNDDS source file does not exist: $sourcePath');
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
        'Bundled food catalog is not reproducible from this source.',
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
  if (actual != _inputSha256) {
    throw FormatException(
      'Unexpected FNDDS source SHA-256: $actual. Refusing to generate.',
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
    'Usage: dart run tool/generate_fndds_food_catalog.dart '
    '--source <surveyDownload.json> --output <food_catalog.json> [--check]',
  );
  exit(64);
}

String _generate(String rawSource) {
  final decoded = jsonDecode(rawSource);
  if (decoded is! Map || decoded['SurveyFoods'] is! List) {
    throw const FormatException('Unexpected FNDDS JSON root');
  }
  final sourceFoods = <String, Map<String, Object?>>{};
  for (final value in decoded['SurveyFoods'] as List) {
    if (value is! Map) throw const FormatException('Invalid FNDDS food row');
    final row = Map<String, Object?>.from(value);
    final foodCode = row['foodCode'];
    if (foodCode is! String || !RegExp(r'^\d{8}$').hasMatch(foodCode)) {
      throw const FormatException('Invalid FNDDS food code');
    }
    if (sourceFoods.putIfAbsent(foodCode, () => row) != row) {
      throw FormatException('Duplicate FNDDS food code: $foodCode');
    }
  }

  final curatedByFoodCode = _curatedSpecsByFoodCode();
  final entries = <Map<String, Object?>>[];
  final retainedFoodCodes = <String>{};
  for (final sourceFood in sourceFoods.entries) {
    final foodCode = sourceFood.key;
    final row = sourceFood.value;
    final nameEn = _requireSourceText(row['description'], 'description');
    _validateSourceRow(row);
    if (_blockedSelectionPolicyPattern.hasMatch(nameEn)) continue;
    final nutrients = _coreNutrientsOrNull(row['foodNutrients']);
    if (nutrients == null) continue;

    final curated = curatedByFoodCode[foodCode];
    if (curated != null) {
      _validateCuratedText(curated.nameDe, field: 'nameDe');
      for (final alias in curated.aliases) {
        _validateCuratedText(alias, field: 'alias');
      }
    }
    entries.add({
      'id': 'usda-fndds-$foodCode',
      'fnddsFoodCode': foodCode,
      'catalogGroup': curated?.category ?? 'generic',
      // FNDDS is English-only. Keep hand-reviewed German labels where they
      // exist; otherwise surface the source text honestly instead of making
      // up a German translation.
      'nameDe': curated?.nameDe ?? nameEn,
      'nameEn': nameEn,
      'aliases': curated?.aliases ?? const <String>[],
      'per100': nutrients,
    });
    retainedFoodCodes.add(foodCode);
  }
  final missingCuratedFoodCodes = curatedByFoodCode.keys
      .where((foodCode) => !retainedFoodCodes.contains(foodCode))
      .toList(growable: false);
  if (missingCuratedFoodCodes.isNotEmpty) {
    throw FormatException(
      'Curated FNDDS food code was excluded: ${missingCuratedFoodCodes.first}',
    );
  }
  if (entries.length < 1000 || entries.length > 6000) {
    throw StateError('Survey-food count must stay between 1,000 and 6,000');
  }
  entries.sort(
    (left, right) => (left['fnddsFoodCode']! as String).compareTo(
      right['fnddsFoodCode']! as String,
    ),
  );
  final contentRevision = catalogContentRevision(entries);

  return '${const JsonEncoder.withIndent('  ').convert({
    'manifest': {
      'id': _manifestId,
      'schemaVersion': 1,
      'version': _manifestVersion,
      'foodCount': entries.length,
      'source': {'name': 'USDA FoodData Central — Food and Nutrient Database for Dietary Studies', 'release': 'FNDDS 2021–2023 (published 2024-10-31)', 'url': _sourceUrl, 'license': 'CC0-1.0', 'inputSha256': _inputSha256},
      'selectionPolicy': _selectionPolicy,
      'generatedBy': 'tool/generate_fndds_food_catalog.dart',
      'contentRevision': contentRevision,
    },
    'foods': entries,
  })}\n';
}

void _validateSourceRow(Map<String, Object?> row) {
  if (row['foodClass'] != 'Survey' ||
      row['dataType'] != 'Survey (FNDDS)' ||
      row['startDate'] != '1/1/2021' ||
      row['endDate'] != '12/31/2023' ||
      row['publicationDate'] != '10/31/2024') {
    throw const FormatException('Unexpected FNDDS source row');
  }
}

Map<String, double>? _coreNutrientsOrNull(Object? rawNutrients) {
  try {
    return _coreNutrients(rawNutrients);
  } on FormatException {
    // The source archive is pinned by hash. Rows without a full core-nutrient
    // profile cannot support a useful local tracker entry, so omit them
    // rather than inventing values or failing the whole reproducible bundle.
    return null;
  }
}

void _validateCuratedText(String value, {required String field}) {
  if (value.trim().isEmpty ||
      value.length > 200 ||
      _blockedSelectionPolicyPattern.hasMatch(value)) {
    throw FormatException('Unsafe curated $field: $value');
  }
}

String _requireSourceText(Object? value, String field) {
  if (value is! String || value.trim().isEmpty || value.length > 200) {
    throw FormatException('Invalid FNDDS $field');
  }
  return value.trim();
}

Map<String, double> _coreNutrients(Object? rawNutrients) {
  if (rawNutrients is! List) {
    throw const FormatException('Missing FNDDS nutrients');
  }
  const nutrientNames = <int, String>{
    1008: 'energyKcal',
    1003: 'proteinG',
    1005: 'carbsG',
    1004: 'fatG',
    1079: 'fiberG',
  };
  final nutrients = <String, double>{};
  for (final rawNutrient in rawNutrients) {
    if (rawNutrient is! Map || rawNutrient['nutrient'] is! Map) continue;
    final nutrient = Map<String, Object?>.from(rawNutrient['nutrient'] as Map);
    final key = nutrientNames[nutrient['id']];
    final amount = (rawNutrient['amount'] as num?)?.toDouble();
    if (key == null || amount == null || !amount.isFinite || amount < 0) {
      continue;
    }
    if (nutrients.containsKey(key)) {
      throw FormatException('Duplicate FNDDS nutrient: $key');
    }
    nutrients[key] = amount;
  }
  const maximums = <String, double>{
    'energyKcal': 1000,
    'proteinG': 100,
    'carbsG': 100,
    'fatG': 100,
    'fiberG': 100,
  };
  if (nutrients.length != nutrientNames.length ||
      nutrients.entries.any((entry) => entry.value > maximums[entry.key]!)) {
    throw const FormatException('Invalid FNDDS core nutrients');
  }
  return {for (final key in nutrientNames.values) key: nutrients[key]!};
}

class _SelectionGroup {
  const _SelectionGroup(this.name, this.foods);

  final String name;
  final List<_FoodSpec> foods;
}

class _FoodSpec {
  const _FoodSpec(this.foodCode, this.nameDe, [this.aliases = const []]);

  final String foodCode;
  final String nameDe;
  final List<String> aliases;
}

Map<String, ({String nameDe, List<String> aliases, String category})>
_curatedSpecsByFoodCode() {
  final result =
      <String, ({String nameDe, List<String> aliases, String category})>{};
  for (final group in _selectionGroups) {
    for (final spec in group.foods) {
      final existing = result[spec.foodCode];
      if (existing != null) {
        throw FormatException(
          'Duplicate curated FNDDS food code: ${spec.foodCode}',
        );
      }
      result[spec.foodCode] = (
        nameDe: spec.nameDe,
        aliases: spec.aliases,
        category: group.name,
      );
    }
  }
  return result;
}

const _selectionGroups = <_SelectionGroup>[
  _SelectionGroup('dairy', [
    _FoodSpec('11111000', 'Vollmilch'),
    _FoodSpec('11112110', 'Fettarme Milch (2 %)'),
    _FoodSpec('11112210', 'Fettarme Milch (1 %)'),
    _FoodSpec('11113000', 'Fettfreie Milch (Magermilch)'),
    _FoodSpec('11115300', 'Buttermilch'),
    _FoodSpec('11115400', 'Kefir'),
    _FoodSpec('11116000', 'Ziegenmilch'),
    _FoodSpec('11320100', 'Sojadrink, ungesüßt', ['Sojamilch']),
    _FoodSpec('11350020', 'Mandeldrink, ungesüßt', ['Mandelmilch']),
    _FoodSpec('11360000', 'Reisdrink', ['Reismilch']),
    _FoodSpec('11360200', 'Haferdrink', ['Hafermilch']),
    _FoodSpec('11370000', 'Kokosdrink', ['Kokosmilch']),
    _FoodSpec('11411100', 'Naturjoghurt, Vollmilch'),
    _FoodSpec('11411200', 'Naturjoghurt, fettarm'),
    _FoodSpec('11411300', 'Naturjoghurt, fettfrei'),
    _FoodSpec('11411400', 'Griechischer Joghurt, Vollmilch'),
    _FoodSpec('11411410', 'Griechischer Joghurt, fettarm'),
    _FoodSpec('11411420', 'Griechischer Joghurt, fettfrei'),
    _FoodSpec('14103020', 'Brie'),
    _FoodSpec('14104100', 'Cheddar'),
    _FoodSpec('14104400', 'Feta'),
    _FoodSpec('14105010', 'Gouda oder Edamer'),
    _FoodSpec('14107030', 'Mozzarella, teilentrahmt'),
    _FoodSpec('14108020', 'Parmesan'),
    _FoodSpec('14109010', 'Schweizer Käse'),
    _FoodSpec('14201010', 'Hüttenkäse'),
    _FoodSpec('14201500', 'Ricotta'),
    _FoodSpec('14204010', 'Hüttenkäse, fettarm'),
    _FoodSpec('41420380', 'Sojajoghurt'),
    _FoodSpec('42401200', 'Mandeljoghurt'),
  ]),
  _SelectionGroup('meat_and_eggs', [
    _FoodSpec('21101140', 'Rindersteak, Schulter'),
    _FoodSpec('21101160', 'Rindersteak, Flanke'),
    _FoodSpec('21102140', 'Rindersteak, Keule'),
    _FoodSpec('21102160', 'Rindersteak, Lende'),
    _FoodSpec('21103180', 'Rinderfilet'),
    _FoodSpec('21401000', 'Rinderbraten'),
    _FoodSpec('21410000', 'Rindergulasch'),
    _FoodSpec('21500000', 'Rinderhackfleisch, roh'),
    _FoodSpec('21500100', 'Rinderhackfleisch'),
    _FoodSpec('22002000', 'Schweinehackfleisch'),
    _FoodSpec('22101010', 'Schweinekotelett'),
    _FoodSpec('22101020', 'Schweinekotelett, mager'),
    _FoodSpec('22210300', 'Schweinefilet'),
    _FoodSpec('22400100', 'Schweinebraten'),
    _FoodSpec('24122131', 'Hühnerbrust, gegart, ohne Haut', ['Hähnchenbrust']),
    _FoodSpec('24123301', 'Hühnerbrust, gegrillt, ohne Haut', [
      'Hähnchenbrust',
    ]),
    _FoodSpec('24132231', 'Hähnchenkeule, gegart, ohne Haut'),
    _FoodSpec('24152231', 'Hähnchenschenkel, gegart, ohne Haut'),
    _FoodSpec('24198720', 'Hühnerhackfleisch'),
    _FoodSpec('24201020', 'Putenfleisch, hell, ohne Haut'),
    _FoodSpec('24201120', 'Putenfleisch, hell, gebraten, ohne Haut'),
    _FoodSpec('24207000', 'Putenhackfleisch'),
    _FoodSpec('24301020', 'Ente, gebraten, ohne Haut'),
    _FoodSpec('26137100', 'Lachs, roh'),
    _FoodSpec('26137120', 'Lachs, gegart'),
    _FoodSpec('26151120', 'Forelle, gegart'),
    _FoodSpec('26153100', 'Thunfisch, roh'),
    _FoodSpec('26155110', 'Thunfisch, aus der Dose'),
    _FoodSpec('26158010', 'Tilapia, gegart'),
    _FoodSpec('26303160', 'Muscheln, gedämpft oder gekocht'),
    _FoodSpec('26305160', 'Krabbenfleisch'),
    _FoodSpec('26313110', 'Miesmuscheln'),
    _FoodSpec('26317130', 'Jakobsmuscheln, gedämpft oder gekocht'),
    _FoodSpec('26319130', 'Garnelen, gedämpft oder gekocht'),
    _FoodSpec('31101010', 'Ei, ganz, roh', ['Eier', 'eggs']),
    _FoodSpec('31103010', 'Ei, ganz, gekocht oder pochiert', [
      'Eier',
      'eggs',
    ]),
    _FoodSpec('31105010', 'Spiegelei, ohne zugesetztes Fett'),
    _FoodSpec('31108010', 'Eiweiß, roh'),
    _FoodSpec('31108110', 'Eiweiß, gegart, ohne zugesetztes Fett'),
    _FoodSpec('32130070', 'Rührei oder Omelett, ohne zugesetztes Fett'),
  ]),
  _SelectionGroup('legumes_and_nuts', [
    _FoodSpec('41101120', 'Weiße Bohnen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41102020', 'Schwarze Bohnen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41102210', 'Saubohnen, gekocht'),
    _FoodSpec('41104020', 'Pintobohnen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41106020', 'Kidneybohnen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41107010', 'Sojabohnen, gekocht'),
    _FoodSpec('41108010', 'Mungbohnen, gekocht'),
    _FoodSpec('41302020', 'Kichererbsen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41303000', 'Schälerbsen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41305000', 'Linsen, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('41420020', 'Edamame, gekocht'),
    _FoodSpec('42101000', 'Mandeln, ungeröstet'),
    _FoodSpec('42102000', 'Paranüsse'),
    _FoodSpec('42104050', 'Cashewkerne, ungeröstet'),
    _FoodSpec('42107000', 'Haselnüsse'),
    _FoodSpec('42109100', 'Macadamianüsse'),
    _FoodSpec('42111110', 'Erdnüsse, geröstet, ungesalzen'),
    _FoodSpec('42112100', 'Pekannüsse, ungeröstet'),
    _FoodSpec('42113000', 'Pinienkerne'),
    _FoodSpec('42114145', 'Pistazien, ungesalzen'),
    _FoodSpec('42116000', 'Walnüsse'),
    _FoodSpec('42202000', 'Erdnussbutter'),
    _FoodSpec('43101150', 'Kürbiskerne, ungesalzen'),
    _FoodSpec('43102000', 'Sonnenblumenkerne, ungesalzen'),
    _FoodSpec('43103000', 'Sesamsamen'),
    _FoodSpec('43108010', 'Chiasamen'),
  ]),
  _SelectionGroup('grains', [
    _FoodSpec('51101000', 'Weißbrot'),
    _FoodSpec('51107010', 'Baguette oder Wiener Brot'),
    _FoodSpec('51109100', 'Fladenbrot (Pita)'),
    _FoodSpec('51133010', 'Sauerteigbrot'),
    _FoodSpec('51180010', 'Bagel'),
    _FoodSpec('51186010', 'English Muffin'),
    _FoodSpec('51300110', 'Vollkornweizenbrot'),
    _FoodSpec('51301750', 'Vollkorn-Bagel'),
    _FoodSpec('51401010', 'Roggenbrot'),
    _FoodSpec('51601020', 'Mehrkornbrot'),
    _FoodSpec('52215100', 'Maistortilla'),
    _FoodSpec('52215200', 'Weizentortilla'),
    _FoodSpec('52215260', 'Vollkorn-Weizentortilla'),
    _FoodSpec('54403010', 'Popcorn, luftgepoppt, ohne Butter'),
    _FoodSpec('56112000', 'Nudeln, gekocht'),
    _FoodSpec('56113000', 'Vollkornnudeln, gekocht'),
    _FoodSpec('56130000', 'Pasta, gekocht'),
    _FoodSpec('56132990', 'Vollkornpasta, gekocht'),
    _FoodSpec('56140100', 'Glutenfreie Pasta'),
    _FoodSpec('56200410', 'Gerste'),
    _FoodSpec('56200510', 'Buchweizengrütze'),
    _FoodSpec('56202000', 'Hirse'),
    _FoodSpec('56203056', 'Haferbrei, mit Wasser, ohne zugesetztes Fett'),
    _FoodSpec('56203086', 'Instant-Haferbrei, natur, mit Wasser'),
    _FoodSpec('56203610', 'Mehrkorn-Haferbrei'),
    _FoodSpec('56204005', 'Quinoa, ohne zugesetztes Fett'),
    _FoodSpec('56205008', 'Weißer Reis, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('56205018', 'Brauner Reis, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('56205210', 'Wildreis, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('56207110', 'Bulgur, ohne zugesetztes Fett'),
    _FoodSpec('56207160', 'Couscous, natur, gekocht'),
    _FoodSpec('57134000', 'Cornflakes, natur'),
    _FoodSpec('57207000', 'Kleieflocken, natur'),
    _FoodSpec('57417000', 'Weizenschrot, natur'),
  ]),
  _SelectionGroup('fruit', [
    _FoodSpec('61100600', 'Clementine'),
    _FoodSpec('61101010', 'Grapefruit'),
    _FoodSpec('61113010', 'Zitrone'),
    _FoodSpec('61116010', 'Limette'),
    _FoodSpec('61119010', 'Orange'),
    _FoodSpec('61125010', 'Mandarine'),
    _FoodSpec('63101000', 'Apfel, roh'),
    _FoodSpec('63101120', 'Apfelmus, ungesüßt'),
    _FoodSpec('63103010', 'Aprikose, roh'),
    _FoodSpec('63107010', 'Banane, roh'),
    _FoodSpec('63109010', 'Cantaloupe-Melone, roh'),
    _FoodSpec('63115010', 'Kirschen, roh'),
    _FoodSpec('63119010', 'Feige, roh'),
    _FoodSpec('63123000', 'Trauben, roh'),
    _FoodSpec('63125010', 'Guave, roh'),
    _FoodSpec('63126500', 'Kiwi, roh'),
    _FoodSpec('63127010', 'Honigmelone, roh'),
    _FoodSpec('63129010', 'Mango, roh'),
    _FoodSpec('63131010', 'Nektarine, roh'),
    _FoodSpec('63133010', 'Papaya, roh'),
    _FoodSpec('63135010', 'Pfirsich, roh'),
    _FoodSpec('63137010', 'Birne, roh'),
    _FoodSpec('63141010', 'Ananas, roh'),
    _FoodSpec('63143010', 'Pflaume, roh'),
    _FoodSpec('63149010', 'Wassermelone, roh'),
    _FoodSpec('63201010', 'Brombeeren, roh'),
    _FoodSpec('63203010', 'Blaubeeren, roh'),
    _FoodSpec('63207010', 'Cranberries, roh'),
    _FoodSpec('63219000', 'Himbeeren, roh'),
    _FoodSpec('63223020', 'Erdbeeren, roh'),
  ]),
  _SelectionGroup('vegetables', [
    _FoodSpec('63105010', 'Avocado, roh'),
    _FoodSpec('71101000', 'Kartoffel, gebacken, ohne Schale'),
    _FoodSpec(
      '71103010',
      'Kartoffel, gekocht, ohne Schale, ohne zugesetztes Fett',
    ),
    _FoodSpec(
      '71104050',
      'Kartoffel, geröstet, mit Schale, ohne zugesetztes Fett',
    ),
    _FoodSpec('72104100', 'Mangold, roh'),
    _FoodSpec('72104220', 'Mangold, gekocht'),
    _FoodSpec('72116000', 'Römersalat, roh'),
    _FoodSpec('72119190', 'Grünkohl, roh'),
    _FoodSpec('72119211', 'Grünkohl, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('72125100', 'Spinat, roh'),
    _FoodSpec('72125211', 'Spinat, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('72201100', 'Brokkoli, roh'),
    _FoodSpec('72201211', 'Brokkoli, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec('73101010', 'Karotten, roh'),
    _FoodSpec('73102211', 'Karotten, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec('73201020', 'Kürbis, gekocht'),
    _FoodSpec('73302010', 'Winterkürbis, roh'),
    _FoodSpec('73303010', 'Winterkürbis, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('73403010', 'Süßkartoffel, gebacken, ohne zugesetztes Fett'),
    _FoodSpec('73405010', 'Süßkartoffel, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('74101000', 'Tomaten, roh'),
    _FoodSpec('74201001', 'Tomaten, frisch gekocht'),
    _FoodSpec('75100750', 'Artischocke'),
    _FoodSpec('75100800', 'Spargel, roh'),
    _FoodSpec('75101800', 'Grüne Bohnen, roh'),
    _FoodSpec('75102500', 'Rote Bete, roh'),
    _FoodSpec('75102750', 'Rosenkohl, roh'),
    _FoodSpec('75103000', 'Weißkohl, roh'),
    _FoodSpec('75105000', 'Rotkohl, roh'),
    _FoodSpec('75107000', 'Blumenkohl, roh'),
    _FoodSpec('75109000', 'Sellerie, roh'),
    _FoodSpec('75109010', 'Fenchelknolle, roh'),
    _FoodSpec('75109600', 'Mais, roh'),
    _FoodSpec('75111000', 'Gurke, roh'),
    _FoodSpec('75111200', 'Aubergine, roh'),
    _FoodSpec('75113000', 'Kopfsalat, roh'),
    _FoodSpec('75113080', 'Rucola, roh'),
    _FoodSpec('75114000', 'Gemischte Blattsalate, roh'),
    _FoodSpec('75115000', 'Pilze, roh'),
    _FoodSpec('75117010', 'Frühlingszwiebeln, roh'),
    _FoodSpec('75117020', 'Zwiebeln, roh'),
    _FoodSpec('75120000', 'Grüne Erbsen, roh'),
    _FoodSpec('75122100', 'Grüne Paprika, roh'),
    _FoodSpec('75122200', 'Rote Paprika, roh'),
    _FoodSpec('75125000', 'Radieschen'),
    _FoodSpec('75128000', 'Gelber Sommerkürbis, roh'),
    _FoodSpec('75128010', 'Zucchini, roh'),
    _FoodSpec('75129000', 'Rübe, roh'),
    _FoodSpec('75202011', 'Spargel, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec(
      '75205021',
      'Grüne Bohnen, frisch gekocht, ohne zugesetztes Fett',
    ),
    _FoodSpec('75208011', 'Rote Bete, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec('75209011', 'Rosenkohl, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec('75211020', 'Weißkohl, gekocht, ohne zugesetztes Fett'),
    _FoodSpec('75214011', 'Blumenkohl, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec('75216111', 'Mais, frisch gekocht, ohne zugesetztes Fett'),
    _FoodSpec('75221011', 'Zwiebeln, gekocht, ohne zugesetztes Fett'),
    _FoodSpec(
      '75224021',
      'Grüne Erbsen, frisch gekocht, ohne zugesetztes Fett',
    ),
  ]),
  _SelectionGroup('fats_and_condiments', [
    _FoodSpec('81101000', 'Butter'),
    _FoodSpec('81204000', 'Ghee (geklärte Butter)'),
    _FoodSpec('82104000', 'Olivenöl'),
    _FoodSpec('82105500', 'Rapsöl'),
    _FoodSpec('82107000', 'Sesamöl'),
    _FoodSpec('82108500', 'Sonnenblumenöl'),
    _FoodSpec('91101010', 'Haushaltszucker'),
    _FoodSpec('91302010', 'Honig'),
    _FoodSpec('75111500', 'Knoblauch, roh'),
    _FoodSpec('75506010', 'Senf'),
  ]),
  _SelectionGroup('beverages', [
    _FoodSpec('61210010', 'Orangensaft, 100 %, frisch gepresst'),
    _FoodSpec('64104010', 'Apfelsaft, 100 %'),
    _FoodSpec('73105010', 'Karottensaft, 100 %'),
    _FoodSpec('74301100', 'Tomatensaft, 100 %'),
    _FoodSpec('92101000', 'Kaffee, gebrüht'),
    _FoodSpec('92101610', 'Espresso'),
    _FoodSpec('92302000', 'Schwarzer Tee, heiß'),
    _FoodSpec('92303010', 'Grüner Tee, heiß'),
    _FoodSpec('92306000', 'Kräutertee, heiß'),
    _FoodSpec('94000100', 'Leitungswasser'),
    _FoodSpec('94100100', 'Mineralwasser oder stilles Flaschenwasser'),
  ]),
];
