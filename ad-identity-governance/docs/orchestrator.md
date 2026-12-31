# Phase 11.6.8 — Fixture audit orchestrator

A single entry point invokes the 21 source scripts from an explicit static catalogue, with repository fixture policies and snapshots only, followed by risk, mapping, remediation proposal, executive report, dashboard, optional historical comparison and evidence archive. No server, lab authorization, credentials, alternate scripts, or production collection parameters. Source scripts run sequentially; a selected module is not a risk conclusion. The share module uses its approved local NTFS fixture even if NTFS is not selected as a separate evidence source. Dependency failures stop execution, with subsequent planned stages blocked. No implicit reuse of existing evidence outputs; comparison requires explicit baseline evidence and an earlier date. All analysis uses the newly produced source evidence and completion markers.

## Reproduce (PowerShell 7.5+)
```powershell
./Invoke-ADGovernanceAudit.ps1 -OutputDirectory ./audit-full -AuditDate 2026-12-31
./Invoke-ADGovernanceAudit.ps1 -OutputDirectory ./audit-partial -AuditDate 2026-12-31 -Module dc-health
$baseline = @((Get-Content ./config/risk-score.json -Raw | ConvertFrom-Json -AsHashtable).expectedModules.Values)
./Invoke-ADGovernanceAudit.ps1 -OutputDirectory ./audit-with-baseline -AuditDate 2026-12-31 -BaselineEvidencePath $baseline -BaselineDate 2026-12-30
Invoke-Pester ./tests/Orchestrator.Tests.ps1
Invoke-Pester ./tests
```

The last command is a synthetic demonstration comparing regenerated evidence with the checked-in demo evidence, not genuine historical collection. Dates are caller-declared. Full run without baseline: 27 successful stages, comparison skipped. Full with baseline: 28 successful stages. DC-only without baseline: seven successes and 21 skips. A source failure is not a successful partial run; explicitly selected partial scope is supported with missing sources.

New output directory only. sources/<module>/ contains individual outputs; derived/<stage>/ contains prior report outputs, including ZIP/receipt; run.json records stage status/timestamps, selected scope, input fingerprints, totals and inventory (sizes and SHA-256 of all child output files). audit.jsonl is the final successful completion marker and includes run.json hash. Require both, reconcile hashes and verify archive before consuming. On failure, run.json is a failure record when possible, no success marker. Interruptions or filesystem failure can leave incomplete artifacts. Output/input hashes are not signatures or independent trust anchors. Use trusted local filesystem and repository. Reports retain original fictional identities; no anonymization, compliance rating, remediation execution, live AD or network access. No GUI or production orchestration.

Evidence in evidence/orchestrator/. Owner acceptance pending; Phase 11.7 integrated acceptance requires separate explicit approval. No merge/publication.
