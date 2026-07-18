# Pinned Prescribable RxNorm inputs

These files are the response bodies used to generate
`assets/data/rxnorm_substance_catalog.json`. `allconcepts-IN-PIN.json.gz` is a
lossless gzip-compressed copy of the unmodified response body; its pinned hash
is calculated after decompression.

- `allconcepts-IN-PIN.json.gz` — `GET https://rxnav.nlm.nih.gov/REST/Prescribe/allconcepts.json?tty=IN%20PIN`
- `version.json` — `GET https://rxnav.nlm.nih.gov/REST/version.json`

They represent the 6 July 2026 RxNorm release (API version `3.1.354`) and are
public-domain U.S. Government work. Their SHA-256 values are pinned in the
generator and generated bundle. Do not edit either response body manually.

From the repository root, verify the source hashes and deterministic output
without contacting RxNorm:

```sh
dart run tool/generate_rxnorm_substance_catalog.dart --check
```

When updating the snapshot, fetch both endpoints, preserve the raw response
bodies, and update the release metadata, hashes, validation expectations, and
the generated bundle together in one reviewed change.
