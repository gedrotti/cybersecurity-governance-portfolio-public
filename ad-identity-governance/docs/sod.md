# 11.4.2 — Segregation of duties (SoD) audit

Status: synthetic and mocked tests passed. Version 0.13.0.

## Objective and scope
Identify incompatible group assignments across accounts belonging to the same person. A trusted independent registry maps each account GUID to a stable person ID. An organization-defined matrix identifies unordered pairs of cataloged security group SIDs, risk and designated rule owner. The fictional examples separate payment requests from approvals, access administration from audit, supplier creation from payment, and deployment from release approval. This illustrates NIST SP 800-53 Rev. 5 AC-5, not a certification.

## Assessment
Each result is a person/rule pair. Aggregate direct and primary memberships across registered accounts, preserving each GUID, source and enabled state. Do not join by account name. Both sides observed with complete evidence yield Fail, including residual conflicts involving disabled accounts. One side observed and complete yields Pass (no conflict observed). Neither side and no exception is omitted when evidence is complete; empty scope is NotApplicable. Unknown is used for incomplete/unmapped inventory, missing expected account, stale/future capture, unknown enabled state and exceptions without an observed pair. An unbound observed GUID invalidates scope assurance; unmapped group SIDs are outside this matrix and are not assessed. The sample freshness window is 48 hours, configured by policy. Person/rule calculation is bounded at 50,000 combinations.

For a conflict, a recorded exception may yield Pass **against the illustrative policy only** when bound to the person and rule, approved by the designated independent person (not the subject) whose registry accounts are complete and at least one enabled, approved at or before capture, unexpired at assessment, and includes approval and compensating-control references. Disabled contributing accounts take precedence. The exception decision is not ticket authentication or proof of compensation; validate both independently. Expiry is exclusive.

## Run (synthetic only)
PowerShell 7.5+, from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADSoDViolations.ps1 -OutputDirectory ./sod-output
```
New output directory required. Exports findings.csv, evidence.json, report.en.html, report.pt-BR.html and audit.jsonl. The CSV records person/rule IDs, the two SIDs and group labels, each membership provenance, owner, exception approval/control references and recommended treatment in EN/PT. No permissions are changed.

## Authorized laboratory boundary (not executed)
A separate private AuthorizedLab policy with actual lab domain and null fixture time, explicit -AuthorizeLabRead, -Server (DC FQDN) and -SearchBase (simple OU) is required. Requires separately authorized Windows RSAT/read-only identity. The existing cross-department read-only collector is reused to validate domain, cataloged security group SIDs and scoped users; it returns observed direct membership and cataloged primaryGroupID only. The SoD adapter discards department/OU and forces incomplete evidence, so all lab results are Unknown pending independent completeness validation. Invalid endpoint/scope guards were exercised with no actual AD connection; collector results mocked. Do not commit real data.

## Remediation and limitations
Confirm actual application duties, membership, access and business process owner. Separate incompatible roles by person rather than merely by account; propose removal or documented, time-limited exception with independently validated compensating controls and approval. Recertify and retain evidence. No automatic change. No nested group paths, effective permissions, application roles, transaction-level enforcement, cross-forest discovery, validation of human vs nonhuman identities, ticket authentication or compensating-control operation. Identity registry and catalog are trusted assertions; false mappings can affect results. The exception applies to the person/rule, not individual GUIDs. Coverage is decided / applicable report rows, not organizational compliance.

## Validation
826 Pester tests passed (82 new, 744 regression); 39 PowerShell files parsed. Synthetic inventory: 27 observed accounts, 28 registered GUIDs, 25 persons, 8 groups, 4 rules, 11 exception records. 31 findings: 6 Pass (3 recorded exceptions), 12 Fail (9 Critical, 3 High), 13 Unknown. [Baseline CI](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [output validation](../evidence/sod/validation.txt).

Reference: [NIST SP 800-53 Rev. 5, AC-5 Separation of Duties](https://csrc.nist.gov/CSRC/media/Projects/risk-management/800-53%20Downloads/800-53r5/SP_800-53_v5_1-derived-OSCAL.pdf#page=39).
