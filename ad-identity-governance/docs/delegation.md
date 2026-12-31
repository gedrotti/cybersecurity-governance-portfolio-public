# AD delegation audit v0.5.0 — Phase 11.2.4
[Português](delegation.pt-BR.md)

## Purpose and method
Microsoft supports granular delegation through OUs and inheritance. See [Delegating administration by using OU objects](https://learn.microsoft.com/windows-server/identity/ad-ds/plan/delegating-administration-by-using-ou-objects), [ActiveDirectoryRights](https://learn.microsoft.com/dotnet/api/system.directoryservices.activedirectoryrights) and [MS-ADTS access rights](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-adts/990fb975-ab31-4bc1-8b75-5da132cd4584). The module compares observed ACEs (access control entries) with a separately change-approved baseline for explicitly named targets; it does not compute effective access or enumerate all delegations in a domain.

Policy contains target DN, local risk tier, approved owner SIDs, expected inheritance protection and exact required/allowed ACE tuples (trustee SID, allow/deny, numeric rights mask, object and inherited-object GUIDs, inheritance/propagation flags, inherited status). The baseline is not a Microsoft default; synthetic SIDs and GUIDs are fictional. Do not construct a baseline by automatically accepting observed permissions. An inherited ACE is different from an explicit ACE; the report does not identify its originating parent.

| Decision | Meaning |
|---|---|
| EXACT_POLICY_MATCH | Exact tuple matches complete synthetic evidence; not effective access |
| UNAPPROVED_CONTROL_ACE | Observed unapproved WriteDacl/WriteOwner allow; high priority, critical on configured Tier0 |
| UNAPPROVED_MUTATION_ACE | Unapproved allow for write/validated write, extended right, create/delete child or delete/delete tree |
| UNAPPROVED_DENY_REVIEW / DUPLICATE_ACE_REVIEW / UNSUPPORTED_MASK | Unknown; review independently, no cancellation of allows or assumptions about unsupported masks |
| NON_MUTATING_ALLOW | N/A for mutation scope only, not a claim that read access is safe |
| OWNER_DRIFT / INHERITANCE_DRIFT / BASELINE_ACE_MISSING | Target deviation; missing baseline only inferred from complete fixture |
| NULL_DACL_REVIEW | Null DACL indicator requiring critical review; distinct from empty DACL |
| TARGET_MISSING / TARGET_EVIDENCE_INCOMPLETE / MATCH_INCOMPLETE | Unknown, not compliance |

One row per observed ACE and one summary per configured target. Metrics count assessments, not distinct assets or unique vulnerabilities: ACE deviations can also affect target row. Target Pass means scoped baseline checks only. Empty, present DACL may match an intentionally empty baseline but does not establish availability. Unapproved non-mutating allowances are outside policy mutation scope. Object-specific rights and inherited/propagation flags are compared exactly; GUID-to-schema mapping, SID existence, membership, cross-domain trusts, ACE order, conditional ACEs, inheritance simulation, property sets and effective rights are out of scope. No automatic ACL edits, ownership changes or group changes. Human review recommendations only.

## Reproduce
PowerShell 7.4+, new output directory with existing parent:
```powershell
pwsh -NoProfile -File ./Get-ADDelegationAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
Nine configured fictitious targets, eight observed, 16 ACEs; output HTML EN/PT, CSV, JSON and JSONL completion log. [Validation](../evidence/delegation/validation.txt), [Pester](../evidence/delegation/pester.log), [parser](../evidence/delegation/parser.log), [English HTML](../evidence/delegation/demo/report.en.html), [Portuguese HTML](../evidence/delegation/demo/report.pt-BR.html).

## Optional lab collector
Separate explicit authorization required. Windows with RSAT, read-only identity, private AuthorizedLab policy, DC FQDN, explicit OU and AuthorizeLabRead. Reads domain plus exact configured target DNs within authorized OU only; no recursive scan or root enumeration. Simple unescaped DN subset only; no arbitrary LDAP. Up to 1,000 targets and 1,000 managed ACEs per target. Missing/denied target reads become Unknown; all lab evidence is conservative incomplete because descriptor/ACE visibility and representation are not established. Observed deviations remain reportable, no lab Pass. Unsupported descriptor representations may be unknown; null indicator requires explicit DACL presence flag and null raw DACL. The Windows RawSecurityDescriptor/GetAccessRules path has not been exercised on Windows. Keep actual data private and never commit to portfolio. No production readiness assertion.

Owner accepted 11.2.3 and 11.2.4 (2026-12-30).
