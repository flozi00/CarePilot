# CarePilot architecture

CarePilot is a local-first Flutter application. There is no CarePilot account,
backend, telemetry endpoint, analytics SDK, or automatic backup. The application
must retain its core behavior with networking disabled.

## Trust boundaries

1. Flutter owns the UI, domain model, encrypted repository, deterministic
   recommendation pipeline, backup format, and consent state.
2. Swift and Kotlin expose read-only HealthKit and Health Connect adapters over
   generated Pigeon interfaces. Health records keep their origin and external
   identifier so imports can be deduplicated without discarding originals.
3. SQLCipher stores personal data. A random 256-bit database key is held in the
   non-synchronizing device keystore/keychain and is never part of an export.
4. Open Food Facts is disabled by default and receives only a user-initiated
   GTIN lookup. An optional BYOK image extractor is separately disabled by
   default. It requires a user-configured HTTPS endpoint, a device-only key, a
   per-image payload preview, and explicit confirmation. Profile, medication,
   lab, and wearable data are never attached to either request.
5. Medication safety is fail-closed. Without a current, signed, licensed rule
   pack, CarePilot can document schedules and reminders but reports safety as
   not reliably assessable. Text generation cannot assign clinical severity.

## Local modules

- `core/domain`: immutable domain values, deduplication, safety rules, and
  recommendation ranking.
- `core/storage`: SQLCipher schema, migrations, repository, provenance, and
  content-minimized audit events.
- `core/security`: database-key handling, authenticated backups, signed data
  pack verification, temporary plaintext health reports, external API
  credentials, and optional device authentication.
- `core/native`: generated Pigeon API and Flutter-side health adapter.
- `features`: onboarding, capture, nutrition, medication, activity, today,
  trends, and local settings.

The application is a modular monolith. Feature code calls the repository and
domain services through Riverpod providers; no feature owns a second database
or a hidden network client.

## Storage and deletion

The schema stores quantities as a numeric value and normalized unit. Estimated
nutrition may use minimum and maximum values. Imported records carry type,
source, external ID, timestamps, confidence, confirmation state, and an
optional canonical ID.

System backup is disabled on both platforms. Full reset deletes the keystore
entry before database and sidecar files, providing crypto-erasure even if a
filesystem block cannot immediately be overwritten. Device-local consent and
app-lock settings are excluded from portable backups and survive imports.
Clinical safety packs are also excluded: they can enter the database only
through signature, manifest, validity-window, and payload validation.

Images selected for OCR are held only for the active capture flow and are not
inserted into the database. OCR and barcode detection run on-device. Optional
external extraction returns editable candidates; the user must map every
included candidate to a local food and confirm its amount before persistence.

Portable `.carepilot-backup` files contain versioned JSON encrypted with
AES-256-GCM. Their key is derived from a user passphrase using Argon2id. Import
validates format, bounded KDF parameters, authenticated ciphertext, and table
shape before replacing data inside one database transaction.

## Recommendation pipeline

The deterministic pipeline normalizes data, scores quality, calculates daily
and rolling gaps, creates candidate actions, applies safety and personal
exclusions, then ranks the remaining actions. Output is limited to one primary
action and two alternatives. Priority order is:

1. unresolved safety risk;
2. due documented medication schedule;
3. recurring wellness boundary or insufficient data;
4. nutrition;
5. appropriate activity or recovery.

Every saved recommendation contains its explanation, source labels,
limitations, and generation time. Correlations are not presented as causes.

## Platform constraints

- Minimum iOS version: 16. HealthKit is read-only and the app switcher is
  obscured while inactive.
- Minimum Android version: API 28. Health Connect is read-only, backups are
  excluded, and `FLAG_SECURE` prevents screenshots and recent-app previews.
- WHOOP is read indirectly through the system health store when the user has
  enabled that sharing. A direct integration is intentionally absent while
  WHOOP requires a confidential client secret and offers no documented native
  public-client/PKCE flow compatible with the no-server constraint.
- Local authentication accepts the configured device credential; biometrics
  are optional and no biometric template is accessible to CarePilot.
- Release artifacts must use production signing. The repository deliberately
  contains no keystore, provisioning profile, or signing secret.
