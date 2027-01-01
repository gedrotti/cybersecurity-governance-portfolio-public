"""Offline checks for the public edition. These do not establish anonymous remote access."""
from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit,unquote
import hashlib,json,re
ROOT=Path(__file__).resolve().parents[2]
PUBLIC='https://github.com/gedrotti/cybersecurity-governance-portfolio-public/blob/main/'
class Links(HTMLParser):
    def __init__(self):super().__init__();self.urls=[]
    def handle_starttag(self,t,attrs):
        if t=='a':
            d=dict(attrs);self.urls.extend(d[k] for k in ('href','data-pt-href') if k in d)
h=Links();h.feed((ROOT/'website/index.html').read_text())
site=[u for u in h.urls if u.startswith('https://github.com/')]
assert len(site)==138 and all(u.startswith(PUBLIC) and (ROOT/unquote(u[len(PUBLIC):])).is_file() for u in site)
print(f'PASS {len(site)} site links target real public-edition files')
index=json.loads((ROOT/'career/evidence-index.json').read_text())
for p in index['projects']:
    for k in ('source_en','source_pt_br','evidence_url'):
        u=p[k];assert u.startswith(PUBLIC) and (ROOT/u[len(PUBLIC):]).is_file()
    assert hashlib.sha256((ROOT/p['evidence_url'][len(PUBLIC):]).read_bytes()).hexdigest()==p['evidence_retrieved_sha256']
print('PASS 21 evidence-index links and seven evidence SHA-256 values')
manifest=json.loads((ROOT/'docs/deliverables-manifest.json').read_text())
for f in manifest['files']:
    b=(ROOT/f['path']).read_bytes()
    assert len(b)==f['size'] and hashlib.sha1(f'blob {len(b)}\0'.encode()+b).hexdigest()==f['sha'],f['path']
actual={p.relative_to(ROOT).as_posix() for p in ROOT.rglob('*') if p.is_file() and '.git' not in p.parts and '__pycache__' not in p.parts and p.relative_to(ROOT).as_posix()!='docs/deliverables-manifest.json'}
assert actual=={f['path'] for f in manifest['files']}
print(f'PASS {len(actual)} current payload paths, sizes and hashes; self-excluded manifest')
for p in ROOT.rglob('*.log'):
    assert not re.search(r'/(?:workspace|tmp|home)/[^\s]+',p.read_text()),p
print('PASS no internal runner path prefixes in versioned logs')
assert not (ROOT/'supplement/phase-11-capstone-plan.md').exists()
print('PASS historical planning document excluded')
print('Static release checks only; native browser, PowerShell and anonymous GitHub access require separate evidence.')
# Administrative milestones are not part of the public evidence contract.
internal=re.compile(
    r'\b(?:phase|fase)\s*[-_.]?\s*\d+\b'
    r'|(?<![\d.])11\.\d+\.\d+(?![\d.])'
    r'|\bowner\s*accept(?:ance|ed)\b'
    r'|\b(?:pending owner review|historical_external_release_approved|approval gate)\b'
    r'|^\s*"(?:phase|ownerAcceptance)"\s*:',
    re.I|re.M)
for path in sorted(actual):
    p=ROOT/path
    if p.resolve()==Path(__file__).resolve():
        continue  # The guard itself contains the prohibited patterns.
    try:
        data=p.read_text(encoding='utf-8')
    except UnicodeDecodeError:
        continue  # Images/binary assets have no text records.
    assert not internal.search(path) and not internal.search(data),path
print('PASS no internal milestone or administrative acceptance markers in public text payloads')
