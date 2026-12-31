# Phase 11.6.6 — Audit snapshot comparison
Compare two explicitly supplied sets of original, validated fixture evidence envelopes and their sibling completion markers using the accepted risk reader. No live AD, network, remediation or automatic compliance decision. Dates are caller-declared labels, ordered strictly; they do not verify collection time.

Match only exact module, finding ID and subject. A case-insensitive ID collision with different casing or subject is an identity conflict, excluded from matched deltas. IDs can be positional and checks can change meaning without changing identifiers; the result is not proof of identity continuity or remediation. The output uses SHA-256 references (not anonymization against dictionary attacks), no raw subject or detail. Missing module and missing finding are separate non-comparable classes. No absence is interpreted as resolved or new confirmed risk.

On exact matches, Pass→Fail is NewFail, Fail→Pass is ResolvedFail (observed pass, not proven remediation), Unknown→Fail is ConfirmedFromUnknown, NotApplicable→Fail is NewApplicableFail. Fail→Unknown and Fail→NotApplicable do not prove resolution. PersistentFail, other status changes, severity change and unchanged are explicit; severityChanged is independent of transition class. Same-status/same-severity is not proof that details or controls are unchanged. Matched fail/critical delta uses matched observations only, null if none. Whole-snapshot observed counts are separate and must not be compared as a trend when scope differs.

## Reproduction from module directory
Python generator is optional and uses no dependencies. It produces one fictional altered DC envelope plus marker in a new directory.
```powershell
python ./fixtures/snapshot-comparison/make_fixture.py ./synthetic-current
./Compare-ADAuditSnapshots.ps1 -BaselineEvidencePath ./evidence/dc-health/demo/evidence.json -CurrentEvidencePath ./synthetic-current/evidence.json -BaselineDate 2026-12-30 -CurrentDate 2026-12-31 -OutputDirectory ./comparison
Invoke-Pester ./tests/SnapshotComparison.Tests.ps1
Invoke-Pester ./tests
```
PowerShell 7.5+, Pester 5.7.1 for tests. Outputs: comparison.json, changes.csv, comparison.en.html, comparison.pt-BR.html, audit.jsonl. Use only outputs with a success marker, never overwrite existing directory. Source and completion hashes retained per module. See executable evidence in evidence/snapshot-comparison/. Owner accepted on 2026-12-31 and authorized Phase 11.6.7. No merge/publication without separate approval.
