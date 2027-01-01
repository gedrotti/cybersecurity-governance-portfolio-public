"""Assess synthetic third-party assurance; outputs are recommendations, not approvals."""
import argparse
import csv
import json
from pathlib import Path
from collections import Counter

BASE = Path(__file__).resolve().parents[1]
DATA = BASE / "data"
RISK = BASE.parent / "cybersecurity-risk-dashboard" / "reports/sample/risk_register.csv"
STATES = {"Pass": 1, "Partial": .5, "Fail": 0, "Unknown": None}
GATES = {"Q02", "Q03", "Q04", "Q07"}


def read(path):
    with path.open(newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def unique(rows, key):
    d = {key(r): r for r in rows}
    if len(d) != len(rows) or not d or any(not all(k) if isinstance(k, tuple) else not k for k in d):
        raise ValueError("Missing or duplicate key")
    return d


def yes(s,k):
    if s[k] not in ("yes","no"):
        raise ValueError("Invalid supplier flag")
    return s[k] == "yes"


def tier(s):
    flags = {k:yes(s,k) for k in ("critical_service","privileged_access","personal_data","processor_assumed")}
    if flags["processor_assumed"] and not flags["personal_data"]:
        raise ValueError("Processor scope inconsistent")
    return "Critical" if flags["critical_service"] or flags["privileged_access"] else "High" if flags["personal_data"] else "Standard"


def applicable(s,q):
    mapping={"all":True,"privileged":yes(s,"privileged_access"),"critical":yes(s,"critical_service"),
             "personal":yes(s,"personal_data"),"processor":yes(s,"processor_assumed")}
    if q["applicability"] not in mapping:
        raise ValueError("Unknown applicability rule")
    return mapping[q["applicability"]]


def assess(data=DATA, risk=RISK):
    suppliers=unique(read(data/"suppliers.csv"),lambda r:r["supplier_id"])
    questions=unique(read(data/"questionnaire.csv"),lambda r:r["question_id"])
    responses=unique(read(data/"responses.csv"),lambda r:(r["supplier_id"],r["question_id"]))
    risks=unique(read(risk),lambda r:r["id"])
    if "R-G15" not in risks or risks["R-G15"]["validation"] != "Unvalidated hypothesis":
        raise ValueError("Expected risk dashboard hypothesis unavailable")
    for q in questions.values():
        if int(q["weight"]) not in (1,2,3) or not q["treatment"].strip():
            raise ValueError("Invalid question")
    if not GATES <= questions.keys():
        raise ValueError("Missing gate question")
    expected={(sid,qid) for sid,s in suppliers.items() for qid,q in questions.items() if applicable(s,q)}
    if set(responses) != expected:
        raise ValueError("Missing or out-of-scope response")
    refs=[r["evidence_id"] for r in responses.values() if r["evidence_id"]]
    if len(refs)!=len(set(refs)):
        raise ValueError("Duplicate evidence ID")
    summaries,actions=[],[]
    for sid,s in sorted(suppliers.items()):
        t=tier(s)
        if s["source_risk"]!="R-G15" or not s["owner"].strip():
            raise ValueError("Missing source or owner")
        total=assessed=earned=unknown=0
        gates=[]
        for qid,q in sorted(questions.items()):
            if not applicable(s,q):
                continue
            r=responses[(sid,qid)]
            state=r["response"]
            if state not in STATES or bool(r["evidence_id"]) != (state!="Unknown") or not r["scenario_observation"].strip():
                raise ValueError("Invalid response/evidence")
            weight=int(q["weight"])
            total+=weight
            if state=="Unknown":
                unknown+=1
            else:
                assessed+=weight
                earned+=weight*STATES[state]
            # Incident gate only for critical tier; other applicable gates always gate.
            gate=qid in GATES and (qid!="Q03" or t=="Critical")
            if gate and state!="Pass":
                gates.append(qid)
            if state!="Pass":
                actions.append(dict(supplier_id=sid,source_risk=s["source_risk"],question_id=qid,
                    domain=q["domain"],response=state,evidence_id=r["evidence_id"],owner=s["owner"],
                    gate="yes" if gate else "no",action=("Collect evidence: "+q["evidence_requested"]) if state=="Unknown" else q["treatment"],
                    closure="Obtain and independently review scoped evidence: "+q["evidence_requested"],status="Open"))
        if not total:
            raise ValueError("No applicable questions")
        coverage=100*assessed/total
        score=100*earned/assessed if assessed else None
        if gates or coverage<80 or score is None or score<70:
            decision="Hold / escalate"
        elif coverage<100 or score<100:
            decision="Conditional review"
        else:
            decision="Eligible for approval review"
        summaries.append(dict(supplier_id=sid,name=s["name"],service=s["service"],owner=s["owner"],tier=t,
            source_risk=s["source_risk"],applicable_questions=sum(1 for q in questions.values() if applicable(s,q)),
            unknown_questions=unknown,coverage_pct=round(coverage,2),assessed_control_score_pct=None if score is None else round(score,2),
            gate_failures=";".join(gates),recommendation=decision,review_interval_days={"Critical":90,"High":180,"Standard":365}[t],
            approval="Not approved",residual_risk="Not assessed"))
    return summaries,actions


def metrics(rows,actions):
    return dict(snapshot="2026-12-29",suppliers=len(rows),tiers=dict(Counter(r["tier"] for r in rows)),
                recommendations=dict(Counter(r["recommendation"] for r in rows)),open_actions=len(actions),
                evidence_requests=sum(a["response"]=="Unknown" for a in actions),blocked_gates=sum(a["gate"]=="yes" for a in actions),
                approved_suppliers=0,source_risk="R-G15",synthetic=True)


def write_csv(path,rows):
    with path.open("w",newline="",encoding="utf-8") as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys(),lineterminator="\n");w.writeheader();w.writerows(rows)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--data",type=Path,default=DATA);p.add_argument("--risk",type=Path,default=RISK)
    p.add_argument("--out",type=Path,required=True);args=p.parse_args()
    rows,actions=assess(args.data,args.risk)
    args.out.mkdir(parents=True,exist_ok=False)
    write_csv(args.out/"supplier_assessments.csv",rows)
    if actions:
        write_csv(args.out/"treatment_actions.csv",actions)
    (args.out/"summary.json").write_text(json.dumps(metrics(rows,actions),indent=2)+"\n",encoding="utf-8")


if __name__=="__main__":
    main()
