import 'package:carepilot/features/nutrition/domain/food_text_segmenter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const segmenter = FoodTextSegmenter();

  test('splits explicit food-list separators without splitting connectors', () {
    final segmentation = segmenter.split(
      '2 eggs, 150 g oats; yoghurt\nmac and cheese',
    );

    expect(
      segmentation.segments.map((segment) => segment.text),
      orderedEquals(['2 eggs', '150 g oats', 'yoghurt', 'mac and cheese']),
    );
  });

  test(
    'keeps metric amount punctuation and decimal commas with their food',
    () {
      final segmentation = segmenter.split(
        '75 g, Vollkornbrot; 75,5 g Haferflocken\n50 g Banane',
      );

      expect(
        segmentation.segments.map((segment) => segment.text),
        orderedEquals([
          '75 g, Vollkornbrot',
          '75,5 g Haferflocken',
          '50 g Banane',
        ]),
      );
    },
  );

  test('treats CRLF and CR as explicit list separators', () {
    final segmentation = segmenter.split(
      '100 g oats\r\n200 g banana\r50 g rice',
    );

    expect(
      segmentation.segments.map((segment) => segment.text),
      orderedEquals(['100 g oats', '200 g banana', '50 g rice']),
    );
  });

  test('fails closed when a list exceeds the quick-resolver limit', () {
    final segmentation = segmenter.split(
      List.filled(FoodTextSegmenter.maximumSegments + 1, 'oats').join(','),
    );

    expect(segmentation.exceedsMaximum, isTrue);
    expect(segmentation.segments, isEmpty);
  });
}
