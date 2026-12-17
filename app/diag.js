const puppeteer = require('D:/Project/pptr/node_modules/puppeteer-core');
const path=require('path');
const EDGE='C://Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ROOT='C://Users//Administrator//WorkBuddy//2026-12-09-10-09-14';
const DIST='file:///'+path.join(ROOT,'app/dist/index.html').replace(/\\/g,'/');
(async()=>{
  for (const allow of [false, true]) {
    const args=['--disable-gpu','--force-device-scale-factor=1'];
    if (allow) args.push('--allow-file-access-from-files');
    const b=await puppeteer.launch({executablePath:EDGE,headless:'new',args});
    const p=await b.newPage();
    await p.setViewport({width:900,height:1000,deviceScaleFactor:1});
    const msgs=[];
    p.on('console',m=>{ if(m.type()==='error'||m.type()==='warning') msgs.push(m.type()+': '+m.text()); });
    p.on('requestfailed',r=>msgs.push('FAILED '+r.url().slice(-40)+' '+(r.failure()&&r.failure().errorText)));
    await p.goto(DIST+'#/home',{waitUntil:'networkidle0'});
    await p.evaluate(()=>document.fonts.ready);
    await new Promise(r=>setTimeout(r,800));
    const info = await p.evaluate(()=>{
      const fs=[...document.fonts].map(f=>f.family+':'+f.status);
      const st={loaded:fs.filter(x=>x.endsWith('loaded')).length, error:fs.filter(x=>x.endsWith('error')).length, total:fs.length};
      const el=[...document.querySelectorAll('[data-name]')].find(e=>e.textContent.trim().length>2);
      const cs=el?getComputedStyle(el):null;
      return {st, sample: el? el.textContent.trim().slice(0,20):'', ff: cs?cs.fontFamily.slice(0,80):'', rendered: cs?cs.fontSize:''};
    });
    console.log('=== allowFileAccess='+allow, JSON.stringify(info));
    console.log(msgs.slice(0,8).join('\n') || '  (no console errors)');
    await p.screenshot({path:path.join(ROOT,'app/verify','diag_'+(allow?'allow':'deny')+'.png')});
    await b.close();
  }
})();
