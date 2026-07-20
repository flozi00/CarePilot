import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/catalog/catalog_text.dart';
import '../../../core/domain/label_completeness.dart';
import '../../../core/domain/food_safety_vocabulary.dart';
import '../../../l10n/app_localizations.dart';
import 'label_ocr_consensus.dart';

part '../presentation/live_label_ocr_scanner_screen_impl.dart';

/// Builds bounded OCR-consensus analysis from raw label frames.
///
/// Near-matching lines are clustered across clean frames, aligned by character,
/// and promoted only after at least 70% of their observation window agrees.
/// One-off lines remain visible as uncertainty and prevent an all-clear until
/// they expire rather than being silently treated as label evidence.
/// Public instances are analysis-only and never issue a [LiveLabelOcrProof].
/// The scanner's private capture path is in this library and is the only
/// production issuer of green-capable proof.
final class LiveLabelOcrConsensus {
  LiveLabelOcrConsensus({
    DateTime Function()? now,
    String? sessionId,
    String? captureContextBarcode,
  }) : this._(
         canIssueLiveProof: false,
         now: now,
         sessionId: sessionId,
         captureContextBarcode: captureContextBarcode,
       );

  /// Only the private live-camera scanner path can create this session.
  /// Keeping issuance in the same Dart library as that path prevents ordinary
  /// application code from turning arbitrary strings into green authority.
  LiveLabelOcrConsensus._forLiveCamera({
    DateTime Function()? now,
    String? sessionId,
    String? captureContextBarcode,
  }) : this._(
         canIssueLiveProof: true,
         now: now,
         sessionId: sessionId,
         captureContextBarcode: captureContextBarcode,
       );

  LiveLabelOcrConsensus._({
    required bool canIssueLiveProof,
    DateTime Function()? now,
    String? sessionId,
    String? captureContextBarcode,
  }) : _canIssueLiveProof = canIssueLiveProof,
       _now = now ?? DateTime.now,
       _sessionId = sessionId ?? _newSessionId(),
       _captureContextBarcode = _captureContextBarcodeOrNull(
         captureContextBarcode,
       );

  static const recentFrameLimit = 12;
  static const consensusVersion = 3;
  static const minimumMatchingFrames = 2;
  static const minimumConsensusRatio = .7;
  static const minimumOverlapTokens = 2;
  static const minimumOverlappingLines = 2;
  static const _pendingLineLifetime = 4;
  static const _maximumLineVariants = 8;
  static const _maximumFuzzyLineLength = 320;
  static const _minimumFuzzyKeyLength = 8;
  static const _minimumEditSimilarity = .82;
  static const maximumObservedLines =
      LabelOcrConsensus.maximumLinesPerView * LabelOcrConsensus.maximumViews;
  static const maximumObservedCharacters =
      LabelOcrConsensus.maximumTotalCharacters * LabelOcrConsensus.maximumViews;

  static int _nextSessionOrdinal = 0;

  final DateTime Function() _now;
  final String _sessionId;
  final String? _captureContextBarcode;
  final bool _canIssueLiveProof;
  final List<_LiveOcrFrame> _recentFrames = [];
  final List<_ObservedLiveOcrLine> _observedLines = [];
  Set<LabelCompletenessReason> _rejectedFrameReasons = const {};
  _LiveOcrFrame? _lastAcceptedFrame;
  DateTime? _proofCapturedAt;
  var _freshCandidateAfterDisconnection = false;
  var _processedFrameCount = 0;
  var _acceptedFrameCount = 0;

  /// Adds exactly one raw OCR result from the camera stream.
  ///
  /// Empty, oversized, or line-truncated frames never contribute partial text.
  /// They keep the current result yellow until a clean overlapping frame
  /// reconnects the stream. A clean disconnected frame still starts a fresh
  /// candidate so text from two packages cannot be stitched together.
  LiveLabelOcrConsensusResult addFrame(String recognizedText) {
    _processedFrameCount++;
    final parsed = _parseFrame(recognizedText);
    if (parsed.lossReasons.isNotEmpty) {
      _rejectedFrameReasons = Set.unmodifiable(parsed.lossReasons);
      return result;
    }

    final lastAcceptedFrame = _lastAcceptedFrame;
    if (lastAcceptedFrame != null &&
        !_hasMeaningfulOverlap(lastAcceptedFrame.lines, parsed.lines)) {
      _resetCandidate();
      _freshCandidateAfterDisconnection = true;
    }
    _rejectedFrameReasons = const {};

    final nextAcceptedFrame = _acceptedFrameCount + 1;
    _removeExpiredPendingLines(nextAcceptedFrame);
    final matches = _matchObservedLines(parsed.lines);
    final capacityLoss = _capacityLossFor(matches);
    if (capacityLoss != null) {
      _resetCandidate();
      _rejectedFrameReasons = {capacityLoss};
      return result;
    }

    _acceptedFrameCount++;
    final frame = _LiveOcrFrame(id: _processedFrameCount, lines: parsed.lines);
    _recentFrames.add(frame);
    if (_recentFrames.length > recentFrameLimit) {
      _recentFrames.removeAt(0);
    }
    _lastAcceptedFrame = frame;
    for (final match in matches) {
      final observed =
          match.observed ??
          _ObservedLiveOcrLine(
            text: match.line.text,
            firstSeenAcceptedFrame: _acceptedFrameCount,
          );
      if (match.observed == null) {
        _observedLines.add(observed);
      } else {
        observed.observe(
          text: match.line.text,
          acceptedFrame: _acceptedFrameCount,
        );
      }
      observed.addSupportingFrame(frame.id);
      if (observed.isStable ||
          observed.supportingFrameCount < minimumMatchingFrames ||
          observed.supportRatio < minimumConsensusRatio ||
          !observed.hasHighConfidenceConsensus) {
        continue;
      }
      observed.isStable = true;
    }
    return result;
  }

  bool _hasMeaningfulOverlap(
    List<_LiveOcrLine> previousLines,
    List<_LiveOcrLine> nextLines,
  ) {
    final previousKeys = <String>{
      for (final line in previousLines)
        if (line.tokenCount >= minimumOverlapTokens) line.key,
    };
    var overlapCount = 0;
    for (final line in nextLines) {
      if (line.tokenCount < minimumOverlapTokens) continue;
      final overlaps = previousKeys.any(
        (key) => _lineSimilarity(key, line.key) > 0,
      );
      if (!overlaps) continue;
      if (line.tokenCount >= LabelCompletenessEvaluator.minimumStableTokens) {
        return true;
      }
      overlapCount++;
      if (overlapCount >= minimumOverlappingLines) return true;
    }
    return false;
  }

  LabelCompletenessReason? _capacityLossFor(List<_LiveOcrLineMatch> matches) {
    final newLines = matches
        .where((match) => match.observed == null)
        .map((match) => match.line)
        .toList(growable: false);
    if (_observedLines.length + newLines.length > maximumObservedLines) {
      return LabelCompletenessReason.ocrLineLimitReached;
    }
    final observedCharacters = _observedLines.fold<int>(
      0,
      (count, line) => count + line.capacityCharacterCount,
    );
    final newCharacters = newLines.fold<int>(
      0,
      (count, line) => count + line.text.length,
    );
    if (observedCharacters + newCharacters > maximumObservedCharacters) {
      return LabelCompletenessReason.ocrCharacterLimitReached;
    }
    return null;
  }

  List<_LiveOcrLineMatch> _matchObservedLines(List<_LiveOcrLine> lines) {
    final used = <_ObservedLiveOcrLine>{};
    final matches = <_LiveOcrLineMatch>[];
    for (final line in lines) {
      final observed = _bestObservedLineMatch(line, excluding: used);
      if (observed != null) used.add(observed);
      matches.add(_LiveOcrLineMatch(line: line, observed: observed));
    }
    return matches;
  }

  _ObservedLiveOcrLine? _bestObservedLineMatch(
    _LiveOcrLine line, {
    required Set<_ObservedLiveOcrLine> excluding,
  }) {
    _ObservedLiveOcrLine? best;
    var bestScore = 0.0;
    for (final candidate in _observedLines) {
      if (excluding.contains(candidate)) continue;
      final score = candidate.similarityTo(line.key);
      if (score <= bestScore) continue;
      best = candidate;
      bestScore = score;
      if (score == 1) break;
    }
    return best;
  }

  void _removeExpiredPendingLines(int nextAcceptedFrame) {
    _observedLines.removeWhere(
      (line) =>
          !line.isStable &&
          nextAcceptedFrame - line.lastSeenAcceptedFrame > _pendingLineLifetime,
    );
  }

  /// Records a camera/OCR failure that had no usable text payload.
  ///
  /// Platform callers should use this instead of manufacturing an empty text
  /// line when recognition itself fails. It follows the same fail-closed
  /// yellow-state behavior as an empty OCR result.
  LiveLabelOcrConsensusResult recordUnreadableFrame() => addFrame('');

  LiveLabelOcrConsensusResult get result {
    final includedStableLines = <_ObservedLiveOcrLine>[];
    var includedCharacters = 0;
    var omittedStableLineCount = 0;
    for (final line in _observedLines.where((line) => line.isStable)) {
      final separatorLength = includedStableLines.isEmpty ? 0 : 1;
      if (includedCharacters + separatorLength + line.text.length >
          LabelOcrConsensus.maximumTotalCharacters) {
        omittedStableLineCount++;
        continue;
      }
      includedStableLines.add(line);
      includedCharacters += separatorLength + line.text.length;
    }
    final text = includedStableLines.map((line) => line.text).join('\n');
    final stableTokenCount = includedStableLines.fold<int>(
      0,
      (count, line) =>
          count + (line.hasHighConfidenceConsensus ? line.tokenCount : 0),
    );
    final totalTokenCount = _observedLines.fold<int>(
      0,
      (count, line) => count + line.tokenCount,
    );
    final pendingLineCount = _observedLines
        .where((line) => !line.isStable || !line.hasHighConfidenceConsensus)
        .length;
    final supportingFrameCount = includedStableLines
        .where((line) => line.hasHighConfidenceConsensus)
        .expand((line) => line.supportingFrameIds)
        .toSet()
        .length;
    final boundaries =
        LabelCompletenessEvaluator.detectIngredientListBoundaries(text);
    final reasons = <LabelCompletenessReason>{..._rejectedFrameReasons};
    if (_freshCandidateAfterDisconnection && _acceptedFrameCount == 1) {
      reasons.add(LabelCompletenessReason.disconnectedOcrFrames);
    }
    if (text.isEmpty) {
      reasons.add(LabelCompletenessReason.noReadableText);
    }
    if (supportingFrameCount <
        LabelCompletenessEvaluator.minimumAcceptedViews) {
      reasons.add(LabelCompletenessReason.insufficientConsensusViews);
    }
    if (stableTokenCount < LabelCompletenessEvaluator.minimumStableTokens) {
      reasons.add(LabelCompletenessReason.insufficientStableTokens);
    }
    final stableTokenRatio = totalTokenCount == 0
        ? 0.0
        : stableTokenCount / totalTokenCount;
    if (pendingLineCount > 0 ||
        totalTokenCount == 0 ||
        stableTokenRatio < LabelCompletenessEvaluator.minimumStableTokenRatio) {
      reasons.add(LabelCompletenessReason.insufficientTokenStability);
    }
    if (!boundaries.startDetected) {
      reasons.add(LabelCompletenessReason.ingredientListStartNotDetected);
    }
    if (!boundaries.endDetected) {
      reasons.add(LabelCompletenessReason.ingredientListEndNotDetected);
    }
    if (omittedStableLineCount > 0) {
      reasons.add(LabelCompletenessReason.ocrCharacterLimitReached);
    }

    LiveLabelOcrProof? proof;
    if (reasons.isEmpty) {
      if (_canIssueLiveProof) {
        proof = _buildProof(
          text: text,
          supportingFrameCount: supportingFrameCount,
          totalTokenCount: totalTokenCount,
          stableTokenCount: stableTokenCount,
          boundaries: boundaries,
          capturedAt: _proofCapturedAt ??= _now().toUtc(),
        );
      }
      if (proof == null) {
        reasons.add(LabelCompletenessReason.noCompletenessEvidence);
      }
    }
    if (proof == null) _proofCapturedAt = null;
    final completeReasons = Set<LabelCompletenessReason>.unmodifiable(reasons);
    return LiveLabelOcrConsensusResult(
      text: text,
      processedFrameCount: _processedFrameCount,
      acceptedFrameCount: _acceptedFrameCount,
      recentFrameCount: _recentFrames.length,
      pendingLineCount: pendingLineCount,
      omittedStableLineCount: omittedStableLineCount,
      stableTokenCount: stableTokenCount,
      totalTokenCount: totalTokenCount,
      incompletenessReasons: completeReasons,
      completenessProof: proof,
    );
  }

  LiveLabelOcrProof? _buildProof({
    required String text,
    required int supportingFrameCount,
    required int totalTokenCount,
    required int stableTokenCount,
    required LabelIngredientListBoundaries boundaries,
    required DateTime capturedAt,
  }) {
    final evidence = LabelCompletenessEvidence(
      text: text,
      ingredientListStartDetected: boundaries.startDetected,
      ingredientListEndDetected: boundaries.endDetected,
      acceptedViewCount: supportingFrameCount,
      totalTokenCount: totalTokenCount,
      stableTokenCount: stableTokenCount,
    );
    final assessment = const LabelCompletenessEvaluator().assess(
      text: text,
      evidence: evidence,
    );
    if (!assessment.canReportNoListedAllergens) return null;
    return LiveLabelOcrProof._(
      sourceText: text,
      evidence: evidence,
      capturedAt: capturedAt,
      sessionId: _sessionId,
      captureContextBarcode: _captureContextBarcode,
    );
  }

  _ParsedLiveOcrFrame _parseFrame(String recognizedText) {
    final canonical = LabelCompletenessEvidence.canonicalizeText(
      recognizedText,
    );
    if (canonical.isEmpty) {
      return const _ParsedLiveOcrFrame(
        lossReasons: {LabelCompletenessReason.unreadableOcrView},
      );
    }
    if (canonical.length > LabelOcrConsensus.maximumCharactersPerView) {
      return const _ParsedLiveOcrFrame(
        lossReasons: {LabelCompletenessReason.oversizedOcrView},
      );
    }

    final lines = <_LiveOcrLine>[];
    final seenKeys = <String>{};
    for (final rawLine in canonical.split('\n')) {
      final text = rawLine.trim();
      if (text.isEmpty) continue;
      if (lines.length == LabelOcrConsensus.maximumLinesPerView) {
        return const _ParsedLiveOcrFrame(
          lossReasons: {LabelCompletenessReason.ocrLineLimitReached},
        );
      }
      final key = _lineKey(text);
      if (key.isEmpty || !seenKeys.add(key)) continue;
      lines.add(_LiveOcrLine(text: text, key: key));
    }
    if (lines.isEmpty) {
      return const _ParsedLiveOcrFrame(
        lossReasons: {LabelCompletenessReason.unreadableOcrView},
      );
    }
    return _ParsedLiveOcrFrame(lines: lines);
  }

  void _resetCandidate() {
    _recentFrames.clear();
    _observedLines.clear();
    _lastAcceptedFrame = null;
    _proofCapturedAt = null;
    _freshCandidateAfterDisconnection = false;
    _acceptedFrameCount = 0;
  }

  static String _newSessionId() {
    _nextSessionOrdinal++;
    return 'live-${DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36)}-$_nextSessionOrdinal';
  }

  String _lineKey(String line) => _normalizedLiveOcrLineKey(line);
}

class _ParsedLiveOcrFrame {
  const _ParsedLiveOcrFrame({
    this.lines = const [],
    this.lossReasons = const {},
  });

  final List<_LiveOcrLine> lines;
  final Set<LabelCompletenessReason> lossReasons;
}

class _LiveOcrFrame {
  const _LiveOcrFrame({required this.id, required this.lines});

  final int id;
  final List<_LiveOcrLine> lines;
}

class _LiveOcrLine {
  _LiveOcrLine({required this.text, required this.key})
    : tokenCount = LabelCompletenessEvaluator.countVisibleTokens(text);

  final String text;
  final String key;
  final int tokenCount;
}

class _LiveOcrLineMatch {
  const _LiveOcrLineMatch({required this.line, required this.observed});

  final _LiveOcrLine line;
  final _ObservedLiveOcrLine? observed;
}

class _ObservedLiveOcrLine {
  _ObservedLiveOcrLine({
    required String text,
    required this.firstSeenAcceptedFrame,
  }) : lastSeenAcceptedFrame = firstSeenAcceptedFrame,
       capacityCharacterCount = text.length,
       _variants = {text: 1},
       _consensus = _buildLineConsensus({text: 1}, 1);

  final int firstSeenAcceptedFrame;
  final int capacityCharacterCount;
  final Map<String, int> _variants;
  final Set<int> supportingFrameIds = {};
  late _LiveOcrLineConsensus _consensus;
  var _observationCount = 1;
  int lastSeenAcceptedFrame;
  var isStable = false;

  String get text => _consensus.text;

  int get tokenCount =>
      LabelCompletenessEvaluator.countVisibleTokens(_consensus.text);

  bool get hasHighConfidenceConsensus => _consensus.hasHighConfidence;

  int get supportingFrameCount => supportingFrameIds.length;

  double get supportRatio =>
      _observationCount / (lastSeenAcceptedFrame - firstSeenAcceptedFrame + 1);

  void observe({required String text, required int acceptedFrame}) {
    lastSeenAcceptedFrame = acceptedFrame;
    _observationCount++;
    final existingCount = _variants[text];
    if (existingCount != null) {
      _variants[text] = existingCount + 1;
    } else if (_variants.length < LiveLabelOcrConsensus._maximumLineVariants) {
      _variants[text] = 1;
    }
    // If the bounded variant set overflows, the larger observation count is
    // still used as the denominator. That lowers confidence instead of
    // silently treating unseen variants as agreement.
    _consensus = _buildLineConsensus(_variants, _observationCount);
  }

  void addSupportingFrame(int frameId) {
    supportingFrameIds.add(frameId);
    while (supportingFrameIds.length > LiveLabelOcrConsensus.recentFrameLimit) {
      supportingFrameIds.remove(supportingFrameIds.first);
    }
  }

  double similarityTo(String key) {
    var best = 0.0;
    for (final variant in _variants.keys) {
      final score = _lineSimilarity(_normalizedLiveOcrLineKey(variant), key);
      if (score > best) best = score;
      if (best == 1) return best;
    }
    return best;
  }
}

class _LiveOcrLineConsensus {
  const _LiveOcrLineConsensus({
    required this.text,
    required this.hasHighConfidence,
  });

  final String text;
  final bool hasHighConfidence;
}

_LiveOcrLineConsensus _buildLineConsensus(
  Map<String, int> variants,
  int observationCount,
) {
  if (variants.length == 1) {
    final entry = variants.entries.single;
    return _LiveOcrLineConsensus(
      text: entry.key,
      hasHighConfidence:
          entry.value / observationCount >=
          LiveLabelOcrConsensus.minimumConsensusRatio,
    );
  }
  if (variants.keys.any(
    (variant) =>
        variant.runes.length > LiveLabelOcrConsensus._maximumFuzzyLineLength,
  )) {
    final entry = _mostFrequentVariant(variants);
    return _LiveOcrLineConsensus(
      text: entry.key,
      hasHighConfidence:
          entry.value / observationCount >=
          LiveLabelOcrConsensus.minimumConsensusRatio,
    );
  }
  // A weighted medoid gives the alignment a real observed line as its anchor.
  // Per-character voting may repair substitutions or missing characters, but
  // any position below the 70% threshold remains explicitly low-confidence.
  final reference = _weightedMedoid(variants);
  final referenceRunes = reference.runes.toList(growable: false);
  final characterVotes = [
    for (var index = 0; index < referenceRunes.length; index++)
      _LiveOcrVoteBucket(),
  ];
  final insertionVotes = [
    for (var index = 0; index <= referenceRunes.length; index++)
      _LiveOcrVoteBucket(),
  ];
  for (final variant in variants.entries) {
    final alignment = _alignToReference(referenceRunes, variant.key.runes);
    for (var index = 0; index < characterVotes.length; index++) {
      characterVotes[index].add(alignment.characters[index], variant.value);
    }
    for (var index = 0; index < insertionVotes.length; index++) {
      insertionVotes[index].add(alignment.insertions[index], variant.value);
    }
  }

  var hasHighConfidence = true;
  final output = StringBuffer();
  for (var index = 0; index <= referenceRunes.length; index++) {
    final insertion = insertionVotes[index].winner(fallback: '');
    if (insertion.count / observationCount >=
        LiveLabelOcrConsensus.minimumConsensusRatio) {
      output.write(insertion.value);
    } else if (insertionVotes[index].containsVisibleText) {
      hasHighConfidence = false;
    }
    if (index == referenceRunes.length) break;

    final fallback = String.fromCharCode(referenceRunes[index]);
    final character = characterVotes[index].winner(fallback: fallback);
    if (character.count / observationCount >=
        LiveLabelOcrConsensus.minimumConsensusRatio) {
      output.write(character.value);
    } else {
      output.write(fallback);
      if (characterVotes[index].containsVisibleText ||
          LabelCompletenessEvaluator.countVisibleTokens(fallback) > 0) {
        hasHighConfidence = false;
      }
    }
  }
  return _LiveOcrLineConsensus(
    text: output.toString(),
    hasHighConfidence: hasHighConfidence,
  );
}

MapEntry<String, int> _mostFrequentVariant(Map<String, int> variants) =>
    variants.entries.reduce((best, candidate) {
      if (candidate.value != best.value) {
        return candidate.value > best.value ? candidate : best;
      }
      return candidate.key.length > best.key.length ? candidate : best;
    });

String _weightedMedoid(Map<String, int> variants) {
  String? best;
  int? bestDistance;
  var bestFrequency = -1;
  for (final candidate in variants.entries) {
    final candidateRunes = candidate.key.runes.toList(growable: false);
    var totalDistance = 0;
    for (final other in variants.entries) {
      totalDistance +=
          _editDistance(candidateRunes, other.key.runes) * other.value;
    }
    if (bestDistance == null ||
        totalDistance < bestDistance ||
        (totalDistance == bestDistance && candidate.value > bestFrequency) ||
        (totalDistance == bestDistance &&
            candidate.value == bestFrequency &&
            candidate.key.length > best!.length)) {
      best = candidate.key;
      bestDistance = totalDistance;
      bestFrequency = candidate.value;
    }
  }
  return best!;
}

class _LiveOcrAlignment {
  const _LiveOcrAlignment({required this.characters, required this.insertions});

  final List<String> characters;
  final List<String> insertions;
}

_LiveOcrAlignment _alignToReference(
  List<int> reference,
  Iterable<int> variantRunes,
) {
  final variant = variantRunes.toList(growable: false);
  final columns = variant.length + 1;
  final costs = List<int>.filled((reference.length + 1) * columns, 0);
  int at(int row, int column) => costs[row * columns + column];
  void setAt(int row, int column, int value) {
    costs[row * columns + column] = value;
  }

  for (var row = 0; row <= reference.length; row++) {
    setAt(row, 0, row);
  }
  for (var column = 0; column <= variant.length; column++) {
    setAt(0, column, column);
  }
  for (var row = 1; row <= reference.length; row++) {
    for (var column = 1; column <= variant.length; column++) {
      final same = _sameOcrCharacter(reference[row - 1], variant[column - 1]);
      setAt(
        row,
        column,
        [
          at(row - 1, column) + 1,
          at(row, column - 1) + 1,
          at(row - 1, column - 1) + (same ? 0 : 1),
        ].reduce((left, right) => left < right ? left : right),
      );
    }
  }

  final characters = List<String>.filled(reference.length, '');
  final insertionRunes = [
    for (var index = 0; index <= reference.length; index++) <int>[],
  ];
  var row = reference.length;
  var column = variant.length;
  while (row > 0 || column > 0) {
    if (row > 0 && column > 0) {
      final substitutionCost =
          _sameOcrCharacter(reference[row - 1], variant[column - 1]) ? 0 : 1;
      if (at(row, column) == at(row - 1, column - 1) + substitutionCost) {
        characters[row - 1] = String.fromCharCode(variant[column - 1]);
        row--;
        column--;
        continue;
      }
    }
    if (row > 0 && at(row, column) == at(row - 1, column) + 1) {
      row--;
      continue;
    }
    insertionRunes[row].add(variant[column - 1]);
    column--;
  }
  return _LiveOcrAlignment(
    characters: characters,
    insertions: [
      for (final runes in insertionRunes) String.fromCharCodes(runes.reversed),
    ],
  );
}

class _LiveOcrVote {
  const _LiveOcrVote({required this.value, required this.count});

  final String value;
  final int count;
}

class _LiveOcrVoteBucket {
  final Map<String, int> _canonicalCounts = {};
  final Map<String, Map<String, int>> _spellings = {};

  bool get containsVisibleText => _spellings.values
      .expand((spellings) => spellings.keys)
      .any((value) => LabelCompletenessEvaluator.countVisibleTokens(value) > 0);

  void add(String value, int weight) {
    final canonical = value.toLowerCase();
    _canonicalCounts.update(
      canonical,
      (count) => count + weight,
      ifAbsent: () => weight,
    );
    _spellings
        .putIfAbsent(canonical, () => {})
        .update(value, (count) => count + weight, ifAbsent: () => weight);
  }

  _LiveOcrVote winner({required String fallback}) {
    final fallbackCanonical = fallback.toLowerCase();
    var bestCanonical = fallbackCanonical;
    var bestCount = -1;
    for (final entry in _canonicalCounts.entries) {
      if (entry.value > bestCount ||
          (entry.value == bestCount && entry.key == fallbackCanonical)) {
        bestCanonical = entry.key;
        bestCount = entry.value;
      }
    }
    final spellings = _spellings[bestCanonical] ?? {fallback: 0};
    var bestSpelling = fallback;
    var bestSpellingCount = -1;
    for (final entry in spellings.entries) {
      if (entry.value > bestSpellingCount ||
          (entry.value == bestSpellingCount && entry.key == fallback)) {
        bestSpelling = entry.key;
        bestSpellingCount = entry.value;
      }
    }
    return _LiveOcrVote(
      value: bestSpelling,
      count: bestCount < 0 ? 0 : bestCount,
    );
  }
}

String _normalizedLiveOcrLineKey(String line) =>
    line.toLowerCase().replaceAll(RegExp(r'[\s.,:;|/\\_\-–—]+'), '');

double _lineSimilarity(String left, String right) {
  if (left == right) return 1;
  final leftLength = left.runes.length;
  final rightLength = right.runes.length;
  final shorterLength = leftLength < rightLength ? leftLength : rightLength;
  final longerLength = leftLength > rightLength ? leftLength : rightLength;
  if (shorterLength < LiveLabelOcrConsensus._minimumFuzzyKeyLength ||
      longerLength > LiveLabelOcrConsensus._maximumFuzzyLineLength) {
    return 0;
  }
  final shorter = leftLength <= rightLength ? left : right;
  final longer = leftLength > rightLength ? left : right;
  final containmentRatio = shorterLength / longerLength;
  if (containmentRatio >= LiveLabelOcrConsensus.minimumConsensusRatio &&
      longer.contains(shorter)) {
    return containmentRatio;
  }
  final maximumDistance =
      (longerLength * (1 - LiveLabelOcrConsensus._minimumEditSimilarity))
          .floor();
  if ((leftLength - rightLength).abs() > maximumDistance) return 0;
  final distance = _boundedEditDistance(
    left.runes.toList(growable: false),
    right.runes.toList(growable: false),
    maximumDistance,
  );
  if (distance > maximumDistance) return 0;
  return 1 - distance / longerLength;
}

int _boundedEditDistance(List<int> left, List<int> right, int maximum) {
  if (left.length > right.length) {
    return _boundedEditDistance(right, left, maximum);
  }
  var previous = List<int>.generate(right.length + 1, (index) => index);
  for (var row = 1; row <= left.length; row++) {
    final current = List<int>.filled(right.length + 1, maximum + 1);
    current[0] = row;
    final start = row - maximum > 1 ? row - maximum : 1;
    final end = row + maximum < right.length ? row + maximum : right.length;
    var rowMinimum = maximum + 1;
    for (var column = start; column <= end; column++) {
      final substitution =
          previous[column - 1] +
          (_sameOcrCharacter(left[row - 1], right[column - 1]) ? 0 : 1);
      final deletion = previous[column] + 1;
      final insertion = current[column - 1] + 1;
      final value = [
        substitution,
        deletion,
        insertion,
      ].reduce((a, b) => a < b ? a : b);
      current[column] = value;
      if (value < rowMinimum) rowMinimum = value;
    }
    if (rowMinimum > maximum) return maximum + 1;
    previous = current;
  }
  return previous[right.length];
}

int _editDistance(List<int> left, Iterable<int> rightRunes) {
  final right = rightRunes.toList(growable: false);
  var previous = List<int>.generate(right.length + 1, (index) => index);
  for (var row = 1; row <= left.length; row++) {
    final current = List<int>.filled(right.length + 1, 0)..[0] = row;
    for (var column = 1; column <= right.length; column++) {
      final substitution =
          previous[column - 1] +
          (_sameOcrCharacter(left[row - 1], right[column - 1]) ? 0 : 1);
      current[column] = [
        previous[column] + 1,
        current[column - 1] + 1,
        substitution,
      ].reduce((a, b) => a < b ? a : b);
    }
    previous = current;
  }
  return previous[right.length];
}

bool _sameOcrCharacter(int left, int right) =>
    String.fromCharCode(left).toLowerCase() ==
    String.fromCharCode(right).toLowerCase();

/// Opaque proof issued only by the scanner-owned live capture path.
///
/// The private constructor and scanner-only issuer make a green-capable proof
/// impossible to fabricate from normal UI, storage, or application code. It
/// is bound to the exact text emitted by the live session; a caller can inspect
/// the assessment for another text, but cannot turn that mismatch into a
/// no-listed-allergens result.
final class LiveLabelOcrProof {
  LiveLabelOcrProof._({
    required String sourceText,
    required LabelCompletenessEvidence evidence,
    required this.capturedAt,
    required this.sessionId,
    required String? captureContextBarcode,
  }) : _canonicalSourceText = LabelCompletenessEvidence.canonicalizeText(
         sourceText,
       ),
       _evidence = evidence,
       _captureContextBarcode = captureContextBarcode,
       persistenceFingerprint = _sha256Hex(
         'carepilot.live-label-proof.consensus-v${LiveLabelOcrConsensus.consensusVersion}.matcher-v${FoodSafetyVocabulary.currentVersion}\u0000${captureContextBarcode ?? ''}\u0000$sessionId\u0000${LabelCompletenessEvidence.canonicalizeText(sourceText)}',
       );

  final String _canonicalSourceText;
  final LabelCompletenessEvidence _evidence;
  final String? _captureContextBarcode;

  /// UTC timestamp of the camera consensus that issued this proof.
  final DateTime capturedAt;

  /// Non-secret session provenance for audit records. It is not enough to
  /// create a proof because the proof constructor remains private.
  final String sessionId;

  /// A stable SHA-256 audit fingerprint for durable live-label provenance.
  /// It binds capture-barcode context (when one was supplied), live session
  /// id, and canonical source text to the consensus and vocabulary matcher
  /// versions. The capture context prevents accidental proof reuse; it does
  /// not establish physical package identity on its own.
  final String persistenceFingerprint;

  /// True only when this proof was issued with the same normalized barcode as
  /// its capture context. An unbound proof remains valid for a label-only
  /// review but cannot clear a product-and-label cross-check.
  ///
  /// This is context matching, not proof that the camera saw that physical
  /// package. A combined all-clear additionally requires an explicit person
  /// attestation at save time.
  bool matchesCaptureContextBarcode(String barcode) {
    try {
      final normalized = CatalogText.requireBarcode(barcode);
      return _captureContextBarcode != null &&
          normalized == _captureContextBarcode;
    } on ArgumentError {
      return false;
    }
  }

  /// Source-text binding with only harmless transport normalization.
  ///
  /// CRLF versus LF and surrounding whitespace often change while a scan moves
  /// through a text field, so they remain valid. Any substantive text edit is
  /// rejected. UI callers additionally discard the proof when a person edits
  /// the field, even if that edit was whitespace-only.
  bool matchesText(String text) =>
      LabelCompletenessEvidence.canonicalizeText(text) == _canonicalSourceText;

  /// Assesses [text] without exposing the underlying raw evidence.
  ///
  /// A mismatch returns a fail-closed assessment rather than silently
  /// canonicalizing a manually edited value back into a green result.
  LabelCompletenessAssessment assessExactText(String text) {
    if (!matchesText(text)) {
      return LabelCompletenessAssessment(const {
        LabelCompletenessReason.evidenceTextMismatch,
      });
    }
    return const LabelCompletenessEvaluator().assess(
      text: text,
      evidence: _evidence,
    );
  }

  static String _sha256Hex(String input) => const DartSha256()
      .hashSync(utf8.encode(input))
      .bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
}

/// Immutable progress and output from one live OCR consensus session.
///
/// A result alone does not establish a same-package relationship. That
/// separate, proof-bound confirmation is issued only by the capture UI.
class LiveLabelOcrConsensusResult {
  LiveLabelOcrConsensusResult({
    required this.text,
    required this.processedFrameCount,
    required this.acceptedFrameCount,
    required this.recentFrameCount,
    required this.pendingLineCount,
    required this.omittedStableLineCount,
    required this.stableTokenCount,
    required this.totalTokenCount,
    required Set<LabelCompletenessReason> incompletenessReasons,
    required this.completenessProof,
  }) : incompletenessReasons = Set.unmodifiable(incompletenessReasons);

  final String text;
  final int processedFrameCount;
  final int acceptedFrameCount;
  final int recentFrameCount;
  final int pendingLineCount;
  final int omittedStableLineCount;
  final int stableTokenCount;
  final int totalTokenCount;

  /// Every reason that keeps this live result yellow at the moment.
  final Set<LabelCompletenessReason> incompletenessReasons;

  /// Present only for unedited, multi-frame, loss-free OCR with explicit
  /// ingredient-list boundaries and high token stability.
  final LiveLabelOcrProof? completenessProof;

  int get stableLineCount => text.isEmpty ? 0 : text.split('\n').length;

  bool get hasStableText => text.isNotEmpty;

  /// Convenience alias for capture code that only needs the safety state.
  bool get canReportNoListedAllergens => completenessProof != null;
}

String? _captureContextBarcodeOrNull(String? value) {
  try {
    return CatalogText.requireBarcode(value);
  } on ArgumentError {
    // A public scanner widget may receive an arbitrary route argument. An
    // invalid value must leave its proof unbound, not crash the capture flow.
    return null;
  }
}
