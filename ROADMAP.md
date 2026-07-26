# Capi roadmap

Goal: make Capi a calm, private self-care copilot that helps adults organize
their own routines and records without accounts, advertising, subscriptions,
or a maintainer-operated backend.

Capi is self-care software, not healthcare. This roadmap follows the intended
purpose and claim boundaries in [BRAND.md](BRAND.md) and
[DISCLAIMER.md](DISCLAIMER.md).

## Product principles

1. **User-controlled record-keeping.** Capi records what the user enters or
   explicitly imports. It does not prescribe, diagnose, or decide for the user.
2. **Local-first by default.** Core features work on-device without an account
   or Capi backend. Optional network actions remain separately enabled,
   transparent, and limited to the data needed for that action.
3. **Descriptive, not clinical.** Summaries describe recorded data and data
   coverage. They do not infer causes, predict medical outcomes, or provide
   healthcare recommendations.
4. **Calm and inclusive.** Language is neutral and non-shaming. Calorie-free
   use remains first-class. Accessibility and German/English parity are release
   requirements.
5. **Honest uncertainty.** Missing, incomplete, stale, or conflicting data is
   shown as such. The UI never converts uncertainty into a safety claim.
6. **No monetization.** No advertising, paid tiers, subscriptions, data sales,
   or engagement mechanics designed to create anxiety.

## Current foundation

- Encrypted on-device storage, crypto-erasure, optional app lock, and encrypted
  portable backups.
- Local meal, water, nutrition, medication/supplement schedule, intake,
  activity, body-measurement, laboratory-value, and cycle record-keeping.
- Optional read-only import from Apple HealthKit and Android Health Connect.
- Local reminders based on schedules and preferences entered by the user.
- Local summaries, descriptive trends, selected-range exports, and cautious
  cross-data comparisons with visible coverage limits.
- On-device barcode and food-label capture, with user review before saving.
- Separately enabled catalog lookups and user-configured image analysis with
  data previews and explicit confirmation.

## Phase 1 — Complete the self-care experience

- Finish German and English localization, including onboarding, settings,
  permissions, notifications, exports, and error messages.
- Apply the Capi name, visual identity, self-care descriptor, and required
  boundary language consistently across app and store surfaces.
- Improve quick capture for meals, water, movement, personal notes, cycle
  records, medication schedules, and intake records.
- Keep every generated prompt optional, reversible, and clearly identified as
  a self-care prompt rather than advice.
- Improve keyboard, screen-reader, text-scaling, contrast, reduced-motion, and
  one-handed use.

## Phase 2 — Better personal organization

- Flexible dashboard sections that users can show, hide, and reorder.
- User-defined tags, favorites, reusable entries, and local search.
- Calendar and range views for reviewing personal records without assigning
  medical meaning.
- Optional private consistency summaries without streak loss, rankings, guilt,
  or social comparison.
- Clear provenance for manual entries, imported records, catalog data, and
  generated summaries.

## Phase 3 — Private summaries and export

- Expand local self-care summaries with explicit date range, source coverage,
  missing-data notices, and plain-language limitations.
- Add accessible PDF and CSV exports with a confirmation step and prominent
  notice that exported files can contain sensitive data and are not encrypted.
- Let users exclude categories before export and preview exactly what will be
  shared.
- Keep all comparisons descriptive. Do not label correlations as causes,
  predictions, risks, diagnoses, or treatment effects.

## Phase 4 — Data quality and resilience

- Strengthen import validation, duplicate handling, backup migrations, and
  recovery tests.
- Add visible freshness and source information to external catalog candidates.
- Preserve manual review before external data becomes a local record.
- Improve offline behavior and graceful degradation when optional providers,
  permissions, or platform data are unavailable.
- Continue dependency, secret, permission, privacy, and security review for
  every release artifact.

## Phase 5 — Release readiness

- Complete real-device testing for encryption, deletion, restore, app lock,
  permissions, notifications, sharing, and platform lifecycle behavior.
- Complete accessibility, localization, privacy, data-protection, product
  liability, consumer-law, store-policy, and regulatory review for each target
  market.
- Verify that the exact binary, store listing, screenshots, onboarding,
  support answers, and documentation express the same non-medical intended
  purpose.
- Publish a responsible-party identity, stable privacy-policy URL, support
  channel, incident-response process, and signed release record before public
  distribution.

## Explicitly out of scope

Capi will not:

- diagnose, screen, prevent, monitor, predict, prognose, treat, cure, or
  alleviate a disease, injury, disability, or medical condition;
- provide medication, supplement, nutrition, fertility, mental-health, or
  treatment advice;
- determine whether a product, combination, dose, schedule, symptom, or
  activity is medically safe or suitable;
- recommend starting, stopping, replacing, delaying, combining, or changing a
  medication, supplement, treatment, or dose;
- provide clinical decision support, patient monitoring, conception control,
  emergency detection, or communication with emergency services;
- let generative AI assign clinical meaning, risk, severity, diagnosis,
  prognosis, or treatment actions to personal data;
- operate a healthcare-provider workflow or present itself as a substitute for
  qualified professional care.

Any proposal that would cross this boundary requires a separate product,
intended purpose, regulatory analysis, branding, distribution decision, and
repository—not an extension of Capi.
