// 用 puppeteer-core 驱动无头 Edge，等待模型真正加载完成后截图
// 用法: node shot2.js <out.png> [query] [width] [height]
const puppeteer = require('puppeteer-core');
const path = require('path');

const out = process.argv[2] || 'shot.png';
const query = process.argv[3] || '';
const w = parseInt(process.argv[4] || '1280', 10);
const h = parseInt(process.argv[5] || '900', 10);

const edge = 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
const url = 'http://127.0.0.1:8765/viewer_alive.html' + (query ? '?' + query : '');

(async () => {
  const browser = await puppeteer.launch({
    executablePath: edge,
    headless: 'new',
    args: [
      '--use-angle=swiftshader',
      '--enable-unsafe-swiftshader',
      '--ignore-gpu-blocklist',
      '--hide-scrollbars',
      '--no-first-run',
      '--window-size=' + w + ',' + h,
    ],
  });
  try {
    const page = await browser.newPage();
    await page.setViewport({ width: w, height: h, deviceScaleFactor: 1 });
    const logs = [];
    page.on('console', (m) => logs.push('[console.' + m.type() + '] ' + m.text()));
    page.on('pageerror', (e) => logs.push('[pageerror] ' + e.message));
    page.on('requestfailed', (r) => logs.push('[reqfail] ' + r.url() + ' ' + (r.failure() ? r.failure().errorText : '')));

    await page.goto(url, { waitUntil: 'load', timeout: 120000 });
    // 等待模型加载完成
    let ready = null;
    for (let i = 0; i < 240; i++) {
      ready = await page.evaluate(() => ({
        ready: window.__ready === true,
        failed: window.__ready === false,
        tris: window.__tris || 0,
        err: document.getElementById('err').textContent,
        stat: document.getElementById('stat').textContent,
      }));
      if (ready.ready || ready.failed) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    // 再渲染若干帧，确保着色器编译与首帧完成
    await new Promise((r) => setTimeout(r, 2500));
    const info = await page.evaluate(() => ({
      ready: window.__ready,
      tris: window.__tris,
      fps: window.__fps,
      t: window.__t,
      stat: document.getElementById('stat').textContent,
      err: document.getElementById('err').textContent,
      errShown: getComputedStyle(document.getElementById('err')).display,
      canvas: (() => { const c = document.querySelector('canvas'); return c ? c.width + 'x' + c.height : 'none'; })(),
    }));
    await page.screenshot({ path: path.resolve(out) });
    console.log(JSON.stringify({ out, info, logs: logs.slice(-15) }, null, 1));
  } finally {
    await browser.close();
  }
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
