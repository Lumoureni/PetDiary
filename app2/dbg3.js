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
  const info = await p.evaluate(()=>{
    const root=document.querySelector('.root0');
    const log=[];
    let depth=0;
    function probe(el, d){
      if(log.length>40) return;
      const r=el.getBoundingClientRect();
      log.push('  '.repeat(d)+el.tagName+' .'+String(el.className).slice(0,30)+' rect='+Math.round(r.width)+'x'+Math.round(r.height)+' kids='+el.children.length+' txt='+JSON.stringify(el.getAttribute('data-pagx-text')));
      if(d>=6) return;
      for(const c of el.children) probe(c,d+1);
    }
    const l9=root.querySelector('.layer9')||root.children[root.children.length-1];
    probe(l9,0);
    return log;
  });
  console.log(info.join('\n'));
  await b.close();
})();
