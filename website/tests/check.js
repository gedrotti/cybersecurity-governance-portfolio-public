/* Offline behavioral contract for the actual embedded script, not a browser test. */
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict');
const source=fs.readFileSync(path.join(__dirname,'../index.html'),'utf8');
const decode=s=>s.replace(/&quot;/g,'"').replace(/&#x27;/g,"'").replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&amp;/g,'&');
class Element {
 constructor(text='',dataset={},attrs={}){this.textContent=decode(text);this.dataset=dataset;this.attrs=attrs;this.handlers={};this.hidden=false;}
 getAttribute(n){return this.attrs[n];}setAttribute(n,v){this.attrs[n]=v;}addEventListener(n,fn){this.handlers[n]=fn;}click(){this.handlers.click();}
}
const texts=[...source.matchAll(/<([a-z0-9]+) [^>]*data-pt="([^"]*)"[^>]*>([^<]*)<\/\1>/g)].map(m=>new Element(m[3],{pt:decode(m[2])}));
const aria=[...source.matchAll(/aria-label="([^"]+)" data-pt-aria="([^"]+)"/g)].map(m=>new Element('',{ptAria:decode(m[2])},{'aria-label':decode(m[1])}));
const buttons=[...source.matchAll(/data-filter="([^"]+)"/g)].map(m=>new Element('',{filter:m[1]}));
const cards=[...source.matchAll(/<article class="project" data-category="([^"]+)"/g)].map(m=>new Element('',{category:m[1]}));
const localLinks=[...source.matchAll(/href="([^"]+)" data-pt-href="([^"]+)"/g)].map(m=>new Element('',{ptHref:decode(m[2])},{href:decode(m[1])}));
const englishLinks=localLinks.map(e=>e.getAttribute('href'));
const highlights=[...source.matchAll(/class="highlight"/g)].map(()=>new Element());
const toggle=new Element(),filters=new Element(),count=new Element();filters.querySelectorAll=()=>buttons;
const doc={documentElement:{lang:'en'},title:'Germano Pedrotti | Security Governance Portfolio',querySelectorAll:s=>({'[data-pt]':texts,'[data-pt-aria]':aria,'[data-pt-href]':localLinks,'.project':cards,'.highlight a':highlights})[s],querySelector:s=>({'#lang':toggle,'.filters':filters,'#count':count})[s]};
const original=texts.map(e=>e.textContent);const originalAria=aria.map(e=>e.getAttribute('aria-label'));
vm.runInNewContext(source.match(/<script>([\s\S]*?)<\/script>/)[1],{document:doc});
let passed=0;function check(name,f){f();passed++;console.log('PASS '+name);}
check('Seven case studies and four categories',()=>{assert.equal(cards.length,7);assert.equal(buttons.length,4);assert.ok(texts.length>=45);});
check('Default English and all projects',()=>{assert.equal(doc.documentElement.lang,'en');assert.equal(count.textContent,'7 of 7 projects');assert.ok(cards.every(c=>!c.hidden));});
check('All Portuguese translations',()=>{toggle.click();assert.equal(doc.documentElement.lang,'pt-BR');assert.deepEqual(texts.map(e=>e.textContent),texts.map(e=>e.dataset.pt));assert.match(doc.title,/Portfólio/);assert.equal(toggle.textContent,'EN');});
check('All 39 GitHub links switch to Portuguese',()=>{assert.equal(localLinks.length,39);assert.deepEqual(localLinks.map(e=>e.getAttribute('href')),englishLinks.map(x=>x.replace(/\.md$/,'.pt-BR.md')));});
check('Localized navigation accessibility labels',()=>{assert.deepEqual(aria.map(e=>e.getAttribute('aria-label')),aria.map(e=>e.dataset.ptAria));assert.equal(toggle.getAttribute('aria-label'),'Switch language to English');});
for(const [category,n] of [['identity',2],['grc',3],['regulation',2],['all',7]])check('Filter '+category,()=>{buttons.find(b=>b.dataset.filter===category).click();assert.equal(cards.filter(c=>!c.hidden).length,n);assert.equal(count.textContent,n+' de 7 projetos');assert.equal(buttons.filter(b=>b.getAttribute('aria-pressed')==='true').length,1);});
check('English round trip preserves selected category',()=>{buttons.find(b=>b.dataset.filter==='identity').click();toggle.click();assert.deepEqual(texts.map(e=>e.textContent),original);assert.deepEqual(aria.map(e=>e.getAttribute('aria-label')),originalAria);assert.equal(count.textContent,'2 of 7 projects');assert.equal(doc.documentElement.lang,'en');assert.deepEqual(localLinks.map(e=>e.getAttribute('href')),englishLinks);});
check('Three highlight links restore a visible target',()=>{assert.equal(highlights.length,3);buttons.find(b=>b.dataset.filter==='identity').click();highlights[1].click();assert.ok(cards.every(c=>!c.hidden));});
check('Only the three verified embedded visual assets; no external scripts, images, styles, forms or telemetry APIs',()=>{const expected=['data:image/svg+xml;base64,'+fs.readFileSync(path.join(__dirname,'../../docs/case-studies/visuals/risk-dashboard.svg')).toString('base64'),...['executive','governance'].map(n=>'data:image/jpeg;base64,'+fs.readFileSync(path.join(__dirname,'../assets/'+n+'.jpg')).toString('base64'))];const imgs=[...source.matchAll(/<img\b[^>]*>/g)];assert.equal(imgs.length,3);assert.ok(expected.every(e=>imgs.filter(i=>i[0].includes('src="'+e+'"')).length===1));assert.doesNotMatch(source.replace(/<img\b[^>]*>/g,''),/<(?:script|img|iframe|link)\b[^>]*(?:src|href)=|<form\b|\b(?:fetch|XMLHttpRequest|sendBeacon|localStorage)\s*[.(]/i);});
check('Public project links',()=>{const links=[...source.matchAll(/class="case-link" href="([^"]+)"/g)];assert.equal(links.length,7);assert.ok(links.every(l=>l[1].startsWith('https://github.com/gedrotti/cybersecurity-governance-portfolio-public/blob/main/projects/')));});
check('Responsive CSS, focus indicator, skip link and reduced motion',()=>{assert.match(source,/@media\(max-width:560px\)/);assert.match(source,/:focus-visible/);assert.match(source,/class="skip" href="#main"/);assert.match(source,/prefers-reduced-motion/);});
console.log(passed+' offline behavioral and static checks passed; not browser certification.');
