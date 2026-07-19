import 'package:carepilot/features/nutrition/domain/label_ocr_consensus.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const consensus = LabelOcrConsensus();

  test('keeps unique source lines across overlapping label views', () {
    final result = consensus.fuse([
      'Zutaten: Wasser, Milch\nEnergie 61 kcal',
      ' Energie: 61 kcal \nAllergene: Milch',
    ]);

    expect(
      result.text,
      'Zutaten: Wasser, Milch\nEnergie 61 kcal\nAllergene: Milch',
    );
    expect(result.acceptedViewCount, 2);
  });

  test('removes deterministic whitespace and punctuation OCR duplicates', () {
    final result = consensus.fuse([
      'PROTEIN 3,5 g\nZutaten: Hafer',
      ' protein: 3.5g \n Zutaten - Hafer ',
    ]);

    expect(result.text, 'PROTEIN 3,5 g\nZutaten: Hafer');
  });

  test('never invents or joins text from incomplete OCR lines', () {
    final result = consensus.fuse(['Kann Spuren von', 'Erdnüssen enthalten']);

    expect(result.text, 'Kann Spuren von\nErdnüssen enthalten');
    expect(result.text, isNot(contains('Kann Spuren von Erdnüssen enthalten')));
  });

  test('rejects empty and oversized views without discarding valid text', () {
    final oversized = 'x' * (LabelOcrConsensus.maximumCharactersPerView + 1);
    final result = consensus.fuse(['  ', 'Zutaten: Salz', oversized]);

    expect(result.text, 'Zutaten: Salz');
    expect(result.acceptedViewCount, 1);
    expect(result.emptyViewCount, 1);
    expect(result.oversizedViewCount, 1);
    expect(result.guidance, contains('1 von 3'));
  });

  test('uses at most three views and reports excess input', () {
    final result = consensus.fuse([
      'Ansicht 1',
      'Ansicht 2',
      'Ansicht 3',
      'Ansicht 4',
    ]);

    expect(result.text, 'Ansicht 1\nAnsicht 2\nAnsicht 3');
    expect(result.acceptedViewCount, 3);
    expect(result.excessViewCount, 1);
    expect(result.canAddView, isFalse);
    expect(result.guidance, contains('3 von 3'));
  });

  test('bounds line processing for malformed OCR output', () {
    final text = List<String>.generate(
      130,
      (index) => 'Zeile $index',
    ).join('\n');
    final result = consensus.fuse([text]);

    expect(
      result.text.split('\n'),
      hasLength(LabelOcrConsensus.maximumLinesPerView),
    );
    expect(result.text, isNot(contains('Zeile 120')));
    expect(result.lineLimitOmittedLineCount, 10);
    expect(
      result.completenessLossReasons,
      contains(LabelCompletenessReason.ocrLineLimitReached),
    );
  });

  test('keeps a deterministic total OCR text limit without partial lines', () {
    final firstLine = 'a' * 3500;
    final secondLine = 'b' * 600;
    final result = consensus.fuse([firstLine, secondLine]);

    expect(result.text, firstLine);
    expect(
      result.text.length,
      lessThanOrEqualTo(LabelOcrConsensus.maximumTotalCharacters),
    );
    expect(result.omittedLineCount, 1);
    expect(
      result.completenessLossReasons,
      contains(LabelCompletenessReason.ocrCharacterLimitReached),
    );
    expect(result.guidance, contains('4.000 Zeichen'));
  });
}
