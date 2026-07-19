library live_label_ocr_capture;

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
/// This deliberately has a stricter contract than the text shown to the
/// person scanning a package: a line only becomes part of the candidate after
/// it was returned by more than one clean frame. One-off lines remain visible
/// as uncertainty and prevent an all-clear rather than being silently dropped.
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

  static const recentFrameLimit = 6;
  static const consensusVersion = 2;
  static const minimumMatchingFrames = 2;
  static const minimumOverlapTokens = 2;
  static const minimumOverlappingLines = 2;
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
  final Map<String, _ObservedLiveOcrLine> _observedLines = {};
  final List<_ObservedLiveOcrLine> _stableLines = [];
  final Set<String> _omittedStableKeys = {};
  Set<LabelCompletenessReason> _rejectedFrameReasons = const {};
  _LiveOcrFrame? _lastAcceptedFrame;
  DateTime? _proofCapturedAt;
  var _freshCandidateAfterDisconnection = false;
  var _processedFrameCount = 0;
  var _acceptedFrameCount = 0;
  var _stableCharacterCount = 0;
  var _observedCharacterCount = 0;

  /// Adds exactly one raw OCR result from the camera stream.
  ///
  /// Empty, oversized, or line-truncated frames never contribute partial text.
  /// They reset the proof candidate and keep the current result yellow. The
  /// next clean frame begins a fresh candidate, so a recovered scan can still
  /// be useful without mixing it with a rejected view.
  LiveLabelOcrConsensusResult addFrame(String recognizedText) {
    _processedFrameCount++;
    final parsed = _parseFrame(recognizedText);
    if (parsed.lossReasons.isNotEmpty) {
      _resetCandidate();
      _rejectedFrameReasons = Set.unmodifiable(parsed.lossReasons);
      return result;
    }

    if (_rejectedFrameReasons.isNotEmpty) {
      _resetCandidate();
      _rejectedFrameReasons = const {};
    }

    final capacityLoss = _capacityLossFor(parsed.lines);
    if (capacityLoss != null) {
      _resetCandidate();
      _rejectedFrameReasons = {capacityLoss};
      return result;
    }

    final lastAcceptedFrame = _lastAcceptedFrame;
    if (lastAcceptedFrame != null &&
        !_hasMeaningfulOverlap(lastAcceptedFrame.lines, parsed.lines)) {
      _resetCandidate();
      _freshCandidateAfterDisconnection = true;
    }

    _acceptedFrameCount++;
    final frame = _LiveOcrFrame(
      id: _processedFrameCount,
      lines: parsed.lines,
    );
    _recentFrames.add(frame);
    if (_recentFrames.length > recentFrameLimit) {
      _recentFrames.removeAt(0);
    }
    _lastAcceptedFrame = frame;
    for (final line in frame.lines) {
      final observed = _observedLines.putIfAbsent(
        line.key,
        () {
          _observedCharacterCount += line.text.length;
          return _ObservedLiveOcrLine(text: line.text, key: line.key);
        },
      );
      // The proof only needs two independent source frames per line. Retaining
      // more identifiers would make a long-running camera stream unbounded.
      if (observed.supportingFrameIds.length < minimumMatchingFrames) {
        observed.supportingFrameIds.add(frame.id);
      }
      if (observed.supportingFrameIds.length < minimumMatchingFrames ||
          observed.isStable ||
          _omittedStableKeys.contains(observed.key)) {
        continue;
      }
      final separatorLength = _stableLines.isEmpty ? 0 : 1;
      if (_stableCharacterCount + separatorLength + observed.text.length >
          LabelOcrConsensus.maximumTotalCharacters) {
        _omittedStableKeys.add(observed.key);
        continue;
      }
      observed.isStable = true;
      _stableLines.add(observed);
      _stableCharacterCount += separatorLength + observed.text.length;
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
      if (line.tokenCount < minimumOverlapTokens ||
          !previousKeys.contains(line.key)) {
        continue;
      }
      overlapCount++;
      if (overlapCount >= minimumOverlappingLines) return true;
    }
    return false;
  }

  LabelCompletenessReason? _capacityLossFor(List<_LiveOcrLine> lines) {
    final newLines = lines
        .where((line) => !_observedLines.containsKey(line.key))
        .toList(growable: false);
    if (_observedLines.length + newLines.length > maximumObservedLines) {
      return LabelCompletenessReason.ocrLineLimitReached;
    }
    final newCharacters = newLines.fold<int>(
      0,
      (count, line) => count + line.text.length,
    );
    if (_observedCharacterCount + newCharacters > maximumObservedCharacters) {
      return LabelCompletenessReason.ocrCharacterLimitReached;
    }
    return null;
  }

  /// Records a camera/OCR failure that had no usable text payload.
  ///
  /// Platform callers should use this instead of manufacturing an empty text
  /// line when recognition itself fails. It follows the same fail-closed reset
  /// behavior as an empty OCR result.
  LiveLabelOcrConsensusResult recordUnreadableFrame() => addFrame('');

  LiveLabelOcrConsensusResult get result {
    final text = _stableLines.map((line) => line.text).join('\n');
    final stableTokenCount = _stableLines.fold<int>(
      0,
      (count, line) => count + line.tokenCount,
    );
    final totalTokenCount = _observedLines.values.fold<int>(
      0,
      (count, line) => count + line.tokenCount,
    );
    final pendingLineCount = _observedLines.values
        .where((line) => !line.isStable && !_omittedStableKeys.contains(line.key))
        .length;
    final supportingFrameCount = _stableLines
        .expand((line) => line.supportingFrameIds)
        .toSet()
        .length;
    final boundaries = LabelCompletenessEvaluator.detectIngredientListBoundaries(
      text,
    );
    final reasons = <LabelCompletenessReason>{..._rejectedFrameReasons};
    if (_freshCandidateAfterDisconnection && _acceptedFrameCount == 1) {
      reasons.add(LabelCompletenessReason.disconnectedOcrFrames);
    }
    if (text.isEmpty) {
      reasons.add(LabelCompletenessReason.noReadableText);
    }
    if (supportingFrameCount < LabelCompletenessEvaluator.minimumAcceptedViews) {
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
    if (_omittedStableKeys.isNotEmpty) {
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
      omittedStableLineCount: _omittedStableKeys.length,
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
    final canonical = LabelCompletenessEvidence.canonicalizeText(recognizedText);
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
    _stableLines.clear();
    _omittedStableKeys.clear();
    _lastAcceptedFrame = null;
    _proofCapturedAt = null;
    _freshCandidateAfterDisconnection = false;
    _acceptedFrameCount = 0;
    _stableCharacterCount = 0;
    _observedCharacterCount = 0;
  }

  static String _newSessionId() {
    _nextSessionOrdinal++;
    return 'live-${DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36)}-$_nextSessionOrdinal';
  }

  String _lineKey(String line) =>
      line.toLowerCase().replaceAll(RegExp(r'[\s.,:;|/\\_\-–—]+'), '');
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

class _ObservedLiveOcrLine {
  _ObservedLiveOcrLine({required this.text, required this.key})
    : tokenCount = LabelCompletenessEvaluator.countVisibleTokens(text);

  final String text;
  final String key;
  final int tokenCount;
  final Set<int> supportingFrameIds = {};
  var isStable = false;
}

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
