# Phase 11.3.4 | Service account audit

Version 0.9.0. Governance review of AD service identities, not runtime discovery, authentication testing or credential inspection.

## Decision model

* Identify confirmed service identities using an independent GUID-keyed registry or native managed-service-account object class (gMSA, sMSA, dMSA). SPN count and configured naming prefixes are indicators only; a user with these indicators is Unknown unless confirmed by the registry. Human registry without indicators and complete fixture non-candidates are N/A, not proof that an account is never used. Unsupported object classes and disabled accounts are outside scope (conflicts or uncertain states require review).
* Review registered owner state, rotation method declaration, and privileged assignment evidence. Missing or disabled owner is High; unknown owner or rotation remains Unknown. adminCount=1 is a review indicator, not proof of current privileges.
* For conventional user-backed services, flag password-never-expires and password age beyond the configurable local 90-day demonstration threshold (not a universal Microsoft requirement). Missing or future password dates are Unknown. A vault declaration alone does not establish rotation or exempt a finding.
* Managed accounts are not evaluated against conventional user password age/expiration rules. For gMSA, fictional normalized retrieval-scope evidence may be Approved, Excessive or Unknown. No actual retrieval ACL evaluation. dMSA controls remain unvalidated. Recommend evaluating gMSA migration only when the independent registry declares compatibility; confirm application/host prerequisites and dependencies. Microsoft documents managed password management for sMSA/gMSA and gMSA support across multiple servers.
* Fixture: confirmed enabled account with positive evidence is Fail (highest risk), even if other evidence is partial. Without positive evidence and with uncertainty use Unknown. Pass means scoped synthetic policy checks passed only; N/A excludes disabled and non-candidate objects. Lab: no confirmed active service account can Pass; all indicators remain Unknown with severity because coverage is incomplete. Scope row documents incomplete coverage.

## Run and evidence

From ad-identity-governance, PowerShell 7.5+ (strict JSON timestamp parsing with DateKind String):
```powershell
pwsh -NoProfile -File ./Get-ADServiceAccountAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
[Validation](../evidence/service-accounts/validation.txt), [Pester](../evidence/service-accounts/pester.log), [parser](../evidence/service-accounts/parser.log), [EN HTML](../evidence/service-accounts/demo/report.en.html), [PT HTML](../evidence/service-accounts/demo/report.pt-BR.html). CSV, JSON and JSONL also produced.

## Authorized lab and limitations

Separate approval, Windows RSAT, least-privileged read-only identity, private AuthorizedLab policy, explicit DC FQDN and simple OU DN. Read one DC, enumerate scoped AD users and managed-service-account objects (20,000 combined cap; overflow rejected). Resolve exactly the domain Admins SID and builtin Administrators SID (may be outside OU but within verified domain); observe direct memberOf or domain-admin primary group ID only. No negative privilege conclusion, nested groups, SIDHistory, local privileges, service/host runtime, actual gMSA retrieval ACL, password retrieval or vault API. No password hashes or secrets requested, no changes. DC and OU completeness unverified; dMSA discovery depends on RSAT/server support. Do not commit real identity data. Review with service owner and test dependencies before proposed changes. No production certification.
References: [Microsoft managed service accounts overview](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/group-managed-service-accounts-overview), [Manage gMSA](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/getting-started-with-group-managed-service-accounts).
11.3.3 and 11.3.4 owner accepted (2026-12-30).
