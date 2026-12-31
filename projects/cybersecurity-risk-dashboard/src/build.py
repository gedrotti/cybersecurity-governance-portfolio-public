"""Generate a self-contained, read-only executive risk dashboard."""
import argparse
import csv
import html
import json
from collections import Counter
from datetime import date
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
SOURCE = BASE.parent / "iso27001-gap-assessment" / "reports" / "sample"
BANDS = ("Critical", "High", "Medium", "Low")


def band(score):
    return "Critical" if score >= 20 else "High" if score >= 15 else "Medium" if score >= 8 else "Low"


def read_rows(path, key):
    with path.open(newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    result = {r[key]: r for r in rows}
    if len(result) != len(rows) or not rows or "" in result:
        raise ValueError(f"Empty or duplicate keys: {path}")
    return result


def register(source=SOURCE):
    seeds = read_rows(source / "risk_seeds.csv", "source_check")
    tasks = read_rows(source / "remediation.csv", "id")
    if seeds.keys() != tasks.keys():
        raise ValueError("Unmatched risk seeds and tasks")
    rows = []
    for key, s in seeds.items():
        t = tasks[key]
        l, i = int(s["likelihood_assumed"]), int(s["impact_assumed"])
        score = l * i
        if not (1 <= l <= 5 and 1 <= i <= 5):
            raise ValueError("Invalid likelihood or impact")
        if s["risk_id"] != "R-" + key or s["priority"] != band(score) or int(s["priority_score"]) != score:
            raise ValueError("Risk score or ID mismatch")
        for a, b in [("condition", "state"), ("owner", "owner"), ("likelihood_assumed", "likelihood_assumed"), ("impact_assumed", "impact_assumed"), ("priority_score", "priority_score"), ("priority", "priority"), ("treatment_proposed", "action")]:
            if s[a] != t[b]:
                raise ValueError(f"Source mismatch: {key} {a}")
        if s["validation_status"] != "Hypothesis; not approved residual risk" or t["status"] != "Open":
            raise ValueError("Unexpected input status; review model before changing")
        if t["task_type"] != ("Collect evidence" if s["condition"] == "Unknown" else "Remediate"):
            raise ValueError("Task type mismatch")
        if not all(s[k].strip() for k in ("owner", "scenario", "treatment_proposed")) or not t["closure_criterion"].strip():
            raise ValueError("Missing accountability or closure criterion")
        due = date.fromisoformat(t["target_date"])
        rows.append(dict(id=s["risk_id"], source=key, scenario=s["scenario"], condition=s["condition"],
                         owner=s["owner"], likelihood=l, impact=i, score=score, priority=band(score),
                         task=t["task_type"], due=due.isoformat(), treatment=t["action"],
                         closure=t["closure_criterion"], status="Open", residual="Not assessed",
                         validation="Unvalidated hypothesis"))
    return sorted(rows, key=lambda r: (-r["score"], r["id"]))


def metrics(rows, as_of):
    counts = Counter(r["priority"] for r in rows)
    overdue = sum(date.fromisoformat(r["due"]) < as_of for r in rows)
    return dict(as_of=as_of.isoformat(), total=len(rows), priority={k: counts[k] for k in BANDS},
                high_critical=counts["Critical"] + counts["High"],
                high_critical_pct=round(100 * (counts["Critical"] + counts["High"])/len(rows), 2) if rows else 0,
                evidence_requests=sum(r["task"] == "Collect evidence" for r in rows),
                overdue=overdue, open=len(rows), residual_assessed=0,
                synthetic=True, approved_risks=0)


def dashboard(rows, as_of):
    m = metrics(rows, as_of)
    def e(v):
        return html.escape(str(v), quote=True)
    def opts(items):
        return '<option value="">All</option>' + ''.join(f'<option>{e(x)}</option>' for x in items)
    cells = ''.join('<tr><th scope="row">'+str(l)+'</th>'+''.join(
        f'<td class="{band(l*i).lower()}">{sum(r["likelihood"]==l and r["impact"]==i for r in rows)}<small>{band(l*i)} · {l*i}</small></td>'
        for i in range(1,6))+'</tr>' for l in range(5,0,-1))
    columns = ("id","scenario","owner","likelihood","impact","score","priority","due","task","treatment","closure","residual")
    labels = ("Risk ID","Scenario","Owner","L","I","Score","Priority","Due date","Task","Treatment","Closure evidence","Residual")
    body = ''.join('<tr data-priority="'+e(r["priority"])+'" data-owner="'+e(r["owner"])+'" data-overdue="'+str(date.fromisoformat(r["due"]) < as_of).lower()+'">'+''.join(f'<td>{e(r[k])}</td>' for k in columns)+'</tr>' for r in rows)
    cards = [('Open hypotheses',m['open']),('High / critical',f"{m['high_critical']} ({m['high_critical_pct']}%)"),('Overdue',m['overdue']),('Evidence requests',m['evidence_requests']),('Residual assessed',m['residual_assessed'])]
    card_html = ''.join(f'<article><span>{e(k)}</span><strong>{e(v)}</strong></article>' for k,v in cards)
    priorities = ''.join(f'<li><span>{k}</span><b>{m["priority"][k]}</b></li>' for k in BANDS)
    return f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Cybersecurity risk dashboard</title>
<style>
*{{box-sizing:border-box}} body{{margin:0;background:#eef3f7;color:#17334a;font:15px system-ui,sans-serif}} main{{max-width:1500px;margin:auto;padding:30px}} h1{{font-size:32px;margin:0 0 10px}} h2{{font-size:21px;margin-top:0}} p{{line-height:1.5}} .muted{{color:#52697b}} .cards{{display:grid;grid-template-columns:repeat(auto-fit,minmax(175px,1fr));gap:12px;margin:24px 0}} article,section{{background:white;border:1px solid #cbd8e2;border-radius:12px;padding:20px}} article strong{{display:block;font-size:26px;margin-top:9px}} .split{{display:grid;grid-template-columns:minmax(0,2fr) minmax(220px,1fr);gap:16px;margin-bottom:18px}} table{{border-collapse:collapse;width:100%;text-align:left}} th,td{{padding:10px;border-bottom:1px solid #d9e2eb;vertical-align:top}} .matrix td,.matrix th{{text-align:center}} .matrix td{{border:3px solid white;font-weight:700;font-size:20px}} small{{display:block;font-size:11px;font-weight:500}} .critical{{background:#f3b4b4;color:#721c24}} .high{{background:#f6cf9c;color:#642900}} .medium{{background:#fff0b3;color:#573900}} .low{{background:#cde9d8;color:#124e32}} ul{{list-style:none;padding:0}} li{{display:flex;justify-content:space-between;padding:12px 0;border-bottom:1px solid #d9e2eb}} .filters{{display:flex;gap:16px;flex-wrap:wrap;margin:16px 0}} label{{display:grid;gap:5px;font-weight:600}} select,button{{font:inherit;padding:8px;border:1px solid #7893aa;border-radius:6px;background:white;color:#17334a}} button{{align-self:end;cursor:pointer}} .scroll{{overflow:auto}} .register{{min-width:1400px}} .register th{{background:#e3edf4}} [hidden]{{display:none!important}} @media(max-width:760px){{main{{padding:15px}} .split{{grid-template-columns:1fr}} section{{padding:12px}} .matrix td{{padding:5px}}}}
</style></head><body><main>
<header><h1>Cybersecurity risk dashboard</h1><p class="muted">Aster Vale Industries · Synthetic assessment · As of {e(as_of)}</p><p>Decision support: validate the high-priority hypotheses with risk owners before approving treatment or accepting residual risk.</p></header>
<div class="cards">{card_html}</div>
<div class="split"><section><h2>Risk priority matrix</h2><p class="muted">All hypotheses. Cell count, band and score. Rows: likelihood; columns: impact.</p><table class="matrix"><thead><tr><th scope="col">L / I</th>{''.join(f'<th scope="col">{i}</th>' for i in range(1,6))}</tr></thead><tbody>{cells}</tbody></table></section>
<section><h2>Priority distribution</h2><ul>{priorities}</ul><p>Proposed escalation: critical or high hypotheses go to the risk lead. Evidence requests remain unvalidated. Overdue means an open action with due date strictly before the snapshot.</p><p>Scores are assumed ordinal priorities, not measured probabilities or accepted residual exposure.</p></section></div>
<section><h2>Risk and treatment register</h2><p class="muted">The summary and matrix always show the complete snapshot. Filters affect only this register.</p>
<div class="filters"><label>Priority<select id="priority">{opts(BANDS)}</select></label><label>Owner<select id="owner">{opts(sorted(set(r['owner'] for r in rows)))}</select></label><label>Deadline<select id="deadline"><option value="">All</option><option value="true">Overdue</option><option value="false">Not overdue</option></select></label><button id="reset" type="button">Reset filters</button></div>
<p id="count" aria-live="polite">Showing {len(rows)} of {len(rows)} risks</p><div class="scroll" tabindex="0" aria-label="Scrollable risk register"><table class="register"><thead><tr>{''.join(f'<th scope="col">{e(x)}</th>' for x in labels)}</tr></thead><tbody id="rows">{body}</tbody></table></div>
<noscript>Filtering requires JavaScript; the complete register is visible.</noscript></section></main>
<script>
const controls = ['priority','owner','deadline'].map(id => document.getElementById(id));
const rows = [...document.querySelectorAll('#rows tr')];
function filter() {{
  let n=0;
  for(const row of rows) {{
    row.hidden = !((!controls[0].value || row.dataset.priority===controls[0].value) &&
      (!controls[1].value || row.dataset.owner===controls[1].value) &&
      (!controls[2].value || row.dataset.overdue===controls[2].value));
    if(!row.hidden) n++;
  }}
  document.getElementById('count').textContent = 'Showing '+n+' of '+rows.length+' risks';
}}
controls.forEach(c => c.addEventListener('change',filter));
document.getElementById('reset').addEventListener('click',()=>{{controls.forEach(c=>c.value='');filter();}});
</script></body></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--as-of", type=date.fromisoformat, default=date(2026,12,29))
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    rows = register(args.source)
    args.out.mkdir(parents=True, exist_ok=False)
    with (args.out/"risk_register.csv").open("w", newline="", encoding="utf-8") as f:
        w=csv.DictWriter(f, fieldnames=rows[0].keys()); w.writeheader();w.writerows(rows)
    (args.out/"summary.json").write_text(json.dumps(metrics(rows,args.as_of),indent=2)+"\n",encoding="utf-8")
    (args.out/"dashboard.html").write_text(dashboard(rows,args.as_of),encoding="utf-8")


if __name__=="__main__":
    main()
