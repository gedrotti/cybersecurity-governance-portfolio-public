**English** | [Português (Brasil)](README.pt-BR.md)

# Professional portfolio website | Bilingual preview

Download [index.html](index.html) and open it locally. No server, installation, third-party fonts, trackers, cookies or runtime network access are needed. The page features the AD toolkit outputs, shows synthetic results from seven case studies and links directly to the artifacts and documentation. Links point to the public portfolio edition.

For interactive HTML dashboards, use Download raw file on GitHub and open locally; GitHub does not render the dashboard. Deliverable and documentation links point to the public repository main branch. All outputs are included in this edition. See the [portfolio](../README.md) and [inventory](../docs/deliverables-inventory.md).

English is the default. Select PT-BR for Brazilian Portuguese or EN to return to English. Metadata, accessible labels, headings, descriptions, metrics and counts change with the language; the selected filter remains. Eight documentation links switch language, while output links explicitly identify EN/PT-BR where applicable. With JavaScript disabled, English content and all output links remain available.

## Validation

[Validation evidence](showcase-validation.json)

* `node website/tests/check.js`: original navigation and language contract.
* `python website/tests/showcase_check.py`: project-to-deliverable links, metrics, and static controls.
* `python website/tests/browser_check.py /path/to/chromium`: browser checks when Playwright/Chromium are available. Desktop/mobile visual and assistive-technology review remain necessary.

Fictional case studies do not demonstrate actual deployments, certification or legal compliance. No deployment or analytics are included. Noindex is not access control.

## GitHub Pages

[Hosted portfolio](https://gedrotti.github.io/cybersecurity-governance-portfolio-public/) renders the six selected bilingual HTML reports directly. The downloadable preview above remains unchanged. Build an allowlisted static payload with `python website/build_pages.py /path/to/empty-output` and validate with `python website/tests/check_pages.py`. Publish the generated files (not the repository source tree) to the dedicated `gh-pages` branch, root source. Changes require review and a fresh build. No standalone executable scripts, fixtures, raw logs or private repository files are deployed. The hosted page retains the original noindex guidance; noindex is not access control.
