# Phase 11.5.2 | Group Policy governance audit
`Get-ADGPOAudit.ps1` compares observed GPO metadata with an independently approved GUID-based baseline. It is a read-only governance assessment, not an endpoint compliance or effective policy engine.

## Run the synthetic case
PowerShell 7.5+, from ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADGPOAudit.ps1 -OutputDirectory ./gpo-output
```
Use a new output directory. The default policy and snapshot are fictional; the evidence is dated 2026-12-30 and compared with a fixed fixture clock. Output: findings.csv, evidence.json, report.en.html, report.pt-BR.html and audit.jsonl. IDs, observed/baseline values, severity, status and treatment recommendations are included. Coverage counts Pass and Fail among applicable rows, not an enterprise compliance score.

## Controls
* Catalog: approved/missing/unapproved GUIDs.
* Activity: no enabled links, disabled or partially disabled GPOs, legitimate staging exceptions; do not equate absence of links with unused unless complete domain/site/global link coverage is attested.
* Content and review: independent content counts and review register, overdue/not recorded/changed after review; modification date is not a review date.
* Direct links: missing, disabled, unexpected links, order, enforced flag, blocked inheritance. Ambiguous order is Unknown. No computation of effective inheritance or resultant policy.
* Delegation: approved editor/apply SIDs, broad editor grants, unexpected apply grants, custom or unresolved permissions as Unknown. Standard permission summaries do not establish raw ACL deny, group membership, effective access or filtering results.
* WMI: presence and approval only, no execution or interpretation.
* Selected registry baseline: explicit DWORD EnableFirewall for Domain, Private and Public profiles only; NotConfigured requires positive evidence. No assertion of effective firewall state.

## Laboratory boundary
The optional adapter requires a separate authorization, matching explicit lab server, Windows RSAT GroupPolicy/ActiveDirectory and a policy in AuthorizedLab mode with explicit domain and LAB OUs. It queries Get-ADDomain, Get-GPO, Get-GPInheritance, Get-GPPermission and Get-GPRegistryValue only; detailed reads are restricted to approved GUIDs and the three allowlisted settings. No site collection, complete content counts, independent review registry, raw ACL analysis or global coverage are established by this adapter. It deliberately produces Unknown for **all** lab compliance decisions pending collection validation; observed metadata remains available. No real AD or endpoint was accessed. No raw GPO XML/reports, scripts, secrets, change, remediation or automation. Validate separately in an authorized Windows lab before operational adoption.

Microsoft references: [Get-GPO](https://learn.microsoft.com/powershell/module/grouppolicy/get-gpo), [Get-GPInheritance](https://learn.microsoft.com/powershell/module/grouppolicy/get-gpinheritance), [Get-GPPermission](https://learn.microsoft.com/powershell/module/grouppolicy/get-gppermission), [Get-GPRegistryValue](https://learn.microsoft.com/powershell/module/grouppolicy/get-gpregistryvalue).
