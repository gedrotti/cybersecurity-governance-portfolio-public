# 11.4.1 — Cross-department membership audit

Status: tested with synthetic data and mocked read-only collector. Version 0.12.0.

## Objective
Identify membership in department-restricted security groups that conflicts with an independently maintained identity register. A Finance user in HR Confidential or IT Admin is a potential policy deviation, not proof of access to a folder. Shared groups can explicitly permit multiple departments. The catalog maps group SID to the resource label, owner department, allowed departments, risk and designated approver GUID. OU placement alone is not authorization; require the independent GUID-to-department registry, AD department attribute and exact mapped parent OU to agree.

## Rules
Each result relates an account GUID to a group SID and direct or primary membership source. An allowed department is Pass only when the synthetic snapshot, registry and account are complete, fresh and enabled. Unclassified groups, missing or contradictory identity attributes, unknown account state and insufficient data are Unknown. Disabled accounts with classified, complete evidence are Fail even with an exception. A disallowed membership is Fail unless an exception matches the exact account, group and registered department, is approved by the designated owner (not the same account GUID), existed at capture and is unexpired at assessment. The exception reference is recorded, not authenticated. The sample freshness threshold is 48 hours, not a Microsoft requirement. Expiry is exclusive. Do not treat Unknown as compliance.

## Run (synthetic only)
PowerShell 7.5+; from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADCrossDepartmentAccess.ps1 -OutputDirectory ./cross-department-output
```
Requires a new output directory. Files: findings.csv, evidence.json, report.en.html, report.pt-BR.html and audit.jsonl. All sample identities, groups and ticket IDs are fictional. CSV fields preserve account GUID, SID, membership provenance, registry and observed department/OU, owner, exception reference and expiry, code and bilingual treatment. No mutations.

## Authorized lab boundary (not executed)
A separate private policy with mode AuthorizedLab, actual lab domain and no fixture time, explicit -AuthorizeLabRead, -Server (DC FQDN), -SearchBase (simple OU in the domain) are required. Windows RSAT and read-only account must be separately approved. The collector queries Get-ADDomain, Get-ADGroup by SID and Get-ADUser; it checks same-domain security groups and returns only observed direct catalog membership and cataloged primaryGroupID. Complex escaped DNs are not inferred. The limited one-DC collector deliberately marks evidence incomplete; all lab findings are Unknown pending independent completeness validation. It does not discover uncatalogued lab groups or nested membership. No real environment or authenticated approvals were tested. Do not commit real policies or evidence.

## Treatment
Confirm actual resource entitlement/ACL, business need and current membership with its owner. Validate exception evidence and reviewer authority independently; propose removal or approval via change control; check dependencies, recertify, and retain evidence. Do not auto-revoke. This does not test NTFS/share ACLs, effective access, nested groups, cross-forest membership, applications, exact job-role entitlements, or same-person alternate approver accounts. Group ownership and permission meaning are catalog assertions, not verified ACLs. Coverage is decided rows / applicable rows, not organizational compliance.

## Validation
744 Pester tests passed (74 new, 670 earlier), 36 PowerShell files parsed. Fixture: 20 accounts, 4 catalog groups, 6 exception records, 26 findings (8 Pass including 1 valid exception, 10 Fail including 9 Critical/1 High, 8 Unknown). See [Baseline CI](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275) and [validation](../evidence/cross-department/validation.txt).

Reference: [Microsoft Active Directory security groups](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups). The department and exception model is an illustrative portfolio policy, not a Microsoft compliance standard.
