# Nested group audit v0.3.0 — Phase 11.2.2
[Português](nested.pt-BR.md)

## Scope
The policy reuses approved tier prefixes and group SIDs from the privileged-account module. The graph follows account memberships (including primary group in the lab adapter) and group-to-parent membership edges. Security groups are traversed; distribution groups and unseen nodes are not accepted as proof of privilege. Microsoft documents group membership queries and recursive member enumeration; this module instead retains explicit observed parent edges to explain the chain. See [Get-ADGroupMember](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adgroupmember) and [Get-ADGroup](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adgroup).

## Reproduce the demo
From ad-identity-governance, with PowerShell 7.4+:
```powershell
pwsh -NoProfile -File ./Get-ADNestedGroupAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r = Invoke-Pester -Path ./tests -PassThru -Output Detailed
if ($r.FailedCount -or $r.TotalCount -eq 0) { throw 'Test gate failed' }
```
The output directory must be new. Fixture: 18 groups and 15 accounts. Outputs: HTML in English and Brazilian Portuguese, CSV, JSON and completion JSONL. Store any future real evidence outside Git in protected local storage.

## Assessment
For each directly assigned root, breadth-first traversal keeps one shortest simple path per root and mapped destination; a separate cycle check on reached security groups distinguishes real cycles from diamond convergence. A destination counts as nested when at least two group vertices are on the path. An indirect path can coexist with a direct assignment. The report includes group names and SIDs and up to eight prioritized paths per account, not every alternate route. A cross-tier condition is reported when observed destination differs from nominal account tier, or a mapped intermediate group belongs to a different tier. Alternative paths with different intermediate groups are not exhaustively enumerated; do not infer absence of every cross-tier relationship. Direct-only access is handled by 11.2.1.

| Rule | Status | Treatment |
|---|---|---|
| INDIRECT_TIER_MISMATCH | Fail; critical if destination ADM0, otherwise high | Validate owner and path; approved change only |
| MEMBERSHIP_CYCLE | Fail medium | Review circular design |
| INCOMPLETE_PATH | Unknown | Review missing evidence or traversal limits |
| OBSERVED_TIER_MATCH | Scoped pass in complete fixture | Review other mechanisms separately |
| NO_NESTED_TARGET | N/A in complete fixture | Review direct rights separately |

Known violations take precedence over unknown evidence. Limits default to 16 group vertices in each path and 20,000 traversal steps per account; limits are configurable within bounded ranges. A limit or out-of-scope evidence prevents a pass. One prioritized finding per account is not a count of all distinct violations, and accounts without paths do not certify empty group structures. No calculation of effective access, token expansion, SIDHistory, delegation, trusts, local administrator rights, ACLs, logon rights or PAW enforcement.

## Lab adapter, not validated in Windows
Separate authorization is mandatory before executing the optional read-only adapter. Use approved private policy (AuthorizedLab), explicit in-domain DC FQDN and OU, Windows RSAT, least-privilege read identity and AuthorizeLabRead. The adapter verifies returned domain; inventories groups and users in the OU subtree and reads only explicit mapped group SIDs additionally. It translates direct memberships and primaryGroupID within captured group inventory, not recursive cross-domain queries. Out-of-scope or unreadable relationships cannot count as complete; every lab account and group remains marked incomplete. Read failure terminates; no successful report is implied. Group/user scopes capped at 5,000/20,000 respectively. The switch acknowledges authorization but does not verify organizational permission. No production use, credentials, writes to AD or scheduled jobs.

Mocked lab collection tested; real RSAT/Windows and directory behavior not tested. HTML structure tested, browser visual review not performed. Foundation and privileged module regression tests run. Owner accepted on 2026-12-29.
