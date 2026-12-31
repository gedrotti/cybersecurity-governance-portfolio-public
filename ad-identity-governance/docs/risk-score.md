# Phase 11.6.1 | AD risk scoring

[Português brasileiro](risk-score.pt-BR.md)

This offline module converts the 21 individually accepted AD-IGT audit sources into two independent queues: confirmed control deviations and evidence gaps. Nothing is collected from AD, no access is changed, and no remediation is performed.

## Reproduce

PowerShell 7.5+; the output directory must be new and its parent must exist. No RSAT or network access is required. From this directory:

```powershell
pwsh -NoProfile -File ./Get-ADRiskScore.ps1 -OutputDirectory ./risk-output
```

The default reads the 21 checked-in synthetic evidence.json files under evidence/. The foundation demonstration is deliberately excluded. Explicit subset example:

```powershell
./Get-ADRiskScore.ps1 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./risk-dc-only
```

This reports 20 missing sources; it does not present them as zero-risk modules. A missing default file fails closed. The alternative -EvidenceRoot preserves the preceding draft folder layout; incomplete evidence/marker pairs abort. No AD, AuthorizedLab or production evidence is supported in this phase. A later owner-approved integration is required to enable other scopes. Fixture labels are not proof of anonymization: do not input real identity data.

## Model and interpretation

The configuration config/risk-score.json uses foundation weights Critical=4, High=3, Medium=2, Low=1. Strictly descending integer weights from 1 to 100 can be chosen; these are illustrative organization-specific choices, not a standard or empirical likelihood model.

- Confirmed priority = 100 × severity weight / Critical weight, rounded to two decimals. Only Fail is scored. Unknown is routed to a separate evidence-priority queue using the same severity scale, not a confirmed score. Pass and NotApplicable have no finding priority.
- For supplied findings only, applicable = Pass + Fail + Unknown, decided = Pass + Fail, coverage = 100 × decided / applicable.
- Confirmed points = sum of severity weights for Fail. Observed lower index = 100 × confirmed points / (applicable × Critical weight). The upper index adds Unknown × Critical weight to the numerator, conservatively treating each unknown as potentially critical. NotApplicable is excluded. A zero denominator produces null/N/A. This is a mathematical range under the stated assumptions, not a statistical interval.
- The previous draft weighted reference index is retained: confirmed points / sum of applicable severity weights × 100; its hypothetical ceiling adds the sum of declared Unknown weights. Sample: 40.67% to 72.23%. The conservative observed range of 20.18% to 47.25% uses a fixed maximum weight per check and a different unknown assumption; do not interpret the differences as a time-series change.
- Source coverage = provided distinct audit modules / 21. Missing modules have null statistics, not zero. Even all sources present does not guarantee complete environment coverage; no global coverage is inferred.
- The highest confirmed priority and counts by severity remain visible independently of the range, so a critical item cannot disappear into an average. Equal-priority entries are ordered by module and ID.
- The check-level index is sensitive to the number and granularity of checks, overlapping findings across modules, policy choices and different capture times. It is not a risk probability, CVSS, compliance percentage, unique incident count, synchronized snapshot, residual risk, or substitute for a human impact/likelihood assessment. Do not compare values across materially different scopes or configurations. Correlation and remediation planning are not part of this phase.

## Integrity and outputs

Accepts schemaVersion 1, Fixture mode, corp.example.com, one known module per nonempty evidence envelope. Strictly validates common finding fields, counts, summary ratios, enum values, JSON duplicate keys, encoding, policy and file count/size; rejects duplicate module, duplicate IDs within a module, mixed modules and invalid input. IDs can repeat in different modules. Extra finding metadata stays in the source evidence; the risk output carries the nine common fields and SHA-256 of actual bytes read. Each source requires the adjacent audit.jsonl with a successful fixture completion marker and reconciled count; the module summary records the marker SHA-256. Empty evidence is rejected because the envelope does not identify its module. Hashes aid traceability, not authenticity, completeness or authorization. No source paths or secrets are intentionally exported. Explicit file paths are trusted local inputs; do not supply untrusted real data, mapped network drives; input reparse points are rejected.

Outputs: risk.json (all normalized findings, queues, source and module summaries), confirmed-risks.csv, evidence-gaps.csv, modules.csv, risk.en.html, risk.pt-BR.html, audit.jsonl. The HTML is standalone, opens offline, offers language links and expandable sections; CSV formula guard and HTML encoding protect ordinary display. JSON retains original text. Check the completion marker; a failed write can leave partial output. Existing output is never overwritten.

## Validation and approval

See [validation evidence](../evidence/risk-score/validation.txt), [summary](../evidence/risk-score/summary.json), [PowerShell parser](../evidence/risk-score/parser.log), [Pester results](../evidence/risk-score/pester.log). Sample outputs are reproducible using the command above; the complete bilingual output archive is delivered separately. No live AD, Windows, publication, merge or recurring job. The earlier draft (commit 95cc234c3e421348f5f005de8b062219bc98eb4c) remains in Git history; its reference-only results are not native execution evidence. This commit supersedes its provisional implementation while retaining its weighted metric. Owner accepted Phase 11.5.4; Phase 11.6.1 awaits individual acceptance.
