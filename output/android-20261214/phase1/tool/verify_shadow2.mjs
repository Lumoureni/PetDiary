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
      out.push({ blur: cs.filter, bg: cs.backgroundColor, top: cs.top, radius: cs.borderRadius });
    }
  });
  return out;
});
const key = d => `${d.bg}|${d.blur}|${d.top}`;
const m = new Map();
data.forEach(d => m.set(key(d), (m.get(key(d)) || 0) + 1));
console.log('唯一规格数:', m.size);
[...m.entries()].sort((a,b)=>b[1]-a[1]).forEach(([k,v]) => console.log(String(v).padStart(3), k));
await browser.close();
