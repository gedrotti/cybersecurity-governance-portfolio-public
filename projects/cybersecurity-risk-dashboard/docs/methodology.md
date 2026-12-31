**English** | [Português (Brasil)](methodology.pt-BR.md)

# Risk assessment and reporting methodology

## Scope and provenance

Inputs: ISO 27001 Gap Assessment `risk_seeds.csv` and `remediation.csv`, joined one-to-one by check ID; duplicate/missing IDs, divergent owners, scores, task status and treatments fail validation. This fictional snapshot contains open actions only. Changes to source status require an intentional model revision; the dashboard must not silently imply closure.

Risk hypotheses express potential weaknesses, not confirmed incidents. Owners and proposed due dates are inherited, not independently approved. The 1–5 likelihood and impact ratings are ordinal assumptions inherited from ISO 27001 Gap Assessment. Multiplication is a transparent prioritization convention, not a probability or financial estimate.

| Score | Priority | Proposed decision |
| --- | --- | --- |
| 20–25 | Critical | Escalate to risk lead; seek urgent owner validation |
| 15–19 | High | Prioritize validation and treatment |
| 8–14 | Medium | Review and schedule by owner |
| 1–7 | Low | Monitor and review proportionately |

The bands are project-defined, not prescribed by NIST or ISO. Likelihood 1 denotes least plausible and 5 highest plausible on this illustrative scale; impact 1 denotes limited business disruption and 5 severe business impact. No measurement or calibrated estimate is asserted.

## KPI/KRI definitions

| Indicator | Calculation | Interpretation |
| --- | --- | --- |
| Open hypotheses | Count of imported open actions | Workload, not verified risk population |
| High/critical concentration | (Critical + High)/all hypotheses × 100 | Proposed KRI; escalate high or critical hypotheses for review |
| Overdue | Open due date strictly before selected date | Proposed KPI; zero is desirable but not proof of effective controls |
| Evidence requests | Count of Collect evidence actions | Uncertainty indicator |
| Residual assessed | 0; not assessed in source | No risk acceptance implied |

Heatmap cell counts are grouped by assumed likelihood/impact. A cell's color is the score band, even if empty. All global metrics remain unchanged under register filters.

## Decision workflow

Governance identifies and records a hypothesis, owner validates its scenario and evidence, risk lead challenges assumptions, authorized management chooses a response (mitigate, avoid, transfer/share or accept), owner implements actions, independent reviewer checks closure evidence and effectiveness, then authorized risk owner assesses and explicitly accepts or escalates residual exposure. This workflow is proposed only. The dashboard does not execute decisions or modify a directory.

References: [NIST SP 800-30 Rev. 1](https://csrc.nist.gov/pubs/sp/800/30/r1/final) contextualizes risk assessment around likelihood and impact; [NIST risk register glossary](https://csrc.nist.gov/glossary/term/risk_register) supports maintaining risk information over time. Project scoring and escalation thresholds are illustrative adaptations rather than compliance claims.
