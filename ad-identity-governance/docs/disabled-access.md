# Phase 11.3.3 | Disabled account residual access audit

Purpose: detect retained security assignments on disabled AD user objects, not prove authentication or effective access. Version 0.8.0. Disabling an identity is not equivalent to cleaning up entitlements or verifying existing sessions.

## Decision model

* Observe direct security memberships and the primary group SID (domain SID + primaryGroupID), then follow parent memberships breadth-first. Record one shortest observed path per SID, deduplicate cycles, skip distribution groups and check parents even for approved baseline groups.
* Classify policy-mapped groups by SID (Baseline, Medium, High, Critical); unclassified security groups default to Medium review. Account/group-specific approved retention needs a named owner, reason and unexpired UTC date (expiry at midnight); it does not excuse parent memberships or direct ACL entries.
* Fictional normalized direct user-SID Allow grants use a scoped resource catalog; Deny is counted but does not cancel an Allow for this governance inventory. No ACL parsing or effective-permission calculation. Highest observed unexcepted risk determines severity.
* Fixture: positive residual assignment is Fail, even if incomplete; no hit and incomplete evidence is Unknown; complete baseline-only scope is Pass; approved retention alone is NotApplicable and requires review; enabled account is N/A; unknown state is Unknown. No claim of real access. Lab: every disabled result remains Unknown, including positive indicators, because scope is incomplete.
* Limits: 5,000 groups, 20,000 accounts, depth 16 and 20,000 traversal steps per account by default; report at most 12 prioritized assignments and 12 approved retentions, with counts. Bound or missing evidence cannot establish Pass.

## Run and evidence

From ad-identity-governance, PowerShell 7.4+:
```powershell
pwsh -NoProfile -File ./Get-ADDisabledAccountAccess.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
26 fictional accounts, 14 groups, 4 fictional grant records. [Validation](../evidence/disabled-access/validation.txt), [Pester](../evidence/disabled-access/pester.log), [parser](../evidence/disabled-access/parser.log), [EN HTML](../evidence/disabled-access/demo/report.en.html), [PT HTML](../evidence/disabled-access/demo/report.pt-BR.html). CSV, JSON and audit JSONL also generated.

## Authorized lab collector and limitations

Separate authorization, Windows RSAT, least-privileged read-only identity, private AuthorizedLab policy, explicit DC FQDN and simple OU DN required. Read a single DC; enumerate scoped groups and users and resolve exact catalog SIDs in the authorized domain. Unresolved parent DNs are not inferred; all lab coverage remains incomplete. No domain-wide discovery, trusts, tokenGroups, SIDHistory, privileges outside the catalog, actual ACLs, tickets, sessions, or authorization evaluation. Direct-grant evidence is fixture-only. Do not commit actual data. No change or revocation. Review with owner, validate dependencies and propose approved cleanup. No production readiness claim.

Microsoft references: [memberOf](https://learn.microsoft.com/en-us/windows/win32/adschema/a-memberof), [primaryGroupID](https://learn.microsoft.com/en-us/windows/win32/adschema/a-primarygroupid), [Get-ADPrincipalGroupMembership](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adprincipalgroupmembership).

11.3.2 and 11.3.3 owner accepted (2026-12-30).
