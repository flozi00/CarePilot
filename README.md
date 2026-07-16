# CarePilot

CarePilot is a local-first health copilot for iOS and Android. It combines
nutrition, medication schedules, activity, and recovery without a CarePilot
account or backend. Personal data is stored in an encrypted on-device database.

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
