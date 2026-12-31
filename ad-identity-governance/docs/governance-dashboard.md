# Phase 11.6.5 — AD governance dashboard
The dashboard reuses the accepted executive report model, validates aggregate cardinality, and renders standalone EN/PT-BR HTML with no JavaScript, remote assets, or AD access. It is a single-snapshot visualization, not a compliance certification, trend analysis, or remediation execution.

## Reading the dashboard
Eight KPI cards show total observations, failures, unknowns, confirmed critical findings, proposals, source coverage (present/expected modules), decision coverage (Pass+Fail over Pass+Fail+Unknown), and pass among decided (Pass over Pass+Fail). Not-applicable observations are excluded from the decision denominators; undefined ratios are N/A. Proposals are not completed actions. Bar widths compare counts to the largest count within each chart, or zero when the maximum is zero. Exact counts are printed. Framework associations are thematic candidates only, not conformity ratings.

The native radio controls filter the module table by all, present, or missing source. They do not filter the consolidated KPIs or charts. Tables support horizontal and vertical scrolling; no server or browser scripting is required.

## Reproduce from the module directory
```powershell
./Get-ADGovernanceDashboard.ps1 -PlanDate 2026-12-31 -OutputDirectory ./dashboard-full
./Get-ADGovernanceDashboard.ps1 -PlanDate 2026-12-31 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./dashboard-partial
Invoke-Pester ./tests/GovernanceDashboard.Tests.ps1
Invoke-Pester ./tests
```
Requires PowerShell 7.5+ and Pester 5.7.1 for tests. Outputs: dashboard.json, modules.csv, dashboard.en.html, dashboard.pt-BR.html, audit.jsonl. An existing output directory is never overwritten. Require a successful audit marker before consuming outputs. Evidence includes synthetic full and DC-only scenarios, aggregate reconciliation, browser offline layout and filter checks, and regression logs in `evidence/governance-dashboard/`.

Owner accepted on 2026-12-31 and authorized Phase 11.6.6. No merge/publication without separate explicit approval.
