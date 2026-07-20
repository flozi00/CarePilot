import 'substance_catalog.dart';

/// The 14 allergen groups listed in EU FIC Annex II.
///
/// [profileKey] is intentionally stable and not localized because profiles and
/// shopping history persist it. The vocabulary only recognizes exact curated
/// aliases; it does not infer allergens from similar-looking words.
enum FoodSafetyAllergenGroup {
  gluten('gluten'),
  crustaceans('crustaceans'),
  eggs('eggs'),
  fish('fish'),
  peanuts('peanuts'),
  soy('soy'),
  milk('milk'),
  nuts('nuts'),
  celery('celery'),
  mustard('mustard'),
  sesame('sesame'),
  sulphites('sulphites'),
  lupin('lupin'),
  molluscs('molluscs');

  const FoodSafetyAllergenGroup(this.profileKey);

  final String profileKey;
}

/// A deterministic local match from ingredient or trace text.
///
/// A `trace:` prefix means that the term appeared after a recognised trace
/// phrase in the same sentence or label line. A match only reports a possible
/// conflict; it never proves that a product is free of an allergen.
final class FoodSafetyVocabularyMatch {
  FoodSafetyVocabularyMatch._({
    required Iterable<String> matchedProfiles,
    required Iterable<String> matchedTerms,
    required Iterable<FoodSafetyOcrAmbiguity> ocrAmbiguities,
    required this.hasTracePhrase,
  }) : matchedProfiles = Set.unmodifiable(matchedProfiles),
       matchedTerms = Set.unmodifiable(matchedTerms),
       ocrAmbiguities = List.unmodifiable(ocrAmbiguities);

  final Set<String> matchedProfiles;
  final Set<String> matchedTerms;

  /// Exact one-digit OCR lookalikes of curated allergen terms.
  ///
  /// These are deliberately separate from [matchedTerms]: they are uncertain
  /// text and must downgrade a no-match result to unclear, never become a
  /// declared conflict automatically.
  final List<FoodSafetyOcrAmbiguity> ocrAmbiguities;
  final bool hasTracePhrase;

  bool get hasTraceMatch =>
      matchedTerms.any((term) => term.startsWith('trace:'));

  bool get hasOcrAmbiguity => ocrAmbiguities.isNotEmpty;
}

/// A conservative OCR lookalike of a single-token curated allergen alias.
final class FoodSafetyOcrAmbiguity {
  const FoodSafetyOcrAmbiguity({
    required this.profileKey,
    required this.observedToken,
    required this.suggestedTerm,
  });

  final String profileKey;
  final String observedToken;
  final String suggestedTerm;
}

/// Versioned, exact vocabulary for local Shopping Guard matching.
///
/// This module deliberately has no network dependency and no fuzzy matching.
/// It is safe to use for escalating a possible conflict, but absence of a
/// match must stay fail-closed until a separately verified label proof exists.
final class FoodSafetyVocabulary {
  FoodSafetyVocabulary._();

  /// Increment this when changing persisted matching semantics or aliases.
  static const currentVersion = 3;

  /// Bounds user-configured literal label alarms before they enter the
  /// safety matcher. These terms can escalate a scan, but their absence can
  /// never prove that a product is safe for the underlying condition.
  static const maxCustomTerms = 24;
  static const maxCustomTermLength = 80;
  static const maxCustomTermTokens = 5;

  /// Formatting-only normalization shared with the live word overlay.
  static String normalizeForMatching(String value) =>
      _normalizeFoodSafetyText(value);

  /// Whether a literal user alarm is bounded enough for exact label matching.
  static bool canUseCustomTerm(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > maxCustomTermLength) return false;
    final normalized = normalizeForMatching(trimmed);
    final tokenCount = normalized.isEmpty ? 0 : normalized.split(' ').length;
    return normalized.length >= 3 && tokenCount <= maxCustomTermTokens;
  }

  /// Whether [value] is a supported, persisted Shopping Guard profile key.
  static bool supportsProfileKey(String value) =>
      groupForProfileKey(value) != null;

  /// Resolves a persisted profile key without guessing a related condition.
  static FoodSafetyAllergenGroup? groupForProfileKey(String value) {
    final normalized = SubstanceCatalog.normalizeLoose(value);
    for (final group in FoodSafetyAllergenGroup.values) {
      if (group.profileKey == normalized) return group;
    }
    return null;
  }

  /// Exact, normalized aliases for one supported profile key.
  ///
  /// This is mainly useful when matching structured product taxonomy tags.
  /// Prefer [matchLabel] for free text so negative claims and trace wording are
  /// handled safely.
  static Set<String> termsForProfileKey(String value) {
    final group = groupForProfileKey(value);
    return group == null
        ? const <String>{}
        : Set.unmodifiable(_termsByGroup[group]!);
  }

  /// Matches label text against [profileKeys], or every group when omitted.
  ///
  /// Matching is token-boundary exact after formatting-only normalization.
  /// Negative claims such as `gluten-free`, `frei von Gluten`, and
  /// `lactosefrei` never create a conflict by themselves. A real ingredient
  /// or trace elsewhere on the label still wins and is reported.
  static FoodSafetyVocabularyMatch matchLabel(
    String text, {
    Iterable<String>? profileKeys,
    Iterable<String> customTerms = const <String>[],
  }) {
    final selectedGroups = _selectedGroups(profileKeys);
    final customAliases = _customAliases(customTerms);
    if (selectedGroups.isEmpty && customAliases.isEmpty) {
      return FoodSafetyVocabularyMatch._(
        matchedProfiles: const <String>{},
        matchedTerms: const <String>{},
        ocrAmbiguities: const <FoodSafetyOcrAmbiguity>[],
        hasTracePhrase: false,
      );
    }

    final matchedProfiles = <String>{};
    final matchedTerms = <String>{};
    final ocrAmbiguities = <FoodSafetyOcrAmbiguity>[];
    final ocrAmbiguityKeys = <(String, String, String)>{};
    final claimAliases = _aliases([
      for (final group in selectedGroups) ..._termsByGroup[group]!,
      ...customAliases.map((alias) => alias.value),
    ]);
    var hasTracePhrase = false;
    for (final segment in _labelSegments(text)) {
      final tokens = _tokens(segment);
      if (tokens.isEmpty) continue;
      final traceCueStart = _firstTraceCueStart(tokens);
      hasTracePhrase |= traceCueStart != null;
      for (final group in selectedGroups) {
        for (final match in _positiveTermMatches(
          tokens,
          _aliasesByGroup[group]!,
          claimAliases: claimAliases,
        )) {
          matchedProfiles.add(group.profileKey);
          final isTrace = traceCueStart != null && match.start >= traceCueStart;
          matchedTerms.add('${isTrace ? 'trace:' : ''}${match.term}');
        }
        for (final ambiguity in _ocrAmbiguities(tokens, group)) {
          final key = (
            ambiguity.profileKey,
            ambiguity.observedToken,
            ambiguity.suggestedTerm,
          );
          if (ocrAmbiguityKeys.add(key)) ocrAmbiguities.add(ambiguity);
        }
      }
      for (final match in _positiveTermMatches(
        tokens,
        customAliases,
        claimAliases: claimAliases,
      )) {
        final isTrace = traceCueStart != null && match.start >= traceCueStart;
        matchedTerms.add('${isTrace ? 'trace:' : ''}${match.term}');
      }
    }
    return FoodSafetyVocabularyMatch._(
      matchedProfiles: _orderedProfileKeys(matchedProfiles),
      matchedTerms: _orderedTerms(matchedTerms),
      ocrAmbiguities: ocrAmbiguities,
      hasTracePhrase: hasTracePhrase,
    );
  }

  static List<FoodSafetyAllergenGroup> _selectedGroups(
    Iterable<String>? profileKeys,
  ) {
    if (profileKeys == null) return FoodSafetyAllergenGroup.values;
    final requested = profileKeys
        .map(groupForProfileKey)
        .whereType<FoodSafetyAllergenGroup>()
        .toSet();
    return FoodSafetyAllergenGroup.values
        .where(requested.contains)
        .toList(growable: false);
  }

  static Iterable<String> _labelSegments(String text) =>
      text.split(RegExp(r'[\n\r.!?;]+'));

  static List<String> _tokens(String text) {
    final normalized = normalizeForMatching(text);
    return normalized.isEmpty ? const <String>[] : normalized.split(' ');
  }

  static Iterable<_TermMatch> _positiveTermMatches(
    List<String> tokens,
    List<_Alias> aliases, {
    required List<_Alias> claimAliases,
  }) {
    final matches = <_TermMatch>[];
    for (var start = 0; start < tokens.length;) {
      _TermMatch? matched;
      for (final alias in aliases) {
        final end = start + alias.tokens.length;
        if (end > tokens.length) continue;
        if (_sameTokens(tokens, start, alias.tokens)) {
          matched = _TermMatch(start: start, end: end, term: alias.value);
          break;
        }
      }
      if (matched == null) {
        start++;
        continue;
      }
      if (!_isNegativeClaim(tokens, matched, claimAliases)) {
        matches.add(matched);
      }
      start = matched.end;
    }
    return matches;
  }

  static Iterable<FoodSafetyOcrAmbiguity> _ocrAmbiguities(
    List<String> tokens,
    FoodSafetyAllergenGroup group,
  ) sync* {
    final aliases = _singleTokenAliasesByGroup[group]!;
    for (final token in tokens) {
      final suggestedTerm = _oneDigitLookalike(token, aliases);
      if (suggestedTerm == null) continue;
      yield FoodSafetyOcrAmbiguity(
        profileKey: group.profileKey,
        observedToken: token,
        suggestedTerm: suggestedTerm,
      );
    }
  }

  /// Matches exactly one digit substituted for a visually similar letter.
  ///
  /// This is intentionally narrower than edit-distance matching: normal words
  /// with a typo, multiple OCR errors, numbers, and multi-token phrases stay
  /// unresolved instead of being guessed into a safety conclusion.
  static String? _oneDigitLookalike(String token, Set<String> aliases) {
    if (token.length < 4 || !RegExp(r'^[a-z0-9]+$').hasMatch(token)) {
      return null;
    }
    final digitMatches = RegExp(r'\d').allMatches(token).toList();
    if (digitMatches.length != 1) return null;
    final match = digitMatches.single;
    final alternatives = _digitLetterAlternatives[match.group(0)];
    if (alternatives == null) return null;
    for (final letter in alternatives) {
      final candidate = token.replaceRange(match.start, match.end, letter);
      if (aliases.contains(candidate)) return candidate;
    }
    return null;
  }

  static bool _sameTokens(
    List<String> source,
    int start,
    List<String> expected,
  ) {
    for (var offset = 0; offset < expected.length; offset++) {
      if (source[start + offset] != expected[offset]) return false;
    }
    return true;
  }

  /// A negative claim applies only to the alias occurrence it qualifies.
  /// This avoids an unrelated claim hiding a later declared ingredient.
  static bool _isNegativeClaim(
    List<String> tokens,
    _TermMatch match,
    List<_Alias> claimAliases,
  ) {
    final after = tokens.sublist(match.end);
    final suffixClaim = _negativeClaimSuffixes.any(
      (suffix) => _startsWith(after, suffix),
    );
    if (suffixClaim &&
        (match.start == 0 ||
            !_claimNegators.contains(tokens[match.start - 1]))) {
      return true;
    }
    for (final cue in _negativeClaimCues) {
      for (var start = 0; start + cue.length <= match.start; start++) {
        if (!_sameTokens(tokens, start, cue) ||
            (start > 0 && _claimNegators.contains(tokens[start - 1]))) {
          continue;
        }
        final listTokens = tokens.sublist(start + cue.length, match.start);
        if (_isNegativeClaimList(listTokens, claimAliases)) return true;
      }
    }
    return false;
  }

  static int? _firstTraceCueStart(List<String> tokens) {
    for (var start = 0; start < tokens.length; start++) {
      if (_tracePhrases.any(
        (phrase) =>
            start + phrase.length <= tokens.length &&
            _sameTokens(tokens, start, phrase),
      )) {
        return start;
      }
    }
    return null;
  }

  static bool _startsWith(List<String> value, List<String> expected) =>
      value.length >= expected.length && _sameTokens(value, 0, expected);

  static Iterable<String> _orderedProfileKeys(Iterable<String> keys) =>
      FoodSafetyAllergenGroup.values
          .where((group) => keys.contains(group.profileKey))
          .map((group) => group.profileKey);

  static Iterable<String> _orderedTerms(Iterable<String> terms) {
    final ordered = terms.toList()..sort();
    return ordered;
  }

  static List<_Alias> _customAliases(Iterable<String> terms) {
    final accepted = <String>{};
    for (final term in terms) {
      if (!canUseCustomTerm(term)) continue;
      final normalized = normalizeForMatching(term);
      accepted.add(normalized);
      if (accepted.length == maxCustomTerms) break;
    }
    return _aliases(accepted);
  }
}

final class _TermMatch {
  const _TermMatch({
    required this.start,
    required this.end,
    required this.term,
  });

  final int start;
  final int end;
  final String term;
}

final class _Alias {
  _Alias(this.value) : tokens = value.split(' ');

  final String value;
  final List<String> tokens;
}

List<_Alias> _aliases(Iterable<String> values) {
  final normalized =
      values
          .map(_normalizeFoodSafetyText)
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort((first, second) {
          final byLength = second
              .split(' ')
              .length
              .compareTo(first.split(' ').length);
          return byLength != 0 ? byLength : first.compareTo(second);
        });
  return List.unmodifiable(normalized.map(_Alias.new));
}

String _normalizeFoodSafetyText(String value) {
  var normalized = value.toLowerCase();
  const replacements = <String, String>{
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'å': 'a',
    'æ': 'ae',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ø': 'o',
    'œ': 'oe',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ý': 'y',
    'ÿ': 'y',
  };
  for (final entry in replacements.entries) {
    normalized = normalized.replaceAll(entry.key, entry.value);
  }
  return SubstanceCatalog.normalizeLoose(normalized);
}

final _termsByGroup = <FoodSafetyAllergenGroup, Set<String>>{
  FoodSafetyAllergenGroup.gluten: {
    'gluten',
    'wheat',
    'weizen',
    'ble',
    'trigo',
    'frumento',
    'grano',
    'tarwe',
    'weizenmalz',
    'barley',
    'gerste',
    'orge',
    'cebada',
    'orzo',
    'gerst',
    'rye',
    'roggen',
    'seigle',
    'centeno',
    'segale',
    'rogge',
    'oats',
    'hafer',
    'avoine',
    'avena',
    'haver',
    'spelt',
    'dinkel',
    'epeautre',
    'espelta',
    'kamut',
    'khorasan',
    'seitan',
    'malt',
    'malz',
    'malt extract',
    'malzextrakt',
    'bulgur',
    'couscous',
    'farro',
    'triticale',
    'einkorn',
    'emmer',
    'gruenkern',
  },
  FoodSafetyAllergenGroup.crustaceans: {
    'crustacean',
    'crustaceans',
    'crustace',
    'crustaces',
    'crustaceo',
    'crustaceos',
    'crostaceo',
    'crostacei',
    'schaaldier',
    'schaaldieren',
    'krebstier',
    'krebstiere',
    'shrimp',
    'shrimps',
    'prawn',
    'prawns',
    'garnele',
    'garnelen',
    'crab',
    'krabbe',
    'krabben',
    'lobster',
    'hummer',
    'langoustine',
    'langustine',
    'scampi',
  },
  FoodSafetyAllergenGroup.eggs: {
    'egg',
    'eggs',
    'ei',
    'eier',
    'oeuf',
    'oeufs',
    'huevo',
    'huevos',
    'uovo',
    'uova',
    'eieren',
    'egg white',
    'egg yolk',
    'eiklar',
    'eigelb',
    'albumen',
    'ovalbumin',
    'eipulver',
    'egg powder',
  },
  FoodSafetyAllergenGroup.fish: {
    'fish',
    'fisch',
    'poisson',
    'pescado',
    'pesce',
    'vis',
    'salmon',
    'lachs',
    'tuna',
    'thunfisch',
    'cod',
    'kabeljau',
    'anchovy',
    'anchovies',
    'sardine',
    'sardines',
    'herring',
    'hering',
    'mackerel',
    'makrele',
    'trout',
    'forelle',
    'pollock',
    'seelachs',
  },
  FoodSafetyAllergenGroup.peanuts: {
    'peanut',
    'peanuts',
    'arachide',
    'arachides',
    'cacahuete',
    'cacahuetes',
    'arachidi',
    'pinda',
    'pindas',
    'erdnuss',
    'erdnuesse',
    'erdnuessen',
    'groundnut',
    'groundnuts',
    'arachis',
  },
  FoodSafetyAllergenGroup.soy: {
    'soy',
    'soya',
    'soybean',
    'soybeans',
    'soja',
    'sojaboon',
    'sojabonen',
    'sojalecithin',
    'tofu',
    'miso',
    'edamame',
    'tempeh',
  },
  FoodSafetyAllergenGroup.milk: {
    'milk',
    'milch',
    'lait',
    'leche',
    'latte',
    'melk',
    'lactose',
    'laktose',
    'whey',
    'molke',
    'casein',
    'caseinate',
    'kasein',
    'butter',
    'cream',
    'sahne',
    'cheese',
    'kaese',
    'yoghurt',
    'yogurt',
    'joghurt',
    'milk powder',
    'milchpulver',
    'buttermilk',
    'buttermilch',
  },
  FoodSafetyAllergenGroup.nuts: {
    'nut',
    'nuts',
    'nuss',
    'nuesse',
    'fruits a coque',
    'frutos de cascara',
    'frutta a guscio',
    'noot',
    'noten',
    'almond',
    'almonds',
    'mandel',
    'mandeln',
    'amande',
    'amandes',
    'almendra',
    'almendras',
    'mandorla',
    'mandorle',
    'amandel',
    'amandelen',
    'hazelnut',
    'hazelnuts',
    'haselnuss',
    'haselnuesse',
    'haselnuessen',
    'noisette',
    'noisettes',
    'avellana',
    'avellanas',
    'nocciola',
    'nocciole',
    'hazelnoot',
    'hazelnoten',
    'walnut',
    'walnuts',
    'walnuss',
    'walnuesse',
    'walnuessen',
    'noix',
    'nuez',
    'nueces',
    'noce',
    'noci',
    'walnoot',
    'walnoten',
    'cashew',
    'cashews',
    'anacarde',
    'anacardes',
    'anacardo',
    'anacardos',
    'anacardi',
    'cashewnoot',
    'cashewnoten',
    'pecan',
    'pecans',
    'noix de pecan',
    'nuez pecana',
    'nueces pecanas',
    'noci pecan',
    'pecannoot',
    'pecannoten',
    'brazil nut',
    'brazil nuts',
    'paranuss',
    'paranuesse',
    'paranuessen',
    'noix du bresil',
    'nuez de brasil',
    'nueces de brasil',
    'noci del brasile',
    'paranoot',
    'paranoten',
    'pistachio',
    'pistachios',
    'pistazie',
    'pistazien',
    'pistache',
    'pistaches',
    'pistacho',
    'pistachos',
    'pistacchio',
    'pistacchi',
    'pistachenoot',
    'pistachenoten',
    'macadamia',
    'noix de macadamia',
    'nuez de macadamia',
    'noci macadamia',
    'macadamianoot',
    'macadamianoten',
    'queensland nut',
    'queensland nuts',
  },
  FoodSafetyAllergenGroup.celery: {
    'celery',
    'sellerie',
    'celeri',
    'apio',
    'sedano',
    'selderij',
    'celeriac',
    'celery root',
    'knollensellerie',
    'celery salt',
    'selleriesalz',
  },
  FoodSafetyAllergenGroup.mustard: {
    'mustard',
    'senf',
    'moutarde',
    'mostaza',
    'senape',
    'mosterd',
    'mustard seed',
    'senfsamen',
  },
  FoodSafetyAllergenGroup.sesame: {
    'sesame',
    'sesam',
    'sesamo',
    'semi di sesamo',
    'sesamzaad',
    'tahini',
    'sesame seed',
    'sesame seeds',
    'sesamsamen',
  },
  FoodSafetyAllergenGroup.sulphites: {
    'sulphite',
    'sulphites',
    'sulfite',
    'sulfites',
    'sulphur dioxide',
    'sulfur dioxide',
    'schwefeldioxid',
    'schwefel dioxid',
    'dioxyde de soufre',
    'dioxido de azufre',
    'anidride solforosa',
    'zwaveldioxide',
    'sulfito',
    'sulfitos',
    'solfito',
    'solfiti',
    'sulfieten',
    'e220',
    'e 220',
    'e221',
    'e 221',
    'e222',
    'e 222',
    'e223',
    'e 223',
    'e224',
    'e 224',
    'e226',
    'e 226',
    'e227',
    'e 227',
    'e228',
    'e 228',
  },
  FoodSafetyAllergenGroup.lupin: {
    'lupin',
    'lupine',
    'lupinen',
    'lupinenmehl',
    'lupins',
    'altramuz',
    'altramuces',
    'lupini',
  },
  FoodSafetyAllergenGroup.molluscs: {
    'mollusc',
    'molluscs',
    'mollusk',
    'mollusks',
    'weichtier',
    'weichtiere',
    'mollusque',
    'mollusques',
    'molusco',
    'moluscos',
    'mollusco',
    'molluschi',
    'weekdier',
    'weekdieren',
    'mussel',
    'mussels',
    'muschel',
    'muscheln',
    'squid',
    'calamari',
    'octopus',
    'krake',
    'oyster',
    'oysters',
    'auster',
    'austern',
    'snail',
    'snails',
    'schnecke',
    'schnecken',
    'abalone',
  },
};

final _aliasesByGroup = <FoodSafetyAllergenGroup, List<_Alias>>{
  for (final entry in _termsByGroup.entries) entry.key: _aliases(entry.value),
};

final _singleTokenAliasesByGroup = <FoodSafetyAllergenGroup, Set<String>>{
  for (final entry in _aliasesByGroup.entries)
    entry.key: Set.unmodifiable(
      entry.value
          .where((alias) => alias.tokens.length == 1)
          .map((alias) => alias.value),
    ),
};

const _digitLetterAlternatives = <String, List<String>>{
  '0': ['o'],
  '1': ['i', 'l'],
  '3': ['e'],
  '4': ['a'],
  '5': ['s'],
  '7': ['t'],
  '8': ['b'],
};

bool _isNegativeClaimList(List<String> tokens, List<_Alias> aliases) {
  var start = 0;
  var expectsAlias = true;
  while (start < tokens.length) {
    if (!expectsAlias) {
      if (!_negativeClaimJoiners.contains(tokens[start])) return false;
      start++;
      expectsAlias = true;
      continue;
    }
    _Alias? alias;
    for (final candidate in aliases) {
      if (start + candidate.tokens.length <= tokens.length &&
          FoodSafetyVocabulary._sameTokens(tokens, start, candidate.tokens)) {
        alias = candidate;
        break;
      }
    }
    if (alias == null) return false;
    start += alias.tokens.length;
    expectsAlias = false;
  }
  return true;
}

const _claimNegators = <String>{'not', 'nicht', 'non', 'pas', 'no', 'niet'};

const _negativeClaimSuffixes = <List<String>>[
  ['free'],
  ['frei'],
  ['libre'],
  ['vrij'],
];

const _negativeClaimCues = <List<String>>[
  ['free', 'from'],
  ['frei', 'von'],
  ['without'],
  ['ohne'],
  ['no'],
  ['kein'],
  ['keine'],
  ['sans'],
  ['libre', 'de'],
  ['sin'],
  ['senza'],
  ['zonder'],
];

const _negativeClaimJoiners = <String>{
  'and',
  'und',
  'or',
  'oder',
  'et',
  'ou',
  'y',
  'o',
  'e',
  'en',
  'of',
};

const _tracePhrases = <List<String>>[
  ['may', 'contain'],
  ['may', 'also', 'contain'],
  ['can', 'contain'],
  ['could', 'contain'],
  ['may', 'be', 'present'],
  ['contains', 'traces', 'of'],
  ['traces', 'of'],
  ['made', 'in', 'a', 'facility', 'that', 'also', 'handles'],
  ['manufactured', 'in', 'a', 'facility', 'that', 'also', 'processes'],
  ['produced', 'in', 'a', 'facility', 'that', 'also', 'handles'],
  ['kann', 'spuren', 'von'],
  ['kann', 'spuren', 'enthalten'],
  ['kann', 'spuren'],
  ['spuren', 'von'],
  ['kann', 'enthalten'],
  ['kann', 'auch', 'enthalten'],
  ['in', 'einer', 'anlage', 'hergestellt', 'die', 'auch'],
  ['hergestellt', 'in', 'einem', 'betrieb', 'in', 'dem', 'auch'],
  ['peut', 'contenir', 'des', 'traces', 'de'],
  ['peut', 'contenir'],
  ['traces', 'de'],
  ['puede', 'contener', 'trazas', 'de'],
  ['puede', 'contener'],
  ['trazas', 'de'],
  ['puo', 'contenere', 'tracce', 'di'],
  ['puo', 'contenere'],
  ['tracce', 'di'],
  ['kan', 'sporen', 'bevatten', 'van'],
  ['kan', 'sporen', 'van'],
  ['kan', 'bevatten'],
];
