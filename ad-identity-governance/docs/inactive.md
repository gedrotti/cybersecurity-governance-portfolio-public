# Inactive account audit v0.6.0 — Phase 11.3.1
[Português](inactive.pt-BR.md)

## Scope and method
Audit AD user accounts for inactivity indicators. The replicated lastLogonTimestamp is updated according to msDS-LogonTimeSyncInterval; it is not an exact last-logon record. Microsoft explains that lastLogon is non-replicated and the maximum value across all DCs is required for the accurate domain-wide attribute value. Sources: [lastLogonTimestamp](https://learn.microsoft.com/en-us/windows/win32/adschema/a-lastlogontimestamp), [sync interval](https://learn.microsoft.com/en-us/windows/win32/adschema/a-msds-logontimesyncinterval), [lastLogon](https://learn.microsoft.com/en-us/windows/win32/adschema/a-lastlogon).

The fictional policy uses 30/60/90/180 days (Low/Medium/High/Critical); all four cutoffs are configurable and strictly ascending. A configurable 14-day policy buffer is subtracted from elapsed whole UTC days to select the highest reached band; this is not a guaranteed replication bound or a Microsoft-mandated control. Under the sample policy a timestamp 44 days old reaches the 30-day band. Between the first threshold and threshold plus buffer, return Unknown. Recent evidence below the first threshold is a scoped synthetic Pass, not proof of account safety. No recorded timestamp (readable zero in fixture) is not proof of never logging on; use creation date to determine a review candidate and apply a configurable 14-day new-account grace. Absent/unreadable data, future dates, logon before creation, incomplete inventory or inconsistent evidence never become a Pass/Fail. Disabled accounts are N/A for this enabled-account module, not proof of safety.

Exceptions match immutable object GUID, documented owner and reason, explicit approval, and expiry date interpreted as UTC midnight at the start of the date. Only complete synthetic candidates with active approved exceptions are N/A; expired/unapproved exceptions do not suppress findings. Exceptions do not override missing evidence. Risk labels are prioritization bands, not exploitation severity. Review owner, business need, per-DC evidence and change control before any manual treatment. No disabling, deletion, password reset or group edits.

## Run
PowerShell 7.4+, from this directory, with an existing parent and new output directory:
```powershell
pwsh -NoProfile -File ./Get-ADInactiveAccounts.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
Fixture date fixed to 2026-12-30 UTC; 22 fictional accounts. HTML EN/PT, CSV, JSON and JSONL completion log. [Validation](../evidence/inactive/validation.txt), [Pester](../evidence/inactive/pester.log), [parser](../evidence/inactive/parser.log), [English report](../evidence/inactive/demo/report.en.html), [Portuguese report](../evidence/inactive/demo/report.pt-BR.html).

## Authorized lab adapter (not tested on Windows)
Requires distinct authorization, read-only Windows RSAT, private AuthorizedLab policy with fixtureAsOfDate null, explicit DC FQDN and simple OU DN. Domain confirmed; Get-ADUser reads scoped user accounts only, at most 20,000 (reject overflow), no cross-domain query. One DC, no lastLogon per-DC aggregation, no replication-health or sync-interval verification; positive lastLogonTimestamp is an indicator, missing/zero is unreadable for assessment, unspecified creation timezone is unknown. Inventory always marked incomplete with a separate scope row; no real Pass/Fail or exemption for unverified enabled accounts. Query failures stop rather than publishing partial results. Disabled observed accounts are out of scope. Actual service-account usage, cloud authentication, cached logons, application logs and business context not measured; no claim of production readiness. Do not commit actual identity evidence.

Owner accepted 11.2.4 and 11.3.1 (2026-12-30).
