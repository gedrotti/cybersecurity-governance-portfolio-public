# 11.4.6 — NTFS permissions audit

Version 0.17.0. Synthetic and mocked validation.

## Purpose
Compare observed folder DACL (discretionary ACL) structure and individual ACEs (access control entries) with an independently approved folder-to-department policy. Report potential cross-department grants (e.g., HR group on Finance folder), overly broad principals, user-direct grants, disabled identities, verified missing SIDs, unresolved SIDs, rights above the allowed bitmask, unexpected owners, inheritance protection and noncanonical ordering. A null DACL is treated as critical; an empty DACL is a separate availability review. Deny is a review item, not proof of effective denial. References: [Microsoft null vs empty DACL](https://learn.microsoft.com/en-us/windows/win32/secauthz/null-dacls-and-empty-dacls), [ACE order](https://learn.microsoft.com/en-us/windows/win32/secauthz/order-of-aces-in-a-dacl), [FileSystemRights](https://learn.microsoft.com/dotnet/api/system.security.accesscontrol.filesystemrights).

## Decision contract
The policy explicitly lists folder IDs/paths, owner SID allowlist, department, sensitivity, required inheritance and per-SID maximum concrete file rights mask. No broad SID can be approved in this illustrative model. A resolved group/service/system principal explicitly allowlisted may represent an approved cross-department grant; direct user allows still require review. A principal inventory marked complete and a VerifiedMissing record are required before classifying an orphan SID. Unknown/absent evidence is not proof of deletion. Standard Allow ACE's concrete positive mask must be a subset of the approved mask; generic/unsupported/zero, inherit-only and invalid flag combinations are Unknown. Standard Deny is NotApplicable to allow-policy evaluation. Preserve inherited flag and ordinal; no summation/subtraction of Allow and Deny. A folder-level baseline result is not the complete ACL verdict. One primary finding per folder and one per observed ACE, not a count of users or permissions effective. Scope freshness 48 hours (configurable), current scope completeness required. Explicit folder risk and ACL indicators determine priority; numbers are not compliance percentages.

## Run with synthetic data
PowerShell 7.5+, from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADNTFSAudit.ps1 -OutputDirectory ./ntfs-output
```
New output directory. CSV, JSON, standalone HTML EN/PT and completion JSONL. Includes folder/path, owner, DACL state, inheritance/canonical flags, ACE index, SID, type, numeric mask, flags, resolution, principal and resource departments, policy cap, severity and bilingual treatment.

## Separately authorized laboratory (not executed)
Windows, private AuthorizedLab policy, domain/SID context, null fixtureAsOfUtc and explicit -AuthorizeLabRead. Only listed simple absolute folders on fixed local NTFS volumes, maximum 100 targets, 2,000 ACEs per folder, 20,000 total. No UNC, discovery, recursion, wildcards, streams, file contents or writes. Check every path component for reparse points, redirection and directory type before Get-Acl; not a race-proof sandbox, use isolated stable lab paths. Inaccessible/oversized ACL yields Unknown. The Get-Acl/RawSecurityDescriptor adapter is mocked only; Windows descriptor normalization (including null DACL fidelity) is unverified. No live AD/local identity resolution, group expansion, SIDHistory, effective-access calculation, SMB permissions, conditional ACE evaluation, SACL or descendants. All lab classifications are Unknown until independent coverage and principal evidence are established. Do not commit real paths, SIDs, configurations or evidence.

## Treatment
Confirm owner, business purpose, authorized group, SID lineage, inheritance and dependencies; verify access using approved effective-access tooling and share permissions separately. Plan approved, reversible ACL changes and validate afterward. Never automatically remove ACEs, take ownership, change inheritance or reset DACL.

## Evidence
[Baseline CI](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [validation](../evidence/ntfs/validation.txt). 1,171 Pester tests passed (99 new, 1,072 regression); 51 PowerShell files parsed without errors. 14 folder targets, 44 observed ACEs, 58 evaluation rows. 25 Pass (6 folder, 19 ACE), 21 Fail (1 Critical, 19 High, 1 Medium), 10 Unknown, 2 Deny review NotApplicable. Decision coverage 82.14%, not compliance or effective access.
