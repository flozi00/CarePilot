import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'ai_credential_service.dart';

class AiFoodEstimate {
  const AiFoodEstimate({
    required this.name,
    required this.grams,
    required this.minimumGrams,
    required this.maximumGrams,
    required this.confidence,
    this.question,
  });

  final String name;
  final double grams;
  final double minimumGrams;
  final double maximumGrams;
  final double confidence;
  final String? question;
}

class FoodExtractionService {
  FoodExtractionService(this._credentials, {http.Client? client})
    : _client = client ?? http.Client();

  static const maximumImageBytes = 8 * 1024 * 1024;
  static const _maximumResponseBytes = 512 * 1024;

  final AiCredentialService _credentials;
  final http.Client _client;

  Future<List<AiFoodEstimate>> extract({
    required Uri endpoint,
    required String model,
    required Uint8List jpegBytes,
    String recognizedText = '',
  }) async {
    _validateEndpoint(endpoint);
    if (model.trim().isEmpty || model.length > 200) {
      throw const FormatException('Ungültiger Modellname');
    }
    if (jpegBytes.isEmpty || jpegBytes.length > maximumImageBytes) {
      throw const FormatException('Das Bild ist zu groß oder leer');
    }
    final key = await _credentials.read();
    if (key == null || key.isEmpty) {
      throw StateError('Kein API-Schlüssel hinterlegt');
    }
    final ocr = recognizedText.trim().length > 4000
        ? recognizedText.trim().substring(0, 4000)
        : recognizedText.trim();
    final request = http.Request('POST', endpoint)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $key',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      })
      ..body = jsonEncode({
        'model': model.trim(),
        'temperature': 0,
        'response_format': {'type': 'json_object'},
        'messages': [
          {
            'role': 'system',
            'content':
                'Return JSON only. Identify visible foods and conservative portion ranges. Do not give medical advice or infer hidden ingredients. Schema: {"items":[{"name":"string","grams":number,"minimumGrams":number,"maximumGrams":number,"confidence":0..1,"question":"optional string"}]}. At most 12 items.',
          },
          {
            'role': 'user',
            'content': [
              {
                'type': 'text',
                'text':
                    'Create editable candidates only. OCR text, which may be wrong: ${ocr.isEmpty ? "(none)" : ocr}',
              },
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:image/jpeg;base64,${base64Encode(jpegBytes)}',
                },
              },
            ],
          },
        ],
      });
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 45));
    if (response.isRedirect ||
        response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw StateError('KI-Endpunkt antwortete mit ${response.statusCode}');
    }
    if ((response.contentLength ?? 0) > _maximumResponseBytes) {
      throw StateError('KI-Antwort ist zu groß');
    }
    final body = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 45),
    )) {
      if (body.length + chunk.length > _maximumResponseBytes) {
        throw StateError('KI-Antwort ist zu groß');
      }
      body.add(chunk);
    }
    final envelope = jsonDecode(utf8.decode(body.takeBytes()));
    if (envelope is! Map<String, Object?>) {
      throw const FormatException('Ungültige KI-Antwort');
    }
    final choices = envelope['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const FormatException('KI-Antwort enthält keine Kandidaten');
    }
    final first = Map<String, Object?>.from(choices.first as Map);
    final message = first['message'];
    if (message is! Map) {
      throw const FormatException('KI-Antwort enthält keinen Inhalt');
    }
    final content = Map<String, Object?>.from(message)['content'];
    if (content is! String || content.length > _maximumResponseBytes) {
      throw const FormatException('Ungültiger KI-Inhalt');
    }
    return parseContent(content);
  }

  List<AiFoodEstimate> parseContent(String content) {
    var normalized = content.trim();
    if (normalized.startsWith('```')) {
      normalized = normalized
          .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '');
    }
    final document = jsonDecode(normalized);
    if (document is! Map<String, Object?> || document['items'] is! List) {
      throw const FormatException('KI-Kandidaten haben ein ungültiges Format');
    }
    final rawItems = document['items']! as List;
    if (rawItems.length > 12) {
      throw const FormatException('Zu viele KI-Kandidaten');
    }
    return rawItems
        .map((raw) {
          if (raw is! Map) {
            throw const FormatException('Ungültiger KI-Kandidat');
          }
          final item = Map<String, Object?>.from(raw);
          final name = (item['name'] as String?)?.trim() ?? '';
          final grams = (item['grams'] as num?)?.toDouble();
          final minimum = (item['minimumGrams'] as num?)?.toDouble() ?? grams;
          final maximum = (item['maximumGrams'] as num?)?.toDouble() ?? grams;
          final confidence = (item['confidence'] as num?)?.toDouble();
          final question = (item['question'] as String?)?.trim();
          if (name.isEmpty ||
              name.length > 120 ||
              grams == null ||
              minimum == null ||
              maximum == null ||
              confidence == null ||
              !grams.isFinite ||
              !minimum.isFinite ||
              !maximum.isFinite ||
              !confidence.isFinite ||
              minimum <= 0 ||
              grams < minimum ||
              maximum < grams ||
              maximum > 5000 ||
              confidence < 0 ||
              confidence > 1 ||
              (question?.length ?? 0) > 300) {
            throw const FormatException('Unplausibler KI-Kandidat');
          }
          return AiFoodEstimate(
            name: name,
            grams: grams,
            minimumGrams: minimum,
            maximumGrams: maximum,
            confidence: confidence,
            question: question?.isEmpty == true ? null : question,
          );
        })
        .toList(growable: false);
  }

  static void _validateEndpoint(Uri endpoint) {
    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.fragment.isNotEmpty ||
        endpoint.hasQuery) {
      throw const FormatException(
        'Der KI-Endpunkt muss eine HTTPS-URL ohne Zugangsdaten oder Query sein',
      );
    }
  }

  void close() => _client.close();
}
