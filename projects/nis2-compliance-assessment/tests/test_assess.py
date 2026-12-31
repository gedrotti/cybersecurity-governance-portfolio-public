import csv,json,sys,shutil,tempfile,unittest
from pathlib import Path
from datetime import datetime
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"src"))
from assess import assessment,timeline,month_after,DATA,REFS

class Tests(unittest.TestCase):
    def setUp(self):
        self.rows,self.actions,self.times,self.summary=assessment()
        self.i=json.loads((DATA/"incidents.json").read_text())[0]
    def changed(self,fn):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup)
        data=Path(t.name)/"data";shutil.copytree(DATA,data);p=data/"assessment.csv"
        with p.open(newline="") as f:rows=list(csv.DictReader(f))
        fn(rows)
        with p.open("w",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
        return data
    def test_required_refs(self):self.assertEqual(set(r["reference"] for r in self.rows),set(REFS))
    def test_counts(self):self.assertEqual(self.summary["counts"],dict(Supported=2,Partial=8,Gap=3,Unknown=2))
    def test_coverage(self):self.assertEqual(self.summary["evidence_coverage_pct"],86.67)
    def test_readiness(self):self.assertEqual(self.summary["sample_readiness_index_pct"],46.15)
    def test_actions(self):self.assertEqual((len(self.actions),self.summary["evidence_requests"]),(13,2))
    def test_critical(self):self.assertEqual(self.summary["action_priorities"]["Critical"],3)
    def test_no_compliance(self):self.assertFalse(self.summary["legal_compliance_claim"]);self.assertEqual(self.summary["notifications_sent"],0)
    def test_duplicate_ref(self):
        with self.assertRaises(ValueError):assessment(self.changed(lambda a:a[0].update(reference=a[1]["reference"])))
    def test_missing_ref(self):
        with self.assertRaises(ValueError):assessment(self.changed(lambda a:a.pop()))
    def test_invalid_status(self):
        with self.assertRaises(ValueError):assessment(self.changed(lambda a:a[0].update(status="Compliant")))
    def test_unknown_priority(self):
        with self.assertRaises(ValueError):assessment(self.changed(lambda a:a[0].update(priority="None")))
    def test_prior_only(self):
        with self.assertRaises(ValueError):assessment(self.changed(lambda a:a[2].update(status="Supported",priority="None")))
    def test_24_and_72(self):
        r=timeline(self.i);self.assertEqual(r["early_warning"],"2026-12-30T09:00:00+00:00");self.assertEqual(r["notification_due"],"2027-01-01T09:00:00+00:00")
    def test_month_end(self):self.assertEqual(month_after(datetime(2027,1,31,9)).day,28)
    def test_leap(self):self.assertEqual(month_after(datetime(2028,1,31,9)).day,29)
    def test_ongoing(self):
        r=self.times[1];self.assertEqual(r["progress_due"],"2027-01-31T15:00:00+00:00");self.assertEqual(r["final_after_handling"],"2027-03-14T12:00:00+00:00")
    def test_undetermined(self):self.assertIsNone(self.times[2]["notification_due"])
    def test_late(self):
        self.i["notification_utc"]="2027-01-01T09:00:01+00:00";self.assertTrue(timeline(self.i)["notification_late"])
    def test_exact_boundary(self):
        self.i["notification_utc"]="2027-01-01T09:00:00+00:00";self.assertFalse(timeline(self.i)["notification_late"])
    def test_ordering(self):
        self.i["notification_utc"]="2026-12-28T09:00:00+00:00"
        with self.assertRaises(ValueError):timeline(self.i)
    def test_invalid_timezone(self):
        self.i["aware_utc"]="2026-12-29T09:00:00"
        with self.assertRaises(ValueError):timeline(self.i)
if __name__=="__main__":unittest.main()
