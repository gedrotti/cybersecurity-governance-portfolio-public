# Orphan account audit v0.7.0 — Phase 11.3.2
[Português](orphan.pt-BR.md)

## Purpose and evidence
Identify ownership and organizational-linkage deviations on enabled AD user objects. Microsoft defines employeeID as an employee identifier; Get-ADUser can retrieve selected AD user attributes and perform a scoped search. See [employeeID](https://learn.microsoft.com/en-us/windows/win32/adschema/a-employeeid) and [Get-ADUser](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-aduser). A directory attribute alone is not an HR record or proof that an identity is abandoned.

Use an independently maintained, approved identity registry keyed by immutable object GUID. The sample registry is fictional, not a connection to HR/IAM. It specifies the account kind (Human / Service / Shared / Emergency), expected department, employee ID and employment status for humans, registered accountable human owner, and explicit no-manager approval for a human such as an executive. Multiple accounts with the same person ID are allowed when each GUID is explicitly registered; contradictory registry employment states are rejected. No account type inferred from naming conventions. Nonhuman categories are only those represented by user objects; not gMSA discovery.

| Indicator | Decision in complete fixture |
|---|---|
| Enabled account linked to separated person | Critical Fail, confirm with HR and request authorized offboarding review |
| Owner missing, disabled, separated, nonhuman or self-owned | High Fail, review accountable owner and dependencies |
| Account not registered in complete catalog | High Fail, not proof of orphan status |
| Manager missing/mismatch or employee/department divergence | Medium Fail (higher when observed manager disabled or self-manager) |
| Unknown/leave employment; manager or owner outside capture; unread attributes | Unknown; do not assume absence or separation |
| Explicit approved absence of manager | Permitted if other required evidence matches |
| Match of all scoped checks | Pass, not evidence of overall security |
| Disabled account | N/A; residual access considered in a future module |

Known positive deviations may appear alongside unknown indicators; only a complete synthetic scope/account can yield Pass or Fail. A manager reference outside the captured inventory is unresolved, not a deleted account. Registry owner must be an enabled human with active employment and matching employee ID, otherwise review. Absence of department in registry is Unknown. Self-references are flagged; multi-hop manager cycles, actual employment verification, stale employment data, reverse inventory reconciliation and access entitlements are not evaluated. No auto-remediation; do not disable, delete, set owner or revoke access.

## Run and evidence
PowerShell 7.4+, new output directory and existing parent:
```powershell
pwsh -NoProfile -File ./Get-ADOrphanAccounts.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
28 fictional user objects and 27 registry entries; HTML EN/PT, CSV, JSON and JSONL completion log. [Validation](../evidence/orphan/validation.txt), [Pester](../evidence/orphan/pester.log), [parser](../evidence/orphan/parser.log), [EN HTML](../evidence/orphan/demo/report.en.html), [PT HTML](../evidence/orphan/demo/report.pt-BR.html).

## Optional authorized lab collector
Separate approval, least-privileged read-only Windows RSAT identity, private AuthorizedLab policy and independent registry, DC FQDN and explicit simple OU DN required. Reads a single DC and scoped user objects (20,000 limit; overflow rejected), maps nonempty manager DNs only within captured objects. No cross-domain lookup or external HR lookup. Empty/unreadable AD attributes are unknown in lab; all enabled lab observations remain Unknown owing to unverified completeness, disabled observations N/A. Collection failure stops. Never commit real data. Windows RSAT and live AD not tested, no production readiness assertion.

Owner accepted 11.3.1 and 11.3.2 (2026-12-30).
