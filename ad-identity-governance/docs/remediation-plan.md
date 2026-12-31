# Phase 11.6.3 | Remediation proposal

[Português brasileiro](remediation-plan.pt-BR.md)

**Development status:** owner accepted on 2026-12-31 following isolated executable and visual validation (28/28 targeted and 1,888/1,888 regression tests). Synthetic evidence only.

## Purpose

Read the accepted Phase 11.6.2 mapping from original fixture evidence and completion markers, rather than trusting an editable summary. Generate one proposal per unique failing observation, one evidence investigation per Unknown observation, and one source-collection proposal per missing expected module. Pass and NotApplicable observations produce no treatment task. Three contextual framework references do not become three tasks. Coverage and compliance conclusions are not inferred.

| Source state | Queue | Critical | High | Medium | Low |
|---|---|---:|---:|---:|---:|
| Fail | Remediate | 1 | 7 | 30 | 90 |
| Unknown | Investigate | 1 | 3 | 7 | 14 |
| Missing source | CollectSource | 7 days (unrated) | | | |

These are project-proposed **calendar-day** targets from PlanDate, not approved SLAs, policy mandates, actual deadlines or remediation guarantees. Missing source tasks have no severity, score, controls, source hash or finding ID. Source priority is retained separately from the due date. Suggested owners are role labels (e.g., Directory Services, IAM Governance, PAM, business/data owners); assignedOwner stays null. Task IDs are deterministic SHA-256 of kind, module and finding ID separated by NUL; changing the queue changes the task ID. A snapshot is not a case-management history. Sort by proposed due date, known observations before missing sources on ties, source priority descending, then module, finding ID and task ID.

All tasks are Proposed and PendingHumanApproval. The action and verification guidance require business impact review, separate change approval, lab testing, access/functional validation, evidence and human closure or documented exception. Unknown observations are investigated, never treated as confirmed failures. No command generation, AD access, change, acceptance, exception creation, ticket submission or recurring automation.

## Run in the authorized synthetic environment

PowerShell 7.5+; from ad-identity-governance. Output folder must be new and have an existing local parent. No RSAT or network connection is required.

```powershell
pwsh -NoProfile -File ./Get-ADRemediationPlan.ps1 -PlanDate 2026-12-31 -OutputDirectory ./remediation-output
```

Optional explicit fixture subset:

```powershell
./Get-ADRemediationPlan.ps1 -PlanDate 2026-12-31 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./remediation-dc-only
```

PlanDate defaults to UTC calendar date when omitted. Only Fixture and corp.example.com are supported by the upstream reader. Fixture labels alone do not anonymize real evidence. Do not supply live AD or production data. Original evidence, adjacent marker, scope, hashes and mapping rules are re-read by the accepted mapping/risk modules.

## Outputs

Expected artifacts when PowerShell execution succeeds: remediation.json (full traceability, source/marker hashes, mapping version and SHA-256), remediation.csv (formula-prefix protection), remediation.en.html and remediation.pt-BR.html (encoded text, bilingual local links, grouped queues), audit.jsonl (completion marker). New directory and CreateNew output writes avoid overwriting existing output. A failed write can leave partial results: require the completion marker. Local reports contain source subjects and details; keep them private. No implementation or compliance state is asserted.

## Validation and gate

Independent Python reference tests on the exact accepted fixture data: 10 passed. 43 SHA-256 comparisons (42 source/marker files and catalog) matched the preceding published validation artifact. Expected full output: 597 proposals (302 Remediate, 295 Investigate, 0 CollectSource), based on 1,158 observations. DC-only subset: 32 Remediate, 47 Investigate, 20 CollectSource; 99 proposals. These are reference-model counts, not actual script output.

```powershell
# Reproduce the completed execution gate:
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests/RemediationPlan.Tests.ps1 -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Remediation test gate failed'}
$r=Invoke-Pester -Path ./tests -PassThru -Output Normal
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Regression gate failed'}
```

Also run the PowerShell AST parser over all scripts/modules, reproduce full and partial CLI exports, reconcile JSON/CSV with reference counts, verify rendered HTML and no network/AD access. Use an isolated environment and disable PowerShell telemetry. [Reference test output](../evidence/remediation-plan/reference-tests.log), [summary](../evidence/remediation-plan/reference-summary.json), [validation status](../evidence/remediation-plan/validation.txt). Phases 11.6.2 and 11.6.3 are owner accepted; the earlier partial validation record is historical. Later execution confirmed the reference counts and the HTML visual correction.
