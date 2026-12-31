# Privileged account audit v0.2.0 — Phase 11.2.1
[Português](privilege.pt-BR.md)

## Purpose and policy
The AD DS tier model separates identity control (Tier 0), server/workload management (Tier 1) and end-user/device administration (Tier 2). Microsoft's modern enterprise access model expands these concepts into control, management, data/workload and user/app access planes. ADM0/ADM1/ADM2 are a configurable local naming convention, not a Microsoft-mandated account prefix. The policy maps approved security group SIDs to tiers; names alone do not establish privileges. Use separate admin identities, tier-appropriate privileged workstations and least privilege; these operational controls are not tested by this module.

Sources: [Microsoft AD DS tier model](https://learn.microsoft.com/windows-server/identity/ad-ds/tier-model); [enterprise access model](https://learn.microsoft.com/en-us/security/compass/privileged-access-access-model).

## Verified offline run
From ad-identity-governance, use PowerShell 7.4+:
```powershell
pwsh -NoProfile -File ./Get-ADPrivilegeAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r = Invoke-Pester -Path ./tests -PassThru -Output Detailed
if ($r.FailedCount -or $r.TotalCount -eq 0) { throw 'Test gate failed' }
```
The demo config uses synthetic group SIDs and accounts only. Output must be a new directory, with a preexisting parent. HTML EN/PT-BR, CSV, JSON and completion JSONL. Never commit real account evidence; use a protected local directory outside the repository.

| Rule | Status | Treatment |
|---|---|---|
| TIER_MISMATCH | Fail; critical if observed out-of-tier ADM0, otherwise high | Review authorization; use change control |
| DISABLED_PRIVILEGE | Fail; critical for ADM0, else high | Review residual access |
| NAMED_WITHOUT_GROUP | Fail; medium, only complete fixture | Review intended role; do not grant automatically |
| DIRECT_TIER_MATCH | Pass; only complete fixture | Validate separate operational controls |
| EVIDENCE_INCOMPLETE | Unknown | Collect and validate evidence |
| NO_MAPPED_PRIVILEGE | NotApplicable; complete fixture standard account | Does not imply absence of effective access |

One prioritized finding per account, not counts of all independent violations. Known mismatch takes precedence over disabled status; known violation is still reported when other evidence is incomplete. Findings include account subject, expected/observed tiers, observed SID evidence, enabled state, completeness and treatment. Coverage applies to evaluated findings only, not directory-wide completeness.

## Lab adapter (implemented, not validated on Windows)
Separate authorization is required before any AD execution. The default path is strictly fixture-only. A later operator must prepare a private copy of the policy with mode AuthorizedLab, approved lab domain, approved security group SIDs and prefixes; use Windows with RSAT and a dedicated least-privilege read account. Provide an explicit DC FQDN in that domain, an OU SearchBase, and AuthorizeLabRead. No credentials are accepted or stored. The adapter verifies returned domain, queries the configured security groups and enumerates users only in the supplied OU subtree; direct memberOf and primaryGroupID are evaluated. These commands are read-only. The switch is an operator acknowledgement, not proof of external authorization. Do not point at production or use privileged credentials. Read results are deliberately marked incomplete because attribute visibility, replication, nested groups, SIDHistory, ACLs, local admin rights, logons and delegated control are not proven. A read failure terminates; no completed report is implied. A completed empty OU does not prove compliance.

Mocked tests cover domain and scope gates, direct plus primary group mapping and invalid group category. No actual Windows RSAT, network connection, AD, privilege change, PAW validation or recurring run was performed. Nested groups are a later separately authorized module.
