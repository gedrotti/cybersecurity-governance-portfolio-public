"""Offline, deterministic validation of the fictional IAM governance sample."""
import csv
import json
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AS_OF = date(2026, 12, 29)


def read_rows(name):
    with (ROOT / "data" / name).open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def index(rows, key):
    result = {}
    for row in rows:
        value = row[key]
        if not value or value in result:
            raise ValueError(f"Missing or duplicate {key}: {value}")
        result[value] = row
    return result


def parse_day(value):
    return date.fromisoformat(value) if value else None


def assess(roles, identities, assignments, rules, as_of=AS_OF):
    role_map = index(roles, "role_id")
    identity_map = index(identities, "identity_id")
    index(assignments, "assignment_id")
    index(rules, "rule_id")
    for role in roles:
        if not role["owner"] or int(role["review_interval_days"]) <= 0:
            raise ValueError("Invalid role ownership or cadence")
    for assignment in assignments:
        if assignment["status"] not in {"Active", "Revoked"}:
            raise ValueError("Unknown assignment status")
    for rule in rules:
        if rule["role_a"] == rule["role_b"] or not {rule["role_a"], rule["role_b"]} <= role_map.keys():
            raise ValueError("Invalid SoD role pair")
    findings = []
    active = [a for a in assignments if a["status"] == "Active"]
    grants = defaultdict(set)

    def add(code, severity, identity, subject):
        findings.append(dict(code=code, severity=severity, identity_id=identity, subject=subject))

    for a in active:
        aid, uid, rid = a["assignment_id"], a["identity_id"], a["role_id"]
        person, role = identity_map.get(uid), role_map.get(rid)
        if person is None:
            add("ORPHAN_IDENTITY", "High", uid, aid)
        if role is None:
            add("UNKNOWN_ROLE", "High", uid, aid)
        if role is None or person is None:
            continue
        grants[uid].add(rid)
        grant, expiry, review = map(parse_day, (a["grant_date"], a["expiry_date"], a["last_review_date"]))
        start, end = map(parse_day, (person["start_date"], person["end_date"]))
        if person["status"] != "Active" or (end is not None and end <= as_of):
            add("INACTIVE_IDENTITY_ACCESS", "Critical", uid, aid)
        if not grant or grant > as_of or grant < start:
            add("INVALID_GRANT_DATE", "High", uid, aid)
        depts = role["allowed_departments"].split("|")
        if ("*" not in depts and person["department"] not in depts) or person["worker_type"] not in role["allowed_worker_types"].split("|"):
            add("INELIGIBLE_ROLE", "High", uid, aid)
        if expiry is not None and expiry <= as_of:
            add("EXPIRED_GRANT", "Critical" if role["risk"] == "Privileged" else "High", uid, aid)
        max_days = role["max_grant_days"]
        if max_days and (not grant or not expiry or not 0 < (expiry - grant).days <= int(max_days)):
            add("INVALID_GRANT_DURATION", "High", uid, aid)
        if not review or review > as_of or (grant and review < grant):
            add("MISSING_OR_INVALID_REVIEW", "Medium", uid, aid)
        elif (as_of - review).days > int(role["review_interval_days"]):
            add("OVERDUE_REVIEW", "Medium", uid, aid)

    for uid, role_ids in sorted(grants.items()):
        for rule in rules:
            if {rule["role_a"], rule["role_b"]} <= role_ids:
                add("SOD_CONFLICT", rule["risk"], uid, rule["rule_id"])

    findings.sort(key=lambda f: ({"Critical": 0, "High": 1, "Medium": 2, "Low": 3}[f["severity"]], f["identity_id"], f["code"], f["subject"]))
    return {
        "as_of": as_of.isoformat(),
        "identity_records": len(identities),
        "catalog_roles": len(roles),
        "assignment_records": len(assignments),
        "active_assignments": len(active),
        "sod_rules": len(rules),
        "finding_count": len(findings),
        "affected_identity_ids": len({f["identity_id"] for f in findings}),
        "findings_by_severity": dict(Counter(f["severity"] for f in findings)),
        "findings": findings,
    }


def run():
    return assess(*(read_rows(n) for n in ("roles.csv", "identities.csv", "assignments.csv", "sod_rules.csv")))


if __name__ == "__main__":
    print(json.dumps(run(), indent=2))
