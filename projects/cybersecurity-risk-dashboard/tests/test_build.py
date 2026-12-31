import csv
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path
from shutil import copytree
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from build import band, register, metrics, dashboard, SOURCE


class DashboardTests(unittest.TestCase):
    def setUp(self):
        self.rows = register()
        self.snapshot = date(2026,12,29)

    def modified(self, filename, mutate):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        folder=Path(tmp.name)/"sample"
        copytree(SOURCE,folder)
        p=folder/filename
        with p.open(newline="") as f:
            rows=list(csv.DictReader(f))
        mutate(rows)
        with p.open("w",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
        return folder

    def test_thresholds(self):
        self.assertEqual([band(x) for x in (1,7,8,14,15,19,20,25)], ["Low","Low","Medium","Medium","High","High","Critical","Critical"])

    def test_integrity(self):
        self.assertEqual(len({r["id"] for r in self.rows}),17)
        self.assertTrue(all(r["score"]==r["likelihood"]*r["impact"] for r in self.rows))

    def test_distribution(self):
        self.assertEqual(metrics(self.rows,self.snapshot)["priority"],dict(Critical=3,High=8,Medium=5,Low=1))

    def test_high_critical(self):
        self.assertEqual(metrics(self.rows,self.snapshot)["high_critical_pct"],64.71)

    def test_unknown(self):
        self.assertEqual(metrics(self.rows,self.snapshot)["evidence_requests"],2)

    def test_no_assessed_residual(self):
        self.assertEqual(metrics(self.rows,self.snapshot)["residual_assessed"],0)
        self.assertTrue(all(r["residual"]=="Not assessed" for r in self.rows))

    def test_due_boundary(self):
        self.assertEqual(metrics(self.rows,date(2027,1,13))["overdue"],0)
        self.assertEqual(metrics(self.rows,date(2027,1,14))["overdue"],3)
        self.assertEqual(metrics(self.rows,date(2027,2,1))["overdue"],11)

    def test_duplicate(self):
        with self.assertRaises(ValueError): register(self.modified("risk_seeds.csv",lambda a:a.append(a[0].copy())))

    def test_unmatched(self):
        with self.assertRaises(ValueError): register(self.modified("risk_seeds.csv",lambda a:a.pop()))

    def test_score_mismatch(self):
        with self.assertRaises(ValueError): register(self.modified("risk_seeds.csv",lambda a:a[0].update(priority_score="24")))

    def test_invalid_likelihood(self):
        with self.assertRaises(ValueError): register(self.modified("risk_seeds.csv",lambda a:a[0].update(likelihood_assumed="6")))

    def test_owner_mismatch(self):
        with self.assertRaises(ValueError): register(self.modified("remediation.csv",lambda a:a[0].update(owner="Different")))

    def test_unknown_task_mismatch(self):
        with self.assertRaises(ValueError): register(self.modified("remediation.csv",lambda a:a[0].update(task_type="Collect evidence")))

    def test_missing_closure(self):
        with self.assertRaises(ValueError): register(self.modified("remediation.csv",lambda a:a[0].update(closure_criterion="")))

    def test_html_escaping(self):
        self.rows[0]["scenario"]="<img src=x onerror=alert(1)>"
        output=dashboard(self.rows,self.snapshot)
        self.assertIn("&lt;img src=x",output)
        self.assertNotIn("<img src=x",output)

    def test_empty_metric(self):
        self.assertEqual(metrics([],self.snapshot)["high_critical_pct"],0)
