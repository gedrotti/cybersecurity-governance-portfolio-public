"""Build an allowlisted static GitHub Pages payload from public synthetic examples."""
import argparse
from pathlib import Path
from shutil import copyfile

ROOT = Path(__file__).resolve().parents[1]
PUBLIC = "https://github.com/gedrotti/cybersecurity-governance-portfolio-public/blob/main/"
AD = "ad-identity-governance/evidence/"
RISK = "projects/cybersecurity-risk-dashboard/reports/sample/"
REPORTS = (
    AD + "executive-report/demo/executive.en.html",
    AD + "executive-report/demo/executive.pt-BR.html",
    AD + "governance-dashboard/demo/dashboard.en.html",
    AD + "governance-dashboard/demo/dashboard.pt-BR.html",
    RISK + "dashboard.html",
    RISK + "dashboard.pt-BR.html",
)
SUPPORT = (
    AD + "executive-report/demo/executive.json",
    AD + "executive-report/demo/modules.csv",
    AD + "governance-dashboard/demo/dashboard.json",
    AD + "governance-dashboard/demo/modules.csv",
    "LICENSE",
    "THIRD_PARTY_NOTICES.md",
)
PAYLOAD = set(REPORTS + SUPPORT + ("index.html", ".nojekyll"))

def build(output: Path):
    output = output.resolve()
    if output == ROOT or ROOT in output.parents:
        raise ValueError("Build outside the repository.")
    if output.exists() and any(output.iterdir()):
        raise ValueError("Output directory must be empty.")
    output.mkdir(parents=True, exist_ok=True)
    html = (ROOT / "website/index.html").read_text(encoding="utf-8")
    for path in REPORTS:
        target = PUBLIC + path
        if html.count(target) != 1:
            raise ValueError(f"Unexpected homepage link count: {path}")
        html = html.replace(target, path)
    old = ('<p class="help-note" data-pt="Para HTML interativo, use Download raw file no GitHub e abra o arquivo localmente. O GitHub exibe o código-fonte. Os links apontam para a edição pública no GitHub.">'
           'For interactive HTML, use the GitHub Download raw file action, then open the file locally. GitHub displays source. Links point to the public edition on GitHub.</p>')
    new = ('<p class="help-note" data-pt="Abra os painéis e relatórios HTML diretamente no navegador, sem download. Os demais documentos e evidências estão no repositório público.">'
           'Open the HTML dashboards and reports directly in your browser, without downloading. Other documentation and evidence are in the public repository.</p>')
    if html.count(old) != 1:
        raise ValueError("Homepage help text changed.")
    html = html.replace(old, new)
    # Preserve the existing robots directives, interaction and styling.
    html = html.replace('</div></footer><script>', '<a href="' + PUBLIC + 'LICENSE" data-pt="Licença MIT">MIT License</a></div></footer><script>')
    (output / "index.html").write_text(html, encoding="utf-8")
    for path in REPORTS + SUPPORT:
        src = ROOT / path
        if src.is_symlink() or not src.is_file():
            raise ValueError(f"Invalid allowlisted path: {path}")
        dest = output / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        copyfile(src, dest)
    (output / ".nojekyll").touch()
    assert {p.relative_to(output).as_posix() for p in output.rglob("*") if p.is_file()} == PAYLOAD
    return output

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    print(f"Created {len(PAYLOAD)} files at {build(args.output)}")
