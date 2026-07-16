import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../../core/domain/models.dart';
import '../../../core/storage/carepilot_repository.dart';

class OpenFoodFactsCatalog {
  OpenFoodFactsCatalog(this._repository, {http.Client? client, Uuid? uuid})
    : _client = client ?? http.Client(),
      _uuid = uuid ?? const Uuid();

  final CarePilotRepository _repository;
  final http.Client _client;
  final Uuid _uuid;

  Future<Food?> lookup(String barcode) async {
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) {
      throw const FormatException('Ungültiger Barcode');
    }
    final cached = await _repository.findFoodByBarcode(barcode);
    if (cached != null) return cached;
    final enabled =
        await _repository.getSetting('open_food_facts_enabled') == 'true';
    if (!enabled) return null;

    final uri = Uri.https(
      'world.openfoodfacts.org',
      '/api/v3/product/$barcode.json',
      {
        'fields':
            'code,product_name_de,product_name,nutriments,nutrition_data_per,ingredients_text',
      },
    );
    final response = await _client.get(
      uri,
      headers: const {'User-Agent': 'CarePilot/0.1 (local-first mobile app)'},
    );
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw StateError('Open Food Facts antwortete mit ${response.statusCode}');
    }
    final document = jsonDecode(response.body) as Map<String, Object?>;
    final product = document['product'] as Map<String, Object?>?;
    if (product == null) return null;
    final nutrients =
        product['nutriments'] as Map<String, Object?>? ?? const {};
    double nutrient(String key) => (nutrients[key] as num?)?.toDouble() ?? 0;
    final name =
        (product['product_name_de'] as String?)?.trim().isNotEmpty == true
        ? product['product_name_de']! as String
        : (product['product_name'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;
    final food = Food(
      id: _uuid.v7(),
      name: name,
      barcode: barcode,
      energyKcal: nutrient('energy-kcal_100g'),
      proteinG: nutrient('proteins_100g'),
      carbsG: nutrient('carbohydrates_100g'),
      fatG: nutrient('fat_100g'),
      fiberG: nutrient('fiber_100g'),
      confidence: DataConfidence.community,
      source: 'Open Food Facts API v3',
    );
    await _repository.saveFood(food);
    await _repository.audit('network', 'open_food_facts_lookup', {
      'barcode_length': barcode.length,
    });
    return food;
  }

  void close() => _client.close();
}
