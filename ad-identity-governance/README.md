# Active Directory Identity & Access Governance Toolkit (AD-IGT)
[Português brasileiro](README.pt-BR.md)

## Toolkit at a glance

A PowerShell identity and access governance demonstration using synthetic data only. The orchestrator reconciles 21 audit sources, 1,158 observations and 597 treatment proposals in the versioned summary. Observations are not unique users or incidents. No real AD access or production readiness is claimed.

[Executive report](evidence/executive-report/demo/executive.en.html) · [Governance dashboard](evidence/governance-dashboard/demo/dashboard.en.html) · [Orchestration summary](evidence/orchestrator/summary.json) · [Case study and chart](../docs/case-studies/README.md) · [Orchestrator instructions](docs/orchestrator.md)

The modules below form the current toolkit. See [public-edition verification](../docs/public-release/README.md) for native Pester results; real AD operational effectiveness is not validated.

## Foundation (v0.1.0)
A synthetic-data-only foundational module for repeatable identity governance audits. This component does not collect AD data, remediate or scan servers.

### Run locally
Requires PowerShell 7.4+ and Pester 5.7.1 for tests. Windows RSAT is not needed for this demonstration. From this directory:
```powershell
pwsh -NoProfile -File ./Invoke-FoundationDemo.ps1 -OutputDirectory ./demo-output
Import-Module Pester -RequiredVersion 5.7.1
$r = Invoke-Pester -Path ./tests/Foundation.Tests.ps1 -PassThru -Output Detailed
if ($r.FailedCount -or $r.TotalCount -eq 0) { throw 'Test gate failed' }
```
The output directory must be new with an existing parent. Outputs: bilingual standalone HTML, CSV, JSON and JSONL completion log. A failed write can leave partial output; do not treat it as complete without the completion log. No automatic remediation.

### Scope and contract
Only Fixture mode and corp.example.com are accepted by the CLI. IDs are DEMO-numbers and subjects LAB-*; each finding contains bilingual evidence and recommendation, status (Pass, Fail, Unknown, NotApplicable), severity, and module name. Real data must not be passed as fixture content; identifiers alone do not prove anonymization. Coverage = decided / applicable; pass among decided = pass / decided. Zero denominators are N/A. These are not compliance scores. Severity weights are validated but reserved for the future risk module; language is reserved for future preferences (both reports are always rendered). CSV text is guarded against common formula prefixes and HTML text is encoded; JSON preserves original evidence.

### Validation
See [evidence](evidence/validation.txt), [Baseline CI](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [English sample](evidence/demo/report.en.html) and [Portuguese sample](evidence/demo/report.pt-BR.html). 31 passed, 0 failed on Debian 13, PowerShell 7.6.11 and Pester 5.7.1. No Windows/AD validation and no production readiness assertion.

### Roadmap
See [module catalogue](ROADMAP.md). The Microsoft AD DS tier model and modern enterprise access model inform privileged-account policy; ADM0/ADM1/ADM2 are local naming conventions, not universal mandated names.
- [Microsoft AD DS tier model](https://learn.microsoft.com/windows-server/identity/ad-ds/tier-model)
- [Microsoft enterprise access model](https://learn.microsoft.com/en-us/security/privileged-access-workstations/privileged-access-access-model)

## Selected samples

* [Privileged accounts](evidence/privilege/demo/report.en.html) · [CSV](evidence/privilege/demo/findings.csv)
* [Access reviews](evidence/access-review/demo/report.en.html) · [CSV](evidence/access-review/demo/findings.csv)
* [Segregation of duties](evidence/sod/demo/report.en.html) · [CSV](evidence/sod/demo/findings.csv)
* [NTFS permissions](evidence/ntfs/demo/report.en.html) · [CSV](evidence/ntfs/demo/findings.csv)
* [Domain controller health](evidence/dc-health/demo/report.en.html) · [CSV](evidence/dc-health/demo/findings.csv)
* [Service accounts](evidence/service-accounts/demo/report.en.html) · [CSV](evidence/service-accounts/demo/findings.csv)
* [Group Policy](evidence/gpo-audit/demo/report.en.html) · [CSV](evidence/gpo-audit/demo/findings.csv)

Other reports are reproducible using each module’s documented commands. [Evidence inventory](../docs/deliverables-inventory.md).

## Module catalogue

* [Privileged account audit](docs/privilege.md)
* [Nested group audit](docs/nested.md)
* [AdminSDHolder audit](docs/adminsdholder.md)
* [AD delegation audit](docs/delegation.md)
* [Inactive account audit](docs/inactive.md)
* [Orphan account audit](docs/orphan.md)
* [Disabled account residual access audit](docs/disabled-access.md)
* [Service account audit](docs/service-accounts.md)
* [Identity lifecycle audit](docs/lifecycle.md)
* [Access review and recertification](docs/access-review.md)
* [Cross-department membership audit](docs/cross-department.md)
* [Segregation of duties audit](docs/sod.md)
* [Empty groups audit](docs/empty-groups.md)
* [Group ownership audit](docs/group-ownership.md)
* [OU placement compliance audit](docs/ou-compliance.md)
* [NTFS permissions audit](docs/ntfs.md)
* [SMB share permissions audit](docs/share-permissions.md)
* [AD password policy audit](docs/password-compliance.md)
* [Group Policy governance audit](docs/gpo-audit.md)
* [AD computer compliance audit](docs/computer-compliance.md)
* [Domain controller health audit](docs/dc-health.md)
* [AD risk scoring](docs/risk-score.md)
* [Evidence and compliance mapping](docs/compliance-mapping.md)
* [Remediation proposal](docs/remediation-plan.md)
* [Executive reporting](docs/executive-report.md)
* [Bilingual governance dashboard](docs/governance-dashboard.md)
* [Audit snapshot comparison](docs/snapshot-comparison.md)
* [Evidence archive export and verification](docs/evidence-export.md)
* [Fixture audit orchestrator](docs/orchestrator.md)
