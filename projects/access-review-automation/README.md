**English** | [Português (Brasil)](README.pt-BR.md)

# Access Review Automation

## Business problem

Aster Vale Industries, the fictional company defined in IAM Governance Framework, needs an auditable review process for application entitlements. A risk finding helps prioritize a review but does not replace a business decision or prove that remediation was completed.

This offline Python 3.10+ tool reuses the IAM Governance Framework synthetic role catalog, identity inventory, grants, SoD rules and validator directly. No production connectors, credentials, employer data, external access changes or dependencies are required.

## Workflow

1. Create a deterministic review queue for every active assignment, including clean assignments; exclude revoked history.
2. Bind the queue to the snapshot date, input bytes, and implementation version using SHA-256. Attribute SoD findings to both conflicting assignments; count findings separately from flagged assignments.
3. Assign each record to a fictional application-owner reviewer. Risk flags are not automatic approvals or revocations. The supplied reviewer registry is illustrative, not an authentication mechanism.
4. Record explicit RETAIN, REVOKE or INVESTIGATE decisions. Retention requires manager confirmation and no unresolved flags; exceptions are out of scope and cannot bypass this gate.
5. Require the correct reviewer, independent from the subject, decision date, rationale and matching snapshot. Unanswered tasks remain PENDING.
6. Track revocation instructions separately from simulated completion evidence. A different verifier must attest removal after the decision. No system action occurs.
7. Export queue, decision status, action register and KPI summary. All output is local and synthetic.

## Run the demonstration

From this project directory (IAM Governance Framework must exist alongside it):

```sh
python3 src/review.py queue --out work-queue
python3 src/review.py evaluate --decisions data/sample_decisions.csv --closures data/sample_closures.csv --out work-results
python3 -m unittest discover -s tests -v
```

Choose new output directories for each run. The queue command writes a blank decision template; fill it with explicit decisions (remove uncompleted rows before evaluation or leave decision fields blank). Review the [data guide](data/README.md) and [generated evidence](reports/README.md). Generated sample outputs are tracked in reports/sample/.

## Control boundaries

Fixed reference date 2026-12-29; simulated evaluation 2027-01-05. Review deadline is 10 weekdays from snapshot (illustrative, no holiday calendar). It is only the reviewer response target; critical access issues must be escalated immediately per IAM Governance Framework. Remediation SLAs and actual completion timestamps are not calculated by this demonstration. Decisions and closure records are fictional; reviewer identity labels and attestations cannot prove actual authentication, authorization, business need, revocation or independence. The tool creates instructions and records, never executes a change. It does not implement exception approval, PAM activation, live IdP integrations, or production-grade storage.

## Acceptance

Reproducible queue and review evaluation, explicit decisions, fail-closed validation of invalid records, actionable exception register, metrics separating decision coverage from verified simulated remediation, tests,.
