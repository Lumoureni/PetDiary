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
    const out=[];
    function desc(el, d){
      if(d>4) return;
      const r=el.getBoundingClientRect();
      out.push('  '.repeat(d)+el.tagName+' .'+(el.className&&el.className.baseVal===undefined?el.className:'')+' ['+Math.round(r.x)+','+Math.round(r.y)+','+Math.round(r.width)+'x'+Math.round(r.height)+'] children='+el.children.length);
      for(const c of el.children) desc(c,d+1);
    }
    desc(document.body,0);
    return {n:document.querySelectorAll('*').length, tree:out.slice(0,45)};
  });
  console.log('total elements', info.n);
  console.log(info.tree.join('\n'));
  await b.close();
})();
