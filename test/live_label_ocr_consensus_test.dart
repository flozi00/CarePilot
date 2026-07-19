import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps only lines that overlap across recent camera frames', () {
    final consensus = LiveLabelOcrConsensus();

    consensus.addFrame('Ingredients: water\nwheat flour\nrandom blur');
    final result = consensus.addFrame(
      'Ingredients - water\nWHEAT FLOUR\nincorrect OCR',
    );

    expect(result.text, 'Ingredients: water\nwheat flour');
    expect(result.stableLineCount, 2);
    expect(result.pendingLineCount, 2);
  });

  test('retains a stable line while the scan moves across a label', () {
    final consensus = LiveLabelOcrConsensus();

    consensus.addFrame('Ingredients: oats');
    consensus.addFrame('Ingredients: oats');
    expect(consensus.result.text, 'Ingredients: oats');

    for (
      var index = 0;
      index < LiveLabelOcrConsensus.recentFrameLimit;
      index++
    ) {
      consensus.addFrame('Different frame $index');
    }

    expect(consensus.result.text, 'Ingredients: oats');
  });

  test('never joins partial lines from different frames', () {
    final consensus = LiveLabelOcrConsensus();

    consensus.addFrame('May contain');
    consensus.addFrame('traces of wheat');

    expect(consensus.result.hasStableText, isFalse);
    expect(consensus.result.text, isNot(contains('May contain traces')));
  });

  test('bounds stable text without including partial lines', () {
    final consensus = LiveLabelOcrConsensus();
    final firstLine = 'a' * 3500;
    final secondLine = 'b' * 600;

    consensus.addFrame(firstLine);
    consensus.addFrame(firstLine);
    consensus.addFrame(secondLine);
    final result = consensus.addFrame(secondLine);

    expect(result.text, firstLine);
    expect(result.omittedStableLineCount, 1);
  });
}
