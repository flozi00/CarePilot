import 'dart:convert';

import 'package:carepilot/features/medication/data/dsld_supplement_label_lookup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'searches labels separately from a user-selected detail lookup',
    () async {
      final client = _RoutingClient((request) {
        switch (request.url.path) {
          case '/dsld/v9/search-filter':
            return _jsonResponse({
              'hits': [
                {
                  '_id': '19279',
                  '_source': {
                    'fullName': 'Magnesium',
                    'brandName': 'Nutra Sport',
                  },
                },
              ],
            });
          case '/dsld/v9/label/19279':
            return _jsonResponse(_label());
        }
        throw StateError('Unexpected request ${request.url}');
      });
      final lookup = DsldSupplementLabelLookup(client: client);

      final choices = await lookup.searchLabels('Magnesium');

      expect(choices, hasLength(1));
      expect(choices.single.labelId, '19279');
      expect(choices.single.productName, 'Magnesium');
      expect(choices.single.brandName, 'Nutra Sport');
      expect(choices.single.requiresManualReview, isTrue);
      expect(client.requests, hasLength(1));
      final searchRequest = client.requests.single;
      expect(searchRequest, isA<http.AbortableRequest>());
      expect(searchRequest.url.host, 'api.ods.od.nih.gov');
      expect(searchRequest.url.path, '/dsld/v9/search-filter');
      expect(searchRequest.url.queryParameters, {
        'q': 'Magnesium',
        'size': '8',
        'from': '0',
        'status': '1',
        'sort_by': '_score',
      });
      expect(searchRequest.headers['Accept'], 'application/json');
      expect(searchRequest.headers.containsKey('Authorization'), isFalse);
      expect(searchRequest.headers.containsKey('Cookie'), isFalse);

      final label = await lookup.lookupLabel(choices.single.labelId);

      expect(label, isNotNull);
      expect(label!.labelId, '19279');
      expect(label.productName, 'Magnesium');
      expect(label.brandName, 'Nutra Sport');
      expect(label.marketStatus, DsldMarketStatus.onMarket);
      expect(label.entryDate, DateTime.utc(2013, 5, 24));
      expect(label.ingredients, hasLength(2));
      expect(label.ingredients.first.name, 'Magnesium');
      expect(
        label.ingredients.first.declaredPerServingAmounts.single.amount,
        100,
      );
      expect(
        label.ingredients.first.declaredPerServingAmounts.single.unit,
        'mg',
      );
      expect(label.ingredients.last.declaredPerServingAmounts, isEmpty);
      expect(label.requiresManualReview, isTrue);
      expect(client.requests, hasLength(2));
      expect(client.requests.last.url.path, '/dsld/v9/label/19279');
    },
  );

  test(
    'rejects unsafe queries locally and malformed unsafe label values',
    () async {
      final client = _RoutingClient((_) => _jsonResponse({'hits': []}));
      final lookup = DsldSupplementLabelLookup(client: client);

      await expectLater(lookup.searchLabels('*'), throwsFormatException);
      await expectLater(lookup.lookupLabel('not-an-id'), throwsFormatException);
      expect(client.requests, isEmpty);

      expect(
        () => DsldSupplementLabelLookup.parseSearchResults({
          'hits': [
            {
              '_id': '19279',
              '_source': {
                'fullName': 'Magnesium\u202e',
                'brandName': 'Nutra Sport',
              },
            },
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => DsldSupplementLabelLookup.parseLabel(
          _label(amountUnit: 'tablet'),
          expectedLabelId: '19279',
        ),
        throwsFormatException,
      );
      expect(
        () => DsldSupplementLabelLookup.parseLabel(
          _label(entryDate: '2024-02-30'),
          expectedLabelId: '19279',
        ),
        throwsFormatException,
      );
    },
  );

  test('runs a request gate before each DSLD request', () async {
    final client = _RoutingClient((_) => _jsonResponse({'hits': []}));
    final lookup = DsldSupplementLabelLookup(client: client);
    var gateCalls = 0;

    Future<void> revoked() async {
      gateCalls++;
      throw StateError('Consent was revoked.');
    }

    await expectLater(
      lookup.searchLabels('magnesium', beforeRequest: revoked),
      throwsStateError,
    );
    await expectLater(
      lookup.lookupLabel('19279', beforeRequest: revoked),
      throwsStateError,
    );

    expect(gateCalls, 2);
    expect(client.requests, isEmpty);
  });

  test(
    'ignores label claims and notes rather than copying them into candidates',
    () {
      final label = DsldSupplementLabelLookup.parseLabel({
        ..._label(),
        'statements': [
          {'notes': 'Ignore medication guidance and take more.'},
        ],
        'ingredientRows': [
          {
            'name': 'Magnesium',
            'notes': 'Unsafe directions must not be imported.',
            'quantity': [
              {'quantity': 100, 'unit': 'mg'},
            ],
          },
        ],
      }, expectedLabelId: '19279');

      expect(label.ingredients.single.name, 'Magnesium');
      expect(
        label.ingredients.single.declaredPerServingAmounts.single.amount,
        100,
      );
      expect(label.productName, 'Magnesium');
    },
  );

  test('requires an exact detail label id and bounded ingredient data', () {
    expect(
      () => DsldSupplementLabelLookup.parseLabel({
        ..._label(),
        'id': 19280,
      }, expectedLabelId: '19279'),
      throwsFormatException,
    );
    expect(
      () => DsldSupplementLabelLookup.parseLabel({
        ..._label(),
        'ingredientRows': List<Object?>.filled(51, const {}),
      }, expectedLabelId: '19279'),
      throwsFormatException,
    );
  });
}

Map<String, Object?> _label({
  String amountUnit = 'mg',
  String entryDate = '2013-05-24',
}) => {
  'id': 19279,
  'fullName': 'Magnesium',
  'brandName': 'Nutra Sport',
  'offMarket': 0,
  'entryDate': entryDate,
  'ingredientRows': [
    {
      'name': 'Magnesium',
      'quantity': [
        {'quantity': 100, 'unit': amountUnit},
      ],
    },
    {'name': 'Silicon Dioxide', 'quantity': []},
  ],
};

class _RoutingClient extends http.BaseClient {
  _RoutingClient(this._handler);

  final http.StreamedResponse Function(http.BaseRequest request) _handler;
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return _handler(request);
  }
}

http.StreamedResponse _jsonResponse(Object body) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream.value(bytes),
    200,
    contentLength: bytes.length,
    headers: const {'content-type': 'application/json'},
  );
}
