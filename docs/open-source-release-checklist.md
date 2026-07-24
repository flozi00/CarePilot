# Open-source and binary-release checklist

This checklist separates publication of the source repository from distribution
of an installable health application. Completing the repository section does
not authorize an App Store, Google Play, enterprise, clinical, or commercial
release.

Do not assume that an open-source license eliminates product liability. The EU
Product Liability Directive 2024/2853 excludes free and open-source software
only when it is developed or supplied outside a commercial activity, applies to
covered products placed on the market after 9 December 2026, and does not
displace other contractual or non-contractual liability rules. Monetization,
sponsorship, business context, personal-data consideration, app-store
distribution, and branded binaries therefore require a fresh legal assessment.

## Source repository publication

- [x] Apache License 2.0, copyright notice, warranty disclaimer, and limitation
  of liability are present.
- [x] Health-specific limitations and emergency boundaries are prominent in
  the repository and app.
- [x] Privacy behavior and optional network transfers are documented.
- [x] Private vulnerability reporting, support boundaries, DCO sign-off, and
  contribution safety rules are documented.
- [x] Public issue and pull-request templates warn contributors not to disclose
  health data, credentials, or vulnerabilities.
- [x] Third-party services and the native-dependency notice gap are documented.
- [ ] Enable and test GitHub private vulnerability reporting, branch protection,
  required CI checks, and maintainer two-factor authentication before changing
  repository visibility.
- [ ] Confirm authorship and provenance of every committed source file, dataset,
  icon, font, screenshot, and other asset; remove anything that cannot be
  redistributed under its stated terms.
- [ ] Review the repository history for secrets, personal data, proprietary
  material, and accidentally committed build artifacts before making it public.
- [ ] Decide whether the CarePilot name and logo may be reused by selected
  distributors and document any written permissions.

## Identity and legal review before distributing a binary

- [ ] Identify the publisher/controller with the exact legal name, serviceable
  address, direct electronic contact, and jurisdiction-specific mandatory
  disclosures. For a German `geschäftsmäßiger, in der Regel gegen Entgelt angebotener digitaler Dienst`, obtain advice on the provider identification
  required by § 5 DDG and related rules.
- [ ] Publish a stable, public, non-geofenced privacy-policy URL and place the
  same notice or link in the app and each store listing. Replace the operator
  placeholders described in `PRIVACY.md`.
- [ ] Document GDPR roles, purposes, Article 6 legal bases, any Article 9
  condition for health data, recipients, transfers, retention, rights handling,
  and incident response. Complete a DPIA where the actual processing is likely
  to create high risk.
- [ ] Have qualified EU medical-device counsel classify the final intended
  purpose, claims, algorithms, safety packs, and presentation under the MDR and
  current MDCG software guidance. A disclaimer alone does not decide status.
- [ ] Review applicable product safety, product liability, consumer protection,
  accessibility, cybersecurity, export, and insurance obligations for every
  target market and distribution model.
- [ ] Obtain trademark/name clearance before promoting the app.

## Store and product materials

- [ ] Use only wellness claims supported by the implemented behavior and review
  every screenshot, description, keyword, onboarding screen, and support answer
  for inconsistent medical claims.
- [ ] Include the clear statement that the app is not a medical device, does not
  diagnose/treat/cure/prevent conditions, and does not replace a healthcare
  professional, unless the released product is lawfully regulated and labeled
  otherwise.
- [ ] Complete Google Play's Health apps declaration and Data safety form, and
  Apple's privacy nutrition labels and health-data disclosures, against the
  exact release binary.
- [ ] Publish support, privacy, security, incident, and safety-pack correction
  contacts with named owners and tested response procedures.
- [ ] State the adult target audience and complete the correct store age/content
  ratings; add legally reviewed child/guardian controls before targeting minors.

## Release artifact and dependency evidence

- [x] Record provenance, CC0 1.0 license, checksum, reproducible generator,
  and source notice for the safety-filtered FNDDS 2021–2023 generic-food
  catalog.
- [x] Record MRI attribution, CC BY 4.0, DOI, source and conversion checksums,
  modifications, reproducible generator, and source notice for the BLS 4.0
  catalog.
- [ ] Review nutrition-value suitability, German labels, and coverage for the
  intended release region; neither bundled catalog is a current
  branded-product or barcode database.
- [ ] Use only licensed, professionally maintained, signed clinical packs and
  complete the clinical gates in `docs/release-gates.md`.
- [ ] Generate and archive an SBOM and third-party notice bundle for the exact
  artifact, including Dart packages, CocoaPods, Swift packages, Gradle
  dependencies, ML models, datasets, and fonts.
- [ ] Verify privacy and network claims with a clean release build, proxy test,
  permission audit, and store SDK inventory.
- [ ] Complete real-device security, migration, deletion, backup, accessibility,
  localization, and clinical safety testing.
- [ ] Use production signing, protected release credentials, reproducible build
  records, source commit identification, and a documented update/revocation
  process.

## Final decision record

Record the release owner, commit, version, markets, distribution model
(non-commercial open source, free commercial distribution, paid distribution,
or other), legal reviewers, clinical reviewers, evidence links, accepted risks,
and sign-off date. Re-run the checklist whenever the intended purpose, data
flows, monetization, or distributor changes.

## Authoritative starting points

These links are starting points, not an exhaustive statement of applicable law
or store policy:

- [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0)
- [EU General Data Protection Regulation](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)
- [EU Product Liability Directive 2024/2853](https://eur-lex.europa.eu/eli/dir/2024/2853/oj/eng)
- [European Commission MDCG 2019-11 rev.1 software guidance](https://health.ec.europa.eu/latest-updates/update-mdcg-2019-11-rev1-qualification-and-classification-software-regulation-eu-2017745-and-2025-06-17_en)
- [Germany: § 5 Digital Services Act (DDG)](https://www.gesetze-im-internet.de/ddg/__5.html)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Google Play Health Content and Services policy](https://support.google.com/googleplay/android-developer/answer/16679511?hl=en)
- [Open Food Facts licensing guidance](https://openfoodfacts.github.io/documentation/docs/Product-Opener/api/tutorials/license-be-on-the-legal-side/)
