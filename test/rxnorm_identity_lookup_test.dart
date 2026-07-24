import 'package:carepilot/features/medication/data/rxnorm_identity_lookup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses display-safe exact and approximate identity candidates', () {
    final exact = RxNormIdentityParser.parseExactProperties({
      'properties': {'rxcui': '617314', 'name': 'sertraline 50 MG Oral Tablet'},
    }, expectedRxcui: '617314');
    expect(exact, isNotNull);
    final exactCandidate = exact!;
    expect(exactCandidate.rxcui, '617314');
    expect(exactCandidate.displayName, 'sertraline 50 MG Oral Tablet');
    expect(exactCandidate.matchKind, RxNormMatchKind.exactOrNormalized);
    expect(exactCandidate.requiresManualReview, isTrue);

    final approximate = RxNormIdentityParser.parseApproximateCandidates({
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
    expect(approximate, hasLength(1));
    expect(approximate.single.rxcui, '36567');
    expect(approximate.single.matchKind, RxNormMatchKind.approximate);
    expect(approximate.single.requiresManualReview, isTrue);
  });

  test('accepts only an exact active RxNorm NDC product match', () {
    final candidate = RxNormIdentityParser.parseNdcStatus({
      'ndcStatus': {
        'ndc11': '00071015723',
        'status': 'ACTIVE',
        'active': 'YES',
        'rxnormNdc': 'YES',
        'rxcui': '617320',
        'conceptName': 'atorvastatin 40 MG Oral Tablet [Lipitor]',
        'conceptStatus': 'ACTIVE',
      },
    }, expectedNdc11: '00071015723');

    expect(candidate?.ndc11, '00071015723');
    expect(candidate?.rxcui, '617320');
    expect(candidate?.productName, 'atorvastatin 40 MG Oral Tablet [Lipitor]');
    expect(candidate?.requiresManualReview, isTrue);
    expect(
      RxNormIdentityParser.parseNdcStatus({
        'ndcStatus': {'status': 'UNKNOWN'},
      }, expectedNdc11: '00071015723'),
      isNull,
    );
  });

  test('rejects a mismatched or non-RxNorm active NDC response', () {
    expect(
      () => RxNormIdentityParser.parseNdcStatus({
        'ndcStatus': {
          'ndc11': '00071015724',
          'status': 'ACTIVE',
          'active': 'YES',
          'rxnormNdc': 'YES',
          'rxcui': '617320',
          'conceptName': 'atorvastatin 40 MG Oral Tablet [Lipitor]',
          'conceptStatus': 'ACTIVE',
        },
      }, expectedNdc11: '00071015723'),
      throwsFormatException,
    );
    expect(
      RxNormIdentityParser.parseNdcStatus({
        'ndcStatus': {
          'ndc11': '00071015723',
          'status': 'ACTIVE',
          'active': 'YES',
          'rxnormNdc': 'NO',
          'rxcui': '617320',
          'conceptName': 'proprietary product',
          'conceptStatus': 'ACTIVE',
        },
      }, expectedNdc11: '00071015723'),
      isNull,
    );
  });

  test(
    'rejects malformed identifiers and never exposes non-RxNorm approximate results',
    () {
      expect(
        () => RxNormIdentityParser.parseExactOrNormalizedIds({
          'idGroup': {
            'rxnormId': ['not-an-id'],
          },
        }),
        throwsFormatException,
      );
      expect(
        RxNormIdentityParser.parseApproximateCandidates({
          'approximateGroup': {
            'candidate': [
              {'rxcui': '617314', 'name': 'sertraline', 'source': 'UNLICENSED'},
            ],
          },
        }),
        isEmpty,
      );
      expect(
        () => RxNormIdentityParser.parseApproximateCandidates({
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
      expect(
        () => RxNormIdentityParser.parseExactProperties({
          'properties': {'rxcui': '617314', 'name': 'sertraline\u200b'},
        }, expectedRxcui: '617314'),
        throwsFormatException,
      );
    },
  );

  test(
    'collects unique exact and approximate RxNorm candidates from bounded input',
    () {
      final duplicateExactIds = <String>[
        for (var index = 0; index < 20; index++) '617314',
        '36567',
      ];
      final duplicatesFirst = <Map<String, String>>[
        for (var index = 0; index < 20; index++)
          {'rxcui': '617314', 'name': 'duplicate $index', 'source': 'RXNORM'},
        {
          'rxcui': '36567',
          'name': 'sertraline hydrochloride',
          'source': 'RXNORM',
        },
      ];
      final nonRxNormFirst = <Map<String, String>>[
        for (var index = 0; index < 20; index++)
          {
            'rxcui': '${700000 + index}',
            'name': 'unlicensed $index',
            'source': 'UNLICENSED',
          },
        {
          'rxcui': '36567',
          'name': 'sertraline hydrochloride',
          'source': 'RXNORM',
        },
      ];

      expect(
        RxNormIdentityParser.parseExactOrNormalizedIds({
          'idGroup': {'rxnormId': duplicateExactIds},
        }),
        ['617314', '36567'],
      );
      expect(
        RxNormIdentityParser.parseApproximateCandidates({
          'approximateGroup': {'candidate': duplicatesFirst},
        }).map((candidate) => candidate.rxcui).toList(),
        ['617314', '36567'],
      );
      expect(
        RxNormIdentityParser.parseApproximateCandidates({
          'approximateGroup': {'candidate': nonRxNormFirst},
        }).map((candidate) => candidate.rxcui).toList(),
        ['36567'],
      );
    },
  );

  test(
    'samples documented-wide candidate arrays but rejects abusive oversize arrays',
    () {
      final exactIds = List<String>.generate(
        100,
        (index) => '${617000 + index}',
      );
      final exact = RxNormIdentityParser.parseExactOrNormalizedIds({
        'idGroup': {'rxnormId': exactIds},
      });
      expect(exact, hasLength(20));
      expect(exact.first, '617000');
      expect(exact.last, '617019');

      final approximate = RxNormIdentityParser.parseApproximateCandidates({
        'approximateGroup': {
          'candidate': List<Map<String, String>>.generate(
            100,
            (index) => {
              'rxcui': '${617000 + index}',
              'name': 'candidate $index',
              'source': 'RXNORM',
            },
          ),
        },
      });
      expect(approximate, hasLength(20));
      expect(approximate.first.rxcui, '617000');
      expect(approximate.last.rxcui, '617019');

      final abusiveIds = List<String>.generate(
        101,
        (index) => '${617000 + index}',
      );
      expect(
        () => RxNormIdentityParser.parseExactOrNormalizedIds({
          'idGroup': {'rxnormId': abusiveIds},
        }),
        throwsFormatException,
      );
      expect(
        () => RxNormIdentityParser.parseApproximateCandidates({
          'approximateGroup': {
            'candidate': List<Map<String, String>>.generate(
              101,
              (index) => {
                'rxcui': '${617000 + index}',
                'name': 'candidate $index',
                'source': 'RXNORM',
              },
            ),
          },
        }),
        throwsFormatException,
      );
    },
  );
}
