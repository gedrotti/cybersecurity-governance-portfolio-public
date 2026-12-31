**English** | [Português (Brasil)](README.pt-BR.md)

# International cybersecurity and governance portfolio — interview briefing

Germano Pedrotti | Information Security Governance, IAM & GRC

## Professional introduction (60–90 seconds)

I am an information security governance professional in Brazil, with experience in identity and access management, cybersecurity and IT infrastructure. My background combines Information Security, Law and postgraduate studies in IT Governance. That combination helps me connect technical control design with business risk, accountability and compliance.

To demonstrate how I approach these problems, my portfolio contains seven governance case studies and an Active Directory (AD) identity governance toolkit using fictional organizations and synthetic data. It covers IAM governance, access reviews, ISO 27001 readiness, risk reporting, supplier assurance, NIS2 and DORA. The projects include reproducible sample outputs, control ownership, treatment decisions and documented limitations. The seven Python suites were rerun successfully (118 tests) at the verified source snapshot. The AD toolkit reconciles 21 audit sources, 1,158 observations and 597 treatment proposals in its synthetic evidence.

I am seeking international opportunities where I can contribute to security governance, identity security and risk management while working with technical and business stakeholders.

## Presentation sequence (approximately 7 minutes)

| Topic | Evidence to show | What to say |
| --- | --- | --- |
| Profile and approach | Three disciplines: technology, governance and law | I translate technical and regulatory questions into controls, evidence and accountable decisions. |
| Identity governance | IAM catalog and SoD findings; access review queue | I model eligibility, lifecycle and conflicts; decisions and closure are separate. |
| ISMS and risk | ISO sample matrix and risk dashboard | I keep evidence coverage distinct from assessed maturity; hypothesis priority is not approved residual risk. |
| Third parties | Vendor tiers and mandatory gates | Even a high overall score cannot compensate for a mandatory failed or unknown gate. |
| European readiness | NIS2 and DORA cases | I document applicability assumptions and escalation, not a formal compliance conclusion. |
| AD governance toolkit | Executive report and dashboard; 21 synthetic sources | I explain evidence coverage, risk and treatment priorities without making claims about live AD. |
| Quality and next steps | 118 Python tests, bilingual site, documented limitations | Offline tests verify fixture behavior, not operating effectiveness. The portfolio browser checks passed; this does not certify accessibility or operational effectiveness. |
| Career fit | Governance, IAM/IGA, GRC, risk and assurance | I aim to apply this disciplined approach to authorized real environments. |

## Evidence snapshot

| Case | Result on synthetic inputs | Technical validation |
| --- | --- | ---: |
| [IAM framework](../projects/iam-governance-framework/README.md) | 15 active grants; 8 observations across 7 identity IDs | 8 tests |
| [Access reviews](../projects/access-review-automation/README.md) | 14/15 decisions (93.33%); 3/5 simulated revocations verified (60%); 7 open actions | 16 tests |
| [ISO 27001](../projects/iso27001-gap-assessment/README.md) | 20 selected checks, 19 applicable; 89.47% evidence coverage; 50.98% sample maturity | 14 tests |
| [Risk dashboard](../projects/cybersecurity-risk-dashboard/README.md) | 17 unvalidated hypotheses; 11 high/critical; zero approved residual risks | 16 tests |
| [Third-party risk](../projects/third-party-risk-assessment/README.md) | 6 suppliers; 3 hold/escalate, 2 conditional, 1 eligible for approval review; none approved | 19 tests |
| [NIS2](../projects/nis2-compliance-assessment/README.md) | 15 selected checks; 86.67% coverage; 46.15% sample readiness; no actual notifications | 21 tests |
| [DORA](../projects/dora-compliance-framework/README.md) | 16 checks; 81.25% coverage; 42.31% sample readiness; 4 planned/0 executed resilience tests | 24 tests |
| [AD toolkit](../ad-identity-governance/evidence/orchestrator/summary.json) | 21 synthetic sources; 1,158 observations; 597 proposals | 1,988 native Pester tests passed; [release evidence](../docs/public-release/README.md) |
| Python total | 7 governance cases (not independent risk populations) | 118 tests |

The ISO, NIS2 and DORA scores are distinct educational measures, not directly comparable legal compliance ratings. Findings and actions across projects must not be added as enterprise-level results. No real access was revoked, supplier approved, incident reported or resilience exercise completed.

## Interview scenarios (synthetic portfolio examples)

**Tell me about an access review.** Situation: a fictional workforce includes cross-role conflicts, ineligible roles and expired privileges. Task: design accountable entitlement certification. Action: I bound reviews to a fixed snapshot, checked SoD and eligibility, required explicit reviewer decisions and independent simulated closure evidence. Result: 14 of 15 reviews received decisions, but only 3 of 5 simulated revocations passed verification; seven actions stayed open. I would require authorized IdP evidence and operational testing before deployment.

**How do you prioritize risk?** I define scope, evidence quality, likelihood and impact, record owners, and challenge assumptions. In the fictional ISMS case, 17 of 19 applicable checks were scored, so coverage was 89.47%, separately from maturity of 50.98%. I carried forward 17 draft hypotheses, 11 high or critical, for owner validation. A score does not automatically authorize risk acceptance.

**How do you assess a supplier?** I combine service criticality with evidence coverage, control scoring and mandatory gates. Six fictional suppliers produced three hold/escalate recommendations, two conditional reviews and one eligible for human approval review. None was approved. In a real assessment, I would verify evidence, legal roles and contracts with stakeholders before risk ownership decisions.

**How do you approach NIS2 and DORA?** I identify entity type, jurisdiction, sector-specific rules and applicable obligations before assessing evidence. My exercises use distinct fictional entities and selected criteria. I modeled incident timelines without filing notifications, and a DORA testing plan without operational execution or TLPT designation. I would confirm national law and competent authority with qualified specialists.

**What did automation add?** Python produces deterministic, auditable sample outputs. Fail-closed input validation, reproducible outputs, snapshot binding and test coverage distinguish evidence from assumptions. Portfolio validation reran 118 Python tests across seven projects and offline dashboard filtering; real identity systems, browser visual/accessibility validation and deployment remain outside the confirmed evidence.

**What would you improve next?** Validate in an authorized lab, confirm source completeness and least-privilege permissions, test actual operational effectiveness and accessibility, and record owner approval. The AD/PowerShell toolkit is implemented for synthetic fixtures; I would next validate its behavior in an explicitly authorized lab, not assume production readiness.

## Demonstration and evidence

Use the [case studies and visual results](../docs/case-studies/README.md) and [project evidence index](../career/README.md) to examine reproducible results and their limitations. The [AD executive report](../ad-identity-governance/evidence/executive-report/demo/executive.en.html) and [governance dashboard](../ad-identity-governance/evidence/governance-dashboard/demo/dashboard.en.html) can be downloaded and opened locally. The [bilingual preview](../website/index.html) can be opened locally.

No employer-specific claim, performance savings, formal certification or production deployment is inferred from this portfolio.
