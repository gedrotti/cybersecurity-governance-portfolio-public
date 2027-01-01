"""Directive-level synthetic readiness model; does not send notifications."""
import argparse,csv,json,calendar
from collections import Counter
from datetime import datetime,timedelta,timezone
from pathlib import Path

BASE=Path(__file__).resolve().parents[1]
DATA=BASE/"data"
REFS=["20(1)","20(2)"]+[f"21(2)({c})" for c in "abcdefghij"]+["23(1)-(3)","23(4)(a)-(b)","23(4)(c)-(e)"]
STATES={"Supported":2,"Partial":1,"Gap":0,"Unknown":None}

def utc(value):
    if not value:return None
    d=datetime.fromisoformat(value)
    if d.tzinfo is None or d.utcoffset()!=timedelta(0):raise ValueError("UTC timestamps required")
    return d.astimezone(timezone.utc)

def month_after(d):
    y,m=(d.year+1,1) if d.month==12 else (d.year,d.month+1)
    return d.replace(year=y,month=m,day=min(d.day,calendar.monthrange(y,m)[1]))

def timeline(i):
    state=i["significance"]
    if state=="undetermined":
        if any(i[k] is not None for k in ("aware_utc","notification_utc","ongoing_at_final_due","handled_utc")):raise ValueError("Unclassified event cannot assert reporting dates")
        return dict(id=i["id"],status="Escalate for significance assessment; no deadline inferred",early_warning=None,notification_due=None,notification_late=None,initial_final_due=None,progress_due=None,final_after_handling=None,simulation_only=True)
    if state!="significant" or type(i["ongoing_at_final_due"]) is not bool:raise ValueError("Invalid scenario")
    a,n,h=map(utc,(i["aware_utc"],i["notification_utc"],i["handled_utc"]))
    if a is None or n is None or n<a:raise ValueError("Invalid awareness/notification ordering")
    final=month_after(n);ongoing=i["ongoing_at_final_due"]
    if ongoing and h is not None and h<=final:raise ValueError("Handling must follow initial final due for ongoing scenario")
    if not ongoing and h is not None and h>final:raise ValueError("Inconsistent handling")
    return dict(id=i["id"],status="Illustrative significant incident; no notification sent",
        early_warning=(a+timedelta(hours=24)).isoformat(),notification_due=(a+timedelta(hours=72)).isoformat(),
        notification_late=n>a+timedelta(hours=72),initial_final_due=final.isoformat(),
        progress_due=final.isoformat() if ongoing else None,final_after_handling=month_after(h).isoformat() if ongoing and h else None,simulation_only=True)

def assessment(data=DATA,portfolio=BASE.parent):
    scope=json.loads((data/"scope.json").read_text())
    if scope["synthetic"] is not True or scope["national_law_verified"] is not False:raise ValueError("Scope must remain fictional and unverified nationally")
    with (data/"assessment.csv").open(newline="",encoding="utf-8") as f:rows=list(csv.DictReader(f))
    if len(rows)!=len(REFS) or set(r["reference"] for r in rows)!=set(REFS) or len({r["id"] for r in rows})!=len(rows):raise ValueError("Missing or duplicate mapping")
    paths={name:name for name in ("iso27001-gap-assessment","cybersecurity-risk-dashboard","third-party-risk-assessment")}
    legacy_sources={("Phase"+str(i).zfill(2)):name for i,name in enumerate(paths,4)}
    for row in rows:
        row["source"]=legacy_sources.get(row["source"],row["source"])
    previous={k:json.loads((portfolio/v/"reports/sample/summary.json").read_text()) for k,v in paths.items()}
    if any(x["synthetic"] is not True for x in previous.values()):raise ValueError("Prior evidence not synthetic")
    if (previous["cybersecurity-risk-dashboard"]["total"],previous["third-party-risk-assessment"]["suppliers"],previous["third-party-risk-assessment"]["open_actions"])!=(17,6,15):raise ValueError("Prior snapshot changed: reassess mapping")
    actions=[]
    for r in rows:
        state=r["status"]
        if state not in STATES or not all(r[k].strip() for k in ("id","theme","evidence_note","owner","action","closure")) or r["source"] not in {*paths,"Fixture"}:raise ValueError("Invalid evidence row")
        if r["priority"] not in ({"None"} if state=="Supported" else {"Critical","High","Medium","Low"}):raise ValueError("Invalid priority")
        if r["source"]!="Fixture" and state=="Supported":raise ValueError("Prior demonstration cannot alone support readiness")
        if state!="Supported":actions.append(dict(**r,task_type="Collect evidence" if state=="Unknown" else "Remediate",task_status="Open"))
    counts=Counter(r["status"] for r in rows);assessed=len(rows)-counts["Unknown"]
    incidents=json.loads((data/"incidents.json").read_text())
    if len({i["id"] for i in incidents})!=len(incidents):raise ValueError("Duplicate incident")
    times=[timeline(i) for i in incidents]
    summary=dict(snapshot=scope["snapshot"],classification=scope["classification"],sample_checks=len(rows),counts={k:counts[k] for k in STATES},
        evidence_coverage_pct=round(100*assessed/len(rows),2),
        sample_readiness_index_pct=round(100*sum(STATES[r["status"]] or 0 for r in rows)/(2*assessed),2) if assessed else None,
        open_actions=len(actions),evidence_requests=counts["Unknown"],action_priorities=dict(Counter(r["priority"] for r in actions)),
        incident_scenarios=len(times),national_law_verified=False,legal_compliance_claim=False,notifications_sent=0,synthetic=True)
    return rows,actions,times,summary

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--data",type=Path,default=DATA);p.add_argument("--portfolio",type=Path,default=BASE.parent);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
    rows,actions,times,summary=assessment(a.data,a.portfolio)
    a.out.mkdir(parents=True,exist_ok=False)
    for name,records in (("readiness_matrix.csv",rows),("remediation.csv",actions)):
        if records:
            with (a.out/name).open("w",newline="",encoding="utf-8") as f:
                w=csv.DictWriter(f,fieldnames=records[0].keys(),lineterminator="\n");w.writeheader();w.writerows(records)
    for name,obj in (("summary.json",summary),("incident_timelines.json",times)):
        (a.out/name).write_text(json.dumps(obj,indent=2)+"\n",encoding="utf-8")

if __name__=="__main__":main()
