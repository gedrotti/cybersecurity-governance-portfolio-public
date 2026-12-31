import copy
import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"src"))
import assess


class AssessmentTests(unittest.TestCase):
    def setUp(self):
        self.rows=assess.load_csv(assess.ROOT/"data"/"assessment.csv")
        self.ev=assess.load_csv(assess.ROOT/"data"/"evidence.csv")

    def result(self, rows=None, ev=None):
        return assess.assess(self.rows if rows is None else rows,self.ev if ev is None else ev)

    def test_sample_counts(self):
        s,g,a,r=self.result()
        self.assertEqual((s["total_checks"],s["applicable"],s["assessed"],s["unknown"],s["excluded"]),(20,19,17,2,1))
        self.assertEqual(s["evidence_coverage_pct"],89.47)
        self.assertEqual((s["target_met_synthetic"],s["remediation_gaps"],s["open_tasks"]),(2,15,17))
        self.assertEqual(len(r),17)
        self.assertFalse(s["certification_claim"])

    def test_score_independent_of_unknown(self):
        s,_,_,_=self.result()
        scores=[int(x["score"]) for x in self.rows if x["score"]]
        self.assertEqual(s["sample_maturity_pct"],round(sum(scores)/(3*len(scores))*100,2))

    def test_unknown_not_zero(self):
        _,g,_,_=self.result()
        unknown=[x for x in g if x["task_type"]=="Collect evidence"]
        self.assertEqual({x["id"] for x in unknown},{"G08","G14"})
        self.assertTrue(all(x["score"]=="" and x["gap_to_target"]=="" for x in unknown))
        self.assertTrue(any(x["score"]=="0" and x["task_type"]=="Remediate" for x in g))

    def test_exclusion(self):
        _,g,a,_=self.result()
        self.assertFalse(any(x["id"]=="G20" for x in g))
        self.assertEqual(next(x for x in a if x["id"]=="G20")["implementation_state"],"Excluded")

    def test_priority_boundaries(self):
        self.assertEqual([assess.classify(x)[0] for x in (1,7,8,14,15,19,20,25)],["Low","Low","Medium","Medium","High","High","Critical","Critical"])

    def test_duplicate(self):
        with self.assertRaises(ValueError):self.result(self.rows+[self.rows[0]])

    def test_missing_evidence(self):
        r=copy.deepcopy(self.rows);r[0]["evidence_id"]="MISSING"
        with self.assertRaises(ValueError):self.result(r)

    def test_exclude_clause_forbidden(self):
        r=copy.deepcopy(self.rows);r[0].update(applicability="Excluded",score="",evidence_id="",likelihood="",impact="")
        with self.assertRaises(ValueError):self.result(r)

    def test_invalid_risk(self):
        r=copy.deepcopy(self.rows);r[0]["likelihood"]="6"
        with self.assertRaises(ValueError):self.result(r)

    def test_score3_requires_repeated_evidence(self):
        r=copy.deepcopy(self.rows);r[0]["score"]="3"
        with self.assertRaises(ValueError):self.result(r)

    def test_invalid_score(self):
        r=copy.deepcopy(self.rows);r[0]["score"]="4"
        with self.assertRaises(ValueError):self.result(r)

    def test_unknown_with_evidence(self):
        r=copy.deepcopy(self.rows);r[7]["evidence_id"]="E01"
        with self.assertRaises(ValueError):self.result(r)

    def test_empty_denominator(self):
        s,_,_,_=self.result([],[])
        self.assertIsNone(s["sample_maturity_pct"]);self.assertIsNone(s["evidence_coverage_pct"])

    def test_risk_seeds_not_residual(self):
        _,g,_,r=self.result()
        self.assertEqual({x["source_check"] for x in r},{x["id"] for x in g})
        self.assertTrue(all("not approved residual risk" in x["validation_status"] for x in r))


if __name__=="__main__":
    unittest.main()
