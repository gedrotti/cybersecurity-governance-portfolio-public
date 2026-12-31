**English** | [Português (Brasil)](README.pt-BR.md)

# Synthetic data dictionary

All IDs and records are invented. The fixed snapshot date is 2026-12-29. CSV files use UTF-8, comma delimiters and ISO 8601 dates (YYYY-MM-DD). Blank expiry/max-duration fields mean no role-specific fixed limit; status and workforce end dates still apply. Manager IDs are fictional labels, not identity records. The dataset intentionally includes defects to demonstrate control testing.

* **roles.csv**: unique role_id, application code, entitlement capability, accountable owner label, allowed departments and worker types (pipe-separated lists; * means any department), risk tier, review interval in calendar days and optional maximum grant length.
* **identities.csv**: unique identity_id, current department, worker type, authoritative status, manager label, employment start and optional end date. Terminated records are retained only for reconciliation.
* **assignments.csv**: unique assignment_id, linked identity and role, grant/expiry/prior certification dates, assignment status. Active means present in the sample entitlement snapshot even if inappropriate; Revoked records are historical. Initial grant dates may also be recorded as initial approval/review dates for this illustration.
* **sod_rules.csv**: unique rule ID, incompatible role pair, risk and business rationale. Conflicts are evaluated across applications, once per identity per rule.

The sample is partial; missing birthright roles are not asserted as exceptions because a complete workforce inventory of application access is not represented. No exceptions are approved in this sample.
