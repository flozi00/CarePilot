import 'package:carepilot/features/medication/data/dsld_supplement_label_lookup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'parses label search choices separately from selected label details',
    () {
      final choices = DsldSupplementLabelParser.parseSearchResults({
        'hits': [
          {
            '_id': '19279',
            '_source': {'fullName': 'Magnesium', 'brandName': 'Nutra Sport'},
          },
        ],
      });

      expect(choices, hasLength(1));
      expect(choices.single.labelId, '19279');
      expect(choices.single.productName, 'Magnesium');
      expect(choices.single.brandName, 'Nutra Sport');
      expect(choices.single.requiresManualReview, isTrue);

      final label = DsldSupplementLabelParser.parseLabel(
        _label(),
        expectedLabelId: choices.single.labelId,
      );

      expect(label.labelId, '19279');
      expect(label.productName, 'Magnesium');
      expect(label.brandName, 'Nutra Sport');
      expect(label.marketStatus, DsldMarketStatus.onMarket);
      expect(label.entryDate, DateTime.utc(2013, 5, 24));
      expect(label.barcode, '074312021008');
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
    },
  );

  test(
    'rejects malformed display data without a network-capable public API',
    () {
      expect(
        () => DsldSupplementLabelParser.parseSearchResults({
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
        () => DsldSupplementLabelParser.parseLabel(
          _label(amountUnit: 'tablet'),
          expectedLabelId: '19279',
        ),
        throwsFormatException,
      );
      expect(
        () => DsldSupplementLabelParser.parseLabel(
          _label(entryDate: '2024-02-30'),
          expectedLabelId: '19279',
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'ignores label claims and notes rather than copying them into candidates',
    () {
      final label = DsldSupplementLabelParser.parseLabel({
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
      () => DsldSupplementLabelParser.parseLabel({
        ..._label(),
        'id': 19280,
      }, expectedLabelId: '19279'),
      throwsFormatException,
    );
    expect(
      () => DsldSupplementLabelParser.parseLabel({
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
  'upcSku': '0 74312 02100 8',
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
