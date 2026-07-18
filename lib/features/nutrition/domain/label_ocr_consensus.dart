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
      for (final line in _boundedLines(trimmed)) {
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
    );
  }

  Iterable<String> _boundedLines(String text) sync* {
    var emitted = 0;
    for (final rawLine in text.replaceAll('\r', '\n').split('\n')) {
      if (emitted == maximumLinesPerView) return;
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      emitted++;
      yield line;
    }
  }

  String _duplicateKey(String line) =>
      line.toLowerCase().replaceAll(RegExp(r'[\s.,:;|/\\_\-–—]+'), '');
}

class LabelOcrConsensusResult {
  const LabelOcrConsensusResult({
    required this.text,
    required this.acceptedViewCount,
    required this.emptyViewCount,
    required this.oversizedViewCount,
    required this.excessViewCount,
    required this.omittedLineCount,
  });

  final String text;
  final int acceptedViewCount;
  final int emptyViewCount;
  final int oversizedViewCount;
  final int excessViewCount;
  final int omittedLineCount;

  bool get canAddView => acceptedViewCount < LabelOcrConsensus.maximumViews;

  bool get hasUsableText => text.isNotEmpty;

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
