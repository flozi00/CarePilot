# Capi

**Capi—short for Selfcare-Copilot—is your private, local-first self-care
copilot for iOS and Android.**
It helps adults record and organize everyday nutrition, routines, medication
schedules entered by the user, activity, recovery, and other personal
information without a Capi account or backend. Personal data is stored in an
encrypted on-device database.

Capi is self-care software, not healthcare. Its intended purpose and public
claim boundaries are documented in [BRAND.md](BRAND.md) and
[DISCLAIMER.md](DISCLAIMER.md).

## Public-benefit commitment

Capi is not a commercial product or paid service. It is built for the
common good: everyone should be able to use it without subscriptions, paywalls,
advertising, data sales, paid support, or other monetization. The upstream
project will not introduce those practices.

Capi does not operate a service on a user's behalf. A user may optionally
connect an OpenAI-compatible vision model running on a private address, such as
Ollama or LM Studio, or configure an independent third-party BYOK endpoint. Any
cost or terms of a separate service belong to its operator, not to Capi.

> [!WARNING]
> Capi is a pre-release self-care project. It is not a healthcare service,
> medical device, clinical decision-support system, or emergency service. It is
> not intended to diagnose, prevent, monitor, predict, treat, or alleviate any
> disease or injury. Never use it to make or change a medical decision. Outputs
> can be incomplete, outdated, or wrong; consult an appropriately qualified
> professional. See the [full safety and legal disclaimer](DISCLAIMER.md).

Publishing this source repository is separate from distributing an installable
self-care app. The repository is open source, but the binary-release gates for
data quality, privacy, intended-purpose claims, real-device testing, and legal review
remain blocking.

## Implemented MVP foundation

- Local onboarding, indexed on-device food and substance search, calorie-free
  mode, manual/text meal capture, meal slots, favorites, recents, serving
  shortcuts, copied meals, barcode scanning, and confirmed manufacturer-label
  entry. The offline food index combines USDA FNDDS with Germany's BLS 4.0;
  duplicate generic names are collapsed and BLS is preferred for equal German
  matches.
- Shopping Guard scan reviews can be saved only by an explicit tap to a capped
  local history, with individual/complete deletion and encrypted-backup
  coverage. Saving a review never adds a food or diary entry.
- Optional, independently consent-gated direct catalog lookups: scanned
  GTIN-only Open Food Facts barcode lookup; debounced live Open Food Facts
  food-text results after three typed characters; RxNorm identity search; and
  NIH Dietary Supplement Label Database (DSLD) search with a separately
  selected label detail. The three free-text consents are device-local and
  excluded from backups. RxNorm
  and DSLD do not run while typing; all return reviewable candidates rather
  than advice, and can fill editable local food or product-name fields only
  after selection.
  They never fill a dose, schedule, or safety conclusion, and persist nothing
  until the person explicitly confirms a local entry. Together with the
  separately enabled local-or-BYOK vision extractor, these are the only runtime
  network routes; there is no account, telemetry, or Capi backend.
- Medication/supplement schedules, optional “with food” plan notes, local
  reminders, intake documentation, structured aliases/class flags, and
  fail-closed safety assessments when no current licensed rule pack exists.
- Read-only HealthKit and Health Connect bridges, provenance validation,
  duplicate preservation, canonical records, and per-metric source preference.
  WHOOP may be imported indirectly only when its app exposes data through one
  of these system stores, including shared respiratory-rate and blood-oxygen
  records. WHOOP Recovery and Strain scores are not exposed by those stores.
  Direct WHOOP OAuth is excluded from the serverless build because its current
  flow requires a confidential client secret.
- Deterministic Today self-care prompts, selected-range local summaries, and
  CSV exports for meals, weight, labs, body measurements, and cycle records.
- On-device photo OCR with a bounded local consensus from up to three label
  views, label candidates, photo-barcode detection, and on-device
  speech-to-text with mandatory confirmation.
- Optional structured meal-photo extraction through a user-configured local
  OpenAI-compatible vision model (including Ollama or LM Studio) or a BYOK
  HTTPS endpoint. The JPEG itself is analyzed, OCR is supporting context, a
  payload preview is mandatory, and no profile, medication, lab, or wearable
  data is attached. Local HTTP is accepted only for loopback, link-local, and
  private-network addresses and never receives the stored external API key.
- Local recipes, pantry quantities and shopping lists, fourteen-day
  micronutrient source trends, manual workouts, strength sets, RPE, medication
  observations, and manually transcribed laboratory values.
- Inclusive cycle tracking for bleeding, symptoms, overall symptom intensity,
  and optional notes, with encrypted local history and cautious on-device
  comparisons against logged meals, manual workouts, sleep, and resting heart
  rate. Comparisons require coverage in both groups and are never presented as
  causes or predictions.
- Water logging with optional water, meal-documentation, and weekly weigh-in
  reminders; manual weight and body-measurement entries with a neutral local
  trend summary; an editable energy-needs estimate with training/rest-day
  targets; and a local weekly recipe-plan draft that never logs or buys
  anything automatically. The conservative fasting-window display and opt-in
  private documentation overview remain optional. None of these features
  prescribe fasting, nutrition, or medication changes.
- German and English app-shell and medication workflows use the typed
  localization pipeline; safety wording keeps the same no-dose-advice boundary
  in both languages.
- Signed offline safety-pack import with a build-pinned Ed25519 public key. Rule
  packs are excluded from backups so restore cannot bypass verification.
- Explicitly shared plaintext self-care summaries whose temporary files are
  removed after the platform share flow returns.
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

Android release builds require the dedicated private upload key through secure
environment variables or the ignored `android/key.properties` file. See
`docs/google-play-release.md` for the existing signing-key identity, build
commands, release checks, and Play Console handoff. No keystore, password, or
other signing credential belongs in this repository.
Open Food Facts GTIN barcode lookup, Open Food Facts typed food-text search,
RxNorm identity lookup, NIH DSLD supplement-label lookup, external BYOK
analysis, and the optional local app lock are off until the user enables each
feature on the device. The barcode feature remains separate from the three
free-text catalog consents. External analysis is also confirmed for every
image. Device-local consent and credentials are not transferred in a backup.

Capi release builds keep `CARE_PILOT_RULE_PUBLIC_KEY` unset. Enabling a
clinical rule pack would change the intended purpose and is outside the Capi
product boundary; it requires a separate product and regulatory decision.

The Android application ID is `net.flozi.capi`. Google Play treats it as
permanent after the first upload.

The app bundles 12,021 offline food-composition entries in one local index:
4,996 survey foods derived from USDA FoodData Central FNDDS 2021–2023
(published October 2024, CC0 1.0), plus 7,025 foods derived from the Max
Rubner-Institut's German Bundeslebensmittelschlüssel (BLS) 4.0 (2025,
CC BY 4.0). BLS supplies source-authored German and English names and supported
macro- and micronutrients. The generated subsets require complete core
nutrients and exclude infant, medical, enteral, supplement, and
meal-replacement records; the FNDDS subset additionally excludes restaurant,
fast-food, and school-meal records. Some USDA descriptions retain named
products, but neither offline source is a current branded-product or barcode
database. No ingredient, allergen, trace, or clinical safety conclusion is
inferred. The catalogs are not clinically or nutrition reviewed. Distribution
of a public binary is still blocked until the applicable nutrition, legal,
intended-purpose, and professional review gates have passed. See
`docs/architecture.md`, `docs/data-pack-format.md`,
`docs/release-gates.md`, and the `docs/open-source-release-checklist.md`
decision record.

Medication and supplement entry also includes a pinned, offline U.S. RxNorm
identity-name index. It improves on-device autocomplete only: an RxNorm match
is visibly marked as identity-only, requires confirmation before saving, and
never supplies a dose, timing, medication class, ATC code, interaction, or
safety result. The small Capi-curated catalog remains the only local
source that can participate in the safety-resolution path. Its exact public
source responses are versioned under `tool/data/rxnorm/2026-07-06/`; from a
clean checkout, verify the generated bundle with:

```sh
dart run tool/generate_rxnorm_substance_catalog.dart --check
```

See `THIRD_PARTY_NOTICES.md` for the snapshot provenance and attribution.

## Open-source project

Capi is licensed under the [Apache License 2.0](LICENSE). The license
includes an "AS IS" warranty disclaimer and a limitation of liability, subject
to mandatory law. It does not grant permission to use the Capi name or
brand to imply endorsement of an unofficial build; see [TRADEMARKS.md](TRADEMARKS.md).

The public-benefit commitment above applies to the upstream Capi project.
Independent distributors remain responsible for their own builds and must not
present them as upstream Capi or imply its endorsement.

- Read [PRIVACY.md](PRIVACY.md) before changing data flows or distributing a
  binary.
- Review [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) before building or
  redistributing dependencies, data, or assets.
- Follow [CONTRIBUTING.md](CONTRIBUTING.md) and sign commits under the Developer
  Certificate of Origin.
- Report vulnerabilities privately through [SECURITY.md](SECURITY.md). Never
  post real health data, credentials, keys, or backups in an issue.
- Community support boundaries are documented in [SUPPORT.md](SUPPORT.md).

Forks and independent distributors are responsible for their own product name,
intended purpose, claims, privacy notice, legal identity, regulatory status,
support, incident response, signing, updates, and store declarations.
