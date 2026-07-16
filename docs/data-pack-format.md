# Offline data packs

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

A missing, expired, malformed, or incorrectly signed pack produces
"not reliably assessable". It must never produce a positive safety clearance.
Production builds require a pinned vendor public key and a license permitting
offline redistribution and updates.
