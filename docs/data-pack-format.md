# Offline data packs

> [!IMPORTANT]
> Capi release builds do not enable clinical rule packs. Capi is personal
> self-care organization software and does not provide healthcare or clinical
> decision support. This document describes a legacy developer extension only.
> Enabling it would change the product's intended purpose and requires a
> separate product, regulatory analysis, claims, branding, and release
> decision.

Clinical rule data is distributed separately as a signed `.carepilot-pack`.
Development fixtures are not clinical data and must never be relabeled as such.

Format version 1 is a UTF-8 JSON envelope. `payload` is a base64-encoded JSON
document and `signature` is the base64 Ed25519 signature over those exact
payload bytes:

```json
{
  "format": "carepilot-pack",
  "version": 1,
  "payload": "base64-json-payload",
  "signature": "base64-ed25519-signature"
}
```

The decoded payload contains `manifest` and `rules`. Its manifest requires
`schemaVersion`, `professionalVersion`, `evidenceDate`, `expiresAt`, `license`,
and a lowercase SHA-256 `hashes.rules` over the JSON-encoded rules array. The
embedded verifier checks size, signature, schema, validity window, required
metadata, and hash before data may reach the deterministic safety engine.

The envelope remains at version `1`; `manifest.schemaVersion` describes the
signed rule payload instead. Schema `1` preserves the original literal,
`class:`, `food:`, and `condition:` rule-subject behavior. It deliberately
does **not** permit `atc:` subjects, so an already signed v1 pack cannot gain
new clinical meaning merely because the app learns an additional matcher.

Schema `2` additionally permits an ATC subject written as
`atc:<WHO-hierarchy-code>`. The code is canonicalized to uppercase and must
be one complete WHO hierarchy level: `N`, `N06`, `N06A`, `N06AB`, or
`N06AB06`. Whitespace, separators, incomplete levels, and unsupported main
groups are rejected rather than treated as literal ingredients. The verifier
checks this stable hierarchy grammar, not membership in a changing external
ATC index. An ATC parent and child may not be paired in one rule because a
single ingredient could match both;
the same ATC selector requires `minimumMatchCount: 2`. ATC may safely be
paired with a disjoint ATC selector, `food:`, or `condition:` selector.

A missing, expired, malformed, or incorrectly signed pack produces
"not reliably assessable". It must never produce a positive safety clearance.
Production builds require a pinned vendor public key and a license permitting
offline redistribution and updates.
