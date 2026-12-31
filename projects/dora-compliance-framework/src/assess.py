"""Synthetic DORA readiness analysis; no classification or transmission to regulators."""
import argparse,csv,json,calendar
from collections import Counter,defaultdict
from datetime import datetime,timedelta
from pathlib import Path
BASE=Path(__file__).resolve().parents[1]
DATA=BASE/"data"
STATES={"Supported":2,"Partial":1,"Gap":0,"Unknown":None}
REFS={"5","6","8","9","10","11-12","13-14","17","18","19-20","24-25","26-27","28(1)-(2)","28(3)","29-30","45"}

def read(p):
    with p.open(newline="",encoding="utf-8") as f:return list(csv.DictReader(f))
def unique(rows,key):
    d={r[key]:r for r in rows}
    if len(d)!=len(rows) or not d or "" in d:raise ValueError("Missing/duplicate ID")
    return d
def utc(v):
    if v is None:return None
    d=datetime.fromisoformat(v)
    if d.tzinfo is None or d.utcoffset()!=timedelta(0):raise ValueError("UTC required")
    return d
def month_after(d):
    y,m=(d.year+1,1) if d.month==12 else (d.year,d.month+1)
    return d.replace(year=y,month=m,day=min(d.day,calendar.monthrange(y,m)[1]))
def timeline(i):
    a,c,n,m,u=map(utc,(i["aware"],i["classified"],i["initial"],i["intermediate"],i["updated"]))
    if not a:raise ValueError("Missing awareness")
    if i["classification"]=="undetermined":
        if any(x is not None for x in (c,n,m,u)):raise ValueError("Inconsistent classification")
        return dict(id=i["id"],status="Escalate for RTS classification; no legal clock conclusion",initial_due=None,intermediate_due=None,final_due=None,simulation_only=True)
    if i["classification"]!="major_assumed" or not all((c,n,m)) or not a<=c<=n<=m or (u and u<m):raise ValueError("Invalid scenario chronology")
    # 2025/301 Art. 5(2): later classification exception.
    late_class=c>a+timedelta(hours=24)
    initial=c+timedelta(hours=4) if late_class else min(c+timedelta(hours=4),a+timedelta(hours=24))
    intermediate=n+timedelta(hours=72)
    return dict(id=i["id"],status="Major assumed; no notices sent",late_classification_exception=late_class,
                initial_due=initial.isoformat(),initial_late=n>initial,
                intermediate_due=intermediate.isoformat(),intermediate_late=m>intermediate,
                final_due=month_after(u or m).isoformat(),simulation_only=True)

def assess(data=DATA,portfolio=BASE.parent):
    scope=json.loads((data/"scope.json").read_text())
    if scope["synthetic"] is not True or scope["member_state_verified"] is not False or scope["tlpt_designation_verified"] is not False:raise ValueError("Fictional scope only")
    prior=[json.loads((portfolio/p/"reports/sample/summary.json").read_text()) for p in ("third-party-risk-assessment","nis2-compliance-assessment")]
    if not all(x["synthetic"] is True for x in prior) or prior[0]["suppliers"]!=6 or prior[1]["sample_checks"]!=15:raise ValueError("Prior model changed; review")
    rows=list(unique(read(data/"assessment.csv"),"id").values())
    if len(rows)!=len(REFS) or {r["reference"] for r in rows}!=REFS:raise ValueError("Mapping mismatch")
    actions=[]
    for r in rows:
        s=r["status"]
        if s not in STATES or not all(r[k].strip() for k in ("theme","owner","evidence_note","action","closure")) or r["priority"] not in ({"None"} if s=="Supported" else {"Critical","High","Medium","Low"}):raise ValueError("Invalid assessment")
        if s!="Supported":actions.append(dict(**r,task_type="Collect evidence" if s=="Unknown" else "Remediate",task_status="Open"))
    contracts=list(unique(read(data/"ict_contracts.csv"),"contract_id").values())
    providers={};functions={};critical=defaultdict(set)
    for r in contracts:
        p,f=r["provider_id"],r["function_id"]
        if not all(r[k].strip() for k in ("provider_id","provider_name","function_id","function_name","service","owner")) or r["critical_or_important"] not in ("yes","no") or r["exit_plan_evidence"] not in ("missing","partial","present_fixture") or r["legal_review"]!="pending":raise ValueError("Invalid register")
        if p in providers and providers[p]!=r["provider_name"]:raise ValueError("Provider mismatch")
        fdata=(r["function_name"],r["critical_or_important"])
        if f in functions and functions[f]!=fdata:raise ValueError("Function mismatch")
        providers[p]=r["provider_name"];functions[f]=fdata
        if r["critical_or_important"]=="yes":critical[p].add(f)
    flags=[dict(provider_id=p,distinct_critical_functions=len(fs),function_ids=";".join(sorted(fs)),status="Review concentration; not a regulatory finding") for p,fs in sorted(critical.items()) if len(fs)>1]
    plan=list(unique(read(data/"test_plan.csv"),"test_id").values())
    if {r["function_id"] for r in plan}!=set(functions) or any(r["status"]!="Planned" or not r["acceptance_criterion"].strip() or not r["owner"].strip() for r in plan):raise ValueError("Testing plan not complete or improperly marked")
    incidents=list(unique(json.loads((data/"incidents.json").read_text()),"id").values())
    times=[timeline(i) for i in incidents]
    counts=Counter(r["status"] for r in rows);n=len(rows)-counts["Unknown"]
    summary=dict(snapshot=scope["snapshot"],checks=len(rows),counts={k:counts[k] for k in STATES},
        evidence_coverage_pct=round(100*n/len(rows),2),
        sample_readiness_index_pct=round(100*sum(STATES[r["status"]] or 0 for r in rows)/(2*n),2) if n else None,
        open_actions=len(actions),evidence_requests=counts["Unknown"],action_priorities=dict(Counter(r["priority"] for r in actions)),
        contracts=len(contracts),providers=len(providers),critical_support_contracts=sum(r["critical_or_important"]=="yes" for r in contracts),
        concentration_flags=len(flags),planned_tests=len(plan),executed_resilience_tests=0,incident_scenarios=len(times),
        actual_notifications=0,official_register_validated=False,legal_compliance_claim=False,synthetic=True)
    return actions,flags,times,summary

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--data",type=Path,default=DATA);p.add_argument("--portfolio",type=Path,default=BASE.parent);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
    actions,flags,times,summary=assess(a.data,a.portfolio);a.out.mkdir(parents=True,exist_ok=False)
    for fname,rows in (("remediation.csv",actions),("concentration_flags.csv",flags)):
        if rows:
            with (a.out/fname).open("w",newline="",encoding="utf-8") as f:
                w=csv.DictWriter(f,fieldnames=rows[0].keys(),lineterminator="\n");w.writeheader();w.writerows(rows)
    for fname,obj in (("summary.json",summary),("incident_timelines.json",times)):
        (a.out/fname).write_text(json.dumps(obj,indent=2)+"\n",encoding="utf-8")
if __name__=="__main__":main()
