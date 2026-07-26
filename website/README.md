# Self website

This directory is the dependency-free static website published through GitHub
Pages. It contains the bilingual landing page, real synthetic-data app
screenshots, and public privacy, data-processing, data-control, safety, terms,
legal-notice, support, and accessibility pages.

## Local preview

From the repository root:

```sh
node tool/validate_website.mjs
python3 -m http.server 8080 --directory website
```

Open `http://localhost:8080/`.

## GitHub Pages

The `pages.yml` workflow validates and deploys `website/` after changes reach
`main`, or when started manually.

One repository-owner step is required on GitHub:

1. Open **Settings → Pages**.
2. Under **Build and deployment**, choose **GitHub Actions** as the source.
3. Run the **Deploy Self website to GitHub Pages** workflow or push a website
   change to `main`.

Expected URL: `https://flozi00.github.io/CarePilot/`.

GitHub Pages is public even when supported for a private repository. Never add
personal records, secrets, signing material, credentials, private legal advice,
or unreleased evidence to this directory.

## Release status

The public legal pages intentionally contain visible publisher placeholders.
They may be published as project transparency, but they are not final store
documents until the release owner completes and approves:

- controller/publisher identity and direct contacts;
- legal bases, Article 9 analysis, recipients, transfers, and retention;
- German provider information and EU trader status;
- exact Apple App Privacy and Google Data safety/Health app declarations;
- governing law, consumer wording, monitored support, accessibility contact,
  and final effective dates.

See `docs/app-store-release.md`, `docs/google-play-release.md`,
`docs/store-privacy-declarations.md`, and
`docs/data-protection-release-record.md`.
