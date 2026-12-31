# Phase 11.6.4 | Executive reporting

[Português brasileiro](executive-report.pt-BR.md)

## Scope and decision support

Build a point-in-time, aggregate report for leadership from the accepted risk scoring (11.6.1), contextual control mapping (11.6.2) and proposed treatment (11.6.3) modules. The CLI re-reads original synthetic evidence and completion markers through those modules. It compares source and marker hashes, module statistics and mapping revision/hash between assessments; inconsistent snapshots are rejected. No mutable prior output is accepted. No directory connection, remediation, ticket, actual approval, trend claim, compliance rating or external transmission.

* **Source coverage:** available expected modules / 21. Missing source statistics are null, never zero.
* **Decision coverage:** (Pass + Fail) / (Pass + Fail + Unknown). NotApplicable excluded.
* **Pass among decided:** Pass / (Pass + Fail). Neither measure is a compliance score. Zero denominators are unavailable (N/A).
* **Confirmed vs unknown severity:** separate counts, not a combined risk indicator.
* **Executive treatment:** quantities grouped by proposed queue and calendar-day targets. Missing sources are not risk-rated. All suggested targets and roles need human approval. No risk acceptance or conclusion is recorded.
* **Framework context:** ISO/IEC 27001:2022 Annex A, NIST CSF 2.0, CIS Controls v8.1, as defined in the accepted catalog. Associations are contextual and do not multiply observations. Missing-source control counts can overlap potential/evidence gap classifications; do not sum these as mutually exclusive categories.
* **Privacy:** aggregate counts, module names, mapping metadata and input SHA-256 values only; no raw subjects, finding IDs, recommendations, identities or evidence contents in exported reports. Fixture labels alone do not anonymize real material.

## Run

PowerShell 7.5+ from `ad-identity-governance`, new output directory with existing local parent:

```powershell
pwsh -NoProfile -File ./Get-ADExecutiveReport.ps1 -PlanDate 2026-12-31 -OutputDirectory ./executive-output
./Get-ADExecutiveReport.ps1 -PlanDate 2026-12-31 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./executive-partial
```

The outputs are executive.json, modules.csv, executive.en.html, executive.pt-BR.html, and audit.jsonl. HTML is standalone, bilingual, responsive and has only local links; tables scroll within bounded containers. A successful completion marker is mandatory; a failed write can leave partial results. Output never overwrites an existing directory. No AD or network required. No PDF or interactive governance dashboard in this phase.

## Validation and gate

Target full fixture: 21 sources, 1,158 observations, 493 pass, 302 fail, 295 unknown, 68 not applicable, 597 proposed tasks. DC-only: 1/21 source, 164 observations, 99 proposed tasks (20 missing-source tasks). Refer to executable validation evidence under `evidence/executive-report/`. Owner accepted on 2026-12-31 and authorized Phase 11.6.5.
