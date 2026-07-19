import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/catalog/catalog_search_models.dart';
import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/food_serving_preset.dart';
import '../../../core/domain/meal_entry_safety_review.dart';
import '../../../core/domain/models.dart';
import '../../../l10n/app_localizations.dart';
import '../data/open_food_facts_product_metadata.dart';
import '../data/open_food_facts_text_search.dart';
import '../domain/food_text_parser.dart';
import '../domain/nutrition_label_parser.dart';
import 'food_display_name.dart';
import 'manual_food_dialog.dart';
import 'meal_entry_safety_confirmation.dart';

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
  static const _localSearchDebounce = Duration(milliseconds: 200);
  static final _numericParseToken = RegExp(r'^\d+$');
  static final _parseTokenSeparator = RegExp(
    r'[^\p{L}\p{N}\p{M}]+',
    unicode: true,
  );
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

  final _text = TextEditingController();
  final _foodSearch = TextEditingController();
  final _label = TextEditingController();
  final _speech = SpeechToText();
  Timer? _localSearchDebounceTimer;
  Timer? _onlineSearchCooldownTimer;
  final List<_MealItemDraft> _selectedItems = [];
  List<ParsedFoodCandidate> _parsed = const [];
  String? _unmatchedParseOnlineQuery;
  List<FoodSearchResult> _searchResults = const [];
  List<OpenFoodFactsTextSearchCandidate> _onlineSearchResults = const [];
  var _saving = false;
  var _listening = false;
  var _speechStarting = false;
  var _parsing = false;
  var _parseRequest = 0;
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
  late MealSlot _slot;
  late MealSlot _initialSlot;
  late Set<String> _favoriteFoodIds;

  @override
  void initState() {
    super.initState();
    _favoriteFoodIds = {...widget.favoriteFoodIds};
    _initialSlot = _defaultSlot(DateTime.now());
    _slot = _initialSlot;
    for (final item in widget.initialItems) {
      _addDraft(item.food, grams: item.grams);
    }
    final initialFood = widget.initialFood;
    if (initialFood != null) {
      final initialResult = widget.initialFoodSearchResult;
      final lastUsedAmount = initialResult?.food.id == initialFood.id
          ? _validLastUsedAmount(initialResult!)
          : null;
      if (lastUsedAmount == null) {
        _addDraft(initialFood, grams: 100);
      } else {
        _addDraft(initialFood, lastUsedAmount: lastUsedAmount);
      }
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
    _text.dispose();
    _foodSearch.dispose();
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
        title: Text(l10n.mealAddTitle),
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
                    decoration: InputDecoration(
                      labelText: l10n.mealDescriptionLabel,
                      hintText: l10n.mealDescriptionHint,
                      suffixIcon: IconButton(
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
                    ),
                    textInputAction: TextInputAction.done,
                    onChanged: _onDescriptionChanged,
                    onSubmitted: (_) => _parse(),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('meal-parse'),
                    onPressed: _parsing ? null : _parse,
                    icon: const Icon(Icons.text_snippet_outlined),
                    label: Text(
                      _parsing ? l10n.mealParseSearching : l10n.mealParseAction,
                    ),
                  ),
                  if (_parsing)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(),
                    ),
                  if (_parsed.isNotEmpty) ...[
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
                    ..._parsed.map(
                      (candidate) => _buildParsedCandidate(l10n, candidate),
                    ),
                  ],
                  if (_unmatchedParseOnlineQuery case final onlineQuery?) ...[
                    const SizedBox(height: 8),
                    _buildUnmatchedParseOnlineSearch(l10n, onlineQuery),
                  ],
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text(l10n.mealStructuredSeparator),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                  ),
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
                  if (_isEmptyMealDraft && recentMealSuggestions.isNotEmpty) ...[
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
                  Semantics(
                    label: l10n.mealLocalSearchSemantics,
                    textField: true,
                    child: TextField(
                      key: const Key('meal-food-search'),
                      controller: _foodSearch,
                      maxLength: 120,
                      textInputAction: TextInputAction.search,
                      onChanged: _searchFoods,
                      decoration: InputDecoration(
                        labelText: l10n.mealLocalSearchLabel,
                        hintText: l10n.mealLocalSearchHint,
                        helperText: l10n.mealLocalSearchHelper,
                        prefixIcon: const Icon(Icons.search),
                      ),
                    ),
                  ),
                  _buildSearchResults(context),
                  _buildOnlineSearch(context),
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
                  const SizedBox(height: 12),
                  Text(
                    l10n.mealSaveExplanation,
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
            child: Text(l10n.mealConfirm),
          ),
        ],
      ),
    );
  }

  Widget _buildParsedCandidate(
    AppLocalizations l10n,
    ParsedFoodCandidate candidate,
  ) {
    final selected = _containsFood(candidate.food.id);
    return CheckboxListTile(
      key: Key('meal-parsed-candidate-${candidate.food.id}'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: selected,
      title: Text(localizedFoodName(context, candidate.food)),
      subtitle: Text(
        candidate.requiresAmountConfirmation
            ? l10n.mealParsedSafetyNotice
            : l10n.mealParsedCandidateDetails(
                _formatAmount(candidate.grams),
                (candidate.confidence * 100).round(),
              ),
      ),
      onChanged: (add) => setState(() {
        if (add ?? false) {
          _addDraft(
            candidate.food,
            grams: candidate.grams,
            requiresAmountConfirmation: candidate.requiresAmountConfirmation,
          );
        } else {
          _removeDraft(candidate.food.id);
        }
      }),
    );
  }

  Widget _buildSelectedItem(AppLocalizations l10n, _MealItemDraft item) {
    final servingPreset = item.food.servingPreset;
    return Card(
      key: Key('meal-selected-food-${item.food.id}'),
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
                    key: Key('meal-item-quantity-${item.food.id}'),
                    controller: item.quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.mealAmountGramsMilliliters,
                      helperText: item.requiresAmountConfirmation
                          ? l10n.mealParsedSafetyNotice
                          : item.lastUsedAmount == null
                          ? null
                          : l10n.mealLastUsedAmountHint(
                              _formatAmount(item.lastUsedAmount!),
                            ),
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('meal-item-favorite-${item.food.id}'),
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
                  key: Key('meal-item-remove-${item.food.id}'),
                  tooltip: l10n.mealRemoveFoodTooltip(
                    localizedFoodName(context, item.food),
                  ),
                  onPressed: () => setState(() => _removeDraft(item.food.id)),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (servingPreset != null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ActionChip(
                    key: Key('meal-serving-preset-${item.food.id}'),
                    label: Text(l10n.mealServingPreset(servingPreset.label)),
                    onPressed: () => setState(
                      () => item.quantity.text = _formatAmount(
                        servingPreset.quantity,
                      ),
                    ),
                  ),
                  if (servingPreset.quantity != 100)
                    ActionChip(
                      key: Key('meal-standard-amount-${item.food.id}'),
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
    final query = _foodSearch.text.trim();
    if (query.runes.length < 2) {
      return Text(
        l10n.mealSearchMinimum,
        key: Key('meal-search-minimum'),
        style: const TextStyle(fontSize: 12),
      );
    }
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (_searchFailed) {
      return Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          l10n.mealSearchUnavailable,
          style: const TextStyle(fontSize: 12),
        ),
      );
    }
    if (_searchResults.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          l10n.mealSearchEmpty,
          key: Key('meal-search-empty'),
          style: const TextStyle(fontSize: 12),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        children: _searchResults
            .map((result) {
              final food = result.food;
              return ListTile(
                key: Key('meal-food-result-${food.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(localizedFoodName(context, food)),
                subtitle: Text(food.source),
                trailing: Icon(
                  _containsFood(food.id)
                      ? Icons.check_circle_outline
                      : Icons.add_circle_outline,
                ),
                onTap: () => _addSelectedFoodResult(result),
              );
            })
            .toList(growable: false),
      ),
    );
  }

  Widget _buildOnlineSearch(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rawQuery = _foodSearch.text;
    final query = rawQuery.trim();
    final queryLength = query.runes.length;
    if (queryLength < 2) return const SizedBox.shrink();
    final hasUnsafeOnlineQuery = CatalogText.hasUnsafeText(rawQuery);

    final canSubmit =
        queryLength <= 80 &&
        !hasUnsafeOnlineQuery &&
        _canStartOnlineSearch;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: 4),
          Text(
            l10n.mealOnlineSearchHeading,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            key: const Key('meal-online-food-search'),
            onPressed: canSubmit ? _searchOpenFoodFactsExplicitly : null,
            icon: const Icon(Icons.public_outlined),
            label: Text(l10n.mealOnlineSearchAction),
          ),
          Text(l10n.mealOnlineSearchHelper, style: TextStyle(fontSize: 12)),
          if (queryLength > 80)
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                l10n.mealOnlineSearchMaximumLength,
                style: TextStyle(fontSize: 12),
              ),
            ),
          if (hasUnsafeOnlineQuery)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.mealOnlineSearchInvalidQuery,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          if (_onlineSearching)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (_onlineLookupInFlight && !_onlineSearching)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                l10n.mealOnlineSearchStillRunning,
                style: TextStyle(fontSize: 12),
              ),
            ),
          if (_onlineSearchFailed)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                l10n.externalCatalogSearchUnavailable,
                style: TextStyle(fontSize: 12),
              ),
            ),
          if (_onlineSearchRetryAfter case final retryAfter?)
            Padding(
              padding: EdgeInsets.only(top: 8),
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
            ),
          if (_onlineSearchFinished && _onlineSearchResults.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                l10n.mealOnlineSearchNoResults,
                key: Key('meal-online-search-empty'),
                style: TextStyle(fontSize: 12),
              ),
            ),
          if (_onlineSearchResults.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.mealOnlineSearchTemporaryResults,
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 4),
            ..._onlineSearchResults.map(
              (candidate) => _buildOnlineCandidate(l10n, candidate),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnmatchedParseOnlineSearch(
    AppLocalizations l10n,
    String query,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        l10n.mealParseOnlineSearchHelper(query),
        style: const TextStyle(fontSize: 12),
      ),
      const SizedBox(height: 4),
      OutlinedButton.icon(
        key: const Key('meal-parse-online-food-search'),
        onPressed: _canStartOnlineSearch
            ? () => _searchUnmatchedParseOnline(query)
            : null,
        icon: const Icon(Icons.public_outlined),
        label: Text(l10n.mealOnlineSearchAction),
      ),
    ],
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
    l10n.openFoodFactsTextSearchRegionDisclosure,
    l10n.openFoodFactsTextSearchUncertaintyNote,
    l10n.openFoodFactsTextSearchLookupRationale,
  ];

  Future<void> _parse() async {
    if (_parsing) return;
    final l10n = AppLocalizations.of(context)!;
    final description = _text.text;
    final request = ++_parseRequest;
    if (CatalogText.hasUnsafeText(description)) {
      setState(() {
        _parsing = false;
        _parsed = const [];
        _unmatchedParseOnlineQuery = null;
      });
      _showParseMessage(l10n.mealUnsafeText);
      return;
    }

    setState(() {
      _parsing = true;
      _parsed = const [];
      _unmatchedParseOnlineQuery = null;
    });
    try {
      final localCatalog = await _localFoodsForParse(description);
      if (!mounted || request != _parseRequest) return;
      final parsed = _parsedCandidates(description, localCatalog);
      setState(() {
        _parsing = false;
        _parsed = parsed;
        _unmatchedParseOnlineQuery = parsed.isEmpty
            ? _unmatchedParseOnlineQueryFor(description)
            : null;
      });
      if (parsed.isEmpty) {
        _showParseMessage(l10n.mealParseNoMatch);
      }
    } on Object {
      if (!mounted || request != _parseRequest) return;
      setState(() {
        _parsing = false;
        _parsed = const [];
        _unmatchedParseOnlineQuery = null;
      });
      _showParseMessage(l10n.mealParseUnavailable);
    } finally {
      if (mounted && request == _parseRequest && _parsing) {
        setState(() => _parsing = false);
      }
    }
  }

  Future<_LocalParseCatalog> _localFoodsForParse(String description) async {
    if (widget.localFoodSearch == null &&
        widget.localFoodSearchResults == null) {
      return _LocalParseCatalog(foods: _boundedUniqueFoods(widget.foods));
    }

    final queries = _meaningfulParseQueries(description);
    if (queries.isEmpty) {
      return _LocalParseCatalog(foods: _boundedUniqueFoods(widget.foods));
    }

    // This callback is the on-device catalog index. It deliberately stays
    // separate from the explicit Open Food Facts action below.
    final resultGroups = await Future.wait(
      queries.map(_localFoodSearchResultsForParseQuery),
    );
    final boundedResultGroups = resultGroups
        .map(_boundedUniqueFoodSearchResults)
        .toList(growable: false);
    final aliasesByFoodId = <String, Set<String>>{};
    for (var index = 0; index < queries.length; index++) {
      for (final result in boundedResultGroups[index]) {
        if (result.match != FoodSearchMatch.exact) continue;
        aliasesByFoodId
            .putIfAbsent(result.food.id, () => <String>{})
            .add(queries[index].sourceText);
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
    return (await widget.localFoodSearch!(query.normalized))
        .map(_foodSearchResultForFood)
        .toList(growable: false);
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
        _ParseLookupQuery(
          sourceText: rawToken.trim(),
          normalized: normalized,
        ),
      );
      if (queries.length == _maximumParseLookupQueries) break;
    }
    return queries;
  }

  /// A free-text note can contain sensitive context. Offer an online lookup
  /// only when parsing leaves one standalone, display-safe food term. The user
  /// must still tap the button and complete the existing consent flow.
  String? _unmatchedParseOnlineQueryFor(String description) {
    final queries = _meaningfulParseQueries(description);
    if (queries.length != 1) return null;
    try {
      return OpenFoodFactsTextSearch.normalizeQuery(queries.single.sourceText);
    } on FormatException {
      return null;
    }
  }

  List<ParsedFoodCandidate> _parsedCandidates(
    String description,
    _LocalParseCatalog localCatalog,
  ) {
    final seenFoodIds = <String>{};
    return const FoodTextParser()
        .parse(
          description,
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

  void _onDescriptionChanged(String _) {
    _parseRequest++;
    setState(() {
      _parsing = false;
      _parsed = const [];
      _unmatchedParseOnlineQuery = null;
    });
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
    _onlineSearchRequest++;
    _localSearchDebounceTimer?.cancel();
    if (query.runes.length < 2) {
      setState(() {
        _searching = false;
        _searchFailed = false;
        _searchResults = const [];
        _onlineSearching = false;
        _onlineSearchFailed = false;
        _onlineSearchFinished = false;
        _onlineSearchResults = const [];
      });
      return;
    }

    setState(() {
      _searching = true;
      _searchFailed = false;
      _searchResults = const [];
      _onlineSearching = false;
      _onlineSearchFailed = false;
      _onlineSearchFinished = false;
      _onlineSearchResults = const [];
    });
    _localSearchDebounceTimer = Timer(_localSearchDebounce, () {
      unawaited(_runLocalFoodSearch(query, request));
    });
  }

  Future<void> _runLocalFoodSearch(String query, int request) async {
    try {
      final results = await _localFoodSearchResults(query);
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searching = false;
        _searchResults = _boundedUniqueFoodSearchResults(results);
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

  Future<void> _searchUnmatchedParseOnline(String rawQuery) async {
    String query;
    try {
      query = OpenFoodFactsTextSearch.normalizeQuery(rawQuery);
    } on FormatException {
      return;
    }
    if (!_canStartOnlineSearch) return;

    _foodSearch.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _searchFoods(query);
    if (mounted) setState(() => _unmatchedParseOnlineQuery = null);
    await _searchOpenFoodFactsExplicitly(rawQuery: query);
  }

  Future<void> _searchOpenFoodFactsExplicitly({String? rawQuery}) async {
    final queryText = rawQuery ?? _foodSearch.text;
    String query;
    try {
      query = OpenFoodFactsTextSearch.normalizeQuery(queryText);
    } on FormatException {
      return;
    }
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
        candidates = await controller.searchOnlineFoods(query);
      } on ExternalCatalogConsentRequired catch (error) {
        if (error.provider != ExternalCatalogProvider.openFoodFactsTextSearch ||
            !await _requestOpenFoodFactsConsent()) {
          return;
        }
        if (!mounted || request != _onlineSearchRequest) return;
        await controller.setOpenFoodFactsTextSearchEnabled(true);
        if (!mounted || request != _onlineSearchRequest) return;
        candidates = await controller.searchOnlineFoods(query);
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
          if (request == _onlineSearchRequest) _onlineSearching = false;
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
        builder: (_) => ManualFoodDialog.reviewedOpenFoodFacts(
          initialBarcode: barcode,
          initialDraft: _draftFromOnlineCandidate(candidate, barcode: barcode),
          source: OpenFoodFactsTextSearchCandidate.reviewedFoodSource,
          confidence: DataConfidence.community,
          disclosure: disclosure,
          productMetadata: candidate.productMetadata,
        ),
      );
      if (food != null && mounted) {
        setState(() => _addDraft(food));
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

  bool get _hasPlausibleSelection =>
      _selectedItems.isNotEmpty &&
      _selectedItems.every((item) => isPlausibleMealEntryQuantity(item.grams));

  bool _containsFood(String foodId) =>
      _selectedItems.any((item) => item.food.id == foodId);

  void _addSelectedFoodResult(FoodSearchResult result) {
    final lastUsedAmount = _validLastUsedAmount(result);
    setState(() => _addDraft(result.food, lastUsedAmount: lastUsedAmount));
  }

  void _addDraft(
    Food food, {
    double? grams,
    double? lastUsedAmount,
    bool requiresAmountConfirmation = false,
  }) {
    if (_containsFood(food.id)) return;
    final appliedLastUsedAmount = !requiresAmountConfirmation && grams == null
        ? lastUsedAmount
        : null;
    _selectedItems.add(
      _MealItemDraft(
        food: food,
        grams: requiresAmountConfirmation
            ? null
            : grams ?? appliedLastUsedAmount ?? _defaultQuantity(food),
        lastUsedAmount: appliedLastUsedAmount,
        requiresAmountConfirmation: requiresAmountConfirmation,
      ),
    );
  }

  double? _validLastUsedAmount(FoodSearchResult result) {
    final amount = result.lastAmount;
    return result.lastUsedAt != null &&
            amount != null &&
            isPlausibleMealEntryQuantity(amount)
        ? amount
        : null;
  }

  void _removeDraft(String foodId) {
    final index = _selectedItems.indexWhere((item) => item.food.id == foodId);
    if (index < 0) return;
    _selectedItems.removeAt(index).dispose();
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
    final items = _selectedItems
        .map((item) => MealItem(food: item.food, grams: item.grams))
        .toList(growable: false);

    setState(() => _saving = true);
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final saved = await saveMealEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewMealEntry(items),
        persist: (acknowledgement) => controller.addMeal(
          items,
          label: _label.text.trim().isEmpty ? null : _label.text.trim(),
          slot: _slot,
          acknowledgement: acknowledgement,
        ),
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

  String _slotLabel(AppLocalizations l10n, MealSlot slot) => switch (slot) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snacks => l10n.mealSlotSnacks,
    MealSlot.other => l10n.mealSlotOther,
  };
}

final class _ParseLookupQuery {
  const _ParseLookupQuery({
    required this.sourceText,
    required this.normalized,
  });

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

const _onlineSafetyCategories = <String>{
  'alcohol',
  'caffeine',
  'grapefruit',
  'vitamin-k-rich',
};

class _MealItemDraft {
  _MealItemDraft({
    required this.food,
    required double? grams,
    this.lastUsedAmount,
    this.requiresAmountConfirmation = false,
  }) : quantity = TextEditingController(
         text: grams == null ? '' : _formatMealQuantity(grams),
       );

  final Food food;
  final double? lastUsedAmount;
  final bool requiresAmountConfirmation;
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
          return ActionChip(
            avatar: Icon(icon, size: 18),
            label: Text(localizedFoodName(context, food)),
            onPressed: () => onSelected(result),
          );
        })
        .toList(growable: false),
  );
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
