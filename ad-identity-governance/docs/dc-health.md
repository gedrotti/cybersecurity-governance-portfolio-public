# Phase 11.5.4 | Domain controller health audit

The read-only module compares a single-domain, explicitly approved laboratory topology with observed evidence. It is a point-in-time diagnostic, not a substitute for DCDiag, replication monitoring or operational certification.

## Reproduce the synthetic scenario
PowerShell 7.5+, from ad-identity-governance, output directory must be new:
```powershell
pwsh -NoProfile -File ./Get-ADDomainControllerHealthAudit.ps1 -OutputDirectory ./dc-health-output
```
Use health.en.html or health.pt-BR.html for grouped executive and technical diagnostics. The five common artifacts are findings.csv, evidence.json, report.en.html, report.pt-BR.html and audit.jsonl. Each row includes control, observed data, baseline, status, severity and treatment. Decision coverage is not a compliance score.

## Diagnostic controls
* DC inventory, approved site, GC and RODC status; expected and unexpected controllers; OS/build, uptime (informational), system volume free percentage.
* Active interfaces: IPv4/IPv6 addresses and prefixes, default next hops, DHCP per family, ordered DNS servers, connection-specific DNS suffix and address registration. IP sets are normalized; DNS client resolver order is preserved. Link-local IPv6 interface addresses are excluded from the live adapter; no route metrics, DNS suffix search list or complete multihoming/duplicate-IP tests.
* DNS queries to each explicitly approved IPv4 resolver: A, AAAA, IPv4 PTR and SRV (LDAP, Kerberos, GC, site and PDC examples). Compare answer targets and ports, not SRV priority/weight, zone authority, forwarding, DNSSEC or DNS replication. No external resolution, arbitrary names, recursion or DNS updates. A successful response is not proof of DC availability. NoData is a positive synthetic observation; live exceptions and no answer remain Unknown.
* Essential service state: NTDS, Netlogon, KDC, W32Time, DFSR, ADWS, plus DNS when required by baseline. SYSVOL/NETLOGON share publication, not rights, contents or DFSR convergence.
* Time: configured local W32Time mode and reported source. Illustrative 30-second offset check requires independent trusted measurement; live adapter does not measure it. Local registry mode is not necessarily effective GPO configuration.
* Inbound replication metadata by approved partner and naming context (domain, configuration, schema, DomainDnsZones, ForestDnsZones), latest success, last result, consecutive failures and current failure record count. Illustrative age 24 hours depends on actual replication schedule; absence requires complete coverage. No forced replication.
* Five FSMO holders checked against expected writable DCs; no role transfers/seizure.
* Illustrative system volume free threshold 20%. These thresholds and DNS order are organization-specific baseline choices, not universal Microsoft mandates.

## Authorized lab collection requirements and constraints
Separate owner approval required. Windows, PowerShell 7.5+, RSAT ActiveDirectory/DnsClient, already configured Kerberos WinRM and permission to read selected local OS, service, network, registry and SMB metadata. Some Windows commands (including w32tm and share queries) require delegated/elevated rights; use an approved constrained read endpoint or lab context and do not weaken authorization to make the audit pass. No credentials stored. Explicit matching lab server and single-domain forest; LAB-prefixed approved FQDNs, site names and private IPv4 resolvers. Reject foreign domains, unexpected returned DC identity, duplicate DCs, public resolver or unapproved query; only approved discovered controllers receive remote reads and replication queries. Bound 30 approved DCs, 60 discovered, 10 resolvers, 200 DNS queries; fixed Windows read-only WinRM block with 75-second job wait, no user-supplied commands. Normal Kerberos authentication is part of authorized lab access, not a password test. Lab collector keeps every decision Unknown until collection coverage and actual Windows behavior are validated. Metadata is visible; no actual Windows or AD contact occurred in this phase. Store real reports privately.

Microsoft references: [DNS client settings](https://learn.microsoft.com/troubleshoot/windows-server/networking/best-practices-for-dns-client-settings), [SRV records](https://learn.microsoft.com/troubleshoot/windows-server/networking/verify-srv-dns-records-have-been-created), [Resolve-DnsName](https://learn.microsoft.com/powershell/module/dnsclient/resolve-dnsname), [replication metadata](https://learn.microsoft.com/powershell/module/activedirectory/get-adreplicationpartnermetadata), [replication failures](https://learn.microsoft.com/powershell/module/activedirectory/get-adreplicationfailure), [Windows Time](https://learn.microsoft.com/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings).
