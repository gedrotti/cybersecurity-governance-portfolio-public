**English** | [Português (Brasil)](README.pt-BR.md)

# IAM Governance Framework

## Executive summary

Aster Vale Industries (AVI) is a fictional multinational industrial manufacturer with a headquarters in Brazil and a fictional European business unit. This case study models how an IAM governance function can reduce inappropriate access while maintaining accountable business operations.

The design covers employee and contractor identities, role-based access control (RBAC), segregation of duties (SoD), joiner/mover/leaver (JML) controls, periodic access certification, privileged access and exception governance. All companies, identities, applications, records and results are synthetic. The framework is an independent demonstration, not evidence of a real deployment or compliance certification.

## Scope

Four illustrative application groups: enterprise directory (DIR), finance ERP (ERP), supplier portal (SUP), and service management (ITSM). These represent generic systems, not actual vendor integrations. A small synthetic sample is used for reproducible validation; it is not a statistically representative workforce sample.

Out of scope: machine identities, consumer identities, live integrations, production provisioning, and regulatory compliance determinations. Those require separate scope, controls and testing.

## Operating model

HR is authoritative for workforce lifecycle events. Managers attest business need; application owners define roles and approve sensitive access; IAM Operations executes grants and removals; Security Governance owns policy and risk reporting; Internal Audit independently samples evidence. Role owners cannot approve their own access. No access is approved solely because it was inherited or requested by a senior employee.

See [control design](docs/control-design.md) for policy, RACI and lifecycle workflows, [review playbook](docs/access-review.md) for certification and exceptions, and [data dictionary](data/README.md) for the sample.

## Deliverables

| Artifact | Purpose |
| --- | --- |
| [Role catalog](data/roles.csv) | Entitlements, permitted populations, risk and review cadence |
| [Identities](data/identities.csv) | Fictional workforce inventory |
| [Assignments](data/assignments.csv) | Illustrative current grants, including deliberately seeded gaps |
| [SoD rules](data/sod_rules.csv) | Incompatible pairs of business capabilities |
| [Evidence register](reports/evidence-register.md) | Traceability from controls to evidence and limitations |
| [Validation report](reports/validation.json) | Actual output from the offline sample checker |

## Reproduce validation

Python 3.10+; standard library only. From this project directory:

```sh
python3 src/validate_framework.py
python3 -m unittest discover -s tests -v
```

The checker detects deliberately seeded deviations in static sample data as of 2026-12-29. It does not connect to an identity provider, modify access, or act as a production access-review automation system. The separate [access review automation project](../access-review-automation/README.md) extends the design with explicit reviewer decisions and simulated closure evidence.

## Success criteria

Every role has an accountable owner and eligible population; JML events have clear deadlines and evidence; conflicting duties have documented treatment; reviews specify owners, cadence and closure criteria; sample findings are reproducible. Owner approval and merge are still pending.
