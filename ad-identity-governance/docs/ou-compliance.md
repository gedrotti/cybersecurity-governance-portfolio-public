# 11.4.5 — OU placement compliance audit

Version 0.16.0. Synthetic and mocked validation; owner acceptance pending.

## Purpose
Compare an object's immediate directory parent with independently classified and approved placement. The illustrative policy separates Finance, HR, IT, privileged tiers ADM0/1/2, service identities (including MSA/gMSA), disabled users, workstations, servers, domain controllers, security groups and distribution groups. In AD DS, OUs support administrative delegation. Microsoft distinguishes the default Users and Computers containers from OUs that can receive direct Group Policy links. The portfolio's OU layout and ADM names are examples, not mandatory Microsoft conventions.

## Decision model
A complete current fixture (48-hour configurable freshness), readable simple DN, independent classification, compatible object class and relevant account/DC/group indicators are required. Exact immediate-parent matching is case-insensitive: a nested or similarly named OU is not implicitly authorized; each additional location must be listed. Policy permits multiple explicit OUs per role but disallows sharing destinations across roles in this illustrative separation model. Neither the object's name, OU, operating system nor adminCount alone establishes its classification. Fixture indicators come from synthetic independent evidence. Unknown or conflicting classification, unreadable placement, missing destination/actual OU inventory, or unknown reserved status gives Unknown. Confirmed reserved/system objects are held as NotApplicable. Verified mismatch, default Users/Computers containers or domain root placement is Fail. High priority applies to sensitive classes or indicators (including privileged, service, server and DC), and certain unknown privilege/protection indicators. Pass means only the observed immediate parent matches policy, not effective rights, GPO application, hardening or account health. One primary finding per object; exceptions require separate approved review. No automatic movement.

## Run with synthetic data
PowerShell 7.5+, from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADOUCompliance.ps1 -OutputDirectory ./ou-compliance-output
```
New directory; CSV, JSON, standalone HTML EN/PT and completion JSONL. Evidence: GUID, DN, observed parent, explicitly allowed parents, directory class, independent classification, state/privilege/DC/system indicators, category, completeness and bilingual recommendations.

## Separately authorized laboratory (not executed)
Windows RSAT, private AuthorizedLab policy, lab domain and SID, null fixtureAsOfUtc, explicit -AuthorizeLabRead, DC FQDN and simple lab OU. Reads at most 2,000 objects and 2,000 OUs in the selected subtree, failing closed at the cap. Read-only AD queries on one DC. Attributes are observations: UAC flags for enabled/DC indicators, groupType category, adminCount and reserved/system indicators. No classification registry, attribute-readability or inventory-completeness proof is established in this adapter; all lab findings remain Unknown. Complex/escaped or out-of-scope DNs fail closed rather than parsing incorrectly. The lab OU restriction excludes default domain-level containers; those are covered only by synthetic cases. No live connection, GPO/ACL check or changes. Do not commit real settings or evidence.

## Recommended treatment
Confirm the identity or asset owner and role in IGA/HR/CMDB, destination existence and approved exceptions. Assess GPO links/inheritance, delegation, application dependencies, replication and change impact, especially for privileged accounts and DCs. Obtain approved change and rollback plan; verify access and policy afterward. No Move-ADObject, directory writes or automatic remediation.

## Evidence
[Tests](../evidence/ou-compliance/pester.log), [parser](../evidence/ou-compliance/parser.log), [validation](../evidence/ou-compliance/validation.txt). 1,072 Pester tests passed (93 new, 979 regression); 48 PowerShell files parsed without errors. Synthetic sample: 41 objects; 11 Pass, 14 Fail (5 High, 9 Medium), 14 Unknown, 2 protected holds. Decision coverage 64.10%, not compliance. References: [Microsoft OU delegation](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/delegating-administration-by-using-ou-objects), [Microsoft default containers](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/delegating-administration-of-default-containers-and-ous), [Get-ADObject](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adobject).
