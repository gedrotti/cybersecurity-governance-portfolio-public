**English** | [Português (Brasil)](README.pt-BR.md)

# Case studies and visual results

Eight independent security governance demonstrations based solely on fictional records. Charts are derived visualizations of versioned JSON, not screenshots of live systems or new project executions. Each case documents its problem, approach, result and limitation.

[Source and hash manifest](visual-manifest.json) · [Reproducible chart generator](build_visuals.py)

## IAM Governance Framework

**Problem:** How can a fictional industrial group assign access consistently without compromising least privilege?

**Approach:** Designed roles, lifecycle rules and segregation-of-duties constraints; the validator checks assignments against identity status, eligibility, expiry and review dates.

**Synthetic result:** 10 roles and 8 findings (2 critical, 5 high, 1 medium). The findings support prioritizing access review.

![10 roles and 8 findings (2 critical, 5 high, 1 medium). The findings support prioritizing access review.](visuals/iam.svg)

**Limitation:** The catalogue and records are illustrative. Findings do not demonstrate live access removal or control effectiveness.

[Technical documentation](../../projects/iam-governance-framework/README.md) · [Data source](../../projects/iam-governance-framework/reports/validation.json) · [Deliverable](../../projects/iam-governance-framework/reports/evidence-register.md)

## Access Review Automation

**Problem:** How can a reviewer evidence decisions and distinguish a revocation request from verified closure?

**Approach:** Build a review queue from synthetic assignments; record decisions against a snapshot and reconcile simulated removal evidence.

**Synthetic result:** 15 assignments: 5 retain, 5 revoke, 4 investigate and 1 pending. Three simulated removals are verified; two revocations remain pending.

![15 assignments: 5 retain, 5 revoke, 4 investigate and 1 pending. Three simulated removals are verified; two revocations remain pending.](visuals/access-review.svg)

**Limitation:** The review cycle is incomplete. All evidence is simulated; no directory changes were made.

[Technical documentation](../../projects/access-review-automation/README.md) · [Data source](../../projects/access-review-automation/reports/sample/summary.json) · [Deliverable](../../projects/access-review-automation/reports/sample/review_queue.csv)

## ISO 27001 Gap Assessment

**Problem:** How can a fictional ISMS prioritize remediation when evidence is incomplete?

**Approach:** Define a scoped set of selected thematic checks, distinguish excluded and unknown items, score assessed items and create an action plan.

**Synthetic result:** 20 checks: 17 assessed, 2 unknown and 1 excluded; 15 remediation gaps and 2 evidence requests.

![20 checks: 17 assessed, 2 unknown and 1 excluded; 15 remediation gaps and 2 evidence requests.](visuals/iso27001.svg)

**Limitation:** Selected scope is not a full certification audit or an assertion of conformity with ISO/IEC 27001.

[Technical documentation](../../projects/iso27001-gap-assessment/README.md) · [Data source](../../projects/iso27001-gap-assessment/reports/sample/summary.json) · [Deliverable](../../projects/iso27001-gap-assessment/reports/sample/remediation.csv)

## Cybersecurity Risk Dashboard

**Problem:** How can decision makers understand the priorities and unresolved exposures in a synthetic risk register?

**Approach:** Apply documented scoring thresholds and turn the register into a filterable offline dashboard with treatment actions.

**Synthetic result:** 17 risk hypotheses: 3 critical, 8 high, 5 medium and 1 low. All remain open; no residual risk has been assessed.

![17 risk hypotheses: 3 critical, 8 high, 5 medium and 1 low. All remain open; no residual risk has been assessed.](visuals/risk-dashboard.svg)

**Limitation:** Priority counts are illustrative, not operational risk acceptance or measured exposure.

[Technical documentation](../../projects/cybersecurity-risk-dashboard/README.md) · [Data source](../../projects/cybersecurity-risk-dashboard/reports/sample/summary.json) · [Deliverable](../../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.html)

## Third-Party Risk Assessment

**Problem:** How can supplier onboarding decisions account for missing security evidence and mandatory gates?

**Approach:** Tier fictional suppliers, evaluate due diligence, apply evidence gates and produce treatment recommendations.

**Synthetic result:** Six suppliers: 2 conditional review, 3 hold/escalate and 1 eligible for approval review. No supplier was approved.

![Six suppliers: 2 conditional review, 3 hold/escalate and 1 eligible for approval review. No supplier was approved.](visuals/third-party.svg)

**Limitation:** Recommendations are not purchasing decisions, real supplier approvals or external assurance.

[Technical documentation](../../projects/third-party-risk-assessment/README.md) · [Data source](../../projects/third-party-risk-assessment/reports/sample/summary.json) · [Deliverable](../../projects/third-party-risk-assessment/reports/sample/treatment_actions.csv)

## NIS2 Readiness Assessment

**Problem:** How can a fictional entity map selected cybersecurity obligations and identify evidence and notification readiness gaps?

**Approach:** Map selected directive-level checks, classify support, and simulate incident timelines and open remediation actions.

**Synthetic result:** 15 checks: 2 supported, 8 partial, 3 gaps and 2 unknown; 13 open actions and 3 incident scenarios.

![15 checks: 2 supported, 8 partial, 3 gaps and 2 unknown; 13 open actions and 3 incident scenarios.](visuals/nis2.svg)

**Limitation:** National applicability is unverified; no actual notification was sent and legal compliance is not claimed.

[Technical documentation](../../projects/nis2-compliance-assessment/README.md) · [Data source](../../projects/nis2-compliance-assessment/reports/sample/summary.json) · [Deliverable](../../projects/nis2-compliance-assessment/reports/sample/readiness_matrix.csv)

## DORA Readiness Framework

**Problem:** How can a fictional financial entity prioritize selected ICT resilience obligations and provider dependencies?

**Approach:** Assess selected checks, ICT contracts, concentration risks and planned resilience scenarios; maintain a treatment register.

**Synthetic result:** 16 checks: 1 supported, 9 partial, 3 gaps and 3 unknown; 15 open actions and 4 planned resilience tests.

![16 checks: 1 supported, 9 partial, 3 gaps and 3 unknown; 15 open actions and 4 planned resilience tests.](visuals/dora.svg)

**Limitation:** Zero resilience tests were executed in this sample; the official register was not validated and no legal compliance is claimed.

[Technical documentation](../../projects/dora-compliance-framework/README.md) · [Data source](../../projects/dora-compliance-framework/reports/sample/summary.json) · [Deliverable](../../projects/dora-compliance-framework/reports/sample/remediation.csv)

## AD Identity & Access Governance Toolkit

**Problem:** How can security governance consolidate many directory audit sources into accountable executive reporting?

**Approach:** Use PowerShell audit modules and synthetic evidence to reconcile source coverage, classify risks, propose remediation and produce executive reports and manifests.

**Synthetic result:** 21 sources, 1,158 observations (493 pass, 302 fail, 295 unknown, 68 not applicable) and 597 treatment proposals.

![21 sources, 1,158 observations (493 pass, 302 fail, 295 unknown, 68 not applicable) and 597 treatment proposals.](visuals/ad-toolkit.svg)

**Limitation:** Observations are not unique people or incidents. No real AD access; native Pester results are verified in the public-edition workflow.

[Technical documentation](../../ad-identity-governance/README.md) · [Data source](../../ad-identity-governance/evidence/orchestrator/summary.json) · [Deliverable](../../ad-identity-governance/evidence/executive-report/demo/executive.en.html)

## Reproduce the visualizations

With Python and Matplotlib installed, run from the repository root:

```sh
python docs/case-studies/build_visuals.py
python docs/case-studies/check_visuals.py
```

The manifest records counts, JSON selectors, sources and SHA-256. For HTML dashboards, download and open locally in a browser.
