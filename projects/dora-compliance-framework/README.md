**English** | [Português (Brasil)](README.pt-BR.md)

# DORA Readiness Framework — fictional financial entity

Aster Vale Bank EU is a distinct fictional credit institution assumed covered by Article 2(1)(a) of Regulation (EU) 2022/2554, not a real licensed bank. Assumptions: non-microenterprise, full ICT risk framework, no verified TLPT designation or Member State/authority. DORA applies from 17 January 2025; Article 1(2) addresses its sector-specific relationship to NIS2.

## Deliverables

* [Scope](data/scope.json), [16 selected checks](data/assessment.csv) and [methodology](docs/methodology.md).
* [Illustrative ICT contract register](data/ict_contracts.csv), [testing plan](data/test_plan.csv), [incident tabletop](docs/incidents.md).
* [Remediation](reports/sample/remediation.csv), [concentration flags](reports/sample/concentration_flags.csv), [incident timelines](reports/sample/incident_timelines.json), [summary](reports/sample/summary.json).

## Synthetic snapshot

| Metric | Result |
| --- | --- |
| Selected checks | 16 |
| Supported / Partial / Gap / Unknown | 1 / 9 / 3 / 3 |
| Evidence coverage / sample readiness | 81.25% / 42.31% |
| Actions / requests for evidence | 15 / 3 |
| Critical / High / Medium | 3 / 11 / 1 |
| Contracts / direct providers | 4 / 3 |
| Contracts supporting critical or important functions | 3 |
| Concentration review flags | 1 |
| Planned / executed operational resilience tests | 4 / 0 |
| Incident scenarios / real notifications | 3 / 0 |

The reduced register is not a complete or valid regulatory Register of Information. One shared provider across two distinct critical functions is a review flag, not a legal concentration finding. Prior projects contribute methodology rather than transferring findings from another fictional entity.

## Reproduce

Python 3.10+, with Third-Party Risk Assessment and NIS2 Readiness Assessment present. Run from this directory with a new output path:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

24 unit tests passed; two independent runs matched byte-for-byte. No operational resilience exercise or TLPT was actually performed. All fixtures are invented and no filing, authority contact or production change occurred.
