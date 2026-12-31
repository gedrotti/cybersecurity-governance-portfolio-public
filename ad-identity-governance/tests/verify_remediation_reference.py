"""Independent fixture reconciliation. Does NOT execute or parse PowerShell."""
import collections
import datetime as dt
import hashlib
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATE = dt.date(2026, 12, 31)
TARGETS = {"Fail": {"Critical": 1, "High": 7, "Medium": 30, "Low": 90},
           "Unknown": {"Critical": 1, "High": 3, "Medium": 7, "Low": 14}}
KIND = {"Fail": "Remediate", "Unknown": "Investigate"}

def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def task_id(kind, module, finding_id=""):
    return "RP-" + hashlib.sha256("\0".join((kind, module, finding_id)).encode()).hexdigest()

def model(modules):
    plan = []
    for module in POLICY["expectedModules"]:
        if module not in modules:
            plan.append(dict(kind="CollectSource", module=module, findingId=None,
                             severity=None, priority=None, days=7, sourceSha256=None, controls=[],
                             taskId=task_id("CollectSource", module), due=str(DATE + dt.timedelta(days=7))))
            continue
        path = ROOT / POLICY["expectedModules"][module]
        for f in read(path)["findings"]:
            status = f["status"]
            if status not in TARGETS:
                continue
            days = TARGETS[status][f["severity"]]
            plan.append(dict(kind=KIND[status], module=module, findingId=f["id"], severity=f["severity"],
                             priority=100*POLICY["severityWeights"][f["severity"]]/POLICY["severityWeights"]["Critical"],
                             days=days, sourceSha256=sha(path), controls=sorted(RULES[module]),
                             taskId=task_id(KIND[status], module, f["id"]), due=str(DATE + dt.timedelta(days=days))))
    return plan

POLICY = read(ROOT / "config/risk-score.json")
CATALOG = read(ROOT / "config/compliance-mapping.json")
RULES = {r["module"]: r["controls"] for r in CATALOG["mappings"]}
PREVIOUS = read(ROOT / "evidence/compliance-mapping/summary.json")
PS = (ROOT / "src/ADIGT.RemediationPlan.psm1").read_text()
FULL = model(set(POLICY["expectedModules"]))
PARTIAL = model({"dc-health"})

class ReferenceChecks(unittest.TestCase):
    def test_fixture_hashes(self):
        for m in PREVIOUS["moduleEvidence"]:
            p = ROOT / POLICY["expectedModules"][m["module"]]
            self.assertEqual(sha(p), m["sourceSha256"], m["module"])
            self.assertEqual(sha(p.with_name("audit.jsonl")), m["completionSha256"], m["module"])
        self.assertEqual(sha(ROOT/"config/compliance-mapping.json"), PREVIOUS["mappingSha256"])
    def test_source_markers_and_counts(self):
        total = collections.Counter()
        for module, rel in POLICY["expectedModules"].items():
            path = ROOT / rel
            source = read(path)
            marker = read(path.with_name("audit.jsonl"))
            self.assertEqual(source["domain"], "corp.example.com")
            self.assertEqual(source["mode"], "Fixture")
            self.assertEqual(marker["event"], "fixture_export_complete")
            self.assertEqual(marker["status"], "success")
            self.assertEqual(marker["count"], len(source["findings"]))
            self.assertEqual(len({f["id"].casefold() for f in source["findings"]}), len(source["findings"]))
            self.assertTrue(all(f["module"] == module for f in source["findings"]))
            total.update(f["status"] for f in source["findings"])
        self.assertEqual(total, {"Pass":493,"Fail":302,"Unknown":295,"NotApplicable":68})
    def test_proposal_counts(self):
        self.assertEqual(collections.Counter(t["kind"] for t in FULL), {"Remediate":302,"Investigate":295})
        self.assertEqual(len({t["taskId"] for t in FULL}), 597)
    def test_partial(self):
        self.assertEqual(sum(t["kind"] == "CollectSource" for t in PARTIAL), 20)
        self.assertTrue(all(t["priority"] is None and t["severity"] is None and not t["controls"] and t["sourceSha256"] is None for t in PARTIAL if t["kind"] == "CollectSource"))
    def test_context_only(self):
        self.assertTrue(all(len(t["controls"]) == 3 and len({c.split(":")[0] for c in t["controls"]}) == 3 for t in FULL))
    def test_calendar_arithmetic(self):
        self.assertEqual({t["due"] for t in FULL if t["days"] == 1}, {"2027-01-01"})
        self.assertEqual({t["due"] for t in FULL if t["days"] == 90}, {"2027-03-31"})
        self.assertTrue(all((dt.date.fromisoformat(t["due"])-DATE).days == t["days"] for t in FULL))
    def test_source_policy_matches_reference(self):
        for status, kind in KIND.items():
            match = re.search(rf"{kind}=\[ordered\]@\{{([^}}]+)\}}", PS)
            self.assertIsNotNone(match)
            self.assertEqual({k:int(v) for k,v in re.findall(r"(\w+)=(\d+)",match.group(1))}, TARGETS[status])
    def test_proposed_owners_cover_modules(self):
        self.assertEqual(set(re.findall(r"^\s*'([a-z-]+)'=@\(",PS,re.M)), set(POLICY["expectedModules"]))
    def test_no_explicit_directory_mutators_in_new_source(self):
        # Limited textual audit, not an AST or execution proof.
        source = PS + (ROOT/"Get-ADRemediationPlan.ps1").read_text()
        self.assertNotRegex(source,r"(?im)\b(?:Set-AD\w+|New-AD\w+|Remove-AD\w+|Add-AD\w+|Move-AD\w+|Enable-AD\w+|Disable-AD\w+|Reset-AD\w+|Invoke-Expression|Invoke-Command|Start-Process|Invoke-WebRequest|Invoke-RestMethod)\b")
    def test_reference_reproducibility(self):
        self.assertEqual(FULL, model(set(POLICY["expectedModules"])))

if __name__ == "__main__":
    unittest.main(verbosity=2)
