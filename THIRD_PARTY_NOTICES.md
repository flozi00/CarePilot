# Third-party notices

CarePilot depends on open-source packages and platform components that retain
their own copyright and license terms. The Apache License 2.0 for CarePilot does
not replace those terms.

The authoritative dependency sets are `pubspec.lock`, `ios/Podfile.lock`, the
Swift package lockfiles, and the Android Gradle configuration. Flutter's in-app
license page displays notices registered by Flutter and Dart packages. A binary
distributor must additionally review and include notices required by transitive
native iOS and Android dependencies; the in-app registry must not be assumed to
cover every native artifact.

## Runtime services and data

- **Open Food Facts:** optional GTIN barcode lookup and separately consented
  typed food-text search use the independently operated Open Food Facts API.
  Its database is offered under the Open Database License (ODbL); database
  contents and product images can have additional terms. No Open Food Facts
  database dump is bundled in this repository. See the [terms of
  use](https://world.openfoodfacts.org/terms-of-use) and [API
  documentation](https://openfoodfacts.github.io/openfoodfacts-server/api/).
- **RxNorm:** optional, separately consented ingredient/medication identity
  search uses the U.S. National Library of Medicine's RxNorm API. The result is
  a manual-review identity suggestion, not clinical advice or an approved
  medication record. No RxNorm data dump is bundled. The API is subject to its
  [official documentation and terms](https://lhncbc.nlm.nih.gov/RxNav/APIs/RxNormAPIs.html).
  This product uses publicly available data from the U.S. National Library of
  Medicine (NLM), National Institutes of Health, Department of Health and Human
  Services; NLM is not responsible for the product and does not endorse or
  recommend this or any other product.
- **NIH Dietary Supplement Label Database (DSLD):** optional, separately
  consented supplement/product search and user-selected U.S. label retrieval
  use the NIH Office of Dietary Supplements DSLD API. Label data is for manual
  review only and does not confirm a current product, quality, dose, or safety.
  No DSLD data dump is bundled. See the [DSLD API
  documentation](https://api.ods.od.nih.gov/dsld/v9/) and the NIH [DSLD source
  page](https://ods.od.nih.gov/Research/Dietary_Supplement_Label_Database.aspx).
  Distributors must recheck current source terms, attribution, and applicable
  data-use conditions before releasing a binary.
- **User-configured AI endpoint:** the project does not provide or select an AI
  service. The user and any binary distributor are responsible for the selected
  provider's terms, privacy practices, output rights, and regional availability.
- **Apple HealthKit and Android Health Connect:** these are platform services,
  not part of CarePilot. Their names and marks belong to their respective
  owners, and their platform terms continue to apply.

## Bundled development data

`assets/data/food_catalog.json` is explicitly marked as a development-only
fixture, and `assets/data/safety_pack.json` contains no clinical interaction
rules. Neither file is evidence of clinical validity. The food fixture must not
ship in a public binary until its provenance and redistribution rights have
been recorded and approved. Production clinical packs must come from a licensed,
professionally maintained source under the controls documented in
`docs/data-pack-format.md`.

If a notice is missing or inaccurate, report it before distributing the affected
artifact. Do not remove third-party copyright or attribution notices.
