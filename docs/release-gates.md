# Binary release gates

The repository is an executable MVP foundation, not a medically cleared public
binary release. Every unchecked gate is blocking. Publishing the source under
an open-source license does not satisfy or waive these product-release gates;
see `docs/open-source-release-checklist.md`.

## Technical

- [x] Flutter SDK pinned and lockfile committed.
- [x] Static analysis and deterministic unit tests pass.
- [x] Android debug artifact compiles with API 28 minimum.
- [x] Unsigned iOS debug artifact compiles for an iOS device target.
- [ ] Rebuild the current OCR/speech Android dependency set; the present local
  workstation has no Android SDK, so only Dart analysis and tests ran here.
- [ ] SQLCipher unreadability verified against stock SQLite on one real device
  per platform.
- [ ] Migration, wrong-key, corruption, crypto-erasure, and atomic restore
  integration tests pass on real devices.
- [ ] Health permission revocation, source preference, deduplication correction,
  daylight-saving reminders, and best-effort background import pass device QA.
- [ ] Proxy test proves zero traffic except these direct, consented paths:
  separately consented Open Food Facts GTIN barcode lookup; separately
  consented, debounced Open Food Facts food-text refresh after three characters;
  separately consented submitted RxNorm identity search; separately consented
  submitted NIH DSLD search and the detail request for a user-selected DSLD
  label ID; or a per-request confirmed local/private or BYOK vision-model call.
  The test proves no
  RxNorm/DSLD type-ahead, prefetch, redirect, or CarePilot relay traffic. It
  also proves Open Food Facts refreshes are serialized and locally paced.
- [ ] Consent and packet-capture tests prove that the three free-text catalog
  consents are independent, off by default, device-local, omitted from portable
  backups, and send only the documented term (and, for DSLD detail, selected
  label ID) plus unavoidable network metadata—not profile, diary, medication,
  schedule, laboratory, HealthKit/Health Connect, or other health data.
- [ ] Three-year dataset keeps warm dashboard under one second without UI
  blocking.
- [ ] Accessibility QA passes for large text, screen readers, contrast, calorie-
  free mode, and warning language.
- [ ] Every user-facing flow is fully localized and reviewed in German and
  English; the current foundation localizes navigation only.
- [ ] Production signing, SBOM, dependency review, and secret scan are active in
  the release pipeline.

## Data and clinical safety

- [x] Bundled FNDDS 2021–2023 generic-food catalog records source attribution,
  CC0 1.0 license, release metadata, input checksum, and a reproducible
  safety-filtered selection policy.
- [x] Bundled German BLS 4.0 catalog records MRI attribution, CC BY 4.0,
  DOI, workbook and generator-input checksums, modifications, and a
  reproducible selection policy.
- [ ] Nutrition-value suitability, German labels, and intended regional
  coverage are professionally reviewed; neither bundled catalog is a current
  branded-product or barcode database.
- [ ] Clinical interaction-data license permits signed offline delivery and
  updates.
- [ ] Vendor key rotation, revocation, expiry, and rollback procedures are
  tested.
- [ ] Pharmacists validate all warning severities, evidence labels, action text,
  and negative test cases.
- [ ] No rule, fallback, template, or AI path can recommend dose changes,
  catch-up dosing, stopping prescriptions, or beginning a substance.
- [ ] Pregnancy, renal/hepatic disease, anticoagulation, complex medication, and
  psychiatric safety restrictions receive professional validation.

Until the clinical gates pass, medication functionality is limited to local
documentation and reminders, and the UI explicitly reports safety as not
reliably assessable.

## Legal and privacy

- [x] Repository license, notice, health disclaimer, privacy behavior,
  contribution terms, support boundaries, and security-reporting process are
  documented.
- [ ] DPIA and records of processing are approved.
- [ ] EU medical-device classification, product liability, and wellness claims
  receive specialist review.
- [ ] App Store and Play declarations match actual permissions, network behavior,
  deletion, and export behavior.
- [ ] Open Food Facts, RxNorm, and NIH DSLD source terms, attribution, regional
  scope, current API behavior, in-app disclosures, and manual-review boundaries
  are revalidated for the intended binary release.
- [ ] Operator identity, public privacy-policy URL, imprint/provider information,
  third-party license bundle, evidence sources, and support/escalation process
  are final in German and English.
- [ ] Incident response and signed-pack correction process have named owners.
