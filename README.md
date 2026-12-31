**English** | [Português (Brasil)](README.pt-BR.md)

# International Cybersecurity & Governance Portfolio

**Germano Pedrotti | Information Security Governance, IAM & GRC**

I work in information security governance, with experience in identity and access management (IAM), cybersecurity and IT infrastructure. My background in Information Security, Law and IT Governance helps me connect technical controls with business risk, accountability and compliance. This portfolio demonstrates governance, risk and compliance (GRC) and identity governance and administration (IGA) through independent, reproducible projects.

**Scope:** fictional organizations and records. The results below are synthetic only; they are not employer environments, real incidents, certification or legal compliance.

[GitHub Pages (live portfolio)](https://gedrotti.github.io/cybersecurity-governance-portfolio-public/) | [Bilingual website (offline HTML)](website/index.html) | [Full deliverables inventory](docs/deliverables-inventory.md) | [Case studies and charts](docs/case-studies/README.md) | [Interview briefing](presentation/README.md)

## Explore by area of interest

| Area | Evidence to review |
| --- | --- |
| Information security governance / GRC | [ISO 27001 assessment](projects/iso27001-gap-assessment/README.md) and [risk dashboard](projects/cybersecurity-risk-dashboard/README.md) |
| IAM / IGA | [Role and lifecycle governance](projects/iam-governance-framework/README.md), [access reviews](projects/access-review-automation/README.md) and [Active Directory (AD) toolkit](ad-identity-governance/README.md) |
| Third-party risk / assurance | [Supplier assurance and treatment decisions](projects/third-party-risk-assessment/README.md) |
| ICT risk / operational resilience | [DORA readiness](projects/dora-compliance-framework/README.md) and [NIS2 readiness](projects/nis2-compliance-assessment/README.md) |

## Start with the results

### AD Identity & Access Governance Toolkit

PowerShell toolkit for identity and access governance, audit evidence, risk ranking and executive reporting. In the validated synthetic scenario: **21 audit sources, 1,158 observations and 597 treatment proposals**. Observations are not unique people or incidents.

| Deliverable | Access |
| --- | --- |
| Executive report | [EN](ad-identity-governance/evidence/executive-report/demo/executive.en.html) · [PT-BR](ad-identity-governance/evidence/executive-report/demo/executive.pt-BR.html) (HTML) |
| Governance dashboard | [EN](ad-identity-governance/evidence/governance-dashboard/demo/dashboard.en.html) · [PT-BR](ad-identity-governance/evidence/governance-dashboard/demo/dashboard.pt-BR.html) (HTML) |
| Orchestration summary | [JSON](ad-identity-governance/evidence/orchestrator/summary.json) |
| Technical documentation | [Toolkit](ad-identity-governance/README.md) · [Recorded test evidence](ad-identity-governance/evidence/orchestrator/validation.txt) |

**HTML files:** use GitHub’s Download raw file action and open the file in a local browser. GitHub displays the source, not the interactive dashboard.

### Seven governance case studies

| Project | Synthetic result | Deliverables |
| --- | --- | --- |
| [IAM Governance Framework](projects/iam-governance-framework/README.md) | 10 roles; 8 findings | [Validation results (JSON)](projects/iam-governance-framework/reports/validation.json) · [Evidence register](projects/iam-governance-framework/reports/evidence-register.md) |
| [Access Review Automation](projects/access-review-automation/README.md) | 15 active assignments; 5 revocation decisions | [Review results (JSON)](projects/access-review-automation/reports/sample/summary.json) · [Review queue (CSV)](projects/access-review-automation/reports/sample/review_queue.csv) |
| [ISO 27001 Gap Assessment](projects/iso27001-gap-assessment/README.md) | 20 selected checks; 15 remediation gaps | [Gap assessment (JSON)](projects/iso27001-gap-assessment/reports/sample/summary.json) · [Remediation plan (CSV)](projects/iso27001-gap-assessment/reports/sample/remediation.csv) |
| [Cybersecurity Risk Dashboard](projects/cybersecurity-risk-dashboard/README.md) | 17 risk hypotheses; 11 high or critical | [Risk dashboard (HTML, EN)](projects/cybersecurity-risk-dashboard/reports/sample/dashboard.html) · [Risk dashboard (HTML, PT-BR)](projects/cybersecurity-risk-dashboard/reports/sample/dashboard.pt-BR.html) |
| [Third-Party Risk Assessment](projects/third-party-risk-assessment/README.md) | 6 suppliers; 3 blocked gates | [Supplier assessment (JSON)](projects/third-party-risk-assessment/reports/sample/summary.json) · [Treatment actions (CSV)](projects/third-party-risk-assessment/reports/sample/treatment_actions.csv) |
| [NIS2 Readiness Assessment](projects/nis2-compliance-assessment/README.md) | 15 selected checks; 13 open actions | [Readiness results (JSON)](projects/nis2-compliance-assessment/reports/sample/summary.json) · [Readiness matrix (CSV)](projects/nis2-compliance-assessment/reports/sample/readiness_matrix.csv) |
| [DORA Readiness Framework](projects/dora-compliance-framework/README.md) | 16 selected checks; 15 open actions | [Readiness results (JSON)](projects/dora-compliance-framework/reports/sample/summary.json) · [Remediation plan (CSV)](projects/dora-compliance-framework/reports/sample/remediation.csv) |

## Reproduce and verify

Each project README contains execution and test instructions. The [deliverables validation](docs/deliverables-inventory.md) recorded 118 Python tests, 13 website JavaScript checks and 10 tests of the independent AD Python reference. In the [public-edition GitHub Actions run](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53010998129) on 2026-12-31, **1,988 native Pester tests passed (zero failures), 90 PowerShell files passed parsing, 189 portable checks passed and 19 native Chromium checks passed**. Pester ran on a hosted Linux runner with an isolated network namespace. No real AD was accessed.

[Evidence index](career/README.md) · [Integrity manifest](docs/deliverables-manifest.json) · [Technical documentation](docs/README.md) · [Roadmap](ROADMAP.md) · [Contribution guide](CONTRIBUTING.md)

## Demonstrated capabilities

| Domain | Focus |
| --- | --- |
| IAM and IGA | Role-based access control (RBAC), least privilege, segregation of duties (SoD), lifecycle and access reviews |
| GRC | Risk assessment, evidence, remediation and executive reporting |
| Automation | Python and PowerShell, auditable outputs |
| Frameworks | ISO/IEC 27001, NIS2, DORA, NIST-aligned practices |

The two language versions share the same canonical technical data and artifacts. Educational assessments do not demonstrate operating effectiveness, certification or legal compliance.

[Public-edition verification](docs/public-release/README.md)

## License

Original code, documentation and synthetic examples are available under the [MIT License](LICENSE). See [scope and third-party notices](THIRD_PARTY_NOTICES.md).
