import { createRequire } from 'module';
const require = createRequire('C:/Users/Administrator/WorkBuddy/2026-12-09-10-09-14/pptr/');
const puppeteer = require('puppeteer-core');
const browser = await puppeteer.launch({
  executablePath: 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  args: ['--no-sandbox', '--allow-file-access-from-files'],
});
const page = await browser.newPage();
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 1 });
await page.goto('file:///C:/Users/Administrator/WorkBuddy/2026-12-09-10-09-14/app/dist/index.html');
await new Promise(r => setTimeout(r, 3000));
const data = await page.evaluate(() => {
  const out = [];
  document.querySelectorAll('div').forEach(el => {
    const cs = getComputedStyle(el);
    if (cs.filter && cs.filter.includes('blur(')) {
      const r = el.getBoundingClientRect();
      const p = el.parentElement;
      const pr = p ? p.getBoundingClientRect() : null;
      const pcs = p ? getComputedStyle(p) : null;
      out.push({
        host: p ? (p.getAttribute('data-name') || p.className) : null,
        blur: cs.filter,
        bg: cs.backgroundColor,
        radius: cs.borderRadius,
        top: cs.top,
        w: +r.width.toFixed(2), h: +r.height.toFixed(2),
        hostW: pr ? +pr.width.toFixed(2) : null,
        hostH: pr ? +pr.height.toFixed(2) : null,
        hostRadius: pcs ? pcs.borderRadius : null,
      });
    }
  });
  return out;
});
console.log('实例数:', data.length);
let same = 0, sameR = 0;
data.forEach(d => {
  const s = (d.w === d.hostW && d.h === d.hostH);
  const sr = d.radius === d.hostRadius;
  if (s) same++; if (sr) sameR++;
  console.log(`${(d.host||'').slice(0,16).padEnd(16)} ${d.blur.padEnd(16)} top=${d.top.padEnd(7)} ${d.w}x${d.h} r=${d.radius} | host ${d.hostW}x${d.hostH} r=${d.hostRadius} | 同尺寸=${s} 同圆角=${sr}`);
});
console.log('同尺寸:', same, '/', data.length, ' 同圆角:', sameR, '/', data.length);
await browser.close();
