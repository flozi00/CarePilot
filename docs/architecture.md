# Capi architecture

Capi is a local-first Flutter application. There is no Capi account,
backend, telemetry endpoint, analytics SDK, or automatic backup. The application
must retain its core behavior with networking disabled.

## Trust boundaries

1. Flutter owns the UI, domain model, encrypted repository, deterministic
   self-care prompt pipeline, backup format, and consent state.
2. Swift and Kotlin expose read-only HealthKit and Health Connect adapters over
   generated Pigeon interfaces. Health records keep their origin and external
   identifier so imports can be deduplicated without discarding originals.
3. SQLCipher stores personal data. A random 256-bit database key is held in the
   non-synchronizing device keystore/keychain and is never part of an export.
4. Open Food Facts GTIN barcode lookup is separately disabled by default and
   receives only a user-initiated scanned GTIN. Three further public-catalog
   requests have independently opt-in, device-local consents that are excluded
   from portable backups: a debounced Open Food Facts product term after three
   typed characters, an explicitly submitted RxNorm ingredient/medication
   term, and an explicitly
   submitted NIH DSLD supplement/product term followed only by a user-selected
   DSLD label ID. Only the separately consented Open Food Facts term refreshes
   while typing; RxNorm and DSLD are not type-ahead or prefetch. Profile,
   diary, existing medication or supplement plans, schedules, lab,
   HealthKit/Health Connect, and wearable data are never attached to these
   requests.
5. Optional structured image extraction is separately disabled by default. It
   accepts either an OpenAI-compatible vision model on a user-configured
   loopback/private address (no key, private HTTP allowed) or an external HTTPS
   BYOK endpoint with a device-only key. Both routes require a per-image payload
   preview and explicit confirmation. The model receives the JPEG plus bounded
   OCR context and returns schema-validated editable food/portion candidates;
   profile, medication, lab, and wearable data are never attached.
6. Capi release builds do not enable clinical rule packs. Medication features
   record schedules entered by the user and repeat reminders from those
   entries; they do not determine medical safety. The repository retains
   fail-closed legacy rule-pack code for compatibility and development, but it
   is outside Capi's intended purpose and release configuration.

## Local modules

- `core/domain`: immutable domain values, deduplication, safety rules, and
  recommendation ranking.
- `core/catalog`: local search normalization/ranking, strict parsing of the
  pinned USDA FNDDS and German BLS 4.0 food catalogs and their documented
  source filters, plus the bounded, allowlisted JSON reader used by the
  explicit external catalog clients.
- `core/storage`: SQLCipher schema, migrations, repository, provenance, and
  content-minimized audit events.
- `core/security`: database-key handling, authenticated backups, legacy signed
  data-pack verification, temporary plaintext self-care summaries, external API
  credentials, and optional device authentication.
- `core/native`: generated Pigeon API and Flutter-side health adapter.
- `features`: onboarding, capture, nutrition, medication, activity, today,
  trends, and local settings.

The application is a modular monolith. Feature code calls the repository and
domain services through Riverpod providers; no feature owns a second database
or a hidden network client.

## Catalog lookup boundary

USDA FNDDS and BLS are parsed concurrently during catalog upgrades, then
indexed together in the encrypted on-device database. Local lookup therefore
uses one query across both sources while the separately consented Open Food
Facts request runs independently. Local generic duplicates share a normalized
name identity; user-created foods stay distinct, and barcoded records
deduplicate by GTIN.

The barcode lookup remains a GTIN-only feature with its own consent. The three
free-text catalog consents neither imply nor enable one another:

| Route | Outbound payload | Result boundary |
| --- | --- | --- |
| Open Food Facts food text | Typed food term plus ordinary network metadata | At most a small set of transient, community-data review candidates; a food exists locally only after explicit confirmation. |
| RxNorm | Typed ingredient or medication term plus ordinary network metadata | U.S.-source identity suggestions for manual review; never an identity confirmation, dose, schedule, route, food requirement, or safety conclusion. |
| NIH DSLD | Typed supplement/product term, then only a user-selected DSLD label ID plus ordinary network metadata | U.S. label transcription for manual review; never a current-product, quality, dose, or safety confirmation. |

Each client requests its fixed public source directly, with an allowlisted host,
bounded response/time limits, no redirects, no credentials or cookies, and no
persisted remote-result cache. Open Food Facts food-text search asks for German
language fields and products tagged for Germany, returns a bounded candidate
set, and deduplicates it by GTIN and normalized brand/name. Refreshes are
debounced, serialized, and paced; other failed requests are not silently
retried against another source. Candidate data
stays in the active review flow; only a locally confirmed food or plan entry
uses normal encrypted persistence. The public-catalog clients do not use a
Capi backend or attach personal health records.

After a successful free-text lookup, the controller writes a device-local
`external_catalog` audit event. Its content metadata is restricted to provider,
action, and result count—not the typed term, selected DSLD label ID, candidate,
or response. These events are deliberately excluded from portable backup output
and ignored during restore if found in an older backup.

## Storage and deletion

The schema stores quantities as a numeric value and normalized unit. Estimated
nutrition may use minimum and maximum values. Imported records carry type,
source, external ID, timestamps, confidence, confirmation state, and an
optional canonical ID.

System backup is disabled on both platforms. Full reset deletes the keystore
entry before database and sidecar files, providing crypto-erasure even if a
filesystem block cannot immediately be overwritten. Device-local consent and
app-lock settings are excluded from portable backups and survive imports.
Legacy clinical rule packs are excluded from backups and disabled in Capi
release builds. The retained developer path requires signature, manifest,
validity-window, and payload validation.

Free-text catalog candidates are not backup records. A food or medication plan
that a person explicitly confirms is an ordinary encrypted local record and may
be included in a backup; the three provider-consent settings themselves are not.

Images selected for OCR are held only for the active capture flow and are not
inserted into the database. OCR and barcode detection run on-device. Optional
local or external vision extraction inspects the image and returns strictly
validated editable candidates; the user must map every included candidate to a
local food and confirm its amount before persistence.

Portable `.carepilot-backup` files contain versioned JSON encrypted with
AES-256-GCM. Their key is derived from a user passphrase using Argon2id. Import
validates format, bounded KDF parameters, authenticated ciphertext, and table
shape before replacing data inside one database transaction.

## Self-care prompt pipeline

The deterministic pipeline normalizes recorded data, scores data quality,
calculates daily and rolling gaps, creates optional record-keeping prompts,
applies personal exclusions, then ranks the remaining prompts. Output is
limited to one primary prompt and two alternatives. Capi release copy keeps the
output descriptive and inside the non-medical intended purpose.

Legacy safety-rule output is not enabled as clinical decision support. A
missing or disabled reference source must never become a statement that a
product, combination, dose, or schedule is safe.

Every saved self-care prompt contains its explanation, source labels,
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
  are optional and no biometric template is accessible to Capi.
- Release artifacts must use production signing. The repository deliberately
  contains no keystore, provisioning profile, or signing secret.
