import 'package:carepilot/core/ai/ai_credential_service.dart';
import 'package:carepilot/core/ai/food_extraction_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = FoodExtractionService(AiCredentialService());

  test('accepts bounded structured candidates', () {
    final result = service.parseContent('''
      {"items":[{
        "name":"Linsen",
        "grams":180,
        "minimumGrams":150,
        "maximumGrams":220,
        "confidence":0.72,
        "question":"Wurde Öl verwendet?"
      }]}
    ''');

    expect(result, hasLength(1));
    expect(result.single.name, 'Linsen');
    expect(result.single.minimumGrams, 150);
    expect(result.single.maximumGrams, 220);
  });

  test('rejects impossible or overconfident wire values', () {
    expect(
      () => service.parseContent('''
        {"items":[{
          "name":"Unbekannt",
          "grams":200,
          "minimumGrams":250,
          "maximumGrams":300,
          "confidence":4
        }]}
      '''),
      throwsFormatException,
    );
  });
}
