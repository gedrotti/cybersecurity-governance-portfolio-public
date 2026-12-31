**English** | [Português (Brasil)](README.pt-BR.md)

# Decision and closure data

These files contain simulated reviewer judgments and evidence labels only. They are NOT actual review approvals or verified removal of real permissions.

The queue is generated from the sibling IAM Governance Framework inventory: 15 active records, including the orphan, and one revoked record excluded. IAM Governance Framework has 8 source findings; cross-role SoD findings map onto both affected grants, so the number of flagged grants differs from the number of findings.

Decision fields: snapshot ID (exact queue digest), assignment ID, expected reviewer code, decision (RETAIN / REVOKE / INVESTIGATE), ISO date, manager confirmation (yes for retention), rationale. Leave unreviewed template decisions blank or omit them; they remain pending. The owner mappings are synthetic labels declared in code.

Closure fields: matching snapshot and assignment, operator and separate verifier identifiers, simulated completion and verification dates (ordered after decision), synthetic evidence reference starting SYNTHETIC-. Only existing REVOKE decisions qualify. An evidence label is not a production audit record.

Sample decisions use a fictional evaluation date of 2027-01-05, not a claim of an event occurring in real time. The snapshot ID changes if inputs or implementation change; regenerate a queue and request new decisions rather than reusing stale records.
