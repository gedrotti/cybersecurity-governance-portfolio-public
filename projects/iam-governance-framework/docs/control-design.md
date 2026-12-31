**English** | [Português (Brasil)](control-design.pt-BR.md)

# IAM operating and control design

## Control objectives

| ID | Objective | Owner | Design and target |
| --- | --- | --- | --- |
| IAM-01 | Unique, accountable workforce identities | HR / IAM Ops | One workforce identifier per person; active employment status before provisioning |
| IAM-02 | Least privilege and RBAC | Application owner | Request a catalog role, validate allowed department and worker type, record approval before grant |
| IAM-03 | Timely lifecycle changes | IAM Ops | New access by approved start date only; routine mover corrections within 2 business days; disable terminated accounts within 4 hours of effective termination; planned departures at effective time |
| IAM-04 | Segregation of duties | Security Governance | Check catalog conflicts across all systems before grant and during reviews; block unless a documented, time-bound exception is approved |
| IAM-05 | Access recertification | Application owner | Review each assignment according to catalog interval; remove unjustified access; retain signed decision and completion evidence |
| IAM-06 | Privileged access | Security Governance | Named elevated account, MFA, time-limited activation and logging; restrict standing access; review privileged assignments every 30 days |
| IAM-07 | Exception accountability | Risk owner | Record justification, compensating controls, named approver, expiry and renewal decision; expired exceptions do not authorize access |
| IAM-08 | Evidence and monitoring | Security Governance | Record event and decision timestamps, approver, assignment, evidence reference and closure; internal audit independently samples |

All deadlines are proposed fictional corporate targets, not legal or standards requirements. Four hours means elapsed time; business days use the responsible business unit calendar. An urgent termination is escalated immediately.

## RACI

R = responsible, A = accountable, C = consulted, I = informed. One accountable role per activity.

| Activity | HR | Manager | App owner | IAM Ops | Security Governance | Internal Audit |
| --- | --- | --- | --- | --- | --- | --- |
| Confirm workforce event | A/R | C | I | I | I | I |
| Define role catalog | I | C | A/R | C | C | I |
| Approve business need | I | A/R | C | I | I | I |
| Approve sensitive entitlement | I | C | A/R | I | C | I |
| Provision / revoke | I | I | C | A/R | C | I |
| Approve SoD exception | I | C | R | I | A | I |
| Certify application access | I | R | A | C | C | I |
| Monitor controls | I | I | C | R | A | C |
| Independently sample evidence | I | I | I | C | C | A/R |

## Lifecycle

| Event | Entry checks | Actions | Evidence / closure |
| --- | --- | --- | --- |
| Joiner | HR record, start/end dates, manager, department and worker type verified | Manager requests roles; app owner approves sensitive access; IAM checks eligibility and SoD, provisions on/after start; enable required MFA | HR event ID, request/approval, grant timestamp, control confirmation |
| Mover | Confirm effective date and new responsibilities | Compare old and new roles; revoke obsolete privileges before incompatible new grants; recertify retained roles; time-limited overlap only via exception | Role delta, approvals, before/after export, revocation evidence and exception expiry |
| Leaver | HR termination notice or validated escalation | Disable directory and sessions, revoke application roles and tokens, transfer business ownership, verify downstream completion; contractors also expire at contract end | Effective date, disable timestamp, downstream evidence, outstanding escalations |
| Rehire | Fresh authoritative HR event, identity linkage review | Restore only justified access through joiner controls; never restore historic grants automatically | New approvals and verification |

## Role engineering

Define entitlements at the application capability level. Use an approved birthright role (DIR-BASE) for active employees and contractors and explicitly request task-specific roles. Verify department/worker eligibility, owner, risk tier, review interval and time limit where applicable. Do not use broad administrative grants to resolve an operational issue. A role change requires impact and SoD analysis, review of affected identities, and evidence of app-owner approval.

For privileged access, use a separate named elevated identity and an approved time-bound mechanism where available. The sample DIR-PRIV-ADMIN role represents an administrative eligibility/assignment record, not a validated activation or a real privileged session. Actual activation logging and MFA must be independently evidenced.
