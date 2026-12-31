**English** | [Português (Brasil)](README.pt-BR.md)

# Third Party Risk Assessment

A reproducible, fictional procurement assurance workflow for Aster Vale Industries. It turns the Cybersecurity Risk Dashboard supplier-assurance risk hypothesis R-G15 into a scoped assessment of six fictional vendors, not an approved supplier register or closed enterprise risk.

## How to reproduce

With Python 3.10+ and Cybersecurity Risk Dashboard present, from this project directory:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

The output directory must not exist. No external libraries, network requests, procurement actions or real data are required. The sample response records and evidence IDs are invented fixtures; no real supplier documents were reviewed.

## Snapshot (2026-12-29)

| Measure | Result |
| --- | --- |
| Suppliers | 6 |
| Critical / High / Standard | 2 / 2 / 2 |
| Hold / escalate | 3 |
| Conditional review | 2 |
| Eligible for approval review | 1 |
| Open actions / evidence requests | 15 / 4 |
| Unmet or unknown mandatory gates | 3 |
| Approved suppliers / assessed residual risks | 0 / 0 |

V02: privileged access and recovery evidence gates unmet. V03: assumed processor-contract gate unmet despite a control score above 70%. V06: insufficient evidence coverage. V05 is merely eligible for human approval, not approved.

## Deliverables

* [Supplier inventory](data/suppliers.csv)
* [Due diligence questionnaire](data/questionnaire.csv) and [synthetic responses](data/responses.csv)
* [Scoring and workflow](docs/methodology.md)
* [Contract and privacy review checklist](docs/contract-review.md)
* [Assessment CSV](reports/sample/supplier_assessments.csv), [treatment CSV](reports/sample/treatment_actions.csv), [summary JSON](reports/sample/summary.json)

19 Python unit tests passed; two independent output generations were byte-identical. The project does not validate live suppliers, legal applicability, operational security or actual residual exposure. Proposed intervals and thresholds are illustrative. R-G15 remains open until an authorized owner validates assessment and treatment evidence.
