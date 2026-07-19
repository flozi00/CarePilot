import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_search_models.dart';
import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/food_allergen_metadata.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/food_serving_preset.dart';
import '../../../core/domain/meal_entry_safety_review.dart';
import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';
import '../data/open_food_facts_product_metadata.dart';
import '../data/open_food_facts_text_search.dart';
import '../domain/food_text_parser.dart';
import '../domain/food_text_segmenter.dart';
import '../domain/nutrition_label_parser.dart';
import 'barcode_scanner_screen.dart';
import 'food_display_name.dart';
import 'live_label_ocr_scanner_screen.dart';
import 'manual_food_dialog.dart';
import 'meal_entry_safety_confirmation.dart';
import 'photo_capture_screen.dart';

export 'meal_entry_safety_confirmation.dart';

/// Looks up foods already stored on this device.
///
/// The dialog calls this only for a query with at least two characters. It is
/// intentionally not a remote lookup hook: callers should use a local database
/// index and keep any network search behind a separate, explicit user action.
typedef LocalFoodSearch = Future<List<Food>> Function(String query);

/// A local search that keeps optional use metadata attached to a food until a
/// person deliberately selects it. It never selects or saves an entry itself.
typedef LocalFoodSearchResults =
    Future<List<FoodSearchResult>> Function(String query);

class AddMealDialog extends ConsumerStatefulWidget {
  const AddMealDialog({
    required this.foods,
    this.foodSearchResults = const [],
    this.favoriteFoodIds = const {},
    this.recentFoods = const [],
    this.recentFoodSearchResults = const [],
    this.frequentFoodSearchResults = const [],
    this.recentMealSuggestions = const [],
    this.initialFood,
    this.initialFoodSearchResult,
    this.initialItems = const [],
    this.mealToEdit,
    this.initialEatenAt,
    this.localFoodSearch,
    this.localFoodSearchResults,
    super.key,
  });

  final List<Food> foods;

  /// Metadata for [foods], supplied only when the caller has it available.
  final List<FoodSearchResult> foodSearchResults;

  final Set<String> favoriteFoodIds;
  final List<Food> recentFoods;

  /// Metadata for [recentFoods], supplied only when the caller has it.
  final List<FoodSearchResult> recentFoodSearchResults;

  /// Repeat-use suggestions with a confirmed, editable last amount.
  final List<FoodSearchResult> frequentFoodSearchResults;

  /// Complete local meals rebuilt from current food records. A person must
  /// choose one to fill an editable draft; no suggestion is saved or reviewed
  /// merely by being available here.
  final List<RecentMealSuggestion> recentMealSuggestions;
  final Food? initialFood;

  /// Optional exact local metadata for [initialFood]. It is accepted only
  /// when it refers to the same immutable food ID.
  final FoodSearchResult? initialFoodSearchResult;
  final List<MealItem> initialItems;

  /// When supplied, this dialog edits the existing entry in place instead of
  /// creating another meal. Its historical food snapshots stay in storage;
  /// this draft only supplies the newly reviewed editable values.
  final Meal? mealToEdit;

  /// Local date and time prefilled for a new entry opened from the diary.
  /// Existing meals always retain their recorded timestamp as the edit draft.
  final DateTime? initialEatenAt;

  /// Optional local database search. It must not perform an online lookup.
  /// Kept for callers that only return foods.
  final LocalFoodSearch? localFoodSearch;

  /// Optional local database search with preference metadata. It takes
  /// precedence over [localFoodSearch] for the deliberately selected typed
  /// result; text parsing still only receives foods.
  final LocalFoodSearchResults? localFoodSearchResults;

  @override
  ConsumerState<AddMealDialog> createState() => _AddMealDialogState();
}

class _AddMealDialogState extends ConsumerState<AddMealDialog> {
  static const _maximumSearchResults = 20;
  static const _maximumRecentMealSuggestions = 6;
  static const _maximumRecentMealSuggestionItems = 12;
  static const _maximumParseLookupQueries = 4;
  static const _maximumOnlineParsePhraseWords = 4;
  static const _localSearchDebounce = Duration(milliseconds: 200);
  static final _numericParseToken = RegExp(r'^\d+$');
  static final _parseTokenSeparator = RegExp(
    r'[^\p{L}\p{N}\p{M}]+',
    unicode: true,
  );
  static final _onlineParsePhraseLeadingAmountAndUnit = RegExp(
    r'^\d+(?:[.,]\d+)?\s*'
    r'(?:g|gramm(?:e|en)?|grams?|ml|millilit(?:er|re)s?|'
    r'kg|kilograms?|kilogramm(?:e|en)?|l|lit(?:er|re)s?|cl|dl|'
    r'oz|ounces?|lb|lbs|pounds?|cups?|tassen?|gl(?:as|äser|aeser)|'
    r'slices?|scheiben?|pieces?|stück(?:e)?|stueck(?:e)?|bars?|riegel|'
    r'portion(?:en|s)?|servings?|bottles?|flaschen?|cans?|dosen?|'
    r'pack(?:ung(?:en)?|s)?|packets?|becher|scoops?|tablespoons?|'
    r'teaspoons?|tbsp|tsp|el|tl)\s+',
    caseSensitive: false,
    unicode: true,
  );
  static final _onlineParsePhraseShape = RegExp(
    r'^[\p{L}\p{N}\p{M}]+(?:[ -][\p{L}\p{N}\p{M}]+)*$',
    unicode: true,
  );
  static final _onlineParsePhraseWordSeparator = RegExp(r'[ -]+');
  static final _onlineParsePhraseNumericWord = RegExp(r'^\d');
  static const _parseStopWords = <String>{
    'a',
    'an',
    'and',
    'das',
    'dem',
    'den',
    'der',
    'des',
    'die',
    'ein',
    'eine',
    'einem',
    'einen',
    'einer',
    'eins',
    'fuer',
    'in',
    'ist',
    'mit',
    'of',
    'ohne',
    'oder',
    'the',
    'und',
    'von',
    'with',
    'zu',
  };
  static const _parseQuantityWords = <String>{
    'ein',
    'eine',
    'einem',
    'einen',
    'einer',
    'eins',
    'two',
    'drei',
    'four',
    'fuenf',
    'funf',
    'one',
    'sechs',
    'seven',
    'eight',
    'neun',
    'ten',
    'vier',
    'zwei',
  };
  // These are normalized [CatalogText.normalizeSearchTerm] tokens. Inline
  // parsed-segment lookup has a stricter boundary than local parsing: a
  // count-like word means the full segment may describe an amount, so it must
  // never become an outbound product phrase. Keep every number word supported
  // by [FoodTextParser] here, plus common English and German equivalents that
  // a person could reasonably use for a count.
  static const _inlineOnlineQuantityTokens = <String>{
    'a',
    'an',
    'ein',
    'eine',
    'einem',
    'einen',
    'einer',
    'eines',
    'eins',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
    'ten',
    'eleven',
    'twelve',
    'thirteen',
    'fourteen',
    'fifteen',
    'sixteen',
    'seventeen',
    'eighteen',
    'nineteen',
    'twenty',
    'thirty',
    'forty',
    'fifty',
    'sixty',
    'seventy',
    'eighty',
    'ninety',
    'hundred',
    'thousand',
    'million',
    'millions',
    'zero',
    'zwo',
    'zwei',
    'drei',
    'vier',
    'funf',
    'fuenf',
    'sechs',
    'sieben',
    'acht',
    'neun',
    'zehn',
    'elf',
    'zwolf',
    'zwoelf',
    'dreizehn',
    'vierzehn',
    'funfzehn',
    'fuenfzehn',
    'sechzehn',
    'siebzehn',
    'achtzehn',
    'neunzehn',
    'zwanzig',
    'dreissig',
    'vierzig',
    'funfzig',
    'fuenfzig',
    'sechzig',
    'siebzig',
    'achtzig',
    'neunzig',
    'hundert',
    'tausend',
    'millionen',
    'milliarde',
    'milliarden',
    'null',
    'both',
    'couple',
    'dozen',
    'dozens',
    'each',
    'every',
    'few',
    'half',
    'many',
    'pair',
    'pairs',
    'quarter',
    'several',
    'single',
    'some',
    'double',
    'triple',
    'alle',
    'beide',
    'doppelt',
    'dreifach',
    'dutzend',
    'einige',
    'halb',
    'halbe',
    'halben',
    'halbes',
    'jede',
    'jeden',
    'jedes',
    'jeweils',
    'mehrere',
    'paar',
    'vereinzelte',
    'wenige',
  };
  static const _parseUnits = <String>{
    'becher',
    'cup',
    'g',
    'glas',
    'glaser',
    'gram',
    'gramm',
    'grams',
    'kg',
    'l',
    'liter',
    'litre',
    'loffel',
    'ml',
    'milliliter',
    'millilitre',
    'packung',
    'portion',
    'portionen',
    'scheibe',
    'scheiben',
    'stuck',
    'tasse',
    'tassen',
    'tbsp',
    'teaspoon',
    'tl',
  };
  static const _onlineParseNarrativeTokens = <String>{
    'also',
    'ate',
    'beziehungsweise',
    'bitte',
    'bzw',
    'can',
    'could',
    'dein',
    'deine',
    'deinem',
    'deinen',
    'deiner',
    'du',
    'eat',
    'eaten',
    'eating',
    'essen',
    'esse',
    'fur',
    'gegessen',
    'habe',
    'had',
    'has',
    'have',
    'hatte',
    'heute',
    'ich',
    'mahlzeit',
    'mein',
    'meine',
    'meinem',
    'meinen',
    'meiner',
    'meal',
    'mochte',
    'moechte',
    'my',
    'or',
    'please',
    'plus',
    'search',
    'suche',
    'sowie',
    'today',
    'want',
    'wir',
    'would',
    'you',
    'your',
  };
  final _text = TextEditingController();
  final _label = TextEditingController();
  final _speech = SpeechToText();
  Timer? _localSearchDebounceTimer;
  Timer? _onlineSearchCooldownTimer;
  final List<_MealItemDraft> _selectedItems = [];
  List<_ParsedMealSegment> _parsedSegments = const [];
  List<FoodSearchResult> _searchResults = const [];
  List<OpenFoodFactsTextSearchCandidate> _onlineSearchResults = const [];
  var _saving = false;
  var _listening = false;
  var _speechStarting = false;
  var _parsing = false;
  var _parseRequest = 0;
  var _parseSession = 0;
  var _recognitionAttemptedForCurrentDescription = false;
  var _lastDescriptionText = '';
  var _searching = false;
  var _searchFailed = false;
  var _searchRequest = 0;
  var _onlineSearching = false;
  var _onlineLookupInFlight = false;
  var _onlineSearchFailed = false;
  Duration? _onlineSearchRetryAfter;
  var _onlineSearchFinished = false;
  var _onlineSearchRequest = 0;
  var _onlineSearchCooldownRequest = 0;
  var _reviewingOnlineCandidate = false;
  late MealSlot? _slot;
  late MealSlot? _initialSlot;
  late DateTime _eatenAt;
  late Set<String> _favoriteFoodIds;

  @override
  void initState() {
    super.initState();
    _lastDescriptionText = _text.text;
    _text.addListener(_onDescriptionTextChanged);
    _favoriteFoodIds = {...widget.favoriteFoodIds};
    final mealToEdit = widget.mealToEdit;
    final isEditing = mealToEdit != null;
    final now = DateTime.now();
    final requestedEatenAt = mealToEdit?.eatenAt ?? widget.initialEatenAt;
    _eatenAt = requestedEatenAt != null && !requestedEatenAt.isAfter(now)
        ? requestedEatenAt.toLocal()
        : now;
    _initialSlot = mealToEdit == null
        ? _defaultSlot(_eatenAt)
        : mealToEdit.slot;
    _slot = _initialSlot;
    _label.text = mealToEdit?.label ?? '';
    // Edit mode accepts only the persisted meal. Ignoring new-entry seeds at
    // runtime prevents an accidental [initialFood] from being appended in a
    // release build where assertions are disabled.
    final initialItems = isEditing ? mealToEdit.items : widget.initialItems;
    for (var index = 0; index < initialItems.length; index++) {
      final item = initialItems[index];
      final draftIdentity = item.mealItemId ?? '$index-${item.food.id}';
      if (item.hasUnconfirmedPhotoAmount) {
        _addDirectlySelectedFood(item.food);
      } else {
        _addDraft(
          item.food,
          grams: item.grams,
          draftId: isEditing ? 'existing-$draftIdentity' : null,
          mealItemId: isEditing ? item.mealItemId : null,
        );
      }
    }
    final initialFood = isEditing ? null : widget.initialFood;
    if (initialFood != null) {
      final initialResult = widget.initialFoodSearchResult;
      final lastUsedAmount = initialResult?.food.id == initialFood.id
          ? _validLastUsedAmount(initialResult!)
          : null;
      _addDirectlySelectedFood(
        initialFood,
        lastUsedAmount: lastUsedAmount,
      );
    }
  }

  @override
  void dispose() {
    _parseRequest++;
    _searchRequest++;
    _onlineSearchRequest++;
    _onlineSearchCooldownRequest++;
    _localSearchDebounceTimer?.cancel();
    _onlineSearchCooldownTimer?.cancel();
    _speech.cancel();
    _text.removeListener(_onDescriptionTextChanged);
    _text.dispose();
    _label.dispose();
    for (final item in _selectedItems) {
      item.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final recentMealSuggestions = _recentMealSuggestions;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.mealToEdit == null ? l10n.mealAddTitle : l10n.mealEditTitle,
        ),
        content: IgnorePointer(
          key: const Key('meal-dialog-content'),
          ignoring: _saving,
          child: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('meal-description'),
                    controller: _text,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      labelText: l10n.mealDescriptionLabel,
                      hintText: l10n.mealDescriptionHint,
                      helperText: l10n.mealDescriptionHelper,
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: const Key('meal-parse'),
                            tooltip: _parsing
                                ? l10n.mealParseSearching
                                : l10n.mealParseAction,
                            onPressed: _parsing ? null : _parse,
                            icon: Icon(
                              _parsing ? Icons.hourglass_top : Icons.search,
                            ),
                          ),
                          PopupMenuButton<_MealCaptureAction>(
                            key: const Key('meal-capture-options'),
                            tooltip: l10n.captureTitle,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            onSelected: (action) => switch (action) {
                              _MealCaptureAction.barcode => _scanBarcode(),
                              _MealCaptureAction.photo => _captureFoodPhoto(),
                              _MealCaptureAction.ingredientScan =>
                                _openIngredientScan(),
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                key: const Key('meal-scan-barcode'),
                                value: _MealCaptureAction.barcode,
                                child: Row(
                                  children: [
                                    const Icon(Icons.qr_code_scanner),
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Text(
                                        l10n.captureBarcodeTitle,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                key: const Key('meal-capture-photo'),
                                value: _MealCaptureAction.photo,
                                child: Row(
                                  children: [
                                    const Icon(Icons.camera_alt_outlined),
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Text(
                                        l10n.capturePhotoTitle,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                key: const Key('meal-scan-ingredients'),
                                value: _MealCaptureAction.ingredientScan,
                                child: Row(
                                  children: [
                                    const Icon(Icons.document_scanner_outlined),
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Text(
                                        l10n.liveLabelScanTitle,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: _listening
                                ? l10n.mealStopDictation
                                : _speechStarting
                                ? l10n.mealSpeechStarting
                                : l10n.mealDictateLocally,
                            onPressed: _speechStarting ? null : _toggleSpeech,
                            icon: Icon(
                              _listening
                                  ? Icons.stop
                                  : _speechStarting
                                  ? Icons.hourglass_top
                                  : Icons.mic_none,
                            ),
                          ),
                        ],
                      ),
                    ),
                    textInputAction: TextInputAction.newline,
                  ),
                  if (_shouldOfferDescriptionRecognition) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        key: const Key('meal-recognize-description'),
                        onPressed: _parsing ? null : _parse,
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: Text(l10n.mealRecognizeDescriptionAction),
                      ),
                    ),
                    Text(
                      l10n.mealRecognizeDescriptionHelper,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                  if (_parsing)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(),
                    ),
                  _buildSearchResults(context),
                  if (_parsedSegments.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.mealParsedHeading,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.mealParsedSafetyNotice,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    ..._parsedSegments.map(
                      (segment) => _buildParsedSegment(l10n, segment),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    l10n.mealSelectedFoodsHeading,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  if (_selectedItems.isEmpty)
                    Text(
                      l10n.mealEmptySelection,
                      key: Key('meal-empty-selection'),
                      style: const TextStyle(fontSize: 12),
                    )
                  else
                    ..._selectedItems.map(
                      (item) => _buildSelectedItem(l10n, item),
                    ),
                  if (_isEmptyMealDraft &&
                      recentMealSuggestions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.mealRecentCompleteMeals,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.mealRecentCompleteMealsHelp,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    _RecentMealQuickChoices(
                      suggestions: recentMealSuggestions,
                      onSelected: _applyRecentMealSuggestion,
                      slotLabel: (slot) => _slotLabel(l10n, slot),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_favoriteFoodResults.isNotEmpty ||
                      _recentFoodResults.isNotEmpty ||
                      _frequentFoodResults.isNotEmpty) ...[
                    if (_favoriteFoodResults.isNotEmpty) ...[
                      Text(
                        l10n.mealFavorites,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      _FoodQuickChoices(
                        results: _favoriteFoodResults,
                        icon: Icons.star_outline,
                        onSelected: _addSelectedFoodResult,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_recentFoodResults.isNotEmpty) ...[
                      Text(
                        l10n.mealRecentlyUsed,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      _FoodQuickChoices(
                        results: _recentFoodResults,
                        icon: Icons.history,
                        onSelected: _addSelectedFoodResult,
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_frequentFoodResults.isNotEmpty) ...[
                      Text(
                        l10n.mealFrequentlyUsed,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      _FoodQuickChoices(
                        results: _frequentFoodResults,
                        icon: Icons.repeat,
                        onSelected: _addSelectedFoodResult,
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('meal-label'),
                    controller: _label,
                    maxLength: 120,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.mealLabelOptional,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MealSlot>(
                    initialValue: _slot,
                    hint: Text(l10n.nutritionMealSlotUnassigned),
                    decoration: InputDecoration(labelText: l10n.mealSlotLabel),
                    items: MealSlot.values
                        .map(
                          (slot) => DropdownMenuItem(
                            value: slot,
                            child: Text(_slotLabel(l10n, slot)),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (slot) {
                      if (slot != null) setState(() => _slot = slot);
                    },
                  ),
                  if (_slot != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('meal-slot-clear'),
                        onPressed: () => setState(() => _slot = null),
                        child: Text(l10n.nutritionMealSlotUnassigned),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.mealRecordedAtLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    key: const Key('meal-recorded-at'),
                    onPressed: _pickEatenAt,
                    icon: const Icon(Icons.schedule_outlined),
                    label: Text(_recordedAtLabel(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.mealRecordedAtHelp,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.mealToEdit == null
                        ? l10n.mealSaveExplanation
                        : l10n.mealEditSaveExplanation,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('meal-save'),
            onPressed: _saving || !_hasPlausibleSelection ? null : _save,
            child: Text(
              widget.mealToEdit == null
                  ? l10n.mealConfirm
                  : l10n.mealSaveChanges,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParsedSegment(
    AppLocalizations l10n,
    _ParsedMealSegment segment,
  ) {
    final showSegmentText = _parsedSegments.length > 1;
    return Padding(
      key: Key('meal-parsed-segment-${segment.index}'),
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showSegmentText)
            Text(
              segment.sourceText,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          if (segment.candidates.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.mealParseNoMatch,
                style: const TextStyle(fontSize: 12),
              ),
            )
          else
            ...segment.candidates.map(
              (candidate) => _buildParsedCandidate(l10n, segment, candidate),
            ),
        ],
      ),
    );
  }

  Widget _buildParsedCandidate(
    AppLocalizations l10n,
    _ParsedMealSegment segment,
    ParsedFoodCandidate candidate,
  ) {
    final draftId = _draftIdForParsedCandidate(segment, candidate);
    final candidateKey = _candidateKeyForParsedCandidate(segment, candidate);
    final selected = _containsDraft(draftId);
    return CheckboxListTile(
      key: Key('meal-parsed-candidate-$candidateKey'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: selected,
      title: Text(localizedFoodName(context, candidate.food)),
      subtitle: Text(_parsedCandidateSubtitle(l10n, candidate)),
      onChanged: (add) => setState(() {
        if (add ?? false) {
          _addDraft(
            candidate.food,
            grams: candidate.grams,
            requiresAmountConfirmation: candidate.requiresAmountConfirmation,
            draftId: draftId,
            displayId: _displayIdForParsedCandidate(draftId, candidateKey),
            parsedSession: segment.parseSession,
          );
        } else {
          _removeDraft(draftId);
        }
      }),
    );
  }

  String _parsedCandidateSubtitle(
    AppLocalizations l10n,
    ParsedFoodCandidate candidate,
  ) {
    if (candidate.requiresAmountConfirmation) {
      return l10n.mealParsedSafetyNotice;
    }
    final sourceServingLabel = candidate.sourceServingLabel;
    if (sourceServingLabel != null) {
      return l10n.mealParsedPackageServingDefault(sourceServingLabel);
    }
    return l10n.mealParsedCandidateDetails(
      _formatAmount(candidate.grams),
      (candidate.confidence * 100).round(),
    );
  }

  Widget _buildSelectedItem(AppLocalizations l10n, _MealItemDraft item) {
    final servingPreset = item.food.servingPreset;
    final sourceServingLabel = _safeSourceServingLabel(item.food);
    final hasNonConvertibleSourceServing =
        _hasNonConvertibleSourceServingMetadata(item.food);
    final itemKey = item.displayId;
    return Card(
      key: Key('meal-selected-food-$itemKey'),
      margin: const EdgeInsets.only(top: 6),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      localizedFoodName(context, item.food),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
                SizedBox(
                  width: 112,
                  child: TextField(
                    key: Key('meal-item-quantity-$itemKey'),
                    controller: item.quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.mealAmountGrams,
                      suffixText: 'g',
                      helperText: item.requiresAmountConfirmation
                          ? l10n.mealAmountGramsConfirmationHelp
                          : item.lastUsedAmount == null
                          ? l10n.mealAmountGramsHelper
                          : '${l10n.mealLastUsedAmountHint(_formatAmount(item.lastUsedAmount!))}\n${l10n.mealAmountGramsHelper}',
                      helperMaxLines: 4,
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('meal-item-favorite-$itemKey'),
                  tooltip: _favoriteFoodIds.contains(item.food.id)
                      ? l10n.mealFavoriteRemove
                      : l10n.mealFavoriteAdd,
                  onPressed: () => _toggleFavorite(item.food),
                  icon: Icon(
                    _favoriteFoodIds.contains(item.food.id)
                        ? Icons.star
                        : Icons.star_border,
                  ),
                ),
                IconButton(
                  key: Key('meal-item-remove-$itemKey'),
                  tooltip: l10n.mealRemoveFoodTooltip(
                    localizedFoodName(context, item.food),
                  ),
                  onPressed: () => setState(() => _removeDraft(item.id)),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: Key('meal-manage-personal-names-${item.displayId}'),
                onPressed: _saving
                    ? null
                    : () => _manageFoodUserAliases(item.food),
                icon: const Icon(Icons.label_outline, size: 18),
                label: Text(l10n.mealPersonalNamesAction),
              ),
            ),
            if (hasNonConvertibleSourceServing &&
                sourceServingLabel != null) ...[
              const SizedBox(height: 6),
              Text(
                l10n.mealServingPreset(sourceServingLabel),
                key: Key('meal-source-serving-reference-$itemKey'),
                style: const TextStyle(fontSize: 12),
              ),
            ],
            if (item.requiresAmountConfirmation &&
                item.lastUsedAmount != null) ...[
              const SizedBox(height: 6),
              ActionChip(
                key: Key('meal-reuse-last-grams-$itemKey'),
                label: Text(
                  l10n.mealLastUsedAmountHint(
                    _formatAmount(item.lastUsedAmount!),
                  ),
                ),
                onPressed: () => setState(
                  () => item.quantity.text = _formatAmount(
                    item.lastUsedAmount!,
                  ),
                ),
              ),
            ],
            if (servingPreset != null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ActionChip(
                    key: Key('meal-serving-preset-$itemKey'),
                    label: Text(l10n.mealServingPreset(servingPreset.label)),
                    onPressed: () => setState(
                      () => item.quantity.text = _formatAmount(
                        servingPreset.quantity,
                      ),
                    ),
                  ),
                  if (servingPreset.quantity != 100)
                    ActionChip(
                      key: Key('meal-standard-amount-$itemKey'),
                      label: Text(l10n.mealStandardAmount('100')),
                      onPressed: () =>
                          setState(() => item.quantity.text = '100'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final query = _text.text.trim();
    final localProductPhrase = _isolatedLocalProductPhraseFor(query);
    if (query.runes.length < 2) {
      return const SizedBox.shrink();
    }
    if (CatalogText.hasUnsafeText(query.replaceAll('\n', ' '))) {
      return const SizedBox.shrink();
    }
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (_searchFailed) {
      return _buildSearchAlternatives(
        context,
        localProductPhrase,
        message: l10n.mealSearchUnavailable,
        messageKey: const Key('meal-search-unavailable'),
      );
    }
    if (_searchResults.isEmpty) {
      final awaitingRecognition =
          _shouldOfferDescriptionRecognition &&
          !_recognitionAttemptedForCurrentDescription;
      return _buildSearchAlternatives(
        context,
        localProductPhrase,
        message: awaitingRecognition ? null : l10n.mealSearchEmpty,
        messageKey: awaitingRecognition ? null : const Key('meal-search-empty'),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        children: [
          ..._searchResults.map((result) {
            final food = result.food;
            return ListTile(
              key: Key('meal-food-result-${food.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(localizedFoodName(context, food)),
              subtitle: Text(_localizedFoodSource(l10n, food)),
              trailing: Icon(
                _containsFood(food.id)
                    ? Icons.check_circle_outline
                    : Icons.add_circle_outline,
              ),
              onTap: () => _addSelectedFoodResult(result),
            );
          }),
          if (localProductPhrase != null) _buildOnlineSearch(context),
          _buildManualFoodFallback(context, localProductPhrase),
        ],
      ),
    );
  }

  /// Keeps the local-only route available whether the local catalog misses,
  /// fails, or returns only a generic match. A bounded local product phrase
  /// can reveal a remote button, but that button opens a separate
  /// product-only field and never uses the meal description.
  Widget _buildSearchAlternatives(
    BuildContext context,
    _IsolatedLocalFoodPhrase? localProductPhrase, {
    String? message,
    Key? messageKey,
  }) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message != null)
          Text(message, key: messageKey, style: const TextStyle(fontSize: 12)),
        if (localProductPhrase != null) _buildOnlineSearch(context),
        _buildManualFoodFallback(context, localProductPhrase),
      ],
    ),
  );

  /// Opens the existing local label-review flow; opening it creates neither a
  /// food nor a meal. A safe product phrase can prefill only the editable name
  /// field, while narrative and quantity text never become a local food name.
  Widget _buildManualFoodFallback(
    BuildContext context,
    _IsolatedLocalFoodPhrase? initialPhrase,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mealManualFoodHeading,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('meal-manual-food-fallback'),
            onPressed: () => _openManualFoodFallback(initialPhrase),
            icon: const Icon(Icons.edit_note_outlined),
            label: Text(l10n.mealManualFoodAction),
          ),
          Text(l10n.mealManualFoodHelper, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Future<void> _openManualFoodFallback(
    _IsolatedLocalFoodPhrase? initialPhrase,
  ) async {
    final food = await showDialog<Food>(
      context: context,
      builder: (_) => ManualFoodDialog(
        initialDraft: initialPhrase == null
            ? null
            : NutritionLabelDraft(name: initialPhrase.value),
      ),
    );
    if (!mounted || food == null) return;
    // The manual form has already required an explicit package review and
    // local save. This only adds the reviewed food to an editable draft; a
    // meal is still written only by the dialog's separate Save action.
    setState(() => _addDirectlySelectedFood(food));
  }

  Widget _buildOnlineSearch(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mealOnlineSearchHeading,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('meal-online-food-search'),
            onPressed: _canStartOnlineSearch ? _openOnlineProductSearch : null,
            icon: const Icon(Icons.public_outlined),
            label: Text(l10n.mealOnlineSearchAction),
          ),
          Text(
            l10n.mealOnlineSearchHelper,
            style: const TextStyle(fontSize: 12),
          ),
          ..._buildOnlineSearchStatus(l10n),
        ],
      ),
    );
  }

  List<Widget> _buildOnlineSearchStatus(AppLocalizations l10n) {
    final retryAfter = _onlineSearchRetryAfter;
    return [
      if (_onlineSearching)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      if (_onlineLookupInFlight && !_onlineSearching)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.mealOnlineSearchStillRunning,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      if (_onlineSearchFailed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.externalCatalogSearchUnavailable,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      if (retryAfter != null) _onlineSearchRateLimit(l10n, retryAfter),
      if (_onlineSearchFinished && _onlineSearchResults.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.mealOnlineSearchNoResults,
            key: const Key('meal-online-search-empty'),
            style: const TextStyle(fontSize: 12),
          ),
        ),
      if (_onlineSearchResults.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          l10n.mealOnlineSearchTemporaryResults,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 4),
        ..._onlineSearchResults.map(
          (candidate) => _buildOnlineCandidate(l10n, candidate),
        ),
      ],
    ];
  }

  Widget _onlineSearchRateLimit(AppLocalizations l10n, Duration retryAfter) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Semantics(
          liveRegion: true,
          child: Text(
            l10n.mealOnlineSearchRateLimited(
              (retryAfter.inMilliseconds / 1000).ceil(),
            ),
            key: const Key('meal-online-search-rate-limited'),
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );

  Widget _buildOnlineCandidate(
    AppLocalizations l10n,
    OpenFoodFactsTextSearchCandidate candidate,
  ) {
    final sourceLines = [
      l10n.openFoodFactsTextSearchSource,
      ..._onlineCandidateDisclosureLines(l10n),
    ];
    final title = candidate.brand == null || candidate.brand!.trim().isEmpty
        ? candidate.name
        : '${candidate.brand} · ${candidate.name}';
    return Card(
      key: Key('meal-online-food-result-${candidate.productCode}'),
      margin: const EdgeInsets.only(top: 4),
      child: ListTile(
        enabled: !_reviewingOnlineCandidate,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        title: Text(title),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            sourceLines.join('\n'),
            style: const TextStyle(fontSize: 12),
          ),
        ),
        trailing: const Icon(Icons.fact_check_outlined),
        onTap: () => _reviewOnlineCandidate(candidate),
      ),
    );
  }

  List<String> _onlineCandidateDisclosureLines(AppLocalizations l10n) => [
    l10n.openFoodFactsTextSearchIdentityUnverified,
    l10n.openFoodFactsTextSearchRegionDisclosure,
    l10n.openFoodFactsTextSearchUncertaintyNote,
    l10n.openFoodFactsTextSearchLookupRationale,
  ];

  Future<void> _parse() async {
    if (_parsing) return;
    final l10n = AppLocalizations.of(context)!;
    final description = _normalizeDescriptionNewlines(_text.text);
    if (description.trim().isEmpty) {
      // An empty request must neither clear the draft nor trigger any lookup.
      _showParseMessage(l10n.mealRecognizeDescriptionEmpty);
      return;
    }
    final request = ++_parseRequest;
    final parseSession = ++_parseSession;
    // Line endings are explicit list separators. Neutralize only normalized
    // line feeds for validation so every other control character still fails
    // closed before local parsing or any optional remote action is offered.
    if (CatalogText.hasUnsafeText(description.replaceAll('\n', ' '))) {
      setState(() {
        _parsing = false;
        _parsedSegments = const [];
        _discardParsedDrafts();
      });
      _showParseMessage(l10n.mealUnsafeText);
      return;
    }

    setState(() {
      _recognitionAttemptedForCurrentDescription = true;
      _parsing = true;
      _parsedSegments = const [];
      _discardParsedDrafts();
    });
    try {
      final segmentation = const FoodTextSegmenter().split(description);
      if (segmentation.exceedsMaximum) {
        setState(() => _parsing = false);
        _showParseMessage(
          l10n.mealParseTooManyItems(FoodTextSegmenter.maximumSegments),
        );
        return;
      }
      final segments = segmentation.segments;
      final parsedSegments = <_ParsedMealSegment>[];
      for (final segment in segments) {
        if (!mounted || request != _parseRequest) return;
        parsedSegments.add(await _resolveParsedSegment(segment, parseSession));
        if (!mounted || request != _parseRequest) return;
      }
      setState(() {
        _parsing = false;
        _parsedSegments = parsedSegments;
      });
      if (parsedSegments.every((segment) => segment.candidates.isEmpty)) {
        _showParseMessage(l10n.mealParseNoMatch);
      }
    } on Object {
      if (!mounted || request != _parseRequest) return;
      setState(() {
        _parsing = false;
        _parsedSegments = const [];
      });
      _showParseMessage(l10n.mealParseUnavailable);
    } finally {
      if (mounted && request == _parseRequest && _parsing) {
        setState(() => _parsing = false);
      }
    }
  }

  Future<_ParsedMealSegment> _resolveParsedSegment(
    FoodTextSegment segment,
    int parseSession,
  ) async {
    final localCatalog = await _localFoodsForSegment(segment.text);
    return _ParsedMealSegment(
      parseSession: parseSession,
      index: segment.index,
      sourceText: segment.text,
      candidates: _parsedCandidates(segment.text, localCatalog),
    );
  }

  String _normalizeDescriptionNewlines(String value) =>
      value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  Future<_LocalParseCatalog> _localFoodsForSegment(String segmentText) async {
    if (widget.localFoodSearch == null &&
        widget.localFoodSearchResults == null) {
      return _LocalParseCatalog(foods: _boundedUniqueFoods(widget.foods));
    }

    final tokenQueries = _meaningfulParseQueries(segmentText);
    if (tokenQueries.isEmpty) {
      return _LocalParseCatalog(foods: _boundedUniqueFoods(widget.foods));
    }

    // This callback is the on-device catalog index. It deliberately stays
    // separate from the explicit Open Food Facts action below.
    // Prefer the normalized food phrase so the database can apply its
    // multi-token ranking. Individual terms remain a bounded fallback for a
    // product phrase that does not match locally.
    final phraseQuery = _normalizedFoodPhraseQuery(tokenQueries);
    final phraseResults = phraseQuery == null
        ? const <FoodSearchResult>[]
        : await _localFoodSearchResultsForParseQuery(phraseQuery);
    final tokenResultGroups = await Future.wait(
      tokenQueries.map(_localFoodSearchResultsForParseQuery),
    );
    final lookupQueries = [?phraseQuery, ...tokenQueries];
    final boundedResultGroups = [
      if (phraseQuery != null) phraseResults,
      ...tokenResultGroups,
    ].map(_boundedUniqueFoodSearchResults).toList(growable: false);
    final aliasesByFoodId = <String, Set<String>>{};
    for (var index = 0; index < lookupQueries.length; index++) {
      for (final result in boundedResultGroups[index]) {
        if (result.match != FoodSearchMatch.exact) continue;
        aliasesByFoodId
            .putIfAbsent(result.food.id, () => <String>{})
            .add(lookupQueries[index].sourceText);
      }
    }
    return _LocalParseCatalog(
      foods: _boundedUniqueFoods([
        ..._interleaveLocalFoodGroups(
          boundedResultGroups.map(
            (group) => group.map((result) => result.food),
          ),
        ),
        ...widget.foods,
      ]),
      aliasesByFoodId: aliasesByFoodId,
    );
  }

  Future<List<FoodSearchResult>> _localFoodSearchResultsForParseQuery(
    _ParseLookupQuery query,
  ) async {
    final resultSearch = widget.localFoodSearchResults;
    if (resultSearch != null) return resultSearch(query.normalized);
    return (await widget.localFoodSearch!(
      query.normalized,
    )).map(_foodSearchResultForFood).toList(growable: false);
  }

  /// Preserves a useful share from every parsed term. Flattening the groups
  /// would let a broad first term consume the whole UI bound before later
  /// terms (for example, "banana" in "oats banana") can be considered.
  List<Food> _interleaveLocalFoodGroups(Iterable<Iterable<Food>> groups) {
    final boundedGroups = groups
        .map((group) => _boundedUniqueFoods(group))
        .toList(growable: false);
    final results = <Food>[];
    final seenIds = <String>{};

    for (var index = 0; results.length < _maximumSearchResults; index++) {
      var hasRemaining = false;
      for (final group in boundedGroups) {
        if (index >= group.length) continue;
        hasRemaining = true;
        final food = group[index];
        if (seenIds.add(food.id)) results.add(food);
        if (results.length == _maximumSearchResults) break;
      }
      if (!hasRemaining) break;
    }
    return results;
  }

  List<_ParseLookupQuery> _meaningfulParseQueries(String description) {
    if (CatalogText.hasUnsafeText(description)) return const [];

    final seen = <String>{};
    final queries = <_ParseLookupQuery>[];
    for (final rawToken in description.split(_parseTokenSeparator)) {
      final normalized = CatalogText.normalizeSearchTerm(
        rawToken,
        maximumInput: 500,
      );
      if (normalized.length < 2 ||
          _numericParseToken.hasMatch(normalized) ||
          _parseStopWords.contains(normalized) ||
          _parseQuantityWords.contains(normalized) ||
          _parseUnits.contains(normalized) ||
          !seen.add(normalized)) {
        continue;
      }
      queries.add(
        _ParseLookupQuery(sourceText: rawToken.trim(), normalized: normalized),
      );
      if (queries.length == _maximumParseLookupQueries) break;
    }
    return queries;
  }

  /// Builds one safe, local-only phrase query from the already filtered food
  /// terms. A phrase needs at least two terms; otherwise its token lookup is
  /// sufficient. Keeping the phrase within the catalog bound preserves later
  /// per-token fallback rather than truncating it into a misleading query.
  _ParseLookupQuery? _normalizedFoodPhraseQuery(
    Iterable<_ParseLookupQuery> tokenQueries,
  ) {
    final phraseParts = <_ParseLookupQuery>[];
    var phraseLength = 0;
    for (final query in tokenQueries) {
      final separatorLength = phraseParts.isEmpty ? 0 : 1;
      if (phraseLength + separatorLength + query.normalized.length >
          CatalogText.maximumSearchCharacters) {
        break;
      }
      phraseParts.add(query);
      phraseLength += separatorLength + query.normalized.length;
    }
    if (phraseParts.length < 2) return null;
    return _ParseLookupQuery(
      sourceText: phraseParts.map((query) => query.sourceText).join(' '),
      normalized: phraseParts.map((query) => query.normalized).join(' '),
    );
  }

  /// Builds a bounded, on-device-only fallback phrase from a meal
  /// description. It may prefill the local label form or retry the local
  /// catalog index, but it is never used for an online lookup.
  _IsolatedLocalFoodPhrase? _isolatedLocalProductPhraseFor(String description) {
    if (CatalogText.hasUnsafeText(description)) return null;
    final rawPhrase = description.trim().replaceFirst(
      _onlineParsePhraseLeadingAmountAndUnit,
      '',
    );
    if (!_isShortProductPhrase(rawPhrase)) return null;
    try {
      return _IsolatedLocalFoodPhrase._(
        OpenFoodFactsTextSearch.normalizeQuery(rawPhrase),
      );
    } on FormatException {
      return null;
    }
  }

  /// Creates an opaque product-only query from the separate online-search
  /// field. Meal-description text never reaches this function or the remote
  /// lookup path. The controller owns the final product/context validation so
  /// no other in-app caller can bypass it with a raw string.
  OpenFoodFactsProductQuery? _explicitOnlineProductQueryFor(String value) {
    final phrase = value.trim();
    if (!_isShortProductPhrase(phrase)) {
      return null;
    }
    return ref
        .read(carePilotControllerProvider.notifier)
        .createOpenFoodFactsProductQuery(phrase);
  }

  bool _isShortProductPhrase(String phrase) {
    if (phrase.isEmpty ||
        CatalogText.hasUnsafeText(phrase) ||
        !_onlineParsePhraseShape.hasMatch(phrase)) {
      return false;
    }
    final words = phrase.split(_onlineParsePhraseWordSeparator);
    if (words.length > _maximumOnlineParsePhraseWords) return false;
    for (final word in words) {
      final normalized = CatalogText.normalizeSearchTerm(word);
      if (normalized.isEmpty ||
          normalized.contains(' ') ||
          normalized.runes.length < 2 ||
          _numericParseToken.hasMatch(normalized) ||
          _onlineParsePhraseNumericWord.hasMatch(normalized) ||
          _parseStopWords.contains(normalized) ||
          _inlineOnlineQuantityTokens.contains(normalized) ||
          _parseUnits.contains(normalized) ||
          _onlineParseNarrativeTokens.contains(normalized)) {
        return false;
      }
    }
    return true;
  }

  List<ParsedFoodCandidate> _parsedCandidates(
    String segmentText,
    _LocalParseCatalog localCatalog,
  ) {
    final seenFoodIds = <String>{};
    return const FoodTextParser()
        .parse(
          segmentText,
          localCatalog.foods,
          aliasesByFoodId: localCatalog.aliasesByFoodId,
        )
        .where(
          (candidate) =>
              candidate.food.id.trim().isNotEmpty &&
              candidate.food.name.trim().isNotEmpty &&
              seenFoodIds.add(candidate.food.id),
        )
        .take(_maximumSearchResults)
        .toList(growable: false);
  }

  void _onDescriptionTextChanged() {
    final value = _text.text;
    if (value == _lastDescriptionText) return;
    _lastDescriptionText = value;
    _onDescriptionChanged(value);
  }

  void _onDescriptionChanged(String value) {
    _parseRequest++;
    _parseSession++;
    setState(() {
      _recognitionAttemptedForCurrentDescription = false;
      _parsing = false;
      _parsedSegments = const [];
      _discardParsedDrafts();
    });
    _searchFoods(value);
  }

  bool get _shouldOfferDescriptionRecognition {
    final description = _normalizeDescriptionNewlines(_text.text).trim();
    if (description.runes.length < 2 ||
        CatalogText.hasUnsafeText(description.replaceAll('\n', ' '))) {
      return false;
    }
    return description.contains(RegExp(r'[\d,;\n-]')) ||
        description.split(RegExp(r'\s+')).length > 1;
  }

  void _showParseMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _searchFoods(String value) {
    final query = value.trim();
    final request = ++_searchRequest;
    _localSearchDebounceTimer?.cancel();
    if (query.runes.length < 2) {
      setState(() {
        _searching = false;
        _searchFailed = false;
        _searchResults = const [];
      });
      return;
    }

    setState(() {
      _searching = true;
      _searchFailed = false;
      _searchResults = const [];
    });
    _localSearchDebounceTimer = Timer(_localSearchDebounce, () {
      unawaited(_runLocalFoodSearch(query, request));
    });
  }

  Future<void> _runLocalFoodSearch(String query, int request) async {
    try {
      var results = _boundedUniqueFoodSearchResults(
        await _localFoodSearchResults(query),
      );
      // A stated package amount is useful for recognition but not usually an
      // indexed food term. On a miss, retry only this on-device search with
      // a bounded on-device-only product phrase. It never sends text anywhere
      // or selects a result by itself.
      final isolatedPhrase = _isolatedLocalProductPhraseFor(query);
      if (results.isEmpty &&
          isolatedPhrase != null &&
          isolatedPhrase.value != query) {
        results = _boundedUniqueFoodSearchResults(
          await _localFoodSearchResults(isolatedPhrase.value),
        );
      }
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searching = false;
        _searchResults = results;
      });
    } on Object {
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searching = false;
        _searchFailed = true;
        _searchResults = const [];
      });
    }
  }

  Future<List<FoodSearchResult>> _localFoodSearchResults(String query) async {
    final resultSearch = widget.localFoodSearchResults;
    if (resultSearch != null) return resultSearch(query);

    final foodSearch = widget.localFoodSearch;
    final foods =
        await (foodSearch?.call(query) ??
            Future<List<Food>>.value(_filterProvidedFoods(query)));
    return foods.map(_foodSearchResultForFood).toList(growable: false);
  }

  bool get _canStartOnlineSearch =>
      !_onlineLookupInFlight &&
      !_onlineSearching &&
      _onlineSearchRetryAfter == null;

  Future<void> _openOnlineProductSearch() async {
    if (!_canStartOnlineSearch) return;
    final productQuery = await _requestOnlineProductQuery();
    if (!mounted || productQuery == null) return;
    await _searchOpenFoodFactsExplicitly(productQuery);
  }

  Future<OpenFoodFactsProductQuery?> _requestOnlineProductQuery() async {
    final l10n = AppLocalizations.of(context)!;
    final formKey = GlobalKey<FormState>();
    final input = TextEditingController();
    void submit(BuildContext dialogContext) {
      final productQuery = _explicitOnlineProductQueryFor(input.text);
      if (productQuery == null) {
        formKey.currentState!.validate();
        return;
      }
      Navigator.pop(dialogContext, productQuery);
    }

    try {
      return await showDialog<OpenFoodFactsProductQuery>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.mealOnlineSearchHeading),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.mealOnlineProductQueryInstructions),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('meal-online-product-query'),
                    controller: input,
                    autofocus: true,
                    maxLength: 80,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: l10n.manualFoodProductName,
                    ),
                    validator: (value) =>
                        _explicitOnlineProductQueryFor(value ?? '') == null
                        ? l10n.mealOnlineProductQueryInvalid
                        : null,
                    onFieldSubmitted: (_) => submit(dialogContext),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('meal-online-product-query-cancel'),
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const Key('meal-online-product-query-submit'),
              onPressed: () => submit(dialogContext),
              child: Text(l10n.mealOnlineSearchAction),
            ),
          ],
        ),
      );
    } finally {
      input.dispose();
    }
  }

  Future<void> _searchOpenFoodFactsExplicitly(
    OpenFoodFactsProductQuery productQuery,
  ) async {
    if (!_canStartOnlineSearch) return;

    final request = ++_onlineSearchRequest;
    _onlineLookupInFlight = true;
    setState(() {
      _onlineSearching = true;
      _onlineSearchFailed = false;
      _onlineSearchFinished = false;
      _onlineSearchResults = const [];
    });

    final controller = ref.read(carePilotControllerProvider.notifier);
    try {
      List<OpenFoodFactsTextSearchCandidate> candidates;
      try {
        candidates = await controller.searchOnlineFoods(productQuery);
      } on ExternalCatalogConsentRequired catch (error) {
        if (error.provider != ExternalCatalogProvider.openFoodFactsTextSearch ||
            !await _requestOpenFoodFactsConsent()) {
          return;
        }
        if (!mounted || request != _onlineSearchRequest) return;
        await controller.setOpenFoodFactsTextSearchEnabled(true);
        if (!mounted || request != _onlineSearchRequest) return;
        candidates = await controller.searchOnlineFoods(productQuery);
      }

      if (!mounted || request != _onlineSearchRequest) return;
      setState(() {
        _onlineSearching = false;
        _onlineSearchFinished = true;
        _onlineSearchResults = _boundedUniqueOnlineCandidates(candidates);
      });
    } on ExternalCatalogRateLimited catch (error) {
      if (!mounted ||
          error.provider != ExternalCatalogProvider.openFoodFactsTextSearch) {
        return;
      }
      _applyOnlineSearchRateLimit(
        error.retryAfter,
        clearCurrentSearch: request == _onlineSearchRequest,
      );
    } on Object {
      if (!mounted || request != _onlineSearchRequest) return;
      setState(() {
        _onlineSearching = false;
        _onlineSearchFailed = true;
        _onlineSearchResults = const [];
      });
    } finally {
      _onlineLookupInFlight = false;
      if (mounted) {
        setState(() {
          if (request == _onlineSearchRequest) {
            _onlineSearching = false;
          }
        });
      }
    }
  }

  void _applyOnlineSearchRateLimit(
    Duration retryAfter, {
    required bool clearCurrentSearch,
  }) {
    final cooldownRequest = ++_onlineSearchCooldownRequest;
    _onlineSearchCooldownTimer?.cancel();
    setState(() {
      _onlineSearchRetryAfter = retryAfter;
      if (!clearCurrentSearch) return;
      _onlineSearching = false;
      _onlineSearchFailed = false;
      _onlineSearchFinished = false;
      _onlineSearchResults = const [];
    });
    _onlineSearchCooldownTimer = Timer(retryAfter, () {
      if (!mounted || cooldownRequest != _onlineSearchCooldownRequest) return;
      _onlineSearchCooldownTimer = null;
      setState(() => _onlineSearchRetryAfter = null);
    });
  }

  Future<bool> _requestOpenFoodFactsConsent() async {
    final l10n = AppLocalizations.of(context)!;
    final consented = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.openFoodFactsTextSearchConsentTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.openFoodFactsTextSearchConsentRequestedTerm),
              const SizedBox(height: 8),
              Text(l10n.openFoodFactsTextSearchConsentExclusions),
              const SizedBox(height: 8),
              Text(
                l10n.openFoodFactsTextSearchConsentStorage,
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('meal-online-consent-dismiss'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.openFoodFactsTextSearchConsentDeny),
          ),
          FilledButton(
            key: const Key('meal-online-consent-allow'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.openFoodFactsTextSearchConsentAllow),
          ),
        ],
      ),
    );
    return consented ?? false;
  }

  List<OpenFoodFactsTextSearchCandidate> _boundedUniqueOnlineCandidates(
    Iterable<OpenFoodFactsTextSearchCandidate> candidates,
  ) {
    final seenCodes = <String>{};
    return candidates
        .where(
          (candidate) =>
              _isReviewableOnlineCandidate(candidate) &&
              seenCodes.add(candidate.productCode.trim()),
        )
        .take(OpenFoodFactsTextSearch.maximumResults)
        .toList(growable: false);
  }

  bool _isReviewableOnlineCandidate(
    OpenFoodFactsTextSearchCandidate candidate,
  ) {
    final brand = candidate.brand;
    final displayText = [
      candidate.productCode,
      candidate.name,
      candidate.source,
      candidate.regionDisclosure,
      candidate.uncertaintyNote,
      candidate.lookupRationale,
      ?brand,
    ];
    if (displayText.any(
      (value) =>
          value.trim().isEmpty ||
          value.runes.length > 600 ||
          CatalogText.hasUnsafeText(value),
    )) {
      return false;
    }
    if (candidate.productCode != candidate.productCode.trim() ||
        !CatalogText.isValidGtin(candidate.productCode) ||
        candidate.name.runes.length > 200 ||
        (brand != null && brand.runes.length > 160)) {
      return false;
    }
    final servingSize = candidate.servingSize;
    if (servingSize != null &&
        (servingSize != servingSize.trim() ||
            servingSize.isEmpty ||
            servingSize.runes.length > 80 ||
            CatalogText.hasUnsafeText(servingSize))) {
      return false;
    }
    final servingQuantity = candidate.servingQuantity;
    if (servingQuantity != null &&
        (!servingQuantity.isFinite ||
            servingQuantity <= 0 ||
            servingQuantity > 10000)) {
      return false;
    }
    if ((servingSize != null || servingQuantity != null) &&
        FoodServingSourceMetadata.tryCreate(
              label: servingSize,
              quantity: servingQuantity,
            ) ==
            null) {
      return false;
    }
    final nutriScoreGrade = candidate.nutriScoreGrade;
    if (nutriScoreGrade != null &&
        (nutriScoreGrade.runes.length != 1 ||
            !RegExp(r'^[a-e]$').hasMatch(nutriScoreGrade))) {
      return false;
    }
    final nutrition = candidate.nutritionPer100g;
    return nutrition.hasReportedValue &&
        _isValidOnlineProductMetadata(candidate.productMetadata) &&
        _isValidOnlineNutrient(nutrition.energyKcal, maximum: 1000) &&
        _isValidOnlineNutrient(nutrition.proteinG, maximum: 100) &&
        _isValidOnlineNutrient(nutrition.carbsG, maximum: 100) &&
        _isValidOnlineNutrient(nutrition.fatG, maximum: 100) &&
        _isValidOnlineNutrient(nutrition.fiberG, maximum: 100);
  }

  bool _isValidOnlineNutrient(double? value, {required double maximum}) =>
      value == null || (value.isFinite && value >= 0 && value <= maximum);

  bool _isValidOnlineProductMetadata(OpenFoodFactsProductMetadata metadata) {
    if (metadata.allergenDataVersion !=
        OpenFoodFactsProductMetadata.currentAllergenDataVersion) {
      return false;
    }
    return [
          metadata.allergenTags,
          metadata.traceTags,
          metadata.ingredientAnalysisTags,
        ].every(_hasValidOnlineProductTags) &&
        metadata.safetyCategories.every(_isValidOnlineSafetyCategory);
  }

  bool _hasValidOnlineProductTags(Iterable<String> tags) {
    if (tags.length > 100) return false;
    for (final tag in tags) {
      try {
        if (CatalogText.requireDisplayText(
              tag,
              field: 'onlineProductTag',
              maximum: 120,
            ) !=
            tag) {
          return false;
        }
      } on ArgumentError {
        return false;
      }
    }
    return true;
  }

  bool _isValidOnlineSafetyCategory(String category) =>
      _onlineSafetyCategories.contains(category);

  Future<void> _reviewOnlineCandidate(
    OpenFoodFactsTextSearchCandidate candidate,
  ) async {
    if (_reviewingOnlineCandidate || !_isReviewableOnlineCandidate(candidate)) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    setState(() => _reviewingOnlineCandidate = true);
    try {
      final barcode = candidate.productCode;
      final disclosure = [
        ..._onlineCandidateDisclosureLines(l10n),
        l10n.openFoodFactsTextSearchReviewMissingNutrients,
      ].join('\n\n');
      final food = await showDialog<Food>(
        context: context,
        builder: (_) => reviewedOpenFoodFactsTextSearchDialog(
          candidate: candidate,
          initialDraft: _draftFromOnlineCandidate(candidate, barcode: barcode),
          disclosure: disclosure,
        ),
      );
      if (food != null && mounted) {
        setState(() => _addDirectlySelectedFood(food));
      }
    } finally {
      if (mounted) setState(() => _reviewingOnlineCandidate = false);
    }
  }

  NutritionLabelDraft _draftFromOnlineCandidate(
    OpenFoodFactsTextSearchCandidate candidate, {
    required String barcode,
  }) {
    final nutrition = candidate.nutritionPer100g;
    final brand = candidate.brand?.trim();
    final combinedName = brand == null || brand.isEmpty
        ? candidate.name
        : '$brand ${candidate.name}';
    final name = combinedName.runes.length <= 200
        ? combinedName
        : candidate.name;
    return NutritionLabelDraft(
      name: name,
      barcode: barcode,
      energyKcal: nutrition.energyKcal,
      proteinG: nutrition.proteinG,
      carbsG: nutrition.carbsG,
      fatG: nutrition.fatG,
      fiberG: nutrition.fiberG,
      servingSize: candidate.servingSize,
      servingQuantity: candidate.servingQuantity,
      nutriScoreGrade: candidate.nutriScoreGrade,
    );
  }

  List<Food> _filterProvidedFoods(String query) {
    final normalizedQuery = query.toLowerCase();
    final terms = normalizedQuery
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .toList(growable: false);
    final results = widget.foods
        .where(
          (food) => _searchableFoodNames(
            food,
          ).any((name) => terms.every(name.contains)),
        )
        .toList(growable: false);
    results.sort((left, right) {
      final leftName = left.name.trim().toLowerCase();
      final rightName = right.name.trim().toLowerCase();
      final leftRank = _foodSearchRank(left, normalizedQuery);
      final rightRank = _foodSearchRank(right, normalizedQuery);
      if (leftRank != rightRank) return leftRank.compareTo(rightRank);
      return leftName.compareTo(rightName);
    });
    return results;
  }

  Iterable<String> _searchableFoodNames(Food food) sync* {
    final canonical = food.name.trim().toLowerCase();
    if (canonical.isNotEmpty) yield canonical;

    final english = food.englishDisplayName?.trim().toLowerCase();
    if (english != null && english.isNotEmpty && english != canonical) {
      yield english;
    }
  }

  int _foodSearchRank(Food food, String query) {
    var bestRank = 3;
    for (final name in _searchableFoodNames(food)) {
      final rank = _localSearchRank(name, query);
      if (rank < bestRank) bestRank = rank;
    }
    return bestRank;
  }

  int _localSearchRank(String name, String query) {
    if (name == query) return 0;
    if (name.startsWith(query)) return 1;
    return 2;
  }

  List<Food> _boundedUniqueFoods(Iterable<Food> foods) {
    final seenIds = <String>{};
    return foods
        .where(
          (food) =>
              food.id.trim().isNotEmpty &&
              food.name.trim().isNotEmpty &&
              seenIds.add(food.id),
        )
        .take(_maximumSearchResults)
        .toList(growable: false);
  }

  List<FoodSearchResult> _boundedUniqueFoodSearchResults(
    Iterable<FoodSearchResult> results,
  ) {
    final seenIds = <String>{};
    return results
        .where(
          (result) =>
              result.food.id.trim().isNotEmpty &&
              result.food.name.trim().isNotEmpty &&
              seenIds.add(result.food.id),
        )
        .take(_maximumSearchResults)
        .toList(growable: false);
  }

  FoodSearchResult _foodSearchResultForFood(Food food) {
    final metadata = _foodSearchMetadataFor(food.id);
    return FoodSearchResult(
      food: food,
      match: metadata?.match ?? FoodSearchMatch.browse,
      isFavorite: metadata?.isFavorite ?? _favoriteFoodIds.contains(food.id),
      lastUsedAt: metadata?.lastUsedAt,
      useCount: metadata?.useCount ?? 0,
      lastAmount: metadata?.lastAmount,
    );
  }

  FoodSearchResult? _foodSearchMetadataFor(String foodId) {
    for (final result in [
      ...widget.foodSearchResults,
      ...widget.recentFoodSearchResults,
      ...widget.frequentFoodSearchResults,
    ]) {
      if (result.food.id == foodId) return result;
    }
    return null;
  }

  List<FoodSearchResult> get _favoriteFoodResults {
    final foodIds = widget.foods.map((food) => food.id).toSet();
    return _boundedUniqueFoodSearchResults([
      ...widget.foodSearchResults.where(
        (result) =>
            foodIds.contains(result.food.id) &&
            _favoriteFoodIds.contains(result.food.id),
      ),
      ...widget.foods
          .where((food) => _favoriteFoodIds.contains(food.id))
          .map(_foodSearchResultForFood),
    ]);
  }

  List<FoodSearchResult> get _recentFoodResults {
    final foodIds = widget.recentFoods.map((food) => food.id).toSet();
    return _boundedUniqueFoodSearchResults([
      ...widget.recentFoodSearchResults.where(
        (result) =>
            foodIds.contains(result.food.id) &&
            !_favoriteFoodIds.contains(result.food.id),
      ),
      ...widget.recentFoods
          .where((food) => !_favoriteFoodIds.contains(food.id))
          .map(_foodSearchResultForFood),
    ]);
  }

  List<FoodSearchResult> get _frequentFoodResults {
    final excludedFoodIds = {
      ..._favoriteFoodResults.map((result) => result.food.id),
      ..._recentFoodResults.map((result) => result.food.id),
    };
    return _boundedUniqueFoodSearchResults(
      widget.frequentFoodSearchResults.where(
        (result) =>
            !excludedFoodIds.contains(result.food.id) &&
            result.useCount >= 2 &&
            result.lastUsedAt != null &&
            _validLastUsedAmount(result) != null,
      ),
    );
  }

  bool get _isEmptyMealDraft =>
      widget.mealToEdit == null &&
      _selectedItems.isEmpty &&
      _text.text.trim().isEmpty &&
      _label.text.trim().isEmpty &&
      _slot == _initialSlot;

  List<RecentMealSuggestion> get _recentMealSuggestions {
    if (!_isEmptyMealDraft) return const [];
    return widget.recentMealSuggestions
        .where(_isUsableRecentMealSuggestion)
        .take(_maximumRecentMealSuggestions)
        .toList(growable: false);
  }

  bool _isUsableRecentMealSuggestion(RecentMealSuggestion suggestion) {
    if (suggestion.items.isEmpty ||
        suggestion.items.length > _maximumRecentMealSuggestionItems) {
      return false;
    }
    final label = suggestion.label;
    if (label != null &&
        (label.trim().isEmpty ||
            label.runes.length > 120 ||
            CatalogText.hasUnsafeText(label))) {
      return false;
    }
    final foodIds = <String>{};
    return suggestion.items.every((item) {
      final food = item.food;
      return isPlausibleMealEntryQuantity(item.grams) &&
          food.id.trim().isNotEmpty &&
          food.name.trim().isNotEmpty &&
          !CatalogText.hasUnsafeText(food.id) &&
          !CatalogText.hasUnsafeText(food.name) &&
          foodIds.add(food.id);
    });
  }

  void _applyRecentMealSuggestion(RecentMealSuggestion suggestion) {
    if (!_isEmptyMealDraft || !_isUsableRecentMealSuggestion(suggestion)) {
      return;
    }
    setState(() {
      for (final item in suggestion.items) {
        _addDraft(item.food, grams: item.grams);
      }
      final label = suggestion.label;
      if (label != null) _label.text = label.trim();
      final slot = suggestion.slot;
      if (slot != null) _slot = slot;
    });
  }

  bool get _hasPlausibleSelection {
    final items = _mealItemsForSave;
    return _selectedItems.isNotEmpty &&
        _selectedItems.every(
          (item) => isPlausibleMealEntryQuantity(item.grams),
        ) &&
        items.every((item) => isPlausibleMealEntryQuantity(item.grams));
  }

  bool _containsFood(String foodId) =>
      _selectedItems.any((item) => item.food.id == foodId);

  bool _containsDraft(String draftId) =>
      _selectedItems.any((item) => item.id == draftId);

  bool _hasDuplicateParsedFood(String foodId) =>
      _parsedSegments
          .expand((segment) => segment.candidates)
          .where((candidate) => candidate.food.id == foodId)
          .length >
      1;

  String _draftIdForParsedCandidate(
    _ParsedMealSegment segment,
    ParsedFoodCandidate candidate,
  ) => 'parsed-${segment.parseSession}-${segment.index}-${candidate.food.id}';

  String _candidateKeyForParsedCandidate(
    _ParsedMealSegment segment,
    ParsedFoodCandidate candidate,
  ) => _hasDuplicateParsedFood(candidate.food.id)
      ? 'parsed-${segment.index}-${candidate.food.id}'
      : candidate.food.id;

  /// Keeps visual element keys readable for ordinary single-item parses while
  /// retaining the session-scoped [draftId] as the actual selection identity.
  /// A preselected generic row can use the food ID, so a parsed duplicate
  /// falls back to the scoped ID rather than creating duplicate widget keys.
  String _displayIdForParsedCandidate(String draftId, String candidateKey) =>
      _selectedItems.any((item) => item.displayId == candidateKey)
      ? draftId
      : candidateKey;

  /// Keeps every direct food-selection route consistent with the grams-only
  /// meal model. A source serving can prefill only when it carries an explicit
  /// gram amount. Any incomplete, volume, or ambiguous source serving keeps
  /// the amount blank until a person enters grams or explicitly reuses their
  /// prior gram amount.
  void _addDirectlySelectedFood(
    Food food, {
    double? lastUsedAmount,
  }) {
    final requiresAmountConfirmation =
        _hasNonConvertibleSourceServingMetadata(food);
    _addDraft(
      food,
      lastUsedAmount: lastUsedAmount,
      requiresAmountConfirmation: requiresAmountConfirmation,
    );
  }

  bool _hasNonConvertibleSourceServingMetadata(Food food) =>
      food.servingPreset == null &&
      (food.servingSize != null || food.servingQuantity != null);

  String? _safeSourceServingLabel(Food food) {
    final label = food.servingSize;
    if (label == null ||
        label.runes.length > FoodServingSourceMetadata.maximumLabelRunes) {
      return null;
    }
    try {
      return CatalogText.requireDisplayText(
        label,
        field: 'sourceServingLabel',
        maximum: FoodServingSourceMetadata.maximumLabelRunes,
      );
    } on ArgumentError {
      return null;
    }
  }

  void _addSelectedFoodResult(FoodSearchResult result) {
    final lastUsedAmount = _validLastUsedAmount(result);
    setState(
      () => _addDirectlySelectedFood(
        result.food,
        lastUsedAmount: lastUsedAmount,
      ),
    );
  }

  Future<void> _scanBarcode() async {
    if (_saving) return;
    final food = await Navigator.of(context).push<Food>(
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(
          flow: BarcodeScannerFlow.mealLogging,
        ),
      ),
    );
    if (!mounted || food == null) return;
    final result = await _findFoodSearchResult(food);
    if (!mounted) return;
    setState(
      () => _addDirectlySelectedFood(
        food,
        lastUsedAmount: result == null ? null : _validLastUsedAmount(result),
      ),
    );
  }

  Future<void> _captureFoodPhoto() async {
    if (_saving) return;
    final items = await Navigator.of(context).push<List<MealItem>>(
      MaterialPageRoute(
        builder: (_) => PhotoCaptureScreen(
          foods: widget.foods,
          foodSearchResults: widget.foodSearchResults,
          favoriteFoodIds: widget.favoriteFoodIds,
          recentFoods: widget.recentFoods,
          recentFoodSearchResults: widget.recentFoodSearchResults,
          frequentFoodSearchResults: widget.frequentFoodSearchResults,
          recentMealSuggestions: widget.recentMealSuggestions,
        ),
      ),
    );
    if (!mounted || items == null) return;
    setState(() {
      for (final item in items) {
        if (item.hasUnconfirmedPhotoAmount) {
          _addDirectlySelectedFood(item.food);
        } else {
          _addDraft(item.food, grams: item.grams);
        }
      }
    });
  }

  Future<void> _openIngredientScan() async {
    if (_saving) return;
    final profile = ref.read(carePilotControllerProvider).asData?.value.profile;
    if (profile == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LiveLabelOcrScannerScreen(
          safetyEvaluator: (text, proof) {
            final assessment = const FoodSafetyScreening().assessLabelText(
              text,
              profile,
              liveOcrProof: proof,
            );
            return LiveLabelScanSafety(
              verdict: switch (assessment.verdict) {
                ShoppingVerdict.conflict => LiveLabelScanSafetyVerdict.conflict,
                ShoppingVerdict.noListedAllergens =>
                  LiveLabelScanSafetyVerdict.noListedAllergens,
                ShoppingVerdict.notConfigured =>
                  LiveLabelScanSafetyVerdict.notConfigured,
                ShoppingVerdict.unclear => LiveLabelScanSafetyVerdict.unclear,
              },
              matchedTerms: assessment.matchedTerms,
            );
          },
        ),
      ),
    );
  }

  Future<FoodSearchResult?> _findFoodSearchResult(Food food) async {
    try {
      return await ref
          .read(carePilotControllerProvider.notifier)
          .findFoodSearchResultById(food.id);
    } on Object {
      return null;
    }
  }

  void _addDraft(
    Food food, {
    double? grams,
    double? lastUsedAmount,
    bool requiresAmountConfirmation = false,
    String? draftId,
    String? displayId,
    String? mealItemId,
    int? parsedSession,
  }) {
    final id = draftId ?? food.id;
    if (_containsDraft(id) || (draftId == null && _containsFood(food.id))) {
      return;
    }
    final appliedLastUsedAmount = !requiresAmountConfirmation && grams == null
        ? lastUsedAmount
        : null;
    _selectedItems.add(
      _MealItemDraft(
        id: id,
        displayId: displayId ?? id,
        food: food,
        grams: requiresAmountConfirmation
            ? null
            : grams ?? appliedLastUsedAmount ?? _defaultQuantity(food),
        lastUsedAmount: requiresAmountConfirmation
            ? lastUsedAmount
            : appliedLastUsedAmount,
        requiresAmountConfirmation: requiresAmountConfirmation,
        mealItemId: mealItemId,
        parsedSession: parsedSession,
      ),
    );
  }

  void _discardParsedDrafts() {
    final parsedDrafts = _selectedItems
        .where((item) => item.parsedSession != null)
        .toList(growable: false);
    if (parsedDrafts.isEmpty) return;
    _selectedItems.removeWhere((item) => item.parsedSession != null);
    for (final draft in parsedDrafts) {
      draft.dispose();
    }
  }

  double? _validLastUsedAmount(FoodSearchResult result) {
    return _validFoodLastUsedAmount(result);
  }

  void _removeDraft(String draftId) {
    final index = _selectedItems.indexWhere((item) => item.id == draftId);
    if (index < 0) return;
    _selectedItems.removeAt(index).dispose();
  }

  /// Keeps separate parsed rows editable while persisting one deterministic
  /// total per food for a new entry. An existing meal retains its distinct
  /// rows so the repository can keep each retained historical snapshot.
  List<MealItem> get _mealItemsForSave {
    if (widget.mealToEdit != null) {
      return [
        for (final item in _selectedItems)
          MealItem(
            food: item.food,
            grams: item.grams,
            mealItemId: item.mealItemId,
          ),
      ];
    }
    final totalsByFoodId = <String, MealItem>{};
    for (final item in _selectedItems) {
      final existing = totalsByFoodId[item.food.id];
      totalsByFoodId[item.food.id] = MealItem(
        food: item.food,
        grams: (existing?.grams ?? 0) + item.grams,
      );
    }
    return totalsByFoodId.values.toList(growable: false);
  }

  double _defaultQuantity(Food food) {
    final serving = food.servingPreset?.quantity;
    return serving != null && isPlausibleMealEntryQuantity(serving)
        ? serving
        : 100;
  }

  String _formatAmount(double amount) {
    if (!amount.isFinite) return '—';
    return amount == amount.roundToDouble()
        ? amount.round().toString()
        : amount.toStringAsFixed(1);
  }

  Future<void> _toggleFavorite(Food food) async {
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .toggleFoodFavorite(food.id);
      if (!mounted) return;
      setState(() {
        if (!_favoriteFoodIds.add(food.id)) _favoriteFoodIds.remove(food.id);
      });
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.mealFavoriteSaveFailed),
          ),
        );
      }
    }
  }

  /// Personal names only select this immutable local food ID in future local
  /// searches. They deliberately do not edit the canonical food record or
  /// prefill/save a meal by themselves.
  Future<void> _manageFoodUserAliases(Food food) async {
    if (_saving) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FoodUserAliasesDialog(
        food: food,
        onChanged: _refreshLocalFoodSearchAfterAliasChange,
      ),
    );
  }

  void _refreshLocalFoodSearchAfterAliasChange() {
    if (!mounted) return;
    // An alias mutation rebuilds the local index. Do not leave an old result
    // or parsed candidate tappable after a name was removed, and do not make
    // people edit their query just to see a newly added local name. Existing
    // selected drafts remain deliberate choices and are left untouched.
    _parseRequest++;
    _parseSession++;
    setState(() {
      _parsing = false;
      _parsedSegments = const [];
    });
    _searchFoods(_text.text);
  }

  Future<void> _toggleSpeech() async {
    if (_speechStarting) return;
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() => _speechStarting = true);
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (mounted && (status == 'notListening' || status == 'done')) {
            setState(() => _listening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (!mounted) return;
      if (!available) {
        _showSpeechUnavailable();
        return;
      }
      setState(() {
        _speechStarting = false;
        _listening = true;
      });
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          _text.value = TextEditingValue(
            text: result.recognizedWords,
            selection: TextSelection.collapsed(
              offset: result.recognizedWords.length,
            ),
          );
          // [_text]'s listener applies the same invalidation and local-search
          // path as a keyboard edit, including for dictated text.
          if (result.finalResult) setState(() => _listening = false);
        },
        listenOptions: SpeechListenOptions(
          onDevice: true,
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
      );
    } on Object catch (_) {
      if (mounted) {
        setState(() {
          _speechStarting = false;
          _listening = false;
        });
        _showSpeechUnavailable();
      }
    } finally {
      if (_speechStarting) {
        _speechStarting = false;
        if (mounted) setState(() {});
      }
    }
  }

  void _showSpeechUnavailable() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.localSpeechRecognitionUnavailable,
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_saving || !_hasPlausibleSelection) return;
    FocusScope.of(context).unfocus();
    final items = _mealItemsForSave;
    final label = _label.text.trim().isEmpty ? null : _label.text.trim();
    final slot = _slot;
    final eatenAt = _eatenAt;
    final mealId = widget.mealToEdit?.id;

    setState(() => _saving = true);
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final saved = await saveMealEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewMealEntry(items),
        persist: (acknowledgement) => mealId == null
            ? controller.addMeal(
                items,
                label: label,
                slot: slot,
                eatenAt: eatenAt,
                acknowledgement: acknowledgement,
              )
            : controller.updateMeal(
                mealId,
                items: items,
                eatenAt: eatenAt,
                label: label,
                slot: slot,
                acknowledgement: acknowledgement,
              ),
        reviewScopeDescription: mealId == null
            ? null
            : AppLocalizations.of(context)!.mealEntryEditScopeDescription,
      );
      if (saved && mounted) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.mealSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  MealSlot _defaultSlot(DateTime time) => switch (time.hour) {
    < 11 => MealSlot.breakfast,
    < 15 => MealSlot.lunch,
    < 20 => MealSlot.dinner,
    _ => MealSlot.snacks,
  };

  String _recordedAtLabel(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    return '${material.formatMediumDate(_eatenAt)} · '
        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(_eatenAt))}';
  }

  Future<void> _pickEatenAt() async {
    if (_saving) return;
    final now = DateTime.now();
    final firstDate = DateTime(2000);
    final lastDate = DateTime(now.year, now.month, now.day);
    final initialDate = _eatenAt.isBefore(firstDate)
        ? firstDate
        : _eatenAt.isAfter(lastDate)
        ? lastDate
        : _eatenAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eatenAt),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (selected.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.mealRecordedAtFutureError,
          ),
        ),
      );
      return;
    }
    setState(() => _eatenAt = selected);
  }

  String _slotLabel(AppLocalizations l10n, MealSlot slot) => switch (slot) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snacks => l10n.mealSlotSnacks,
    MealSlot.other => l10n.mealSlotOther,
  };
}

final class _ParseLookupQuery {
  const _ParseLookupQuery({required this.sourceText, required this.normalized});

  final String sourceText;
  final String normalized;
}

final class _LocalParseCatalog {
  const _LocalParseCatalog({
    required this.foods,
    this.aliasesByFoodId = const {},
  });

  final List<Food> foods;
  final Map<String, Set<String>> aliasesByFoodId;
}

enum _MealCaptureAction { barcode, photo, ingredientScan }

final class _ParsedMealSegment {
  const _ParsedMealSegment({
    required this.parseSession,
    required this.index,
    required this.sourceText,
    required this.candidates,
  });

  final int parseSession;
  final int index;
  final String sourceText;
  final List<ParsedFoodCandidate> candidates;
}

/// A local-only product phrase derived from a meal description. Its private
/// constructor prevents the description from becoming an outbound query.
final class _IsolatedLocalFoodPhrase {
  const _IsolatedLocalFoodPhrase._(this.value);

  final String value;
}

const _onlineSafetyCategories = <String>{
  'alcohol',
  'caffeine',
  'grapefruit',
  'vitamin-k-rich',
};

class _MealItemDraft {
  _MealItemDraft({
    required this.id,
    required this.displayId,
    required this.food,
    required double? grams,
    this.lastUsedAmount,
    this.requiresAmountConfirmation = false,
    this.mealItemId,
    this.parsedSession,
  }) : quantity = TextEditingController(
         text: grams == null ? '' : _formatMealQuantity(grams),
       );

  final String id;
  final String displayId;
  final Food food;
  final double? lastUsedAmount;
  final bool requiresAmountConfirmation;
  final String? mealItemId;
  final int? parsedSession;
  final TextEditingController quantity;

  double get grams => double.tryParse(quantity.text.replaceAll(',', '.')) ?? 0;

  void dispose() => quantity.dispose();
}

String _formatMealQuantity(double amount) {
  if (!amount.isFinite) return '';
  return amount == amount.roundToDouble()
      ? amount.round().toString()
      : amount.toStringAsFixed(1);
}

double? _validFoodLastUsedAmount(FoodSearchResult result) {
  final amount = result.lastAmount;
  return result.lastUsedAt != null &&
          amount != null &&
          isPlausibleMealEntryQuantity(amount)
      ? amount
      : null;
}

/// Leaves the stable stored provenance untouched while presenting it locally.
String _localizedFoodSource(AppLocalizations l10n, Food food) =>
    food.source == FoodAllergenMetadata.reviewedOpenFoodFactsSource
    ? l10n.openFoodFactsTextSearchReviewedSource(
        l10n.openFoodFactsTextSearchSource,
      )
    : food.source;

class _FoodQuickChoices extends StatelessWidget {
  const _FoodQuickChoices({
    required this.results,
    required this.icon,
    required this.onSelected,
  });

  final List<FoodSearchResult> results;
  final IconData icon;
  final ValueChanged<FoodSearchResult> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: results
        .take(8)
        .map((result) {
          final food = result.food;
          // This is a prior confirmed diary amount, not a source-backed
          // serving. Tapping the chip still creates only an editable draft.
          final lastAmount = _validFoodLastUsedAmount(result);
          return ActionChip(
            key: Key('meal-food-quick-choice-${food.id}'),
            avatar: Icon(icon, size: 18),
            label: Text(
              lastAmount == null
                  ? localizedFoodName(context, food)
                  : AppLocalizations.of(context)!.mealQuickChoiceLastAmount(
                      localizedFoodName(context, food),
                      _formatMealQuantity(lastAmount),
                    ),
            ),
            onPressed: () => onSelected(result),
          );
        })
        .toList(growable: false),
  );
}

/// Keeps personal search names visibly separate from verified food facts.
/// The dialog holds on to [Food.id], rather than any current search text, so
/// a delayed interaction cannot attach a name to another food.
class _FoodUserAliasesDialog extends ConsumerStatefulWidget {
  const _FoodUserAliasesDialog({required this.food, required this.onChanged});

  final Food food;
  final VoidCallback onChanged;

  @override
  ConsumerState<_FoodUserAliasesDialog> createState() =>
      _FoodUserAliasesDialogState();
}

class _FoodUserAliasesDialogState
    extends ConsumerState<_FoodUserAliasesDialog> {
  static const _maximumAliases = 8;

  final _alias = TextEditingController();
  List<String> _aliases = const [];
  var _loading = true;
  var _saving = false;
  var _loadFailed = false;
  String? _inputError;
  var _loadRequest = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAliases());
  }

  @override
  void dispose() {
    _loadRequest++;
    _alias.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final food = widget.food;
    final aliases = _usableAliases(_aliases);
    final atLimit = aliases.length >= _maximumAliases;
    return PopScope(
      key: const Key('meal-personal-names-pop-scope'),
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          l10n.mealPersonalNamesTitle(localizedFoodName(context, food)),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mealPersonalNamesCanonicalFood(
                    localizedFoodName(context, food),
                  ),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.mealPersonalNamesSource(
                    _localizedFoodSource(l10n, food),
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.mealPersonalNamesHelp,
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('meal-personal-name-input'),
                  controller: _alias,
                  enabled: !_loading && !_saving && !atLimit,
                  maxLength: CatalogText.maximumSearchCharacters,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_inputError != null && mounted) {
                      setState(() => _inputError = null);
                    }
                  },
                  onSubmitted: (_) => _addAlias(),
                  decoration: InputDecoration(
                    labelText: l10n.mealPersonalNamesInputLabel,
                    hintText: l10n.mealPersonalNamesInputHint,
                    errorText: _inputError,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('meal-personal-name-add'),
                    onPressed: _loading || _saving || atLimit
                        ? null
                        : _addAlias,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.mealPersonalNamesAdd),
                  ),
                ),
                if (atLimit)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l10n.mealPersonalNamesLimitReached(_maximumAliases),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 8),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  )
                else if (_loadFailed)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.mealPersonalNamesLoadFailed,
                        key: const Key('meal-personal-names-load-failed'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const Key('meal-personal-names-retry'),
                          onPressed: _saving ? null : _loadAliases,
                          child: Text(l10n.mealPersonalNamesRetry),
                        ),
                      ),
                    ],
                  )
                else if (aliases.isEmpty)
                  Text(
                    l10n.mealPersonalNamesEmpty,
                    key: const Key('meal-personal-names-empty'),
                    style: const TextStyle(fontSize: 12),
                  )
                else
                  ...aliases.indexed.map(
                    (entry) => ListTile(
                      key: Key('meal-personal-name-${entry.$1}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.$2),
                      trailing: IconButton(
                        key: Key('meal-personal-name-delete-${entry.$1}'),
                        tooltip: l10n.mealPersonalNamesRemoveTooltip(entry.$2),
                        onPressed: _saving
                            ? null
                            : () => _deleteAlias(entry.$2),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const Key('meal-personal-names-close'),
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAliases() async {
    final request = ++_loadRequest;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final aliases = await ref
          .read(carePilotControllerProvider.notifier)
          .listFoodUserAliases(widget.food.id);
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _aliases = _usableAliases(aliases);
        _loading = false;
      });
    } on Object {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _addAlias() async {
    if (_loading || _saving) return;
    final l10n = AppLocalizations.of(context)!;
    final alias = _alias.text.trim();
    if (!_isValidAlias(alias)) {
      setState(() => _inputError = l10n.mealPersonalNamesInvalid);
      return;
    }
    if (_usableAliases(_aliases).length >= _maximumAliases) return;
    setState(() {
      _saving = true;
      _inputError = null;
    });
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .addFoodUserAlias(widget.food.id, alias);
      if (!mounted) return;
      widget.onChanged();
      _alias.clear();
      await _loadAliases();
    } on Object {
      if (mounted) {
        setState(() => _inputError = l10n.mealPersonalNamesSaveFailed);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAlias(String alias) async {
    if (_loading || _saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(carePilotControllerProvider.notifier)
          .deleteFoodUserAlias(widget.food.id, alias);
      if (!mounted) return;
      widget.onChanged();
      await _loadAliases();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.mealPersonalNamesDeleteFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _isValidAlias(String alias) {
    if (alias.isEmpty ||
        alias.length > CatalogText.maximumSearchCharacters ||
        CatalogText.hasUnsafeText(alias)) {
      return false;
    }
    final normalized = CatalogText.normalizeSearchTerm(alias);
    return normalized.runes.length >= 2 &&
        CatalogText.searchTokens(normalized).length <=
            CatalogText.maximumSearchTokens;
  }

  List<String> _usableAliases(Iterable<String> aliases) {
    final normalizedAliases = <String>{};
    final values = <String>[];
    for (final alias in aliases) {
      final display = alias.trim();
      if (!_isValidAlias(display)) continue;
      final normalized = CatalogText.normalizeSearchTerm(display);
      if (normalizedAliases.add(normalized)) values.add(display);
      if (values.length == _maximumAliases) break;
    }
    return values;
  }
}

class _RecentMealQuickChoices extends StatelessWidget {
  const _RecentMealQuickChoices({
    required this.suggestions,
    required this.onSelected,
    required this.slotLabel,
  });

  final List<RecentMealSuggestion> suggestions;
  final ValueChanged<RecentMealSuggestion> onSelected;
  final String Function(MealSlot slot) slotLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        for (var index = 0; index < suggestions.length; index++)
          Card(
            margin: const EdgeInsets.only(bottom: 4),
            child: ListTile(
              key: Key('meal-recent-complete-$index'),
              leading: const Icon(Icons.history),
              title: Text(_title(context, suggestions[index])),
              subtitle: Text(_details(l10n, suggestions[index])),
              trailing: const Icon(Icons.add),
              onTap: () => onSelected(suggestions[index]),
            ),
          ),
      ],
    );
  }

  String _title(BuildContext context, RecentMealSuggestion suggestion) {
    final label = suggestion.label;
    if (label != null) return label;
    final names = suggestion.items
        .take(2)
        .map((item) => localizedFoodName(context, item.food))
        .join(', ');
    return suggestion.items.length > 2 ? '$names …' : names;
  }

  String _details(AppLocalizations l10n, RecentMealSuggestion suggestion) {
    final itemCount = l10n.mealRecentCompleteMealDetails(
      suggestion.items.length,
    );
    final slot = suggestion.slot;
    return slot == null ? itemCount : '$itemCount · ${slotLabel(slot)}';
  }
}
