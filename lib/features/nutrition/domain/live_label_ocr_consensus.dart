import 'label_ocr_consensus.dart';

/// Keeps only OCR lines that overlap across recent camera frames.
///
/// A live stream contains many blurry or partially-read frames. Requiring a
/// line to appear in two recent frames makes the displayed text more robust,
/// without ever constructing text that was not returned by OCR. This result
/// is still unverified OCR and must not be interpreted as an all-clear.
class LiveLabelOcrConsensus {
  static const recentFrameLimit = 6;
  static const minimumMatchingFrames = 2;

  final List<List<_LiveOcrLine>> _recentFrames = [];
  final List<_LiveOcrLine> _stableLines = [];
  final Set<String> _stableKeys = {};
  final Set<String> _omittedStableKeys = {};
  var _processedFrameCount = 0;
  var _stableCharacterCount = 0;

  LiveLabelOcrConsensusResult addFrame(String recognizedText) {
    _processedFrameCount++;
    _recentFrames.add(_linesFromFrame(recognizedText));
    if (_recentFrames.length > recentFrameLimit) {
      _recentFrames.removeAt(0);
    }
    return result;
  }

  LiveLabelOcrConsensusResult get result {
    final matchingFrameCount = <String, int>{};
    for (final frame in _recentFrames) {
      for (final line in frame) {
        matchingFrameCount.update(
          line.key,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }

    for (final frame in _recentFrames) {
      for (final line in frame) {
        if (matchingFrameCount[line.key]! < minimumMatchingFrames ||
            _stableKeys.contains(line.key) ||
            _omittedStableKeys.contains(line.key)) {
          continue;
        }
        final separatorLength = _stableLines.isEmpty ? 0 : 1;
        if (_stableCharacterCount + separatorLength + line.text.length >
            LabelOcrConsensus.maximumTotalCharacters) {
          _omittedStableKeys.add(line.key);
          continue;
        }
        _stableLines.add(line);
        _stableKeys.add(line.key);
        _stableCharacterCount += separatorLength + line.text.length;
      }
    }

    return LiveLabelOcrConsensusResult(
      text: _stableLines.map((line) => line.text).join('\n'),
      processedFrameCount: _processedFrameCount,
      recentFrameCount: _recentFrames.length,
      pendingLineCount: matchingFrameCount.entries
          .where(
            (entry) =>
                entry.value < minimumMatchingFrames &&
                !_stableKeys.contains(entry.key) &&
                !_omittedStableKeys.contains(entry.key),
          )
          .length,
      omittedStableLineCount: _omittedStableKeys.length,
    );
  }

  List<_LiveOcrLine> _linesFromFrame(String recognizedText) {
    final trimmed = recognizedText.trim();
    if (trimmed.isEmpty ||
        trimmed.length > LabelOcrConsensus.maximumCharactersPerView) {
      return const [];
    }

    final lines = <_LiveOcrLine>[];
    final seenKeys = <String>{};
    for (final rawLine in trimmed.replaceAll('\r', '\n').split('\n')) {
      if (lines.length == LabelOcrConsensus.maximumLinesPerView) break;
      final text = rawLine.trim();
      final key = _lineKey(text);
      if (key.isEmpty || !seenKeys.add(key)) continue;
      lines.add(_LiveOcrLine(text: text, key: key));
    }
    return lines;
  }

  String _lineKey(String line) =>
      line.toLowerCase().replaceAll(RegExp(r'[\s.,:;|/\\_\-–—]+'), '');
}

class _LiveOcrLine {
  const _LiveOcrLine({required this.text, required this.key});

  final String text;
  final String key;
}

class LiveLabelOcrConsensusResult {
  const LiveLabelOcrConsensusResult({
    required this.text,
    required this.processedFrameCount,
    required this.recentFrameCount,
    required this.pendingLineCount,
    required this.omittedStableLineCount,
  });

  final String text;
  final int processedFrameCount;
  final int recentFrameCount;
  final int pendingLineCount;
  final int omittedStableLineCount;

  int get stableLineCount => text.isEmpty ? 0 : text.split('\n').length;

  bool get hasStableText => text.isNotEmpty;
}
