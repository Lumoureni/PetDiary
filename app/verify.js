const puppeteer = require('D:/Project/pptr/node_modules/puppeteer-core');
const path = require('path');
const fs = require('fs');

const EDGE = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const ROOT = 'C:\\Users\\Administrator\\WorkBuddy\\2026-12-09-10-09-14';
const DIST = 'file:///' + path.join(ROOT, 'app/dist/index.html').replace(/\\/g, '/');

const PAGES = [
  ['home', 'home_html'],
  ['record', 'pages/p02'],
  ['ledger', 'pages/p03'],
  ['mine', 'pages/p04'],
  ['login-code', 'pages/l1'],
  ['login-pwd', 'pages/l2'],
  ['star', 'pages/s5'],
  ['star-detail', 'pages/s6'],
  ['star-lit', 'pages/s7'],
  ['star-msg', 'pages/s8'],
  ['splash-1', 'pages/a1'],
  ['splash-2', 'pages/a2'],
  ['splash-3', 'pages/a3'],
  ['splash-4', 'pages/a4'],
];

(async () => {
  const out = path.join(ROOT, 'app/verify');
  fs.mkdirSync(out, { recursive: true });
  const browser = await puppeteer.launch({
    executablePath: EDGE,
    headless: 'new',
    args: ['--disable-gpu', '--allow-file-access-from-files', '--force-device-scale-factor=1'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 1 });

  const results = [];
  for (const [key, rel] of PAGES) {
    // 应用内截图（bare 模式，缩放 = 1）
    await page.goto(DIST + '#/' + key, { waitUntil: 'networkidle0' });
    await page.evaluate(() => document.fonts.ready);
    await new Promise(r => setTimeout(r, 700));
    await page.evaluate((k) => {
      document.querySelectorAll('.screen').forEach(s => {
        s.classList.remove('enter', 'back', 'fade', 'cut', 'play');
        s.classList.toggle('active', s.dataset.screen === k);
      });
      document.getElementById('toast').classList.remove('show');
    }, key);
    await new Promise(r => setTimeout(r, 200));
    await page.screenshot({ path: path.join(out, `app_${key}.png`) });

    // 设计稿导出原样截图
    const src = 'file:///' + path.join(ROOT, 'app/src', rel, 'index.html').replace(/\\/g, '/');
    await page.goto(src, { waitUntil: 'networkidle0' });
    await page.evaluate(() => document.fonts.ready);
    await new Promise(r => setTimeout(r, 500));
    await page.screenshot({ path: path.join(out, `ref_${key}.png`) });

    results.push(key);
  }
  await browser.close();
  console.log('captured', results.length);
})();
