"""Offline access certification workflow for synthetic IAM governance inputs."""
import argparse
import csv
import hashlib
import importlib.util
import json
from collections import Counter, defaultdict
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FRAMEWORK = ROOT.parent / "iam-governance-framework"
AS_OF = date(2026, 12, 29)
EVALUATED = date(2027, 1, 5)
VERSION = "1.0"
REVIEWERS = {"Directory Owner": "R-DIR", "Finance Owner": "R-FIN",
             "Procurement Owner": "R-PROC", "Service Desk Owner": "R-ITSM",
             "Security Governance": "R-GRC"}
DECISION_FIELDS = ["snapshot_id", "assignment_id", "reviewer_id", "decision", "decision_date", "manager_confirmed", "rationale"]
CLOSURE_FIELDS = ["snapshot_id", "assignment_id", "operator_id", "verifier_id", "completed_date", "verified_date", "evidence_ref"]
QUEUE_FIELDS = ["snapshot_id", "assignment_id", "identity_id", "role_id", "reviewer_id", "decision_due", "priority", "flags"]
ACTION_FIELDS = ["snapshot_id", "assignment_id", "identity_id", "role_id", "reviewer_id", "decision", "status", "decision_due", "priority", "flags", "rationale", "decision_date", "operator_id", "verifier_id", "completed_date", "verified_date", "evidence_ref"]
INPUTS = ("roles.csv", "identities.csv", "assignments.csv", "sod_rules.csv")


def rows(path):
    with Path(path).open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def unique(items, field):
    result = {}
    for item in items:
        key = item[field]
        if not key or key in result:
            raise ValueError(f"Missing or duplicate {field}: {key}")
        result[key] = item
    return result


def load_validator(framework):
    script = framework / "src" / "validate_framework.py"
    spec = importlib.util.spec_from_file_location("iam_governance_validator", script)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def weekday_due(start, n=10):
    result = start
    while n:
        result += timedelta(days=1)
        if result.weekday() < 5:
            n -= 1
    return result


def build_queue(framework=FRAMEWORK, as_of=AS_OF):
    framework = Path(framework)
    digest = hashlib.sha256()
    digest.update(f"{VERSION}|{as_of.isoformat()}".encode())
    for name in INPUTS:
        digest.update(name.encode() + b"\0" + (framework / "data" / name).read_bytes())
    digest.update((framework / "src" / "validate_framework.py").read_bytes())
    digest.update(Path(__file__).read_bytes())
    snapshot = digest.hexdigest()
    roles, identities, assignments, rules = [rows(framework / "data" / n) for n in INPUTS]
    role_map = unique(roles, "role_id")
    rule_map = unique(rules, "rule_id")
    active = [a for a in assignments if a["status"] == "Active"]
    assessment = load_validator(framework).assess(roles, identities, assignments, rules, as_of)
    flags = defaultdict(list)
    for finding in assessment["findings"]:
        if finding["code"] == "SOD_CONFLICT":
            rule = rule_map[finding["subject"]]
            targets = [a["assignment_id"] for a in active if a["identity_id"] == finding["identity_id"] and a["role_id"] in {rule["role_a"], rule["role_b"]}]
        else:
            targets = [finding["subject"]]
        for aid in targets:
            flags[aid].append((finding["severity"], finding["code"] + ":" + finding["subject"]))
    ranks = {"Critical": 0, "High": 1, "Medium": 2, "Low": 3, "Routine": 4}
    queue = []
    for a in sorted(active, key=lambda x: x["assignment_id"]):
        role = role_map.get(a["role_id"], {})
        owner = role.get("owner", "Security Governance")
        if owner not in REVIEWERS:
            raise ValueError(f"No reviewer mapping for owner {owner}")
        observed = flags[a["assignment_id"]]
        queue.append(dict(snapshot_id=snapshot, assignment_id=a["assignment_id"], identity_id=a["identity_id"], role_id=a["role_id"], reviewer_id=REVIEWERS[owner], decision_due=weekday_due(as_of).isoformat(), priority=min((x[0] for x in observed), key=ranks.get, default="Routine"), flags=";".join(sorted({x[1] for x in observed}))))
    return queue, assessment


def check_date(value, earliest, latest, field):
    day = date.fromisoformat(value)
    if not earliest <= day <= latest:
        raise ValueError(f"{field} outside accepted interval")
    return day


def evaluate(queue, decisions, closures, assessment, as_of=AS_OF, evaluated=EVALUATED):
    if evaluated < as_of:
        raise ValueError("Evaluation precedes snapshot")
    tasks = unique(queue, "assignment_id")
    submitted = unique(decisions, "assignment_id")
    evidence = unique(closures, "assignment_id")
    if not submitted.keys() <= tasks.keys() or not evidence.keys() <= tasks.keys():
        raise ValueError("Unknown assignment in decisions or closures")
    results = []
    for aid, task in tasks.items():
        d = submitted.get(aid)
        c = evidence.get(aid)
        record = dict(task, decision="PENDING", status="PENDING_REVIEW", rationale="", decision_date="", operator_id="", verifier_id="", completed_date="", verified_date="", evidence_ref="")
        if d:
            if d["snapshot_id"] != task["snapshot_id"]:
                raise ValueError(f"{aid}: stale decision snapshot")
            choice = d["decision"].strip()
            if not choice and not any(d[k].strip() for k in ("decision_date", "manager_confirmed", "rationale")):
                d = None
            else:
                if choice not in {"RETAIN", "REVOKE", "INVESTIGATE"}:
                    raise ValueError(f"{aid}: invalid decision")
                if d["reviewer_id"] != task["reviewer_id"] or d["reviewer_id"] == task["identity_id"]:
                    raise ValueError(f"{aid}: unauthorized or self reviewer")
                decision_date = check_date(d["decision_date"], as_of, evaluated, "decision_date")
                if not d["rationale"].strip():
                    raise ValueError(f"{aid}: rationale required")
                if choice == "RETAIN" and (task["flags"] or d["manager_confirmed"] != "yes"):
                    raise ValueError(f"{aid}: flagged or unconfirmed retention")
                record.update(decision=choice, rationale=d["rationale"], decision_date=d["decision_date"], status={"RETAIN": "RETAIN_ATTESTED", "REVOKE": "REVOKE_PENDING", "INVESTIGATE": "INVESTIGATION_OPEN"}[choice])
        if c:
            if record["decision"] != "REVOKE" or c["snapshot_id"] != task["snapshot_id"]:
                raise ValueError(f"{aid}: closure requires matching revocation decision")
            if not c["operator_id"].strip() or not c["verifier_id"].strip() or c["operator_id"] == c["verifier_id"] or c["verifier_id"] in {task["identity_id"], task["reviewer_id"]}:
                raise ValueError(f"{aid}: independent verifier required")
            complete = check_date(c["completed_date"], date.fromisoformat(record["decision_date"]), evaluated, "completed_date")
            check_date(c["verified_date"], complete, evaluated, "verified_date")
            if not c["evidence_ref"].startswith("SYNTHETIC-") or len(c["evidence_ref"]) <= len("SYNTHETIC-"):
                raise ValueError(f"{aid}: synthetic evidence reference required")
            record.update({k: c[k] for k in ("operator_id", "verifier_id", "completed_date", "verified_date", "evidence_ref")})
            record["status"] = "SIMULATED_REMOVAL_VERIFIED"
        if record["status"] == "PENDING_REVIEW" and evaluated > date.fromisoformat(task["decision_due"]):
            record["status"] = "OVERDUE_REVIEW"
        results.append(record)
    counts = Counter(r["decision"] for r in results)
    statuses = Counter(r["status"] for r in results)
    total = len(results)
    decided = total - counts["PENDING"]
    revocations = counts["REVOKE"]
    verified = statuses["SIMULATED_REMOVAL_VERIFIED"]
    summary = dict(snapshot_date=as_of.isoformat(), evaluation_date=evaluated.isoformat(), active_assignments=total, source_findings=assessment["finding_count"], flagged_assignments=sum(bool(r["flags"]) for r in results), decisions={k: counts[k] for k in ("RETAIN", "REVOKE", "INVESTIGATE", "PENDING")}, decision_coverage_pct=round(100*decided/total,2) if total else None, simulated_removals_verified=verified, revocations_pending=statuses["REVOKE_PENDING"], simulated_revocation_verification_pct=round(100*verified/revocations,2) if revocations else None, overdue_reviews=statuses["OVERDUE_REVIEW"], status_counts=dict(statuses), review_cycle_complete=all(r["status"] in {"RETAIN_ATTESTED", "SIMULATED_REMOVAL_VERIFIED"} for r in results) if total else False, synthetic=True)
    return results, summary


def write_csv(path, items, fields):
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows({k: item.get(k, "") for k in fields} for item in items)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--framework", type=Path, default=FRAMEWORK)
    sub = parser.add_subparsers(dest="command", required=True)
    for command in ("queue", "evaluate"):
        p = sub.add_parser(command)
        p.add_argument("--out", type=Path, required=True)
        if command == "evaluate":
            p.add_argument("--decisions", type=Path, required=True)
            p.add_argument("--closures", type=Path, required=True)
    args = parser.parse_args()
    try:
        queue, assessment = build_queue(args.framework)
        if args.command == "evaluate":
            records, summary = evaluate(queue, rows(args.decisions), rows(args.closures), assessment)
        args.out.mkdir(parents=True, exist_ok=False)
        write_csv(args.out / "review_queue.csv", queue, QUEUE_FIELDS)
        if args.command == "queue":
            write_csv(args.out / "decision_template.csv", queue, DECISION_FIELDS)
        else:
            write_csv(args.out / "action_register.csv", records, ACTION_FIELDS)
            write_csv(args.out / "open_actions.csv", [r for r in records if r["status"] not in {"RETAIN_ATTESTED", "SIMULATED_REMOVAL_VERIFIED"}], ACTION_FIELDS)
            (args.out / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
            print(json.dumps(summary, indent=2))
    except (ValueError, KeyError, OSError) as exc:
        parser.exit(2, f"Validation failed: {exc}\n")


if __name__ == "__main__":
    main()
