# Phase 11.5.3 | AD computer compliance audit

The module compares directory computer objects with an independently approved, GUID-based asset register and role baseline. It is read-only and does not measure actual endpoint compliance.

## Reproduce the fictional scenario
PowerShell 7.5+, from ad-identity-governance, using a new output directory:
```powershell
pwsh -NoProfile -File ./Get-ADComputerCompliance.ps1 -OutputDirectory ./computer-output
```
Default policy and snapshot are synthetic. Output: findings.csv, evidence.json, report.en.html, report.pt-BR.html and audit.jsonl. Findings carry observed and expected values, status, severity, code and treatment. Decision coverage is the share of applicable evaluations with a decision, not a compliance score.

## Decision methodology
* GUID registration: expected assets missing from the complete scoped inventory, unexpected assets, approved enabled/disabled state.
* Role and placement: Workstation, Server and DomainController based on owner-approved role, explicit parent OU, DC account indicator. Recognizes writable and read-only DC flags in userAccountControl; does not diagnose DC health or infer workstation/server role from display strings.
* OS: exact approved AD operatingSystem and operatingSystemVersion pairs. May be stale; confirm actual version, patches and vendor lifecycle with external inventory. No universal baseline or EOL claim.
* DNS: compare registered dNSHostName with name and approved domain; duplicates among complete records. Unique result requires complete DNS evidence in scope. No DNS lookup, IP check or domain-wide uniqueness claim.
* Activity: lastLogonTimestamp is replicated and approximate; illustrative 90-day threshold plus configurable 14-day buffer. Stale indicator requires corroboration, not proof of non-use.
* Machine password age: pwdLastSet metadata, illustrative 60-day review threshold. No password/hash collection; age does not prove a broken secure channel. Zero differs from unavailable, future or pre-creation timestamps. 14-day onboarding grace applies to recorded zero only; disabled assets have activity controls not applicable. Thresholds are local illustrative choices, not Microsoft requirements.

## Laboratory limits and requirements
After separate authorization only, Windows with RSAT ActiveDirectory and a separately prepared AuthorizedLab policy. Explicit lab server, matching domain, OU=LAB-MANAGED, LAB-prefixed simple computer CNs. One subtree only (no domain-root scan), paged Get-ADComputer with 20,001 sentinel cap; above 20,000, duplicate GUIDs, unexpected DNs and read failure abort. No endpoint contact, DNS resolution, authentication attempts, changes or recurring automation. The collector deliberately returns Unknown for every lab compliance decision pending collection coverage validation; observed metadata remains available. Mock tests do not substitute for Windows/AD validation.

Microsoft references: [Get-ADComputer](https://learn.microsoft.com/powershell/module/activedirectory/get-adcomputer), [lastLogonTimestamp](https://learn.microsoft.com/windows/win32/adschema/a-lastlogontimestamp), [pwdLastSet metadata](https://learn.microsoft.com/troubleshoot/windows-server/windows-security/data-collection-for-troubleshooting-secure-channel-issues), [DC and RODC account flags](https://learn.microsoft.com/troubleshoot/windows-server/identity/replication-error-8453).
