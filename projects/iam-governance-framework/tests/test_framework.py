import importlib.util
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("validator", Path(__file__).resolve().parents[1] / "src" / "validate_framework.py")
validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validator)


class FrameworkTests(unittest.TestCase):
    def test_expected_findings(self):
        result = validator.run()
        actual = {(f["code"], f["identity_id"], f["subject"]) for f in result["findings"]}
        expected = {
            ("SOD_CONFLICT", "U001", "SOD-01"),
            ("OVERDUE_REVIEW", "U002", "A004"),
            ("INELIGIBLE_ROLE", "U003", "A006"),
            ("SOD_CONFLICT", "U003", "SOD-02"),
            ("EXPIRED_GRANT", "U004", "A007"),
            ("INELIGIBLE_ROLE", "U005", "A009"),
            ("INACTIVE_IDENTITY_ACCESS", "U006", "A010"),
            ("ORPHAN_IDENTITY", "U999", "A015"),
        }
        self.assertEqual(actual, expected)
        self.assertEqual(result["finding_count"], len(expected))

    def test_counts(self):
        result = validator.run()
        self.assertEqual(result["active_assignments"], 15)
        self.assertEqual(result["affected_identity_ids"], 6 + 1)
        self.assertEqual(result["findings_by_severity"], {"Critical": 2, "High": 5, "Medium": 1})

    def test_duplicate_rejected(self):
        roles = validator.read_rows("roles.csv")
        with self.assertRaises(ValueError):
            validator.index(roles + [roles[0]], "role_id")

    def test_revoked_assignment_not_flagged(self):
        self.assertFalse(any(f["subject"] == "A016" for f in validator.run()["findings"]))

    def test_review_boundary(self):
        result = validator.run()
        self.assertFalse(any(f["subject"] == "A013" for f in result["findings"]))

    def test_unknown_status_rejected(self):
        roles, identities, assignments, rules = (validator.read_rows(n) for n in ("roles.csv", "identities.csv", "assignments.csv", "sod_rules.csv"))
        assignments[0]["status"] = "Unexpected"
        with self.assertRaises(ValueError):
            validator.assess(roles, identities, assignments, rules)

    def test_unknown_role_flagged(self):
        roles, identities, assignments, rules = (validator.read_rows(n) for n in ("roles.csv", "identities.csv", "assignments.csv", "sod_rules.csv"))
        assignments[0]["role_id"] = "UNKNOWN"
        self.assertIn("UNKNOWN_ROLE", [f["code"] for f in validator.assess(roles, identities, assignments, rules)["findings"]])

    def test_clean_subset(self):
        roles, identities, assignments, rules = (validator.read_rows(n) for n in ("roles.csv", "identities.csv", "assignments.csv", "sod_rules.csv"))
        clean = [a for a in assignments if a["assignment_id"] in {"A001", "A002", "A005", "A008", "A011", "A012", "A013", "A014", "A016"}]
        self.assertEqual(validator.assess(roles, identities, clean, rules)["finding_count"], 0)


if __name__ == "__main__":
    unittest.main()
