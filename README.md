# CarePilot

CarePilot is a local-first health copilot for iOS and Android. It combines
nutrition, medication schedules, activity, and recovery without a CarePilot
account or backend. Personal data is stored in an encrypted on-device database.

## Implemented MVP foundation

- Local onboarding, calorie-free mode, manual/text meal capture, copied meals,
  barcode scanning, and confirmed manufacturer-label entry.
- Optional consent-gated Open Food Facts lookup. Together with the separately
  enabled BYOK image extractor, this is the only runtime network functionality;
  there is no account, telemetry, or CarePilot backend.
- Medication/supplement schedules, local reminders, intake documentation, and
  fail-closed safety assessments when no current licensed rule pack exists.
- Read-only HealthKit and Health Connect bridges, provenance validation,
  duplicate preservation, canonical records, and per-metric source preference.
  WHOOP may be imported indirectly only when its app exposes data through one
  of these system stores. Direct WHOOP OAuth is excluded from the serverless
  build because its current flow requires a confidential client secret.
- Deterministic Today recommendations and a local seven-day report.
- On-device photo OCR, label candidates, photo-barcode detection, and
  on-device speech-to-text with mandatory confirmation.
- Optional per-request BYOK image extraction through a user-configured HTTPS
  endpoint. A payload preview is mandatory and no profile, medication, lab, or
  wearable data is attached.
- Local recipes, pantry quantities, fourteen-day micronutrient source trends,
  manual workouts, strength sets, RPE, medication observations, and manually
  transcribed laboratory values.
- Signed offline safety-pack import with a build-pinned Ed25519 public key. Rule
  packs are excluded from backups so restore cannot bypass verification.
- Explicitly shared plaintext health reports whose temporary files are removed
  after the platform share flow returns.
- SQLCipher storage, non-synchronizing device key, app lock, protected app
  previews, crypto-erasure, and password-encrypted manual backup/restore.

## Development

Requirements: Flutter 3.44.6, Xcode with an iOS 16+ SDK, and JDK 17 with the
Android SDK (API 28+). Then run:

```sh
flutter pub get
flutter analyze
flutter test
```

Build native debug artifacts with:

```sh
flutter build apk --debug
flutter build ios --debug --no-codesign
```

There is intentionally no release signing configuration in this repository.
Open Food Facts access, external BYOK analysis, and the optional local app lock
are off until the user enables them on the device. External analysis is also
confirmed for every image. Device-local consent and credentials are not
transferred in a backup.

Production builds that accept clinical data packs must pin the licensed
vendor's base64 Ed25519 public key:

```sh
flutter build ios --dart-define=CARE_PILOT_RULE_PUBLIC_KEY=BASE64_PUBLIC_KEY
flutter build appbundle --dart-define=CARE_PILOT_RULE_PUBLIC_KEY=BASE64_PUBLIC_KEY
```

The bundled food and safety data are development fixtures. A public release is
blocked until licensed nutrition and clinically maintained medication data have
passed legal and professional review. See `docs/architecture.md`,
`docs/data-pack-format.md`, and `docs/release-gates.md`.
