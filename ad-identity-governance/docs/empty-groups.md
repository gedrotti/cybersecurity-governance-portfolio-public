# 11.4.3 — Empty group audit

Version 0.14.0. Synthetic and mocked tests passed.

## Objective
Identify empty groups requiring governance review without declaring any group unused or safe to delete. Includes security and distribution groups. AD primary group membership is not necessarily reflected in the group's member attribute; primaryGroupID must be evaluated separately. A nested child group is a direct member even if the child itself is empty. A parent group is a dependency, not a member of the audited group.

## Policy and assessment
The illustrative policy sets minimum age of 90 days, minimum time since last object change of 30 days and snapshot freshness of 48 hours; these are configurable project choices, not Microsoft mandates. whenChanged does not show actual use or how long a group has been empty. Complete fresh fixture evidence is required for empty-group classification. Positive direct or primary membership makes the group nonempty (Pass observation, not compliance); incomplete positive counts do not imply completeness. Built-in or domain RID below 1000, explicitly protected SIDs, positive adminCount, accidental-deletion protection or critical-system flag result in a protected hold (NotApplicable when no positive membership). Empty groups with known parent memberships or cataloged ACL, GPO, application, mail or business references receive high-risk dependency review (Fail), even with other dependencies incomplete. Incomplete, missing or contradictory evidence produces Unknown. Recent groups are held (NotApplicable). Empty groups with complete illustrative evidence, no known references/protection and sufficient age yield a medium-risk review candidate only (Fail). No automatic removal is offered.

## Run (synthetic only)
PowerShell 7.5+, from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADEmptyGroups.ps1 -OutputDirectory ./empty-groups-output
```
Requires a new output directory. Exports findings.csv, evidence.json, report.en.html, report.pt-BR.html and audit.jsonl. Evidence includes GUID, SID, group type/scope, direct/primary/parent counts, creation/change times, protection indicators, known reference IDs, completeness and recommended action in both languages.

## Authorized lab boundary (not executed)
Separate private policy in AuthorizedLab mode with actual lab domain and domain SID, no fixture time, explicit -AuthorizeLabRead AND -AuthorizeDomainPrimaryRead, -Server DC FQDN and -SearchBase simple OU are required. Separately approve Windows RSAT, read-only identity, scoped group inventory and targeted lookup across the lab domain. Get-ADGroup reads at most 2,000 scoped groups. For each same-domain group, a targeted Get-ADObject query checks primaryGroupID by RID across the domain, returning at most one object (presence, not exact count). Built-in group primary count is unknown. Direct/parent observed counts may be partial; no range completeness, replication consistency, cross-domain membership or external dependency coverage is proven. The lab collector deliberately marks all evidence incomplete and all results Unknown. No AD connection was made during testing. Never commit real configurations or evidence to the portfolio.

## Treatment and limits
Confirm ownership, business purpose, group flags, actual memberships across domains/DCs, ACLs, GPOs, applications, mail and service dependencies. Export recovery information, agree a reversible change and obtain owner/change approval before retirement. No deletion, disablement or modification. Known references are synthetic catalog assertions; the script does not independently scan external systems, resolve SIDHistory, validate effective access, or establish group inactivity. A protected or recent group is not automatically compliant. Coverage is decided/applicable report rows, not organizational compliance.

## Evidence
902 Pester tests passed (76 new, 826 regression), 42 PowerShell files parsed; restored previously validated source from the versioned repository. PowerShell 7.6.0, Pester 5.7.1. Synthetic: 30 groups, 4 nonempty, 9 empty flagged (6 high-risk dependencies, 3 medium-risk review candidates), 9 Unknown, 8 held (6 protected, 2 recent). [Baseline CI](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [validation](../evidence/empty-groups/validation.txt).
Reference: [Microsoft primaryGroupID attribute](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-ada3/e12954a4-6865-4432-94e6-00c310ca87c0).
