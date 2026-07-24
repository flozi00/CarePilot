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
  medication record. Online results are not persisted. The API is subject to
  its [official documentation and terms](https://lhncbc.nlm.nih.gov/RxNav/APIs/RxNormAPIs.html).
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

## Bundled food and development data

- **USDA FoodData Central / FNDDS:** `assets/data/food_catalog.json` is a
  generated, bounded FNDDS survey-food catalog from the USDA Food and Nutrient
  Database for Dietary Studies (FNDDS) 2021–2023 release published in October
  2024. Its manifest records the source URL, CC0 1.0 license, and SHA-256 of
  the extracted, uncompressed `surveyDownload.json` input;
  `tool/generate_fndds_food_catalog.dart` verifies that hash before generating
  the asset. The original 63 MB JSON input is not included in this repository.
  USDA states that FoodData Central data are public-domain and published under
  CC0 1.0, and requests source attribution. Cite: U.S. Department of
  Agriculture, Agricultural Research Service, FoodData Central,
  <https://fdc.nal.usda.gov/>. See the [official download
  page](https://fdc.nal.usda.gov/download-datasets/) and [licensing
  statement](https://fdc.nal.usda.gov/). The bundle is not a complete
  DACH/FDDB or branded-product catalog, and some source descriptions retain
  named products as nutrition-only survey records. It deliberately includes no
  barcode or allergen/safety inference.
- **Max Rubner-Institut / BLS 4.0:** `assets/data/bls_food_catalog.json` is a
  modified, generated subset of the Bundeslebensmittelschlüssel (BLS) 4.0
  German nutrient database. The source publishes 7,140 foods and 138 nutrient
  components under CC BY 4.0. CarePilot retains 7,025 foods with complete core
  nutrients after its documented infant/medical/enteral/supplement/
  meal-replacement exclusions, selects the macro- and micronutrients supported
  by the app, converts decimal and file formats, and adds no barcode,
  ingredient, allergen, or clinical-safety inference. The asset manifest
  records the official workbook and generator-input SHA-256 values;
  `tool/generate_bls_food_catalog.dart` verifies the CSV input before
  generation. Cite: Max Rubner-Institut (2025):
  *Bundeslebensmittelschlüssel (BLS), Version 4.0 – Deutsche
  Nährstoffdatenbank*, Karlsruhe,
  [DOI 10.25826/Data20251217-134202-0](https://doi.org/10.25826/Data20251217-134202-0).
  See the [official download and license
  page](https://blsdb.de/download) and [CC BY
  4.0](https://creativecommons.org/licenses/by/4.0/). The Max
  Rubner-Institut does not endorse CarePilot.
- **NLM Prescribable RxNorm:** `assets/data/rxnorm_substance_catalog.json` is
  a generated, bounded offline snapshot of Prescribable RxNorm IN and PIN
  identity terms from the 6 July 2026 release. Its manifest records the source
  API version, input-response SHA-256 values, selection counts, and content
  revision; `tool/generate_rxnorm_substance_catalog.dart` verifies both input
  hashes before generating the asset. The exact public response bodies are
  versioned in `tool/data/rxnorm/2026-07-06/`, so a clean checkout can run
  `dart run tool/generate_rxnorm_substance_catalog.dart --check` without a
  network request. RxNorm data are public-domain U.S. Government work; retain
  the NLM attribution and disclaimer above. This bundle is only a U.S.-oriented
  name-lookup aid: it deliberately contains no dose, timing, ATC, class,
  interaction, or safety information and does not expand the reviewed
  CarePilot safety catalog.
- `assets/data/safety_pack.json` contains no clinical interaction rules and is
  a development fixture. Production clinical packs must come from a licensed,
  professionally maintained source under the controls documented in
  `docs/data-pack-format.md`.

If a notice is missing or inaccurate, report it before distributing the affected
artifact. Do not remove third-party copyright or attribution notices.
