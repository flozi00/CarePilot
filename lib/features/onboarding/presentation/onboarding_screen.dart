import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/energy_needs_calculator.dart';
import '../../../core/domain/food_safety_screening.dart';
import '../../../core/domain/food_safety_vocabulary.dart';
import '../../../core/domain/models.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({this.initialProfile, super.key});

  final UserProfile? initialProfile;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _foodSafetyScreening = FoodSafetyScreening();

  final _formKey = GlobalKey<FormState>();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _allergies = TextEditingController();
  final _calorieTarget = TextEditingController(text: '2100');
  final _trainingCalorieTarget = TextEditingController();
  final _restCalorieTarget = TextEditingController();
  final _macroProtein = TextEditingController();
  final _macroCarbs = TextEditingController();
  final _macroFat = TextEditingController();
  var _goal = 'Wohlbefinden';
  var _diet = 'Mischkost';
  var _activity = 'moderat';
  var _caloriesVisible = false;
  var _accepted = false;
  var _saving = false;
  final _safetyFlags = <String>{};
  final _selectedFoodAlerts = <String>{};

  @override
  void initState() {
    super.initState();
    final profile = widget.initialProfile;
    if (profile == null) return;
    _height.text = profile.heightCm?.toString() ?? '';
    _weight.text = profile.weightKg?.toString() ?? '';
    _calorieTarget.text = profile.calorieTarget.toString();
    _trainingCalorieTarget.text =
        profile.trainingCalorieTarget?.toString() ?? '';
    _restCalorieTarget.text = profile.restCalorieTarget?.toString() ?? '';
    _macroProtein.text = profile.macroSplit?.proteinPercent.toString() ?? '';
    _macroCarbs.text = profile.macroSplit?.carbsPercent.toString() ?? '';
    _macroFat.text = profile.macroSplit?.fatPercent.toString() ?? '';
    _goal = profile.goal;
    _diet = profile.diet;
    _activity = profile.activityLevel;
    _caloriesVisible = profile.caloriesVisible;
    _accepted = true;
    _safetyFlags.addAll(profile.safetyFlags.map(_conditionKey));
    final customTerms = <String>[];
    for (final value in profile.allergies) {
      final profileKeys = _foodSafetyScreening.profileKeysForSelection(value);
      if (profileKeys.isEmpty) {
        customTerms.add(value);
      } else {
        _selectedFoodAlerts.addAll(profileKeys);
      }
    }
    _allergies.text = customTerms.join(', ');
  }

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    _allergies.dispose();
    _calorieTarget.dispose();
    _trainingCalorieTarget.dispose();
    _restCalorieTarget.dispose();
    _macroProtein.dispose();
    _macroCarbs.dispose();
    _macroFat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 4),
                Image.asset(
                  'assets/branding/images/onboarding_hero.png',
                  height: 112,
                  semanticLabel: 'Capi',
                  filterQuality: FilterQuality.high,
                ),
                const SizedBox(height: 12),
                Text(
                  'Dein privater Selfcare-Copilot',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Capi speichert deine Angaben verschlüsselt auf diesem Gerät. Es gibt kein Capi-Konto und keine automatische Cloud-Synchronisierung.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                Card(
                  color: Theme.of(context).colorScheme.tertiaryContainer,
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onTertiaryContainer,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Wichtige Abgrenzung',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Capi dient nur der persönlichen Self-Care-Organisation. Die App bietet keine Gesundheitsversorgung oder medizinische Beratung.',
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onTertiaryContainer,
                              ),
                              onPressed: _showSafetyDetails,
                              child: const Text('Self-Care-Grenzen lesen'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _goal,
                        decoration: const InputDecoration(
                          labelText: 'Dein Hauptziel',
                        ),
                        items: const [
                          'Wohlbefinden',
                          'Gewicht halten',
                          'Gewicht reduzieren',
                          'Muskelaufbau',
                          'Ausdauer',
                        ].map(_item).toList(),
                        onChanged: (value) => setState(() => _goal = value!),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _diet,
                        decoration: const InputDecoration(
                          labelText: 'Ernährungsform',
                        ),
                        items: const [
                          'Mischkost',
                          'Vegetarisch',
                          'Vegan',
                          'Glutenfrei / Zöliakie',
                          'Laktosefrei',
                          'Tyraminarm',
                          'Vitamin-K-konstant',
                          'Andere',
                        ].map(_item).toList(),
                        onChanged: (value) => setState(() => _diet = value!),
                      ),
                      const SizedBox(height: 12),
                      ExpansionTile(
                        key: const Key('onboarding-personalization'),
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 8),
                        title: const Text('Weitere Personalisierung'),
                        subtitle: const Text(
                          'Optional: Aktivität, Größe und Gewicht',
                        ),
                        children: [
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _activity,
                            decoration: const InputDecoration(
                              labelText: 'Alltagsaktivität',
                            ),
                            items: const [
                              'niedrig',
                              'moderat',
                              'hoch',
                            ].map(_item).toList(),
                            onChanged: (value) =>
                                setState(() => _activity = value!),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _numberField(
                                  _height,
                                  'Größe (cm)',
                                  100,
                                  250,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _numberField(
                                  _weight,
                                  'Gewicht (kg)',
                                  30,
                                  350,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Scan-Alarme für Zutaten',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Wähle aus, bei welchen Zutaten der Live-Scan rot warnen soll. Ernährungsform und Sicherheitsmerkmale können passende Alarme automatisch aktivieren.',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: FoodSafetyAllergenGroup.values
                            .map((group) {
                              final key = group.profileKey;
                              final required = _isFoodAlertRequired(key);
                              return FilterChip(
                                label: Text(_foodAlertLabel(group)),
                                selected:
                                    required ||
                                    _selectedFoodAlerts.contains(key),
                                onSelected: required
                                    ? null
                                    : (selected) => setState(() {
                                        selected
                                            ? _selectedFoodAlerts.add(key)
                                            : _selectedFoodAlerts.remove(key);
                                      }),
                              );
                            })
                            .toList(growable: false),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _allergies,
                        maxLength: 500,
                        validator: _customFoodAlertError,
                        decoration: const InputDecoration(
                          labelText: 'Weitere Wörter/Synonyme (optional)',
                          hintText: 'z. B. Histamin, histamine, Erdmandel',
                          helperMaxLines: 3,
                          helperText:
                              'Kommagetrennt und mehrsprachig möglich. Diese Wörter warnen nur, wenn sie tatsächlich auf dem Etikett stehen; ihr Fehlen beweist z. B. keine Histamin-Verträglichkeit.',
                        ),
                      ),
                      const SizedBox(height: 8),
                      ExpansionTile(
                        key: const Key('onboarding-advanced-options'),
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 8),
                        title: const Text('Weitere Optionen'),
                        subtitle: const Text(
                          'Optional: Sicherheitsmerkmale und Kalorienmodus',
                        ),
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: _conditionProfiles.entries
                                .map(
                                  (entry) => FilterChip(
                                    label: Text(entry.value),
                                    selected: _safetyFlags.contains(entry.key),
                                    onSelected: (selected) => setState(() {
                                      selected
                                          ? _safetyFlags.add(entry.key)
                                          : _safetyFlags.remove(entry.key);
                                    }),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Kalorien anzeigen'),
                            subtitle: const Text(
                              'Standardmäßig verwendet Capi sensible Zielbereiche ohne Kalorienfokus.',
                            ),
                            value: _caloriesVisible,
                            onChanged: (value) =>
                                setState(() => _caloriesVisible = value),
                          ),
                          if (_caloriesVisible) ...[
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _calorieTarget,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText:
                                    'Eigener Energie-Zielwert (kcal/Tag)',
                                helperText:
                                    'Capi berechnet ohne zusätzliche medizinische Angaben keinen vermeintlich exakten Zielwert.',
                              ),
                              validator: (value) {
                                if (!_caloriesVisible) return null;
                                final parsed = double.tryParse(
                                  (value ?? '').replaceAll(',', '.'),
                                );
                                return parsed == null ||
                                        !parsed.isFinite ||
                                        parsed < 1200 ||
                                        parsed > 6000
                                    ? 'Bitte einen Wert zwischen 1200 und 6000 eingeben'
                                    : null;
                              },
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: _openEnergyCalculator,
                                icon: const Icon(Icons.calculate_outlined),
                                label: const Text(
                                  'Energiebedarf grob berechnen',
                                ),
                              ),
                            ),
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: const Text(
                                'Tagesvarianten und Makroorientierung',
                              ),
                              subtitle: const Text(
                                'Optional und editierbar. Leere Tagesvarianten verwenden dein Basisziel.',
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Column(
                                    children: [
                                      _optionalEnergyField(
                                        _trainingCalorieTarget,
                                        'Trainingstag (kcal/Tag)',
                                      ),
                                      const SizedBox(height: 8),
                                      _optionalEnergyField(
                                        _restCalorieTarget,
                                        'Ruhetag (kcal/Tag)',
                                      ),
                                      const SizedBox(height: 12),
                                      const Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Makroverteilung in Prozent (optional)',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Wenn du Werte einträgst, müssen alle drei zusammen genau 100 % ergeben. Das ist eine Rechenhilfe, keine Ernährungsvorgabe.',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _macroField(
                                              _macroProtein,
                                              'Protein %',
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _macroField(
                                              _macroCarbs,
                                              'Kohlenhydrate %',
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _macroField(
                                              _macroFat,
                                              'Fett %',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _accepted,
                        onChanged: (value) =>
                            setState(() => _accepted = value ?? false),
                        title: const Text(
                          'Ich bin mindestens 18 Jahre alt und verstehe die Wellness-, Sicherheits- und Notfallgrenzen.',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: !_accepted || _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.lock),
                        label: Text(
                          widget.initialProfile == null
                              ? 'Lokales Profil anlegen'
                              : 'Änderungen lokal speichern',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static DropdownMenuItem<String> _item(String value) =>
      DropdownMenuItem(value: value, child: Text(value));

  String _conditionKey(String value) => switch (value) {
    'Schwangerschaft' => 'pregnancy',
    'Nierenerkrankung' => 'renal-impairment',
    'Lebererkrankung' => 'hepatic-impairment',
    'Gerinnungshemmer' => 'anticoagulant-use',
    _ => value,
  };

  bool _isFoodAlertRequired(String profileKey) {
    if (_foodSafetyScreening
        .profileKeysForSelection(_diet)
        .contains(profileKey)) {
      return true;
    }
    return _safetyFlags.any(
      (flag) => _foodSafetyScreening
          .profileKeysForSelection(flag)
          .contains(profileKey),
    );
  }

  String _foodAlertLabel(FoodSafetyAllergenGroup group) => switch (group) {
    FoodSafetyAllergenGroup.gluten => 'Glutenhaltiges Getreide',
    FoodSafetyAllergenGroup.crustaceans => 'Krebstiere',
    FoodSafetyAllergenGroup.eggs => 'Ei',
    FoodSafetyAllergenGroup.fish => 'Fisch',
    FoodSafetyAllergenGroup.peanuts => 'Erdnuss',
    FoodSafetyAllergenGroup.soy => 'Soja',
    FoodSafetyAllergenGroup.milk => 'Milch/Laktose',
    FoodSafetyAllergenGroup.nuts => 'Schalenfrüchte/Nüsse',
    FoodSafetyAllergenGroup.celery => 'Sellerie',
    FoodSafetyAllergenGroup.mustard => 'Senf',
    FoodSafetyAllergenGroup.sesame => 'Sesam',
    FoodSafetyAllergenGroup.sulphites => 'Sulfite/Schwefeldioxid',
    FoodSafetyAllergenGroup.lupin => 'Lupine',
    FoodSafetyAllergenGroup.molluscs => 'Weichtiere',
  };

  List<String> _customFoodAlerts() => _allergies.text
      .split(RegExp(r'[,;\n]'))
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList(growable: false);

  String? _customFoodAlertError(String? _) {
    final terms = _customFoodAlerts();
    if (terms.length > FoodSafetyVocabulary.maxCustomTerms) {
      return 'Höchstens ${FoodSafetyVocabulary.maxCustomTerms} weitere Wörter eintragen';
    }
    if (terms.any((term) => !FoodSafetyVocabulary.canUseCustomTerm(term))) {
      return 'Jeder Eintrag braucht 3–80 Zeichen und höchstens 5 Wörter';
    }
    return null;
  }

  List<String> _savedFoodAlerts() {
    final values = <String>[
      for (final group in FoodSafetyAllergenGroup.values)
        if (_selectedFoodAlerts.contains(group.profileKey)) group.profileKey,
      ..._customFoodAlerts(),
    ];
    final seen = <String>{};
    return values
        .where((value) => seen.add(value.toLowerCase()))
        .toList(growable: false);
  }

  TextFormField _numberField(
    TextEditingController controller,
    String label,
    double minimum,
    double maximum,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      if (value == null || value.isEmpty) return null;
      final parsed = double.tryParse(value.replaceAll(',', '.'));
      return parsed == null ||
              !parsed.isFinite ||
              parsed < minimum ||
              parsed > maximum
          ? 'Bitte prüfen'
          : null;
    },
  );

  TextFormField _optionalEnergyField(
    TextEditingController controller,
    String label,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      if (value == null || value.trim().isEmpty) return null;
      final parsed = double.tryParse(value.replaceAll(',', '.'));
      return parsed == null ||
              !parsed.isFinite ||
              parsed < 1200 ||
              parsed > 6000
          ? 'Bitte 1200 bis 6000 eingeben'
          : null;
    },
  );

  TextFormField _macroField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        validator: (_) => _macroValidationError(),
      );

  String? _macroValidationError() {
    final raw = [_macroProtein.text, _macroCarbs.text, _macroFat.text];
    if (raw.every((value) => value.trim().isEmpty)) return null;
    final values = raw
        .map((value) => double.tryParse(value.replaceAll(',', '.')))
        .toList(growable: false);
    if (values.any((value) => value == null)) {
      return 'Alle drei Werte eintragen oder leer lassen';
    }
    try {
      MacroSplit(
        proteinPercent: values[0]!,
        carbsPercent: values[1]!,
        fatPercent: values[2]!,
      );
      return null;
    } on ArgumentError {
      return 'Je 5–80 %, zusammen genau 100 %';
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      double? parse(TextEditingController controller) =>
          double.tryParse(controller.text.replaceAll(',', '.'));
      final hasMacro = [
        _macroProtein.text,
        _macroCarbs.text,
        _macroFat.text,
      ].any((value) => value.trim().isNotEmpty);
      await ref
          .read(carePilotControllerProvider.notifier)
          .saveProfile(
            UserProfile(
              id: widget.initialProfile?.id ?? const Uuid().v7(),
              goal: _goal,
              diet: _diet,
              activityLevel: _activity,
              caloriesVisible: _caloriesVisible,
              completed: true,
              heightCm: parse(_height),
              weightKg: parse(_weight),
              calorieTarget: parse(_calorieTarget) ?? 2100,
              proteinTarget: widget.initialProfile?.proteinTarget ?? 80,
              fiberTarget: widget.initialProfile?.fiberTarget ?? 30,
              trainingCalorieTarget: parse(_trainingCalorieTarget),
              restCalorieTarget: parse(_restCalorieTarget),
              macroSplit: hasMacro
                  ? MacroSplit(
                      proteinPercent: parse(_macroProtein)!,
                      carbsPercent: parse(_macroCarbs)!,
                      fatPercent: parse(_macroFat)!,
                    )
                  : null,
              allergies: _savedFoodAlerts(),
              safetyFlags: _safetyFlags.toList(),
            ),
          );
      if (mounted && widget.initialProfile != null) Navigator.pop(context);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokales Profil konnte nicht gespeichert werden.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSafetyDetails() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Wichtige Self-Care-Grenzen'),
      content: const SingleChildScrollView(
        child: Text(
          'Capi dient nur der persönlichen Self-Care-Organisation. Die App bietet keine Gesundheitsversorgung oder medizinische Beratung und ist weder Medizinprodukt noch Notfalldienst. Nutze sie nicht für medizinische Entscheidungen oder Änderungen daran.\n\n'
          'Angaben, Erinnerungen, Berechnungen und Übersichten können unvollständig, veraltet oder falsch sein. Ändere Medikamente, Supplemente, Behandlungen oder Dosierungen niemals aufgrund von Capi. Wende dich bei medizinischen Fragen an entsprechend qualifiziertes Fachpersonal.\n\n'
          'Bei einem möglichen Notfall kontaktiere sofort den örtlichen Rettungsdienst (z. B. 112 in der EU) und warte nicht auf die App.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Verstanden'),
        ),
      ],
    ),
  );

  Future<void> _openEnergyCalculator() async {
    final height = double.tryParse(_height.text.replaceAll(',', '.'));
    final weight = double.tryParse(_weight.text.replaceAll(',', '.'));
    if (height == null || weight == null) {
      _showEnergyError('Bitte zuerst Größe und Gewicht eintragen.');
      return;
    }
    final target = await showDialog<double>(
      context: context,
      builder: (_) => _EnergyTargetDialog(
        heightCm: height,
        weightKg: weight,
        activityLevel: _activity,
        goal: _goal,
      ),
    );
    if (target != null && mounted) {
      setState(() {
        _calorieTarget.text = target.round().toString();
      });
    }
  }

  void _showEnergyError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _EnergyTargetDialog extends StatefulWidget {
  const _EnergyTargetDialog({
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.goal,
  });

  final double heightCm;
  final double weightKg;
  final String activityLevel;
  final String goal;

  @override
  State<_EnergyTargetDialog> createState() => _EnergyTargetDialogState();
}

class _EnergyTargetDialogState extends State<_EnergyTargetDialog> {
  final _age = TextEditingController();
  EnergyNeeds? _needs;
  String? _error;

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = _needs == null
        ? null
        : const EnergyNeedsCalculator().suggestedTarget(
            _needs!,
            goal: widget.goal,
          );
    return AlertDialog(
      scrollable: true,
      title: const Text('Energiebedarf grob schätzen'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Mifflin-St Jeor ist eine grobe Rechenhilfe, keine medizinische Empfehlung. Der Wert bleibt nach dem Übernehmen vollständig editierbar.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _age,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Alter in Jahren'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Die veröffentlichte Formel nutzt zwei feste Konstanten und bildet nicht jeden Körper ab. Capi zeigt deshalb die ganze Schätzspanne und fragt dein Geschlecht weder ab noch speichert es.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _calculate,
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Schätzung anzeigen'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_needs != null) ...[
              const SizedBox(height: 12),
              Text(
                'Grundumsatz: ${_needs!.minimumBmrKcal.round()}–${_needs!.maximumBmrKcal.round()} kcal/Tag',
              ),
              Text(
                'Erhaltung grob: ${_needs!.minimumTdeeKcal.round()}–${_needs!.maximumTdeeKcal.round()} kcal/Tag',
              ),
              Text(
                'Editierbarer Startwert aus der Mitte der Spanne: ${target!.round()} kcal/Tag',
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: target == null
              ? null
              : () => Navigator.pop(context, target),
          child: const Text('Als editierbaren Wert übernehmen'),
        ),
      ],
    );
  }

  void _calculate() {
    final age = int.tryParse(_age.text);
    if (age == null) {
      setState(
        () => _error = 'Bitte ein Alter zwischen 18 und 120 Jahren eingeben.',
      );
      return;
    }
    try {
      setState(() {
        _needs = const EnergyNeedsCalculator().calculate(
          weightKg: widget.weightKg,
          heightCm: widget.heightCm,
          ageYears: age,
          activityLevel: widget.activityLevel,
        );
        _error = null;
      });
    } on ArgumentError {
      setState(
        () => _error = 'Bitte ein Alter zwischen 18 und 120 Jahren eingeben.',
      );
    }
  }
}

const _conditionProfiles = <String, String>{
  'pregnancy': 'Schwangerschaft',
  'breastfeeding': 'Stillzeit',
  'renal-impairment': 'Nierenfunktion eingeschränkt',
  'hepatic-impairment': 'Leberfunktion eingeschränkt',
  'anticoagulant-use': 'Gerinnungshemmende Behandlung',
  'celiac-disease': 'Zöliakie',
  'diabetes': 'Diabetes',
  'hypertension': 'Bluthochdruck',
  'long-qt': 'Long-QT-Syndrom',
  'g6pd-deficiency': 'G6PD-Mangel',
  'gout': 'Gicht',
  'epilepsy': 'Epilepsie',
};
