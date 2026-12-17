// 录制透明背景的循环动图（用于 App 宠物状态卡）
// 用法: node record_transparent.js <outDir> [fps] [seconds] [size] [camQuery]
const puppeteer = require('puppeteer-core');
const path = require('path');
const fs = require('fs');

const outDir = process.argv[2] || 'frames_alpha';
const fps = parseInt(process.argv[3] || '20', 10);
const seconds = parseFloat(process.argv[4] || '6');
const size = parseInt(process.argv[5] || '420', 10);
const cam = process.argv[6] || 'cam=16,9,1.95,0.45';
const state = process.argv[7] || 'idle';

const edge = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const url = 'http://127.0.0.1:8765/viewer_alive.html?t=0&state=' + state + '&model=adult/model_lite.glb&' + cam;

(async () => {
  fs.mkdirSync(outDir, { recursive: true });
  const browser = await puppeteer.launch({
    executablePath: edge, headless: 'new',
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--hide-scrollbars', '--no-first-run', '--window-size=' + size + ',' + size],
  });
  let n = 0;
  try {
    const page = await browser.newPage();
    await page.setViewport({ width: size, height: size, deviceScaleFactor: 1 });
    await page.goto(url, { waitUntil: 'load', timeout: 120000 });
    for (let i = 0; i < 240; i++) {
      if (await page.evaluate(() => window.__ready === true)) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    // 透明背景：隐藏面板与提示，去掉页面底色
    await page.addStyleTag({ content: 'html,body,#stage{background:transparent !important;} .panel,.tip{display:none !important;}' });
    // 去掉地面阴影（保留透明）
    await page.evaluate(() => { window.__hideGround && window.__hideGround(); });
    const total = Math.round(fps * seconds);
    const dt = 1 / fps;
    const t0 = Date.now();
    for (let f = 0; f < total; f++) {
      await page.evaluate((d) => { window.__step(d); }, dt);
      await page.screenshot({ path: path.join(outDir, 'f' + String(n).padStart(4, '0') + '.png'), omitBackground: true });
      n++;
      if (f % 20 === 0) console.log('frame', f, '/', total, ((Date.now() - t0) / 1000).toFixed(1) + 's');
    }
  } finally {
    await browser.close();
  }
  console.log('captured', n, 'frames ->', outDir);
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
