from pathlib import Path
import json,copy,sys
repo=Path(__file__).resolve().parents[2]
if len(sys.argv)!=2: raise SystemExit('Usage: python make_fixture.py NEW_OUTPUT_DIRECTORY')
out=Path(sys.argv[1])
if out.exists() or not out.parent.is_dir(): raise SystemExit('New directory with existing parent required')
path=repo/'evidence/dc-health/demo/evidence.json'
d=json.loads(path.read_text())
def write(d,path):
 path.mkdir()
 s={x:sum(f['status']==y for f in d['findings']) for x,y in [('pass','Pass'),('fail','Fail'),('unknown','Unknown'),('notApplicable','NotApplicable')]}
 n=sum(s.values());app=n-s['notApplicable'];dec=s['pass']+s['fail']
 d['summary']=dict(total=n,**s,coverage=round(100*dec/app,2) if app else None,passAmongDecided=round(100*s['pass']/dec,2) if dec else None)
 (path/'evidence.json').write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n')
 (path/'audit.jsonl').write_text(json.dumps(dict(event='fixture_export_complete',utc='2026-12-31T12:00:00Z',mode='Fixture',count=n,status='success'))+'\n')
a=copy.deepcopy(d);r=a['findings']
used=set()
def pick(st):
 f=next(f for f in r if f['status']==st and f['id'] not in used);used.add(f['id']);return f
for before,after in [('Pass','Fail'),('Fail','Pass'),('Unknown','Fail'),('NotApplicable','Fail'),('Fail','Unknown'),('Fail','NotApplicable'),('Pass','Unknown')]:
 f=pick(before);f['status']=after
f=pick('Pass');f['severity']='Critical' if f['severity']!='Critical' else 'Low'
f=pick('Fail');f['subject']='LAB-IDENTITY-CONFLICT'
f=pick('Fail');r.remove(f)
f=copy.deepcopy(pick('Fail'));f['id']='SYNTHETIC-NEW-FINDING';r.append(f)
write(a,out)
print('Synthetic mutation fixture: 7 status transitions, 1 severity change, 1 identity conflict, 1 removed and 1 added observation')
