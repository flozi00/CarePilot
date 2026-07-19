import '../../../core/domain/label_completeness.dart';

/// A bounded, deterministic union of OCR lines from several label views.
///
/// It never guesses, corrects, or joins partial text. A displayed line always
/// comes verbatim (apart from surrounding whitespace) from one accepted view.
class LabelOcrConsensus {
  const LabelOcrConsensus();

  /// More views can make a physical label easier to inspect, but do not turn
  /// OCR into a complete or verified label.
  static const maximumViews = 3;
  static const maximumCharactersPerView = 4000;
  static const maximumTotalCharacters = 4000;
  static const maximumLinesPerView = 120;

  LabelOcrConsensusResult fuse(Iterable<String> views) {
    final uniqueLines = <String>[];
    final seenLines = <String>{};
    var acceptedViewCount = 0;
    var emptyViewCount = 0;
    var oversizedViewCount = 0;
    var excessViewCount = 0;
    var omittedLineCount = 0;
    var lineLimitOmittedLineCount = 0;
    var characterCount = 0;
    final iterator = views.iterator;
    var inspectedViewCount = 0;
    while (inspectedViewCount < maximumViews && iterator.moveNext()) {
      inspectedViewCount++;
      final view = iterator.current;
      final trimmed = view.trim();
      if (trimmed.isEmpty) {
        emptyViewCount++;
        continue;
      }
      if (trimmed.length > maximumCharactersPerView) {
        oversizedViewCount++;
        continue;
      }

      acceptedViewCount++;
      final boundedLines = _boundedLines(trimmed);
      lineLimitOmittedLineCount += boundedLines.omittedLineCount;
      for (final line in boundedLines.lines) {
        final key = _duplicateKey(line);
        if (key.isEmpty || !seenLines.add(key)) continue;
        final separatorLength = uniqueLines.isEmpty ? 0 : 1;
        if (characterCount + separatorLength + line.length >
            maximumTotalCharacters) {
          omittedLineCount++;
          continue;
        }
        uniqueLines.add(line);
        characterCount += separatorLength + line.length;
      }
    }
    if (iterator.moveNext()) excessViewCount = 1;

    return LabelOcrConsensusResult(
      text: uniqueLines.join('\n'),
      acceptedViewCount: acceptedViewCount,
      emptyViewCount: emptyViewCount,
      oversizedViewCount: oversizedViewCount,
      excessViewCount: excessViewCount,
      omittedLineCount: omittedLineCount,
      lineLimitOmittedLineCount: lineLimitOmittedLineCount,
    );
  }

  _BoundedLines _boundedLines(String text) {
    final lines = <String>[];
    var omittedLineCount = 0;
    for (final rawLine in text.replaceAll('\r', '\n').split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (lines.length == maximumLinesPerView) {
        omittedLineCount++;
        continue;
      }
      lines.add(line);
    }
    return _BoundedLines(lines: lines, omittedLineCount: omittedLineCount);
  }

  String _duplicateKey(String line) =>
      line.toLowerCase().replaceAll(RegExp(r'[\s.,:;|/\\_\-–—]+'), '');
}

class _BoundedLines {
  const _BoundedLines({required this.lines, required this.omittedLineCount});

  final List<String> lines;
  final int omittedLineCount;
}

class LabelOcrConsensusResult {
  const LabelOcrConsensusResult({
    required this.text,
    required this.acceptedViewCount,
    required this.emptyViewCount,
    required this.oversizedViewCount,
    required this.excessViewCount,
    required this.omittedLineCount,
    required this.lineLimitOmittedLineCount,
  });

  final String text;
  final int acceptedViewCount;
  final int emptyViewCount;
  final int oversizedViewCount;
  final int excessViewCount;
  final int omittedLineCount;
  final int lineLimitOmittedLineCount;

  bool get canAddView => acceptedViewCount < LabelOcrConsensus.maximumViews;

  bool get hasUsableText => text.isNotEmpty;

  /// OCR loss is exposed as structured evidence for a future live scanner.
  /// The current static-photo flow deliberately does not turn it into a
  /// completeness proof.
  Set<LabelCompletenessReason> get completenessLossReasons => Set.unmodifiable({
    if (emptyViewCount > 0) LabelCompletenessReason.unreadableOcrView,
    if (oversizedViewCount > 0) LabelCompletenessReason.oversizedOcrView,
    if (excessViewCount > 0) LabelCompletenessReason.ignoredExcessOcrView,
    if (lineLimitOmittedLineCount > 0)
      LabelCompletenessReason.ocrLineLimitReached,
    if (omittedLineCount > 0) LabelCompletenessReason.ocrCharacterLimitReached,
  });

  /// OCR remains incomplete even when every allowed view was accepted.
  String get guidance {
    final capNotice = omittedLineCount == 0
        ? ''
        : ' Der sichtbare OCR-Text ist auf 4.000 Zeichen begrenzt; prüfe das Originaletikett.';
    return switch (acceptedViewCount) {
      0 =>
        'Kein lesbarer OCR-Text. Prüfe das Etikett direkt oder fotografiere es erneut.',
      1 =>
        '1 von 3 Ansichten. Eine weitere Ansicht kann verdeckten Text zeigen; sie ist keine Entwarnung.$capNotice',
      _ when canAddView =>
        '$acceptedViewCount von 3 Ansichten. Der Text bleibt unbestätigtes OCR und keine Entwarnung.$capNotice',
      _ =>
        '3 von 3 Ansichten. Der Text bleibt unbestätigtes OCR und keine Entwarnung.$capNotice',
    };
  }
}
