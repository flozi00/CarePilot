# Contributing to CarePilot

Thank you for helping improve CarePilot. This project welcomes focused,
well-tested contributions that preserve its local-first and fail-closed safety
model and its non-commercial, public-benefit purpose. Participation is governed
by [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Before opening an issue

- Search existing issues first.
- Use synthetic examples. Never upload personal health information, API keys,
  backups, database keys, or identifiable device logs.
- Report vulnerabilities privately according to [SECURITY.md](SECURITY.md).
- Do not use the project for medical or emergency support; see
  [SUPPORT.md](SUPPORT.md).

## Development workflow

Use Flutter 3.44.6 and JDK 17. Before submitting a pull request, run:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test pigeons
flutter analyze
flutter test
```

Keep changes small and readable. Add or update tests for changed behavior.
Explain security, privacy, migration, permission, and failure-mode implications
in the pull request.

## Health and privacy guardrails

Changes must not:

- claim diagnosis, treatment, prevention, clinical validation, regulatory
  approval, or reliable medication safety without documented specialist review;
- recommend starting, stopping, combining, delaying, or changing the dose of a
  medication, supplement, or treatment;
- turn a missing, invalid, expired, or unlicensed safety data pack into a
  successful assessment;
- add telemetry, advertising, hidden network calls, cloud synchronization, or
  sensitive logging without an explicit design review and matching privacy and
  consent changes;
- introduce paid features or services, subscriptions, paywalls, advertising,
  data sales, paid support, or other monetization; or
- add datasets, icons, media, clinical rules, or copied code without documented
  provenance and a redistribution-compatible license.

If runtime data handling changes, update `PRIVACY.md`, `DISCLAIMER.md`, in-app
copy, tests, permissions, and release declarations in the same pull request.

## Licensing and sign-off

Unless explicitly stated otherwise, contributions accepted into this project
are licensed under the Apache License 2.0. By contributing, you represent that
you have the right to submit the work under that license.

Commits must include a Developer Certificate of Origin sign-off. Create it with:

```sh
git commit -s
```

The `Signed-off-by` line certifies the Developer Certificate of Origin 1.1:
<https://developercertificate.org/>. Do not sign off work you are not entitled
to contribute. Third-party work must retain its license and attribution.

## Review and acceptance

A contribution is not guaranteed to be merged or released. Maintainers may ask
for a narrower change, additional tests, provenance evidence, professional
review, or removal of functionality whose safety or maintenance cost is not
justified.
