**English** | [Português (Brasil)](methodology.pt-BR.md)

# Supplier assurance methodology

## Tiering and evidence

Critical: service essential to operations or privileged access. High: personal data processed, but neither critical condition applies. Standard: neither condition applies and no personal-data exposure is assumed. These are scenario assumptions, not formal regulatory criticality classifications. Procurement owns intake, business owner validates service dependency, security reviews technical evidence, privacy/legal evaluates legal roles and contract applicability, risk owner approves or rejects after review.

Ten original questions cover governance, IAM, incidents, continuity, vulnerabilities, privacy, contract, sub-suppliers, exit and assurance. Question applicability is computed from supplier flags; unknown is never N/A. Pass = 1, Partial = 0.5, Fail = 0. Unknown is unscored; N/A excluded. Weights 1–3 reflect illustrative emphasis. Weighted evidence coverage = assessed applicable weight / applicable weight × 100; assessed control score = points earned / assessed weight × 100. No score when no assessed evidence. These are assurance indicators, not residual risk estimates.

## Decision logic (ordered)

1. Hold/escalate if any applicable gate is not Pass, weighted coverage is below 80%, score absent or below 70%. Gates: privileged MFA/role restriction, critical recovery objective/restore test, assumed processor agreement, critical-tier incident escalation.
2. Conditional review if coverage <100% or assessed score <100% and no hold criterion applies. Review outstanding actions and risk acceptance authority before onboarding.
3. Eligible for approval review only with complete coverage and full assessed control score. This does not authorize contracting, connection, data processing or supplier approval.

Evaluate unrounded values for decisions. Unknown and failed gates are separate from scored gaps; all non-Pass responses generate an action with owner and evidence closure criterion. Proposed review intervals: Critical every 90 days, High every 180 days, Standard every 365 days, plus event-driven reassessment after material service, incident, subcontractor or data changes. No scheduling is configured.

## Source and related projects

Parent R-G15 is an unvalidated supply-chain hypothesis from Cybersecurity Risk Dashboard. No update to its status is made. The NIS2 and DORA projects can reuse supplier evidence, but must separately determine legal scope and applicability.

References: [NIST SP 800-161 Rev. 1 Update 1](https://csrc.nist.gov/pubs/sp/800/161/r1/upd1/final) for supply-chain risk management; [NIST SP 1326](https://csrc.nist.gov/pubs/sp/1326/final) for due diligence. Thresholds, weights, questionnaire and tier labels are original project choices rather than mandated scoring.
