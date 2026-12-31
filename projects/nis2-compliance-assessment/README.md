**English** | [Português (Brasil)](README.pt-BR.md)

# NIS2 Readiness Assessment — directive-level exercise

A fictional EU automotive manufacturing subsidiary of Aster Vale Industries (assumed NACE Rev. 2 division 29, 320 aggregated staff) is the case study. An indicative important-entity classification follows Annex II and Articles 2–3 of Directive (EU) 2022/2555 under stated assumptions. No Member State is selected. National implementation, competent authority, sector-specific exceptions and designation are **not assessed**. This cannot establish legal applicability or compliance.

## Deliverables

* [Scope assumptions](data/scope.json)
* [Original obligation-to-evidence mapping](data/assessment.csv): 15 selected checks covering Articles 20, 21(2)(a)–(j), and selected Article 23 topics.
* [Methodology and scope](docs/methodology.md) and [incident tabletop workflow](docs/incident-workflow.md).
* [Sample remediation register](reports/sample/remediation.csv), [readiness summary](reports/sample/summary.json) and [simulated incident timelines](reports/sample/incident_timelines.json).

## Demonstration snapshot (2026-12-29)

| Indicator | Result |
| --- | --- |
| Selected checks | 15 |
| Supported / Partial / Gap / Unknown | 2 / 8 / 3 / 2 |
| Evidence coverage | 86.67% |
| Sample readiness index | 46.15% |
| Open actions / evidence requests | 13 / 2 |
| Critical / High / Medium actions | 3 / 9 / 1 |
| Incident scenarios | 3 |
| Actual notifications | 0 |

The ISO 27001, risk and supplier assessments are reused as fictional evidence references, not proof of operating effectiveness. Supported indicates limited fixture support only. The numeric score is educational, not a legal compliance percentage.

## Reproduce

From this project directory with Python 3.10+ and previous projects present:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

A fresh output directory is required. 21 tests passed and independent generations matched byte for byte. No external requests, actual filings or production configuration are performed.
