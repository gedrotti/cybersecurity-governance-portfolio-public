# Public-edition verification

This edition is derived from synthetic, previously validated portfolio artifacts. It includes all seven governance case studies and the AD toolkit, with curated, reproducible test evidence. Historical reports and logs remain in the previous public snapshot; the current tree retains the necessary fixture evidence and selected human-readable outputs. Original historical Git objects are not part of this edition. Historical evidence identifiers are not public commit links. No live directory, production data, or recruiter personal data is used.

Start with the [portfolio](../../README.md), [deliverable inventory](../deliverables-inventory.md), or [case studies](../case-studies/README.md). The standalone [website](../../website/index.html) links to the public-edition GitHub files. Download HTML dashboards and open them locally rather than relying on GitHub's source viewer.

The current release verification distinguishes historical execution from new execution. The provided workflow runs portable checks, parser and Pester tests inside a network-isolated Linux runner, and native Chromium tests. No job may contact a real AD environment. The [recorded workflow run](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53010998129) completed successfully on 2026-12-31 for commit `4fa056e6829b900c62166ee00382d1ba3f1cde75`.

All files in this edition, except the manifest itself, are listed in the [current payload manifest](../deliverables-manifest.json). For offline verification:

```sh
python -B docs/public-release/check_public.py
```

## Verified release test results

| Check | Result |
| --- | ---: |
| Native Pester | 1,988 passed, 0 failed, skipped or inconclusive |
| PowerShell parser | 90 files, no parser errors |
| Portable tests and controls | 189 passed |
| Native Chromium | 19 passed |

[GitHub Actions evidence](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53010998129) includes a reproducible workflow and separate logs for native PowerShell and the browser. Results apply to synthetic fixtures, not a live directory, production readiness or legal compliance. The public-access check is separate from these offline and browser tests.

[Curated inventory and historical archive](../deliverables-inventory.md).
