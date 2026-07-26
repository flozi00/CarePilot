# Data-protection release record

Status: working template; not approved
Last updated: 26 July 2026

This record combines the operator fields, processing-activity register,
data-protection impact assessment (DPIA) screening, risk treatment, and release
sign-off needed before an official Self binary is distributed. It documents
technical facts from the current repository, but the final controller,
jurisdiction, scale, markets, third-party terms, and legal bases must be supplied
by the release owner and reviewed by qualified counsel.

## 1. Release and controller identity

| Field | Required value |
| --- | --- |
| Release owner | `TO BE COMPLETED` |
| Signed commit | `TO BE COMPLETED` |
| App version/build | `TO BE COMPLETED` |
| Android application ID | `net.flozi.capi` |
| iOS bundle ID | `com.carepilot.mobile` — freeze or change before first upload |
| Distribution model | `TO BE COMPLETED` |
| Intended countries/regions | `TO BE COMPLETED` |
| Controller legal name | `TO BE COMPLETED` |
| Legal form and representative | `TO BE COMPLETED` |
| Serviceable address | `TO BE COMPLETED` |
| Privacy contact | `TO BE COMPLETED` |
| DPO, if required | `TO BE COMPLETED / NOT REQUIRED WITH REASON` |
| EU/UK/other representative, if required | `TO BE COMPLETED / NOT REQUIRED WITH REASON` |
| Supervisory authority | `TO BE COMPLETED` |
| Apple/Google trader and developer status | `TO BE COMPLETED` |
| Privacy/product/regulatory reviewers | `TO BE COMPLETED` |

Do not release while any operator-dependent public website field still contains
a placeholder.

## 2. Data-flow boundary

Self's default architecture is local-first:

1. The user enters or imports permitted records.
2. Self stores them in an encrypted on-device SQLCipher database.
3. A random database key remains in non-synchronizing device secure storage.
4. There is no Self account, backend, analytics, advertising, crash reporting,
   telemetry relay, or automatic cloud synchronization.
5. Each optional catalog service has an independent, off-by-default consent.
6. Image analysis requires a configured endpoint, payload preview, and
   confirmation for every image.
7. Exports and backups occur only after an explicit user action.

The final legal role assessment must not assume that "local-first" automatically
places every activity outside GDPR or other data-protection law.

## 3. Record of processing activities

Complete this table under GDPR Article 30 where required and retain evidence for
any claimed exemption.

| Activity | Data subjects/data | Purpose | Role | Article 6 basis | Article 9 condition | Recipients/transfers | Retention | Safeguards/owner |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| GitHub Pages website delivery | Visitors; IP, request/device/referrer metadata handled by GitHub | Deliver and secure the public website | `ASSESS` | `ASSESS` | N/A unless visitor submits sensitive data elsewhere | GitHub/Microsoft; international-transfer review required | Per final GitHub terms and account setup | No project analytics/cookies; owner `TBD` |
| Repository issues/contributions | Contributors/reporters; GitHub identity, content, logs | Open-source development and support | `ASSESS` | `ASSESS` | Sensitive data prohibited; handling plan required if received | GitHub and public readers | Repository policy / deletion constraints | Templates warn against personal data; owner `TBD` |
| Private vulnerability reports | Reporters; contact, security details, possible synthetic evidence | Coordinate vulnerability handling | `ASSESS` | `ASSESS` | Health data prohibited | GitHub private advisories, named maintainers | Incident policy `TBD` | Restricted access; secure channel; owner `TBD` |
| Store distribution and developer account | Testers/users; store account and device/delivery metadata held by Apple/Google | Distribute, sign, update, and support the app | `ASSESS` | `ASSESS` | Usually no Self health record | Apple/Google; their roles and transfers | Store agreement/publisher policy | Least-privilege account access; owner `TBD` |
| On-device app processing | Adult users; profile, nutrition, medication, activity, labs, measurements, cycle, health imports | User-requested self-care organization | `ASSESS` | `ASSESS` | `ASSESS` | No Self backend; platform APIs on device | User-controlled until deletion/reset/uninstall | Encryption, minimization, read-only health access |
| Optional public catalog lookup | Users; typed term/GTIN and network metadata | Return reviewable identity/product candidates | `ASSESS` | `ASSESS` | Determine whether a term can reveal health data | Open Food Facts, U.S. NLM RxNorm, NIH DSLD; transfer review | Recipient terms | Separate consent, allowlist, no profile attachment |
| User-selected model analysis | Users; confirmed food image, bounded OCR text, model ID, credential | Return editable meal candidates | `ASSESS` | `ASSESS` | Explicit health-data analysis required | User-selected local or HTTPS provider | Selected-provider terms | Payload preview, per-image confirmation, exclusions |
| Explicit export/share | Users and chosen recipients; selected summary/CSV | User-directed copy or sharing | `ASSESS` | `ASSESS` | `ASSESS` | Recipient chosen by user/platform share service | User/recipient controlled | Plaintext warning, temporary source cleanup |
| Portable backup | Users; selected database content in ciphertext | User-controlled recovery/migration | `ASSESS` | `ASSESS` | `ASSESS` | Storage location chosen by user | User controlled | Argon2id + AES-256-GCM; credentials/consents excluded |

## 4. GDPR transparency fields

The final privacy notice must contain, where applicable:

- controller and DPO/representative identity and direct contact;
- each purpose, personal-data category, Article 6 basis, and Article 9
  condition;
- recipients/categories of recipients and international-transfer mechanisms;
- retention periods or objective criteria;
- whether data provision is required and the consequences of not providing it;
- rights to access, correction, deletion, restriction, portability, objection,
  and consent withdrawal;
- complaint route to the competent supervisory authority;
- source of indirectly obtained health-store data;
- meaningful information about any solely automated decision with legal or
  similarly significant effects (the current product must not make such a
  decision);
- change/version process and effective date.

The current website contains every technical section and visibly marks the
operator-dependent fields. Fill the values; do not hide or delete the release
warning while placeholders remain.

## 5. DPIA screening

### Screening questions

| Criterion | Current observation | Decision/evidence |
| --- | --- | --- |
| Special-category health data | Yes, stored and compared on device | DPIA screening required |
| Large scale | No central Self collection; installed user population may still be large | `ASSESS FOR FINAL ROLE/SCALE` |
| Systematic monitoring | App records/imports only at user request; no remote publisher monitoring | `ASSESS` |
| Innovative technology | Local encrypted aggregation, health-store imports, optional image models | `ASSESS` |
| Automated evaluation/scoring | Deterministic descriptive prompts; no legal/similarly significant decision intended | Verify exact UI/claims and rules |
| Vulnerable subjects | Adult target; health context can create vulnerability; children not intended | High-sensitivity design required |
| Data matching/combination | Nutrition, medication, activity, recovery, labs, cycle, and health-store data can be viewed together | Risk criterion present |
| Denial of service/right | No account or essential service; local loss can affect user records | Availability/recovery risk present |
| Cross-border recipients | Optional U.S./global catalog or chosen model endpoints | Transfer/recipient review required |

### Screening outcome

Provisional outcome: conduct and approve a full DPIA before public binary
distribution. Even if final counsel concludes that the publisher is not
controller for some purely local processing, the same assessment remains useful
for privacy by design, store declarations, product safety, and evidence.

Final DPIA owner, methodology, approval date, and conclusion:
`TO BE COMPLETED`.

## 6. Necessity and proportionality

For every data category and permission, record:

1. the visible user benefit;
2. why the feature cannot use less or less-sensitive data;
3. why local processing and read-only access are sufficient;
4. why the retention period is necessary;
5. how consent/permission can be refused or revoked without dark patterns;
6. whether a lower-risk alternative exists;
7. whether the wording stays inside the non-medical intended purpose.

Current proportionality controls include local-first storage, no account,
read-only health access, separate optional consents, no profile attachment to
catalog requests, per-image payload preview, user-confirmed persistence, manual
export, and full local reset.

## 7. Risk and treatment register

Score likelihood and impact on the release owner's approved scale, then attach
evidence to each control.

| Risk to people | Existing control | Remaining work / acceptance owner |
| --- | --- | --- |
| Device loss or unauthorized access exposes intimate records | SQLCipher, device key, optional app lock, protected previews, OS backup disabled | Real-device encryption/lock/preview tests; owner `TBD` |
| Plaintext export reaches the wrong recipient | Explicit warning, platform chooser, temporary-source cleanup | Test Android cache behavior and wording; residual risk acceptance `TBD` |
| Backup loss, weak passphrase, or irreversible loss | Argon2id, AES-256-GCM, user-chosen location, confirmation | Usability/recovery test and password guidance; owner `TBD` |
| Optional service receives more data than expected | Fixed hosts/payloads, separate consent, minimization, packet limits | Clean-build packet capture and current provider review; owner `TBD` |
| Private HTTP model traffic is observed on local network | Only private/local addresses, explicit configuration and warning | Decide whether to ship cleartext route; security/legal sign-off `TBD` |
| External model retains or trains on an image | Payload preview and user-selected endpoint | Provider-specific disclosure/terms; consider blocklist/allowlist policy |
| Incorrect data or output influences a medical decision | Non-medical claims, confirmations, fail-closed safety, warnings | Clinical/product-language QA across every screen and screenshot |
| Health permission over-collection | Granular read-only manifests and user-visible purpose | Exact-build permission audit; remove unused permissions |
| Correlations imply diagnosis, causation, fertility, or prediction | Coverage thresholds and descriptive wording | Professional review of every trend/cycle state and localization |
| Deletion is incomplete or misunderstood | Individual deletion, full crypto-erasure, public data-controls page | Real-device deletion/uninstall test; independent-copy explanation |
| Modified build is mistaken for official Self | Trademark policy and distinct-build requirement | Store/name clearance, signing identity, brand enforcement plan |
| Dependency, dataset, or model compromise | Lockfile, source provenance, signed pack boundary | SBOM, vulnerability scan, source-license review, update/revocation owner |
| Child uses an adult health app | Adult target and no child design | Age-rating/target-audience review; avoid child-directed marketing |
| Public issue contains real sensitive data | Templates and support warnings | Named moderation/deletion/escalation playbook |
| Hosting/provider logs create an undisclosed transfer | GitHub Pages identified in privacy notice | Final contract/role/transfer/retention review |

No high residual risk may be accepted silently. Record the decision maker,
reason, evidence, expiry/review date, and whether supervisory-authority prior
consultation is required.

## 8. Technical and organizational measures

- access control and least privilege for developer, store, repository, signing,
  support, privacy, and security systems;
- MFA, protected branches, required CI, private vulnerability reporting, and
  tested recovery for publisher accounts;
- production signing keys outside the repository with documented rotation and
  revocation;
- encryption at rest and in portable backups, secure key storage, and secret
  scanning;
- dependency/SBOM, provenance, licensing, vulnerability, and update processes;
- consent/version evidence and data-flow/network regression tests;
- data-minimization and privacy review for every feature change;
- incident triage, containment, legal notification assessment, user
  communication, remediation, and post-incident review;
- tested rights-request routing that explains when Self holds no server copy;
- retention and secure disposal schedules for support, store, security, and
  release evidence;
- training for anyone handling security reports or potentially sensitive
  support content.

## 9. Incident and rights-response ownership

Complete:

- Security lead: `TO BE COMPLETED`
- Privacy lead: `TO BE COMPLETED`
- Product-safety lead: `TO BE COMPLETED`
- Store incident contact: `TO BE COMPLETED`
- Out-of-hours escalation: `TO BE COMPLETED`
- Rights-request inbox: `TO BE COMPLETED`
- Identity-verification method: `TO BE COMPLETED`
- Breach assessment and authority-notification procedure: `TO BE COMPLETED`
- User-notification templates and accessible channels: `TO BE COMPLETED`
- Independent-provider escalation list: `TO BE COMPLETED`
- Signed-build withdrawal/update process: `TO BE COMPLETED`

Never request a full health database or backup merely to verify identity for a
rights or support request.

## 10. Final approval

- [ ] Controller, publisher, direct contacts, trader status, markets, and
  representatives are final.
- [ ] Article 6/9 analyses and processing roles are approved.
- [ ] Records of processing and DPIA are complete, with residual risks signed.
- [ ] Provider terms, international transfers, and retention are approved.
- [ ] Public privacy/legal/terms/support/accessibility pages have no
  placeholders.
- [ ] Apple and Google declarations match the exact binary and packet capture.
- [ ] Product claims and medical-device classification are approved.
- [ ] Security, deletion, permissions, accessibility, localization, and
  real-device evidence is attached.
- [ ] Incident, rights, correction, update, and withdrawal owners have tested
  their procedures.
- [ ] Final decision record identifies reviewers, evidence, accepted risks, and
  sign-off date.

Release decision: `BLOCKED UNTIL ALL REQUIRED ITEMS ABOVE ARE COMPLETE`.

## Authoritative starting points

- [European Commission: information that must be given to individuals](https://commission.europa.eu/law/law-topic/data-protection/information-business-and-organisations/principles-gdpr/what-information-must-be-given-individuals-whose-data-collected_en)
- [GDPR official text](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)
- [Germany: section 5 DDG](https://www.gesetze-im-internet.de/ddg/__5.html)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Google Health Content and Services policy](https://support.google.com/googleplay/android-developer/answer/16679511)
