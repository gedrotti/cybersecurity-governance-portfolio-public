import copy
import sys
import unittest
from datetime import date
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import review


class ReviewTests(unittest.TestCase):
    def setUp(self):
        self.queue, self.assessment = review.build_queue()
        self.decisions = review.rows(review.ROOT / "data" / "sample_decisions.csv")
        self.closures = review.rows(review.ROOT / "data" / "sample_closures.csv")

    def run_review(self, decisions=None, closures=None, **kwargs):
        return review.evaluate(self.queue, self.decisions if decisions is None else decisions, self.closures if closures is None else closures, self.assessment, **kwargs)

    def test_queue_scope(self):
        self.assertEqual(len(self.queue), 15)
        self.assertNotIn("A016", {q["assignment_id"] for q in self.queue})
        flags = {q["assignment_id"]: q["flags"] for q in self.queue}
        for aid in ("A002", "A003", "A005", "A006"):
            self.assertIn("SOD_CONFLICT", flags[aid])
        self.assertEqual(sum(bool(q["flags"]) for q in self.queue), 9)

    def test_sample_metrics(self):
        actions, s = self.run_review()
        self.assertEqual(s["decisions"], {"RETAIN":5,"REVOKE":5,"INVESTIGATE":4,"PENDING":1})
        self.assertEqual(s["decision_coverage_pct"], 93.33)
        self.assertEqual(s["simulated_removals_verified"], 3)
        self.assertEqual(s["revocations_pending"], 2)
        self.assertEqual(s["simulated_revocation_verification_pct"], 60.0)
        self.assertFalse(s["review_cycle_complete"])
        self.assertEqual(len(actions), 15)

    def test_no_auto_approval(self):
        _, s = self.run_review([], [])
        self.assertEqual(s["decisions"]["PENDING"], 15)
        self.assertEqual(s["decision_coverage_pct"], 0)

    def test_stale_snapshot(self):
        d = copy.deepcopy(self.decisions); d[0]["snapshot_id"] = "stale"
        with self.assertRaises(ValueError): self.run_review(d)

    def test_duplicate(self):
        with self.assertRaises(ValueError): self.run_review(self.decisions + [self.decisions[0]])

    def test_unknown_assignment(self):
        d = copy.deepcopy(self.decisions); d[0]["assignment_id"] = "A999"
        with self.assertRaises(ValueError): self.run_review(d)

    def test_unauthorized_reviewer(self):
        d = copy.deepcopy(self.decisions); d[0]["reviewer_id"] = "U001"
        with self.assertRaises(ValueError): self.run_review(d)

    def test_flagged_retention(self):
        d = copy.deepcopy(self.decisions); target = next(x for x in d if x["assignment_id"] == "A002")
        target.update(decision="RETAIN", manager_confirmed="yes")
        with self.assertRaises(ValueError): self.run_review(d)

    def test_unconfirmed_retention(self):
        d = copy.deepcopy(self.decisions); d[0]["manager_confirmed"] = "no"
        with self.assertRaises(ValueError): self.run_review(d)

    def test_missing_rationale(self):
        d = copy.deepcopy(self.decisions); d[0]["rationale"] = ""
        with self.assertRaises(ValueError): self.run_review(d)

    def test_same_verifier_and_operator(self):
        c = copy.deepcopy(self.closures); c[0]["verifier_id"] = c[0]["operator_id"]
        with self.assertRaises(ValueError): self.run_review(closures=c)

    def test_closure_without_revoke(self):
        c = copy.deepcopy(self.closures); c[0]["assignment_id"] = "A001"
        with self.assertRaises(ValueError): self.run_review(closures=c)

    def test_missing_evidence(self):
        c = copy.deepcopy(self.closures); c[0]["evidence_ref"] = ""
        with self.assertRaises(ValueError): self.run_review(closures=c)

    def test_closure_before_decision(self):
        c = copy.deepcopy(self.closures); c[0]["completed_date"] = "2026-12-29"
        with self.assertRaises(ValueError): self.run_review(closures=c)

    def test_overdue_pending(self):
        _, s = self.run_review(evaluated=date(2027,1,13))
        self.assertEqual(s["overdue_reviews"], 1)

    def test_template_blank(self):
        d = {"snapshot_id": self.queue[0]["snapshot_id"], "assignment_id": "A001", "reviewer_id": "R-DIR", "decision": "", "decision_date": "", "manager_confirmed": "", "rationale": ""}
        _, s = self.run_review([d], [])
        self.assertEqual(s["decisions"]["PENDING"], 15)


if __name__ == "__main__":
    unittest.main()
