/// Small, bundled starter catalog used for deterministic normalization.
///
/// The catalog deliberately resolves only exact, curated aliases. Unknown
/// names stay unresolved instead of being guessed into a safety check.
class SubstanceCatalog {
  const SubstanceCatalog._();

  // WHO ATC hierarchy levels: A, A01, A01A, A01AA, and A01AA01.
  static final _atcCodePattern = RegExp(
    r'^[abcdghjlmnprsv](?:\d{2}(?:[a-z](?:[a-z](?:\d{2})?)?)?)?$',
    caseSensitive: false,
  );
  static final _atcSubjectPattern = RegExp(
    r'^atc:([abcdghjlmnprsv](?:\d{2}(?:[a-z](?:[a-z](?:\d{2})?)?)?)?)$',
    caseSensitive: false,
  );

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
    // WHO ATC/DDD index: A11CC05 (colecalciferol). This is an identity-only
    // catalog entry; it deliberately supplies no strength, schedule, or
    // safety conclusion for a person's product.
    SubstanceDefinition(
      id: 'colecalciferol',
      canonicalName: 'colecalciferol',
      atcCode: 'A11CC05',
      classFlags: {'vitamin-d'},
      aliases: {
        'colecalciferol',
        'cholecalciferol',
        'vitamin d3',
        'vitamin d 3',
      },
    ),
    // WHO ATC/DDD index: B03BA01 (cyanocobalamin). This recognizes the
    // stated chemical form only; bare “vitamin B12” can name several forms
    // and must remain unresolved for explicit review.
    SubstanceDefinition(
      id: 'cyanocobalamin',
      canonicalName: 'cyanocobalamin',
      atcCode: 'B03BA01',
      classFlags: {'vitamin-b12'},
      aliases: {
        'cyanocobalamin',
        'vitamin b12 cyanocobalamin',
        'vitamin b12 as cyanocobalamin',
      },
    ),
    // WHO ATC/DDD index: B03BB01 (folic acid). This is an identity-only
    // entry; it supplies neither a strength nor a schedule or safety result.
    SubstanceDefinition(
      id: 'folic-acid',
      canonicalName: 'folic acid',
      atcCode: 'B03BB01',
      classFlags: {'vitamin-b9'},
      aliases: {
        'folic acid',
        'folsäure',
        'pteroylglutamic acid',
        'pteroyl l monoglutamate',
      },
    ),
    // WHO ATC/DDD index: A12CB01 and A12CB02. Zinc itself is not mapped to a
    // salt-specific ATC identity; the stated compound must be present.
    SubstanceDefinition(
      id: 'zinc-sulfate',
      canonicalName: 'zinc sulfate',
      atcCode: 'A12CB01',
      classFlags: {'mineral'},
      aliases: {'zinc sulfate', 'zinc sulphate', 'zinksulfat'},
    ),
    SubstanceDefinition(
      id: 'zinc-gluconate',
      canonicalName: 'zinc gluconate',
      atcCode: 'A12CB02',
      classFlags: {'mineral'},
      aliases: {'zinc gluconate', 'zinkgluconat'},
    ),
    // WHO ATC/DDD index: A12BA01 and A12BA02. Bare “potassium” stays
    // unresolved because its salt or formulation has not been identified.
    SubstanceDefinition(
      id: 'potassium-chloride',
      canonicalName: 'potassium chloride',
      atcCode: 'A12BA01',
      classFlags: {'mineral'},
      aliases: {'potassium chloride', 'kaliumchlorid', 'kcl'},
    ),
    SubstanceDefinition(
      id: 'potassium-citrate',
      canonicalName: 'potassium citrate',
      atcCode: 'A12BA02',
      classFlags: {'mineral'},
      aliases: {'potassium citrate', 'kaliumcitrat'},
    ),
  ];

  static SubstanceDefinition? resolve(String value) {
    final normalized = normalizeLoose(value);
    if (normalized.isEmpty) return null;
    SubstanceDefinition? match;
    for (final entry in entries) {
      if (!entry.normalizedAliases.contains(normalized)) continue;
      // A future catalog-data mistake must not silently pick whichever entry
      // happens to be listed first. Ambiguous aliases have no safety identity.
      if (match != null && match.id != entry.id) return null;
      match = entry;
    }
    return match;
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

  /// Returns a canonical WHO ATC hierarchy code, or `null` for malformed
  /// input. This validates syntax only; it does not assign an identity.
  static String? normalizeAtcCode(String value) {
    final code = value.trim();
    if (!_atcCodePattern.hasMatch(code)) return null;
    return code.toUpperCase();
  }

  static bool isValidAtcCode(String value) => normalizeAtcCode(value) != null;

  /// Normalizes a typed ATC rule subject such as `atc:N06AB`.
  ///
  /// The prefix and code must be contiguous, so malformed free text can never
  /// accidentally become a clinical selector.
  static String? normalizeAtcSubject(String value) {
    final match = _atcSubjectPattern.firstMatch(value.trim());
    final code = match?.group(1);
    return code == null ? null : 'atc:${code.toUpperCase()}';
  }

  /// Whether a curated ATC code belongs to the typed ATC subject hierarchy.
  ///
  /// A parent subject matches a child code, but malformed inputs fail closed.
  static bool atcCodeMatchesSubject(String? atcCode, String ruleSubject) {
    final normalizedCode = atcCode == null ? null : normalizeAtcCode(atcCode);
    final normalizedSubject = normalizeAtcSubject(ruleSubject);
    if (normalizedCode == null || normalizedSubject == null) return false;
    final subjectCode = normalizedSubject.substring('atc:'.length);
    return normalizedCode.startsWith(subjectCode);
  }

  /// Whether two valid typed ATC subjects select overlapping hierarchies.
  static bool atcSubjectsOverlap(String first, String second) {
    final normalizedFirst = normalizeAtcSubject(first);
    final normalizedSecond = normalizeAtcSubject(second);
    if (normalizedFirst == null || normalizedSecond == null) return false;
    final firstCode = normalizedFirst.substring('atc:'.length);
    final secondCode = normalizedSecond.substring('atc:'.length);
    return firstCode.startsWith(secondCode) || secondCode.startsWith(firstCode);
  }

  /// Normalizes a rule subject with the same exact alias resolution used by
  /// the safety engine. Unknown subjects keep their formatting-only form.
  static String normalizeSafetySubject(String value) =>
      normalizeAtcSubject(value) ??
      resolve(value)?.canonicalName ??
      normalizeLoose(value);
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
