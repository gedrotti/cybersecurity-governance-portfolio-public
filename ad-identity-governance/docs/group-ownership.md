# 11.4.4 — Group ownership audit

Version 0.15.0. Synthetic and mocked validation; owner acceptance pending.

## Purpose
Identify missing, disabled, unresolved or inconsistent group owners in security and distribution groups. Microsoft documents managedBy as a DN referring to the managing object; users or groups may be assigned. This portfolio's illustrative policy requires an enabled individual with independently recorded ownership. Group and nonhuman owners are review findings, not inherently invalid Microsoft configurations. managedBy does not establish delegated membership modification rights or business accountability.

## Decision model
A complete, current synthetic snapshot is required. Readability must be established before declaring a missing attribute. Explicit NotFound is a fixture assertion, not inferred from lookup failure. A found owner must be a user, enabled, not self-referential, and match the independent registry by immutable object GUID. An authoritative complete registry with no owner, mismatch, missing attestation or attestation exceeding 90 days is a review finding. Future attestation, lookup errors, incomplete registry or privilege evidence are Unknown. Snapshot freshness is 48 hours; both limits are configurable local examples, not Microsoft requirements. Built-in SID, domain RID below 1000, configured privileged SID or adminCount > 0 indicate elevated review priority; unknown privilege evidence also raises priority. This is not proof of effective privilege, and a user object may still be a service identity. A Pass means synthetic ownership evidence matches policy, not effective access or proof of human identity. Only one primary finding per group, ordered by decision precedence; subsequent issues require follow-up.

## Run with synthetic data
PowerShell 7.5+, from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADGroupOwnership.ps1 -OutputDirectory ./group-ownership-output
```
New output directory; CSV, JSON, standalone HTML EN/PT and completion JSONL. Findings include group GUID/SID, observed managedBy, lookup, owner GUID/class/enabled state, registry owner GUID, attestation, privilege indicators, completeness and bilingual recommendations.

## Separately authorized laboratory (not executed)
Windows RSAT, private policy with mode AuthorizedLab, actual lab domain and SID, null fixtureAsOfUtc, explicit -AuthorizeLabRead and -AuthorizeOwnerLookup, DC FQDN and simple lab OU. Read at most 2,000 groups; target only simple same-domain owner DNs on the selected DC, deduplicating lookups. Owner lookup reads object class, GUID and userAccountControl (ACCOUNTDISABLE bit). Cross-domain/complex DN, denied or failed lookup stays Unknown; do not infer nonexistence. No proof of attribute readability, complete inventory, delegated permissions, human identity, business registry or cross-DC consistency: all laboratory classifications are Unknown. No live connection was executed. Never commit real configuration or evidence.

## Treatment
Identify accountable business owner and backup through the approved governance process; validate manager/IGA registry and approval history, review delegation separately, document reassignment or exception, obtain change approval and recertify. No automatic assignment, membership modification or deletion.

## Evidence
See [Pester run](../evidence/group-ownership/pester.log), [parser](../evidence/group-ownership/parser.log) and [validation](../evidence/group-ownership/validation.txt). 979 Pester tests passed (77 new, 902 regression), 45 PowerShell files parsed without errors. Demo: 28 groups; 4 Pass, 17 Fail (4 High, 13 Medium), 7 Unknown. 75% decision coverage, not compliance. Reference: [Microsoft managedBy schema](https://learn.microsoft.com/en-us/windows/win32/adschema/a-managedby) and [Microsoft Set-ADGroup parameter ManagedBy](https://learn.microsoft.com/en-us/powershell/module/activedirectory/set-adgroup).
