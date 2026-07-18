# CarePilot Roadmap

Goal: make CarePilot the app that answers the questions people cannot get a
doctor's appointment for — "is this supplement safe with my medications?",
"can I drink tonight?", "is this product safe for my celiac disease?" — while
being a nutrition tracker at least as capable as the established apps (YAZIO,
FDDB), and staying local-first, fail-closed, and honest about evidence. This
document reviews where the codebase stands, benchmarks it against the market,
and lays out the path in phases.

## Implementation status (July 2026)

The gap list below is the original baseline. The following Phase 1/2 items are
now implemented in the app and covered by unit tests: structured substance
aliases and class-aware, fail-closed rule matching; profile conditions and
allergy-aware product/recipe screening; entry-time medication checks; meal
slots, favorites, recents, serving shortcuts, copy-from-yesterday, water,
manual weight entries, pantry-aware shopping lists, CSV export, and selected
range text reports. The tracker also has an editable Mifflin–St Jeor estimate,
an optional local fasting-window display that never changes a medication plan,
and an opt-in, non-shaming local documentation overview.

Important work remains before the roadmap’s product and release claims can be
considered complete: a licensed/clinically reviewed current rule pack, the
full offline catalog and live multi-frame Shopping Guard OCR, complete DE/EN
localization, local AI runtime and evaluations, DACH/DGE reference data,
platform widgets/watch surfaces, and the legal/release gates. The original
baseline and design sections remain as the target specification for that work.

## 1. Where the app stands today

### Strengths worth protecting

- **Privacy architecture is genuinely excellent.** SQLCipher with a
  non-synchronizing device key, crypto-erasure, `FLAG_SECURE`, Argon2id +
  AES-256-GCM backups, no account, no telemetry, and exactly two opt-in
  network paths (Open Food Facts, BYOK image extraction) with payload preview.
  This is the moat; nothing below may weaken it.
- **Fail-closed safety design.** Without a current signed rule pack the app
  reports "not reliably assessable" instead of pretending safety
  (`safety_rules_engine.dart`, `data_pack_verifier.dart`). The Ed25519
  signed-pack channel with expiry and hash validation is the right delivery
  mechanism for clinical data and is reused heavily below.
- **Deterministic, explainable recommendations.** Every recommendation carries
  sources and limitations; correlations are not presented as causes.
- **Solid engineering hygiene.** Pinned SDK, engine unit tests, Pigeon-typed
  native bridges, provenance-preserving health imports, documented release
  gates.

### Gaps between today and the vision

1. **The safety engine has almost nothing to work with.** The shipped pack is
   empty, and the engine only matches exact-string ingredient pairs. There is
   no concept of substance classes, supplements, food, drinks, conditions,
   timing, or cumulative risk. Ibuprofen + alcohol and sertraline +
   ashwagandha are inexpressible today — food and drinks never reach the
   engine at all, even though meals are already logged in the same database.
2. **Everything is free text.** Medications are entered as
   `Sertralin | 50 | mg` lines. A typo, an English spelling, a salt form
   ("sertraline hydrochloride"), or a brand name ("Zoloft") silently defeats
   the exact-match engine. Allergies are a comma-separated string that is
   never used for screening.
3. **No presets.** Conditions are four hardcoded chips (pregnancy, kidney,
   liver, anticoagulants). Diet is a four-item dropdown; celiac disease is not
   representable, and the Open Food Facts lookup does not even request
   allergen tags (`open_food_facts_catalog.dart` fetches only
   `code,product_name_de,product_name,nutriments`).
4. **AI exists only as a BYOK food-photo extractor.** No local model option,
   no assistant, no use of AI for the medication questions that motivate the
   project.
5. **Domain strings are hardcoded German** (engines, models, dialogs) although
   the l10n infrastructure exists — a blocker for a mass-audience open-source
   project.
6. **Warnings arrive late.** Safety assessment surfaces on the dashboard after
   saving, not at the moment of adding a medication, supplement, or drink.
7. **As a day-to-day nutrition tracker it is far behind YAZIO/FDDB.** No
   meal slots, favorites, portion presets, water tracker, weight diary with
   charts, energy-needs calculator, fasting support, shopping list, CSV
   export, or engagement features. Section 2 maps this gap precisely.

## 2. Benchmark — parity with YAZIO and FDDB

What people demonstrably use these apps for, versus CarePilot today. Parity
here means "at least as capable for the user's job" — implemented the
CarePilot way: offline, private, freely available, no ads, no account, and no
monetization.

| Capability | YAZIO / FDDB | CarePilot today | Plan |
|---|---|---|---|
| Food database | FDDB ~875k products (online); YAZIO "95% coverage" (online) | Dev fixture catalog + on-demand OFF lookup | Bundled offline base catalog + OFF (§4) |
| Barcode scanning | Both | Yes (camera + photo) | Keep; add allergen/serving fields (§10) |
| Personal allergen verdict at the shelf | Barcode → product info only; no personal verdict, online-only | No | Shopping Guard: barcode + live-OCR verdict, offline (§4c) |
| AI photo logging | YAZIO PRO-only; FDDB "KI Kalorienzähler" (cloud) | BYOK cloud extractor with confirmation | Parity plus: free and local-model option (§6) |
| Diary UX: meal slots, favorites, recents, copy day | Both, polished | Meals with optional label; copied meals | Full diary UX (§4) |
| Portion presets / household measures | Both | Grams only | Per-food serving sizes (§4) |
| Custom foods & recipes | Both | Yes (manual food, recipes, pantry) | Keep; recipe filters via diet profiles (§4) |
| Energy needs / BMI calculators | Both (YAZIO: calorie, BMI, ideal-weight) | Static defaults (2100 kcal) | BMR/TDEE calculator with override (§4) |
| Per-day / training-day targets | FDDB Premium | No | Yes (§4) |
| Micronutrients vs. reference values | FDDB Premium (DGE-based); YAZIO PRO | 11 nutrients, 14-day source trends | Expanded set + cited DACH/DGE references (§4) |
| Water tracker with reminders | Both | No | Yes (§4) |
| Weight diary, charts, milestones | Both | Import-only; static profile field | Manual diary + trend charts + milestones (§4) |
| Fasting timers (16:8, 5:2, custom) | YAZIO flagship | No | Yes, plus med-aware fasting hints (§4) |
| Meal plans | YAZIO PRO generated plans | Deterministic meal suggestions | Day/week plans from pantry + goals (§4) |
| Shopping list | YAZIO smart grocery list | Pantry quantities exist | Auto list = recipes − pantry (§4) |
| Reports & export | FDDB daily/weekly + CSV export | 7-day report, share as text | Monthly/range reports + CSV/PDF (§4) |
| Tracker/wearable sync | Both via vendor clouds (Fitbit, Garmin, Polar…) | HealthKit / Health Connect (read-only) | Keep system-store route; document vendor paths (§4) |
| Streaks / engagement | Both | No | Optional, private, non-shaming (§4) |
| Widgets / watch quick-log | Both | No | Platform track (§8) |
| Community food DB & forums | FDDB core feature | None (by design: no server) | Not planned; upstream contributions to OFF instead (§9) |
| Ads / subscription / account | Both: account + subscription, key features paywalled | None | Never — CarePilot remains a non-commercial community project |

Two structural advantages to press: **everything works offline** (both
competitors require connectivity for their databases) and **nutrition data
feeds the safety engine** (no competitor connects what you eat to what you
take).

## 3. Non-negotiable principles for everything below

1. **Severity comes only from reviewed rules.** AI may *escalate* ("this
   combination is worth checking — here is why and here is the source"), it may
   never clear, downgrade, or invent a severity. This keeps the existing
   architecture promise: "Text generation cannot assign clinical severity."
2. **Fail-closed stays.** Anything not covered by a current pack remains "not
   reliably assessable", never silently safe.
3. **Local-first stays.** Every AI feature must work fully offline with a
   local model; cloud is per-feature opt-in with the existing
   preview-and-confirm pattern. Default is local.
4. **Every warning is cited.** Source, evidence quality, and review date are
   already in the data model — every new rule type keeps them mandatory.
5. **No dosing advice, ever.** No rule, template, or AI path recommends dose
   changes, catch-up dosing, stopping a prescription, or starting a substance
   (existing release gate; applies to all phases).
6. **Non-commercial access without dark patterns.** No ads, no account, no
   paywall, no paid service, no monetization, and no shame mechanics.
   Engagement features are optional and private; the calorie-free mode stays
   first-class.

## 4. Phase 1 — Structured data, presets, and the daily-driver tracker

The single biggest lever, in two workstreams that share the same foundation:
entity resolution (what the user takes and eats) and profile structure (who
the user is). Workstream B is what makes CarePilot an app people open five
times a day — which is what makes the safety features reach them.

### 4a. Structured health data and presets

- **Bundled substance catalog with autocomplete.** An offline catalog of
  active ingredients with synonyms (German/English/INN), salt forms, ATC
  codes, class flags (SSRI, NSAID, anticoagulant, serotonergic, QT-relevant,
  …) and common brand names. Sources with redistribution-friendly licensing:
  RxNorm (US NLM), WHO ATC index, the EMA Article 57 product database, and
  Wikidata (CC0) as a seed for the German brand→ingredient map, curated in the
  open. Typing "Zoloft" or "Sertralin" resolves to the same normalized
  ingredient with ATC N06AB06. Free-text entry remains as fallback, flagged as
  "unresolved — cannot be safety-checked".
- **Medication and supplement presets.** One tap on "Sertralin 50 mg" fills
  ingredients, strength, form, and class flags. Supplement presets (ashwagandha,
  magnesium, St. John's Wort, vitamin D, …) map to the same catalog so
  supplements participate in every check.
- **Condition profiles (health-diagnostics templates).** Replace the four
  chips with structured, extensible condition presets: celiac disease,
  diabetes, hypertension, renal impairment, hepatic impairment,
  pregnancy/breastfeeding, long-QT, G6PD deficiency, gout, epilepsy, …
  Each profile is a set of machine-readable flags the rules engine consumes
  (contraindications, foods to avoid, monitoring hints).
- **Eating profiles that actually enforce.** Celiac/gluten-free, lactose
  intolerance, nut allergies, vegan/vegetarian, low-tyramine, vitamin-K
  consistent (anticoagulation), … Enforcement points:
  - Open Food Facts lookups request `allergens_tags`, `ingredients_analysis_tags`,
    and `traces_tags` (quick win — one line in the field list);
  - the label OCR parser flags allergen keywords;
  - logging a conflicting food produces an immediate, explained warning;
  - recipe and meal-plan filters derive from the same profiles;
  - the Shopping Guard scanner (§4c) turns the same profiles into an
    at-the-shelf purchase verdict.
- **Full localization.** Move all hardcoded German domain strings into the
  existing l10n pipeline; ship German and English completely.
- **Warn at entry time.** Run the safety engine before saving a new
  medication/supplement/meal and show the assessment in the dialog, not later
  on the dashboard.

### 4b. Nutrition-tracker parity (the YAZIO/FDDB benchmark)

- **Bundled offline food catalog.** Ship a redistributable base catalog so
  search works with airplane mode on: an Open Food Facts country-filtered
  extract (ODbL) merged with USDA FoodData Central generics (public domain);
  the German Bundeslebensmittelschlüssel remains a licensed option via the
  signed-pack channel. On-demand OFF lookup stays for the long tail. Nutri-
  Score shown when the source provides it.
- **Diary UX essentials.** Meal slots (breakfast/lunch/dinner/snacks),
  favorites, recent and frequent foods, copy-from-yesterday, quick-add
  (kcal/macros only), per-food portion presets and household measures (piece,
  slice, EL/TL, cup) from OFF `serving_size` data and the label parser.
- **Targets that fit the person.** BMR/TDEE calculator (Mifflin-St Jeor) with
  goal-rate presets and manual override; per-day and training-day/rest-day
  targets; macro split editor. Calorie-free mode keeps working everywhere —
  targets can be expressed as "portions of protein/veg" instead of numbers.
- **Micronutrient coverage.** Extend the nutrient set (iodine, selenium,
  vitamin A/E/K, B-vitamins, …) with cited DACH/DGE reference ranges per
  profile; keep the existing "source trend" honesty (which foods drove it)
  rather than false-precision percentages.
- **Water tracker** with configurable reminders (reminder service exists).
- **Weight and body diary.** Manual entries alongside imported samples
  (provenance model already supports both), trend line with moving average,
  goal corridor, milestones; waist and other measurements. Charts respect
  calorie-free mode's tone: progress, not judgment.
- **Fasting module (optional).** Timers for 16:8, 5:2, 6:1 and custom
  windows, history, phase notifications — fully local. CarePilot twist: if a
  medication schedule requires intake with food inside a fasting window, the
  deterministic engine says so ("Metformin 08:00 lies in your fasting window —
  discuss timing with your doctor/pharmacist") instead of letting the two
  features contradict each other silently.
- **Meal planning and shopping list.** Extend the deterministic meal
  suggester to day/week plans honoring targets, diet profiles, and pantry
  stock; generate a shopping list as plan minus pantry; check off items and
  update pantry quantities.
- **Reports and export.** Monthly and free-range reports, per-meal and
  per-weekday breakdowns; CSV export of diary, weight, and labs, and a PDF
  report through the existing share flow (temporary-file cleanup pattern
  already exists).
- **Reminders and gentle engagement.** Meal-logging and weigh-in reminders;
  optional, private streaks framed as consistency ("logged 12 days") with no
  loss-shaming, no leagues, no notifications designed to guilt. All engagement
  features are opt-in and excluded from reports.
- **Wearables.** Stay on the system health stores (HealthKit / Health
  Connect) as the integration surface — Garmin, Fitbit, Polar, WHOOP and
  friends all write to them when the user enables it. Document per-vendor
  setup instead of building cloud OAuth clients (keeps the no-server
  promise; the WHOOP analysis in the README already set this precedent).

### 4c. Shopping Guard — a live ingredient verdict at the shelf

For celiac disease and every other eating profile, the question in the
supermarket is binary: can I buy this? Shopping Guard answers it on the spot,
offline, one-handed. It doubles as an accessibility aid — ingredient print is
tiny, and many users physically cannot read it in the store.

- **Two capture paths, one verdict.**
  - *Barcode first:* scan → bundled catalog / Open Food Facts allergen,
    ingredient, and traces tags → verdict. Cheapest and most reliable when
    product data exists.
  - *Live label OCR* for products with no barcode, an unresolvable barcode, or
    missing ingredient data: continuous on-device OCR over the camera stream
    (the ML Kit dependency already in the app supports streaming), not single
    photos.
- **Multi-frame text fusion for robust reads — including bottles.** Each
  frame yields recognized blocks with text, geometry, and confidence. Frames
  are merged by aligning overlapping tokens (spatial anchors plus
  edit-distance clustering) and voting per token across frames, so glare,
  motion blur, hand shake, and partial views average out instead of
  flickering. Curved bottle and jar labels are handled by stitching: the user
  rotates the product and the scanner appends newly revealed segments to the
  consensus text, with a live coverage/stability indicator ("keep turning")
  and a settled state once tokens stop changing.
- **Deterministic verdict, fail-closed.** The consensus text is matched
  against a bundled multilingual allergen vocabulary — the 14 EU FIC
  Annex II allergen groups, gluten-containing cereals and their derivatives
  (malt, seitan, spelt, kamut, …), trace phrases ("kann Spuren von …
  enthalten", "may contain"), and "glutenfrei"/"gluten-free" claims:
  - **Red** — a profile-relevant allergen or trace statement was detected;
  - **Green** — the ingredient list was captured completely (list start and
    end detected) with high token stability and contains no profile-relevant
    matches. Always phrased as "no listed allergens found on the label" —
    a statement about the label, never a safety guarantee;
  - **Unclear (yellow)** — everything else: partial capture, low-confidence
    tokens, unknown terms, or barcode data and label text disagreeing.
    Yellow always names what is missing ("end of ingredient list not seen").
  When both capture paths are available they cross-check each other, and
  disagreement downgrades the verdict to yellow with an explanation. The
  matcher is deterministic, versioned in the repository, and shipped with a
  golden test set of real label texts including OCR-noise cases.
- **Built for the store aisle.** Fully offline (on-device OCR + bundled
  vocabulary; Open Food Facts is optional enrichment), verdict readable at
  arm's length, distinct haptic patterns and optional voice announcement per
  verdict, color-blind-safe iconography (never color alone), and one-tap
  logging of the scanned product into the diary or shopping list.
- **Scan history per product.** Verdict, basis (label text or product data,
  with timestamp), and the captured text are stored locally, so a repeat
  purchase is an instant lookup instead of a re-scan.

## 5. Phase 2 — Interaction engine v2 (the deterministic core)

Extend the rule model from "ingredient A + ingredient B" to subjects and rule
types that cover real life:

- **Subjects:** normalized ingredient · ATC class · supplement · food/drink
  category (alcohol, grapefruit, high-tyramine, vitamin-K-rich, dairy/mineral,
  caffeine) · condition flag · pregnancy status.
- **Rule types:**
  - *Interaction* (pair or class pair) — e.g. SSRI class + NSAID class →
    increased GI bleeding risk (covers sertraline + ibuprofen without a rule
    per pair);
  - *Substance ↔ food/drink* — ibuprofen + alcohol (GI bleeding), grapefruit +
    CYP3A4 substrates, MAOI + tyramine, warfarin + vitamin K variability;
  - *Contraindication by condition* — NSAIDs vs. renal impairment, gluten-
    containing excipients vs. celiac disease;
  - *Duplicate therapy* — same ATC class from two prescribers, not just the
    same string;
  - *Spacing* — minimum-interval rules with hours (levothyroxine vs.
    calcium/iron/magnesium ≥ 4 h). Schedule times are already stored; the
    engine compares them and proposes conflict-free slots. This finally gives
    the existing `SafetySeverity.spacing` real semantics;
  - *Cumulative burden* — count-based rules over class flags: serotonergic
    burden, QT burden, anticoagulant + NSAID + SSRI bleeding stack;
  - *Monitoring hint* — informational, e.g. label-recommended periodic lab
    checks (links to the existing lab-results feature).
- **Meals and drinks flow into the engine.** The recommendation context
  gains today's logged food categories, so "ibuprofen taken, alcohol logged
  the same evening" warns deterministically. The diary UX from §4b is what
  makes this data exist.
- **The CarePilot Community Pack.** A public, versioned rule-pack repository
  built exclusively from redistributable primary sources — openFDA structured
  product labels (public domain), the ONC high-priority DDI list, NIH Office
  of Dietary Supplements fact sheets (covers ashwagandha and friends), LiverTox,
  WHO ATC — with per-rule citations, evidence grade, reviewer, and review
  date. Rules enter through pull requests with a documented pharmacist-review
  workflow. Releases are signed and delivered through the *existing*
  `.carepilot-pack` channel with expiry, and are clearly labeled
  "community-reviewed", distinct from licensed clinical packs which remain the
  bar for regulated production claims (release gates unchanged). Honest note:
  no fully open, clinically maintained DDI database exists — this is the
  transparent middle path, and evidence grading (well-documented vs. "limited
  evidence — monitor", the honest answer for sertraline + ashwagandha) is how
  it stays truthful.
- **In-app signed pack updates** with visible version, evidence date, and
  diff summary.
- **Golden-set regression testing.** A test corpus of known interactions and
  known-negative pairs runs against every pack release; false negatives are
  tracked as release blockers.

## 6. Phase 3 — The AI layer (local by default, cloud by choice)

One abstraction, three backends, per-feature user choice **Off / Local /
Cloud (BYOK)** — default Local where a model is installed, otherwise Off.

- **Runtime.** An `AiEngine` interface with:
  - *On-device GGUF* via llama.cpp bindings (both platforms, 1.7–4 B instruct
    models, quantized, ~1–3 GB) with a managed, checksummed, resumable model
    download that states size and RAM needs up front;
  - *Platform models* where available (Apple Foundation Models, Android
    AICore/Gemma) — zero-download option;
  - *BYOK cloud* — generalize the existing OpenAI-compatible
    `FoodExtractionService` client (endpoint validation, size caps, payload
    preview, per-request confirmation already solved there).
- **Use cases, ordered by value-to-risk:**
  1. **Capture:** food-photo logging with a *local* model option — YAZIO
     paywalls this and FDDB sends photos to the cloud; CarePilot doing it
     free and on-device is a headline feature. Same pipeline reads medication
     boxes and leaflets into structured ingredient/strength candidates, always
     with the existing mandatory-confirmation pattern. A local model may also
     scan Shopping Guard's consensus label text for unusual allergen
     derivatives the vocabulary missed — escalate-only: it can add a warning,
     never produce the green verdict (that stays deterministic, §4c).
  2. **Explain:** turn a deterministic finding into plain language in the
     user's words, strictly grounded in the rule text and its citations
     (RAG over the installed pack; refuses to go beyond it).
  3. **Ask CarePilot:** "Can I take ashwagandha?" → entity-link against the
     catalog → run the deterministic engine over the user's actual medication
     list → AI phrases the result. If the pack has no rule, the assistant says
     so ("not reliably assessable — ask your pharmacist") and may additionally
     search a **bundled offline corpus of public-domain monographs** (NIH ODS,
     LiverTox, openFDA label sections) and present relevant passages with
     citations, visually labeled as "reference excerpts, not a reviewed rule".
     Escalate-only: this path can raise concerns, never give clearance.
  4. **Rule-drafting assistant (for pack maintainers, not end users):** an
     agent that reads primary sources and drafts candidate rules with
     citations into the community-pack review queue. AI output never reaches
     the live engine without human review and signing.
- **Guardrails as code:** severity fields are unwritable from AI paths; AI
  output is always visually labeled; prompt templates, refusal rules, and a
  red-team eval suite (dose-advice attempts, "is it safe" clearance-fishing,
  injection via OCR text) live in the repository and run in CI.

## 7. Phase 4 — Whole-person care (what doctors have no time for)

- **Polypharmacy dashboard.** Group by prescriber (field already exists),
  total active-ingredient view, duplicate-class detection, burden scores, and
  an auto-generated "questions to ask at your next appointment" list.
- **Visit report.** Extend the existing plaintext report into a
  doctor/pharmacy-ready medication + supplement list with schedules,
  adherence, observations, and recent labs.
- **Lab ↔ medication monitoring.** Cited, label-derived hints such as "this
  medication's label recommends periodic sodium monitoring — your last value
  is 14 months old". Informational only.
- **Observation correlation surfacing.** Timing correlations between logged
  observations and medication changes, always presented as correlation.
- **Refill tracking** from pack size + schedule, with local reminders.
- **Caregiver mode.** Multiple local profiles (parent/child), same encryption
  envelope, per-profile app-lock.

## 8. Phase 5 — Open-source distribution, platform polish, and trust

- Reproducible builds; F-Droid, Play, and App Store pipelines with signing
  kept outside the repository (as designed); SBOM and dependency scanning in
  CI (partially exists).
- **Platform surfaces for daily use:** home-screen widgets (today's ring,
  water, next intake), Apple Watch / Wear OS quick logging (water, intake
  taken, weight), app shortcuts. These are the parity items that make a
  tracker habitual.
- Community-pack governance: curation guide, named pharmacist reviewers,
  dispute process, transparent release diffs.
- Accessibility QA and localization beyond DE/EN (the l10n work in Phase 1
  makes community translations possible).
- Project website with a clear, honest scope statement ("documentation and
  reviewed-rule screening — not a medical device, not a diagnosis"), threat
  model, and privacy whitepaper derived from `docs/architecture.md`.
- Keep `docs/release-gates.md` authoritative: EU MDR/medical-device
  classification review before any claim expansion.

## 9. Deliberately not planned

- **Accounts, cloud sync, ads, subscriptions, telemetry.** The absence is by
  design. Multi-device sync, if ever, arrives as user-controlled encrypted
  export/import or local-network transfer — never a CarePilot server.
- **Community forums and a CarePilot-hosted product database.** Serverless by
  design. Product-data gaps route to Open Food Facts contributions (deep-link
  "add this product to OFF"), which improves the commons instead of building
  a silo.
- **Vendor-cloud wearable OAuth integrations.** The system health stores are
  the integration surface; per-vendor documentation covers setup.

## 10. Quick wins (small diffs, do first)

1. Request `allergens_tags,ingredients_analysis_tags,traces_tags,serving_size,serving_quantity,nutriscore_grade`
   in the Open Food Facts lookup — unlocks celiac/allergy screening and
   portion presets with data the app already fetches per barcode.
2. Run the existing safety engine inside the add-medication/supplement dialog
   before saving (engine is pure and cheap; it currently runs only downstream).
3. Bundle a starter synonym table (INN German/English + common salts) in the
   normalizer to de-brittle exact matching before the full catalog lands.
4. Extract hardcoded German strings from `core/domain` into l10n.
5. Give `SafetySeverity.spacing` semantics with stored schedule times
   (pairwise hour-difference check is a few lines in the engine).
6. Water tracker: one table, one card on Today, reminders via the existing
   notification service.
7. Meal slots: add a slot field to meals (schema is versioned/migratable) and
   group the diary by it.
8. Barcode verdict card: once quick win 1 lands, compare the fetched allergen
   and traces tags against the active eating profile and show a
   red/yellow/green verdict card directly in the barcode scanner — the
   Shopping Guard MVP (§4c) without the live-OCR path.

## 11. Sequencing rationale

Phase 1 before everything: without entity resolution, every rule and every AI
answer stands on sand — and without a daily-driver diary (§4b) the safety
engine has no food data to check. §4a and §4b are parallel workstreams on the
same foundation. Phase 2 before Phase 3: the AI layer is only safe when a
deterministic, citable engine exists for it to be grounded in. Phases 4–5 are
parallelizable once the core is trustworthy. Throughout, the existing
fail-closed contract is the feature — an app that says "I don't know — ask
your pharmacist, and here is the list to show them" is more valuable, and more
credible, than one that guesses. And the tracker parity is not a detour: it is
what puts the safety engine in front of people every day, with data no
competitor connects.
