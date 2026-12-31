**English** | [Português (Brasil)](README.pt-BR.md)

# ISO 27001 Gap Assessment

## Executive summary

Aster Vale Industries (AVI), the fictional multinational introduced in IAM Governance Framework, needs a prioritised information security management system (ISMS) improvement plan. This original educational assessment covers a selected set of 20 thematic checks linked to ISO/IEC 27001:2022, its 2024 climate amendment and Annex A control themes. It is not a full clause-by-clause audit, reproduces no licensed control text, and does not establish ISO conformity or certification.

## Scope and references

Corporate shared IT services at the fictional Brazilian headquarters and European office: workforce identity, corporate applications, supporting servers, service suppliers and office IT rooms. Manufacturing/OT production networks and internal software development are excluded from this narrow illustrative scope, not from all AVI responsibilities. Outsourced service risk remains in scope. Climate relevance is explicitly assessed as an unresolved question, not automatically assumed applicable or irrelevant.

Official primary references: [ISO/IEC 27001:2022](https://www.iso.org/standard/27001), [Amendment 1:2024](https://www.iso.org/standard/88435.html), [ISO/IEC 27002:2022](https://www.iso.org/standard/75652.html), [ISO committee guidance on Statement of Applicability](https://committee.iso.org/files/live/sites/isoorg/files/resources/ISO-IECJTC1-SC27-WG1_N3298_Auditing%20Practices%20Note%20-%20SoA.pdf). These establish context; the original thematic mapping must be verified against a licensed standard for real assessment. ISO 27002 provides control guidance, whereas ISO 27001 specifies ISMS requirements.

## Deliverables

* [Assessment matrix](data/assessment.csv): 20 original criteria, applicability reasons, evidence, owner, severity estimate, treatment and closure criterion.
* [Evidence register](data/evidence.csv): explicitly synthetic scenarios or existing offline artifacts, never real employer records.
* [Methodology and scope](docs/methodology.md): scoring, priority, applicability and validation rules.
* [Generated results](reports/README.md): sample summary, remediation plan, limited Annex A applicability register and Cybersecurity Risk Dashboard risk seed.
* [Scoring engine](src/assess.py) and [tests](tests/test_assess.py): standard-library Python, deterministic output.

## Reproduce

From this project's directory using Python 3.10+:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

Use a new output directory per run. The model computes a sample maturity index and evidence coverage separately. Unassessed controls are unknown, not zero; exclusions are not counted as successful controls. Priority is based on explicitly assumed likelihood and impact, not maturity or a measured incident probability. Risk seeds are hypotheses for Cybersecurity Risk Dashboard, not approved residual risks.

## Acceptance boundaries

An item rated 3 has repeated operating evidence within the invented scenario only. Scores reflect the supplied case facts, not verified AVI operations. Previous IAM Governance Framework and Access Review Automation artefacts support design and offline sample testing, not live control operation. Formal ISMS audit, complete SoA, climate determination, approvals and operational remediation remain out of scope or pending.
