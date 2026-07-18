import 'dart:convert';
import 'dart:typed_data';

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

  static const _responseLimit = 1024 * 1024;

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
            'code,product_name_de,product_name,nutriments,allergens_tags,ingredients_analysis_tags,traces_tags,categories_tags,serving_size,serving_quantity,nutriscore_grade',
      },
    );
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['User-Agent'] = 'CarePilot/0.1 (local-first mobile app)';
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw StateError('Open Food Facts antwortete mit ${response.statusCode}');
    }
    if ((response.contentLength ?? 0) > _responseLimit) {
      throw StateError('Open Food Facts Antwort ist zu groß');
    }
    final body = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 10),
    )) {
      if (body.length + chunk.length > _responseLimit) {
        throw StateError('Open Food Facts Antwort ist zu groß');
      }
      body.add(chunk);
    }
    final decoded = jsonDecode(utf8.decode(body.takeBytes()));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Ungültige Open Food Facts Antwort');
    }
    final document = decoded;
    final product = document['product'] as Map<String, Object?>?;
    if (product == null) return null;
    final returnedCode = product['code']?.toString();
    if (returnedCode != null && returnedCode != barcode) {
      throw const FormatException(
        'Open Food Facts Barcode stimmt nicht überein',
      );
    }
    final nutrients =
        product['nutriments'] as Map<String, Object?>? ?? const {};
    double nutrient(String key, double maximum) {
      final value = (nutrients[key] as num?)?.toDouble() ?? 0;
      if (!value.isFinite || value < 0 || value > maximum) {
        throw FormatException('Unplausibler Nährwert: $key');
      }
      return value;
    }

    final name =
        (product['product_name_de'] as String?)?.trim().isNotEmpty == true
        ? product['product_name_de']! as String
        : (product['product_name'] as String?)?.trim();
    if (name == null || name.isEmpty || name.length > 200) return null;
    List<String> tags(String key) {
      final raw = product[key];
      if (raw is! List || raw.length > 100) return const [];
      return raw
          .whereType<String>()
          .map((value) => value.trim().toLowerCase())
          .where((value) => value.isNotEmpty && value.length <= 120)
          .toSet()
          .toList(growable: false);
    }

    String? boundedString(String key, int maximum) {
      final value = product[key];
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty || trimmed.length > maximum ? null : trimmed;
    }

    final servingQuantity = (product['serving_quantity'] as num?)?.toDouble();
    if (servingQuantity != null &&
        (!servingQuantity.isFinite ||
            servingQuantity <= 0 ||
            servingQuantity > 10000)) {
      throw const FormatException('Unplausible Portionsgröße');
    }
    final nutriScore = boundedString('nutriscore_grade', 1)?.toLowerCase();
    if (nutriScore != null && !RegExp(r'^[a-e]$').hasMatch(nutriScore)) {
      throw const FormatException('Ungültiger Nutri-Score');
    }
    final food = Food(
      id: _uuid.v7(),
      name: name,
      barcode: barcode,
      energyKcal: nutrient('energy-kcal_100g', 1000),
      proteinG: nutrient('proteins_100g', 100),
      carbsG: nutrient('carbohydrates_100g', 100),
      fatG: nutrient('fat_100g', 100),
      fiberG: nutrient('fiber_100g', 100),
      confidence: DataConfidence.community,
      source: 'Open Food Facts API v3',
      allergenTags: tags('allergens_tags'),
      traceTags: tags('traces_tags'),
      ingredientAnalysisTags: tags('ingredients_analysis_tags'),
      safetyCategories: _safetyCategories(tags('categories_tags')),
      allergenDataAvailable:
          product.containsKey('allergens_tags') ||
          product.containsKey('traces_tags'),
      servingSize: boundedString('serving_size', 80),
      servingQuantity: servingQuantity,
      nutriScoreGrade: nutriScore,
    );
    await _repository.saveFood(food);
    await _repository.audit('network', 'open_food_facts_lookup', {
      'barcode_length': barcode.length,
    });
    return food;
  }

  void close() => _client.close();
}

List<String> _safetyCategories(List<String> productCategories) {
  final categories = <String>{};
  for (final category in productCategories) {
    if (category.contains('alcohol')) categories.add('alcohol');
    if (category.contains('grapefruit')) categories.add('grapefruit');
    if (category.contains('caffeine') || category.contains('coffee')) {
      categories.add('caffeine');
    }
    if (category.contains('vitamin-k') || category.contains('vitamin_k')) {
      categories.add('vitamin-k-rich');
    }
  }
  return categories.toList(growable: false);
}
