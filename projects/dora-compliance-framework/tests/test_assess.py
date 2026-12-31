import csv,json,sys,shutil,tempfile,unittest
from datetime import datetime
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"src"))
from assess import assess,timeline,month_after,DATA

class Tests(unittest.TestCase):
    def setUp(self):
        self.actions,self.flags,self.times,self.m=assess()
        self.i=json.loads((DATA/"incidents.json").read_text())[0]
    def changed(self,name,fn):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup)
        d=Path(t.name)/"data";shutil.copytree(DATA,d);p=d/name
        with p.open(newline="") as f:rows=list(csv.DictReader(f))
        fn(rows)
        with p.open("w",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
        return d
    def test_counts(self):self.assertEqual(self.m["counts"],dict(Supported=1,Partial=9,Gap=3,Unknown=3))
    def test_index(self):self.assertEqual(self.m["sample_readiness_index_pct"],42.31)
    def test_coverage(self):self.assertEqual(self.m["evidence_coverage_pct"],81.25)
    def test_actions(self):self.assertEqual((len(self.actions),self.m["evidence_requests"]),(15,3))
    def test_priorities(self):self.assertEqual(self.m["action_priorities"],dict(High=11,Critical=3,Medium=1))
    def test_contracts(self):self.assertEqual((self.m["providers"],self.m["contracts"],self.m["critical_support_contracts"]),(3,4,3))
    def test_concentration(self):self.assertEqual(self.flags[0]["distinct_critical_functions"],2);self.assertEqual(len(self.flags),1)
    def test_no_approval(self):self.assertFalse(self.m["legal_compliance_claim"]);self.assertFalse(self.m["official_register_validated"])
    def test_plans_not_executed(self):self.assertEqual((self.m["planned_tests"],self.m["executed_resilience_tests"]),(4,0))
    def test_no_reports_sent(self):self.assertEqual(self.m["actual_notifications"],0)
    def test_normal_initial(self):self.assertEqual(self.times[0]["initial_due"],"2026-12-29T15:00:00+00:00")
    def test_24_cap(self):
        self.i.update(classified="2026-12-30T08:00:00+00:00",initial="2026-12-30T10:00:00+00:00")
        r=timeline(self.i);self.assertEqual(r["initial_due"],"2026-12-30T09:00:00+00:00");self.assertTrue(r["initial_late"])
    def test_later_classification(self):self.assertTrue(self.times[1]["late_classification_exception"]);self.assertEqual(self.times[1]["initial_due"],"2026-12-30T16:00:00+00:00")
    def test_intermediate(self):self.assertEqual(self.times[0]["intermediate_due"],"2027-01-01T14:00:00+00:00")
    def test_latest_update(self):self.assertEqual(self.times[0]["final_due"],"2027-02-05T10:00:00+00:00")
    def test_no_update(self):self.assertEqual(self.times[1]["final_due"],"2027-02-02T12:00:00+00:00")
    def test_undetermined(self):self.assertIsNone(self.times[2]["initial_due"])
    def test_month_end(self):self.assertEqual(month_after(datetime(2027,1,31)).day,28)
    def test_bad_tz(self):
        self.i["aware"]="2026-12-29T09:00:00"
        with self.assertRaises(ValueError):timeline(self.i)
    def test_chronology(self):
        self.i["initial"]="2026-12-29T10:00:00+00:00"
        with self.assertRaises(ValueError):timeline(self.i)
    def test_duplicate(self):
        with self.assertRaises(ValueError):assess(self.changed("ict_contracts.csv",lambda a:a.append(a[0])))
    def test_provider_mismatch(self):
        with self.assertRaises(ValueError):assess(self.changed("ict_contracts.csv",lambda a:a[1].update(provider_name="Different")))
    def test_missing_ref(self):
        with self.assertRaises(ValueError):assess(self.changed("assessment.csv",lambda a:a.pop()))
    def test_testplan_status(self):
        with self.assertRaises(ValueError):assess(self.changed("test_plan.csv",lambda a:a[0].update(status="Passed")))
if __name__=="__main__":unittest.main()
