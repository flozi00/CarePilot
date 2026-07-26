# Capi privacy information

Last updated: 26 July 2026

This document describes the upstream Capi source code and its default
runtime behavior. It is not a substitute for the privacy notice that a person
or organization distributing a binary may be legally required to publish.
Modified builds can behave differently and must provide their own accurate
notice.

## Release status and responsible party

Capi currently has no account system, Capi backend, analytics SDK,
advertising SDK, or maintainer-operated telemetry endpoint. The upstream
maintainer therefore does not receive the health records stored by the app
through Capi infrastructure.

Before any official public binary is distributed, its publisher must identify
the legally responsible party and publish a direct privacy contact and a stable,
publicly accessible privacy-policy URL. For an EU distribution, that review
must also document the applicable legal basis and, where required, an Article 9
condition for health data. Those operator-specific fields cannot safely be
invented in a source repository and remain release blockers.

Repository activity such as cloning, opening an issue, or submitting a pull
request is processed by the code-hosting provider under its own privacy terms.
Never post personal health information, credentials, backups, or identifiable
user data in a public issue.

## Data handled on the device

Depending on the features used, Capi can store:

- profile and wellness preferences, including allergies and safety flags;
- meals, recipes, pantry items, nutrition values, and captured food labels;
- medication and supplement schedules, ingredients, intake records, and
  observations;
- manually entered lab values, activity, workouts, and recovery information;
- cycle entries, including bleeding level, selected symptoms, overall symptom
  intensity, and optional notes;
- read-only records imported from Apple HealthKit or Android Health Connect,
  with source and provenance metadata;
- app settings, consent choices, audit events, and generated self-care prompts.

These data are used to provide the features the user requests. They are stored
in an encrypted SQLCipher database on the device. The database key is generated
on the device and kept in non-synchronizing secure storage. The project does not
enable operating-system backup of the app database.

Photos selected for OCR, on-device barcode detection, and speech-recognition
input are intended to exist only for the active capture flow and are not saved
to the Capi database. Operating systems and keyboards may have independent
processing behavior controlled by the device vendor and user settings.

## Optional network features

Core app use does not require a Capi server. Every network feature is off
until the user enables the relevant setting and deliberately starts its action.
The consent for each of the three free-text catalog services is independent,
device-local, and excluded from a Capi backup. Enabling one does not
enable, prefetch from, or authorize the others.

1. **Open Food Facts GTIN barcode lookup.** This existing, separately consented
   feature sends only a user-scanned GTIN barcode to
   `world.openfoodfacts.org`. The service also necessarily receives network
   metadata such as an IP address and request time. A returned product can be
   saved in the local database through the normal food flow. Open Food Facts is
   an independent service with its own [privacy and licensing
   terms](https://world.openfoodfacts.org/terms-of-use).
2. **Open Food Facts food-text search.** After separate device-local permission,
   typing at least three characters and pausing briefly sends only the isolated
   product term, plus technically necessary network metadata, to
   `search.openfoodfacts.org`. Results refresh while the term is refined, with
   debouncing, one request at a time, and local pacing. Candidates are transient
   review data and are not saved unless the person reviews a result and
   explicitly creates a local food entry. Community-contributed values can be
   incomplete, outdated, or vary by market; they are not nutrition or safety
   advice.
3. **RxNorm identity lookup.** A separate explicit action sends only the typed
   ingredient or medication term, plus technically necessary network metadata,
   to the U.S. National Library of Medicine's RxNorm service. Candidates are
   U.S.-source identity suggestions for manual review only. They do not confirm
   an identity or provide a dose, schedule, route, food requirement,
   interaction, or other clinical conclusion.
4. **NIH DSLD supplement-label lookup.** A separate explicit action first
   sends only the typed supplement or product term, plus technically necessary
   network metadata, to the NIH Dietary Supplement Label Database (DSLD). Only
   after the user selects a search result does a second request send that
   selected DSLD label ID. Returned U.S. label facts remain manual-review data;
   they do not confirm current formulation, availability, quality, dose, or
   safety. A result is not retained unless the person explicitly creates a
   local entry after review.
5. **User-configured local image analysis.** The user may connect an
   OpenAI-compatible vision model on a loopback, link-local, `.local`, or
   private-network address. The app shows a payload preview and asks for
   confirmation for every request. The confirmed food image, limited OCR text,
   extraction instruction, and model identifier go directly to that address;
   Capi does not contact an external AI provider. Local HTTP is not
   encrypted, so a model on another device should be used only on a trusted
   private network. Capi does not send a stored external-provider API key
   to a local endpoint. The local model server controls any logging or
   retention.
6. **User-configured external image analysis (BYOK).** The same per-request
   preview and confirmation apply. The confirmed image, limited OCR text,
   extraction instruction, and model identifier are sent only to the
   user-configured HTTPS endpoint. Its API credential is stored in device
   secure storage, is sent in the authorization header, and is not included in
   a Capi backup. Capi attaches no profile, medication, laboratory,
   wearable, earlier-meal, or device-identifier data. The endpoint operator
   determines its own retention, training, transfer, and security practices.

For the three free-text catalog services, Capi adds no profile, diary,
existing medication or supplement plan, schedule, laboratory, HealthKit,
Health Connect, or other health data to the request. Their clients call the
source directly: there is no Capi relay or backend, client-side
remote-result cache, or automatic retry. Candidates remain in the active review
flow; only a user-confirmed local food or plan entry is stored in the encrypted
database. The independent providers receive and retain requests under their own
terms and practices.

After a successful free-text catalog lookup, Capi records a device-local,
content-minimized audit event. Its request/result metadata is limited to the
provider, action, and result count; it does not include the typed term, selected
DSLD label ID, candidates, or response content. `external_catalog` audit events
are excluded from portable backups and ignored if encountered in an older
backup during restore.

Capi contains no automatic crash reporting or analytics. A modified build
may add network behavior and must disclose it separately.

## Platform access and sharing

- HealthKit and Health Connect access is read-only and permission-gated. Users
  can revoke access in system settings. Revocation does not automatically delete
  records already imported into Capi.
- Camera, microphone/speech, photo-library, notification, file, and local
  authentication access is requested only for the corresponding user-facing
  feature and remains subject to platform controls.
- Self-care summaries and CSV exports are created locally as temporary
  unencrypted files only after confirmation. The user chooses the receiving app
  or person. Capi attempts to delete the temporary local files after the platform
  share flow; recipients and target apps then control their copies.
- Portable backups are encrypted with a user passphrase. The user chooses their
  storage location and is responsible for that file and passphrase. Device-only
  credentials, consent settings, and clinical rule packs are excluded.

## Retention, deletion, and recovery

On-device records remain until the user deletes individual data, performs a
full reset, uninstalls the app subject to platform behavior, or restores a
backup that replaces them. Full reset destroys the database key before deleting
database files. Secure deletion reduces recoverability but cannot guarantee
physical overwrite on flash storage or deletion of copies previously shared,
exported, backed up, or received by another service.

Open Food Facts, the U.S. National Library of Medicine's RxNorm service, the
NIH DSLD service, and external endpoint operators apply their own retention
periods. The upstream project cannot access or erase data held by those
independent services. Turning off a consent stops future requests; it does not
delete a food or plan the user previously chose to save locally.

## Security and sensitive-data reports

No security measure is absolute. Keep the device, operating system, and app up
to date; use a strong device lock and backup passphrase; and do not share real
health data when reporting bugs. Security vulnerabilities should be reported
privately as described in [SECURITY.md](SECURITY.md).

## Children and changes

The upstream app is intended for adults and is not designed for children. A
distributor targeting or knowingly serving children must add appropriate age,
consent, safety, and privacy controls.

Material behavior changes must update this document, in-app disclosures, and
store declarations together. The version history in Git records prior notices.
