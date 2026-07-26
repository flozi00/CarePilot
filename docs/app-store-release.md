# Apple App Store release

This runbook covers the current iOS release and App Store Connect handoff for
Self. It does not replace the blocking legal, privacy, product-safety,
accessibility, localization, and real-device gates in `release-gates.md`.

## Current application identity

- Product name: `Self`
- Public descriptor: `Your private self-care copilot`
- Current Xcode bundle identifier: `com.carepilot.mobile`
- Minimum iOS version: 16.0
- Version source: `version` in `pubspec.yaml`
- Current version/build: `0.1.1 (2)`
- HealthKit access: read-only

The bundle identifier becomes part of the permanent App Store identity after
the first uploaded build. Decide whether to retain `com.carepilot.mobile` before
that upload. The installed name, permission descriptions, assets, store copy,
website, and legal documents use the Self identity. Some technical
compatibility identifiers still contain `carepilot`; they are not public
product claims. An official Self submission is blocked until the
bundle-identifier decision and the complete identity review are recorded.

## Required public URLs

Once GitHub Pages is enabled, use:

- Marketing URL: `https://flozi00.github.io/CarePilot/`
- Privacy Policy URL: `https://flozi00.github.io/CarePilot/privacy/`
- User Privacy Choices URL:
  `https://flozi00.github.io/CarePilot/data-controls/`
- Support URL: `https://flozi00.github.io/CarePilot/support/`
- Legal notice / EU labels URL:
  `https://flozi00.github.io/CarePilot/legal/`
- Safety information:
  `https://flozi00.github.io/CarePilot/safety/`

Apple requires a privacy-policy URL for iOS apps and app-level privacy answers.
The privacy and legal pages deliberately contain publisher placeholders. They
are suitable for public project transparency now, but must not be submitted as
final store documents until those placeholders and the legal-basis decisions
are completed.

## Build and archive

From a clean release commit:

```sh
flutter clean
flutter pub get
dart format --output=none --set-exit-if-changed lib test pigeons
flutter analyze
flutter test
flutter build ipa --release
```

Production distribution additionally requires the publisher's Apple Developer
team, distribution certificate, App Store provisioning/profile configuration,
and a successful archive validation in Xcode or the chosen CI system. Do not
commit private keys, signing certificates, provisioning profiles, API keys, or
App Store Connect credentials.

Archive the release commit, version/build, IPA checksum, signing identity,
provisioning profile, dependency/SBOM evidence, Xcode privacy report, privacy
manifest inventory, export-compliance answer, and completed decision record.

## App Store Connect metadata

Complete and review at least:

- app name, subtitle, description, keywords, promotional text, categories, and
  copyright;
- privacy, support, and optional marketing/privacy-choices URLs;
- localized screenshots for every required device class;
- app privacy answers, age rating, content rights, and encryption/export
  compliance;
- HealthKit purpose and every entitlement/permission used by the exact build;
- review notes, demo instructions, and app-access answer (there is no account);
- EU Digital Services Act trader/non-trader status and verified public contact
  information where applicable;
- pricing/availability, tax and banking agreements if applicable;
- standard Apple EULA or a legally reviewed custom EULA.

Apple supplies a standard EULA when no custom EULA is provided. Do not add a
custom EULA merely to duplicate the public terms page; decide after the final
publisher and markets are known.

## Health, privacy, and product-claim checks

- Keep the category and all marketing language inside the non-medical intended
  purpose in `BRAND.md` and `DISCLAIMER.md`.
- State clearly that Self is for personal self-care organization, is not a
  medical device or emergency service, and must not be used to make or change a
  medical decision.
- Confirm HealthKit access is read-only, directly benefits the visible feature,
  is not used for advertising or profiling, and is not stored in iCloud.
- Reconcile every optional Open Food Facts, RxNorm, NIH DSLD, local-model, and
  external BYOK transfer with the in-app disclosure, public privacy notice, and
  App Privacy response.
- Inventory every third-party SDK and required-reason API. Confirm required
  privacy manifests are present in the final archive.
- Verify all camera, photo-library, speech/microphone, local-network, Face ID,
  HealthKit, notification, and file access prompts are accurate, localized, and
  shown only when the corresponding feature is used.
- Have qualified counsel classify the exact final intended purpose, functions,
  rules, comparisons, and claims under the EU MDR and every target market. A
  disclaimer alone does not decide classification.

## Review notes starting point

Use factual review notes:

- Self has no Self account or backend.
- Personal records are stored in an encrypted on-device database.
- HealthKit access is read-only and permission-gated.
- No advertising, analytics, or automatic telemetry SDK is included.
- Optional external catalog services are independently disabled and disclosed.
- Optional image analysis requires configuration, a payload preview, and
  confirmation for each image.
- The app is self-care record-keeping software, not healthcare, medical advice,
  a medical device, or an emergency service.

Attach a navigation guide for every permission-gated feature and use only
synthetic review data.

## Blocking pre-submission checks

- [ ] Decide and freeze the iOS bundle identifier before first upload.
- [ ] Complete the Self rebrand in the installed iOS binary and screenshots.
- [ ] Fill and approve all website publisher/contact placeholders.
- [ ] Complete the final App Privacy matrix in
  `store-privacy-declarations.md`.
- [ ] Complete trader-status, developer-identity, and contact verification.
- [ ] Complete the DPIA/records review in
  `data-protection-release-record.md`.
- [ ] Complete privacy-manifest, SBOM, dependency, and export-compliance review.
- [ ] Pass real-device security, data deletion, permissions, accessibility,
  localization, and HealthKit revocation QA.
- [ ] Obtain legal, privacy, product-safety, and regulatory sign-off for the
  exact archive and metadata.

## Authoritative Apple starting points

- [App information and required Privacy Policy URL](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information)
- [Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Custom and standard EULA](https://developer.apple.com/help/app-store-connect/manage-app-information/provide-a-custom-license-agreement)
- [EU DSA trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements)
