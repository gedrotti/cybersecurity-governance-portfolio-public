"""Deterministic educational ISMS gap assessment on synthetic inputs."""
import argparse
import csv
import json
from collections import Counter
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REFERENCE_DATE = date(2026, 12, 29)
LEVELS = (("Critical", 20, 15), ("High", 15, 30), ("Medium", 8, 60), ("Low", 1, 90))
FIELDS = ["id", "mapping_type", "reference", "criterion", "applicability", "rationale", "score", "evidence_id", "owner", "likelihood", "impact", "action", "closure_criterion"]


def load_csv(path):
    with Path(path).open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def index(rows, key):
    result = {}
    for row in rows:
        value = row[key]
        if not value.strip() or value in result:
            raise ValueError(f"Missing or duplicate {key}: {value}")
        result[value] = row
    return result


def classify(risk):
    for label, minimum, days in LEVELS:
        if risk >= minimum:
            return label, days
    raise ValueError("Invalid risk")


def assess(criteria, evidence, reference_date=REFERENCE_DATE):
    index(criteria, "id")
    ev = index(evidence, "evidence_id")
    for e in evidence:
        if e["kind"] not in {"Mock scenario", "Mock repeated evidence", "Offline artifact"} or not e["observation"].strip():
            raise ValueError("Invalid evidence record")
    assessed, gaps, applicability, seeds = [], [], [], []
    counts = Counter()
    for row in criteria:
        if any(k not in row for k in FIELDS):
            raise ValueError("Missing field")
        if not all(row[k].strip() for k in ("reference","criterion","rationale","owner","action","closure_criterion")):
            raise ValueError(f"{row['id']}: missing scope, ownership or treatment")
        if row["mapping_type"] not in {"Clause", "Annex A"} or row["applicability"] not in {"Applicable","Excluded"}:
            raise ValueError("Invalid mapping or applicability")
        is_annex = row["mapping_type"] == "Annex A"
        if row["applicability"] == "Excluded":
            if not is_annex or any(row[k] for k in ("score","evidence_id","likelihood","impact")):
                raise ValueError("Invalid exclusion")
            counts["excluded"] += 1
            state = "Excluded"
        else:
            counts["applicable"] += 1
            likelihood, impact = int(row["likelihood"]), int(row["impact"])
            if not (1 <= likelihood <= 5 and 1 <= impact <= 5):
                raise ValueError("Invalid risk assumptions")
            risk = likelihood * impact
            priority, days = classify(risk)
            if not row["score"]:
                if row["evidence_id"]:
                    raise ValueError("Unknown assessment must not assert evidence")
                counts["unknown"] += 1
                state = "Unknown"
                score = None
            else:
                score = int(row["score"])
                if score not in range(4) or row["evidence_id"] not in ev:
                    raise ValueError("Invalid score or missing evidence")
                if score == 3 and ev[row["evidence_id"]]["kind"] != "Mock repeated evidence":
                    raise ValueError("Score 3 requires repeated scenario evidence")
                assessed.append(score)
                state = {0:"Absent",1:"Designed",2:"Partial",3:"Target met (synthetic)"}[score]
            if score is None or score < 3:
                gap = {
                    "id":row["id"],"criterion":row["criterion"],"state":state,
                    "score":row["score"],"gap_to_target":"" if score is None else 3-score,
                    "owner":row["owner"],"likelihood_assumed":likelihood,"impact_assumed":impact,
                    "priority_score":risk,"priority":priority,"task_type":"Collect evidence" if score is None else "Remediate",
                    "target_date":(reference_date+timedelta(days=days)).isoformat(),
                    "action":row["action"],"closure_criterion":row["closure_criterion"],"status":"Open"
                }
                gaps.append(gap)
                seeds.append({
                    "risk_id":"R-"+row["id"],"source_check":row["id"],"scenario":"Potential weakness: "+row["criterion"],
                    "condition":state,"owner":row["owner"],"likelihood_assumed":likelihood,
                    "impact_assumed":impact,"priority_score":risk,"priority":priority,
                    "treatment_proposed":row["action"],"validation_status":"Hypothesis; not approved residual risk"
                })
        if is_annex:
            applicability.append({k:row[k] for k in ("id","reference","criterion","applicability","rationale","owner","evidence_id")} | {"implementation_state":state})
    gaps.sort(key=lambda x:(-x["priority_score"],x["id"]))
    seeds.sort(key=lambda x:(-x["priority_score"],x["risk_id"]))
    applicable = counts["applicable"]
    scored = len(assessed)
    summary = {
        "snapshot_date":reference_date.isoformat(),"total_checks":len(criteria),"applicable":applicable,
        "excluded":counts["excluded"],"assessed":scored,"unknown":counts["unknown"],
        "evidence_coverage_pct":round(scored/applicable*100,2) if applicable else None,
        "sample_maturity_pct":round(sum(assessed)/(3*scored)*100,2) if scored else None,
        "score_counts":{str(i):assessed.count(i) for i in range(4)},
        "target_met_synthetic":assessed.count(3),"remediation_gaps":sum(g["task_type"]=="Remediate" for g in gaps),
        "evidence_requests":counts["unknown"],"open_tasks":len(gaps),
        "priority_counts":{label:sum(g["priority"]==label for g in gaps) for label,_,_ in LEVELS},
        "annex_sample_entries":len(applicability),"risk_seed_count":len(seeds),
        "synthetic":True,"certification_claim":False
    }
    return summary,gaps,applicability,seeds


def write_csv(path, records, fields):
    with path.open("w", encoding="utf-8", newline="") as handle:
        w=csv.DictWriter(handle,fieldnames=fields,lineterminator="\n")
        w.writeheader();w.writerows(records)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out",type=Path,required=True)
    args=p.parse_args()
    try:
        summary,gaps,applicability,seeds=assess(load_csv(ROOT/"data"/"assessment.csv"),load_csv(ROOT/"data"/"evidence.csv"))
        args.out.mkdir(parents=True,exist_ok=False)
        (args.out/"summary.json").write_text(json.dumps(summary,indent=2)+"\n",encoding="utf-8")
        write_csv(args.out/"remediation.csv",gaps,["id","criterion","state","score","gap_to_target","owner","likelihood_assumed","impact_assumed","priority_score","priority","task_type","target_date","action","closure_criterion","status"])
        write_csv(args.out/"annex_applicability_sample.csv",applicability,["id","reference","criterion","applicability","rationale","owner","evidence_id","implementation_state"])
        write_csv(args.out/"risk_seeds.csv",seeds,["risk_id","source_check","scenario","condition","owner","likelihood_assumed","impact_assumed","priority_score","priority","treatment_proposed","validation_status"])
        print(json.dumps(summary,indent=2))
    except (ValueError,KeyError,OSError) as exc:
        p.exit(2,f"Assessment failed: {exc}\n")


if __name__=="__main__":
    main()
