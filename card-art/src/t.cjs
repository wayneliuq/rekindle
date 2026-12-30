const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
const http=require('http'),fs=require('fs');const png=fs.readFileSync('/mnt/project-files/mobile-game/card-art/thumbs/now-caldera.webp');
const s=http.createServer((q,r)=>{const p=decodeURIComponent(q.url.split('?')[0]);if(p.startsWith('/_blob/')){r.setHeader('content-type','image/webp');return r.end(png)}try{const f=fs.readFileSync('/mnt/project-files/mobile-game/card-art/page'+(p=='/'?'/index.html':p));r.setHeader('content-type',p.endsWith('.js')?'text/javascript':p=='/'?'text/html':p.endsWith('webp')?'image/webp':'application/octet-stream');r.end(f)}catch{r.statusCode=404;r.end()}}).listen(8123);
for(const [n,w,h] of [['m',390,844],['d',1200,900]]){const p=await b.newPage({viewport:{width:w,height:h}});p.on('pageerror',e=>console.log('ERR',e.message));p.on('response',r=>r.status()>=400&&console.log(r.status(),r.url()));
await p.addInitScript(()=>{let cb;const docs={};window.claude={use:async n=>n=='assets'?{upload:async f=>({id:'abc'+f.size})}:n=='db'?{doc:q=>({set:async v=>{docs[q.split('/')[1]]=v;cb&&cb({docs:Object.entries(docs).map(([id,v])=>({id,data:()=>v}))})}}),collection:()=>({onSnapshot:f=>{cb=f;f({docs:[]})}})}:null}});
await p.goto('http://localhost:8123/');await p.waitForTimeout(500);await p.screenshot({path:`/tmp/${n}0.png`});
await p.setInputFiles('#file-the-drowned-king','/mnt/project-files/mobile-game/card-art/thumbs/now-caldera.webp');await p.waitForTimeout(300);
console.log(n,await p.textContent('#count'),await p.getAttribute('#next','href'),await p.textContent('#got-the-drowned-king'),'overflow',await p.evaluate(()=>document.documentElement.scrollWidth-innerWidth));
await p.evaluate(()=>document.querySelector('#the-drowned-king').scrollIntoView());await p.waitForTimeout(300);await p.screenshot({path:`/tmp/${n}1.png`});
await p.evaluate(()=>document.querySelector('#group-fused').scrollIntoView());await p.waitForTimeout(400);await p.screenshot({path:`/tmp/${n}2.png`});
if(n=='m')console.log(await p.textContent('#p-crown-gear'))}
await b.close();s.close()})()
