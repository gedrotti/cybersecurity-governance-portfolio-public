**English** | [Português (Brasil)](deliverables-inventory.pt-BR.md)

# Deliverables inventory and validation

This inventory describes the reproducible synthetic portfolio snapshot. All case studies use fictional data and are not claims of employer results, operational effectiveness, certification, or legal compliance. The [machine-readable manifest](deliverables-manifest.json) records current public-edition paths, byte sizes and Git blob hashes (excluding the manifest itself) alongside historical validation counts.

## Seven governance case studies

| Project | Documentation | Sample result | Python tests rerun |
| --- | --- | --- | ---: |
| IAM Governance Framework | [Documentation](../projects/iam-governance-framework/README.md) | [Sample](../projects/iam-governance-framework/reports/validation.json) | 8/8 |
| Access Review Automation | [Documentation](../projects/access-review-automation/README.md) | [Sample](../projects/access-review-automation/reports/sample/summary.json) | 16/16 |
| ISO 27001 Gap Assessment | [Documentation](../projects/iso27001-gap-assessment/README.md) | [Sample](../projects/iso27001-gap-assessment/reports/sample/summary.json) | 14/14 |
| Cybersecurity Risk Dashboard | [Documentation](../projects/cybersecurity-risk-dashboard/README.md) | [Sample](../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.html) | 16/16 |
| Third-Party Risk Assessment | [Documentation](../projects/third-party-risk-assessment/README.md) | [Sample](../projects/third-party-risk-assessment/reports/sample/summary.json) | 19/19 |
| NIS2 Readiness Assessment | [Documentation](../projects/nis2-compliance-assessment/README.md) | [Sample](../projects/nis2-compliance-assessment/reports/sample/summary.json) | 21/21 |
| DORA Readiness Framework | [Documentation](../projects/dora-compliance-framework/README.md) | [Sample](../projects/dora-compliance-framework/reports/sample/summary.json) | 24/24 |

118/118 unit tests passed with Python 3.12.16. All seven documented project CLIs completed; 24 comparisons against checked-in output bytes matched (including a queue produced by two commands), and the IAM JSON matched semantically. The access-review decision template is generated on demand and is not a checked-in example.

## AD Identity & Access Governance Toolkit

[Toolkit documentation](../ad-identity-governance/README.md) | [Foundation report](../ad-identity-governance/evidence/demo/report.en.html) | [Fixture-only execution evidence](../ad-identity-governance/evidence/orchestrator/validation.txt)

The snapshot contains 30 PowerShell entry scripts, 30 modules, 30 Pester test suites and 21 source audit modules. The following reports exist in the repository; numbers are synthetic observations, not unique people or incidents.

| Source | Observations | Checked-in deliverables |
| --- | ---: | --- |
| access-review | 30 | [JSON](../ad-identity-governance/evidence/access-review/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/access-review/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/access-review/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/access-review/demo/report.pt-BR.html) |
| adminsdholder-audit | 17 | [JSON](../ad-identity-governance/evidence/adminsdholder/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/adminsdholder/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/adminsdholder/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/adminsdholder/demo/report.pt-BR.html) |
| computer-compliance | 128 | [JSON](../ad-identity-governance/evidence/computer-compliance/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/computer-compliance/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/computer-compliance/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/computer-compliance/demo/report.pt-BR.html) |
| cross-department | 26 | [JSON](../ad-identity-governance/evidence/cross-department/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/cross-department/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/cross-department/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/cross-department/demo/report.pt-BR.html) |
| dc-health | 164 | [JSON](../ad-identity-governance/evidence/dc-health/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/dc-health/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/dc-health/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/dc-health/demo/report.pt-BR.html) |
| delegation-audit | 25 | [JSON](../ad-identity-governance/evidence/delegation/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/delegation/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/delegation/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/delegation/demo/report.pt-BR.html) |
| disabled-account-access | 26 | [JSON](../ad-identity-governance/evidence/disabled-access/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/disabled-access/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/disabled-access/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/disabled-access/demo/report.pt-BR.html) |
| empty-groups | 30 | [JSON](../ad-identity-governance/evidence/empty-groups/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/empty-groups/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/empty-groups/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/empty-groups/demo/report.pt-BR.html) |
| gpo-audit | 138 | [JSON](../ad-identity-governance/evidence/gpo-audit/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/gpo-audit/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/gpo-audit/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/gpo-audit/demo/report.pt-BR.html) |
| group-ownership | 28 | [JSON](../ad-identity-governance/evidence/group-ownership/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/group-ownership/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/group-ownership/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/group-ownership/demo/report.pt-BR.html) |
| inactive-accounts | 22 | [JSON](../ad-identity-governance/evidence/inactive/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/inactive/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/inactive/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/inactive/demo/report.pt-BR.html) |
| identity-lifecycle | 36 | [JSON](../ad-identity-governance/evidence/lifecycle/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/lifecycle/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/lifecycle/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/lifecycle/demo/report.pt-BR.html) |
| nested-group-audit | 15 | [JSON](../ad-identity-governance/evidence/nested/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/nested/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/nested/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/nested/demo/report.pt-BR.html) |
| ntfs-audit | 58 | [JSON](../ad-identity-governance/evidence/ntfs/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/ntfs/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/ntfs/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/ntfs/demo/report.pt-BR.html) |
| orphan-accounts | 28 | [JSON](../ad-identity-governance/evidence/orphan/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/orphan/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/orphan/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/orphan/demo/report.pt-BR.html) |
| ou-compliance | 41 | [JSON](../ad-identity-governance/evidence/ou-compliance/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/ou-compliance/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/ou-compliance/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/ou-compliance/demo/report.pt-BR.html) |
| password-compliance | 176 | [JSON](../ad-identity-governance/evidence/password-compliance/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/password-compliance/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/password-compliance/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/password-compliance/demo/report.pt-BR.html) |
| privileged-account-audit | 12 | [JSON](../ad-identity-governance/evidence/privilege/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/privilege/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/privilege/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/privilege/demo/report.pt-BR.html) |
| service-account | 32 | [JSON](../ad-identity-governance/evidence/service-accounts/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/service-accounts/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/service-accounts/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/service-accounts/demo/report.pt-BR.html) |
| share-permissions | 95 | [JSON](../ad-identity-governance/evidence/share-permissions/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/share-permissions/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/share-permissions/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/share-permissions/demo/report.pt-BR.html) |
| sod | 31 | [JSON](../ad-identity-governance/evidence/sod/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/sod/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/sod/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/sod/demo/report.pt-BR.html) |
| Total | 1,158 | 493 Pass, 302 Fail, 295 Unknown, 68 NotApplicable |

| Derived capability | Entry script | Checked-in sample/evidence |
| --- | --- | --- |
| Risk scoring | [Get-ADRiskScore.ps1](../ad-identity-governance/Get-ADRiskScore.ps1) | [Sample or evidence](../ad-identity-governance/evidence/risk-score/summary.json) |
| Compliance mapping | [Get-ADComplianceMapping.ps1](../ad-identity-governance/Get-ADComplianceMapping.ps1) | [Sample or evidence](../ad-identity-governance/evidence/compliance-mapping/summary.json) |
| Remediation proposals | [Get-ADRemediationPlan.ps1](../ad-identity-governance/Get-ADRemediationPlan.ps1) | [Sample or evidence](../ad-identity-governance/evidence/remediation-plan/reference-summary.json) |
| Executive reporting | [Get-ADExecutiveReport.ps1](../ad-identity-governance/Get-ADExecutiveReport.ps1) | [Sample or evidence](../ad-identity-governance/evidence/executive-report/demo/executive.en.html) |
| Governance dashboard | [Get-ADGovernanceDashboard.ps1](../ad-identity-governance/Get-ADGovernanceDashboard.ps1) | [Sample or evidence](../ad-identity-governance/evidence/governance-dashboard/demo/dashboard.en.html) |
| Snapshot comparison | [Compare-ADAuditSnapshots.ps1](../ad-identity-governance/Compare-ADAuditSnapshots.ps1) | [Sample or evidence](../ad-identity-governance/evidence/snapshot-comparison/summary.json) |
| Evidence archive | [Export-ADAuditEvidence.ps1](../ad-identity-governance/Export-ADAuditEvidence.ps1) | [Sample or evidence](../ad-identity-governance/evidence/evidence-export/full-manifest.json) |
| Fixture audit orchestration | [Invoke-ADGovernanceAudit.ps1](../ad-identity-governance/Invoke-ADGovernanceAudit.ps1) | [Sample or evidence](../ad-identity-governance/evidence/orchestrator/summary.json) |

The 21 evidence/marker pairs, module fingerprints and derived aggregates were independently reconciled. The full and partial archive manifests matched 43 and 3 source payloads, respectively. The independent Python remediation reference passed 10/10 tests; these are not PowerShell execution tests. The recorded orchestrator regression reports 1,988/1,988 Pester tests across 30 suites, but PowerShell/Pester was unavailable for a fresh native run. The earlier records are evidence of synthetic executions, not new test outcomes. Full generated orchestration output and the ZIP archive are not checked-in artifacts; the summary, manifest and logs are. Human treatment approval, live AD validation and production operation are not established.

## Portfolio presentation assets

- [Bilingual website preview](../website/index.html) and [reproduction instructions](../website/README.md).
- [Presentation evidence](../presentation/README.md) and [project evidence index](../career/README.md).
- [Risk dashboard EN](../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.html) and [PT-BR](../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.pt-BR.html).

## Historical verification on 2026-12-31

| Check | Result |
| --- | --- |
| Primary snapshot | 562/562 files matched their Git blob SHA and byte length, before and after validation |
| Portfolio evidence index | 7/7 referenced evidence SHA-256 hashes matched |
| Artifact formats | 94 JSON, 52 CSV, 53 HTML parsed without error (structural check only) |
| Markdown relative links | 431 checked, zero missing |
| Website and evidence index GitHub links | 37 checked, zero missing; 35 pinned file hashes match current source versions |
| Offline JavaScript | Website 13/13; EN and PT-BR risk-dashboard filter checks passed |
| Visual browser testing (historical snapshot) | Not rerun at that time; Chromium executable unavailable |

See [public-edition verification](public-release/README.md) for subsequent successful native Chromium and Pester execution.

Historical validations preserved source artifacts. This public edition has redacted internal log prefixes and updated navigation; original evidence is retained separately. Report files are HTML/CSV/JSON or Markdown as listed; full ZIP outputs and reports generated only at runtime are not represented as checked-in deliverables.
