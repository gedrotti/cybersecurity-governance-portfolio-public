"""Native Chromium checks for the deployable static build (local, no AD)."""
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from playwright.sync_api import sync_playwright
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build_pages import build, REPORTS

with TemporaryDirectory() as d, sync_playwright() as pw:
    root = build(Path(d))
    browser = pw.chromium.launch(executable_path=sys.argv[1], headless=True, args=["--no-sandbox"])
    context = browser.new_context(viewport={"width":1440,"height":1000})
    page = context.new_page()
    errors, requests = [], []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("request", lambda r: requests.append(r.url))
    context.route("http**", lambda route: route.abort())
    home = (root / "index.html").as_uri()
    page.goto(home)
    assert page.locator(".project:visible").count() == 7
    assert page.locator(".highlight:visible").count() == 3
    preview=page.locator(".hero-preview img")
    assert preview.evaluate("(i)=>i.complete && i.naturalWidth>0")
    preview_sources=page.locator("img").evaluate_all("(imgs)=>imgs.map(i=>i.getAttribute('src'))")
    assert len(preview_sources)==3
    assert page.locator("#toolkit .toolkit-script").count()==30
    page.locator("#toolkit summary").first.click()
    assert page.locator("#toolkit details[open] .toolkit-script:visible").count()==6
    page.locator("#lang").click()
    assert page.locator("html").get_attribute("lang") == "pt-BR"
    page.locator('[data-filter="identity"]').click()
    assert page.locator(".project:visible").count() == 2
    page.locator('[data-filter="all"]').click()
    page.set_viewport_size({"width":390,"height":844})
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
    for path in REPORTS:
        page.goto(home)
        link = page.locator(f'a[href="{path}"]')
        assert link.count() == 1 and link.is_visible(), path
        link.click()
        assert page.url == (root / path).as_uri() and len(page.locator("body").inner_text()) > 100, path
        print("PASS direct report navigation:", path)
    assert not errors, errors
    assert all(x.startswith("file:") or x in preview_sources for x in requests), requests
    print("PASS homepage language, filters, responsive layout, six report links and no external runtime requests")
    browser.close()
