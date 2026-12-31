# Phase 11.3.6 | Access review and recertification

Version 0.11.0. Review scoped direct AD security group memberships, using an independent principal and reviewer registry and separately provided fictional decision records. Microsoft Entra access review guidance inspires the decision model; this does not use Entra APIs or automate review decisions.

## Model and controls

* Campaign ID, opening/deadline UTC, and configurable snapshot freshness (48 hours in fixture). A review item is account GUID + catalog group SID. Inventory direct memberships only, not effective access or primary/nested groups; noncatalog membership outside campaign. Include decisions without observed item as Unknown reconciliation items. Sort by catalog risk; cap at 50,000 items (reject overflow), 100 catalog groups, 20,000 users, 50 reviewers per group.
* One final decision per pair; reject duplicates/conflicts, nonblank justification and evidence reference required. Decisions Keep, Revoke, Unsure carry ID, reviewer GUID, campaign and snapshot identifiers, time and reference. Check exact campaign/snapshot ID, timestamp on/after capture and opening, at/before deadline and current time. Future/stale snapshots and invalid binding/time are Unknown; imported references are not signatures or proof that tickets exist.
* Assigned reviewer must be a registered active human. Reject same account and same independently registered person (alternate GUID); reject inactive, nonhuman, unauthorized or observed non-enabled reviewer. If not captured, reviewer account state is not verified; eligibility is based on declared registry, not a live check. Unknown subject identity cannot validate a review decision. Unassigned reviewer and overdue/pending cases require escalation/review; silence never authorizes access removal or retention.
* Fixture: valid Keep with fresh complete evidence and active enabled subject = Pass/RetainProposed; valid Revoke = Fail/ProposeRevocation (review outcome requiring treatment, not proof membership persisted after decision); disabled/separated subject overrides Keep with proposed revocation. Self-review/ineligible reviewer or overdue review = Fail only when evidence complete. Unsure, incomplete evidence, stale or unmatched decisions = Unknown; in complete empty scope N/A. Risk is catalog risk for priority even on Pass. Lab cannot Pass/Fail because scope is unverified.
* Exports both languages plus CSV/JSON structured campaign ID, snapshot ID, account GUID, group SID, submitted decision, ID, reviewer GUID, UTC, reason, reference and proposal. The proposal is not approval or a remediating operation. Recheck current membership and dependencies before authorized change. No emails or recurring workflows.

## Run and evidence

From ad-identity-governance, PowerShell 7.5+ (strict JSON timestamps):
```powershell
pwsh -NoProfile -File ./Get-ADAccessReview.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
[Validation](../evidence/access-review/validation.txt), [Pester](../evidence/access-review/pester.log), [parser](../evidence/access-review/parser.log), [EN HTML](../evidence/access-review/demo/report.en.html), [PT HTML](../evidence/access-review/demo/report.pt-BR.html). CSV, JSON and JSONL included.

## Authorized lab and limitations

Separate approval, Windows RSAT, least-privileged read-only identity, private AuthorizedLab policy and explicit private decision file (empty decisions allowed), DC FQDN and simple OU DN. Read one DC and scoped users; resolve exact configured security group SIDs in verified domain (may be outside OU). Compare direct memberOf DNs; no group expansion, SIDHistory, primary groups, NTFS, ACL, app or session review. Every fresh lab acquisition creates a new snapshot ID; lab is an inventory/proposal demonstration, not a persistent live decision replay engine. Actual decision lifecycle, authentication/signature verification, owner/ticket validation and immutable evidence storage remain unimplemented. Do not publish real records. No AD changes or operational certification.

Microsoft: [Review access](https://learn.microsoft.com/en-us/entra/id-governance/perform-access-review), [Review recommendations](https://learn.microsoft.com/en-us/entra/id-governance/review-recommendations-access-reviews).
11.3.5 owner accepted; 11.3.6 acceptance pending.
