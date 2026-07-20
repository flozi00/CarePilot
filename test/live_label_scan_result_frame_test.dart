import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses a full-screen result frame only for red and green outcomes', () {
    for (final verdict in <LiveLabelScanSafetyVerdict>[
      LiveLabelScanSafetyVerdict.conflict,
      LiveLabelScanSafetyVerdict.noListedAllergens,
    ]) {
      expect(
        liveLabelScanResultFrameVerdict(
          LiveLabelScanSafety(verdict: verdict),
        ),
        verdict,
      );
    }
    for (final verdict in <LiveLabelScanSafetyVerdict>[
      LiveLabelScanSafetyVerdict.unclear,
      LiveLabelScanSafetyVerdict.notConfigured,
    ]) {
      expect(
        liveLabelScanResultFrameVerdict(
          LiveLabelScanSafety(verdict: verdict),
        ),
        isNull,
      );
    }
  });
}
