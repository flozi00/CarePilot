# Google Play release

This runbook covers the technical Android release path. It does not replace the
legal, clinical, privacy, device-QA, and operator sign-offs in
`release-gates.md` and `open-source-release-checklist.md`.

## Permanent app identity

- Application ID and Kotlin namespace: `net.flozi.capi`
- Launcher name: `Capi`
- Suggested Play listing title: `Capi – Care Pilot`
- Minimum Android version: API 28
- Compile and target Android version: API 36 with the pinned Flutter SDK
- Version source: the `version` field in `pubspec.yaml`

Google Play does not allow an application ID to be changed after the first
artifact is uploaded. Confirm `net.flozi.capi` before creating the Play app.

## One-time upload-key setup

Use Play App Signing and keep a separate upload key under the publisher's
control. Create the upload keystore outside the repository:

```sh
keytool -genkeypair -v \
  -keystore /private/secure/path/capi-upload-keystore.jks \
  -storetype JKS \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

Copy `android/key.properties.example` to `android/key.properties`, replace all
placeholders, and use the absolute keystore path. Both `key.properties` and
keystore files are ignored by Git. Store the keystore and its passwords in the
publisher's credential manager and maintain a tested offline backup. Do not
share them in issues, chat, CI logs, or source control.

Release tasks fail closed when signing is missing or incomplete. Debug builds
do not require the upload key.

## Build and verify

From a clean release commit:

```sh
flutter clean
flutter pub get
dart format --output=none --set-exit-if-changed lib test pigeons
flutter analyze
flutter test
flutter build appbundle --release \
  --dart-define=CARE_PILOT_RULE_PUBLIC_KEY=BASE64_PUBLIC_KEY
jarsigner -verify -verbose -certs \
  build/app/outputs/bundle/release/app-release.aab
```

The `CARE_PILOT_RULE_PUBLIC_KEY` value must be the licensed clinical-pack
vendor key approved for that exact release. If no approved clinical pack is
being distributed, the product behavior and store claims must continue to
reflect that safety remains unassessed.

Archive the release commit, version, AAB checksum, upload certificate
fingerprint, dependency/SBOM evidence, signing logs, and completed decision
record. Test the same AAB through Google Play's internal testing track before
any wider rollout.

## Play Console declarations

Complete these against the exact signed AAB:

- Enroll in Play App Signing and register the upload certificate.
- Complete developer verification, app access, ads, target audience, content
  rating, Data safety, and Health apps declarations.
- Publish a stable, public, non-geofenced HTML privacy-policy URL and expose
  the same policy from the app. The repository privacy document still contains
  operator-dependent release blockers and is not itself a deployable URL.
- Include the required store disclaimer that the app is not a medical device,
  does not diagnose, treat, cure, or prevent medical conditions, and does not
  replace a healthcare professional, unless qualified review establishes a
  different regulated status.
- Declare every Health Connect permission requested by the AAB and explain the
  direct user benefit. The current read-only permissions cover steps,
  exercise, active calories, sleep, heart rate, resting heart rate, heart-rate
  variability, height, weight, body fat, respiratory rate, and oxygen
  saturation.
- Select every applicable health feature, including activity and fitness,
  nutrition and weight management, sleep management, and medication and
  treatment management. Have the final selection reviewed against the exact
  store claims and intended markets.
- Reconcile camera, microphone, notifications, biometrics, boot receiver,
  network access, optional external-provider transfers, local encrypted
  storage, export, deletion, and backup behavior with the Data safety form and
  in-app disclosures.

Do not promote beyond internal testing until every blocking item in
`release-gates.md` and `open-source-release-checklist.md` has an owner,
evidence, and recorded sign-off.
