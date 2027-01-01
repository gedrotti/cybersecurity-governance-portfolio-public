"""Offline evidence contract for the recruiter entry point; no network or AD required."""
import base64, json, re
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
REF = 'main'
REPO = 'https://github.com/gedrotti/cybersecurity-governance-portfolio-public/blob/'
BRANCH = 'main/'
PROJECTS = {
    'iam-governance-framework': ('reports/validation.json','catalog_roles',10,'finding_count',8),
    'access-review-automation': ('reports/sample/summary.json','active_assignments',15,'decisions',{'REVOKE':5}),
    'iso27001-gap-assessment': ('reports/sample/summary.json','total_checks',20,'remediation_gaps',15),
    'cybersecurity-risk-dashboard': ('reports/sample/summary.json','total',17,'high_critical',11),
    'third-party-risk-assessment': ('reports/sample/summary.json','suppliers',6,'blocked_gates',3),
    'nis2-compliance-assessment': ('reports/sample/summary.json','sample_checks',15,'open_actions',13),
    'dora-compliance-framework': ('reports/sample/summary.json','checks',16,'open_actions',15)
}
AD = 'ad-identity-governance/evidence/'
class Site(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True); self.ids=[]; self.anchors=[]; self.cards=[]; self.card=None; self.meta=[]; self.section=None; self.texts=[];self.current_text=None
    def handle_starttag(self, tag, attrs):
        d=dict(attrs)
        if 'id' in d: self.ids.append(d['id'])
        if tag=='meta': self.meta.append(d)
        if tag=='section': self.section=d.get('id')
        if tag=='article' and d.get('class')=='project':
            self.card=[]; self.cards.append(self.card)
        if tag=='a':
            self.anchors.append((self.section,d))
            if self.card is not None: self.card.append(d)
        if 'data-pt' in d and tag in ('strong','p','a','span'):
            self.current_text=[tag,d,'']; self.texts.append(self.current_text)
    def handle_endtag(self,tag):
        if tag=='article': self.card=None
        if tag=='section': self.section=None
        if self.current_text and self.current_text[0]==tag:self.current_text=None
    def handle_data(self,data):
        if self.current_text: self.current_text[2]+=data
source=(ROOT/'website/index.html').read_text(encoding='utf-8')
site=Site();site.feed(source)
passed=0
def check(label, condition):
    global passed
    assert condition,label
    passed+=1;print('PASS',label)
def href_path(href):
    return href[len(REPO+REF+'/'):] if href.startswith(REPO+REF+'/') else None
def md_links(path):
    return re.findall(r'\]\(([^)]+)\)',path.read_text(encoding='utf-8'))
def local_exists(md,url):
    path=unquote(urlsplit(url).path)
    return not path or (md.parent/path).is_file()
outputs=[d for _,d in site.anchors if d.get('class')=='output-link']
check('Seven original project cards retain a case-study link and each has direct sample outputs',len(site.cards)==7 and all(sum(d.get('class')=='case-link' for d in c)==1 and sum(d.get('class')=='output-link' for d in c)>=2 for c in site.cards))
seen=set()
for card in site.cards:
    case=next(d for d in card if d.get('class')=='case-link')
    slug=case['href'].split('/projects/')[1].split('/')[0];seen.add(slug)
    links=[href_path(d['href']) for d in card if d.get('class')=='output-link']
    assert all(x and x.startswith(f'projects/{slug}/') and (ROOT/x).is_file() for x in links),slug
check('Each case links to real outputs of its own project',seen==set(PROJECTS))
check('All showcase links target the public edition and resolve to local files',len(outputs)>=25 and all(href_path(d['href']) and (ROOT/href_path(d['href'])).is_file() for d in outputs))
check('All output link labels have Portuguese counterparts',all(d.get('data-pt','').strip() for d in outputs))
featured=[href_path(d['href']) for section,d in site.anchors if section=='deliverables' and d.get('class')=='output-link']
needed={AD+'executive-report/demo/executive.en.html',AD+'executive-report/demo/executive.pt-BR.html',AD+'governance-dashboard/demo/dashboard.en.html',AD+'governance-dashboard/demo/dashboard.pt-BR.html',AD+'orchestrator/summary.json','ad-identity-governance/README.md','ad-identity-governance/README.pt-BR.md','docs/deliverables-inventory.md','docs/deliverables-inventory.pt-BR.md','presentation/README.md','presentation/README.pt-BR.md'}
check('Featured AD section links both dashboard and executive-report languages, technical evidence and inventory',needed==set(featured))
summary=json.loads((ROOT/AD/'orchestrator/summary.json').read_text())
full=summary['full']['summary']; both={(t,d.get('data-pt'),s) for t,d,s in site.texts}
check('AD metrics match recorded synthetic orchestration',summary['realADAccess'] is False and full['presentModules']==21 and full['total']==1158 and full['proposals']==597 and {('strong','21','21'),('strong','1.158','1,158'),('strong','597','597')}<=both)
for slug,(path,k1,v1,k2,v2) in PROJECTS.items():
    x=json.loads((ROOT/'projects'/slug/path).read_text())
    assert x[k1]==v1,slug
    assert all(x[k2][k]==v for k,v in v2.items()) if isinstance(v2,dict) else x[k2]==v2,slug
expected_claims={
('10 roles; 8 findings','10 papéis; 8 achados'),
('15 active assignments; 5 revocation decisions','15 atribuições ativas; 5 decisões de revogação'),
('20 selected checks; 15 remediation gaps','20 verificações selecionadas; 15 lacunas'),
('17 risk hypotheses; 11 high or critical','17 hipóteses de risco; 11 altas ou críticas'),
('6 suppliers; 3 blocked gates','6 fornecedores; 3 critérios bloqueados'),
('15 selected checks; 13 open actions','15 verificações selecionadas; 13 ações abertas'),
('16 selected checks; 15 open actions','16 verificações selecionadas; 15 ações abertas')
}
check('Seven bilingual sample result claims match committed JSON',
      {(s,d['data-pt']) for _,d,s in site.texts if d.get('class')=='sample-result'}==expected_claims)

check('IDs unique and in-page links resolve',len(site.ids)==len(set(site.ids)) and all(d['href'][1:] in site.ids for _,d in site.anchors if d.get('href','').startswith('#')))
check('First primary CTA reaches featured deliverables directly',re.search(r'class="cta" href="#deliverables"',source) is not None)
check('HTML download and access limitations stated in both languages','Download raw file' in source and 'public edition on GitHub' in source and 'edição pública no GitHub' in source)
preview='data:image/svg+xml;base64,'+base64.b64encode((ROOT/'docs/case-studies/visuals/risk-dashboard.svg').read_bytes()).decode()
images=re.findall(r'<img\b[^>]*>',source)
check('Verified dashboard chart and report captures; three bilingual highlights',(len(images)==3 and f'src="{preview}"' in images[0] and all(sum(f'src="data:image/jpeg;base64,{base64.b64encode((ROOT / 'website/assets' / n).read_bytes()).decode()}"' in i for i in images)==1 for n in ('executive.jpg','governance.jpg')) and source.count('class="highlight"')==3 and all(x in source for x in ('11 of 17 hypotheses','11 das 17 hipóteses','3 of 6 suppliers','3 dos 6 fornecedores'))))
no_image=re.sub(r'<img\b[^>]*>','',source)
check('Noindex retained and no automatic external resources',any(d.get('name')=='robots' and d.get('content')=='noindex,nofollow,noarchive' for d in site.meta) and not re.search(r'<(?:script|img|iframe|link)\b[^>]*(?:src|href)=|<form\b|\b(?:fetch|XMLHttpRequest|sendBeacon|localStorage)\s*[.(]',no_image,re.I))
docs=[ROOT/'README.md',ROOT/'README.pt-BR.md',ROOT/'website/README.md',ROOT/'website/README.pt-BR.md']
count=0
for md in docs:
    links=md_links(md); count+=len(links)
    assert all(local_exists(md,u) for u in links if not urlsplit(u).scheme),md
check(f'All {count} links in four updated Markdown documents resolve locally',count>50)
for md in docs[:2]:
    links=set(md_links(md))
    assert {'website/index.html','docs/deliverables-manifest.json',AD+'executive-report/demo/executive.en.html',AD+'executive-report/demo/executive.pt-BR.html',AD+'governance-dashboard/demo/dashboard.en.html',AD+'governance-dashboard/demo/dashboard.pt-BR.html'}<=links
    for slug in PROJECTS:
        assert len([u for u in links if u.startswith('projects/'+slug+'/')])>=3,slug
risk=json.loads((ROOT/'projects/cybersecurity-risk-dashboard/reports/sample/summary.json').read_text())
supplier=json.loads((ROOT/'projects/third-party-risk-assessment/reports/sample/summary.json').read_text())
assert risk['synthetic'] and risk['high_critical']==11 and risk['total']==17 and risk['approved_risks']==0
assert supplier['synthetic'] and supplier['recommendations']['Hold / escalate']==3 and supplier['suppliers']==6 and supplier['approved_suppliers']==0
for md,heading in zip(docs[:2],('## Three highlights','## Três destaques')):
    content=md.read_text()
    assert heading in content and content.index(heading)<content.index('docs/case-studies/visuals/risk-dashboard.svg')
    assert 'https://gedrotti.github.io/cybersecurity-governance-portfolio-public/projects/cybersecurity-risk-dashboard/reports/sample/dashboard' in content
check('Opening decisions match risk and supplier JSON and both READMEs link the live dashboard',True)
check('Both root READMEs expose eight project areas and direct outputs',True)
check('Standalone presentation keeps valid prior links and new showcase footer',sum('data-pt-href' in d for _,d in site.anchors)==39 and any(d.get('href')==REPO+BRANCH+'README.md' and d.get('data-pt-href')==REPO+BRANCH+'README.pt-BR.md' for _,d in site.anchors))
toolkit=[d for section,d in site.anchors if section=='toolkit']
scripts={p.relative_to(ROOT).as_posix() for p in (ROOT/'ad-identity-governance').glob('*.ps1')}
check('All 30 toolkit entry points linked exactly once in catalogue',len(scripts)==30 and {href_path(d['href']) for d in toolkit if d['href'].endswith('.ps1')}==scripts and sum(d['href'].endswith('.ps1') for d in toolkit)==30)
check('Toolkit catalogue has bilingual requirements and precedes about',source.index('id="toolkit"')<source.index('id="about"') and source.count('class="toolkit-category"')==5 and all(d.get('data-pt') for d in toolkit) and 'No live AD or production readiness has been validated' in source)
print(f'{passed} showcase checks passed; offline static/evidence contract, not browser certification.')
