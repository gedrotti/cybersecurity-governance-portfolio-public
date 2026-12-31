const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const html=fs.readFileSync(process.argv[2],'utf8'),en=fs.readFileSync(process.argv[3],'utf8');
const extract=s=>[...s.matchAll(/<tr data-priority="([^"]+)" data-owner="([^"]+)" data-overdue="([^"]+)">([\s\S]*?)<\/tr>/g)].map(m=>({dataset:{priority:m[1],owner:m[2],overdue:m[3]},hidden:false,cells:[...m[4].matchAll(/<td>([^<]*)<\/td>/g)].map(x=>x[1])}));
const rows=extract(html),original=extract(en);assert.equal(rows.length,17);
rows.forEach((r,i)=>{assert.deepEqual(r.dataset,original[i].dataset);for(const j of [0,3,4,5,7])assert.equal(r.cells[j],original[i].cells[j]);for(const j of [1,2,6,8,9,10,11])assert.notEqual(r.cells[j],original[i].cells[j]);});
const elements=Object.fromEntries(['priority','owner','deadline','reset','count'].map(k=>[k,{value:'',handlers:{},addEventListener(type,cb){this.handlers[type]=cb}}]));
vm.runInNewContext(html.match(/<script>([\s\S]+)<\/script>/)[1],{document:{getElementById:id=>elements[id],querySelectorAll:()=>rows}});
const show=()=>rows.filter(r=>!r.hidden).length;
function change(k,v,n){elements[k].value=v;elements[k].handlers.change();assert.equal(show(),n)}
change('priority','Critical',3);change('owner','IAM Lead',1);change('deadline','true',0);
assert.equal(elements.count.textContent,'Exibindo 0 de 17 riscos');elements.reset.handlers.click();assert.equal(show(),17);assert.equal(elements.count.textContent,'Exibindo 17 de 17 riscos');
const counts=s=>[...s.matchAll(/<td class="(?:critical|high|medium|low)">(\d+)<small>/g)].map(m=>+m[1]);
assert.deepEqual(counts(html),counts(en));assert.equal(counts(html).reduce((a,b)=>a+b,0),17);
console.log('PASS: 17 localized rows, unchanged keys and scores/dates, filters, reset, localized count and matching heatmap');
