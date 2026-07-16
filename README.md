# CarePilot

CarePilot is a local-first health copilot for iOS and Android. It combines
nutrition, medication schedules, activity, and recovery without a CarePilot
account or backend. Personal data is stored in an encrypted on-device database.

## Implemented MVP foundation

- Local onboarding, calorie-free mode, manual/text meal capture, copied meals,
  barcode scanning, and confirmed manufacturer-label entry.
- Optional consent-gated Open Food Facts lookup; otherwise the app has no
  runtime network path and no account, telemetry, or CarePilot backend.
- Medication/supplement schedules, local reminders, intake documentation, and
  fail-closed safety assessments when no current licensed rule pack exists.
- Read-only HealthKit and Health Connect bridges, provenance validation,
  duplicate preservation, canonical records, and per-metric source preference.
- Deterministic Today recommendations and a local seven-day report.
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
Open Food Facts access and the optional local app lock are both off until the
user enables them on the device. Device-local consent is not transferred in a
backup.

The bundled food and safety data are development fixtures. A public release is
blocked until licensed nutrition and clinically maintained medication data have
passed legal and professional review. See `docs/architecture.md`,
`docs/data-pack-format.md`, and `docs/release-gates.md`.
