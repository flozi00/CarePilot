# Google Play release

This runbook covers the technical Android release path. It does not replace the
legal, intended-purpose, privacy, device-QA, and operator sign-offs in
`release-gates.md` and `open-source-release-checklist.md`.

## Permanent app identity

- Application ID and Kotlin namespace: `net.flozi.capi`
- Launcher name: `Capi`
- Play listing title: `Capi – Selfcare-Copilot`
- Minimum Android version: API 28
- Compile and target Android version: API 36 with the pinned Flutter SDK
- Version source: the `version` field in `pubspec.yaml`
- First internal-test version: `0.1.1+2` (version name `0.1.1`, version code `2`)

Google Play does not allow an application ID to be changed after the first
artifact is uploaded. Keep `net.flozi.capi` for every release.

## Upload key for this app

Use the existing dedicated upload key for every future Play upload. Do not
create a new key for a normal update and never use the debug key.

- Keystore on the release Mac:
  `~/Library/Application Support/CarePilot/release/carepilot-upload.jks`
- Alias: `upload`
- Password and keystore backup: 1Password item
  `CarePilot – Google Play Upload-Key`
- Certificate SHA-256:
  `02:41:0A:3F:55:EE:DC:54:AB:C8:EF:A4:3C:3A:35:55:C0:C0:CA:91:7E:00:2B:E1:D6:4F:AE:7E:02:8C:8C:BE`
- Certificate SHA-1:
  `48:1A:E5:A0:F3:BB:C8:62:47:2A:3C:0F:82:AD:8B:2A:08:4F:77:B6`

Google Play App Signing keeps the app-signing key. This local key is only the
upload key used to authenticate new bundles to Google. Back up the keystore
and its password in 1Password and in one tested offline backup. A Git clone
does not contain either item. After restoring the keystore attachment from
1Password, place it at the path above and run `chmod 600` on the file.

## One-time upload-key setup

The signing key retains its legacy pre-rebrand filesystem and secret-manager
names. Those private technical identifiers are not public product branding and
must not be renamed without a coordinated signing migration.

The setup is already complete on the release Mac. The following command is
only for disaster recovery or a different app, not for a routine Capi
update. Use Play App Signing and keep a separate upload key under the
publisher's control:

```sh
keytool -genkeypair -v \
  -keystore /private/secure/path/carepilot-upload.jks \
  -storetype JKS \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

On a non-macOS release machine, copy `android/key.properties.example` to the
ignored `android/key.properties`, replace all placeholders, and use the
absolute keystore path. The Gradle build also accepts the
`CARE_PILOT_UPLOAD_*` environment variables used below, so the release Mac
does not need a plaintext password file. Release tasks fail closed when
signing is missing or incomplete; debug builds do not require an upload key.

## Versioning

Before every later upload, change `version` in `pubspec.yaml`, for example:

```yaml
version: 0.1.2+3
```

The value before `+` is the user-visible version name. The integer after `+`
is the Play version code and must be higher than every version code previously
uploaded for `net.flozi.capi`. Commit the version change before building.

## Build and verify

From a clean release commit on the release Mac:

```zsh
flutter clean
flutter pub get
dart format --output=none --set-exit-if-changed lib test pigeons
flutter analyze
flutter test

read -s "upload_password?1Password upload-key password: "
echo

CARE_PILOT_UPLOAD_STORE_FILE="$HOME/Library/Application Support/CarePilot/release/carepilot-upload.jks" \
CARE_PILOT_UPLOAD_STORE_PASSWORD="$upload_password" \
CARE_PILOT_UPLOAD_KEY_ALIAS=upload \
CARE_PILOT_UPLOAD_KEY_PASSWORD="$upload_password" \
flutter build appbundle --release

unset upload_password

jarsigner -verify -verbose -certs \
  build/app/outputs/bundle/release/app-release.aab
shasum -a 256 build/app/outputs/bundle/release/app-release.aab
```

Capi release builds intentionally have no `CARE_PILOT_RULE_PUBLIC_KEY`.
Medication features are limited to user-entered record-keeping and reminders;
they do not determine safety or provide clinical decision support. Enabling a
clinical rule pack would change the intended purpose and is outside the Capi
product boundary. It requires a separate product, regulatory analysis, claims,
branding, and release decision.

Archive the release commit, version, AAB checksum, upload certificate
fingerprint, dependency/SBOM evidence, signing logs, and completed decision
record. Test the same AAB through Google Play's internal testing track before
any wider rollout.

## Play Console upload

1. Open `Capi – Selfcare-Copilot` and select **Testen > Interner Test**.
2. Create a release and keep Google Play App Signing enabled.
3. Upload
   `build/app/outputs/bundle/release/app-release.aab`.
4. Add release notes, review warnings, and save the release.
5. Add named internal testers before starting the internal rollout.

Uploading or saving a release is not the same as publishing it. Do not promote
the bundle to a closed, open, or production track until every blocking gate
below has recorded evidence and sign-off.

## Play Console declarations

Complete these against the exact signed AAB:

- Enroll in Play App Signing and register the upload certificate.
- Complete developer verification, app access, ads, target audience, content
  rating, Data safety, and Health apps declarations.
- Publish a stable, public, non-geofenced HTML privacy-policy URL and expose
  the same policy from the app. The repository privacy document still contains
  operator-dependent release blockers and is not itself a deployable URL.
- State that Capi is for personal self-care organization only, does not provide
  healthcare or medical advice, is not a medical device or emergency service,
  and must not be used to make or change a medical decision.
- Declare every Health Connect permission requested by the AAB and explain the
  direct user benefit. The current read-only permissions cover steps,
  exercise, active calories, sleep, heart rate, resting heart rate, heart-rate
  variability, height, weight, body fat, respiratory rate, and oxygen
  saturation.
- Complete every applicable Google Play Health apps declaration accurately.
  Platform form categories do not change Capi's self-care-only intended
  purpose. Have the final selection reviewed against the exact binary, store
  claims, and intended markets.
- Reconcile camera, microphone, notifications, biometrics, boot receiver,
  network access, optional external-provider transfers, local encrypted
  storage, export, deletion, and backup behavior with the Data safety form and
  in-app disclosures.

Do not promote beyond internal testing until every blocking item in
`release-gates.md` and `open-source-release-checklist.md` has an owner,
evidence, and recorded sign-off.
