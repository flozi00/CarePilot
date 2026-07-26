# Capi website image QA

## Evidence

- Source visual truth: `/var/folders/6f/9w39gtbd7lsc4v830w_dzksr0000gn/T/codex-clipboard-9e373156-a797-46ca-acf7-7d07abf7e77b.png`
- Browser-rendered implementation: `artifacts/audit/02-after-screens-desktop.jpg`
- Normalized comparison: `artifacts/audit/09-normalized-before-after-vertical.png`
- Supporting captures:
  - `artifacts/audit/03-after-hero-desktop.jpg`
  - `artifacts/audit/04-after-hero-mobile.jpg`
  - `artifacts/audit/05-after-screens-mobile.jpg`
  - `artifacts/audit/06-document-page-desktop.jpg`
- Desktop viewport: 1262 × 796 CSS px.
- Mobile viewport: 390 × 844 CSS px.
- State: English landing page, product-preview anchor, default light theme.
- Source pixels: 2524 × 1592, representing the 1262 × 796 viewport at 2× density.
- Implementation pixels: 1262 × 796 from the in-app browser screenshot API. The page reported `devicePixelRatio: 2`; the screenshot API returned CSS-pixel dimensions.
- Density normalization: the local before and after captures use the same 1262 × 796 output dimensions. The supplied 2× source was also downsampled to 1262 × 796 for comparison.

## Findings

The first browser pass found two actionable issues:

- [P1] Embedded app screenshots were severely stretched.
  - Location: hero phone previews and `#screens .shot-frame img`.
  - Evidence: each gallery image rendered at 178.5 × 1920 CSS px even though the source assets are 1080 × 1920. The explicit HTML height remained active after CSS reduced the width.
  - Impact: text and controls inside the screenshots were distorted and unreadable.
  - Fix: set responsive images to `height: auto` so intrinsic width and height define the 9:16 ratio while CSS scales both dimensions together.

- [P2] Default figure margins made the gallery unnecessarily narrow.
  - Location: `#screens .shot`.
  - Evidence: every figure retained the browser default `17px 40px` margin, reducing the image width from the available 276.5 px card track to 178.5 px.
  - Impact: the already dense app screenshots were smaller and harder to scan.
  - Fix: reset `.shot` to `margin: 0`.

## Post-fix comparison

- Full-view evidence: `artifacts/audit/09-normalized-before-after-vertical.png` shows the same desktop viewport before and after the fix.
- Focused image evidence: the desktop gallery now renders every app screenshot at 258.5 × 459.55 CSS px, exactly 9:16, inside evenly spaced 276.5 px cards.
- Hero evidence: the untransformed image boxes compute to 316 × 561.77 CSS px, exactly 9:16. The visible bounding boxes differ only because the existing phone cards are intentionally rotated.
- Mobile evidence: gallery screenshots render at 272.27 × 484.04 CSS px, exactly 9:16, inside the existing horizontal rail.
- Fonts and typography: page typography is unchanged; text inside the raster screenshots is no longer geometrically distorted.
- Spacing and layout rhythm: figure margins are normalized, all four desktop cards share equal widths, and the mobile rail retains its intended scroll hint.
- Colors and visual tokens: unchanged and consistent with the existing Capi palette.
- Image quality and asset fidelity: all four supplied 1080 × 1920 screenshots remain sharp, uncropped, and proportionally scaled. No assets were replaced or regenerated.
- Copy and content: unchanged in both languages.
- Responsiveness: all 10 public pages were checked at 1262 px and 390 px widths. No document-level horizontal overflow was present.
- Primary interactions: desktop navigation, mobile navigation, language switching, and the screenshot rail were exercised.
- Browser console: no warnings or errors were observed.

## Comparison history

1. Initial pass: blocked by the P1 fixed-height distortion and P2 default figure margins.
2. Fix applied: responsive image height and gallery figure margin corrected.
3. Post-fix pass: no remaining P0, P1, or P2 visual findings.

## Follow-up polish

No P3 changes are required for this fix.

final result: passed
