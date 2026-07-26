# Store privacy and health declaration working record

Last reviewed: 26 July 2026

This file translates the current source behavior into provisional Apple App
Privacy, Google Play Data safety, health, and deletion answers. It is a working
record, not a console submission. The release owner must repeat the audit
against the exact signed AAB/IPA, transitive SDK list, provider terms, network
capture, and intended markets.

## Definitions that change the answer

Apple and Google use their own definitions of "collect", "share", "third-party
partner", "service provider", "on-device processing", "ephemeral processing",
and "user-initiated transfer." Those terms are not identical to GDPR
controller/processor concepts.

On-device records are not transmitted to a Capi server. That fact supports a
local-first claim, but it does not by itself justify choosing "Data Not
Collected" in either console because the app includes optional direct transfers
to independent catalog and user-selected model services.

Do not submit a definitive "no data collected" answer until the release owner
has documented:

1. whether each optional recipient is an integrated third-party partner under
   the store definition;
2. what each recipient retains beyond the real-time response;
3. whether the user-initiated transfer or ephemeral-processing exceptions
   apply;
4. whether the private-network cleartext model route changes the encryption in
   transit answer;
5. whether the exact release includes any additional SDK or network behavior.

## Verified current runtime facts

- No Capi account, backend, advertising, analytics, crash reporting, or
  maintainer-operated telemetry.
- One encrypted SQLCipher database on the device; OS app-data backup disabled.
- Read-only HealthKit and Health Connect imports after platform permission.
- Camera/photo, OCR, barcode detection, and ordinary capture processing are
  local unless the user separately configures and confirms image analysis.
- Public catalog and model connections are described in `PRIVACY.md` and the
  website's data-processing map.
- Exports are explicit user-directed transfers through the platform share
  flow; portable backups are password encrypted.
- Optional local image endpoints may use HTTP only on loopback, link-local,
  `.local`, or RFC 1918 private addresses. External BYOK endpoints require
  HTTPS.

## Apple App Privacy working matrix

### Data not transmitted off device

The following categories are processed locally by default and are not
accessible through Capi infrastructure:

- health and fitness records;
- medication, supplement, nutrition, cycle, laboratory, and body-measurement
  entries;
- user profile and wellness preferences;
- identifiers and provenance imported from HealthKit;
- local settings, reminders, summaries, and encrypted backups.

Under Apple's current App Privacy definitions, data processed only on the
device is generally outside "collected." Confirm this against the current
definition on submission day.

### Optional data transmitted to another recipient

| Apple data-type candidate | Route | Purpose | Linked to identity? | Tracking? | Final decision |
| --- | --- | --- | --- | --- | --- |
| Other User Content / Search History | Open Food Facts, RxNorm, NIH DSLD typed terms | App functionality | No Capi account; IP/network metadata may be visible to recipient | No | Pending recipient/retention and store-definition review |
| Health & Fitness or Other User Content | User-confirmed meal photo and bounded OCR context to a configured model | App functionality | No Capi account; external credential/account may link at chosen provider | No | Pending selected-provider and Apple partner analysis |
| Identifiers / Diagnostics | Ordinary IP address, request time, protocol metadata received by independent endpoints | App functionality/security at recipient | Recipient-dependent | No Capi tracking | Pending Apple definition and recipient terms |

No data is used by Capi for third-party advertising, developer advertising,
marketing, analytics, or cross-company tracking.

### Apple submission checks

- [ ] Review all SDK privacy manifests and required-reason APIs in the archive.
- [ ] Reconcile answers across iOS platforms at the app level.
- [ ] Publish the final privacy-policy and optional privacy-choices URLs.
- [ ] Confirm HealthKit-specific restrictions and no iCloud storage of health
  records.
- [ ] Keep responses current when data behavior or third-party code changes.

## Google Play Data safety working matrix

Google requires every published app, including apps with no collection, to
complete Data safety and provide a privacy policy. Internal-test-only apps may
be exempt from the public Data safety section, but that does not waive the
underlying user-data and health policies.

### Provisional data categories

| Google category candidate | Current behavior | Required/optional | Purpose | Final decision |
| --- | --- | --- | --- | --- |
| Health info / Fitness info | Stored and processed locally; imported read-only from Health Connect | Optional | App functionality | Local-only unless included in a confirmed model payload (current source excludes profile, medication, lab, and wearable data) |
| Photos | Local OCR/barcode; confirmed JPEG may go to a user-configured model | Optional | App functionality | Pending user-initiated and recipient analysis |
| App activity / Search terms / Other user-generated content | Food, medication identity, or supplement term sent to separately enabled catalogs | Optional | App functionality | Pending store-definition and retention analysis |
| Device or other identifiers | No advertising ID or Capi device identifier; endpoints necessarily receive IP/protocol metadata | Incidental | Network delivery/security | Pending Google definition and provider terms |
| Authentication information | External BYOK credential sent only to the endpoint selected by the user | Optional | App functionality/account authentication at independent provider | Pending selected-provider analysis |

### Security and deletion answers

- Data encrypted at rest: yes for Capi's database and portable backup.
- Data encrypted in transit: public catalogs and external BYOK use HTTPS.
  A user-selected private-network model may use cleartext HTTP. If that route is
  in scope for data "collected" by Google, do not answer that all collected data
  is encrypted in transit.
- Account creation: no.
- In-app account deletion path: not applicable because no account exists.
- Web account-deletion request: not applicable because no Capi account exists.
- User data deletion: individual deletion and a full local crypto-erasure path
  are available in app; uninstall behavior and limitations are published at
  `/data-controls/`.
- Independent-recipient deletion: Capi cannot delete information held by
  Open Food Facts, U.S. government catalog services, or a user-selected model
  operator.

## Google Health apps declaration

Based on the current feature set, review and select every applicable category:

- Activity and Fitness;
- Nutrition and Weight Management;
- Period Tracking;
- Sleep Management;
- Medication and Treatment Management;
- any additional category exposed by the current form that accurately matches
  the exact build.

Do not select a regulated medical-device category unless qualified counsel has
made that determination and every required authorization/certificate is
available. The store listing must retain the reviewed non-medical disclaimer.

Current Android read-only Health Connect permissions:

- steps;
- exercise;
- active calories burned;
- sleep;
- heart rate;
- resting heart rate;
- heart-rate variability;
- height;
- weight;
- body fat;
- respiratory rate;
- oxygen saturation.

For every permission, document the visible feature and direct user benefit.
Remove any permission that is not needed by the exact release.

## Other console declarations

Complete and cross-check:

- ads: none;
- app access: no account or restricted server content;
- target audience: adults; not designed for children;
- content rating / age rating;
- privacy policy and in-app access to it;
- camera, microphone/speech, notification, biometric, boot receiver, network,
  local-network, photo/file, HealthKit, and Health Connect permission purposes;
- EU trader/non-trader status and verified public developer information;
- content rights and third-party data/software licenses;
- Apple encryption/export compliance and Google developer verification;
- medical-device status and the non-medical health disclaimer.

## Required evidence before console submission

- [ ] Exact signed AAB and IPA identifiers, version/build, and checksum.
- [ ] Transitive SDK inventory and SBOM per platform.
- [ ] Clean-device packet capture proving the documented network allowlist.
- [ ] Consent-state test proving every optional route is independently off.
- [ ] Provider terms, retention, and transfer review dated for the release.
- [ ] Permission audit from the exact packaged manifests/entitlements.
- [ ] Store forms reviewed by privacy and product counsel.
- [ ] Website, in-app notices, screenshots, support copy, and form answers
  reconciled line by line.

## Authoritative starting points

- [Apple: Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)
- [Apple: App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Google: Data safety form](https://support.google.com/googleplay/android-developer/answer/10787469)
- [Google: Health apps declaration](https://support.google.com/googleplay/android-developer/answer/14738291)
- [Google: Health Content and Services policy](https://support.google.com/googleplay/android-developer/answer/16679511)
- [Google: Account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111)
