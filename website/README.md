**English** | [Português (Brasil)](README.pt-BR.md)

# Professional portfolio website | Bilingual preview

[Open the live portfolio](https://gedrotti.github.io/cybersecurity-governance-portfolio-public/) to explore the reports directly. The opening presents three business decisions and a visual summary derived from the risk dashboard, using strictly fictional data. All seven case studies and the AD toolkit remain available.

For an offline preview, download [index.html](index.html) and open it locally. The image is embedded; no external fonts, trackers, cookies or automatic network connections are required. Documentation links open the public repository. See the [portfolio](../README.md) and [inventory](../docs/deliverables-inventory.md).

English is the default. Select PT-BR for Brazilian Portuguese or EN to return to English. Metadata, accessible labels, headings, descriptions, metrics and counts change with the language; the selected filter remains. Eight documentation links switch language, while output links explicitly identify EN/PT-BR where applicable. With JavaScript disabled, English content and all output links remain available.

## Validation

[Validation evidence](showcase-validation.json)

* `node website/tests/check.js`: original navigation and language contract.
* `python website/tests/showcase_check.py`: project-to-deliverable links, metrics, and static controls.
* `python website/tests/browser_check.py /path/to/chromium`: browser checks when Playwright/Chromium are available. Desktop/mobile visual and assistive-technology review remain necessary.

Fictional case studies do not demonstrate actual deployments, certification or legal compliance. No analytics are embedded. Noindex is not access control.

## GitHub Pages

[Hosted portfolio](https://gedrotti.github.io/cybersecurity-governance-portfolio-public/) renders the six selected bilingual HTML reports directly. The downloadable preview remains self-contained. Build an allowlisted static payload with `python website/build_pages.py /path/to/empty-output` and validate with `python website/tests/check_pages.py`. Publish the generated files (not the repository source tree) to the dedicated `gh-pages` branch, root source. Changes require review and a fresh build. No standalone executable scripts, fixtures, raw logs or private repository files are deployed. The hosted page retains the original noindex guidance; noindex is not access control.
