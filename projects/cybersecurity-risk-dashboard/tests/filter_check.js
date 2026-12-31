// Runs the emitted JavaScript against a minimal DOM contract using Node.js.
// This verifies filtering logic, not browser rendering.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const html = fs.readFileSync(process.argv[2], 'utf8');
const rows = [...html.matchAll(/<tr data-priority="([^"]+)" data-owner="([^"]+)" data-overdue="([^"]+)">/g)]
  .map(m=>({dataset:{priority:m[1],owner:m[2],overdue:m[3]},hidden:false}));
const elements=Object.fromEntries(['priority','owner','deadline','reset','count'].map(k=>[k,{value:'',handlers:{},addEventListener(type,callback){this.handlers[type]=callback;}}]));
const script=html.match(/<script>([\s\S]+)<\/script>/)[1];
vm.runInNewContext(script,{document:{getElementById:id=>elements[id],querySelectorAll:()=>rows}});
const visible=()=>rows.filter(r=>!r.hidden).length;
const change=(id,value)=>{elements[id].value=value;elements[id].handlers.change();};
assert.equal(visible(),17);
change('priority','Critical');assert.equal(visible(),3);
change('owner','IAM Lead');assert.equal(visible(),1);
change('deadline','true');assert.equal(visible(),0);
assert.equal(elements.count.textContent,'Showing 0 of 17 risks');
elements.reset.handlers.click();assert.equal(visible(),17);
assert.equal(elements.count.textContent,'Showing 17 of 17 risks');
assert.equal([...html.matchAll(/<td class="(?:critical|high|medium|low)">(\d+)<small>/g)].reduce((a,m)=>a+Number(m[1]),0),17);
console.log('Emitted JavaScript filter, reset, displayed count and matrix total checks passed.');
