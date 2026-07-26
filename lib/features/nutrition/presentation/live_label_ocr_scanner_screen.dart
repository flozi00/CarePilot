// Compatibility facade for the live label scanner public API. The
// implementation shares a private library with the live-proof issuer so
// ordinary application code cannot mint proof from arbitrary OCR strings.
export '../domain/live_label_ocr_consensus.dart'
    show
        LiveLabelOcrScan,
        LiveLabelOcrScannerScreen,
        LiveLabelScanSafety,
        LiveLabelScanSafetyVerdict,
        liveLabelScanResultFrameVerdict,
        liveLabelScanShowsNoMatchSoFar,
        liveLabelScanStatus;
