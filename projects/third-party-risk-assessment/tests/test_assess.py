import csv
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"src"))
from assess import assess,metrics,DATA,RISK,tier

class AssessmentTests(unittest.TestCase):
    def setUp(self):
        self.rows,self.actions=assess()
        self.byid={r["supplier_id"]:r for r in self.rows}

    def changed(self, filename, fn):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup)
        data=Path(t.name)/"data";shutil.copytree(DATA,data)
        p=data/filename
        with p.open(newline="") as f:rows=list(csv.DictReader(f))
        fn(rows)
        with p.open("w",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
        return data

    def test_tiers(self):
        self.assertEqual(metrics(self.rows,self.actions)["tiers"],{"Critical":2,"High":2,"Standard":2})

    def test_decisions(self):
        self.assertEqual(metrics(self.rows,self.actions)["recommendations"],{"Conditional review":2,"Hold / escalate":3,"Eligible for approval review":1})

    def test_critical_mfa_gate(self):
        self.assertIn("Q02",self.byid["V02"]["gate_failures"])
        self.assertEqual(self.byid["V02"]["recommendation"],"Hold / escalate")

    def test_unknown_restore_gate(self):
        self.assertIn("Q04",self.byid["V02"]["gate_failures"])
        self.assertEqual(self.byid["V02"]["unknown_questions"],1)

    def test_contract_gate_overrides_score(self):
        r=self.byid["V03"]
        self.assertGreaterEqual(r["assessed_control_score_pct"],70)
        self.assertEqual(r["gate_failures"],"Q07")
        self.assertEqual(r["recommendation"],"Hold / escalate")

    def test_coverage_gate(self):
        r=self.byid["V06"]
        self.assertEqual(r["coverage_pct"],75)
        self.assertEqual(r["recommendation"],"Hold / escalate")

    def test_unknown_not_zero_score(self):
        r=self.byid["V04"]
        self.assertEqual(r["coverage_pct"],88.24)
        self.assertEqual(r["assessed_control_score_pct"],93.33)

    def test_n_a_excluded(self):
        self.assertEqual(self.byid["V05"]["applicable_questions"],6)
        self.assertEqual(self.byid["V05"]["coverage_pct"],100)

    def test_eligible_not_approved(self):
        self.assertEqual(self.byid["V05"]["recommendation"],"Eligible for approval review")
        self.assertTrue(all(r["approval"]=="Not approved" and r["residual_risk"]=="Not assessed" for r in self.rows))

    def test_actions_and_provenance(self):
        m=metrics(self.rows,self.actions)
        self.assertEqual((m["open_actions"],m["evidence_requests"],m["blocked_gates"]),(15,4,3))
        self.assertTrue(all(a["source_risk"]=="R-G15" and a["closure"] and a["owner"] for a in self.actions))

    def test_duplicate(self):
        with self.assertRaises(ValueError):assess(self.changed("responses.csv",lambda a:a.append(a[0])))

    def test_missing(self):
        with self.assertRaises(ValueError):assess(self.changed("responses.csv",lambda a:a.pop()))

    def test_evidence_missing(self):
        with self.assertRaises(ValueError):assess(self.changed("responses.csv",lambda a:a[0].update(evidence_id="")))

    def test_unknown_extra_evidence(self):
        with self.assertRaises(ValueError):assess(self.changed("responses.csv",lambda a:a[0].update(response="Unknown")))

    def test_wrong_applicability(self):
        with self.assertRaises(ValueError):assess(self.changed("responses.csv",lambda a:a.append(dict(a[0],supplier_id="V05",question_id="Q07",evidence_id="extra"))))

    def test_invalid_flag(self):
        with self.assertRaises(ValueError):assess(self.changed("suppliers.csv",lambda a:a[0].update(critical_service="maybe")))

    def test_invalid_source(self):
        with self.assertRaises(ValueError):assess(self.changed("suppliers.csv",lambda a:a[0].update(source_risk="R-G00")))

    def test_invalid_weight(self):
        with self.assertRaises(ValueError):assess(self.changed("questionnaire.csv",lambda a:a[0].update(weight="8")))

    def test_duplicate_evidence(self):
        with self.assertRaises(ValueError):assess(self.changed("responses.csv",lambda a:a[1].update(evidence_id=a[0]["evidence_id"])))

if __name__=="__main__":unittest.main()
