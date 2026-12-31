# Active Directory Identity & Access Governance Toolkit (AD-IGT)
[Português brasileiro](README.pt-BR.md)

## Toolkit at a glance

A PowerShell identity and access governance demonstration using synthetic data only. The orchestrator reconciles 21 audit sources, 1,158 observations and 597 treatment proposals in the versioned summary. Observations are not unique users or incidents. No real AD access or production readiness is claimed.

[Executive report](evidence/executive-report/demo/executive.en.html) · [Governance dashboard](evidence/governance-dashboard/demo/dashboard.en.html) · [Orchestration summary](evidence/orchestrator/summary.json) · [Case study and chart](../docs/case-studies/README.md) · [Orchestrator instructions](docs/orchestrator.md)

The sections below document module evolution and historical evidence; the foundation is only one component of the current toolkit. Recorded native Pester execution is historical, not rerun in this review; real AD operating effectiveness is not validated.

## Phase 11.1 — Foundation (v0.1.0)
A synthetic-data-only foundational module for repeatable identity governance audits. No AD collector, remediator, server scan or recurring job exists in this release. Each future module requires owner authorization before development and individual acceptance after tests.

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
See [evidence](evidence/validation.txt), [Pester execution](evidence/pester.log), [PowerShell parser](evidence/parser.log), [English sample](evidence/demo/report.en.html) and [Portuguese sample](evidence/demo/report.pt-BR.html). 31 passed, 0 failed on Debian 13, PowerShell 7.6.11 and Pester 5.7.1. No Windows/AD validation and no production readiness assertion. Owner accepted Phase 11.1 on 2026-12-29.

### Roadmap
See [module backlog and gates](ROADMAP.md). The Microsoft AD DS tier model and modern enterprise access model inform future privileged-account policy; ADM0/ADM1/ADM2 are local naming conventions, not universal mandated names.
- [Microsoft AD DS tier model](https://learn.microsoft.com/windows-server/identity/ad-ds/tier-model)
- [Microsoft enterprise access model](https://learn.microsoft.com/en-us/security/privileged-access-workstations/privileged-access-access-model)

## Phase 11.2.1
[Privileged account audit](docs/privilege.md) — foundation accepted by owner; module accepted by owner.

## Phase 11.2.2
[Nested group audit](docs/nested.md) — owner accepted.

## Phase 11.2.3
[AdminSDHolder audit](docs/adminsdholder.md) — owner accepted.

## Phase 11.2.4
[AD delegation audit](docs/delegation.md) — owner accepted.

## Phase 11.3.1
[Inactive account audit](docs/inactive.md) — owner accepted.

## Phase 11.3.2
[Orphan account audit](docs/orphan.md) — owner accepted.

## Phase 11.3.3
[Disabled account residual access audit](docs/disabled-access.md) — owner accepted.

## Phase 11.3.4
[Service account audit](docs/service-accounts.md) — owner accepted.

## Phase 11.3.5
[Identity lifecycle audit](docs/lifecycle.md) — owner accepted.

## Phase 11.3.6
[Access review and recertification](docs/access-review.md) — owner accepted.

## Phase 11.4.1
[Cross-department membership audit](docs/cross-department.md) — owner accepted.

## Phase 11.4.2
[Segregation of duties audit](docs/sod.md) — owner accepted.

## Phase 11.4.3
[Empty groups audit](docs/empty-groups.md) — owner accepted.

## Phase 11.4.4
[Group ownership audit](docs/group-ownership.md) — owner accepted.

## Phase 11.4.5
[OU placement compliance audit](docs/ou-compliance.md) — owner accepted.

## Phase 11.4.6
[NTFS permissions audit](docs/ntfs.md) — owner accepted.

## Phase 11.4.7
[SMB share permissions audit](docs/share-permissions.md) — owner accepted.

## Phase 11.5.1
[AD password policy audit](docs/password-compliance.md) — owner accepted.

## Phase 11.5.2
[Group Policy governance audit](docs/gpo-audit.md) — owner accepted.

## Phase 11.5.3
[AD computer compliance audit](docs/computer-compliance.md) — owner accepted.

## Phase 11.5.4
[Domain controller health audit](docs/dc-health.md) — owner accepted.

## Phase 11.6.1
[AD risk scoring](docs/risk-score.md) — owner accepted.

## Phase 11.6.2
[Evidence and compliance mapping](docs/compliance-mapping.md) — owner accepted.

## Phase 11.6.3
[Remediation proposal](docs/remediation-plan.md) — owner accepted on 2026-12-31 after executable and visual validation (1,888/1,888 regression tests; synthetic evidence only).

## Phase 11.6.4
[Executive reporting](docs/executive-report.md) — owner accepted on 2026-12-31 (1,907/1,907 regression tests; synthetic evidence only).

## Phase 11.6.5
[Bilingual governance dashboard](docs/governance-dashboard.md) — owner accepted on 2026-12-31 (1,926/1,926 regression tests).

## Phase 11.6.6
[Audit snapshot comparison](docs/snapshot-comparison.md) — owner accepted on 2026-12-31 (1,946/1,946 regression tests).

## Phase 11.6.7
[Evidence archive export and verification](docs/evidence-export.md) — owner accepted on 2026-12-31 (1,968/1,968 regression tests).

## Phase 11.6.8
[Fixture audit orchestrator](docs/orchestrator.md) — implemented; owner acceptance pending.
