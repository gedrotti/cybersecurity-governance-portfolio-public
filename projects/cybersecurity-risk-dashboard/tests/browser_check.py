"""Optional local browser integration check: requires Playwright + Chromium."""
import sys
from pathlib import Path
from playwright.sync_api import sync_playwright

path = Path(sys.argv[1]).resolve()
with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=sys.argv[2] if len(sys.argv)>2 else None, args=["--no-sandbox"])
    page=browser.new_page(viewport={"width":1440,"height":1000})
    errors=[]
    page.on("pageerror",lambda e:errors.append(str(e)))
    page.goto(path.as_uri())
    assert page.locator("#rows tr:visible").count()==17
    assert page.locator(".matrix td").count()==25
    assert sum(int(x.splitlines()[0]) for x in page.locator(".matrix td").all_inner_texts())==17
    page.select_option("#priority","Critical")
    assert page.locator("#rows tr:visible").count()==3
    page.select_option("#owner","IAM Lead")
    assert page.locator("#rows tr:visible").count()==1
    page.select_option("#deadline","true")
    assert page.locator("#rows tr:visible").count()==0
    assert page.locator("#count").inner_text()=="Showing 0 of 17 risks"
    page.click("#reset")
    assert page.locator("#rows tr:visible").count()==17
    assert page.locator("#count").inner_text()=="Showing 17 of 17 risks"
    page.set_viewport_size({"width":390,"height":844})
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
    assert not errors, errors
    browser.close()
print("Browser checks passed: counts, matrix, combined filters, reset, mobile width, no JS errors")
