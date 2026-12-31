**English** | [Português (Brasil)](access-review.pt-BR.md)

# Access certification and exception playbook

## Certification procedure

1. IAM Operations exports dated identity, role and assignment inventories and reconciles record counts and ownership. Missing identities or role metadata are escalated; do not silently exclude them.
2. Security Governance applies role eligibility, employment status, expiry, SoD checks and prior review age. Flag exceptions and high-risk access before distributing review tasks.
3. Line managers confirm business need and application owners decide retain, revoke or investigate. A different authorized reviewer certifies any self-owned entitlement. For privileged/SoD access, Security Governance reviews the decision and compensating controls.
4. Reviewers have 10 business days to respond. Overdue decisions escalate to the owner and governance; no response is not approval.
5. IAM Operations implements revocations within the applicable lifecycle deadline or approved remediation due date. Confirm actual removal in authoritative access listings.
6. Security Governance reconciles decisions with completed actions, tracks unresolved findings, and records closure. Revoked access is not counted as remediated until verified.

Cadence: privileged 30 days, high risk 90 days, medium/low 180 days, unless the role catalog imposes a shorter interval. Event-driven reviews are triggered by transfers, terminations, role changes or incidents. The catalog interval is expressed in elapsed calendar days; due on the exact boundary, overdue the following day.

## Reviewer record template

| Field | Required value |
| --- | --- |
| Review ID / cycle | Unique ID and snapshot date |
| Identity and role | Stable identifiers and application |
| Reviewer | Named accountable reviewer, role and independence check |
| Decision | Retain / revoke / investigate |
| Rationale | Evidence of business need or risk |
| Due date | Remediation target |
| Closure | Grant/revoke evidence, timestamp, closure verifier |

## Exceptions

Record exception ID, assignment(s), conflict/control, risk description, business justification, compensating control, risk owner, approval date and expiry. The policy requires a second independent approver for high-risk exceptions and a maximum of 90 days; renewal requires fresh justification. No active exceptions are present in the sample. An expired or missing approval is not a waiver.

## Prioritization

| Priority | Example | Proposed response |
| --- | --- | --- |
| Critical | Active access for a terminated identity or expired elevated grant | Escalate immediately; verify revocation |
| High | SoD conflict, ineligible role, orphan assignment | Investigate promptly; target 2 business days for correction or approved treatment |
| Medium | Overdue recertification | Obtain decision or escalate; target 10 business days |

Each finding is an observation, not proof of an actual incident. Prioritize based on business criticality and corroborating evidence. Count unique affected identities separately from findings because one assignment can have several deviations.
