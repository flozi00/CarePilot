# CarePilot privacy information

Last updated: 18 July 2026

This document describes the upstream CarePilot source code and its default
runtime behavior. It is not a substitute for the privacy notice that a person
or organization distributing a binary may be legally required to publish.
Modified builds can behave differently and must provide their own accurate
notice.

## Release status and responsible party

CarePilot currently has no account system, CarePilot backend, analytics SDK,
advertising SDK, or maintainer-operated telemetry endpoint. The upstream
maintainer therefore does not receive the health records stored by the app
through CarePilot infrastructure.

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

Depending on the features used, CarePilot can store:

- profile and wellness preferences, including allergies and safety flags;
- meals, recipes, pantry items, nutrition values, and captured food labels;
- medication and supplement schedules, ingredients, intake records, and
  observations;
- manually entered lab values, activity, workouts, and recovery information;
- read-only records imported from Apple HealthKit or Android Health Connect,
  with source and provenance metadata;
- app settings, consent choices, audit events, and generated recommendations.

These data are used to provide the features the user requests. They are stored
in an encrypted SQLCipher database on the device. The database key is generated
on the device and kept in non-synchronizing secure storage. The project does not
enable operating-system backup of the app database.

Photos selected for OCR, on-device barcode detection, and speech-recognition
input are intended to exist only for the active capture flow and are not saved
to the CarePilot database. Operating systems and keyboards may have independent
processing behavior controlled by the device vendor and user settings.

## Optional network features

Core app use does not require a CarePilot server. Network features are disabled
until enabled by the user:

1. **Open Food Facts lookup.** A user-initiated request sends the scanned GTIN
   barcode to `world.openfoodfacts.org`. The service also necessarily receives
   network metadata such as an IP address and request time. A returned product
   can be cached in the local database. Open Food Facts is an independent
   service with its own privacy and licensing terms.
2. **User-configured external image analysis (BYOK).** When separately enabled,
   the app shows a payload preview and asks for confirmation for each request.
   The confirmed food image and limited OCR text are sent to the HTTPS endpoint
   configured by the user together with the selected model identifier. The API
   credential is stored in device secure storage and is sent to that endpoint in
   the authorization header when a request is made. It is not included in a
   CarePilot backup. CarePilot does not attach the user's profile, medication,
   laboratory, or wearable records. The endpoint operator determines its own
   retention, training, transfer, and security practices; users must review
   those terms before sending data.

CarePilot contains no automatic crash reporting or analytics. A modified build
may add network behavior and must disclose it separately.

## Platform access and sharing

- HealthKit and Health Connect access is read-only and permission-gated. Users
  can revoke access in system settings. Revocation does not automatically delete
  records already imported into CarePilot.
- Camera, microphone/speech, photo-library, notification, file, and local
  authentication access is requested only for the corresponding user-facing
  feature and remains subject to platform controls.
- A health report is created locally as a temporary unencrypted text file only
  after confirmation. The user chooses the receiving app or person. CarePilot
  attempts to delete the temporary local file after the platform share flow;
  recipients and target apps then control their copies.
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

Open Food Facts and external endpoint operators apply their own retention
periods. The upstream project cannot access or erase data held by those
independent services.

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
