# Phase 11.3.5 | Identity lifecycle audit

Version 0.10.0. Reconcile independent authorized HR lifecycle records and AD user inventory. This is an audit, not a provisioning workflow. Microsoft Entra lifecycle guidance describes Joiner, Mover and Leaver stages; this project uses that conceptual model for on-premises AD, not the Entra product or its APIs.

## Decision model

* Independent registry: expected employee ID, event, UTC effective time, mapped GUID, role department, immediate OU, required and allowed direct group DNs, and prior groups for Mover. Multiple separately approved GUIDs for one person are permitted when event/time agree. Joiner may have null GUID before provisioning; only one unbound record per employee. Employee ID matches are candidates, never automatically trusted bindings; one or multiple candidates remain Unknown. Unmatched enabled extra account for a known mapped employee in a complete fixture is High; unknown identity is Unknown, not proof of an orphan.
* Configurable demonstration deadlines: Joiner 24 hours, Mover 48 hours, Leaver immediate (0 hours). These are local policy choices, not Microsoft-mandated SLAs. At or after deadline, flag observed violations; before it, pending expected provisioning/removal/role changes are Unknown. Enabled Joiner before start and other unapproved direct memberships after effective time are immediate review findings. Future Mover/Leaver is N/A: no evaluation of previous role. A staged disabled future Joiner is N/A; unknown enabled state is Unknown.
* Joiner: overdue expected account not observed is High only on complete fixture inventory/registry (including no candidate for unbound Joiner). Enabled state, employee ID, department, OU and required/allowed direct memberships reviewed. Mover: flag old groups no longer approved, missing required groups and attribute discrepancies. A previous group retained in current allowlist is not obsolete. Leaver: enabled after deadline is Critical; direct group outside retention allowlist is High. Missing leaver or mover account is Unknown, not proof of removal.
* Highest positive risk wins; no hit with uncertainty or open deadline is Unknown, complete fixture checks without findings Pass, future events as above N/A. Positive observed fixture violations may Fail even with missing unrelated evidence; missing required groups only when direct-group evidence is complete. Lab observations remain Unknown for active events; never assert Pass. Output shows up to 12 prioritized positive evidence entries per record, count, expected/observed role fields and deadlines. No actual employee IDs exported in findings; input registry is sensitive in real use.
* Exact direct group DN comparison (case-insensitive), not effective access or stable SID resolution. Group renames/aliases require policy reconciliation. No nested/primary groups or external entitlements; check these separately.

## Run and evidence

From ad-identity-governance, PowerShell 7.5+ (strict JSON timestamps):
```powershell
pwsh -NoProfile -File ./Get-ADIdentityLifecycleAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
[Validation](../evidence/lifecycle/validation.txt), [Pester](../evidence/lifecycle/pester.log), [parser](../evidence/lifecycle/parser.log), [EN HTML](../evidence/lifecycle/demo/report.en.html), [PT HTML](../evidence/lifecycle/demo/report.pt-BR.html). Also generates CSV, JSON and JSONL.

## Authorized lab and limitations

Separate approval, Windows RSAT, least-privileged read-only identity, independent private AuthorizedLab registry, explicit DC FQDN and simple OU DN. Read a single DC and scoped users only (20,000 cap); validate domain/SID/OU, inspect employeeID, department, immediate OU and direct memberOf DNs in verified domain; limit group evidence to 500 and always mark incomplete. No actual HR/IGA API, automated joining/binding, group expansion, account state change, ticket/session revocation, replication or timing history. The latest approved event is represented, not an event log; no multi-event processing and no evidence of when changes happened. Real data must not be committed; review with HR and access owner before approved treatment. No production readiness assertion.

Microsoft: [Lifecycle workflows](https://learn.microsoft.com/en-us/entra/id-governance/what-are-lifecycle-workflows), [employee lifecycle deployment](https://learn.microsoft.com/en-us/entra/architecture/governance-deployment-employee-lifecycle).
11.3.4 and 11.3.5 owner accepted (2026-12-30).
