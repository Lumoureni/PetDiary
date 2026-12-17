const puppeteer = require('D:/Project/pptr/node_modules/puppeteer-core');
const path=require('path'), fs=require('fs');
const EDGE='C://Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ROOT='C://Users//Administrator//WorkBuddy//2026-12-09-10-09-14';
const DIST='file:///'+path.join(ROOT,'app/dist/index.html').replace(/\\/g,'/');
(async()=>{
  const b=await puppeteer.launch({executablePath:EDGE,headless:'new',args:['--disable-gpu','--allow-file-access-from-files','--force-device-scale-factor=1']});
  const p=await b.newPage();
  await p.setViewport({width:390,height:844,deviceScaleFactor:1});
  await p.goto(DIST,{waitUntil:'domcontentloaded'});
  const t0=Date.now();
  const marks=[120,300,520,700,950,1200,1450,1750];
  for(const m of marks){
    const d=m-(Date.now()-t0); if(d>0) await new Promise(r=>setTimeout(r,d));
    await p.screenshot({path:path.join(ROOT,'app/verify',`sp_${m}.png`)});
  }
  await b.close(); console.log('done');
})();
