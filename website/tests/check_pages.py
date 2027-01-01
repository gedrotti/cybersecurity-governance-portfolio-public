"""Validate the allowlisted publication package and six direct report links."""
from pathlib import Path
from tempfile import TemporaryDirectory
from html.parser import HTMLParser
from urllib.parse import urlsplit, unquote
import base64
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build_pages import build, ROOT, REPORTS, SUPPORT, PAYLOAD, PUBLIC

PREVIEW="data:image/svg+xml;base64,"+base64.b64encode((ROOT/"docs/case-studies/visuals/risk-dashboard.svg").read_bytes()).decode()

VISUALS={PREVIEW,*["data:image/jpeg;base64,"+base64.b64encode((ROOT/"website/assets"/n).read_bytes()).decode() for n in ("executive.jpg","governance.jpg")]}

class Parser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self.external_resources = []
        self.ids = set()
        self.previews = []
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if a.get("id"): self.ids.add(a["id"])
        if tag == "a":
            self.links.extend(a[k] for k in ("href", "data-pt-href") if k in a)
        if tag == "img" and a.get("src") in VISUALS and "srcset" not in a:
            self.previews.append(a["src"])
            return
        if tag in ("form", "iframe", "object", "embed") or any(k in a for k in ("src", "srcset", "action")):
            self.external_resources.append((tag, a))

def check(condition, name):
    assert condition, name
    print("PASS", name)

with TemporaryDirectory() as d, TemporaryDirectory() as d2:
    output = build(Path(d))
    other = build(Path(d2))
    files = {p.relative_to(output).as_posix() for p in output.rglob("*") if p.is_file()}
    check(files == PAYLOAD, "Exact publish allowlist")
    check(all((output / n).read_bytes() == (other / n).read_bytes() for n in files), "Deterministic build")
    check(all((output / n).read_bytes() == (ROOT / n).read_bytes() for n in REPORTS + SUPPORT), "Unmodified reports, evidence, license and notices")
    check(not any(n.endswith((".ps1", ".py", ".log", ".jsonl")) or "fixtures" in n for n in files), "No standalone executable scripts, fixtures or raw logs in payload")
    all_links = 0
    for path in ("index.html",) + REPORTS:
        parser = Parser()
        parser.feed((output / path).read_text())
        assert not parser.external_resources, path
        for link in parser.links:
            u = urlsplit(link)
            if u.scheme or u.netloc:
                assert path == "index.html" and link.startswith(PUBLIC), link
                assert (ROOT / unquote(link[len(PUBLIC):])).is_file(), link
            elif u.path:
                target = (output / path).parent / unquote(u.path)
                assert target.resolve().is_relative_to(output) and target.is_file(), link
                all_links += 1
            elif u.fragment:
                assert u.fragment in parser.ids, link
        if path == "index.html":
            check(len(parser.previews) == 3 and set(parser.previews)==VISUALS, "Exactly three verified embedded visual assets")
            check(set(REPORTS).issubset(parser.links), "Six direct bilingual report links")
    check(True, f"All {all_links} relative artifact links resolve; no external resource embeds")
    html = (output / "index.html").read_text()
    check("noindex,nofollow,noarchive" in html and "without downloading" in html and "sem download" in html, "Robots policy and bilingual browser instructions")
    check("MIT License" in html and (output / "LICENSE").is_file(), "MIT license available")
    try:
        build(output)
    except ValueError:
        check(True, "Nonempty destination rejected")
    else:
        raise AssertionError("Nonempty output accepted")
