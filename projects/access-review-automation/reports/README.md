**English** | [Português (Brasil)](README.pt-BR.md)

# Review evidence

The checked-in sample artifacts are generated offline from the IAM Governance Framework test data and simulated decisions. They are a demonstration of process traceability, not live access data or remediation evidence.

* review_queue.csv: one row per active assignment, expected reviewer, priority, due date and risk flags.
* action_register.csv: consolidated decisions and synthetic verification status for every in-scope grant.
* open_actions.csv: only pending reviews, investigations and unverified revocations.
* summary.json: reproducible metrics, including decision coverage and simulated revocation verification rate. Decision coverage includes investigation and revocation decisions; it is not closure coverage.

The snapshot hash is an integrity binding, not a digital signature or immutable audit log. Simulated evidence references require an operator and distinct verifier; the system cannot establish their real identity or prove revocation.

## Executed checks

Actual local executions completed successfully: queue generation; evaluation against the simulated decisions and closures; a second run compared byte-for-byte against the first; and 16 unit tests (zero failures). The fixed fictional evaluation date is a simulation parameter, not a real completion date.

Result: 15 review tasks (9 flagged assignments from 8 findings); 5 retain, 5 revoke, 4 investigate, 1 pending. Decision coverage is 14/15 = 93.33%; 3/5 simulated removal records passed verification checks (60%); 2 revocations remain pending. Seven open actions remain (4 investigations, 2 revocations, 1 review). The cycle is not complete.
