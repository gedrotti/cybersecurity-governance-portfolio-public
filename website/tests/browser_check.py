"""Run locally: python website/tests/browser_check.py /usr/bin/chromium"""
import sys
from pathlib import Path
from playwright.sync_api import sync_playwright
path=Path(__file__).resolve().parents[1]/'index.html'
with sync_playwright() as p:
 browser=p.chromium.launch(executable_path=sys.argv[1],headless=True,args=['--no-sandbox'])
 context=browser.new_context(viewport={'width':1440,'height':1000})
 page=context.new_page();errors=[];requests=[]
 page.on('pageerror',lambda err:errors.append(str(err)))
 page.on('request',lambda req:requests.append(req.url))
 page.goto(path.as_uri())
 checks=[]
 def check(label,cond):
  assert cond,label
  checks.append(label)
 check('English default',page.locator('html').get_attribute('lang')=='en')
 check('Three highlights and loaded dashboard image',page.locator('.highlight:visible').count()==3 and page.locator('.hero-preview img').evaluate('(i)=>i.complete && i.naturalWidth>0'))
 check('Seven project cards',page.locator('.project:visible').count()==7)
 original=page.locator('[data-pt]').all_text_contents()
 check('Seven public source links',page.locator('.case-link').count()==7 and all('/blob/main/projects/' in a.get_attribute('href') for a in page.locator('.case-link').all()))
 en_links=page.locator('[data-pt-href]').evaluate_all('(els)=>els.map(e=>e.getAttribute("href"))')
 page.locator('#lang').click()
 check('All 39 links change to Portuguese',len(en_links)==39 and page.locator('[data-pt-href]').evaluate_all('(els)=>els.map(e=>e.getAttribute("href"))')==[x.removesuffix('.md')+'.pt-BR.md' for x in en_links])
 check('Portuguese document language and title',page.locator('html').get_attribute('lang')=='pt-BR' and 'Portfólio' in page.title())
 check('All translatable elements match Portuguese text',page.evaluate("Array.from(document.querySelectorAll('[data-pt]')).every(e=>e.textContent===e.dataset.pt)"))
 check('Portuguese navigation label',page.locator('nav').get_attribute('aria-label')=='Navegação principal')
 for cat,n in [('identity',2),('grc',3),('regulation',2),('all',7)]:
  page.locator('[data-filter="'+cat+'"]').click()
  check('Filter '+cat,page.locator('.project:visible').count()==n and page.locator('#count').inner_text()==f'{n} de 7 projetos')
 page.locator('[data-filter="identity"]').click()
 page.locator('#lang').focus();page.keyboard.press('Enter')
 check('Keyboard language switch retains filter',page.locator('html').get_attribute('lang')=='en' and page.locator('.project:visible').count()==2 and page.locator('#count').inner_text()=='2 of 7 projects')
 check('English round trip',page.locator('[data-pt]').all_text_contents()==original and page.locator('[data-pt-href]').evaluate_all('(els)=>els.map(e=>e.getAttribute("href"))')==en_links)
 page.locator('[data-filter="identity"]').click()
 page.locator('.highlight a[href="#risk-dashboard"]').click()
 check('Highlight restores visible filtered project',page.locator('#risk-dashboard:visible').count()==1 and page.locator('.project:visible').count()==7)
 page.locator('[data-filter="all"]').click()
 check('Toolkit catalogue 30 scripts and five categories',page.locator('#toolkit .toolkit-script').count()==30 and page.locator('#toolkit details').count()==5)
 page.locator('#toolkit summary').first.click()
 check('Expanded toolkit category',page.locator('#toolkit details[open] .toolkit-script:visible').count()==6)
 page.locator('#toolkit .toolkit-previews').scroll_into_view_if_needed()
 page.locator('#toolkit .toolkit-previews img').evaluate_all('(imgs)=>Promise.all(imgs.map(i=>i.decode()))')
 check('Two authentic report captures loaded',page.locator('#toolkit .toolkit-previews img').evaluate_all('(imgs)=>imgs.length===2 && imgs.every(i=>i.complete && i.naturalWidth>0)'))
 check('Desktop no horizontal overflow',page.evaluate('document.documentElement.scrollWidth <= innerWidth'))
 if len(sys.argv)>2: page.screenshot(path=sys.argv[2]+'/desktop.png',full_page=True)
 page.set_viewport_size({'width':390,'height':844});page.locator('#lang').click()
 check('Mobile PT no horizontal overflow',page.evaluate('document.documentElement.scrollWidth <= innerWidth'))
 if len(sys.argv)>2: page.screenshot(path=sys.argv[2]+'/mobile.png',full_page=True)
 page.set_viewport_size({'width':320,'height':700})
 check('Narrow mobile no horizontal overflow',page.evaluate('document.documentElement.scrollWidth <= innerWidth'))
 check('No runtime errors',not errors)
 check('No network requests',all(u.startswith('file:') or u in page.locator('img').evaluate_all('(imgs)=>imgs.map(i=>i.getAttribute("src"))') for u in requests))
 nojs=browser.new_context(java_script_enabled=False).new_page();nojs.goto(path.as_uri())
 check('English and all projects available without JavaScript',nojs.locator('.project:visible').count()==7 and nojs.locator('#lang:visible').count()==0 and nojs.locator('.case-link:visible').count()==7)
 print('\n'.join('PASS '+i for i in checks));print(f'{len(checks)} browser checks passed')
 browser.close()
