"""Offline review contract for bilingual recruiter-facing documentation."""
from pathlib import Path
import csv,json,re,hashlib
from urllib.parse import unquote
from html.parser import HTMLParser

ROOT=Path(__file__).resolve().parents[2]
def read(path):return (ROOT/path).read_text(encoding='utf-8-sig')
def load(path):return json.loads(read(path))
def check(label,test):
 assert test,label
 print('PASS',label)
pairs=['README','presentation/README','career/README','ROADMAP','ad-identity-governance/README','website/README','docs/case-studies/README','docs/deliverables-inventory']
for name in pairs:
 assert (ROOT/(name+'.md')).is_file() and (ROOT/(name+'.pt-BR.md')).is_file(),name
check('Eight bilingual entry-point document pairs exist',len(pairs)==8)
for suffix in ('','.pt-BR'):
 root=read('README'+suffix+'.md')
 check('Four role-based evidence routes '+(suffix or 'EN'),all(s in root for s in ('projects/iso27001-gap-assessment','projects/iam-governance-framework','projects/third-party-risk-assessment','projects/dora-compliance-framework','projects/nis2-compliance-assessment','ad-identity-governance/README')))
 presentation=read('presentation/README'+suffix+'.md')
 roadmap=read('ROADMAP'+suffix+'.md')
 toolkit=read('ad-identity-governance/README'+suffix+'.md')
 index=read('career/README'+suffix+'.md')
 check('Current AD toolkit in interview, roadmap, entry point and evidence index '+(suffix or 'EN'),all('orchestrator/summary.json' in x for x in (presentation,toolkit,index)) and 'docs/public-release/README' in roadmap and ('synthetic mode' in roadmap if not suffix else 'modo sintético' in roadmap))
 check('No obsolete toolkit future claim '+(suffix or 'EN'),not re.search(r'(?i)toolkit.{0,100}(not yet implemented|ainda não desenvolvido)',presentation))
 check('Interview preserves source limitation '+(suffix or 'EN'), ('1,988 native Pester tests passed' in presentation and 'not unique' in toolkit) if not suffix else ('1.988 testes Pester nativos aprovados' in presentation and 'não são usuários' in toolkit))
summary=load('ad-identity-governance/evidence/orchestrator/summary.json')['full']['summary']
check('AD synthetic metrics match evidence',summary['presentModules']==21 and summary['total']==1158 and summary['proposals']==597 and load('ad-identity-governance/evidence/orchestrator/summary.json')['realADAccess'] is False)
index=load('career/evidence-index.json')
check('Original evidence index remains internally consistent',len(index['projects'])==7 and sum(x['tests_passed'] for x in index['projects'])==118 and all(hashlib.sha256((ROOT/x['evidence_url'].split('/blob/',1)[1].split('/',1)[1]).read_bytes()).hexdigest()==x['evidence_retrieved_sha256'] for x in index['projects']))
with (ROOT/'projects/access-review-automation/reports/sample/open_actions.csv').open() as stream:
 check('Interview open-action count matches CSV',len(list(csv.DictReader(stream)))==7)
check('Readiness titles avoid compliance certification claims',read('projects/dora-compliance-framework/README.md').splitlines()[2].startswith('# DORA Readiness') and read('projects/nis2-compliance-assessment/README.md').splitlines()[2].startswith('# NIS2 Readiness'))
class Links(HTMLParser):
 def __init__(self):super().__init__();self.urls=[];self.ids=[]
 def handle_starttag(self,t,attrs):
  d=dict(attrs)
  if t=='a':self.urls.extend(d[k] for k in ('href','data-pt-href') if k in d)
  if 'id' in d:self.ids.append(d['id'])
h=Links();h.feed(read('website/index.html'))
check('Website links current portfolio and case studies in both languages',all(any(fragment in u for u in h.urls) for fragment in ('/blob/main/README.md','/blob/main/README.pt-BR.md','main/docs/case-studies/README.md','main/docs/case-studies/README.pt-BR.md')))
check('Website retains all anchors and noindex',len(set(h.ids))==len(h.ids) and all(u[1:] in h.ids for u in h.urls if u.startswith('#')) and 'noindex,nofollow,noarchive' in read('website/index.html'))
n=0;total=0
for p in ROOT.rglob('*.md'):
 if p.is_relative_to(ROOT/'supplement'):continue
 n+=1
 for u in re.findall(r'\[[^\]\n]*\]\(([^\s)]+)(?:\s+"[^"]*")?\)',p.read_text(encoding='utf-8-sig')):
  if u.startswith(('#','http://','https://','mailto:','tel:')):continue
  t=(p.parent/unquote(u.split('#',1)[0])).resolve()
  assert t.is_relative_to(ROOT) and t.exists(),(p,u)
  total+=1
check(f'{total} relative links across {n} Markdown files resolve',n>=125)
print('International review checks passed; no live AD, legal, production, or browser certification.')
