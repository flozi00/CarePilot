import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses a full-screen result frame only for red and green outcomes', () {
    for (final verdict in <LiveLabelScanSafetyVerdict>[
      LiveLabelScanSafetyVerdict.conflict,
      LiveLabelScanSafetyVerdict.noListedAllergens,
    ]) {
      expect(
        liveLabelScanResultFrameVerdict(LiveLabelScanSafety(verdict: verdict)),
        verdict,
      );
    }
    for (final verdict in <LiveLabelScanSafetyVerdict>[
      LiveLabelScanSafetyVerdict.unclear,
      LiveLabelScanSafetyVerdict.notConfigured,
    ]) {
      expect(
        liveLabelScanResultFrameVerdict(LiveLabelScanSafety(verdict: verdict)),
        isNull,
      );
    }
  });

  test('uses green as the live no-match tracking state', () {
    expect(
      liveLabelScanShowsNoMatchSoFar(
        const LiveLabelScanSafety(verdict: LiveLabelScanSafetyVerdict.unclear),
      ),
      isTrue,
    );
    expect(
      liveLabelScanShowsNoMatchSoFar(
        const LiveLabelScanSafety(
          verdict: LiveLabelScanSafetyVerdict.noListedAllergens,
        ),
      ),
      isTrue,
    );
  });

  test('does not show green for conflicts, ambiguity, or no profile', () {
    expect(
      liveLabelScanShowsNoMatchSoFar(
        const LiveLabelScanSafety(
          verdict: LiveLabelScanSafetyVerdict.conflict,
          matchedTerms: {'milk'},
        ),
      ),
      isFalse,
    );
    expect(
      liveLabelScanShowsNoMatchSoFar(
        const LiveLabelScanSafety(
          verdict: LiveLabelScanSafetyVerdict.unclear,
          hasPotentialMatch: true,
        ),
      ),
      isFalse,
    );
    expect(
      liveLabelScanShowsNoMatchSoFar(
        const LiveLabelScanSafety(
          verdict: LiveLabelScanSafetyVerdict.notConfigured,
        ),
      ),
      isFalse,
    );
  });
}
