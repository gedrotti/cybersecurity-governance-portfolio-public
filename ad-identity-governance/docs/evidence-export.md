# Phase 11.6.7 — Evidence archive export and verification

Exports the original synthetic source envelopes and their sibling completion markers, with the validated risk policy. Derived dashboards, comparison reports and treatment plans remain separate outputs of the earlier modules; this phase packages the authoritative source material rather than treating derived reports as original evidence. No collection from AD, network calls, change execution, orchestration or publishing.

Export stages bounded local copies, uses the accepted risk reader to validate their schema, module identity, completion marker and totals, and preserves original bytes. The portable ZIP contains a canonical manifest (schema v1), policy, and pairs at sources/<module>/evidence.json and sources/<module>/audit.jsonl. The manifest lists every payload file's size and SHA-256, all 21 module scopes, missing sources, aggregate counts and policy hash. The manifest is not listed as its own payload. The archive is independently reopened and revalidated before final output. A new directory contains evidence.zip and receipt.json; the receipt is written last. Failed writes can leave incomplete output: require a success receipt and verify the actual archive.

## Reproduce (PowerShell 7.5+)
```powershell
./Export-ADAuditEvidence.ps1 -OutputDirectory ./archive-full
./Export-ADAuditEvidence.ps1 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./archive-partial
./Export-ADAuditEvidence.ps1 -VerifyArchive ./archive-full/evidence.zip
# Use a digest obtained independently from a trusted channel:
./Export-ADAuditEvidence.ps1 -VerifyArchive ./archive-full/evidence.zip -ExpectedArchiveSha256 $trustedDigest
Invoke-Pester ./tests/EvidenceExport.Tests.ps1
Invoke-Pester ./tests
```

Verification stages a private bounded copy, checks entry names, duplicates, lengths, manifest, and re-runs the risk reader; no arbitrary ZIP extraction. Max 21 sources, 16 MiB per evidence, 64 KiB per marker/policy/manifest, 128 MiB expanded total, 44 ZIP entries; existing outputs, UNC paths and reparse points rejected. Use a trusted local filesystem. Do not treat the receipt saved alongside a ZIP as an independent trust anchor. SHA-256 detects changes relative to a trusted reference; self-consistent replacement of archive and manifest can pass internal checks. No digital signature, authenticated identity, trusted timestamp, encryption, or chain-of-custody guarantee. The original synthetic records are not anonymized. No production data is authorized.

Evidence under evidence/evidence-export/. Owner accepted on 2026-12-31 and authorized Phase 11.6.8. No merge or publication without separate authorization.
