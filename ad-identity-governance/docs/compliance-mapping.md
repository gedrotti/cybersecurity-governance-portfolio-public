# Phase 11.6.2 | Evidence and compliance mapping

[Português brasileiro](compliance-mapping.pt-BR.md)

This offline AD-IGT module routes the synthetic observations from 21 accepted audit modules to candidate controls in three reference frameworks. It reuses the accepted risk reader to validate original evidence, completion markers and hashes; it does not accept an unverified risk-summary file as input. No AD, network query, change, remediation or orchestration.

## Reproduce

PowerShell 7.5+; run from ad-identity-governance. The output directory must be new with an existing parent.

```powershell
pwsh -NoProfile -File ./Get-ADComplianceMapping.ps1 -OutputDirectory ./mapping-output
```

Explicit subset (other 20 audit sources remain missing):

```powershell
./Get-ADComplianceMapping.ps1 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./mapping-dc-only
```

Use only genuine synthetic evidence; Fixture labels are not proof of anonymization. No real or AuthorizedLab mode is supported. Missing default files abort; a deliberately supplied subset is flagged PartialSources. No RSAT is required. Inputs require the same valid adjacent audit.jsonl completion marker as Phase 11.6.1.

## Scope and design

Versioned catalog [config/compliance-mapping.json](../config/compliance-mapping.json) pins ISO/IEC 27001:2022 Annex A, NIST CSF 2.0 and CIS Controls v8.1. It selects 24 candidate references (10, 5 and 9 respectively); this is not the full catalog of any framework. The project uses original thematic labels and rationales, not normative text or an officially endorsed crosswalk.

Each module has exactly one candidate reference per framework. Every upstream observation can be routed to each reference with basis ModuleContextOnly, original module/ID, status, severity, priority fields, evidence, recommendation, bilingual contextual rationale and source SHA-256. The relationship is a broad module theme, not a claim that every check individually tests the linked control. For instance, the DC audit includes operational health and DNS data as well as configuration; SoD is linked to CIS role governance context, not a dedicated SoD safeguard. Password policy metadata does not measure password uniqueness or strength. Computer objects do not prove hardware inventory completeness.

Review queues at the candidate-control level are intentionally not compliance states:
- PotentialGap: one or more linked Fail observations; investigate control relevance and evidence.
- EvidenceGap: no Fail, at least one Unknown; collect missing evidence.
- MissingSources: no Fail or Unknown, but one or more expected modules absent.
- PositiveObservationsOnly: at least one Pass, no Fail, Unknown or missing sources; still not compliance.
- NoApplicableObservations: all expected sources present, only NotApplicable observations. Does not determine framework applicability.

Source coverage records present versus expected modules for each control. Fully absent controls have null counts and coverage, never risk zero. Missing source lists remain visible even if a review queue is PotentialGap. The decision coverage uses only applicable observations received, not framework coverage. A finding is counted once globally (module/ID), and three times only as distinct framework associations. Links cannot be counted as unique risks, and overlaps across modules do not establish unique entities or incidents. No framework score, certification, audit opinion, control effectiveness, compliance conclusion or Statement of Applicability is produced. A human assessor must examine exact requirements, scope, risk treatment and relevant evidence. ISO full text requires appropriate access; verify the proposed mapping against the licensed edition and organization-specific SoA before operational use.

## Sources

- [ISO/IEC 27001:2022 official edition](https://www.iso.org/standard/27001) and [ISO auditing guidance on Annex A](https://committee.iso.org/files/live/sites/jtc1sc27/files/resources/ISO-IECJTC1-SC27-WG1_N3297_Auditing%20Practices%20Note%20-%20Annex%20A.pdf). Annex A reference identifiers were cross-checked against the public [Euronext Clearing SoA](https://www.euronext.com/sites/default/files/2025-12/Euronext%20Clearing%20SoA%20-%20ISO27001.pdf), not its applicability decisions.
- [NIST CSF 2.0, Appendix A](https://nvlpubs.nist.gov/nistpubs/CSWP/NIST.CSWP.29.pdf), especially PR.AA, PR.PS and ID.AM.
- [CIS Controls Navigator v8.1](https://www.cisecurity.org/controls/cis-controls-navigator), selected safeguards from controls 1, 4, 5 and 6. CIS implementation group scope, deadlines and full assessment procedures are not inferred.

## Output and integrity

Validated catalog, known versioned control IDs, exactly three distinct framework links per approved module, no unused control in catalog, no duplicate or unknown mapping, bounded UTF-8 JSON and duplicate-key detection, valid upstream scope and markers. Mapping policy SHA-256 and both source/marker SHA-256s are recorded. A hash supports traceability, not authenticity or authorization.

Six outputs: mapping.json, finding-mapping.csv, control-summary.csv, mapping.en.html, mapping.pt-BR.html, audit.jsonl. HTML groups by framework and includes language links, expandable criteria, official source links and links to offline evidence; CSV guards common formula prefixes, HTML encodes text. JSON retains evidence; keep real evidence out of this fixture-only process. Existing output is never overwritten; check the final completion marker because failed writes may leave partial output.

## Validation

[Evidence](../evidence/compliance-mapping/validation.txt), [summary](../evidence/compliance-mapping/summary.json), [Pester](../evidence/compliance-mapping/pester.log), [parser](../evidence/compliance-mapping/parser.log). Owner accepted Phase 11.6.1; Phase 11.6.2 waits for individual acceptance. No production access, merge, publication or recurring task.
