**English** | [Português (Brasil)](README.pt-BR.md)

# Cybersecurity Risk Dashboard

An offline, reproducible executive dashboard for the fictional Aster Vale Industries. It joins all 17 unvalidated risk hypotheses and corresponding open treatment/evidence actions from ISO 27001 Gap Assessment by source check. This is a read-only educational snapshot, not an approved enterprise risk register.

## Quick start

From this directory, open [the sample dashboard](reports/sample/dashboard.html) in a local web browser (download the HTML if GitHub shows source). No server, login, network request or external library is required. Filter the register by priority, owner or overdue status; the heatmap and executive totals always represent the full snapshot.

With Python 3.10+ and the preceding project present:

```sh
python3 src/build.py --out work-results
python3 -m unittest discover -s tests -v
node tests/filter_check.js reports/sample/dashboard.html
```

The output directory must not exist. Use `--as-of 2027-02-01` with a fresh directory for a hypothetical later snapshot, not a claim of actual missed deadlines. The optional browser integration check requires Playwright and a working Chromium installation: `python tests/browser_check.py reports/sample/dashboard.html /path/to/chromium`.

## Executive snapshot (2026-12-29)

| Metric | Result |
| --- | --- |
| Open hypotheses | 17 |
| Critical / High / Medium / Low | 3 / 8 / 5 / 1 |
| High or critical concentration | 11 of 17 (64.71%) |
| Open evidence requests | 2 |
| Overdue actions as of snapshot | 0 |
| Residual risks assessed / approved | 0 / 0 |

Critical hypotheses: risk planning, privileged access isolation and backup recovery assurance. The appropriate next step is owner validation and evidence review before treatment approval, not automatic risk acceptance.

[Methodology and decision rules](docs/methodology.md) · [Risk register CSV](reports/sample/risk_register.csv) · [Metrics JSON](reports/sample/summary.json)

## Validation

16 Python unit tests passed; two independent generations were byte-identical. Node.js exercised the actual generated filter script using a minimal DOM contract, including combined filters and reset. A full browser test is supplied but could not run locally because the Chromium executable was unavailable. No claim of browser-rendering certification or live operational use is made.

The supplier-assurance hypothesis R-G15 is a starting input for Third-Party Risk Assessment; not a concluded supplier risk rating. See the separate AD governance toolkit for synthetic identity audits.
