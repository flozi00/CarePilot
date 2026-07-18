/// Small, bundled starter catalog used for deterministic normalization.
///
/// The catalog deliberately resolves only exact, curated aliases. Unknown
/// names stay unresolved instead of being guessed into a safety check.
class SubstanceCatalog {
  const SubstanceCatalog._();

  static const entries = <SubstanceDefinition>[
    SubstanceDefinition(
      id: 'sertraline',
      canonicalName: 'sertraline',
      atcCode: 'N06AB06',
      classFlags: {'ssri', 'serotonergic'},
      aliases: {
        'sertraline',
        'sertralin',
        'sertraline hydrochloride',
        'sertralin hydrochlorid',
        'zoloft',
      },
    ),
    SubstanceDefinition(
      id: 'ibuprofen',
      canonicalName: 'ibuprofen',
      atcCode: 'M01AE01',
      classFlags: {'nsaid'},
      aliases: {'ibuprofen', 'ibuprofen lysine', 'ibuprofen lysinat'},
    ),
    SubstanceDefinition(
      id: 'paracetamol',
      canonicalName: 'paracetamol',
      atcCode: 'N02BE01',
      classFlags: {'analgesic'},
      aliases: {'paracetamol', 'acetaminophen'},
    ),
    SubstanceDefinition(
      id: 'warfarin',
      canonicalName: 'warfarin',
      atcCode: 'B01AA03',
      classFlags: {'anticoagulant'},
      aliases: {'warfarin'},
    ),
    SubstanceDefinition(
      id: 'levothyroxine',
      canonicalName: 'levothyroxine',
      atcCode: 'H03AA01',
      classFlags: {'thyroid-hormone'},
      aliases: {'levothyroxine', 'levothyroxin', 'l-thyroxine', 'l-thyroxin'},
    ),
    SubstanceDefinition(
      id: 'magnesium',
      canonicalName: 'magnesium',
      atcCode: null,
      classFlags: {'mineral'},
      aliases: {
        'magnesium',
        'magnesium citrate',
        'magnesiumcitrat',
        'magnesium oxide',
        'magnesiumoxid',
      },
    ),
    SubstanceDefinition(
      id: 'iron',
      canonicalName: 'iron',
      atcCode: 'B03AA',
      classFlags: {'mineral'},
      aliases: {'iron', 'eisen', 'ferrous sulfate', 'eisensulfat'},
    ),
    SubstanceDefinition(
      id: 'calcium',
      canonicalName: 'calcium',
      atcCode: 'A12AA',
      classFlags: {'mineral'},
      aliases: {'calcium', 'calcium carbonate', 'calciumcarbonat'},
    ),
    SubstanceDefinition(
      id: 'ashwagandha',
      canonicalName: 'ashwagandha',
      atcCode: null,
      classFlags: {'supplement'},
      aliases: {'ashwagandha', 'withania somnifera'},
    ),
    SubstanceDefinition(
      id: 'st-johns-wort',
      canonicalName: "st. john's wort",
      atcCode: null,
      classFlags: {'supplement', 'serotonergic'},
      aliases: {'st johns wort', "st. john's wort", 'johanniskraut'},
    ),
  ];

  static SubstanceDefinition? resolve(String value) {
    final normalized = normalizeLoose(value);
    if (normalized.isEmpty) return null;
    for (final entry in entries) {
      if (entry.normalizedAliases.contains(normalized)) return entry;
    }
    return null;
  }

  /// Normalizes only formatting. It does not infer a medication identity.
  static String normalizeLoose(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll('ß', 'ss')
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  /// Normalizes a rule subject with the same exact alias resolution used by
  /// the safety engine. Unknown subjects keep their formatting-only form.
  static String normalizeSafetySubject(String value) =>
      resolve(value)?.canonicalName ?? normalizeLoose(value);
}

class SubstanceDefinition {
  const SubstanceDefinition({
    required this.id,
    required this.canonicalName,
    required this.atcCode,
    required this.classFlags,
    required this.aliases,
  });

  final String id;
  final String canonicalName;
  final String? atcCode;
  final Set<String> classFlags;
  final Set<String> aliases;

  Set<String> get normalizedAliases => {
    SubstanceCatalog.normalizeLoose(canonicalName),
    ...aliases.map(SubstanceCatalog.normalizeLoose),
  };
}
