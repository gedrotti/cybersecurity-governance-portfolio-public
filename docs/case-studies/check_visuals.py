"""Validate case-study links, source provenance, chart values and deterministic regeneration."""
import hashlib,json,re,tempfile,xml.etree.ElementTree as ET
from pathlib import Path
from build_visuals import generate, ROOT, HERE, value

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
manifest=json.loads((HERE/'visual-manifest.json').read_text())
charts=manifest['charts']; assert len(charts)==8 and manifest['synthetic_only'] is True
totals={'iam':('finding_count',8),'access-review':('active_assignments',15),'iso27001':('total_checks',20),'risk-dashboard':('total',17),'third-party':('suppliers',6),'nis2':('sample_checks',15),'dora':('checks',16),'ad-toolkit':('full.summary.total',1158)}
for e in charts:
 data=json.loads((ROOT/e['source']).read_text());p=HERE/e['chart']
 assert sha(ROOT/e['source'])==e['source_sha256'] and sha(p)==e['chart_sha256'],e['id']
 a=totals[e['id']]
 assert sum(s['value'] for s in e['series'])==e['total']==value(data,a[0])==a[1],e['id']
 assert all(value(data,s['selector'])==s['value'] for s in e['series']),e['id']
 root=ET.parse(p).getroot();ns={'s':'http://www.w3.org/2000/svg'}
 strings=[''.join(x.itertext()) for x in root.findall('.//s:text',ns)]
 assert all(s['label'] in strings and str(s['value']) in strings for s in e['series']),e['id']
 assert 'Synthetic records only / Apenas registros sintéticos' in strings
 assert not root.findall('.//s:script',ns) and all(not v.startswith(('http://','https://')) for el in root.iter() for k,v in el.attrib.items() if k.endswith('href')),e['id']
 print('PASS source, totals, labels, SHA-256 and inert SVG:',e['id'])
for f in (HERE/'README.md',HERE/'README.pt-BR.md',ROOT/'README.md',ROOT/'README.pt-BR.md'):
 links=re.findall(r'\]\(([^)]+)\)',f.read_text())
 assert all((f.parent/u).is_file() for u in links if '://' not in u),f
 if f.parent==HERE: assert {e['chart'] for e in charts}<=set(links)
 print('PASS links:',f.relative_to(ROOT),len(links))
with tempfile.TemporaryDirectory() as temp:
 new=generate(Path(temp)/'visuals')
 assert new==manifest,'Manifest or SVG bytes changed on regeneration'
print('PASS deterministic regeneration of all eight charts')
print('13 checks passed; charts are generated from existing synthetic evidence, not live screenshots.')
