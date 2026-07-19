import 'dart:convert';

import 'package:carepilot/features/medication/data/rxnorm_identity_lookup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'uses exact or normalized identity lookup before an opt-in approximate fallback',
    () async {
      final client = _RoutingClient((request) {
        switch (request.url.path) {
          case '/REST/rxcui.json':
            return _jsonResponse({
              'idGroup': {
                'rxnormId': ['617314'],
              },
            });
          case '/REST/rxcui/617314/properties.json':
            return _jsonResponse({
              'properties': {
                'rxcui': '617314',
                'name': 'sertraline 50 MG Oral Tablet',
              },
            });
          case '/REST/approximateTerm.json':
            return _jsonResponse({
              'approximateGroup': {
                'candidate': [
                  {
                    'rxcui': '36567',
                    'name': 'sertraline hydrochloride',
                    'source': 'RXNORM',
                  },
                ],
              },
            });
        }
        throw StateError('Unexpected request ${request.url}');
      });
      final lookup = RxNormIdentityLookup(client: client);
      var gateCalls = 0;

      Future<void> countGate() async {
        gateCalls++;
      }

      final exactOnly = await lookup.searchIdentity(
        'Sertraline',
        beforeRequest: countGate,
      );

      expect(exactOnly, hasLength(1));
      expect(exactOnly.single.rxcui, '617314');
      expect(exactOnly.single.displayName, 'sertraline 50 MG Oral Tablet');
      expect(exactOnly.single.matchKind, RxNormMatchKind.exactOrNormalized);
      expect(exactOnly.single.requiresManualReview, isTrue);
      expect(client.requests.map((request) => request.url.path), [
        '/REST/rxcui.json',
        '/REST/rxcui/617314/properties.json',
      ]);
      expect(gateCalls, 2);
      expect(client.requests.first.url.queryParameters, {
        'name': 'Sertraline',
        'allsrc': '0',
        'search': '2',
      });
      expect(client.requests.first, isA<http.AbortableRequest>());
      expect(client.requests.first.headers['Accept'], 'application/json');
      expect(
        client.requests.first.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(client.requests.first.headers.containsKey('Cookie'), isFalse);

      client.requests.clear();
      gateCalls = 0;
      final withApproximate = await lookup.searchIdentity(
        'Sertraline',
        includeApproximateCandidates: true,
        beforeRequest: countGate,
      );

      expect(withApproximate, hasLength(2));
      expect(withApproximate.last.rxcui, '36567');
      expect(withApproximate.last.matchKind, RxNormMatchKind.approximate);
      expect(withApproximate.last.requiresManualReview, isTrue);
      expect(client.requests.last.url.path, '/REST/approximateTerm.json');
      expect(client.requests.last.url.queryParameters, {
        'term': 'Sertraline',
        'maxEntries': '5',
        'option': '1',
      });
      expect(gateCalls, 3);
    },
  );

  test(
    'does not send an unsafe query and rejects unsafe external identity text',
    () async {
      final client = _RoutingClient((_) => _jsonResponse({}));
      final lookup = RxNormIdentityLookup(client: client);

      await expectLater(
        lookup.searchIdentity('sertraline\u202e'),
        throwsFormatException,
      );
      expect(client.requests, isEmpty);

      expect(
        () => RxNormIdentityLookup.parseExactProperties({
          'properties': {'rxcui': '617314', 'name': 'sertraline\u200b'},
        }, expectedRxcui: '617314'),
        throwsFormatException,
      );
    },
  );

  test(
    'pure approximate lookup sends only the explicitly requested close-name query',
    () async {
      final client = _RoutingClient((request) {
        if (request.url.path != '/REST/approximateTerm.json') {
          throw StateError('Unexpected request ${request.url}');
        }
        return _jsonResponse({
          'approximateGroup': {
            'candidate': [
              {
                'rxcui': '36567',
                'name': 'sertraline hydrochloride',
                'source': 'RXNORM',
              },
            ],
          },
        });
      });
      final lookup = RxNormIdentityLookup(client: client);
      var gateCalls = 0;

      final candidates = await lookup.searchApproximateIdentity(
        'sertralne',
        beforeRequest: () async {
          gateCalls++;
        },
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.matchKind, RxNormMatchKind.approximate);
      expect(client.requests.map((request) => request.url.path), [
        '/REST/approximateTerm.json',
      ]);
      expect(client.requests.single.url.queryParameters, {
        'term': 'sertralne',
        'maxEntries': '5',
        'option': '1',
      });
      expect(gateCalls, 1);
    },
  );

  test(
    'whole-search deadline prevents further property and approximate requests',
    () async {
      final startedAt = DateTime.utc(2026, 7, 18, 12);
      var now = startedAt;
      final client = _RoutingClient((request) {
        switch (request.url.path) {
          case '/REST/rxcui.json':
            return _jsonResponse({
              'idGroup': {
                'rxnormId': ['617314', '36567'],
              },
            });
          case '/REST/rxcui/617314/properties.json':
            now = startedAt.add(const Duration(seconds: 20));
            return _jsonResponse({
              'properties': {
                'rxcui': '617314',
                'name': 'sertraline 50 MG Oral Tablet',
              },
            });
        }
        throw StateError(
          'No request may start after the whole-search deadline.',
        );
      });
      final lookup = RxNormIdentityLookup(
        client: client,
        wholeSearchTimeout: const Duration(seconds: 20),
        now: () => now,
      );

      final candidates = await lookup.searchIdentity(
        'Sertraline',
        includeApproximateCandidates: true,
      );

      expect(candidates.map((candidate) => candidate.rxcui), ['617314']);
      expect(client.requests.map((request) => request.url.path), [
        '/REST/rxcui.json',
        '/REST/rxcui/617314/properties.json',
      ]);
    },
  );

  test(
    'rejects malformed identifiers and never exposes non-RxNorm approximate results',
    () {
      expect(
        () => RxNormIdentityLookup.parseExactOrNormalizedIds({
          'idGroup': {
            'rxnormId': ['not-an-id'],
          },
        }),
        throwsFormatException,
      );
      expect(
        RxNormIdentityLookup.parseApproximateCandidates({
          'approximateGroup': {
            'candidate': [
              {'rxcui': '617314', 'name': 'sertraline', 'source': 'UNLICENSED'},
            ],
          },
        }),
        isEmpty,
      );
      expect(
        () => RxNormIdentityLookup.parseApproximateCandidates({
          'approximateGroup': {
            'candidate': [
              {
                'rxcui': '617314',
                'name': 'sertraline\u202e',
                'source': 'RXNORM',
              },
            ],
          },
        }),
        throwsFormatException,
      );
    },
  );
}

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
