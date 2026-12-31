# SMB share permissions audit (Phase 11.4.7)

**Status:** fixture tested, owner acceptance pending. No live Windows/SMB/AD test, no merge.

## Reproduce
PowerShell 7.5+ from this directory; use a new output directory:
```powershell
pwsh -NoProfile -File ./Get-ADSharePermissions.ps1 -OutputDirectory ./smb-output
```
The defaults load only fictional JSON. Outputs: CSV, JSON, bilingual offline HTML and JSONL log. No share, ACL, AD account or encryption settings are changed.

## Policy and evidence
The policy is independent of the observed snapshot: exact local share name and expected path, department, sensitivity, approved accountable owner SID, per-SID maximum Read/Change/Full right, required share-level encryption. It explicitly excludes broad identities from approved grants. A null owner in a complete independent owner registry is a gap, not an OS ownership field. The example policy is illustrative, not a Microsoft requirement. An explicit approved cross-department group can be legitimate. Direct user grants are reviewed even if enumerated. A verified missing SID is distinct from a failed resolution. Missing, stale, future or incomplete information is Unknown, not compliance.

The synthetic share inventory declares a complete owner registry and binds to the existing Phase 11.4.6 NTFS snapshot by ID. Both snapshots must be within 48 hours of the deterministic as-of time and within 60 minutes of each other. The NTFS fixture is assumed to describe the same fictional LAB-FS01; the old schema does not independently attest server identity. The evaluator matches the exact expected local path and SID, requires a readable canonical present DACL with supported allow ACEs only, and unions same-SID root masks. Deny, unsupported masks, inherit-only, absent same SID or path ambiguity are Unknown. It projects SMB Read/Change/Full to standard comparable masks (1179817/1245631/2032127) as a deliberately conservative analytical convention. A mask with SMB bits absent from NTFS is flagged for review under the illustrative alignment policy; narrower SMB is separately reviewed, not considered a defect. This is **not effective access**, even when masks match. Nested groups, SIDHistory, token privileges, deny ordering, conditional ACEs, share descriptors, child ACLs, DFS, cluster scopes and server-level encryption are not validated. Missing share ACE results do not establish an empty or null DACL. Hidden LAB shares are in scope only when explicitly named; system shares are excluded from ordinary decisions.

## Authorized local lab collector
Requires a separate explicit approval, local Windows lab host named exactly as the configured LAB host, distinct domain, policy mode AuthorizedLab, no fixture timestamp and an explicit -AuthorizeLabRead switch. Uses Get-SmbShare and Get-SmbShareAccess for exact configured names and path, default scope only; no remote CIM, directory/file content access, account resolution or live NTFS collection. A masked or denied collection is incomplete and never yields a Pass/Fail policy decision. The collector was tested with mocks, not Windows. Keep real outputs private; access identities may contain personal data. For live use, validate Windows cmdlet compatibility, least-privilege read rights, source coverage, server identity and output handling in an authorized lab first.

## Treatment
Validate business owner, entitlement, policy exception and effective access in approved tools. Coordinate SMB and NTFS changes separately, document impact, change approval and rollback. Never automatically remove rights, reset access lists or enable encryption.

References: [Get-SmbShare](https://learn.microsoft.com/en-us/powershell/module/smbshare/get-smbshare?view=windowsserver2025-ps), [Get-SmbShareAccess](https://learn.microsoft.com/en-us/powershell/module/smbshare/get-smbshareaccess?view=windowsserver2025-ps).
