# AdminSDHolder audit v0.4.0 — Phase 11.2.3
[Português](adminsdholder.pt-BR.md)

## Purpose
AdminSDHolder and SDProp protect a defined set of accounts and groups. Microsoft describes disabled inheritance on protected objects, periodic SDProp on the PDC emulator, and residual adminCount=1 after removal from protected groups; this attribute alone is not proof of current privilege. Unlike access-token analysis, protection can follow transitive distribution-group membership. Sources: [Protected accounts and groups](https://learn.microsoft.com/pt-br/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory), [Reducing the AD attack surface](https://learn.microsoft.com/en-au/windows-server/identity/ad-ds/plan/security-best-practices/reducing-the-active-directory-attack-surface).

## Reproduce
PowerShell 7.4+ from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADAdminSDHolderAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
New output directory, existing parent. Eight fictional groups, 16 fictional objects (users, group and computer) plus template. HTML EN/PT-BR, CSV, JSON and completion JSONL. The sample catalog and repeated-character hashes are synthetic stand-ins, not Microsoft default baselines. Never commit real security-descriptor evidence.

## Rules
Policy specifies protected group and account SIDs, approved template DACL fingerprint and owners. Catalog must be independently approved for the exact domain/version and protection configuration including applicable exclusions, domain/forest roles and special objects. A bounded graph follows both security and distribution groups; catalog absence, unseen links or incomplete evidence prevents negative membership assertions. One prioritized finding per object plus template; multiple observed discrepancies can be combined.

| Rule | Interpretation |
|---|---|
| TEMPLATE_HASH_DRIFT / TEMPLATE_OWNER_DRIFT / TEMPLATE_INHERITS | Template deviation requiring high-priority review |
| PROTECTED_FLAG_NOT_1 / PROTECTED_INHERITS / PROTECTED_DACL_DRIFT | Observed protected object deviation; verify SDProp/replication timing and approved changes |
| POSSIBLE_RESIDUAL_PROTECTION / POSSIBLE_RESIDUAL_ADMINCOUNT | Potential residual indicator, only when complete fixture membership excludes protected roots |
| BLOCKED_INHERITANCE_REVIEW | Unknown; independent inheritance block may be intentional |
| EVIDENCE_INCOMPLETE / TEMPLATE_UNVERIFIED | Unknown, not compliant |
| PROTECTED_BASELINE_MATCH | Scoped match of complete fixture indicators, not proof of security |
| NO_PROTECTED_INDICATOR | N/A in complete fixture; not proof of absence of privilege |

DACL fingerprint is SHA-256 of the exact SDDL access section, not a semantic ACL comparison, effective access or evidence of compromise. Mismatches require review; owner catalog and fingerprint must come from independent change-controlled evidence (not simply approving the observed template). Missing descriptor/owner/count is treated as unknown; readable absent adminCount in a complete fixture differs from unreadable. No auto-remediation, no resetting adminCount, no enabling inheritance, no SDProp trigger.

## Optional authorized lab adapter
Implemented; actual Windows/RSAT validation pending. Requires distinct authorization, Windows RSAT, private AuthorizedLab policy, explicit DC FQDN and OU, AuthorizeLabRead, minimally privileged read account. Verifies returned domain, reads the exact AdminSDHolder template, inventories user/group/computer objects in OU subtree and reads only explicitly configured protected group SIDs additionally. Primary group membership and both security/distribution group ancestry within captured scope are considered. Uncaptured membership, attribute visibility, exclusions and replication cannot be proven complete; lab data are conservatively incomplete. A populated adminCount can be observed, an absent one in lab is unknown. No lab pass asserted. Bound: 5,000 groups, 20,000 objects, 20,000 graph steps per object by default. No cross-domain traversal. Descriptor extraction may be unavailable; it fails to unknown. No credentials or write commands. Keep real reports local/protected.

Tested with synthetic data and mocked collectors on Debian; no real connection, no Windows descriptor behavior, no browser visual review. Owner accepted on 2026-12-29.
