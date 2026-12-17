const puppeteer = require('D:/Project/pptr/node_modules/puppeteer-core');
const path=require('path');
const EDGE='C://Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ROOT='D:/Project';
(async()=>{
  const b=await puppeteer.launch({executablePath:EDGE,headless:'new',args:['--disable-gpu','--allow-file-access-from-files']});
  const p=await b.newPage();
  await p.setViewport({width:390,height:844,deviceScaleFactor:1});
  await p.goto('file:///'+path.join(ROOT,'app/src/home_html/index.html').replace(/\\/g,'/'),{waitUntil:'networkidle0'});
  await p.evaluate(()=>document.fonts.ready);
  const info=await p.evaluate(()=>{
    const out=[];
    for(const el of document.querySelectorAll('*')){
      const cs=getComputedStyle(el);
      if(cs.filter && cs.filter!=='none'){
        const r=el.getBoundingClientRect();
        out.push({id:el.id||'', cls:String(el.className).slice(0,24), f:cs.filter, bg:cs.backgroundColor, op:cs.opacity,
                  r:[Math.round(r.x),Math.round(r.y),Math.round(r.width),Math.round(r.height)], kids:el.children.length});
      }
    }
    return out;
  });
  console.log('filter elements:', info.length);
  info.slice(0,12).forEach(o=>console.log(JSON.stringify(o)));
  await b.close();
})();
